import SwiftUI

/// チャートの下に、サインの出た日と売買した日を印で並べる（チャートと同じ横位置）
struct SurvivalMarkerStrip: View {
    let window: ClosedRange<Int>
    let signals: [SurvivalMarket.Signal]
    let market: SurvivalMarket
    let trades: [SurvivalTrade]
    /// false のときはサインの印を同じ色にして、上昇/下落を見せない
    var revealsDirection = true

    var body: some View {
        Canvas { context, size in
            let slot = size.width / CGFloat(window.count)
            func x(_ index: Int) -> CGFloat { CGFloat(index - window.lowerBound) * slot + slot / 2 }

            for signal in signals {
                let color = !revealsDirection ? Color.orange
                    : (market.patterns[signal.pattern].isBullish ? SurvivalView.upColor : SurvivalView.downColor)
                let r: CGFloat = 2.5
                context.fill(
                    Path(ellipseIn: CGRect(x: x(signal.index) - r, y: 2, width: r * 2, height: r * 2)),
                    with: .color(color.opacity(0.7))
                )
            }
            for trade in trades where window.contains(trade.index) {
                let cx = x(trade.index)
                var path = Path()
                if trade.side == .buy {
                    path.move(to: CGPoint(x: cx, y: size.height - 8))
                    path.addLine(to: CGPoint(x: cx - 4, y: size.height))
                    path.addLine(to: CGPoint(x: cx + 4, y: size.height))
                } else {
                    path.move(to: CGPoint(x: cx, y: size.height))
                    path.addLine(to: CGPoint(x: cx - 4, y: size.height - 8))
                    path.addLine(to: CGPoint(x: cx + 4, y: size.height - 8))
                }
                path.closeSubpath()
                context.fill(path, with: .color(trade.side == .buy ? SurvivalView.upColor : SurvivalView.downColor))
            }
        }
        .accessibilityHidden(true)
    }
}
