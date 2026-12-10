import SwiftUI

/// 1銘柄の取引終了画面。銘柄名と期間を明かし、損益と出ていたサインを振り返る。
struct SurvivalStageResultView: View {
    let run: SurvivalRun
    let stock: SurvivalMarket.Stock
    let market: SurvivalMarket
    let onNext: () -> Void
    let onRestart: () -> Void
    /// 最後に効果音を鳴らした取引終了。タブを切り替えて戻ったときや「続きから」で同じ結果を開き直したときに鳴らし直さない
    @AppStorage("survivalResultSoundID") private var lastSoundID = ""
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    var body: some View {
        let change = run.cash - run.stageStartAssets
        let range = run.stageStart...run.day
        let chartRange = max(0, run.stageStart - 20)...run.day
        // 初日（stageStart）に出ていたサインもプレイ中に見えて取引できたので含める
        let stageSignals = stock.signals(in: run.stageStart...run.day)

        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text(run.isGameOver ? "ゲームオーバー" : "取引終了")
                        .font(.title.bold())
                        .foregroundStyle(run.isGameOver ? .red : .primary)
                    Text(SurvivalView.signedYen(change))
                        .font(.title2.bold().monospacedDigit())
                        .foregroundStyle(SurvivalView.changeColor(change))
                    Text("総資産 \(SurvivalView.yen(run.cash))・通算\(run.totalDays)営業日")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                    if run.isGameOver, run.lastEvent == .noAffordableStock {
                        Text("資金で100株買える銘柄がなくなったため、ここで終了です")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(stock.name)（\(stock.ticker)）")
                        .font(.headline)
                    Text("\(SurvivalMarket.displayDate(stock.days[range.lowerBound])) 〜 \(SurvivalMarket.displayDate(stock.days[range.upperBound]))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    CandlestickChartView(candles: stock.candles(in: chartRange), dividerIndex: nil)
                        .frame(height: isRegularWidth ? 420 : 200)
                    SurvivalMarkerStrip(window: chartRange, signals: stageSignals, market: market, trades: run.trades)
                        .frame(height: 16)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.06)))

                if !run.trades.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("売買の記録").font(.headline)
                        ForEach(Array(run.trades.enumerated()), id: \.offset) { _, trade in
                            HStack {
                                Text(SurvivalMarket.displayDate(stock.days[trade.index]))
                                    .foregroundStyle(.secondary)
                                    .fixedSize()
                                Text(trade.isMargin == true
                                     ? (trade.side == .buy ? "信用買" : "信用売")
                                     : (trade.side == .buy ? "買い" : "売り"))
                                    .foregroundStyle(trade.side == .buy ? SurvivalView.upColor : SurvivalView.downColor)
                                Spacer()
                                Text("\(trade.shares)株 × \(SurvivalView.price(trade.price))")
                                    .monospacedDigit()
                            }
                            .font(.subheadline)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.06)))
                }

                if !stageSignals.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("この期間に出たサイン").font(.headline)
                        ForEach(Array(stageSignals.enumerated()), id: \.offset) { _, signal in
                            let info = market.patterns[signal.pattern]
                            let after = Self.change(stock: stock, from: signal.index, days: 5)
                            HStack {
                                Text(SurvivalMarket.displayDate(stock.days[signal.index]))
                                    .foregroundStyle(.secondary)
                                    .fixedSize()
                                Text(PatternText.name(for: info.id))
                                    .foregroundStyle(info.isBullish ? SurvivalView.upColor : SurvivalView.downColor)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                Spacer()
                                if let after {
                                    Text("5日後 \(SurvivalView.signedPercent(after))")
                                        .monospacedDigit()
                                        .fixedSize()
                                        .foregroundStyle(SurvivalView.changeColor(after))
                                }
                            }
                            .font(.subheadline)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.06)))
                }
            }
            .frame(maxWidth: 600)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            Group {
                if run.isGameOver {
                    VStack(spacing: 4) {
                        Button(action: onRestart) {
                            Label("\(SurvivalView.yen(SurvivalRules.initialCash))から再スタート", systemImage: "arrow.counterclockwise")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else {
                    Button(action: onNext) {
                        Label("次の銘柄へ", systemImage: "arrow.right")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .frame(maxWidth: 600)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
        }
        .background(Color.secondary.opacity(0.04).ignoresSafeArea())
        .onAppear {
            // 銘柄ごとの ID と、ゲームオーバーかどうかで見分ける（取引終了のあとに買える銘柄が無くゲームオーバーになったときも鳴らす）
            let id = "\(run.stageID ?? "\(run.ticker)-\(run.stageStart)-\(run.totalDays)")-\(run.isGameOver)"
            guard lastSoundID != id else { return }
            lastSoundID = id
            SoundEffectPlayer.shared.play(change >= 0 && !run.isGameOver ? .correct : .wrong)
        }
    }

    /// サインの日の終値から n 営業日後の終値までの変化率（データの外なら nil）
    static func change(stock: SurvivalMarket.Stock, from index: Int, days: Int) -> Double? {
        let target = index + days
        guard target < stock.count else { return nil }
        let base = stock.close(at: index)
        return (stock.close(at: target) - base) / base
    }
}
