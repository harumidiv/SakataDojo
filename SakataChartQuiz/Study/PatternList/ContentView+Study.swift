import SwiftUI
import UIKit
import StoreKit
import GoogleMobileAds

extension ContentView {
    var filteredStudyPatterns: [QuizPattern] {
        guard !studySearchText.isEmpty else { return allPatterns }
        return allPatterns.filter {
            $0.localizedName.localizedCaseInsensitiveContains(studySearchText)
                || $0.localizedDescription.localizedCaseInsensitiveContains(studySearchText)
                || $0.pattern.localizedCaseInsensitiveContains(studySearchText)
        }
    }

    var studyScreen: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Picker("並べ替え", selection: $studySortOrder) {
                        ForEach(StudySortOrder.allCases) { order in
                            Text(order.title).tag(order)
                        }
                    }
                    .pickerStyle(.segmented)

                    let sections = studySections
                    ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                        studyGrid(
                            section,
                            patternOffset: sections.prefix(index).reduce(0) { $0 + $1.patterns.count },
                            totalPatterns: sections.reduce(0) { $0 + $1.patterns.count }
                        )
                    }
                }
                .padding()
            }
            .navigationTitle("パターン図鑑")
            .searchable(text: $studySearchText, prompt: "パターン名や説明を検索")
            .overlay {
                if filteredStudyPatterns.isEmpty {
                    ContentUnavailableView.search(text: studySearchText)
                }
            }
        }
    }

    var studySections: [StudySection] {
        let patterns = filteredStudyPatterns
        switch studySortOrder {
        case .direction:
            return [
                StudySection(
                    id: "bullish",
                    title: signalLabel(for: "bullish"),
                    systemImage: "arrow.up.right",
                    color: .red,
                    patterns: patterns.filter { $0.direction == "bullish" }
                ),
                StudySection(
                    id: "bearish",
                    title: signalLabel(for: "bearish"),
                    systemImage: "arrow.down.right",
                    color: .blue,
                    patterns: patterns.filter { $0.direction == "bearish" }
                )
            ].filter { !$0.patterns.isEmpty }
        case .category:
            return PatternCategory.allCases.compactMap { category in
                // 分類の中では上昇サインを先に並べる
                let items = patterns
                    .filter { PatternCatalog.category(for: $0.pattern) == category }
                    .sorted { ($0.direction == "bullish" ? 0 : 1) < ($1.direction == "bullish" ? 0 : 1) }
                guard !items.isEmpty else { return nil }
                return StudySection(
                    id: category.rawValue,
                    title: category.title,
                    systemImage: category.systemImage,
                    color: .primary,
                    patterns: items
                )
            }
        case .name:
            let sorted = patterns.sorted {
                PatternCatalog.sortKey(for: $0)
                    .localizedStandardCompare(PatternCatalog.sortKey(for: $1)) == .orderedAscending
            }
            guard !sorted.isEmpty else { return [] }
            return [StudySection(
                id: "all",
                title: String(localized: "すべてのパターン"),
                systemImage: "textformat",
                color: .primary,
                patterns: sorted
            )]
        }
    }

    /// 図鑑ではセクションをまたいで通しでパターン8件ごとにネイティブ広告を1枚はさむ
    static let studyPatternsPerAd = 8

    /// 検索中は広告を出さず、読み込めた枚数の範囲で差し込む
    func studyAd(slot: Int) -> NativeAd? {
        guard studySearchText.isEmpty, adRemoval.access == .free,
              studyNativeAds.ads.indices.contains(slot) else { return nil }
        return studyNativeAds.ads[slot]
    }

    /// patternOffset: このセクションより前にあるパターン数。通しの件数で広告の位置を決める
    func studyGrid(_ section: StudySection, patternOffset: Int, totalPatterns: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(section.title, systemImage: section.systemImage)
                        .font(.headline)
                        .foregroundStyle(section.color)
                    Spacer()
                    Text("\(section.patterns.count)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                // 通し番号が8の倍数になる位置でグリッドを区切る
                let per = Self.studyPatternsPerAd
                let firstCut = (per - patternOffset % per) % per
                let cuts = stride(from: firstCut == 0 ? per : firstCut, to: section.patterns.count, by: per).map { $0 }
                let bounds = [0] + cuts + [section.patterns.count]
                let chunks = zip(bounds, bounds.dropFirst()).map { Array(section.patterns[$0..<$1]) }
                let chunkEnds = Array(bounds.dropFirst())
                ForEach(Array(chunks.enumerated()), id: \.offset) { chunkIndex, chunk in
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(chunk, id: \.pattern) { pattern in
                        let color: Color = pattern.direction == "bullish" ? .red : .blue
                        NavigationLink {
                            PatternStudyDetailView(pattern: pattern)
                        } label: {
                            VStack(spacing: 6) {
                                if let candles = idealPatternCandles[pattern.pattern] {
                                    CandlestickChartView(
                                        candles: candles,
                                        dividerIndex: nil,
                                        showsVolume: false,
                                        showsMovingAverages: false
                                    )
                                    .frame(height: 80)
                                }
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(color)
                                        .frame(width: 7, height: 7)
                                    Text(pattern.localizedName)
                                        .font(.caption)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    let mistakes = patternMistakes[pattern.pattern] ?? 0
                                    if mistakes > 0 {
                                        Spacer(minLength: 0)
                                        Image(systemName: "flame.fill")
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                    }
                                }
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
                let end = patternOffset + chunkEnds[chunkIndex]
                if end % per == 0, end < totalPatterns, let ad = studyAd(slot: end / per - 1) {
                    StudyNativeAdCard(nativeAd: ad)
                }
                }
        }
    }
}
