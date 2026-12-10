// App Store の検索結果・製品ページヘッダー用の動画を書き出す。
// 使い方: AppStoreScreenshots/PromoVideo/render.sh [--stills] [言語 ...]
// アプリの IdealPatterns.swift（手本チャート）と Models.swift（Candle）を一緒にコンパイルして使う。
import AppKit
import AVFoundation
import CoreGraphics
import Foundation

// MARK: - 仕様（Apple の Creative assets specifications）

struct VideoFormat {
    let name: String
    let width: Int
    let height: Int
    /// アートセーフエリア（Apple の表記どおり、左上原点）
    let safeTopLeft: CGRect

    /// CoreGraphics（左下原点）でのセーフエリア
    var safe: CGRect {
        CGRect(x: safeTopLeft.minX, y: CGFloat(height) - safeTopLeft.maxY,
               width: safeTopLeft.width, height: safeTopLeft.height)
    }
}

let formats = [
    VideoFormat(name: "search_3840x2560", width: 3840, height: 2560,
                safeTopLeft: CGRect(x: 836, y: 765, width: 2168, height: 1030)),
    VideoFormat(name: "header_3840x1646", width: 3840, height: 1646,
                safeTopLeft: CGRect(x: 1097, y: 493, width: 1646, height: 661)),
]

/// ヘッダーの静止画（PNG・透過なし）。セーフエリアは Apple の表記どおり
let imageFormats = [
    VideoFormat(name: "image_header_3840x1646", width: 3840, height: 1646,
                safeTopLeft: CGRect(x: 1097, y: 493, width: 1646, height: 661)),
    VideoFormat(name: "image_universal_5244x2950", width: 5244, height: 2950,
                safeTopLeft: CGRect(x: 1921, y: 660, width: 1402, height: 962)),
]
/// 端末によっては見切れるので、静止画の主役はセーフエリアのさらに内側（この割合）に収める
let imageContentScale: CGFloat = 0.85

let fps: Int32 = 30
/// 動画の長さ（秒）。フォーマットごとに durationFor で決めて、書き出す前に入れる
var duration: Double = 15
var frameCount: Int { Int(duration * Double(fps)) }
/// 検索結果は特徴が5つあるので長めにする（Apple の上限は30秒）
func durationFor(_ format: VideoFormat) -> Double { format.name.hasPrefix("search") ? searchDuration : 15 }
let searchDuration: Double = 20

/// 前景はこの大きさの「設計用の座標」で組み、拡大縮小して画面に置く
let unit = CGSize(width: 2168, height: 1030)
/// 検索結果の動画で、前景が画面の横幅に占める割合（セーフエリアより大きく使う）
let searchContentRatio: CGFloat = 0.92

// MARK: - 言語ごとの文言

struct Copy {
    let hook1: String
    let hook2: String
    let patternsLabel: String
    let bullish: String
    let bearish: String
    let features: [(title: String, subtitle: String)]
    let brand: String
    let tagline: String
    let endFeatures: String
    let titleFont: String?
    let bodyFont: String?
}

let copies: [String: Copy] = [
    "ja": Copy(
        hook1: "酒田五法を",
        hook2: "クイズで学ぶ",
        patternsLabel: "PATTERNS",
        bullish: "上昇サイン",
        bearish: "下落サイン",
        features: [
            ("毎日5問のデイリーチャレンジ", "みんな同じ問題で、連続日数を伸ばそう"),
            ("形を見てパターン名を4択で", "実戦チャートでも基本形でも"),
            ("解説ですぐ分かる", "答えのあとに、その後の値動きも"),
            ("全58パターンを図鑑で復習", "方向別・分類別・名前順で"),
            ("実チャートで仮想トレード", "サインを読んで売買、最高資産を競おう"),
        ],
        brand: "酒田道場",
        tagline: "ローソク足クイズ",
        endFeatures: "58パターン ・ デイリーチャレンジ ・ サバイバル",
        titleFont: "HiraginoSans-W8",
        bodyFont: "HiraginoSans-W6"
    ),
]

// MARK: - 素材

let neonRed = NSColor(calibratedRed: 1.00, green: 0.25, blue: 0.36, alpha: 1)
let neonBlue = NSColor(calibratedRed: 0.25, green: 0.55, blue: 1.00, alpha: 1)
let neonCyan = NSColor(calibratedRed: 0.23, green: 0.83, blue: 1.00, alpha: 1)
let neonOrange = NSColor(calibratedRed: 1.00, green: 0.67, blue: 0.20, alpha: 1)
let neonMagenta = NSColor(calibratedRed: 0.96, green: 0.23, blue: 0.76, alpha: 1)

/// カルーセルで見せるパターン（id, 上昇サインか）
let showcase: [(id: String, bullish: Bool)] = [
    ("三尊", false), ("明けの明星", true), ("三空叩き込み", true), ("赤三兵", true),
    ("宵の明星", false), ("陽の包み線", true), ("上げ三法", true), ("下放れタスキ", false),
    ("流れ星", false), ("逆三尊", true), ("三羽烏", false), ("差し込み線", false),
]

let scriptDirectory = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
let repoRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)

func loadImage(_ path: String) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
}

// MARK: - 乱数（毎回同じ絵になるよう固定の種を使う）

struct SeededRandom {
    var state: UInt64
    mutating func next() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
    }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
}

// MARK: - イージング

