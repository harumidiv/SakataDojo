import Foundation
import Observation

/// サバイバルモードのルール
enum SurvivalRules {
    static let initialCash: Double = 1_000_000
    /// 総資産がこれを下回ったらゲームオーバー（初期資金の半分）
    static let gameOverLine: Double = 500_000
    static let lotSize = 100
    /// 1ステージで進める営業日数
    static let stageDays = 30
    /// ステージ開始時点で見えている過去の足の本数
    static let historyCount = 60
    /// 信用取引で建てられる建玉の上限（総資産に対する倍率）
    static let marginLeverage = 3.3
}

struct SurvivalTrade: Codable, Hashable {
    enum Side: String, Codable { case buy, sell }

    /// 約定した足のインデックス
    let index: Int
    let side: Side
    let shares: Int
    let price: Double
    /// 信用取引の約定か（このプロパティが無い保存データも読めるよう Optional）
    var isMargin: Bool? = nil
}

/// 進行中のゲーム。アプリを閉じても続きから遊べるよう UserDefaults に保存する。
struct SurvivalRun: Codable {
    var cash: Double = SurvivalRules.initialCash
    var shares = 0
    var averageCost: Double = 0
    /// 何銘柄目か（1始まり）。画面には出していない
    var stage = 1
    var ticker: String
    /// 遊んでいる銘柄の足の本数。データを作り直して変わっていたら、保存したゲームは使えない
    var candleCount: Int
    var stageStart: Int
    /// いま見えている最後の足のインデックス
    var day: Int
    var stageStartAssets: Double = SurvivalRules.initialCash
    var trades: [SurvivalTrade] = []
    var isStageFinished = false
    var isGameOver = false
    /// 広告を見てサインの答え（パターン名）を解放したか。銘柄が変わると新しい SurvivalRun になるので自然に戻る
    /// （このプロパティが無い保存データも読めるよう Optional にしている）
    var answersUnlocked: Bool?
    /// 信用取引の建玉。プラスが買建、マイナスが売建（空売り）。保存データに無ければ 0
    var marginPosition: Int?
    /// 信用建玉の平均約定単価
    var marginAverage: Double?
    /// 直前の操作の結果（「100株を1,234円で買いました」など）
    var lastEvent: SurvivalEvent?
    /// 銘柄ごとに振る ID。結果画面の効果音を同じ結果で鳴らし直さない判定に使う（保存データに無ければ nil）
    var stageID: String?

    var marginShares: Int {
        get { marginPosition ?? 0 }
        set { marginPosition = newValue == 0 ? nil : newValue }
    }

    var marginCost: Double {
        get { marginAverage ?? 0 }
        set { marginAverage = newValue == 0 ? nil : newValue }
    }

    /// 信用建玉の評価損益（売建は値下がりで利益）
    func marginProfit(at price: Double) -> Double {
        Double(marginShares) * (price - marginCost)
    }

    /// ある値段で評価した総資産（現金＋現物の評価額＋信用の評価損益）
    func equity(at price: Double) -> Double {
        cash + Double(shares) * price + marginProfit(at: price)
    }

    /// その値段であと何株ぶん信用で新しく建てられるか（100株単位に切り捨て）
    func marginOpenableShares(at price: Double) -> Int {
        guard price > 0 else { return 0 }
        let limit = Int(equity(at: price) * SurvivalRules.marginLeverage / price) / SurvivalRules.lotSize * SurvivalRules.lotSize
        return max(0, limit - abs(marginShares))
    }

    /// これまでの銘柄で進めた営業日数の合計（このプロパティが無い保存データも読めるよう Optional）
    var pastDays: Int?

    /// ゲームオーバーのあとに始めたゲームか（実績「再起」の判定用。保存データに無ければ nil）
    var startedAfterGameOver: Bool?
    /// 陽のサインが出た日に買った値段（実績「サインに従って利益」の判定用）。買いの持ち株・建玉が無くなったら消す
    var signalLongPrice: Double?
    /// 陰のサインが出た日に空売りした値段。売建が無くなったら消す
    var signalShortPrice: Double?

