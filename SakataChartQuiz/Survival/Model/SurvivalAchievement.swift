import Foundation

/// サバイバルモードの Game Center 実績。
/// ID は App Store Connect で作る実績の ID と完全に一致させること（AppStoreScreenshots/GameCenter/Achievements/README.md）。
/// 点数・隠し実績かどうか・表示名や説明文は App Store Connect 側で設定し、アプリには持たない。
enum SurvivalAchievement: String, CaseIterable {
    /// 初めて取引する
    case firstTrade
    /// 初めて1銘柄を30営業日やり切る（ゲームオーバーにならずに）
    case firstStageClear
    /// 総資産（持ち株・信用の建玉はその日の終値で評価）が各金額以上になる
    case assets110
    case assets120
    case assets150
    case assets200
    case assets300
    case assets500
    case assets1000
    case assets2000
    case assets5000
    case assets10000
    /// 1つのゲームで、ゲームオーバーにならずに通算100営業日・300営業日を進める
    case survive100Days
    case survive300Days
    /// 1銘柄の30営業日で、始めたときより資産を10%以上増やす
    case stageGain10
    /// 信用取引を解放する
    case marginUnlock
    /// 空売りした建玉を、売った値段より安く買い戻して利益を出す
    case shortProfit
    /// 陽のサインが出た日に買う／陰のサインが出た日に空売りし、その建玉で利益を出す
    case signalProfit
    /// 総資産が50万円を割ってゲームオーバーになる（隠し実績）
    case gameOver
    /// ゲームオーバーのあと、再スタートしたゲームで総資産を100万円より増やす
    case comeback

    var gameCenterID: String { "sakatadojo.achievement.survival.\(rawValue)" }

    /// 資産の段階と、その金額（円）
    static let assetTiers: [(achievement: SurvivalAchievement, assets: Double)] = [
        (.assets110, 1_100_000),
        (.assets120, 1_200_000),
        (.assets150, 1_500_000),
        (.assets200, 2_000_000),
        (.assets300, 3_000_000),
        (.assets500, 5_000_000),
        (.assets1000, 10_000_000),
        (.assets2000, 20_000_000),
        (.assets5000, 50_000_000),
        (.assets10000, 100_000_000),
    ]

    /// 取った実績を UserDefaults に保存するキー。値は rawValue をカンマでつないだ文字列
    /// （@AppStorage でそのまま監視して Game Center へ送れるよう、文字列で持つ）
    static let storageKey = "survivalAchievements"

    static func decode(_ stored: String) -> Set<SurvivalAchievement> {
        Set(stored.split(separator: ",").compactMap { SurvivalAchievement(rawValue: String($0)) })
    }

    static func encode(_ achievements: Set<SurvivalAchievement>) -> String {
        allCases.filter(achievements.contains).map(\.rawValue).joined(separator: ",")
    }
}
