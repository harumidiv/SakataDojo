import SwiftUI
import UIKit
import StoreKit
import GoogleMobileAds

struct PatternStudyDetailView: View {
    let pattern: QuizPattern

    @State private var exampleIndex = 0

    private var signalColor: Color {
        pattern.direction == "bullish" ? .red : .blue
    }

    private var signalLabel: String {
        SakataChartQuiz.signalLabel(for: pattern.direction)
    }

    private var currentExample: QuizExample? {
        guard pattern.examples.indices.contains(exampleIndex) else { return nil }
        return pattern.examples[exampleIndex]
    }

    private var displayedCandles: [Candle] {
        guard let currentExample else { return [] }
        return currentExample.quizCandles + currentExample.answerCandles
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(signalColor)
                        .frame(width: 18, height: 18)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(pattern.localizedName)
                            .font(.title.bold())

                        Text(signalLabel)
                            .font(.subheadline.bold())
                            .foregroundStyle(signalColor)
                    }
                }

                studyCard(title: "パターンの意味", systemImage: "book.closed.fill") {
                    Text(pattern.localizedDescription)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let idealCandles = idealPatternCandles[pattern.pattern], !idealCandles.isEmpty {
                    studyCard(title: "手本チャート（模式図）", systemImage: "star.fill") {
                        CandlestickChartView(
                            candles: idealCandles,
                            dividerIndex: nil,
                            showsVolume: false,
                            showsMovingAverages: false
                        )
                            .frame(height: 280)
                    }
                }

                if let currentExample {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("実例チャート")
                                    .font(.headline)

                                Text("\(currentExample.ticker)  \(currentExample.name)")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        CandlestickChartView(
                            candles: displayedCandles,
                            dividerIndex: currentExample.quizCandles.count
                        )
                        .frame(height: 280)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.secondary.opacity(0.06))
                        )

                        HStack(spacing: 16) {
                            Label("パターン成立まで", systemImage: "chart.xyaxis.line")
                            Label("その後（薄色）", systemImage: "arrow.right")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        if pattern.examples.count > 1 {
                            HStack {
                                Button {
                                    showPreviousExample()
                                } label: {
                                    Label("前の実例", systemImage: "chevron.left")
                                }
                                .disabled(exampleIndex == 0)

                                Spacer()

                                Text("実例 \(exampleIndex + 1) / \(pattern.examples.count)")
                                    .font(.footnote.monospacedDigit())
                                    .foregroundStyle(.secondary)

                                Spacer()

                                Button {
                                    showNextExample()
                                } label: {
                                    Label("次の実例", systemImage: "chevron.right")
                                        .labelStyle(.titleAndIcon)
                                }
                                .disabled(exampleIndex == pattern.examples.count - 1)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                } else {
                    ContentUnavailableView(
                        "実例がありません",
                        systemImage: "chart.xyaxis.line",
                        description: Text("このパターンの実例データを読み込めませんでした。")
                    )
                }

                studyCard(title: "見方", systemImage: "lightbulb.fill") {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(
                            signalLabel,
                            systemImage: pattern.direction == "bullish" ? "arrow.up.right" : "arrow.down.right"
                        )
                        .foregroundStyle(signalColor)

                        Text("オレンジ色の縦線より左がパターン成立まで、右の薄いローソク足が成立後の値動きです。")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: 760)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(pattern.localizedName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func showPreviousExample() {
        guard exampleIndex > 0 else { return }
        withAnimation {
            exampleIndex -= 1
        }
    }

    private func showNextExample() {
        guard exampleIndex < pattern.examples.count - 1 else { return }
        withAnimation {
            exampleIndex += 1
        }
    }

    private func studyCard<Content: View>(
        title: LocalizedStringKey,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)

            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.secondary.opacity(0.06))
        )
    }
}