    /// このゲームを始めてから進めた営業日数の合計（今の銘柄の分も含む）
    var totalDays: Int { (pastDays ?? 0) + (day - stageStart) }

    var stageEnd: Int { stageStart + SurvivalRules.stageDays }
    var remainingDays: Int { stageEnd - day }
}

enum SurvivalEvent: Codable, Hashable {
    case bought(shares: Int, price: Double)
    case sold(shares: Int, price: Double)
    case insufficientCash
    case marginBought(shares: Int, price: Double)
    case marginSold(shares: Int, price: Double)
    case insufficientMargin
    /// 銘柄を変えた。前の銘柄を明かし、持ち株を決済した損益（持っていなければ nil）も伝える
    case skipped(name: String, ticker: String, settledProfit: Double?)
    /// 100株買える銘柄が1つも無く、続けられなくなった（ゲームオーバーの理由）
    case noAffordableStock
}

enum SurvivalAction {
    case buy(lots: Int)
    case sell(lots: Int)
    /// 信用買い（売建があれば先に買い戻す）
    case marginBuy(lots: Int)
    /// 空売り（買建があれば先に返済売りする）
    case marginSell(lots: Int)
    case hold
}

@MainActor
@Observable
final class SurvivalGame {
    enum LoadState {
        case idle, loading, loaded, failed
    }

    private(set) var loadState: LoadState = .idle
    private(set) var market: SurvivalMarket?
    private(set) var run: SurvivalRun? {
        didSet { save() }
    }

    private static let runKey = "survivalRunData"
    /// 信用取引を解放したか（リワード広告を1回見たら以降ずっと使える）
    static let marginUnlockedKey = "survivalMarginUnlocked"
    static let bestAssetsKey = "survivalBestAssets"
    /// 最高資産に届くまでに進めた通算の営業日数
    static let bestAssetsDaysKey = "survivalBestAssetsDays"

    var bestAssets: Double { UserDefaults.standard.double(forKey: Self.bestAssetsKey) }

    /// false なら進行中のゲームを保存しない（プレビュー用）
    private let persists: Bool

    init(persists: Bool = true) {
        self.persists = persists
    }

#if DEBUG
    /// プレビュー用：好きな相場データと進行状態のゲームを作る。保存はしない
    static func preview(market: SurvivalMarket, run: SurvivalRun?) -> SurvivalGame {
        let game = SurvivalGame(persists: false)
        game.market = market
        game.run = run
        game.loadState = .loaded
        return game
    }
#endif

    var stock: SurvivalMarket.Stock? {
        guard let run else { return nil }
        return market?.stock(ticker: run.ticker)
    }

    func loadIfNeeded() async {
        guard loadState == .idle || loadState == .failed else { return }
        loadState = .loading
        do {
            let market = try await Task.detached(priority: .userInitiated) {
                try SurvivalMarket.loadFromBundle()
            }.value
            self.market = market
            restoreRun(in: market)
#if DEBUG
            configureScreenshotRunIfNeeded(in: market)
#endif
            earnPastAchievements()
            loadState = .loaded
        } catch {
            loadState = .failed
        }
    }

    // MARK: - 進行

    func startNewRun() {
        let afterGameOver = run?.isGameOver == true
        startNewRun(afterGameOver: afterGameOver)
    }

    private func startNewRun(afterGameOver: Bool) {
        guard let market, var next = makeStage(in: market, cash: SurvivalRules.initialCash) else { return }
        next.stage = 1
        next.startedAfterGameOver = afterGameOver ? true : nil
        run = next
    }

    /// 今のゲームを終えて、すぐに初期資金から新しいゲームを始める（それまでの記録は残す）
    func restartRun() {
        // 途中でやめるときは、持ち株・信用建玉を今日の終値で評価した総資産を記録する
        if let run { recordBest(assets: totalAssets(of: run), days: run.totalDays) }
        let afterGameOver = run?.isGameOver == true
        run = nil
        startNewRun(afterGameOver: afterGameOver)
    }

