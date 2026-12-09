import SwiftUI
import UIKit
import StoreKit
import GoogleMobileAds

extension ContentView {
    var isDailyCompletedToday: Bool {
        dailyLastCompletedDay == todayKey
    }

    /// 昨日までに途切れていれば0として表示する
    var displayedDailyStreak: Int {
        let isAlive = dailyLastCompletedDay == todayKey
            || dailyLastCompletedDay == DailyChallenge.previousDayKey()
        return isAlive ? dailyStreak : 0
    }

    var dailyResultFlags: [Bool] {
        dailyLastResults.map { $0 == "1" }
    }

    var dailyShareText: String {
        let flags = dailyResultFlags
        let correct = flags.filter { $0 }.count
        var lines = [
            String(localized: "酒田道場 デイリーチャレンジ \(dailyLastCompletedDay)", comment: "SNS共有テキスト: デイリーチャレンジの日付（yyyy-MM-dd）"),
            "\(DailyChallenge.emojiSummary(flags)) \(correct)/\(flags.count)"
        ]
        if dailyStreak >= 2 {
            lines.append(String(localized: "🔥\(dailyStreak)日連続", comment: "SNS共有テキスト: デイリーチャレンジの連続日数"))
        }
        lines.append(String(localized: "#酒田道場", comment: "SNS共有用ハッシュタグ（#を残し、スペースを含めないこと）"))
        lines.append(Self.appStoreURL)
        return lines.joined(separator: "\n")
    }

    var dailyChallengeCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "calendar")
                .font(.title3.bold())
                .foregroundStyle(.orange)
                .frame(width: 40, height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.orange.opacity(0.15))
                )
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("デイリーチャレンジ")
                        .font(.headline)
                    if displayedDailyStreak > 0 {
                        Label("\(displayedDailyStreak)日連続", systemImage: "flame.fill")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(.orange)
                    }
                }

                if isDailyCompletedToday {
                    let flags = dailyResultFlags
                    Text(DailyChallenge.emojiSummary(flags))
                        .font(.subheadline)
                    Text("今日の結果 \(flags.filter { $0 }.count)/\(flags.count)　また明日挑戦しよう")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("実戦チャートのパターン名4択・全\(DailyChallenge.questionCount)問。1日1回、みんな同じ問題に挑戦します")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 4)

            if isDailyCompletedToday {
                ShareLink(item: dailyShareText) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.headline)
                        .frame(minWidth: 28, minHeight: 28)
                }
                .buttonStyle(.bordered)
                .tint(.orange)
                .accessibilityLabel("結果を共有")
            } else {
                Button {
                    startDailyChallenge()
                } label: {
                    Text("挑戦")
                        .font(.headline)
                        .frame(minHeight: 28)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .disabled(allPatterns.isEmpty)
                .accessibilityLabel(Text("今日の\(DailyChallenge.questionCount)問に挑戦"))
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.orange.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.orange.opacity(0.4), lineWidth: 1)
        )
    }

    func startDailyChallenge() {
        guard !isDailyCompletedToday else { return }
        let now = Date()
        let questions = DailyChallenge.questions(for: now, from: allPatterns)
        guard !questions.isEmpty else { return }

        // タイトル画面の設定はデイリー終了後に元へ戻す
        if settingsBeforeDaily == nil {
            settingsBeforeDaily = (quizChartSource, quizMode, questionLimit, weaknessMode)
        }
        isDailyChallenge = true
        dailyStartDate = now
        dailyQueue = questions
        quizChartSource = .examples
        quizMode = .patternName
        questionLimit = questions.count
        weaknessMode = false
        startQuiz()
    }

    func completeDailyChallenge() {
        // 日付をまたいで回答しても、開始した日の分として記録する
        let day = DailyChallenge.dayKey(for: dailyStartDate)
        guard dailyLastCompletedDay != day else { return }
        let continues = dailyLastCompletedDay == DailyChallenge.previousDayKey(of: dailyStartDate)
        dailyStreak = continues ? dailyStreak + 1 : 1
        // 実績の連続日数は 2.0.0 から数え始める（それより前から続いている分は数えない）
        let defaults = UserDefaults.standard
        let achievementStreak = continues ? defaults.integer(forKey: QuizAchievement.dailyStreakKey) + 1 : 1
        defaults.set(achievementStreak, forKey: QuizAchievement.dailyStreakKey)
        if achievementStreak >= 7 { QuizAchievement.earn(.daily7) }
        if achievementStreak >= 30 { QuizAchievement.earn(.daily30) }
        dailyBestStreak = max(dailyBestStreak, dailyStreak)
        dailyLastCompletedDay = day
        dailyLastResults = questionResults.map { $0.isCorrect ? "1" : "0" }.joined()
    }
}