func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(max(x, a), b) }
func progress(_ t: Double, _ start: Double, _ end: Double) -> Double { clamp((t - start) / (end - start)) }
func easeOutCubic(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
func easeInCubic(_ x: Double) -> Double { x * x * x }
func easeOutBack(_ x: Double) -> Double {
    let c1 = 1.70158, c3 = c1 + 1
    return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
}

// MARK: - 背景（画面全体。動画の長さでちょうど元の位置に戻るように動かす）

struct Streak {
    let y: Double, length: Double, thickness: Double, laps: Double, phase: Double
    let color: NSColor, alpha: Double
}

struct BackgroundCandle { let open: Double, close: Double, high: Double, low: Double }

final class Background {
    let width: Double, height: Double
    lazy var flow = FlowScene(width: Int(width), height: Int(height))
    let streaks: [Streak]
    let rows: [(y: Double, scale: Double, alpha: Double, laps: Double, candles: [BackgroundCandle])]

    init(width: Int, height: Int) {
        self.width = Double(width); self.height = Double(height)
        var random = SeededRandom(state: 42)
        let palette = [neonCyan, neonMagenta, neonRed, neonOrange, neonCyan]
        streaks = (0..<70).map { _ in
            Streak(
                y: random.range(0, Double(height)),
                length: random.range(200, 1100),
                thickness: random.range(2, 9),
                laps: Double(Int(random.range(2, 7))),
                phase: random.next(),
                color: palette[Int(random.range(0, Double(palette.count)))],
                alpha: random.range(0.25, 0.8)
            )
        }
        rows = [(0.18, 0.75, 0.16, 1), (0.50, 1.0, 0.11, 2), (0.82, 0.6, 0.14, 3)].map { row in
            // 周期的な波の合成で、列の最後と最初がつながる値動きにする
            let count = 48
            var candles: [BackgroundCandle] = []
            var r = SeededRandom(state: UInt64(row.0 * 1000))
            let phases = (0..<3).map { _ in r.range(0, 2 * .pi) }
            func level(_ i: Double) -> Double {
                let x = 2 * .pi * i / Double(count)
                return sin(x + phases[0]) * 0.5 + sin(2 * x + phases[1]) * 0.3 + sin(5 * x + phases[2]) * 0.2
            }
            for i in 0..<count {
                let open = level(Double(i)), close = level(Double(i) + 1)
                let wick = r.range(0.05, 0.18)
                candles.append(BackgroundCandle(open: open, close: close,
                                                high: max(open, close) + wick, low: min(open, close) - wick))
            }
            return (y: row.0, scale: row.1, alpha: row.2, laps: row.3, candles: candles)
        }
    }

    func draw(_ ctx: CGContext, t: Double) {
        let space = CGColorSpaceCreateDeviceRGB()
        let gradient = CGGradient(colorsSpace: space, colors: [
            CGColor(red: 0.06, green: 0.08, blue: 0.19, alpha: 1),
            CGColor(red: 0.01, green: 0.01, blue: 0.04, alpha: 1),
        ] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(gradient,
                               startCenter: CGPoint(x: width / 2, y: height / 2), startRadius: 0,
                               endCenter: CGPoint(x: width / 2, y: height / 2), endRadius: max(width, height) * 0.7,
                               options: [.drawsAfterEndLocation])

        // 左へ流れる方眼
        let cell = height / 10
        let gridShift = (t / duration * 30 * cell).truncatingRemainder(dividingBy: cell)
        ctx.setStrokeColor(neonCyan.withAlphaComponent(0.06).cgColor)
        ctx.setLineWidth(2)
        var x = -gridShift
        while x < width { ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: height)); x += cell }
        var y = 0.0
        while y < height { ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: width, y: y)); y += cell }
        ctx.strokePath()

        // 流れるローソク足（奥行きを出すため列ごとに速さと大きさを変える）
        for row in rows {
            let spacing = 150 * row.scale
            let period = spacing * Double(row.candles.count)
            let shift = (t / duration * row.laps * period).truncatingRemainder(dividingBy: period)
            let amplitude = height * 0.11 * row.scale
            let baseY = height * row.y
            let bodyWidth = spacing * 0.45
            var i = 0
            var cx = -shift
            while cx < width + spacing {
                let c = row.candles[i % row.candles.count]
                let color = (c.close >= c.open ? neonRed : neonBlue).withAlphaComponent(row.alpha)
                ctx.setStrokeColor(color.cgColor)
                ctx.setFillColor(color.cgColor)
                ctx.setLineWidth(4 * row.scale)
                ctx.move(to: CGPoint(x: cx, y: baseY + c.low * amplitude))
                ctx.addLine(to: CGPoint(x: cx, y: baseY + c.high * amplitude))
                ctx.strokePath()
                let top = baseY + max(c.open, c.close) * amplitude
                let bottom = baseY + min(c.open, c.close) * amplitude
                ctx.fill(CGRect(x: cx - bodyWidth / 2, y: bottom, width: bodyWidth, height: max(top - bottom, 4)))
                cx += spacing
                i += 1
            }
        }

        // 高速で走る光の筋
        ctx.setLineCap(.round)
        for s in streaks {
            let lap = width + s.length
            let x = width - ((t / duration * s.laps + s.phase) * lap).truncatingRemainder(dividingBy: lap)
            // 外側のにじみ → 芯の順に重ねて、ぼかしを使わずに光らせる
            for (widthScale, alphaScale) in [(5.0, 0.12), (2.2, 0.3), (1.0, 1.0)] {
                ctx.setStrokeColor(s.color.withAlphaComponent(s.alpha * alphaScale).cgColor)
                ctx.setLineWidth(s.thickness * widthScale)
                ctx.move(to: CGPoint(x: x, y: s.y))
                ctx.addLine(to: CGPoint(x: x + s.length, y: s.y))
                ctx.strokePath()
            }
        }
    }
}

// MARK: - ヘッダー用: 右から左へ流れるチャート（文字やアイコンは置かない）

final class FlowScene {
    struct Row {
        let centerY: Double, spacing: Double, amplitude: Double, laps: Double
        let alpha: Double, glow: Double, lineWidth: Double, showsCloseLine: Bool
        let candles: [BackgroundCandle]
    }
    let width: Double, height: Double
    let rows: [Row]
    let streaks: [Streak]

    init(width: Int, height: Int) {
        self.width = Double(width); self.height = Double(height)
        let H = Double(height)
        func makeCandles(seed: UInt64, count: Int) -> [BackgroundCandle] {
            // 周期的な波の合成で、列の最後と最初がつながる値動きにする（ループの継ぎ目を出さない）
            var r = SeededRandom(state: seed)
            let phases = (0..<4).map { _ in r.range(0, 2 * .pi) }
            // 48本で1つの大きな波になる速さを基準に、本数が増えても値動きの細かさを保つ
            let waves = Double(max(count / 48, 1))
            func level(_ i: Double) -> Double {
                let x = 2 * .pi * i / Double(count)
                // 周波数を整数のまま少しずつずらし、列の中で同じ波の形が繰り返されないようにする
                return sin(waves * x + phases[0]) * 0.45 + sin((2 * waves + 1) * x + phases[1]) * 0.3
                    + sin((5 * waves + 2) * x + phases[2]) * 0.17 + sin((11 * waves + 3) * x + phases[3]) * 0.08
            }
            return (0..<count).map { i in
                // 流れの向きに合わせた実体を、1本ごとに大きさを変えて付ける（たまに逆向きの足も混ぜる）
                let base = level(Double(i) + 0.5)
                let trend = level(Double(i) + 1) - level(Double(i))
                let direction: Double = (trend >= 0) == (r.next() < 0.78) ? 1 : -1
                let size = r.range(0.1, 0.32)
                let open = base - direction * size / 2, close = base + direction * size / 2
                let wick = r.range(0.04, 0.16)
                return BackgroundCandle(open: open, close: close, high: max(open, close) + wick, low: min(open, close) - wick)
            }
        }
        rows = [
            // どの列も動画の長さでちょうど1周させる（途中で同じ並びが繰り返されないように、本数で速さを決める）
            // 奥（上下に小さく暗く、ゆっくり）
            Row(centerY: H * 0.2, spacing: H * 0.045, amplitude: H * 0.07, laps: 1, alpha: 0.4, glow: 0, lineWidth: H * 0.003, showsCloseLine: false, candles: makeCandles(seed: 7, count: 180)),
            Row(centerY: H * 0.8, spacing: H * 0.045, amplitude: H * 0.07, laps: 1, alpha: 0.4, glow: 0, lineWidth: H * 0.003, showsCloseLine: false, candles: makeCandles(seed: 11, count: 240)),
            // 手前（中央に大きく明るく、速く）
            Row(centerY: H * 0.5, spacing: H * 0.1, amplitude: H * 0.24, laps: 1, alpha: 1, glow: H * 0.022, lineWidth: H * 0.006, showsCloseLine: true, candles: makeCandles(seed: 3, count: 120)),
        ]
        var random = SeededRandom(state: 99)
        let palette = [neonCyan, neonMagenta, neonRed, neonOrange, neonCyan, .white]
        streaks = (0..<110).map { _ in
            Streak(y: random.range(0, H), length: random.range(300, 1600), thickness: random.range(2, 8),
                   laps: Double(Int(random.range(8, 17))), phase: random.next(),
                   color: palette[Int(random.range(0, Double(palette.count)))], alpha: random.range(0.3, 0.9))
        }
    }

