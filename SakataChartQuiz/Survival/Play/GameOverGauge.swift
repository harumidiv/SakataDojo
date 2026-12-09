import SwiftUI

/// ゲームオーバーラインまでの余裕を示す細いバー
struct GameOverGauge: View {
    let assets: Double

    var body: some View {
        let ratio = (assets - SurvivalRules.gameOverLine) / (SurvivalRules.initialCash - SurvivalRules.gameOverLine)
        let clamped = min(max(ratio, 0), 1)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.15))
                Capsule()
                    .fill(clamped < 0.3 ? Color.red : (clamped < 0.6 ? Color.orange : Color.green))
                    .frame(width: geo.size.width * clamped)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("ゲームオーバーまでの余裕")
        .accessibilityValue(clamped.formatted(.percent.precision(.fractionLength(0))))
    }
}
