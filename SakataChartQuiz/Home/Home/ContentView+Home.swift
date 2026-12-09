import SwiftUI
import UIKit
import StoreKit
import GoogleMobileAds

extension ContentView {
    var titleScreen: some View {
        NavigationStack {
        ScrollView {
            VStack(spacing: 16) {
                dailyChallengeCard
                quizSettingsList

                Group {
                    if let error = errorMessage {
                        Text(error)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    } else if allPatterns.isEmpty {
                        ProgressView("問題を読み込み中...")
                    }
                }
            }
            .frame(maxWidth: 600)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity)
        }
        // 設定がスクロールしても「クイズを始める」は常にタブバーの上に見えるようにする
        .safeAreaInset(edge: .bottom) {
            Button {
                startQuiz()
            } label: {
                Label("クイズを始める", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .disabled(allPatterns.isEmpty)
            .frame(maxWidth: 600)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
        }
        .background(Color.secondary.opacity(0.04).ignoresSafeArea())
        // 読み込み完了時・チャート種別を切り替えたとき・クイズからホームへ戻るときに例を選び直す。
        // デイリー中の設定書き換えでは変わらないよう、ホームに表示している種別を見る
        .onChange(of: homeChartSource.wrappedValue) { _, _ in refreshHomeSampleChart() }
        .onChange(of: allPatterns.isEmpty, initial: true) { _, _ in refreshHomeSampleChart() }
        .navigationTitle("酒田道場")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    CandlestickBasicsView(
                        adAccess: adRemoval.access,
                        canRequestAds: adConsentManager.canRequestAds
                    )
                } label: {
                    Image("BeginnerMark")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 32, height: 32)
                        .accessibilityHidden(true)
                }
                .accessibilityLabel("初心者向けローソク足の基礎")
            }
        }
        } // NavigationStack
    }

    // デイリーチャレンジ中はクイズ用に設定を書き換えるが、ホームには挑戦前の設定を表示し続ける。
    // こうしておくと、開始・終了の画面遷移中にホームの表示が切り替わらない
    var homeChartSource: Binding<QuizChartSource> {
        Binding(
            get: { settingsBeforeDaily?.source ?? quizChartSource },
            set: { quizChartSource = $0 }
        )
    }

    var homeQuizMode: Binding<QuizMode> {
        Binding(
            get: { settingsBeforeDaily?.mode ?? quizMode },
            set: { quizMode = $0 }
        )
    }

    var homeQuestionLimit: Binding<Int?> {
        Binding(
            get: { settingsBeforeDaily.map { $0.limit } ?? questionLimit },
            set: { questionLimit = $0 }
        )
    }

    var homeWeaknessMode: Binding<Bool> {
        Binding(
            get: { settingsBeforeDaily?.weakness ?? weaknessMode },
            set: { weaknessMode = $0 }
        )
    }

    /// 選択中のチャート種別から、ランダムに1つ例を表示する
    @ViewBuilder
    var homeSampleChartView: some View {
        if !homeSampleCandles.isEmpty {
            CandlestickChartView(
                candles: homeSampleCandles,
                dividerIndex: nil,
                showsVolume: false,
                showsMovingAverages: homeChartSource.wrappedValue == .examples
            )
            .frame(height: 100)
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
            .accessibilityHidden(true)
        }
    }

    func refreshHomeSampleChart() {
        switch homeChartSource.wrappedValue {
        case .ideals:
            let candidates = allPatterns.compactMap { idealPatternCandles[$0.pattern] }
                .filter { !$0.isEmpty }
            homeSampleCandles = candidates.randomElement() ?? []
        case .examples:
            let examples = allPatterns.flatMap(\.examples).filter { !$0.quizCandles.isEmpty }
            homeSampleCandles = examples.randomElement()?.quizCandles ?? []
        }
    }

    var quizSettingsList: some View {
        let totalMistakes = patternMistakes.values.reduce(0, +)
        return VStack(spacing: 0) {
            quizSettingsRow("チャート", systemImage: "chart.xyaxis.line") {
                Picker("チャート", selection: homeChartSource) {
                    ForEach(QuizChartSource.allCases) { source in
                        Text(source.label).tag(source)
                    }
                }
                .pickerStyle(.segmented)
            }

            homeSampleChartView

            Divider().padding(.leading, 54)

            quizSettingsRow("出題形式", systemImage: "questionmark.bubble") {
                Picker("出題形式", selection: homeQuizMode) {
                    ForEach(QuizMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            Divider().padding(.leading, 54)

            quizSettingsRow("問題数", systemImage: "number") {
                Picker("問題数", selection: homeQuestionLimit) {
                    Text("10問").tag(Optional(10))
                    Text("30問").tag(Optional(30))
                    Text("∞").tag(Optional<Int>(nil))
                }
                .pickerStyle(.segmented)
            }

            Divider().padding(.leading, 54)

            if totalMistakes >= 50 {
                HStack(spacing: 12) {
                    quizSettingsIcon("flame.fill", tint: .orange)
                    Toggle(isOn: homeWeaknessMode) {
                        Text("弱点強化モード")
                            .foregroundStyle(homeWeaknessMode.wrappedValue ? .orange : .primary)
                    }
                    .tint(.orange)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            } else {
                HStack(spacing: 12) {
                    quizSettingsIcon("flame", tint: .secondary)
                    Text("あと\(50 - totalMistakes)問ミスで弱点強化モード解放")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.secondary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
        )
    }

    /// 横に収まればラベルとセグメントを1行に、収まらなければ（長い言語や大きい文字サイズ）2段にする
    func quizSettingsRow<Control: View>(
        _ title: LocalizedStringKey,
        systemImage: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        let control = control()
        let label = HStack(spacing: 12) {
            quizSettingsIcon(systemImage, tint: Color.accentColor)
            Text(title)
                .lineLimit(1)
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                label
                Spacer(minLength: 8)
                control
                    .fixedSize()
            }
            VStack(alignment: .leading, spacing: 8) {
                label
                control
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    func quizSettingsIcon(_ systemImage: String, tint: Color) -> some View {
        Image(systemName: systemImage)
            .font(.subheadline.bold())
            .foregroundStyle(tint)
            .frame(width: 28, height: 28)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(tint.opacity(0.12))
            )
            .accessibilityHidden(true)
    }
}
