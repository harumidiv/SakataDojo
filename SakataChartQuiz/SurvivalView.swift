import SwiftUI

/// 注文パネルの「現物｜信用」
enum SurvivalTradeMode {
    case cash, margin
}

/// サバイバルタブ。過去の実チャートを1日ずつ進めながら仮想売買し、最高資産を競う。
struct SurvivalView: View {
    /// ランキングを表示できたら true（Game Center 未サインインなら false）
    let onShowLeaderboards: () -> Bool
    /// サインの答え（パターン名）を見るときのリワード広告
    @ObservedObject var rewardedAds: RewardedAdManager
    /// 信用取引を解放するときのリワード広告
    @ObservedObject var marginUnlockAds: RewardedAdManager

    @State private var game = SurvivalGame()
    @State private var showsGameCenterSignInHelp = false
    @State private var lots = 1
    @State private var showsRestartConfirmation = false
    @State private var showsSkipConfirmation = false
    /// 「答えを見る」の広告を表示中（二重に押せないようにする）
    @State private var isPresentingRewardedAd = false
    /// 起動直後はタイトル（今の資産・最高資産・ランキング）を見せ、「続きから」でゲームに戻る
    @State private var showsTitle = true
    @State private var tradeMode: SurvivalTradeMode = .cash
    @State private var showsMarginWarning = false
    @State private var isPresentingMarginAd = false
    @State private var showsMarginAdUnavailable = false
    @AppStorage(SurvivalGame.marginUnlockedKey) private var marginUnlocked = false
    @State private var showsTitleRestartConfirmation = false
    @AppStorage(SurvivalGame.bestAssetsKey) private var bestAssets: Double = 0

    init(
        onShowLeaderboards: @escaping () -> Bool,
        rewardedAds: RewardedAdManager,
        marginUnlockAds: RewardedAdManager
    ) {
        self.onShowLeaderboards = onShowLeaderboards
        self.rewardedAds = rewardedAds
        self.marginUnlockAds = marginUnlockAds
    }

#if DEBUG
    /// プレビュー用：ゲームの状態と、信用の解放・最高資産を外から渡す。
    /// 解放状態と最高資産は渡された保存先から読むので、本番の保存データやほかのプレビューと混ざらない
    init(
        preview game: SurvivalGame,
        showsTitle: Bool,
        tradeMode: SurvivalTradeMode = .cash,
        store: UserDefaults,
        adRemoval: AdRemovalSubscription
    ) {
        self.onShowLeaderboards = { true }
        self.rewardedAds = RewardedAdManager(adRemoval: adRemoval, placement: .signalAnswer)
        self.marginUnlockAds = RewardedAdManager(adRemoval: adRemoval, placement: .marginUnlock)
        _game = State(initialValue: game)
        _showsTitle = State(initialValue: showsTitle)
        _tradeMode = State(initialValue: tradeMode)
        _marginUnlocked = AppStorage(wrappedValue: false, SurvivalGame.marginUnlockedKey, store: store)
        _bestAssets = AppStorage(wrappedValue: 0, SurvivalGame.bestAssetsKey, store: store)
    }
#endif