    /// 途中で抜けてタイトルに戻るとき、持ち株・信用建玉を今日の終値で評価した総資産を最高資産として記録する
    /// （ゲームは続きから再開できる。決済済みのゲームはステージ終了時に記録済み）
    func recordCurrentAssets() {
        guard let run, !run.isStageFinished else { return }
        recordBest(assets: totalAssets(of: run), days: run.totalDays)
    }

    /// 次の銘柄へ進む。新しい銘柄が始まったら true を返す
    @discardableResult
    func nextStage() -> Bool {
        guard let market, let current = run, current.isStageFinished, !current.isGameOver else { return false }
        // 100株買える銘柄が1つも無いときは、それ以上続けられないのでゲームオーバーにする
        guard var next = makeStage(in: market, cash: current.cash, excluding: current.ticker) else {
            var over = current
            over.isGameOver = true
            over.lastEvent = .noAffordableStock
            run = over
            recordBest(over)
            earn(.gameOver)
            return false
        }
        next.stage = current.stage + 1
        next.pastDays = current.totalDays
        next.startedAfterGameOver = current.startedAfterGameOver
        run = next
        return true
    }

    /// この銘柄の取引が終わるまで、サインのパターン名を見られるようにする
    func unlockAnswers() {
        guard var run, !run.isStageFinished else { return }
        run.answersUnlocked = true
        self.run = run
    }

    /// ステージの途中で銘柄を変える。持ち株はその日の終値で決済し、
    /// 同じステージ番号のまま新しい銘柄で \(SurvivalRules.stageDays) 営業日をやり直す
    /// 新しい銘柄が始まったら true を返す（買える銘柄が無ければ今の銘柄のまま false）
    @discardableResult
    func skipStock() -> Bool {
        guard let market, let current = run, let stock, !current.isStageFinished else { return false }
        let close = stock.close(at: current.day)
        let cashAfterSettle = current.equity(at: close)
        guard var next = makeStage(in: market, cash: cashAfterSettle, excluding: current.ticker) else { return false }
        let hasPosition = current.shares > 0 || current.marginShares != 0
        let profit = hasPosition
            ? (close - current.averageCost) * Double(current.shares) + current.marginProfit(at: close)
            : nil
        // 銘柄を変えると今日の終値で決済されるので、その決済も利益の実績に数える
        if current.shares > 0 || current.marginShares > 0 {
            checkLongClose(at: close, in: current)
        }
        if current.marginShares < 0 {
            checkShortClose(at: close, cost: current.marginCost, in: current)
        }
        next.stage = current.stage
        next.pastDays = current.totalDays
        next.startedAfterGameOver = current.startedAfterGameOver
        next.lastEvent = .skipped(name: stock.name, ticker: stock.ticker, settledProfit: profit)
        run = next
        return true
    }

