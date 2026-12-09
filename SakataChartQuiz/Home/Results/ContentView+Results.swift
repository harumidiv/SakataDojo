import SwiftUI
import UIKit
import StoreKit
import GoogleMobileAds

extension ContentView {
    static let appStoreURL = "https://apps.apple.com/app/id6798115410"

    var resultShareText: String {
        if isDailyChallenge { return dailyShareText }
        let accuracy = (questionNumber > 0
            ? Double(correctCount) / Double(questionNumber)
            : 0).formatted(.percent.precision(.fractionLength(0)))
        var lines = [
            String(localized: "酒田道場でローソク足クイズに挑戦！", comment: "SNS共有テキストの1行目"),
            String(localized: "\(questionNumber)問中 \(correctCount)問正解（正解率\(accuracy)）", comment: "SNS共有テキスト: 問題数・正解数・正解率")
        ]
        if bestStreakThisSession >= 2 {
            lines.append(String(localized: "最大\(bestStreakThisSession)連続正解🔥", comment: "SNS共有テキスト: 最大連続正解数"))
        }
        lines.append(String(localized: "#酒田道場", comment: "SNS共有用ハッシュタグ（#を残し、スペースを含めないこと）"))
        lines.append(Self.appStoreURL)
        return lines.joined(separator: "\n")
    }

    var correctQuestionResults: [QuestionResult] {
        questionResults.filter(\.isCorrect)
    }

    var incorrectQuestionResults: [QuestionResult] {
        questionResults.filter { !$0.isCorrect }
    }