    func draw(_ ctx: CGContext, t: Double) {
        // 速い光の筋（背景の筋より速く、本数も多い）
        ctx.setLineCap(.round)
        for s in streaks {
            let lap = width + s.length
            let x = width - ((t / duration * s.laps + s.phase) * lap).truncatingRemainder(dividingBy: lap)
            for (widthScale, alphaScale) in [(5.0, 0.1), (2.2, 0.28), (1.0, 1.0)] {
                ctx.setStrokeColor(s.color.withAlphaComponent(s.alpha * alphaScale).cgColor)
                ctx.setLineWidth(s.thickness * widthScale)
                ctx.move(to: CGPoint(x: x, y: s.y))
                ctx.addLine(to: CGPoint(x: x + s.length, y: s.y))
                ctx.strokePath()
            }
        }

        for row in rows {
            let period = row.spacing * Double(row.candles.count)
            let shift = (t / duration * row.laps * period).truncatingRemainder(dividingBy: period)
            // 1秒あたりの移動量。残像の長さに使う
            let speed = row.laps * period / duration
            let bodyWidth = row.spacing * 0.5
            var points: [CGPoint] = []
            var i = 0
            var cx = -shift
            while cx < width + row.spacing {
                if cx > -row.spacing {
                    let c = row.candles[i % row.candles.count]
                    let color = c.close >= c.open ? neonRed : neonBlue
                    let top = row.centerY + max(c.open, c.close) * row.amplitude
                    let bottom = row.centerY + min(c.open, c.close) * row.amplitude
                    let body = CGRect(x: cx - bodyWidth / 2, y: bottom, width: bodyWidth, height: max(top - bottom, row.lineWidth * 2))

                    // 進む向き（左）と逆側に残像を出して、速さを感じさせる
                    for k in 1...3 {
                        let trail = speed * 0.012 * Double(k)
                        ctx.setFillColor(color.withAlphaComponent(row.alpha * 0.12 / Double(k)).cgColor)
                        ctx.fill(body.offsetBy(dx: trail, dy: 0))
                    }
                    ctx.saveGState()
                    if row.glow > 0 { ctx.setShadow(offset: .zero, blur: row.glow, color: color.withAlphaComponent(0.9).cgColor) }
                    ctx.setStrokeColor(color.withAlphaComponent(row.alpha).cgColor)
                    ctx.setLineWidth(row.lineWidth)
                    ctx.move(to: CGPoint(x: cx, y: row.centerY + c.low * row.amplitude))
                    ctx.addLine(to: CGPoint(x: cx, y: row.centerY + c.high * row.amplitude))
                    ctx.strokePath()
                    ctx.setFillColor(color.withAlphaComponent(row.alpha * 0.3).cgColor)
                    ctx.fill(body)
                    ctx.setLineWidth(row.lineWidth * 1.2)
                    ctx.stroke(body.insetBy(dx: row.lineWidth * 0.6, dy: row.lineWidth * 0.6))
                    ctx.restoreGState()
                    points.append(CGPoint(x: cx, y: row.centerY + c.close * row.amplitude))
                }
                cx += row.spacing
                i += 1
            }
            // 終値をつなぐ光の線
            if row.showsCloseLine, points.count > 1 {
                ctx.saveGState()
                ctx.setShadow(offset: .zero, blur: row.glow * 1.2, color: neonCyan.withAlphaComponent(0.9).cgColor)
                ctx.setStrokeColor(neonCyan.withAlphaComponent(0.9).cgColor)
                ctx.setLineWidth(row.lineWidth * 0.9)
                ctx.setLineJoin(.round)
                ctx.addLines(between: points)
                ctx.strokePath()
                ctx.restoreGState()
            }
        }
    }
}

// MARK: - 描画の部品

func makeFont(_ name: String?, _ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    if let name, let f = NSFont(name: name, size: size) { return f }
    return NSFont.systemFont(ofSize: size, weight: weight)
}

func attributed(_ text: String, _ font: NSFont, _ color: NSColor, kern: CGFloat = 0) -> NSAttributedString {
    NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .kern: kern])
}

/// 光彩つきで文字を描く。dx に速度を入れると、進行方向と逆に残像を出す
func drawText(_ ctx: CGContext, _ text: NSAttributedString, at point: CGPoint, glow: NSColor,
              alpha: Double = 1, blurTrail: Double = 0, anchor: CGPoint = CGPoint(x: 0.5, y: 0.5)) {
    guard alpha > 0.001 else { return }
    let size = text.size()
    let origin = CGPoint(x: point.x - size.width * anchor.x, y: point.y - size.height * anchor.y)
    ctx.saveGState()
    ctx.setAlpha(alpha)
    if abs(blurTrail) > 1 {
        for k in stride(from: 4, through: 1, by: -1) {
            ctx.saveGState()
            ctx.setAlpha(alpha * 0.12 * Double(5 - k) / 4)
            text.draw(at: CGPoint(x: origin.x - blurTrail * Double(k) / 4, y: origin.y))
            ctx.restoreGState()
        }
    }
    ctx.setShadow(offset: .zero, blur: 28, color: glow.withAlphaComponent(0.85).cgColor)
    text.draw(at: origin)
    ctx.restoreGState()
}

