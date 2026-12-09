import Foundation

/// クイズ・デイリー・初心者モードの Game Center 実績（2.0.0 から）。
/// それより前の記録からはさかのぼって付けず、2.0.0 以降の遊びだけで判定する。
/// ID は App Store Connect で作る実績の ID と完全に一致させること（AppStoreScreenshots/GameCenter/Achievements/QUIZ.md）。
enum QuizAchievement: String, CaseIterable {
    /// 初めてクイズを最後まで解く（10問・30問・デイリー）
    case firstQuiz
    /// 初心者モードの2つのテーマをどちらも最後まで学ぶ
    case basicsComplete
    /// 1回のクイズの中で n 問連続正解
    case streak10
    case streak30
    case streak50
    case streak100
    /// 10問以上のクイズで全問正解
    case perfect10
    /// 30問のクイズで全問正解
    case perfect30
    /// 実戦チャートのパターン名4択（10問以上）で全問正解
    case perfectExamples
    /// デイリーチャレンジを初めて最後まで解く
    case dailyFirst
    /// デイリーチャレンジで全問正解
    case dailyPerfect
    /// デイリーチャレンジを7日・30日続けて解く（2.0.0 以降に数え始めた連続日数）
    case daily7
    case daily30
    /// 弱点強化モードを解放する（苦手の記録が合計50問ぶんたまる）
    case weaknessUnlock
    /// すべてのパターンを、どの出題形式でもよいので1回ずつ正解する
    case allPatterns

    var gameCenterID: String { "sakatadojo.achievement.quiz.\(rawValue)" }

    static let streakTiers: [(achievement: QuizAchievement, streak: Int)] = [
        (.streak10, 10), (.streak30, 30), (.streak50, 50), (.streak100, 100),
    ]

    /// 取った実績を保存するキー。値は rawValue をカンマでつないだ文字列（@AppStorage で監視して Game Center へ送る）
    static let storageKey = "quizAchievements"
    /// 1回以上正解したパターンの ID（実績「全パターン」用。カンマ区切り）
    static let correctPatternsKey = "quizAchievementCorrectPatterns"
    /// 最後まで学んだ初心者モードのテーマ（実績「初心者モード」用。カンマ区切り）
    static let finishedBasicsKey = "quizAchievementFinishedBasics"
    /// 2.0.0 以降に数え始めたデイリーの連続日数（実績用。ランキングの連続日数とは別に数える）
    static let dailyStreakKey = "quizAchievementDailyStreak"

    static func decode(_ stored: String) -> Set<QuizAchievement> {
        Set(stored.split(separator: ",").compactMap { QuizAchievement(rawValue: String($0)) })
    }

    static var earned: Set<QuizAchievement> {
        decode(UserDefaults.standard.string(forKey: storageKey) ?? "")
    }

    /// 実績を取ったことを保存する。Game Center へは ContentView が保存内容の変化を見て送る
    static func earn(_ achievement: QuizAchievement) {
        var current = earned
        guard current.insert(achievement).inserted else { return }
        let value = allCases.filter(current.contains).map(\.rawValue).joined(separator: ",")
        UserDefaults.standard.set(value, forKey: storageKey)
    }

    /// カンマ区切りで保存している集合に1つ足し、足したあとの集合を返す
    static func insert(_ element: String, intoSetAt key: String) -> Set<String> {
        let defaults = UserDefaults.standard
        var set = Set((defaults.string(forKey: key) ?? "").split(separator: ",").map(String.init))
        if set.insert(element).inserted {
            defaults.set(set.sorted().joined(separator: ","), forKey: key)
        }
        return set
    }
}
