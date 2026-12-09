// Game Center の実績画像を書き出す。全言語で同じ画像を使えるよう、文字は数字と記号だけにする。
// 使い方: リポジトリのルートで `swift AppStoreScreenshots/GameCenter/render_achievements.swift`
// 出力: AppStoreScreenshots/GameCenter/Achievements/<Survival|Quiz>/<実績のrawValue>.png（1024×1024・透過なしの RGB PNG）
// Game Center は実績画像を円形に切り抜いて表示するので、絵は中央の円の中に収める。
import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size: CGFloat = 1024
let center = CGPoint(x: 512, y: 512)

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
    NSColor(calibratedRed: r, green: g, blue: b, alpha: 1)
}

let neonRed = rgb(1.00, 0.25, 0.36)
let neonCyan = rgb(0.23, 0.83, 1.00)
let neonOrange = rgb(1.00, 0.67, 0.20)
let neonMagenta = rgb(0.96, 0.23, 0.76)
let neonGreen = rgb(0.30, 0.95, 0.55)
let neonBlue = rgb(0.35, 0.50, 1.00)
let bronze = rgb(0.85, 0.52, 0.28)
let silver = rgb(0.80, 0.86, 0.95)
let gold = rgb(1.00, 0.80, 0.25)
let platinum = rgb(0.75, 1.00, 0.98)
let gray = rgb(0.55, 0.58, 0.66)

enum Motif {
    /// SF Symbol を中央に大きく置く
    case symbol(String)
    /// 上に小さな SF Symbol、中央に大きな文字（金額や日数）
    case label(String, symbol: String)
}

struct AchievementSpec {
    var folder = "Survival"
    let fileName: String
    let ring: NSColor
    let motif: Motif
    /// リングの外側に付ける星の数（資産の段階の重み）
    var stars = 0
}