/// 手本チャートをネオンで描く（rect に収まるよう拡大縮小）
func drawIdealChart(_ ctx: CGContext, id: String, in rect: CGRect, reveal: Double) {
    guard let candles = idealPatternCandles[id], !candles.isEmpty else { return }
    let highs = candles.map(\.high), lows = candles.map(\.low)
    let maxP = highs.max()!, minP = lows.min()!
    let range = max(maxP - minP, 1)
    let slot = rect.width / CGFloat(candles.count)
    let bodyWidth = min(slot * 0.55, 90)
    func y(_ p: Double) -> CGFloat { rect.minY + CGFloat((p - minP) / range) * rect.height }

    // 左から順に描き足して、チャートが走り込んでくるように見せる
    let visible = Double(candles.count) * reveal
    for (i, c) in candles.enumerated() where Double(i) < visible {
        let local = clamp(visible - Double(i))
        let color = c.close >= c.open ? neonRed : neonBlue
        let cx = rect.minX + slot * (CGFloat(i) + 0.5)
        ctx.saveGState()
        ctx.setAlpha(local)
        ctx.setShadow(offset: .zero, blur: 30, color: color.withAlphaComponent(0.9).cgColor)
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(7)
        ctx.move(to: CGPoint(x: cx, y: y(c.low))); ctx.addLine(to: CGPoint(x: cx, y: y(c.high)))
        ctx.strokePath()
        let top = y(max(c.open, c.close)), bottom = y(min(c.open, c.close))
        let body = CGRect(x: cx - bodyWidth / 2, y: bottom, width: bodyWidth, height: max(top - bottom, 8))
        ctx.setFillColor(color.withAlphaComponent(0.3).cgColor)
        ctx.fill(body)
        ctx.setLineWidth(8)
        ctx.stroke(body.insetBy(dx: 4, dy: 4))
        ctx.restoreGState()
    }
}

/// next と mix を渡すと、画面の中だけを next へ切り替える（スマホの枠は動かさない）
func drawPhone(_ ctx: CGContext, screen: CGImage?, next: CGImage? = nil, mix: Double = 0, in rect: CGRect, alpha: Double) {
    guard alpha > 0.001 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let bezel = CGPath(roundedRect: rect, cornerWidth: rect.width * 0.16, cornerHeight: rect.width * 0.16, transform: nil)
    ctx.setShadow(offset: .zero, blur: 60, color: neonCyan.withAlphaComponent(0.7).cgColor)
    ctx.addPath(bezel)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    let screenRect = rect.insetBy(dx: rect.width * 0.035, dy: rect.width * 0.035)
    let screenPath = CGPath(roundedRect: screenRect, cornerWidth: screenRect.width * 0.14,
                            cornerHeight: screenRect.width * 0.14, transform: nil)
    if let screen {
        ctx.saveGState()
        ctx.addPath(screenPath)
        ctx.clip()
        ctx.interpolationQuality = .high
        ctx.draw(screen, in: screenRect)
        if let next, mix > 0.001 {
            ctx.setAlpha(mix)
            ctx.draw(next, in: screenRect)
        }
        ctx.restoreGState()
    }
    ctx.addPath(bezel)
    ctx.setStrokeColor(neonCyan.withAlphaComponent(0.9).cgColor)
    ctx.setLineWidth(6)
    ctx.strokePath()
    ctx.restoreGState()
}

// MARK: - 前景（設計用の座標で描く）

struct Assets {
    let screens: [CGImage?]
    let icon: CGImage?
}

/// パターンのカルーセル（手本チャートと名前を高速で切り替える）
func drawCarousel(_ ctx: CGContext, t: Double, copy: Copy, start: Double, end: Double,
                  chartRect: CGRect, nameCenter: CGPoint, nameMaxWidth: CGFloat, baseNameSize: CGFloat,
                  labelCenter: CGPoint, labelSize: CGFloat, alpha: Double, clip: CGRect? = nil,
                  count: Int = showcase.count, flash: inout Double) {
    guard t >= start && t < end else { return }
    let count = min(count, showcase.count)
    let per = (end - start) / Double(count)
    let index = min(max(Int((t - start) / per), 0), count - 1)
    let within = ((t - start) - Double(index) * per) / per
    let item = showcase[index]
    let enter = easeOutCubic(clamp(within / 0.35))
    let exit = easeInCubic(clamp((within - 0.8) / 0.2))
    let dx = CGFloat(1 - enter) * 500 - CGFloat(exit) * 700
    let titleFont = { (size: CGFloat) in makeFont(copy.titleFont, size, .heavy) }
    let color = item.bullish ? neonRed : neonBlue

    ctx.saveGState()
    // 指定があれば、その枠の中だけに描く（滑り込む途中でセーフエリアからはみ出さないように）
    if let clip { ctx.clip(to: clip) }
    ctx.translateBy(x: dx, y: 0)
    drawIdealChart(ctx, id: item.id, in: chartRect, reveal: easeOutCubic(clamp(within / 0.55)))
    let size = fitSize(item.id, titleFont, maxWidth: nameMaxWidth, base: item.id.count > 6 ? baseNameSize * 140 / 170 : baseNameSize)
    drawText(ctx, attributed(item.id, titleFont(size), .white), at: nameCenter, glow: color,
             alpha: alpha * (1 - exit), blurTrail: Double(dx) * 0.6)
    let label = attributed(item.bullish ? "▲ " + copy.bullish : "▼ " + copy.bearish,
                           makeFont(copy.bodyFont, labelSize, .bold), color)
    drawText(ctx, label, at: labelCenter, glow: color, alpha: alpha * (1 - exit))
    ctx.restoreGState()
    if within < 0.12 { flash = max(flash, 0.06) }
}

/// スマホの高さ（設計用の座標の高さに対する割合）。1 を超えた分はセーフエリアの上下にはみ出す
let phoneHeightRatio: CGFloat = 1.42

func phoneRect(slideIn: Double, slideOut: Double) -> CGRect {
    let h = unit.height
    let phoneHeight = h * phoneHeightRatio
    let phoneWidth = phoneHeight * 1206 / 2622
    let x = unit.width * 0.06 + CGFloat(1 - slideIn) * -900 + CGFloat(slideOut) * -1400
    return CGRect(x: x, y: (h - phoneHeight) / 2, width: phoneWidth, height: phoneHeight)
}

/// 特徴の見出し（番号・タイトル・説明）をスマホの右に出す
func drawFeatureCaption(_ ctx: CGContext, copy: Copy, index: Int, phone: CGRect, enter: Double, exit: Double,
                        titleY: CGFloat, compact: Bool = false) {
    let w = unit.width
    let titleFont = { (size: CGFloat) in makeFont(copy.titleFont, size, .heavy) }
    let alpha = enter * (1 - exit)
    let dx = CGFloat(1 - enter) * 600 - CGFloat(exit) * 600
    let textX = phone.maxX + 120 + dx
    let feature = copy.features[index]
    let titleSize = fitSize(feature.title, titleFont, maxWidth: w - phone.maxX - 160, base: compact ? 100 : 120)
    drawText(ctx, attributed("0\(index + 1)", titleFont(compact ? 70 : 90), neonOrange, kern: 6),
             at: CGPoint(x: textX, y: titleY + (compact ? 110 : unit.height * 0.2)), glow: neonOrange, alpha: alpha, anchor: CGPoint(x: 0, y: 0.5))
    drawText(ctx, attributed(feature.title, titleFont(titleSize), .white),
             at: CGPoint(x: textX, y: titleY), glow: neonCyan, alpha: alpha,
             blurTrail: Double(dx) * 0.8, anchor: CGPoint(x: 0, y: 0.5))
    if !compact {
        drawText(ctx, attributed(feature.subtitle, makeFont(copy.bodyFont, 64, .bold), neonCyan),
                 at: CGPoint(x: textX, y: titleY - unit.height * 0.18), glow: neonCyan, alpha: alpha, anchor: CGPoint(x: 0, y: 0.5))
    }
}

