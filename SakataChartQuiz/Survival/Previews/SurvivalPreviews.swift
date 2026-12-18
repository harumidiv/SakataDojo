#if DEBUG
import SwiftUI

/// サバイバル画面のプレビュー。アプリ同梱の相場データは読まず、1銘柄ぶんの小さなデータをここで作る。
/// 信用の解放状態と最高資産はプレビューごとの保存先に入れるので、本番の保存データとは混ざらない。
@MainActor
private enum SurvivalPreviewData {
    /// 120本の日足。サインは 70本目（上昇）と 80本目（下落）に置く
    static let market: SurvivalMarket = {
        let count = 120
        var days: [Int32] = []
        var opens: [Int32] = [], highs: [Int32] = [], lows: [Int32] = [], closes: [Int32] = []
        var volumes: [Int32] = []
        var day: Int32 = 18_267 // 2020-01-06（月）
        var seed: UInt32 = 7
        func random() -> Double {
            seed = seed &* 1_103_515_245 &+ 12_345
            return Double(seed >> 16 & 0x7FFF) / Double(0x7FFF)
        }
        var price = 3_200.0
        for i in 0..<count {
            let open = price
            let drift = sin(Double(i) / 9) * 18
            let close = max(500, open + drift + (random() - 0.5) * 60)
            let high = max(open, close) + random() * 25
            let low = min(open, close) - random() * 25
            days.append(day)
            // 土日を飛ばす
            day += (i % 5 == 4) ? 3 : 1
            opens.append(Int32(open * 10))
            highs.append(Int32(high * 10))
            lows.append(Int32(low * 10))
            closes.append(Int32(close * 10))
            volumes.append(Int32(200_000 + random() * 400_000))
            price = close
        }
        let stock = SurvivalMarket.Stock(
            ticker: "1234",
            name: "プレビュー自動車",
            days: days,
            opens: opens, highs: highs, lows: lows, closes: closes, volumes: volumes,
            signals: [
                SurvivalMarket.Signal(index: 70, pattern: 0),
                SurvivalMarket.Signal(index: 80, pattern: 1),
            ]
        )
        return SurvivalMarket(
            patterns: [
                SurvivalMarket.PatternInfo(id: "明けの明星", isBullish: true),
                SurvivalMarket.PatternInfo(id: "宵の明星", isBullish: false),
            ],
            stocks: [stock]
        )
    }()

    static var stock: SurvivalMarket.Stock { market.stocks[0] }

    static let stageStart = SurvivalRules.historyCount

    /// stageStart から days 営業日進めたゲーム
    static func run(days: Int = 10, cash: Double? = nil) -> SurvivalRun {
        var run = SurvivalRun(
            ticker: stock.ticker,
            candleCount: stock.count,
            stageStart: stageStart,
            day: stageStart + days
        )
        if let cash {
            run.cash = cash
        }
        return run
    }

    static func price(at index: Int) -> Double { stock.close(at: index) }

    /// 画面を作る。marginUnlocked と bestAssets はこのプレビュー専用の保存先に入れる
    static func view(
        run: SurvivalRun?,
        showsTitle: Bool,
        tradeMode: SurvivalTradeMode = .cash,
        marginUnlocked: Bool = false,
        bestAssets: Double = 0,
        bestAssetsDays: Int = 0,
        rank: GameCenterManager.Rank? = nil
    ) -> some View {
        let store = UserDefaults(suiteName: "SurvivalPreview-\(UUID().uuidString)")!
        store.set(marginUnlocked, forKey: SurvivalGame.marginUnlockedKey)
        store.set(bestAssets, forKey: SurvivalGame.bestAssetsKey)
        store.set(bestAssetsDays, forKey: SurvivalGame.bestAssetsDaysKey)
        return SurvivalView(
            preview: SurvivalGame.preview(market: market, run: run),
            showsTitle: showsTitle,
            tradeMode: tradeMode,
            store: store,
            adRemoval: AdRemovalSubscription(),
            rank: rank
        )
    }
}

// MARK: - タイトル

#Preview("タイトル：未プレイ") {
    SurvivalPreviewData.view(run: nil, showsTitle: true)
}

#Preview("タイトル：ゲームの途中") {
    var run = SurvivalPreviewData.run(days: 12, cash: 760_000)
    run.shares = 100
    run.averageCost = 3_150
    run.pastDays = 48
    return SurvivalPreviewData.view(
        run: run,
        showsTitle: true,
        bestAssets: 1_240_000,
        bestAssetsDays: 37,
        rank: GameCenterManager.Rank(rank: 128, playerCount: 3_456)
    )
}

