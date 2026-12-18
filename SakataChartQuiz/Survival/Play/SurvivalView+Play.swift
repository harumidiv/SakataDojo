import SwiftUI

extension SurvivalView {
    func playScreen(
        run: SurvivalRun,
        stock: SurvivalMarket.Stock,
        todaySignals: [SurvivalMarket.Signal]
    ) -> some View {
        let windowStart = max(0, run.day - SurvivalRules.historyCount + 1)
        let window = windowStart...run.day
        let candles = stock.candles(in: window)
        let close = stock.close(at: run.day)
        let previousClose = run.day > 0 ? stock.close(at: run.day - 1) : close
        let assets = game.totalAssets(of: run)
        let hasSignal = !todaySignals.isEmpty
        let tradingDay = "\(stock.ticker):\(run.day)"

        return ScrollView {
            VStack(spacing: 12) {
                statusHeader(run: run, assets: assets)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("銘柄 ？？？")
                            .font(.headline)
                        Spacer()
                        Text(Self.price(close))
                            .font(.title3.bold().monospacedDigit())
                        Text(Self.signedPercent((close - previousClose) / previousClose))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Self.changeColor(close - previousClose))
                    }

                    CandlestickChartView(candles: candles, dividerIndex: nil)
                        .frame(height: chartHeight)
                        .background {
                            if hasSignal {
                                GeometryReader { geometry in
                                    Color.orange.opacity(0.24)
                                        .frame(width: max(8, geometry.size.width / CGFloat(window.count)))
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                }
                                .accessibilityHidden(true)
                            }
                        }

                    SurvivalMarkerStrip(
                        window: window,
                        signals: stock.signals(in: window),
                        market: game.market!,
                        trades: run.trades,
                        revealsDirection: run.answersUnlocked == true
                    )
                    .frame(height: 16)

                    if hasSignal {
                        // 広告を1回見たら、この銘柄の取引が終わるまでパターン名を出す
                        if run.answersUnlocked == true {
                            signalChips(todaySignals)
                        } else {
                            signalHint
                        }
                    }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.06)))

                if let event = run.lastEvent {
                    Text(Self.eventText(event))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                positionCard(run: run, close: close)
            }
            .frame(maxWidth: 600)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            orderPanel(run: run)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { playViewportHeight = $0 }
        .background(Color.secondary.opacity(0.04).ignoresSafeArea())
        .sensoryFeedback(trigger: tradingDay) { _, _ in
            hasSignal ? .impact(weight: .medium) : .selection
        }
        .onChange(of: tradingDay) {
            if hasSignal {
                AccessibilityNotification.Announcement(String(localized: "酒田五法のサインが出現！")).post()
            }
        }
    }

    /// チャートの高さ。iPhone は 240pt のまま。iPad などは画面の縦の長さに合わせて大きくし、下の空白を埋める
    /// （iPhone Duo の内側の画面は iPad より縦が短いので、固定の高さにすると下のサインや持ち株が注文パネルに隠れる）
    var chartHeight: CGFloat {
        guard isRegularWidth else { return 240 }
        return min(560, max(240, playViewportHeight * 0.4))
    }

    func statusHeader(run: SurvivalRun, assets: Double) -> some View {
        let change = assets - run.stageStartAssets
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("残り\(run.remainingDays)営業日")
                    .font(.headline.monospacedDigit())
                Text("通算\(run.totalDays)営業日目")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Self.yen(assets))
                    .font(.title3.bold().monospacedDigit())
                Text("この銘柄 \(Self.signedYen(change))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Self.changeColor(change))
            }
        }
        .overlay(alignment: .bottom) {
            GameOverGauge(assets: assets)
                .frame(height: 4)
                .offset(y: 8)
        }
        .padding(.bottom, 8)
    }

    func signalChips(_ signals: [SurvivalMarket.Signal]) -> some View {
        let market = game.market!
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(signals, id: \.pattern) { signal in
                let info = market.patterns[signal.pattern]
                Label {
                    Text("\(PatternText.name(for: info.id))が出現（\(info.isBullish ? String(localized: "上昇サイン") : String(localized: "下落サイン"))）")
                        .font(.subheadline.bold())
                } icon: {
                    Image(systemName: "lightbulb.fill")
                }
                .foregroundStyle(info.isBullish ? Self.upColor : Self.downColor)
            }
        }
    }

    var signalHint: some View {
        HStack(spacing: 8) {
            Button {
                isPresentingRewardedAd = true
                rewardedAds.present { outcome in
                    isPresentingRewardedAd = false
                    // 答えは練習の邪魔をしないよう、広告を出せなかったときも見せる
                    if outcome != .notEarned { game.unlockAnswers() }
                }
            } label: {
                if rewardedAds.requiresAd {
                    Label("広告を見て答えを見る", systemImage: "play.rectangle.fill")
                } else {
                    Text("答えを見る")
                }
            }
            .font(.caption)
            .buttonStyle(.bordered)
            .disabled(isPresentingRewardedAd)

            Text("この銘柄の取引が終わるまで見放題")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    func positionCard(run: SurvivalRun, close: Double) -> some View {
        let unrealized = run.shares > 0 ? (close - run.averageCost) * Double(run.shares) : 0
        let showsMargin = marginUnlocked || run.marginShares != 0
        return Group {
            if showsMargin {
                // 信用を使えるときは、現物と信用を左右2列に並べて縦を詰める
                marginPositionGrid(run: run, close: close, unrealized: unrealized)
                    .frame(maxWidth: .infinity)
            } else {
                VStack(spacing: 8) {
                    LabeledContent("現金") {
                        Text(Self.yen(run.cash)).monospacedDigit()
                    }
                    LabeledContent("保有") {
                        Text("\(run.shares)株").monospacedDigit()
                    }
                    if run.shares > 0 {
                        LabeledContent("平均取得単価") {
                            Text(Self.price(run.averageCost)).monospacedDigit()
                        }
                        LabeledContent("含み損益") {
                            Text(Self.signedYen(unrealized))
                                .monospacedDigit()
                                .foregroundStyle(Self.changeColor(unrealized))
                        }
                    }
                }
            }
        }
        .font(.subheadline)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.06)))
    }

    func marginPositionGrid(run: SurvivalRun, close: Double, unrealized: Double) -> some View {
        let position = run.marginShares
        let marginProfit = run.marginProfit(at: close)
        return Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 6) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Text("現物").font(.caption.bold()).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text("信用").font(.caption.bold()).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            GridRow {
                Text("保有").foregroundStyle(.secondary).gridColumnAlignment(.leading)
                Text("\(run.shares)株").monospacedDigit()
                if position == 0 {
                    Text("なし")
                } else {
                    // 言語によっては横に並べると入りきらないので、バッジの下に株数を出す
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(position > 0 ? "買建" : "売建")
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(position > 0 ? Self.upColor : Self.downColor))
                        Text("\(abs(position))株").monospacedDigit()
                    }
                }
            }
            GridRow {
                Text("平均単価").foregroundStyle(.secondary)
                Text(run.shares > 0 ? Self.price(run.averageCost) : "—").monospacedDigit()
                Text(position != 0 ? Self.price(run.marginCost) : "—").monospacedDigit()
            }
            GridRow {
                Text("含み損益").foregroundStyle(.secondary).lineLimit(2)
                Text(run.shares > 0 ? Self.signedYen(unrealized) : "—")
                    .monospacedDigit()
                    .foregroundStyle(Self.changeColor(unrealized))
                Text(position != 0 ? Self.signedYen(marginProfit) : "—")
                    .monospacedDigit()
                    .foregroundStyle(Self.changeColor(marginProfit))
            }
            GridRow {
                Text("余力").foregroundStyle(.secondary)
                // 信用の損失で現金がマイナスになっても、買える余力は 0 として出す
                Text(Self.yen(max(0, run.cash))).monospacedDigit()
                Text(Self.yen(game.marginBuyingPower(of: run))).monospacedDigit()
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    /// 数量の表示。左右にスワイプすると数量を増減できる（右で増やす・左で減らす）。
    /// 最大の数量が多いときは短いスワイプで端まで届くよう、1単位ぶんの距離を縮める
    func lotsSwipeLabel(upperLots: Int) -> some View {
        let pointsPerLot = max(4, min(16, 240 / CGFloat(upperLots)))
        return HStack(spacing: 4) {
            Image(systemName: "chevron.left")
                .font(.caption2.bold())
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text("数量 \(lots * SurvivalRules.lotSize)株")
                .font(.subheadline.monospacedDigit())
            Image(systemName: "chevron.right")
                .font(.caption2.bold())
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(
            Capsule().fill(Color.secondary.opacity(lotsAtDragStart == nil ? 0.08 : 0.18))
        )
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    let start = lotsAtDragStart ?? lots
                    if lotsAtDragStart == nil { lotsAtDragStart = start }
                    let delta = Int((value.translation.width / pointsPerLot).rounded(.towardZero))
                    let newLots = min(upperLots, max(1, start + delta))
                    if newLots != lots { lots = newLots }
                }
                .onEnded { _ in lotsAtDragStart = nil }
        )
        .sensoryFeedback(.selection, trigger: lots)
        .animation(.easeOut(duration: 0.15), value: lotsAtDragStart == nil)
    }

    /// 注文パネルの一番上に出す、いま持っているポジションの一覧。
    /// 持ち株のカードはスクロールしないと見えないことがあるので、注文ボタンのすぐ上で有無が分かるようにする
    func positionStatusBar(run: SurvivalRun) -> some View {
        let close = game.stock?.close(at: run.day) ?? 0
        let position = run.marginShares
        return HStack(spacing: 6) {
            if run.shares == 0 && position == 0 {
                Label("ポジションなし", systemImage: "circle.dashed")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().strokeBorder(Color.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [3])))
            } else {
                if run.shares > 0 {
                    positionBadge(
                        title: "現物",
                        shares: run.shares,
                        profit: (close - run.averageCost) * Double(run.shares),
                        color: Self.upColor,
                        isSelected: tradeMode == .cash && lots * SurvivalRules.lotSize == run.shares
                    ) {
                        tradeMode = .cash
                        lots = run.shares / SurvivalRules.lotSize
                    }
                }
                if position != 0 {
                    positionBadge(
                        title: position > 0 ? "買建" : "売建",
                        shares: abs(position),
                        profit: run.marginProfit(at: close),
                        color: position > 0 ? Self.upColor : Self.downColor,
                        isSelected: tradeMode == .margin && marginUnlocked
                            && lots * SurvivalRules.lotSize == abs(position)
                    ) {
                        // 建玉があるなら信用は解放済みのはずだが、念のため鍵が掛かっていれば切り替えない
                        guard marginUnlocked else { return }
                        tradeMode = .margin
                        lots = abs(position) / SurvivalRules.lotSize
                    }
                }
            }
            Spacer(minLength: 0)
            if run.shares > 0 || position != 0 {
                Text("タップで数量に")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .animation(.default, value: run.shares)
        .animation(.default, value: position)
    }

    /// ポジションのバッジ。タップすると取引の種類と数量をその保有数に合わせ、ぴったり決済できるようにする
    func positionBadge(
        title: LocalizedStringKey,
        shares: Int,
        profit: Double,
        color: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            positionBadgeLabel(title: title, shares: shares, profit: profit, color: color, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("数量を保有数に合わせます"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    func positionBadgeLabel(title: LocalizedStringKey, shares: Int, profit: Double, color: Color, isSelected: Bool) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(color))
            Text("\(shares)株")
                .font(.caption.bold().monospacedDigit())
            Text(Self.signedYen(profit))
                .font(.caption.monospacedDigit())
                .foregroundStyle(Self.changeColor(profit))
        }
        .padding(.leading, 3)
        .padding(.trailing, 10)
        .padding(.vertical, 3)
        .background(Capsule().fill(color.opacity(isSelected ? 0.22 : 0.12)))
        .overlay(Capsule().strokeBorder(color.opacity(isSelected ? 1 : 0.5), lineWidth: isSelected ? 2 : 1))
        .contentShape(Capsule())
        .accessibilityElement(children: .combine)
    }

    /// 「現物｜信用」の切り替え。信用はリワード広告で解放するまで鍵が掛かっている
    var tradeModePicker: some View {
        HStack(spacing: 2) {
            modeButton(selected: tradeMode == .cash) {
                tradeMode = .cash
            } label: {
                Text("現物")
            }
            modeButton(selected: tradeMode == .margin) {
                if marginUnlocked {
                    tradeMode = .margin
                } else {
                    showsMarginWarning = true
                }
            } label: {
                if marginUnlocked {
                    Text("信用（\(SurvivalRules.marginLeverage.formatted())倍）")
                } else {
                    Label("信用（\(SurvivalRules.marginLeverage.formatted())倍）", systemImage: "lock.fill")
                }
            }
            .disabled(isPresentingMarginAd)
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 9).fill(Color.secondary.opacity(0.12)))
    }

    func modeButton<L: View>(selected: Bool, action: @escaping () -> Void, @ViewBuilder label: () -> L) -> some View {
        Button(action: action) {
            label()
                .font(.subheadline.weight(selected ? .semibold : .regular))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(selected ? Color(uiColor: .systemBackground) : .clear)
                        .shadow(color: .black.opacity(selected ? 0.12 : 0), radius: 2, y: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    func orderPanel(run: SurvivalRun) -> some View {
        let isMargin = tradeMode == .margin && marginUnlocked
        let position = run.marginShares
        let openLots = game.marginOpenLots(of: run)
        // 信用は「反対の建玉の決済分＋余力で新しく建てられる分」まで。約定時に余力で切り詰める
        let maxBuy = isMargin
            ? (position < 0 ? -position / SurvivalRules.lotSize : 0) + openLots
            : game.maxBuyLots(of: run)
        let maxSell = isMargin
            ? (position > 0 ? position / SurvivalRules.lotSize : 0) + openLots
            : run.shares / SurvivalRules.lotSize
        let upperLots = max(1, max(maxBuy, maxSell))
        // 現金が足りない・建玉が上限に達しているなど、これ以上その向きに注文できないときはグレーにして押せなくする
        let canBuy = maxBuy > 0
        let canSell = maxSell > 0
        let buyTitle: LocalizedStringKey = isMargin ? (position < 0 ? "買い戻し" : "信用買い") : "買う"
        let sellTitle: LocalizedStringKey = isMargin ? (position > 0 ? "返済売り" : "空売り") : "売る"

        return VStack(spacing: 8) {
            positionStatusBar(run: run)
            tradeModePicker
            HStack {
                Stepper(value: $lots, in: 1...upperLots) {
                    lotsSwipeLabel(upperLots: upperLots)
                }
                // 1回押すと最大、もう一度押すと100株に戻す。
                // 最大は買い・売りで大きい方。約定時に買える分・持ち株・余力までに収まる
                Button {
                    lots = lots >= upperLots ? 1 : upperLots
                } label: {
                    // 表示を切り替えてもボタンの幅が変わらないよう、長い方の文言で幅を確保しておく
                    ZStack {
                        Text("\(SurvivalRules.lotSize)株に").hidden()
                        Text("最大").hidden()
                        Text(lots >= upperLots ? "\(SurvivalRules.lotSize)株に" : "最大")
                    }
                }
                .font(.subheadline)
                .buttonStyle(.bordered)
                .disabled(upperLots == 1)
            }
            HStack(spacing: 8) {
                Button {
                    game.perform(isMargin ? .marginBuy(lots: lots) : .buy(lots: lots))
                } label: {
                    Text(buyTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .tint(canBuy ? Self.upColor : .gray)
                .disabled(!canBuy)

                Button {
                    game.perform(isMargin ? .marginSell(lots: lots) : .sell(lots: lots))
                } label: {
                    Text(sellTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .tint(canSell ? Self.downColor : .gray)
                .disabled(!canSell)

                Button {
                    game.perform(.hold)
                } label: {
                    // 1日進むことが伝わるよう、文字の後ろに進む向きの矢印を付ける（翻訳はそのまま使える）
                    HStack(spacing: 4) {
                        Text("次の日へ")
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Image(systemName: "arrow.forward")
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.bordered)
            }
            .font(.headline)
            Text("ボタンを押すと1営業日進み、翌日の始値で約定します")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 600)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .onChange(of: upperLots) { _, newValue in lots = min(lots, newValue) }
    }

    static func eventText(_ event: SurvivalEvent) -> String {
        switch event {
        case .bought(let shares, let price):
            return String(localized: "\(shares)株を\(Self.price(price))で買いました", comment: "サバイバル: 買い注文の約定")
        case .sold(let shares, let price):
            return String(localized: "\(shares)株を\(Self.price(price))で売りました", comment: "サバイバル: 売り注文の約定")
        case .skipped(let name, let ticker, let profit):
            if let profit {
                return String(localized: "銘柄を変えました。前の銘柄は\(name)（\(ticker)）、決済した損益は\(Self.signedYen(profit))です", comment: "サバイバル: 銘柄を変えた（持ち株を決済した）")
            }
            return String(localized: "銘柄を変えました。前の銘柄は\(name)（\(ticker)）でした", comment: "サバイバル: 銘柄を変えた")
        case .insufficientCash:
            return String(localized: "始値が上がり、資金が足りず買えませんでした", comment: "サバイバル: 資金不足で約定しなかった")
        case .noAffordableStock:
            return String(localized: "100株買える銘柄がなくなりました", comment: "サバイバル: 買える銘柄が無くゲームオーバー")
        case .marginBought(let shares, let price):
            return String(localized: "信用で\(shares)株を\(Self.price(price))で買いました", comment: "サバイバル: 信用買い・買い戻しの約定")
        case .marginSold(let shares, let price):
            return String(localized: "信用で\(shares)株を\(Self.price(price))で売りました", comment: "サバイバル: 空売り・返済売りの約定")
        case .insufficientMargin:
            return String(localized: "信用余力が足りず、注文できませんでした", comment: "サバイバル: 信用余力不足で約定しなかった")
        }
    }
}