/// 検索結果用の構成（20秒）。アプリの画面が映っていない時間が長いと審査で断られるので、
/// スマホは最初から最後まで同じ位置に出したままにして、画面の中身と右側の文字だけを切り替える。
/// 最初と最後はどちらもホーム画面なので、ループのつなぎ目でも画面が変わらない。
struct SearchScene {
    let start: Double
    /// assets.screens の番号（survivalTitle → survival のように、場面の途中で切り替えるときは2つ）
    let screens: [Int]
    /// 特徴の番号。nil はつかみかエンドカード
    let feature: Int?
}

enum Screen { static let title = 0, pattern = 1, answer = 2, study = 3, survivalTitle = 4, survival = 5 }

let searchScenes = [
    SearchScene(start: 0.0, screens: [Screen.title], feature: nil),           // つかみ
    SearchScene(start: 2.2, screens: [Screen.title], feature: 0),             // デイリーチャレンジ
    SearchScene(start: 4.4, screens: [Screen.pattern], feature: 1),           // 4択
    SearchScene(start: 6.6, screens: [Screen.answer], feature: 2),            // 解説
    SearchScene(start: 8.8, screens: [Screen.study], feature: 3),             // 図鑑（パターンを高速表示）
    SearchScene(start: 12.0, screens: [Screen.survivalTitle, Screen.survival], feature: 4), // サバイバル
    SearchScene(start: 17.0, screens: [Screen.title], feature: nil),          // エンドカード
]
/// サバイバルの場面で、タイトル画面からプレイ画面へ切り替える時刻
let survivalPlayAt = 13.4
/// 画面を切り替えるときのクロスフェードの長さ
let screenFade = 0.25

/// いまスマホに映す画面（切り替えの途中なら次の画面と混ぜる割合も）
func phoneScreen(at t: Double) -> (current: Int, next: Int?, mix: Double) {
    // 画面の並び（時刻, 画面）を作る
    var timeline: [(Double, Int)] = []
    for scene in searchScenes {
        timeline.append((scene.start, scene.screens[0]))
        if scene.screens.count > 1 { timeline.append((survivalPlayAt, scene.screens[1])) }
    }
    let i = timeline.lastIndex(where: { t >= $0.0 }) ?? 0
    let current = timeline[i].1
    if i + 1 < timeline.count {
        let (nextStart, nextScreen) = timeline[i + 1]
        if nextScreen != current && t > nextStart - screenFade {
            return (current, nextScreen, easeOutCubic(progress(t, nextStart - screenFade, nextStart)))
        }
    }
    return (current, nil, 0)
}

/// 検索結果用: スマホの右側に文字を出す（左寄せ）
func drawRightText(_ ctx: CGContext, _ text: NSAttributedString, x: CGFloat, y: CGFloat, glow: NSColor,
                   alpha: Double, trail: Double = 0) {
    drawText(ctx, text, at: CGPoint(x: x, y: y), glow: glow, alpha: alpha, blurTrail: trail, anchor: CGPoint(x: 0, y: 0.5))
}

func drawSearchForeground(_ ctx: CGContext, t: Double, copy: Copy, assets: Assets, flash: inout Double) {
    let w = unit.width, h = unit.height
    let titleFont = { (size: CGFloat) in makeFont(copy.titleFont, size, .heavy) }
    let bodyFont = { (size: CGFloat) in makeFont(copy.bodyFont, size, .bold) }

    // スマホは動かさない（ずっとアプリの画面を見せる）。ゆっくり上下に揺らして止まって見えないようにする
    let bob = CGFloat(sin(2 * .pi * t / duration * 2)) * 10
    let phone = phoneRect(slideIn: 1, slideOut: 0).offsetBy(dx: 0, dy: bob)
    let screen = phoneScreen(at: t)
    drawPhone(ctx, screen: assets.screens[screen.current], next: screen.next.flatMap { assets.screens[$0] },
              mix: screen.mix, in: phone, alpha: 1)

    let index = searchScenes.lastIndex(where: { t >= $0.start }) ?? 0
    let scene = searchScenes[index]
    let end = index + 1 < searchScenes.count ? searchScenes[index + 1].start : duration
    let enter = easeOutCubic(clamp((t - scene.start) / 0.35))
    let exit = easeInCubic(clamp((t - (end - 0.25)) / 0.25))
    let textX = phone.maxX + 120
    let textMax = w - textX - 20
    if index > 0 && t - scene.start < 0.1 { flash = max(flash, 0.08) }

    switch (index, scene.feature) {
    case (0, _):
        // つかみ: 2行の見出しが叩きつけるように出る
        for (text, start, y) in [(copy.hook1, 0.1, h * 0.64), (copy.hook2, 0.4, h * 0.36)] {
            let p = progress(t, start, start + 0.28)
            guard p > 0 else { continue }
            let scale = 1.5 - 0.5 * easeOutBack(p)
            let size = fitSize(copy.hook1 + "　", titleFont, maxWidth: textMax, base: 230) * CGFloat(scale)
            let dx = -CGFloat(exit) * 600
            drawRightText(ctx, attributed(text, titleFont(size), .white), x: textX + dx, y: y, glow: neonCyan,
                          alpha: clamp(p * 3) * (1 - exit), trail: Double(-dx))
            if t >= start + 0.22 && t < start + 0.4 { flash = max(flash, 0.2 * (1 - progress(t, start + 0.22, start + 0.4))) }
        }
    case (_, .some(let feature)) where feature == 3:
        // 図鑑: 見出しを上に置き、その下でパターンを高速に切り替える
        drawFeatureCaption(ctx, copy: copy, index: feature, phone: phone, enter: enter, exit: exit,
                           titleY: h * 0.83, compact: true)
        let panelWidth = w - textX - 40
        let carouselStart = scene.start + 0.4, carouselEnd = end - 0.25
        drawCarousel(ctx, t: t, copy: copy, start: carouselStart, end: carouselEnd,
                     chartRect: CGRect(x: textX, y: h * 0.06, width: panelWidth * 0.48, height: h * 0.6),
                     nameCenter: CGPoint(x: textX + panelWidth * 0.75, y: h * 0.42),
                     nameMaxWidth: panelWidth * 0.5, baseNameSize: 130,
                     labelCenter: CGPoint(x: textX + panelWidth * 0.75, y: h * 0.25), labelSize: 56,
                     alpha: clamp(progress(t, carouselStart, carouselStart + 0.2)) * (1 - exit),
                     clip: CGRect(x: textX - 60, y: 0, width: w - textX + 60, height: h * 0.7), count: 8, flash: &flash)
    case (_, .some(let feature)) where feature == 4:
        // サバイバル: 見出しのあと、プレイ画面に切り替わったら「サインが出たら売買」を順に出す
        drawFeatureCaption(ctx, copy: copy, index: feature, phone: phone, enter: enter, exit: exit, titleY: h * 0.62)
        let steps: [(String, NSColor)] = [
            ("💡 サインが出現", neonOrange), ("▲ 買う", neonRed), ("▼ 売る", neonBlue),
        ]
        // 3つ並べて横幅に収まる大きさにする（右端に余白を残す）
        let gap: CGFloat = 60
        var stepSize: CGFloat = 84
        while stepSize > 40 && steps.map({ attributed($0.0, bodyFont(stepSize), .white).size().width }).reduce(0, +)
                + gap * CGFloat(steps.count - 1) > textMax - 80 { stepSize -= 2 }
        var x = textX
        for (k, step) in steps.enumerated() {
            let start = survivalPlayAt + 0.2 + Double(k) * 0.35
            let p = easeOutBack(progress(t, start, start + 0.35))
            let text = attributed(step.0, bodyFont(stepSize), step.1)
            drawRightText(ctx, text, x: x, y: h * 0.2 + CGFloat(1 - p) * -60, glow: step.1,
                          alpha: clamp(progress(t, start, start + 0.2)) * (1 - exit))
            x += text.size().width + gap
        }
    case (_, .some(let feature)):
        drawFeatureCaption(ctx, copy: copy, index: feature, phone: phone, enter: enter, exit: exit, titleY: h * 0.5)
    default:
        drawSearchEndCard(ctx, t: t, copy: copy, assets: assets, textX: textX, textMax: textMax,
                          start: scene.start, flash: &flash)
    }
}