    /// 売買（または様子見）して1営業日進める。注文は翌営業日の始値で約定する。
    func perform(_ action: SurvivalAction) {
        guard var run, let stock, !run.isStageFinished, run.day + 1 < stock.count else { return }
        let next = run.day + 1
        let price = stock.open(at: next)
        let tradeCount = run.trades.count
        // 今日（見えている最後の足）に出たサインの向き。注文は翌営業日の始値で約定する
        let todaySignals = stock.signals(in: run.day...run.day)
        let hasBullishSignal = todaySignals.contains { market?.patterns[$0.pattern].isBullish == true }
        let hasBearishSignal = todaySignals.contains { market?.patterns[$0.pattern].isBullish == false }
        run.lastEvent = nil

        switch action {
        case .buy(let lots):
            // 信用の損失で現金がマイナスになっていることがあるので 0 未満にしない
            let affordableLots = max(0, Int(run.cash / (price * Double(SurvivalRules.lotSize))))
            let filledLots = min(lots, affordableLots)
            if filledLots > 0 {
                let shares = filledLots * SurvivalRules.lotSize
                run.averageCost = (run.averageCost * Double(run.shares) + price * Double(shares))
                    / Double(run.shares + shares)
                run.shares += shares
                run.cash -= price * Double(shares)
                run.trades.append(SurvivalTrade(index: next, side: .buy, shares: shares, price: price))
                run.lastEvent = .bought(shares: shares, price: price)
            } else {
                run.lastEvent = .insufficientCash
            }
        case .sell(let lots):
            let shares = min(lots * SurvivalRules.lotSize, run.shares)
            if shares > 0 {
                sell(shares, at: price, index: next, in: &run)
                run.lastEvent = .sold(shares: shares, price: price)
            }
        case .marginBuy(let lots):
            let filled = marginTrade(lots * SurvivalRules.lotSize, at: price, index: next, in: &run)
            run.lastEvent = filled > 0 ? .marginBought(shares: filled, price: price) : .insufficientMargin
        case .marginSell(let lots):
            let filled = marginTrade(-lots * SurvivalRules.lotSize, at: price, index: next, in: &run)
            run.lastEvent = filled > 0 ? .marginSold(shares: filled, price: price) : .insufficientMargin
        case .hold:
            break
        }

        if run.trades.count > tradeCount { earn(.firstTrade) }
        // 実際に買いの建玉を新しく持ったときだけ、サインに従って買った値段として覚える
        // （信用買いで売建を買い戻しただけのときは含めない）
        switch run.lastEvent {
        case .bought:
            if hasBullishSignal, run.signalLongPrice == nil { run.signalLongPrice = price }
        case .marginBought:
            if hasBullishSignal, run.marginShares > 0, run.signalLongPrice == nil {
                run.signalLongPrice = price
            }
        case .marginSold:
            if hasBearishSignal, run.marginShares < 0, run.signalShortPrice == nil {
                run.signalShortPrice = price
            }
        default:
            break
        }

        run.day = next
        let close = stock.close(at: next)
        let assets = run.equity(at: close)
        if assets < SurvivalRules.gameOverLine {
            settle(&run, at: close)
            run.isStageFinished = true
            run.isGameOver = true
        } else if run.day >= run.stageEnd || run.day + 1 >= stock.count {
            settle(&run, at: close)
            run.isStageFinished = true
        }
        self.run = run
        if run.isStageFinished { recordBest(run) }
        checkAchievements(after: run, assets: assets)
    }

    // MARK: - 表示用の値

    func totalAssets(of run: SurvivalRun) -> Double {
        guard let stock else { return run.cash }
        return run.equity(at: stock.close(at: run.day))
    }

    /// 今日の終値で見積もった、信用で新しく建てられる100株単位の数
    func marginOpenLots(of run: SurvivalRun) -> Int {
        guard let stock else { return 0 }
        return run.marginOpenableShares(at: stock.close(at: run.day)) / SurvivalRules.lotSize
    }

    /// 今日の終値で見積もった信用余力（あと建てられる金額）
    func marginBuyingPower(of run: SurvivalRun) -> Double {
        guard let stock else { return 0 }
        let close = stock.close(at: run.day)
        return max(0, run.equity(at: close) * SurvivalRules.marginLeverage - Double(abs(run.marginShares)) * close)
    }

    func maxBuyLots(of run: SurvivalRun) -> Int {
        guard let stock else { return 0 }
        let price = stock.close(at: run.day)
        guard price > 0 else { return 0 }
        return max(0, Int(run.cash / (price * Double(SurvivalRules.lotSize))))
    }

    // MARK: - 内部処理

    private func sell(_ shares: Int, at price: Double, index: Int, in run: inout SurvivalRun) {
        checkLongClose(at: price, in: run)
        run.shares -= shares
        run.cash += price * Double(shares)
        if run.shares == 0 { run.averageCost = 0 }
        clearSignalPricesIfFlat(&run)
        run.trades.append(SurvivalTrade(index: index, side: .sell, shares: shares, price: price))
    }