let specs: [AchievementSpec] = [
    AchievementSpec(fileName: "firstTrade", ring: neonCyan, motif: .symbol("arrow.left.arrow.right")),
    AchievementSpec(fileName: "firstStageClear", ring: neonCyan, motif: .symbol("flag.checkered")),
    AchievementSpec(fileName: "assets110", ring: bronze, motif: .label("¥1.1M", symbol: "banknote.fill"), stars: 1),
    AchievementSpec(fileName: "assets120", ring: bronze, motif: .label("¥1.2M", symbol: "banknote.fill"), stars: 2),
    AchievementSpec(fileName: "assets150", ring: bronze, motif: .label("¥1.5M", symbol: "banknote.fill"), stars: 3),
    AchievementSpec(fileName: "assets200", ring: silver, motif: .label("¥2M", symbol: "banknote.fill"), stars: 1),
    AchievementSpec(fileName: "assets300", ring: silver, motif: .label("¥3M", symbol: "banknote.fill"), stars: 2),
    AchievementSpec(fileName: "assets500", ring: silver, motif: .label("¥5M", symbol: "banknote.fill"), stars: 3),
    AchievementSpec(fileName: "assets1000", ring: gold, motif: .label("¥10M", symbol: "banknote.fill"), stars: 1),
    AchievementSpec(fileName: "assets2000", ring: gold, motif: .label("¥20M", symbol: "banknote.fill"), stars: 2),
    AchievementSpec(fileName: "assets5000", ring: gold, motif: .label("¥50M", symbol: "banknote.fill"), stars: 3),
    AchievementSpec(fileName: "assets10000", ring: platinum, motif: .label("¥100M", symbol: "crown.fill"), stars: 5),
    AchievementSpec(fileName: "survive100Days", ring: neonGreen, motif: .label("100", symbol: "calendar")),
    AchievementSpec(fileName: "survive300Days", ring: neonGreen, motif: .label("300", symbol: "calendar")),
    AchievementSpec(fileName: "stageGain10", ring: neonRed, motif: .label("+10%", symbol: "chart.line.uptrend.xyaxis")),
    AchievementSpec(fileName: "marginUnlock", ring: neonOrange, motif: .symbol("lock.open.fill")),
    AchievementSpec(fileName: "shortProfit", ring: neonBlue, motif: .symbol("chart.line.downtrend.xyaxis")),
    AchievementSpec(fileName: "signalProfit", ring: neonMagenta, motif: .symbol("sparkles")),
    AchievementSpec(fileName: "gameOver", ring: gray, motif: .symbol("door.left.hand.open")),
    AchievementSpec(fileName: "comeback", ring: neonOrange, motif: .symbol("arrow.uturn.up")),

    // クイズ・デイリー・初心者モード
    AchievementSpec(folder: "Quiz", fileName: "firstQuiz", ring: neonCyan, motif: .symbol("checkmark.seal.fill")),
    AchievementSpec(folder: "Quiz", fileName: "basicsComplete", ring: neonCyan, motif: .symbol("graduationcap.fill")),
    AchievementSpec(folder: "Quiz", fileName: "streak10", ring: bronze, motif: .label("10", symbol: "bolt.fill"), stars: 1),
    AchievementSpec(folder: "Quiz", fileName: "streak30", ring: silver, motif: .label("30", symbol: "bolt.fill"), stars: 2),
    AchievementSpec(folder: "Quiz", fileName: "streak50", ring: gold, motif: .label("50", symbol: "bolt.fill"), stars: 3),
    AchievementSpec(folder: "Quiz", fileName: "streak100", ring: platinum, motif: .label("100", symbol: "bolt.fill"), stars: 5),
    AchievementSpec(folder: "Quiz", fileName: "perfect10", ring: neonRed, motif: .label("10/10", symbol: "rosette")),
    AchievementSpec(folder: "Quiz", fileName: "perfect30", ring: neonRed, motif: .label("30/30", symbol: "rosette")),
    AchievementSpec(folder: "Quiz", fileName: "perfectExamples", ring: neonMagenta, motif: .symbol("scope")),
    AchievementSpec(folder: "Quiz", fileName: "dailyFirst", ring: neonOrange, motif: .symbol("calendar")),
    AchievementSpec(folder: "Quiz", fileName: "dailyPerfect", ring: neonOrange, motif: .label("5/5", symbol: "calendar")),
    AchievementSpec(folder: "Quiz", fileName: "daily7", ring: neonOrange, motif: .label("7", symbol: "flame.fill"), stars: 1),
    AchievementSpec(folder: "Quiz", fileName: "daily30", ring: neonOrange, motif: .label("30", symbol: "flame.fill"), stars: 3),
    AchievementSpec(folder: "Quiz", fileName: "weaknessUnlock", ring: neonGreen, motif: .symbol("dumbbell.fill")),
    AchievementSpec(folder: "Quiz", fileName: "allPatterns", ring: neonBlue, motif: .symbol("books.vertical.fill")),
]

func withGlow(_ ctx: CGContext, color: NSColor, blur: CGFloat, _ draw: () -> Void) {
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: blur, color: color.withAlphaComponent(0.9).cgColor)
    draw()
    draw()
    ctx.restoreGState()
}

func drawBackground(_ ctx: CGContext, tint: NSColor) {
    let space = CGColorSpaceCreateDeviceRGB()
    let inner = tint.blended(withFraction: 0.82, of: rgb(0.05, 0.06, 0.14)) ?? tint
    let colors = [inner.cgColor, CGColor(red: 0.01, green: 0.01, blue: 0.04, alpha: 1)] as CFArray
    let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1])!
    ctx.drawRadialGradient(
        gradient,
        startCenter: center, startRadius: 0,
        endCenter: center, endRadius: size * 0.62,
        options: [.drawsAfterEndLocation]
    )
}