/// 検索結果用のエンドカード（スマホの右にアイコンとアプリ名。最後は消えて、冒頭のつかみにつながる）
func drawSearchEndCard(_ ctx: CGContext, t: Double, copy: Copy, assets: Assets, textX: CGFloat, textMax: CGFloat,
                       start: Double, flash: inout Double) {
    let h = unit.height
    let titleFont = { (size: CGFloat) in makeFont(copy.titleFont, size, .heavy) }
    let bodyFont = { (size: CGFloat) in makeFont(copy.bodyFont, size, .bold) }
    let appear = easeOutBack(progress(t, start, start + 0.45))
    let vanish = easeInCubic(progress(t, duration - 0.45, duration - 0.05))
    let alpha = clamp(progress(t, start, start + 0.25)) * (1 - vanish)
    let iconSize = h * 0.3 * CGFloat(0.6 + 0.4 * appear)
    let iconRect = CGRect(x: textX, y: h * 0.74 - iconSize / 2, width: iconSize, height: iconSize)
    if let icon = assets.icon {
        ctx.saveGState()
        ctx.setAlpha(alpha)
        ctx.setShadow(offset: .zero, blur: 50, color: neonMagenta.withAlphaComponent(0.8).cgColor)
        let path = CGPath(roundedRect: iconRect, cornerWidth: iconSize * 0.22, cornerHeight: iconSize * 0.22, transform: nil)
        ctx.addPath(path); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.addPath(path); ctx.clip()
        ctx.draw(icon, in: iconRect)
        ctx.restoreGState()
    }
    let brandX = textX + h * 0.3 + 60
    drawRightText(ctx, attributed(copy.brand, titleFont(fitSize(copy.brand, titleFont, maxWidth: textMax - h * 0.3 - 60, base: 200)), .white),
                  x: brandX, y: h * 0.74, glow: neonCyan, alpha: alpha, trail: (1 - appear) * 300)
    drawRightText(ctx, attributed(copy.tagline, bodyFont(100), neonCyan, kern: 6), x: textX, y: h * 0.45,
                  glow: neonCyan, alpha: alpha * clamp(progress(t, start + 0.25, start + 0.5)))
    drawRightText(ctx, attributed(copy.endFeatures, bodyFont(fitSize(copy.endFeatures, bodyFont, maxWidth: textMax, base: 64)), neonOrange),
                  x: textX, y: h * 0.25, glow: neonOrange,
                  alpha: alpha * clamp(progress(t, start + 0.4, start + 0.7)))
    if t >= start && t < start + 0.2 { flash = max(flash, 0.18 * (1 - progress(t, start, start + 0.2))) }
}

/// 横幅に収まる文字サイズを返す
func fitSize(_ text: String, _ font: (CGFloat) -> NSFont, maxWidth: CGFloat, base: CGFloat) -> CGFloat {
    var size = base
    while size > 20 && attributed(text, font(size), .white).size().width > maxWidth { size -= 4 }
    return size
}

// MARK: - ヘッダーの静止画

/// セーフエリアの外を飾る大きなネオンのローソク足（左は下がる陰線、右は上がる陽線）
func drawSideCandles(_ ctx: CGContext, format: VideoFormat) {
    let safe = format.safe
    let canvasWidth = CGFloat(format.width)
    for side in [-1.0, 1.0] {
        let rising = side > 0
        let count = 5
        let areaLeft = rising ? safe.maxX + safe.height * 0.25 : safe.height * 0.25
        let areaRight = rising ? canvasWidth - safe.height * 0.25 : safe.minX - safe.height * 0.25
        let areaWidth = areaRight - areaLeft
        guard areaWidth > 0 else { continue }
        let slot = areaWidth / CGFloat(count)
        let bodyWidth = min(slot * 0.45, safe.height * 0.12)
        let bottom = safe.midY - safe.height * 0.55, top = safe.midY + safe.height * 0.55
        let color = rising ? neonRed : neonBlue
        for i in 0..<count {
            let step = CGFloat(i) / CGFloat(count - 1)
            let progressY = rising ? step : 1 - step
            let cx = areaLeft + slot * (CGFloat(i) + 0.5)
            let lowBody = bottom + (top - bottom) * progressY * 0.7
            let highBody = lowBody + (top - bottom) * 0.22
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: safe.height * 0.05, color: color.withAlphaComponent(0.9).cgColor)
            ctx.setStrokeColor(color.withAlphaComponent(0.75).cgColor)
            ctx.setLineWidth(safe.height * 0.012)
            ctx.move(to: CGPoint(x: cx, y: lowBody - safe.height * 0.06))
            ctx.addLine(to: CGPoint(x: cx, y: highBody + safe.height * 0.06))
            ctx.strokePath()
            let body = CGRect(x: cx - bodyWidth / 2, y: lowBody, width: bodyWidth, height: highBody - lowBody)
            ctx.setFillColor(color.withAlphaComponent(0.22).cgColor)
            ctx.fill(body)
            ctx.setLineWidth(safe.height * 0.014)
            ctx.stroke(body.insetBy(dx: safe.height * 0.007, dy: safe.height * 0.007))
            ctx.restoreGState()
        }
    }
}

