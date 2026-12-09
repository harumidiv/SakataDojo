import Foundation

/// サバイバルモード用の実チャートデータ（survival_market.bin）。
/// generate_survival.py が書き出す形式を読む。クイズ用の patterns/*.json とは独立している。
struct SurvivalMarket: Sendable {
    struct PatternInfo: Sendable {
        /// パターンID（PatternCatalog の id と同じ）
        let id: String
        let isBullish: Bool
    }

    struct Signal: Sendable {
        let index: Int
        let pattern: Int
    }

    /// 1銘柄の日足。メモリを抑えるため列ごとに整数で持ち、表示する分だけ Candle に変換する。
    struct Stock: Sendable {
        let ticker: String
        let name: String
        /// 1970-01-01 からの日数
        let days: [Int32]
        /// 価格は 0.1円単位
        let opens: [Int32]
        let highs: [Int32]
        let lows: [Int32]
        let closes: [Int32]
        let volumes: [Int32]
        /// 足のインデックス順に並んでいる
        let signals: [Signal]

        var count: Int { days.count }

        func open(at i: Int) -> Double { Double(opens[i]) / 10 }
        func close(at i: Int) -> Double { Double(closes[i]) / 10 }

        func candle(at i: Int) -> Candle {
            Candle(
                date: SurvivalMarket.dateString(days[i]),
                open: Double(opens[i]) / 10,
                high: Double(highs[i]) / 10,
                low: Double(lows[i]) / 10,
                close: Double(closes[i]) / 10,
                volume: Int(volumes[i])
            )
        }

        func candles(in range: ClosedRange<Int>) -> [Candle] {
            range.map(candle(at:))
        }

        func signals(in range: ClosedRange<Int>) -> [Signal] {
            signals.filter { range.contains($0.index) }
        }
    }

    enum LoadError: Error {
        case missingFile
        case invalidFormat
    }

    static let resourceName = "survival_market"

    let patterns: [PatternInfo]
    let stocks: [Stock]

    func stock(ticker: String) -> Stock? {
        stocks.first { $0.ticker == ticker }
    }

    static func loadFromBundle() throws -> SurvivalMarket {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "bin") else {
            throw LoadError.missingFile
        }
        let compressed = try Data(contentsOf: url)
        let payload = try (compressed as NSData).decompressed(using: .zlib) as Data
        return try decode(payload)
    }

    static func decode(_ data: Data) throws -> SurvivalMarket {
        var reader = ByteReader(bytes: [UInt8](data))
        guard try reader.bytes(4) == Array("SKSV".utf8), try reader.uint32() == 1 else {
            throw LoadError.invalidFormat
        }

        let patternCount = Int(try reader.uint16())
        var patterns: [PatternInfo] = []
        patterns.reserveCapacity(patternCount)
        for _ in 0..<patternCount {
            let name = try reader.string(length: Int(try reader.uint8()))
            patterns.append(PatternInfo(id: name, isBullish: try reader.uint8() == 1))
        }

        let stockCount = Int(try reader.uint32())
        var stocks: [Stock] = []
        stocks.reserveCapacity(stockCount)
        for _ in 0..<stockCount {
            let ticker = try reader.string(length: Int(try reader.uint8()))
            let name = try reader.string(length: Int(try reader.uint16()))
            let count = Int(try reader.uint32())
            let days = try reader.deltaColumn(count: count)
            let opens = try reader.deltaColumn(count: count)
            let highs = try reader.deltaColumn(count: count)
            let lows = try reader.deltaColumn(count: count)
            let closes = try reader.deltaColumn(count: count)
            let volumes = try reader.deltaColumn(count: count)

            let signalCount = Int(try reader.uint32())
            var signals: [Signal] = []
            signals.reserveCapacity(signalCount)
            var index = 0
            for _ in 0..<signalCount {
                index += Int(try reader.uint16())
                let pattern = Int(try reader.uint8())
                guard index < count, pattern < patterns.count else { throw LoadError.invalidFormat }
                signals.append(Signal(index: index, pattern: pattern))
            }

            stocks.append(Stock(
                ticker: ticker, name: name, days: days,
                opens: opens, highs: highs, lows: lows, closes: closes, volumes: volumes,
                signals: signals
            ))
        }
        return SurvivalMarket(patterns: patterns, stocks: stocks)
    }

    // MARK: - 日付

    private static let utc = TimeZone(identifier: "UTC")!

    static func date(_ days: Int32) -> Date {
        Date(timeIntervalSince1970: TimeInterval(days) * 86_400)
    }

    /// Candle.date と同じ "yyyy-MM-dd" 形式
    static func dateString(_ days: Int32) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let c = calendar.dateComponents([.year, .month, .day], from: date(days))
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// 結果画面に出す期間の表記（端末の言語に合わせる）
    static func displayDate(_ days: Int32) -> String {
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted)
        style.timeZone = utc
        return date(days).formatted(style)
    }
}

private struct ByteReader {
    let bytes: [UInt8]
    var offset = 0

    private mutating func take(_ n: Int) throws -> ArraySlice<UInt8> {
        guard n >= 0, offset + n <= bytes.count else { throw SurvivalMarket.LoadError.invalidFormat }
        defer { offset += n }
        return bytes[offset..<offset + n]
    }

    mutating func bytes(_ n: Int) throws -> [UInt8] { Array(try take(n)) }

    mutating func uint8() throws -> UInt8 { try take(1).first! }

    mutating func uint16() throws -> UInt16 {
        let b = try take(2)
        return UInt16(b[b.startIndex]) | UInt16(b[b.startIndex + 1]) << 8
    }

    mutating func uint32() throws -> UInt32 {
        let b = try take(4)
        var value: UInt32 = 0
        for (shift, byte) in b.enumerated() { value |= UInt32(byte) << (8 * shift) }
        return value
    }

    mutating func string(length: Int) throws -> String {
        guard let s = String(bytes: try take(length), encoding: .utf8) else {
            throw SurvivalMarket.LoadError.invalidFormat
        }
        return s
    }

    /// 差分符号化された int32 の列を元の値に戻す
    mutating func deltaColumn(count: Int) throws -> [Int32] {
        let length = count * 4
        guard count >= 0, offset + length <= bytes.count else { throw SurvivalMarket.LoadError.invalidFormat }
        var result = [Int32](repeating: 0, count: count)
        let start = offset
        bytes.withUnsafeBufferPointer { p in
            var value: Int32 = 0
            for i in 0..<count {
                let o = start + i * 4
                let raw = UInt32(p[o]) | UInt32(p[o + 1]) << 8 | UInt32(p[o + 2]) << 16 | UInt32(p[o + 3]) << 24
                value &+= Int32(bitPattern: raw)
                result[i] = value
            }
        }
        offset += length
        return result
    }
}