#Preview("タイトル：最高資産を更新中") {
    SurvivalPreviewData.view(
        run: SurvivalPreviewData.run(days: 5, cash: 1_320_000),
        showsTitle: true,
        bestAssets: 1_240_000
    )
}

// MARK: - プレイ中

#Preview("プレイ：現物（信用はロック中）") {
    SurvivalPreviewData.view(run: SurvivalPreviewData.run(days: 4), showsTitle: false)
}

#Preview("プレイ：現物で保有中") {
    var run = SurvivalPreviewData.run(days: 6, cash: 680_000)
    run.shares = 100
    run.averageCost = SurvivalPreviewData.price(at: SurvivalPreviewData.stageStart + 2)
    run.lastEvent = .bought(shares: 100, price: run.averageCost)
    return SurvivalPreviewData.view(run: run, showsTitle: false)
}

#Preview("プレイ：信用（建玉なし）") {
    SurvivalPreviewData.view(
        run: SurvivalPreviewData.run(days: 4),
        showsTitle: false,
        tradeMode: .margin,
        marginUnlocked: true
    )
}

#Preview("プレイ：信用で売建") {
    var run = SurvivalPreviewData.run(days: 8)
    let entry = SurvivalPreviewData.price(at: SurvivalPreviewData.stageStart + 5)
    run.marginShares = -300
    run.marginCost = entry
    run.lastEvent = .marginSold(shares: 300, price: entry)
    return SurvivalPreviewData.view(run: run, showsTitle: false, tradeMode: .margin, marginUnlocked: true)
}

#Preview("プレイ：信用で買建") {
    var run = SurvivalPreviewData.run(days: 8)
    let entry = SurvivalPreviewData.price(at: SurvivalPreviewData.stageStart + 5)
    run.marginShares = 300
    run.marginCost = entry
    run.lastEvent = .marginBought(shares: 300, price: entry)
    return SurvivalPreviewData.view(run: run, showsTitle: false, tradeMode: .margin, marginUnlocked: true)
}

#Preview("プレイ：サイン出現（答えは隠す）") {
    // 70本目に上昇サインを置いている
    SurvivalPreviewData.view(run: SurvivalPreviewData.run(days: 10), showsTitle: false)
}

#Preview("プレイ：サイン出現（答えを表示）") {
    var run = SurvivalPreviewData.run(days: 10)
    run.answersUnlocked = true
    return SurvivalPreviewData.view(run: run, showsTitle: false)
}

#Preview("プレイ：iPhone SE の大きさ・信用で売建", traits: .fixedLayout(width: 375, height: 667)) {
    var run = SurvivalPreviewData.run(days: 10)
    run.marginShares = -300
    run.marginCost = SurvivalPreviewData.price(at: SurvivalPreviewData.stageStart + 5)
    return SurvivalPreviewData.view(run: run, showsTitle: false, tradeMode: .margin, marginUnlocked: true)
}

// MARK: - 結果

#Preview("結果：取引終了") {
    let start = SurvivalPreviewData.stageStart
    var run = SurvivalPreviewData.run(days: SurvivalRules.stageDays, cash: 1_086_400)
    run.trades = [
        SurvivalTrade(index: start + 3, side: .buy, shares: 200, price: SurvivalPreviewData.price(at: start + 3)),
        SurvivalTrade(index: start + 12, side: .sell, shares: 200, price: SurvivalPreviewData.price(at: start + 12)),
        SurvivalTrade(index: start + 18, side: .sell, shares: 300, price: SurvivalPreviewData.price(at: start + 18), isMargin: true),
        SurvivalTrade(index: start + 25, side: .buy, shares: 300, price: SurvivalPreviewData.price(at: start + 25), isMargin: true),
    ]
    run.isStageFinished = true
    return SurvivalPreviewData.view(run: run, showsTitle: false, bestAssets: 1_086_400)
}

#Preview("結果：ゲームオーバー") {
    var run = SurvivalPreviewData.run(days: 14, cash: 482_300)
    run.isStageFinished = true
    run.isGameOver = true
    return SurvivalPreviewData.view(run: run, showsTitle: false, bestAssets: 1_240_000)
}
#endif