/// ヘッダーの静止画の主役（アイコン・アプリ名・ひとことで伝える価値）を box の中に収める。
/// box が横長ならアイコンと文字を横に並べ、縦長気味なら縦に積む
func drawHeaderImageForeground(_ ctx: CGContext, copy: Copy, assets: Assets, box: CGRect) {
    let titleFont = { (size: CGFloat) in makeFont(copy.titleFont, size, .heavy) }
    let bodyFont = { (size: CGFloat) in makeFont(copy.bodyFont, size, .bold) }
    let headline = copy.hook1 + copy.hook2
    let horizontal = box.width / box.height >= 1.8

    func drawIcon(_ rect: CGRect) {
        guard let icon = assets.icon else { return }
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: rect.width * 0.12, color: neonMagenta.withAlphaComponent(0.8).cgColor)
        let path = CGPath(roundedRect: rect, cornerWidth: rect.width * 0.22, cornerHeight: rect.width * 0.22, transform: nil)
        ctx.addPath(path); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.addPath(path); ctx.clip()
        ctx.draw(icon, in: rect)
        ctx.restoreGState()
    }

    if horizontal {
        let iconSize = box.height * 0.8
        let gap = box.height * 0.12
        let textMax = box.width - iconSize - gap
        let brand = attributed(copy.brand, titleFont(fitSize(copy.brand, titleFont, maxWidth: textMax, base: box.height * 0.3)), .white)
        let head = attributed(headline, titleFont(fitSize(headline, titleFont, maxWidth: textMax, base: box.height * 0.15)), neonCyan)
        let features = attributed(copy.endFeatures, bodyFont(fitSize(copy.endFeatures, bodyFont, maxWidth: textMax, base: box.height * 0.08)), neonOrange)
        let textWidth = max(brand.size().width, head.size().width, features.size().width)
        let groupX = box.midX - (iconSize + gap + textWidth) / 2
        drawIcon(CGRect(x: groupX, y: box.midY - iconSize / 2, width: iconSize, height: iconSize))
        let textX = groupX + iconSize + gap
        drawText(ctx, brand, at: CGPoint(x: textX, y: box.midY + box.height * 0.2), glow: neonCyan, anchor: CGPoint(x: 0, y: 0.5))
        drawText(ctx, head, at: CGPoint(x: textX, y: box.midY - box.height * 0.08), glow: neonCyan, anchor: CGPoint(x: 0, y: 0.5))
        drawText(ctx, features, at: CGPoint(x: textX, y: box.midY - box.height * 0.29), glow: neonOrange, anchor: CGPoint(x: 0, y: 0.5))
    } else {
        let iconSize = box.height * 0.42
        let brand = attributed(copy.brand, titleFont(fitSize(copy.brand, titleFont, maxWidth: box.width, base: box.height * 0.17)), .white)
        let head = attributed(headline, titleFont(fitSize(headline, titleFont, maxWidth: box.width, base: box.height * 0.09)), neonCyan)
        let features = attributed(copy.endFeatures, bodyFont(fitSize(copy.endFeatures, bodyFont, maxWidth: box.width, base: box.height * 0.055)), neonOrange)
        let gap = box.height * 0.04
        let heights = [iconSize, brand.size().height, head.size().height, features.size().height]
        let total = heights.reduce(0, +) + gap * 3
        var y = box.midY + total / 2
        drawIcon(CGRect(x: box.midX - iconSize / 2, y: y - iconSize, width: iconSize, height: iconSize))
        y -= iconSize + gap
        for (text, glow) in [(brand, neonCyan), (head, neonCyan), (features, neonOrange)] {
            let h = text.size().height
            drawText(ctx, text, at: CGPoint(x: box.midX, y: y - h / 2), glow: glow)
            y -= h + gap
        }
    }
}

// MARK: - 1コマの描画

func renderFrame(_ ctx: CGContext, format: VideoFormat, background: Background, t: Double, copy: Copy, assets: Assets) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    background.draw(ctx, t: t)
    if format.name.hasPrefix("header") {
        background.flow.draw(ctx, t: t)
        NSGraphicsContext.restoreGraphicsState()
        return
    }
    let isImage = format.name.hasPrefix("image")
    if isImage { drawSideCandles(ctx, format: format) }

    // 文字が読みやすいよう、セーフエリアの裏だけ背景を暗く沈める（外側の動きはそのまま見せる）
    let safe = format.safe
    let dim = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        CGColor(red: 0.01, green: 0.01, blue: 0.04, alpha: 0.78),
        CGColor(red: 0.01, green: 0.01, blue: 0.04, alpha: 0),
    ] as CFArray, locations: [0.35, 1])!
    ctx.saveGState()
    ctx.translateBy(x: safe.midX, y: safe.midY)
    ctx.scaleBy(x: 1, y: safe.height / safe.width)
    // 検索結果の動画は前景を画面いっぱいに広げるので、暗くする範囲も広げる
    let dimScale: CGFloat = isImage ? 1 : searchContentRatio * CGFloat(format.width) / safe.width
    ctx.drawRadialGradient(dim, startCenter: .zero, startRadius: 0, endCenter: .zero,
                           endRadius: safe.width * 0.72 * dimScale, options: [])
    ctx.restoreGState()

    if isImage {
        // 静止画は、セーフエリアのさらに内側の範囲に主役を収める（端末による見切れ対策）
        let box = safe.insetBy(dx: safe.width * (1 - imageContentScale) / 2, dy: safe.height * (1 - imageContentScale) / 2)
        drawHeaderImageForeground(ctx, copy: copy, assets: assets, box: box)
        NSGraphicsContext.restoreGraphicsState()
        return
    }
    // 検索結果の動画は、セーフエリアではなく画面の横幅いっぱい（searchContentRatio）に前景を広げる
    let content = CGRect(x: 0, y: 0, width: format.width, height: format.height)
    let scale = content.width * searchContentRatio / unit.width
    ctx.saveGState()
    ctx.translateBy(x: content.midX - unit.width * scale / 2, y: content.midY - unit.height * scale / 2)
    ctx.scaleBy(x: scale, y: scale)
    var flash = 0.0
    drawSearchForeground(ctx, t: t, copy: copy, assets: assets, flash: &flash)
    ctx.restoreGState()

    if flash > 0 {
        ctx.setFillColor(NSColor.white.withAlphaComponent(flash).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: format.width, height: format.height))
    }
    NSGraphicsContext.restoreGraphicsState()
}

// MARK: - 書き出し