    /// 信用の注文。delta がプラスなら買い、マイナスなら売り。
    /// 反対向きの建玉があれば先に決済し、残りは余力の範囲で新しく建てる。約定した株数を返す
    private func marginTrade(_ delta: Int, at price: Double, index: Int, in run: inout SurvivalRun) -> Int {
        guard delta != 0 else { return 0 }
        let direction = delta > 0 ? 1 : -1
        var remaining = abs(delta)
        var filled = 0

        if run.marginShares * direction < 0 {
            let closing = min(remaining, abs(run.marginShares))
            let closedSigned = run.marginShares > 0 ? closing : -closing
            if closedSigned > 0 {
                checkLongClose(at: price, in: run)
            } else {
                checkShortClose(at: price, cost: run.marginCost, in: run)
            }
            run.cash += Double(closedSigned) * (price - run.marginCost)
            run.marginShares += direction * closing
            if run.marginShares == 0 { run.marginCost = 0 }
            clearSignalPricesIfFlat(&run)
            remaining -= closing
            filled += closing
        }

        if remaining > 0 {
            let opening = min(remaining, run.marginOpenableShares(at: price))
            if opening > 0 {
                let held = abs(run.marginShares)
                run.marginCost = (run.marginCost * Double(held) + price * Double(opening)) / Double(held + opening)
                run.marginShares += direction * opening
                filled += opening
            }
        }

        if filled > 0 {
            run.trades.append(SurvivalTrade(
                index: index, side: direction > 0 ? .buy : .sell, shares: filled, price: price, isMargin: true
            ))
        }
        return filled
    }

    /// ステージ終了時は持ち株と信用建玉をその日の終値で全て決済する
    private func settle(_ run: inout SurvivalRun, at close: Double) {
        if run.shares > 0 {
            sell(run.shares, at: close, index: run.day, in: &run)
        }
        if run.marginShares != 0 {
            _ = marginTrade(-run.marginShares, at: close, index: run.day, in: &run)
        }
    }

    /// 100株買える銘柄・期間をランダムに選ぶ。買える開始日が1つでもある銘柄があれば必ず選べる
    /// （資金が少ないと、ランダムに何回か選ぶだけでは買える銘柄に当たらないことがあるため）
    private func makeStage(in market: SurvivalMarket, cash: Double, excluding ticker: String? = nil) -> SurvivalRun? {
        let minStart = SurvivalRules.historyCount - 1
        let maxLotPrice = cash / Double(SurvivalRules.lotSize)
        for stock in market.stocks.shuffled() where stock.ticker != ticker {
            let maxStart = stock.count - SurvivalRules.stageDays - 1
            guard maxStart > minStart else { continue }
            let affordable = (minStart...maxStart).filter { stock.close(at: $0) <= maxLotPrice }
            guard let start = affordable.randomElement() else { continue }
            var run = SurvivalRun(ticker: stock.ticker, candleCount: stock.count, stageStart: start, day: start)
            run.stageID = UUID().uuidString
            run.cash = cash
            run.stageStartAssets = cash
            return run
        }
        return nil
    }

    // MARK: - 実績

    /// 取った実績（UserDefaults に保存したもの）
    static var earnedAchievements: Set<SurvivalAchievement> {
        SurvivalAchievement.decode(UserDefaults.standard.string(forKey: SurvivalAchievement.storageKey) ?? "")
    }

    /// 実績を取ったことを保存する。Game Center へは ContentView が保存内容の変化を見て送る
    func earn(_ achievement: SurvivalAchievement) {
        guard persists else { return }
        var earned = Self.earnedAchievements
        guard earned.insert(achievement).inserted else { return }
        UserDefaults.standard.set(SurvivalAchievement.encode(earned), forKey: SurvivalAchievement.storageKey)
    }

    /// 1営業日進めたあとの状態で、資産・日数・取引終了・ゲームオーバーの実績を見る
    private func checkAchievements(after run: SurvivalRun, assets: Double) {
        if run.isGameOver {
            earn(.gameOver)
            return
        }
        for tier in SurvivalAchievement.assetTiers where assets >= tier.assets {
            earn(tier.achievement)
        }
        if run.totalDays >= 100 { earn(.survive100Days) }
        if run.totalDays >= 300 { earn(.survive300Days) }
        if run.startedAfterGameOver == true, assets > SurvivalRules.initialCash { earn(.comeback) }
        if run.isStageFinished {
            earn(.firstStageClear)
            if run.cash >= run.stageStartAssets * 1.1 { earn(.stageGain10) }
        }
    }