    var body: some View {
        NavigationStack {
            Group {
                switch game.loadState {
                case .idle, .loading:
                    ProgressView("チャートを読み込み中...")
                case .failed:
                    ContentUnavailableView(
                        "チャートを読み込めませんでした",
                        systemImage: "exclamationmark.triangle",
                        description: Text("survival_market.bin がアプリに含まれているか確認してください。")
                    )
                case .loaded:
                    if !showsTitle, let run = game.run, let stock = game.stock {
                        if run.isStageFinished {
                            SurvivalStageResultView(
                                run: run,
                                stock: stock,
                                market: game.market!,
                                onNext: {
                                    lots = 1
                                    game.nextStage()
                                },
                                onRestart: {
                                    lots = 1
                                    game.restartRun()
                                }
                            )
                        } else {
                            playScreen(run: run, stock: stock)
                        }
                    } else {
                        introScreen
                    }
                }
            }
            .navigationTitle("実チャートで仮想トレード")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Label("実チャートで仮想トレード", systemImage: "chart.line.uptrend.xyaxis")
                        .labelStyle(.titleAndIcon)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                if !showsTitle, game.run != nil {
                    // タイトルへは、ナビゲーションの戻るボタンで戻る
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            showsTitle = true
                        } label: {
                            Image(systemName: "chevron.backward")
                        }
                        .accessibilityLabel("タイトルに戻る")
                    }
                }
                if !showsTitle, let run = game.run, !run.isStageFinished {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                                Button {
                                    showsSkipConfirmation = true
                                } label: {
                                    Label("銘柄を変える", systemImage: "arrow.triangle.2.circlepath")
                                }
                                Button(role: .destructive) {
                                    showsRestartConfirmation = true
                                } label: {
                                    Label("\(SurvivalView.yen(SurvivalRules.initialCash))から再スタート", systemImage: "arrow.counterclockwise")
                                }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel("メニュー")
                    }
                }
            }
            .alert("銘柄を変えますか？", isPresented: $showsSkipConfirmation) {
                Button("キャンセル", role: .cancel) {}
                Button("銘柄を変える") {
                    lots = 1
                    game.skipStock()
                }
            } message: {
                if let run = game.run, run.marginShares != 0 {
                    Text("持ち株と信用の建玉は今日の終値で決済されます。別の銘柄で\(SurvivalRules.stageDays)営業日をやり直します。")
                } else if let run = game.run, run.shares > 0 {
                    Text("持ち株（\(run.shares)株）は今日の終値で決済されます。別の銘柄で\(SurvivalRules.stageDays)営業日をやり直します。")
                } else {
                    Text("別の銘柄で\(SurvivalRules.stageDays)営業日をやり直します。")
                }
            }
            // 吹き出しではなく、画面中央のダイアログで確認する
            .alert("\(SurvivalView.yen(SurvivalRules.initialCash))から再スタートしますか？", isPresented: $showsRestartConfirmation) {
                Button("キャンセル", role: .cancel) {}
                Button("再スタート", role: .destructive) {
                    lots = 1
                    game.restartRun()
                    showsTitle = false
                }
            } message: {
                Text(Self.restartWarning)
            }
        }
        .task { await game.loadIfNeeded() }
        .alert("信用取引のリスク", isPresented: $showsMarginWarning) {
            Button(marginUnlockAds.requiresAd ? "広告を見て解放する" : "解放する") {
                isPresentingMarginAd = true
                // アラートが閉じきってから広告を出す（閉じる途中だと表示に失敗する）
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    marginUnlockAds.present { outcome in
                        isPresentingMarginAd = false
                        switch outcome {
                        case .earned:
                            marginUnlocked = true
                            tradeMode = .margin
                        case .notEarned:
                            break
                        case .unavailable:
                            // 一度解放すればずっと使えるので、広告を出せなかったときは解放しない
                            showsMarginAdUnavailable = true
                        }
                    }
                }
            }
            Button("やめておく", role: .cancel) {}
        } message: {
            Text("信用取引では、総資産の\(SurvivalRules.marginLeverage.formatted())倍まで売買でき、空売り（売りから入る取引）もできます。利益が大きくなる一方で損失も大きくなり、短い期間でゲームオーバーになることがあります。実際の信用取引では、預けたお金以上の損失が出ることもあります。")
        }
        .alert("広告を読み込めませんでした", isPresented: $showsMarginAdUnavailable) {
            Button("閉じる", role: .cancel) {}
        } message: {
            Text("通信状況を確認して、少し時間をおいてからもう一度お試しください。")
        }
        .alert("Game Centerにサインインしていません", isPresented: $showsGameCenterSignInHelp) {
            Button("閉じる", role: .cancel) {}
        } message: {
            Text("設定アプリの「Game Center」からサインインすると、ランキングに参加できます。")
        }
    }

    // MARK: - 開始画面

    /// 「続きから」で再開できるゲームがあるか。ゲームオーバーになったゲームは続けられないので含めない
    private var hasContinuableRun: Bool {
        guard let run = game.run, game.stock != nil else { return false }
        return !run.isGameOver
    }

    private var introScreen: some View {
        ScrollView {
            VStack(spacing: 16) {
                if hasContinuableRun, let run = game.run {
                    // 続きがあるときは、今の資産・最高資産・ランキングを一番上にまとめて見せる
                    dashboardCard(run)
                } else {
                    VStack(spacing: 8) {
                        Text("過去の日本株チャートを1日ずつ進めながら売買します。銘柄名と日付は、その銘柄の取引が終わるまで隠されています。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    recordCard
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("遊び方")
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 12) {
                        ruleRow("yensign.circle", "初期資金 \(Self.yen(SurvivalRules.initialCash))でスタート")
                        ruleRow("calendar", "1銘柄 \(SurvivalRules.stageDays)営業日。終わると持ち株は終値で決済し、次の銘柄へ")
                        ruleRow("arrow.right.circle", "注文は翌営業日の始値で約定（\(SurvivalRules.lotSize)株単位）")
                        ruleRow("lightbulb", "酒田五法のサインが出たら知らせます（どのパターンかは自分で考えるか、答えを見て確認）")
                        ruleRow("arrow.triangle.2.circlepath", "合わない銘柄はメニューからいつでも変えられます")
                        if marginUnlocked {
                            ruleRow("lock.open", "信用取引（\(SurvivalRules.marginLeverage.formatted())倍・空売り）が使えます")
                        } else {
                            ruleRow("lock", "信用取引（\(SurvivalRules.marginLeverage.formatted())倍・空売り）は、ロックを外すと使えます")
                        }
                        ruleRow("heart.slash", "総資産が\(Self.yen(SurvivalRules.gameOverLine))を下回るとゲームオーバー")
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.08)))
                }
            }
            .frame(maxWidth: 600)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            Group {
                // 続けられるゲームがあるときだけ「続きから」を出す（未プレイ・ゲームオーバー後は詰める）
                if hasContinuableRun {
                    VStack(spacing: 8) {
                        Button {
                            showsTitle = false
                        } label: {
                            Label("続きから", systemImage: "play.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Capsule())
                        }
                        // 下の再スタートと同じ大きさになるよう、どちらも余白なしのボタンに背景を敷く
                        .buttonStyle(.plain)
                        .foregroundStyle(.white)
                        .background(Color.accentColor, in: Capsule())

                        Button {
                            showsTitleRestartConfirmation = true
                        } label: {
                            // 「続きから」と同じ大きさにそろえる
                            Text("\(Self.yen(SurvivalRules.initialCash))から再スタート")
                                .font(.headline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Capsule())
                        }
                        // 下のバーの上だと標準の bordered は白く見えるので、グレーの背景を自分で敷く
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                        .background(Color(uiColor: .systemGray5), in: Capsule())
                        .alert("\(Self.yen(SurvivalRules.initialCash))から再スタートしますか？", isPresented: $showsTitleRestartConfirmation) {
                            Button("キャンセル", role: .cancel) {}
                            Button("再スタート", role: .destructive) {
                                lots = 1
                                game.restartRun()
                                showsTitle = false
                            }
                        } message: {
                            Text(Self.restartWarning)
                        }
                    }
                } else {
                    Button {
                        lots = 1
                        game.startNewRun()
                        showsTitle = false
                    } label: {
                        Label("サバイバルを始める", systemImage: "play.fill")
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
            .background(.bar)
        }
        .background(Color.secondary.opacity(0.04).ignoresSafeArea())
    }

    /// タイトルに出す、進行中のゲームの状況
    /// 続きのゲームがあるときのタイトル上部。今の資産を大きく出し、最高資産との差をゲージで見せる
    private func dashboardCard(_ run: SurvivalRun) -> some View {
        let assets = game.totalAssets(of: run)
        let change = assets - SurvivalRules.initialCash
        let rate = change / SurvivalRules.initialCash
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("プレイ中のゲーム")
                Spacer()
                Group {
                    if run.isStageFinished {
                        Text("取引終了。次の銘柄へ")
                    } else if run.marginShares != 0 {
                        Text("残り\(run.remainingDays)営業日・信用\(run.marginShares > 0 ? String(localized: "買建") : String(localized: "売建"))\(abs(run.marginShares))株")
                    } else if run.shares > 0 {
                        Text("残り\(run.remainingDays)営業日・\(run.shares)株保有")
                    } else {
                        Text("残り\(run.remainingDays)営業日")
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text(Self.yen(assets))
                    .font(.system(size: 32, weight: .heavy).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("初期資金から \(Self.signedYen(change))（\(rate.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false))))）")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Self.changeColor(change))
            }

            // 記録があるときだけ、表示している最高資産と比べたゲージを出す
            if bestAssets > 0 {
                let best = bestAssets
                VStack(spacing: 4) {
                HStack {
                    if assets > best {
                        Text("最高資産を更新中！")
                            .foregroundStyle(.orange)
                            .bold()
                        Spacer()
                    } else {
                        Text("最高資産まで")
                        Spacer()
                        Text("あと\(Self.yen(best - assets))").monospacedDigit()
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                ProgressView(value: min(1, max(0, assets / best)))
                    .tint(.orange)
                    .accessibilityHidden(true)
                }
            }

            Divider()

            bestAndRankingRow
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.orange.opacity(0.12)))
    }

    /// 続きのゲームがないとき（未プレイ・ゲームオーバー後）の記録
    private var recordCard: some View {
        bestAndRankingRow
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.secondary.opacity(0.08)))
    }

    private var bestAndRankingRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("最高資産")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(bestAssets > 0 ? Self.yen(bestAssets) : "—")
                    .font(.headline.monospacedDigit())
            }
            Spacer()
            Button {
                if !onShowLeaderboards() {
                    showsGameCenterSignInHelp = true
                }
            } label: {
                Label("ランキング", systemImage: "trophy.fill")
                    .font(.subheadline)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("最高資産ランキング")
        }
    }

    private func ruleRow(_ systemImage: String, _ text: LocalizedStringKey) -> some View {
        Label {
            Text(text).font(.subheadline)
        } icon: {
            Image(systemName: systemImage).foregroundStyle(.orange)
        }
    }

    // MARK: - プレイ画面

    private func playScreen(run: SurvivalRun, stock: SurvivalMarket.Stock) -> some View {
        let windowStart = max(0, run.day - SurvivalRules.historyCount + 1)
        let window = windowStart...run.day
        let candles = stock.candles(in: window)
        let close = stock.close(at: run.day)
        let previousClose = run.day > 0 ? stock.close(at: run.day - 1) : close
        let assets = game.totalAssets(of: run)
        let todaySignals = stock.signals(in: run.day...run.day)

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
                        .frame(height: 240)

                    SurvivalMarkerStrip(
                        window: window,
                        signals: stock.signals(in: window),
                        market: game.market!,
                        trades: run.trades,
                        revealsDirection: run.answersUnlocked == true
                    )
                    .frame(height: 16)

                    if !todaySignals.isEmpty {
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
        .background(Color.secondary.opacity(0.04).ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: run.day)
    }

    private func statusHeader(run: SurvivalRun, assets: Double) -> some View {
        let change = assets - run.stageStartAssets
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("残り\(run.remainingDays)営業日")
                    .font(.headline.monospacedDigit())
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

    private func signalChips(_ signals: [SurvivalMarket.Signal]) -> some View {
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

    private var signalHint: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("酒田五法のサインが出現！", systemImage: "lightbulb.fill")
                .font(.subheadline.bold())
                .foregroundStyle(.orange)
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
    }

    private func positionCard(run: SurvivalRun, close: Double) -> some View {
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

    private func marginPositionGrid(run: SurvivalRun, close: Double, unrealized: Double) -> some View {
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
                Text(Self.yen(run.cash)).monospacedDigit()
                Text(Self.yen(game.marginBuyingPower(of: run))).monospacedDigit()
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    /// 「現物｜信用」の切り替え。信用はリワード広告で解放するまで鍵が掛かっている
    private var tradeModePicker: some View {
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

    private func modeButton<L: View>(selected: Bool, action: @escaping () -> Void, @ViewBuilder label: () -> L) -> some View {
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

    private func orderPanel(run: SurvivalRun) -> some View {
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
        let buyTitle: LocalizedStringKey = isMargin ? (position < 0 ? "買い戻し" : "信用買い") : "買う"
        let sellTitle: LocalizedStringKey = isMargin ? (position > 0 ? "返済売り" : "空売り") : "売る"

        return VStack(spacing: 8) {
            tradeModePicker
            HStack {
                Stepper(value: $lots, in: 1...upperLots) {
                    Text("数量 \(lots * SurvivalRules.lotSize)株")
                        .font(.subheadline.monospacedDigit())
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
                .tint(Self.upColor)
                .disabled(maxBuy == 0)

                Button {
                    game.perform(isMargin ? .marginSell(lots: lots) : .sell(lots: lots))
                } label: {
                    Text(sellTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .tint(Self.downColor)
                .disabled(maxSell == 0)

                Button {
                    game.perform(.hold)
                } label: {
                    Text("次の日へ").frame(maxWidth: .infinity, minHeight: 36)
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

    // MARK: - 表示ヘルパー

    static let upColor = Color(red: 0.85, green: 0.1, blue: 0.1)
    static let downColor = Color(red: 0.1, green: 0.3, blue: 0.85)

    static func changeColor(_ value: Double) -> Color {
        value > 0 ? upColor : (value < 0 ? downColor : .secondary)
    }

    /// 再スタートの確認で、消えるものと残るものをはっきり伝える
    static let restartWarning: LocalizedStringKey = "今のゲームのデータ（現金・持ち株・信用の建玉・進み具合）はすべて消え、元に戻せません。最高資産の記録だけは残ります。"

    static func yen(_ value: Double) -> String {
        let rounded = Int(value.rounded())
        // 符号は通貨記号の外に出す（英語で「¥-700」ではなく「-¥700」になるように）
        if rounded < 0 { return "-" + yen(Double(-rounded)) }
        return String(localized: "\(rounded.formatted())円", comment: "金額（円）")
    }

    static func signedYen(_ value: Double) -> String {
        let rounded = Int(value.rounded())
        let sign = rounded > 0 ? "+" : ""
        return sign + yen(Double(rounded))
    }

    static func price(_ value: Double) -> String {
        String(localized: "\(value.formatted(.number.precision(.fractionLength(0...1))))円", comment: "株価（円）")
    }

    static func signedPercent(_ value: Double) -> String {
        guard value.isFinite else { return "" }
        return value.formatted(.percent.precision(.fractionLength(2)).sign(strategy: .always(includingZero: false)))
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
        case .marginBought(let shares, let price):
            return String(localized: "信用で\(shares)株を\(Self.price(price))で買いました", comment: "サバイバル: 信用買い・買い戻しの約定")
        case .marginSold(let shares, let price):
            return String(localized: "信用で\(shares)株を\(Self.price(price))で売りました", comment: "サバイバル: 空売り・返済売りの約定")
        case .insufficientMargin:
            return String(localized: "信用余力が足りず、注文できませんでした", comment: "サバイバル: 信用余力不足で約定しなかった")
        }
    }
}

/// チャートの下に、サインの出た日と売買した日を印で並べる（チャートと同じ横位置）
private struct SurvivalMarkerStrip: View {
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

/// ゲームオーバーラインまでの余裕を示す細いバー
private struct GameOverGauge: View {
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

/// 1銘柄の取引終了画面。銘柄名と期間を明かし、損益と出ていたサインを振り返る。
private struct SurvivalStageResultView: View {
    let run: SurvivalRun
    let stock: SurvivalMarket.Stock
    let market: SurvivalMarket
    let onNext: () -> Void
    let onRestart: () -> Void

    var body: some View {
        let change = run.cash - run.stageStartAssets
        let range = run.stageStart...run.day
        let chartRange = max(0, run.stageStart - 20)...run.day
        let stageSignals = stock.signals(in: (run.stageStart + 1)...max(run.stageStart + 1, run.day))

        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text(run.isGameOver ? "ゲームオーバー" : "取引終了")
                        .font(.title.bold())
                        .foregroundStyle(run.isGameOver ? .red : .primary)
                    Text(SurvivalView.signedYen(change))
                        .font(.title2.bold().monospacedDigit())
                        .foregroundStyle(SurvivalView.changeColor(change))
                    Text("総資産 \(SurvivalView.yen(run.cash))")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(stock.name)（\(stock.ticker)）")
                        .font(.headline)
                    Text("\(SurvivalMarket.displayDate(stock.days[range.lowerBound])) 〜 \(SurvivalMarket.displayDate(stock.days[range.upperBound]))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    CandlestickChartView(candles: stock.candles(in: chartRange), dividerIndex: nil)
                        .frame(height: 200)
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