func writeStills(format: VideoFormat, language: String, copy: Copy, assets: Assets, to directory: URL) throws {
    let background = Background(width: format.width, height: format.height)
    let times = format.name.hasPrefix("search") ? [1.0, 3.3, 5.5, 7.7, 10.4, 12.8, 13.35, 15.5, 18.5, 19.96]
        : [0.0, 5.0, 14.96]
    for t in times {
        guard let ctx = CGContext(data: nil, width: format.width, height: format.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { continue }
        renderFrame(ctx, format: format, background: background, t: t, copy: copy, assets: assets)
        // セーフエリアの枠を重ねて、はみ出していないか確かめられるようにする
        ctx.setStrokeColor(NSColor.yellow.cgColor)
        ctx.setLineWidth(6)
        ctx.stroke(format.safe)
        let url = directory.appendingPathComponent("\(format.name)_\(language)_t\(String(format: "%04.1f", t)).png")
        let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(dest)
        print("still \(url.lastPathComponent)")
    }
}

func writeVideo(format: VideoFormat, language: String, copy: Copy, assets: Assets, to url: URL) throws {
    try? FileManager.default.removeItem(at: url)
    let background = Background(width: format.width, height: format.height)

    for codec in [AVVideoCodecType.h264, .hevc] {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        var compression: [String: Any] = [
            // GitHub の1ファイル100MBの上限に収まるよう、3840×2560（20秒）は 36Mbps にする
            AVVideoAverageBitRateKey: format.height > 2000 ? 36_000_000 : 45_000_000,
            AVVideoMaxKeyFrameIntervalKey: Int(fps),
            AVVideoExpectedSourceFrameRateKey: Int(fps),
        ]
        if codec == .h264 { compression[AVVideoProfileLevelKey] = AVVideoProfileLevelH264HighAutoLevel }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: codec,
            AVVideoWidthKey: format.width,
            AVVideoHeightKey: format.height,
            AVVideoCompressionPropertiesKey: compression,
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: format.width,
            kCVPixelBufferHeightKey as String: format.height,
        ])
        guard writer.canAdd(input) else { continue }
        writer.add(input)
        guard writer.startWriting() else {
            print("\(codec.rawValue) は使えないため次の形式を試します: \(writer.error?.localizedDescription ?? "")")
            try? FileManager.default.removeItem(at: url)
            continue
        }
        writer.startSession(atSourceTime: .zero)

        var failed = false
        for frame in 0..<frameCount {
            while !input.isReadyForMoreMediaData { usleep(2000) }
            guard let pool = adaptor.pixelBufferPool else { failed = true; break }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
            guard let buffer else { failed = true; break }
            CVPixelBufferLockBaseAddress(buffer, [])
            let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: format.width, height: format.height,
                                bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            renderFrame(ctx, format: format, background: background, t: Double(frame) / Double(fps), copy: copy, assets: assets)
            CVPixelBufferUnlockBaseAddress(buffer, [])
            if !adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: fps)) {
                print("フレーム \(frame) の書き込みに失敗: \(writer.error?.localizedDescription ?? "")")
                failed = true
                break
            }
            if frame % 90 == 0 { print("  \(format.name) \(language) \(frame)/\(frameCount)") }
        }
        input.markAsFinished()
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        if !failed && writer.status == .completed {
            print("wrote \(url.path) (\(codec.rawValue))")
            return
        }
        print("\(codec.rawValue) での書き出しに失敗: \(writer.error?.localizedDescription ?? "")")
        try? FileManager.default.removeItem(at: url)
    }
    throw NSError(domain: "promo", code: 1, userInfo: [NSLocalizedDescriptionKey: "動画を書き出せませんでした"])
}

/// ヘッダーの静止画を書き出す。確認用に、セーフエリアと主役の範囲の枠を重ねた画像も別に出す
func writeHeaderImages(language: String, copy: Copy, assets: Assets, to directory: URL, previewDirectory: URL) throws {
    for format in imageFormats {
        let background = Background(width: format.width, height: format.height)
        for preview in [false, true] {
            guard let ctx = CGContext(data: nil, width: format.width, height: format.height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else { continue }
            renderFrame(ctx, format: format, background: background, t: 3.3, copy: copy, assets: assets)
            if preview {
                ctx.setLineWidth(6)
                ctx.setStrokeColor(NSColor.yellow.cgColor)
                ctx.stroke(format.safe)
                ctx.setStrokeColor(NSColor.green.cgColor)
                ctx.stroke(format.safe.insetBy(dx: format.safe.width * (1 - imageContentScale) / 2,
                                               dy: format.safe.height * (1 - imageContentScale) / 2))
            }
            let base = String(format.name.dropFirst("image_".count))
            let url = preview ? previewDirectory.appendingPathComponent("\(base)_preview.png")
                              : directory.appendingPathComponent("\(base).png")
            let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
            CGImageDestinationAddImage(dest, ctx.makeImage()!, [kCGImagePropertyDPIWidth: 72, kCGImagePropertyDPIHeight: 72] as CFDictionary)
            CGImageDestinationFinalize(dest)
            print("wrote \(url.path)")
        }
    }
}

// MARK: - 実行

var arguments = Array(CommandLine.arguments.dropFirst())
let stillsOnly = arguments.contains("--stills")
let imagesOnly = arguments.contains("--images")
arguments.removeAll { $0.hasPrefix("--") }
let shotsDirectory = ProcessInfo.processInfo.environment["SHOTS_DIR"] ?? repoRoot.appendingPathComponent("AppStoreScreenshots/PromoVideo/shots").path
let outputDirectory = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OUTPUT_DIR"]
    ?? repoRoot.appendingPathComponent("AppStoreScreenshots/PromoVideo/output").path)
let languages = arguments.isEmpty ? ["ja"] : arguments

for language in languages {
    guard let copy = copies[language] else { print("文言がありません: \(language)"); continue }
    let shots = ProcessInfo.processInfo.environment["SHOTS_DIR"].map { _ in shotsDirectory } ?? "\(shotsDirectory)/\(language)"
    let assets = Assets(
        screens: ["title", "pattern", "answer", "study", "survival_title", "survival"].map { loadImage("\(shots)/\($0).png") },
        icon: loadImage(repoRoot.appendingPathComponent("SakataChartQuiz/Assets.xcassets/AppIcon.appiconset/oneline_neon_icon_1024.png").path)
    )
    if assets.screens.contains(where: { $0 == nil }) { print("アプリ画面の画像が足りません: \(shots)") }
    let directory = outputDirectory.appendingPathComponent(language)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    if imagesOnly {
        // 静止画は小さいのでリポジトリに残す（AppStoreScreenshots/HeaderImage/<言語>/）
        let imageDirectory = repoRoot.appendingPathComponent("AppStoreScreenshots/HeaderImage/\(language)")
        try FileManager.default.createDirectory(at: imageDirectory, withIntermediateDirectories: true)
        try writeHeaderImages(language: language, copy: copy, assets: assets, to: imageDirectory, previewDirectory: directory)
        continue
    }
    // FORMATS=search のように指定すると、その名前で始まるフォーマットだけ書き出す
    let onlyFormats = ProcessInfo.processInfo.environment["FORMATS"]?.split(separator: ",").map(String.init)
    for format in formats where onlyFormats == nil || onlyFormats!.contains(where: { format.name.hasPrefix($0) }) {
        duration = durationFor(format)
        if stillsOnly {
            try writeStills(format: format, language: language, copy: copy, assets: assets, to: directory)
        } else {
            try writeVideo(format: format, language: language, copy: copy, assets: assets,
                           to: directory.appendingPathComponent("\(format.name).mp4"))
        }
    }
}
