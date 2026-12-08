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
}

struct SurvivalTrade: Codable, Hashable {
    enum Side: String, Codable { case buy, sell }

    /// 約定した足のインデックス
    let index: Int
    let side: Side
    let shares: Int
    let price: Double
}

/// 進行中のゲーム。アプリを閉じても続きから遊べるよう UserDefaults に保存する。
struct SurvivalRun: Codable {
    var cash: Double = SurvivalRules.initialCash
    var shares = 0
    var averageCost: Double = 0
    /// 現在のステージ（1始まり）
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
    /// 直前の操作の結果（「100株を1,234円で買いました」など）
    var lastEvent: SurvivalEvent?

    var stageEnd: Int { stageStart + SurvivalRules.stageDays }
    var remainingDays: Int { stageEnd - day }
    var stagesCleared: Int { isGameOver ? stage - 1 : (isStageFinished ? stage : stage - 1) }
}

enum SurvivalEvent: Codable, Hashable {
    case bought(shares: Int, price: Double)
    case sold(shares: Int, price: Double)
    case insufficientCash
    /// 銘柄を変えた。前の銘柄を明かし、持ち株を決済した損益（持っていなければ nil）も伝える
    case skipped(name: String, ticker: String, settledProfit: Double?)
}

enum SurvivalAction {
    case buy(lots: Int)
    case sell(lots: Int)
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
    static let bestStageKey = "survivalBestStage"
    static let bestAssetsKey = "survivalBestAssets"

    var bestStage: Int { UserDefaults.standard.integer(forKey: Self.bestStageKey) }
    var bestAssets: Double { UserDefaults.standard.double(forKey: Self.bestAssetsKey) }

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
            loadState = .loaded
        } catch {
            loadState = .failed
        }
    }

    // MARK: - 進行

    func startNewRun() {
        guard let market, var next = makeStage(in: market, cash: SurvivalRules.initialCash) else { return }
        next.stage = 1
        run = next
    }

    /// 今のゲームを終えて、すぐに初期資金から新しいゲームを始める（それまでの記録は残す）
    func restartRun() {
        if let run { recordBest(run) }
        run = nil
        startNewRun()
    }

    func abandonRun() {
        if let run { recordBest(run) }
        run = nil
    }

    func nextStage() {
        guard let market, let current = run, current.isStageFinished, !current.isGameOver else { return }
        guard var next = makeStage(in: market, cash: current.cash, excluding: current.ticker) else {
            var over = current
            over.isGameOver = true
            run = over
            recordBest(over)
            return
        }
        next.stage = current.stage + 1
        run = next
    }

    /// ステージの途中で銘柄を変える。持ち株はその日の終値で決済し、
    /// 同じステージ番号のまま新しい銘柄で \(SurvivalRules.stageDays) 営業日をやり直す
    func skipStock() {
        guard let market, let current = run, let stock, !current.isStageFinished else { return }
        let close = stock.close(at: current.day)
        let cashAfterSettle = current.cash + Double(current.shares) * close
        guard var next = makeStage(in: market, cash: cashAfterSettle, excluding: current.ticker) else { return }
        let profit = current.shares > 0 ? (close - current.averageCost) * Double(current.shares) : nil
        next.stage = current.stage
        next.lastEvent = .skipped(name: stock.name, ticker: stock.ticker, settledProfit: profit)
        run = next
    }

    /// 売買（または様子見）して1営業日進める。注文は翌営業日の始値で約定する。
    func perform(_ action: SurvivalAction) {
        guard var run, let stock, !run.isStageFinished, run.day + 1 < stock.count else { return }
        let next = run.day + 1
        let price = stock.open(at: next)
        run.lastEvent = nil

        switch action {
        case .buy(let lots):
            let affordableLots = Int(run.cash / (price * Double(SurvivalRules.lotSize)))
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
        case .hold:
            break
        }

        run.day = next
        let close = stock.close(at: next)
        let assets = run.cash + Double(run.shares) * close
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
    }

    // MARK: - 表示用の値

    func totalAssets(of run: SurvivalRun) -> Double {
        guard let stock else { return run.cash }
        return run.cash + Double(run.shares) * stock.close(at: run.day)
    }

    func maxBuyLots(of run: SurvivalRun) -> Int {
        guard let stock else { return 0 }
        let price = stock.close(at: run.day)
        guard price > 0 else { return 0 }
        return Int(run.cash / (price * Double(SurvivalRules.lotSize)))
    }

    // MARK: - 内部処理

    private func sell(_ shares: Int, at price: Double, index: Int, in run: inout SurvivalRun) {
        run.shares -= shares
        run.cash += price * Double(shares)
        if run.shares == 0 { run.averageCost = 0 }
        run.trades.append(SurvivalTrade(index: index, side: .sell, shares: shares, price: price))
    }

    /// ステージ終了時は持ち株をその日の終値で全て決済する
    private func settle(_ run: inout SurvivalRun, at close: Double) {
        guard run.shares > 0 else { return }
        sell(run.shares, at: close, index: run.day, in: &run)
    }

    /// 100株買える銘柄・期間をランダムに選ぶ
    private func makeStage(in market: SurvivalMarket, cash: Double, excluding ticker: String? = nil) -> SurvivalRun? {
        let minStart = SurvivalRules.historyCount - 1
        for _ in 0..<200 {
            guard let stock = market.stocks.randomElement(), stock.ticker != ticker else { continue }
            let maxStart = stock.count - SurvivalRules.stageDays - 1
            guard maxStart > minStart else { continue }
            let start = Int.random(in: minStart...maxStart)
            guard stock.close(at: start) * Double(SurvivalRules.lotSize) <= cash else { continue }
            var run = SurvivalRun(ticker: stock.ticker, candleCount: stock.count, stageStart: start, day: start)
            run.cash = cash
            run.stageStartAssets = cash
            return run
        }
        return nil
    }

    private func recordBest(_ run: SurvivalRun) {
        let defaults = UserDefaults.standard
        defaults.set(max(bestStage, run.stagesCleared), forKey: Self.bestStageKey)
        defaults.set(max(bestAssets, run.cash), forKey: Self.bestAssetsKey)
    }

    private func save() {
        let defaults = UserDefaults.standard
        if let run, let data = try? JSONEncoder().encode(run) {
            defaults.set(data, forKey: Self.runKey)
        } else {
            defaults.removeObject(forKey: Self.runKey)
        }
    }

    /// データを作り直して銘柄や本数が変わっていたら、保存していたゲームは捨てる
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