/// メダルの外枠（二重のネオンリング）
func drawRing(_ ctx: CGContext, color: NSColor) {
    withGlow(ctx, color: color, blur: 34) {
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(18)
        ctx.strokeEllipse(in: CGRect(x: center.x - 400, y: center.y - 400, width: 800, height: 800))
    }
    withGlow(ctx, color: color, blur: 14) {
        ctx.setStrokeColor(color.withAlphaComponent(0.55).cgColor)
        ctx.setLineWidth(5)
        ctx.strokeEllipse(in: CGRect(x: center.x - 355, y: center.y - 355, width: 710, height: 710))
    }
}

func tintedSymbol(_ name: String, color: NSColor) -> NSImage? {
    guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: 300, weight: .bold)) else { return nil }
    return NSImage(size: symbol.size, flipped: false) { rect in
        symbol.draw(in: rect)
        color.set()
        rect.fill(using: .sourceAtop)
        return true
    }
}

/// 縦横どちらも box に収まるように縮めて、中心に置く
func drawSymbol(_ ctx: CGContext, _ name: String, color: NSColor, in box: CGSize, centeredAt point: CGPoint) {
    guard let image = tintedSymbol(name, color: color) else {
        fatalError("SF Symbol が見つからない: \(name)")
    }
    let scale = min(box.width / image.size.width, box.height / image.size.height)
    let w = image.size.width * scale, h = image.size.height * scale
    withGlow(ctx, color: color, blur: 40) {
        image.draw(in: CGRect(x: point.x - w / 2, y: point.y - h / 2, width: w, height: h))
    }
}

func drawLabel(_ ctx: CGContext, _ text: String, color: NSColor, centerY: CGFloat, maxWidth: CGFloat) {
    var pointSize: CGFloat = 230
    var attributed: NSAttributedString
    repeat {
        let font = NSFont.systemFont(ofSize: pointSize, weight: .black)
        attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.white])
        pointSize -= 4
    } while attributed.size().width > maxWidth && pointSize > 40
    let s = attributed.size()
    withGlow(ctx, color: color, blur: 26) {
        attributed.draw(at: CGPoint(x: center.x - s.width / 2, y: centerY - s.height / 2))
    }
}

/// リングの下側に並べる星
func drawStars(_ ctx: CGContext, count: Int, color: NSColor) {
    guard count > 0 else { return }
    let spacing: CGFloat = 70
    let startX = center.x - spacing * CGFloat(count - 1) / 2
    for i in 0..<count {
        drawSymbol(ctx, "star.fill", color: color, in: CGSize(width: 54, height: 54),
                   centeredAt: CGPoint(x: startX + spacing * CGFloat(i), y: 245))
    }
}

func render(_ spec: AchievementSpec, to url: URL) throws {
    guard let ctx = CGContext(
        data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else { throw NSError(domain: "render", code: 1) }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

    drawBackground(ctx, tint: spec.ring)
    drawRing(ctx, color: spec.ring)
    switch spec.motif {
    case .symbol(let name):
        drawSymbol(ctx, name, color: spec.ring, in: CGSize(width: 430, height: 400), centeredAt: center)
    case .label(let text, let symbol):
        drawSymbol(ctx, symbol, color: spec.ring, in: CGSize(width: 170, height: 150),
                   centeredAt: CGPoint(x: center.x, y: 700))
        drawLabel(ctx, text, color: spec.ring, centerY: spec.stars > 0 ? 470 : 450, maxWidth: 560)
    }
    drawStars(ctx, count: spec.stars, color: spec.ring)

    NSGraphicsContext.restoreGraphicsState()

    guard let image = ctx.makeImage(),
          let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { throw NSError(domain: "render", code: 2) }
    CGImageDestinationAddImage(destination, image, [kCGImagePropertyDPIWidth: 72, kCGImagePropertyDPIHeight: 72] as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { throw NSError(domain: "render", code: 3) }
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .appendingPathComponent("AppStoreScreenshots/GameCenter/Achievements")
for spec in specs {
    let directory = root.appendingPathComponent(spec.folder)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let url = directory.appendingPathComponent("\(spec.fileName).png")
    try render(spec, to: url)
    print("wrote \(url.path)")
}