    /// 買いの持ち株・建玉を決済するとき：陽のサインの日に買った値段より高ければ実績
    private func checkLongClose(at price: Double, in run: SurvivalRun) {
        if let entry = run.signalLongPrice, price > entry { earn(.signalProfit) }
    }

    /// 売建を買い戻すとき：売った値段より安ければ空売りの実績、陰のサインの日に売った値段より安ければサインの実績
    private func checkShortClose(at price: Double, cost: Double, in run: SurvivalRun) {
        if price < cost { earn(.shortProfit) }
        if let entry = run.signalShortPrice, price < entry { earn(.signalProfit) }
    }

    private func clearSignalPricesIfFlat(_ run: inout SurvivalRun) {
        if run.shares == 0, run.marginShares <= 0 { run.signalLongPrice = nil }
        if run.marginShares >= 0 { run.signalShortPrice = nil }
    }

    /// 実績を入れる前の記録からも取れる分（最高資産の段階・信用の解放）をさかのぼって付ける
    private func earnPastAchievements() {
        let best = bestAssets
        for tier in SurvivalAchievement.assetTiers where best >= tier.assets {
            earn(tier.achievement)
        }
        if UserDefaults.standard.bool(forKey: Self.marginUnlockedKey) { earn(.marginUnlock) }
    }

    /// 決済が終わった（取引終了・ゲームオーバー）ゲームの資産を記録する
    private func recordBest(_ run: SurvivalRun) {
        recordBest(assets: run.cash, days: run.totalDays)
    }

    /// 最高資産を更新したときだけ、その資産と、そこまでにかかった通算の営業日数を残す
    private func recordBest(assets: Double, days: Int) {
        guard persists, assets > bestAssets else { return }
        let defaults = UserDefaults.standard
        defaults.set(assets, forKey: Self.bestAssetsKey)
        defaults.set(days, forKey: Self.bestAssetsDaysKey)
    }

    private func save() {
        guard persists else { return }
        let defaults = UserDefaults.standard
        if let run, let data = try? JSONEncoder().encode(run) {
            defaults.set(data, forKey: Self.runKey)
        } else {
            defaults.removeObject(forKey: Self.runKey)
        }
    }

    /// データを作り直して銘柄や本数が変わっていたら、保存していたゲームは捨てる
#if DEBUG
    /// App Store 用の撮影（`--screenshot-state=survival` / `survival-play`）では、
    /// 毎回同じ銘柄・同じ日（上昇サインが出た日・100株保有中）の画面にする
    private func configureScreenshotRunIfNeeded(in market: SurvivalMarket) {
        let states = ["--screenshot-state=survival", "--screenshot-state=survival-play"]
        guard ProcessInfo.processInfo.arguments.contains(where: states.contains) else { return }
        for stock in market.stocks.sorted(by: { $0.ticker < $1.ticker }) {
            for signal in stock.signals where market.patterns[signal.pattern].isBullish {
                let start = signal.index - 8
                guard start >= SurvivalRules.historyCount - 1,
                      start + SurvivalRules.stageDays < stock.count else { continue }
                let buyPrice = stock.close(at: start + 3)
                guard buyPrice * 100 <= SurvivalRules.initialCash * 0.6 else { continue }
                var run = SurvivalRun(ticker: stock.ticker, candleCount: stock.count, stageStart: start, day: signal.index)
                run.shares = 100
                run.averageCost = buyPrice
                run.cash = SurvivalRules.initialCash - buyPrice * 100
                run.trades = [SurvivalTrade(index: start + 3, side: .buy, shares: 100, price: buyPrice)]
                run.answersUnlocked = true
                run.lastEvent = .bought(shares: 100, price: buyPrice)
                self.run = run
                return
            }
        }
    }
#endif

    private func restoreRun(in market: SurvivalMarket) {
        guard let data = UserDefaults.standard.data(forKey: Self.runKey),
              let saved = try? JSONDecoder().decode(SurvivalRun.self, from: data),
              let stock = market.stock(ticker: saved.ticker),
              saved.candleCount == stock.count,
              saved.stageStart >= SurvivalRules.historyCount - 1,
              saved.day < stock.count else {
            run = nil
            return
        }
        run = saved
    }
}