    var resultsScreen: some View {
        NavigationStack {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: correctCount > (questionNumber / 2) ? "star.fill" : "chart.xyaxis.line")
                    .font(.system(size: 64))
                    .foregroundStyle(correctCount > (questionNumber / 2) ? .yellow : .secondary)

                VStack(spacing: 8) {
                    Text(isDailyChallenge ? String(localized: "デイリーチャレンジ完了！") : String(localized: "セット終了！"))
                        .font(.largeTitle.bold())
                    if isDailyChallenge {
                        Text(DailyChallenge.emojiSummary(questionResults.map(\.isCorrect)))
                            .font(.title)
                        if dailyStreak > 0 {
                            Label("\(dailyStreak)日連続", systemImage: "flame.fill")
                                .font(.headline)
                                .foregroundStyle(.orange)
                        }
                    }
                    Text("\(questionNumber)問中 \(correctCount)問正解")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("正解率 \(questionNumber > 0 ? Double(correctCount) / Double(questionNumber) : 0, format: .percent.precision(.fractionLength(0)))", comment: "結果画面の正解率")
                        .font(.title3.bold())
                        .foregroundStyle(correctCount >= questionNumber * 7 / 10 ? .green : .orange)
                    if bestStreakThisSession >= 2 {
                        HStack(spacing: 4) {
                            Image(systemName: "bolt.fill")
                                .foregroundStyle(.orange)
                            Text("最大\(bestStreakThisSession)連続正解")
                                .foregroundStyle(.orange)
                            if bestStreakThisSession == allTimeBestStreak {
                                Text("🏆 自己ベスト！")
                                    .foregroundStyle(.yellow)
                            }
                        }
                        .font(.subheadline.bold())
                    }
                }

                VStack(spacing: 12) {
                    if !isDailyChallenge {
                        Button {
                            startQuiz()
                        } label: {
                            Label("もう一度", systemImage: "arrow.clockwise")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 50)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(isCompletingQuiz)
                    }

                    Button {
                        let certificate = ResultCertificateView(
                            correctCount: correctCount,
                            questionCount: questionNumber,
                            bestStreak: bestStreakThisSession,
                            mode: isDailyChallenge ? String(localized: "デイリーチャレンジ") : quizMode.title,
                            chartSource: quizChartSource.label,
                            date: resultDate
                        )
                        let renderer = ImageRenderer(content: certificate)
                        renderer.scale = 3
                        if let image = renderer.uiImage {
                            shareImage = ResultShareImage(image: image, text: resultShareText)
                        } else {
                            showsShareError = true
                        }
                    } label: {
                        Label("結果をSNSで共有", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .disabled(isCompletingQuiz)
                }
                .frame(maxWidth: 400)

                VStack(alignment: .leading, spacing: 12) {
                    Label("チャートを振り返る", systemImage: "chart.xyaxis.line")
                        .font(.title2.bold())

                    resultSection(
                        title: "間違えたチャート",
                        systemImage: "xmark.circle.fill",
                        color: .orange,
                        results: incorrectQuestionResults,
                        isExpanded: $isIncorrectResultsExpanded
                    )

                    resultSection(
                        title: "正解したチャート",
                        systemImage: "checkmark.circle.fill",
                        color: .green,
                        results: correctQuestionResults,
                        isExpanded: $isCorrectResultsExpanded
                    )
                }
                .frame(maxWidth: 760)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity)
        }
        .background(Color.secondary.opacity(0.04).ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // 振り返りのチャートを下までスクロールしても、すぐタイトルに戻れるようにする
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    returnToTitle()
                } label: {
                    Label("タイトル", systemImage: "chevron.left")
                }
                .disabled(isCompletingQuiz)
            }
        }
        } // NavigationStack
        .sheet(item: $shareImage) { item in
            ResultShareSheet(item: item)
        }
        .alert("共有画像を作成できませんでした", isPresented: $showsShareError) {
            Button("閉じる", role: .cancel) { }
        } message: {
            Text("もう一度お試しください。")
        }
    }

    func resultSection(
        title: LocalizedStringKey,
        systemImage: String,
        color: Color,
        results: [QuestionResult],
        isExpanded: Binding<Bool>
    ) -> some View {
        DisclosureGroup(isExpanded: isExpanded) {
            if results.isEmpty {
                Text("該当するチャートはありません")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 12)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(results) { result in
                        resultChartCard(result)
                    }
                }
                .padding(.top, 12)
            }
        } label: {
            HStack {
                Label(title, systemImage: systemImage)
                    .font(.headline)
                    .foregroundStyle(color)
                Spacer()
                Text("\(results.count)問")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemBackground))
        )
    }

    func resultChartCard(_ result: QuestionResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("第\(result.questionNumber)問")
                    .font(.caption.bold())
                    .foregroundStyle(result.isCorrect ? .green : .orange)
                Text(result.patternName)
                    .font(.headline)
                Spacer()
                Text(signalLabel(for: result.signalDirection))
                    .font(.caption.bold())
                    .foregroundStyle(result.signalDirection == "bullish" ? .red : .blue)
            }

            Text(result.chartSubtitle)
                .font(.caption)
                .foregroundStyle(.secondary)

            CandlestickChartView(
                candles: result.candles,
                dividerIndex: result.dividerIndex,
                showsVolume: result.showsMarketDetails,
                showsMovingAverages: result.showsMarketDetails
            )
            .frame(height: 180)
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.secondary.opacity(0.06))
            )

            VStack(alignment: .leading, spacing: 4) {
                Text("あなたの回答: \(result.selectedAnswer)")
                    .foregroundStyle(result.isCorrect ? .green : .orange)
                if !result.isCorrect {
                    Text("正解: \(result.correctAnswer)")
                        .bold()
                }
                Text(result.patternDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline)

            // 基本形で解いたときも、実際の相場でどう現れるかを図鑑の実例で確認できるようにする
            if let pattern = allPatterns.first(where: { $0.pattern == result.patternID }),
               !pattern.examples.isEmpty {
                NavigationLink {
                    PatternStudyDetailView(pattern: pattern)
                } label: {
                    HStack {
                        Label("実戦チャートの実例を見る", systemImage: "chart.xyaxis.line")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.bold())
                    }
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(.systemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(
                    (result.isCorrect ? Color.green : Color.orange).opacity(0.25),
                    lineWidth: 1
                )
        )
    }
}
