import SwiftUI

/// 注文パネルの「現物｜信用」
enum SurvivalTradeMode {
    case cash, margin
}

/// サバイバルタブ。過去の実チャートを1日ずつ進めながら仮想売買し、最高資産を競う。
struct SurvivalView: View {
    /// ランキングを表示できたら true（Game Center 未サインインなら false）
    let onShowLeaderboards: () -> Bool
    /// 最高資産ランキングでの自分の順位を読み込む（読めなければ nil）
    let loadRank: () async -> GameCenterManager.Rank?
    /// 全体のランキングを読み込む（Game Center の画面は友達のランキングで開いてしまうので、アプリ内で見せる）
    let loadLeaderboard: () async throws -> GameCenterManager.LeaderboardSnapshot
    /// Game Center にサインインしているか。サインインできた時点で順位を読み直す
    let isGameCenterAuthenticated: Bool
    /// サインの答え（パターン名）を見るときのリワード広告
    @ObservedObject var rewardedAds: RewardedAdManager
    /// 信用取引を解放するときのリワード広告
    @ObservedObject var marginUnlockAds: RewardedAdManager
    /// 銘柄が変わるときに出すインタースティシャル広告（サバイバル専用の広告ユニット）
    @ObservedObject var interstitialAds: InterstitialAdManager
    /// これまでに銘柄が変わった回数。アプリを閉じても数え続け、stockChangesPerAd の倍数をまたいだときに広告を出す
    @AppStorage("survivalStockChangeCount") var stockChangeCount = 0

    @State var game = SurvivalGame()
    @State var showsGameCenterSignInHelp = false
    @State var lots = 1
    /// タイトルに出す、最高資産ランキングでの自分の順位
    @State var rank: GameCenterManager.Rank?
    /// 順位を一度読み終えたか。読み終わるまでは順位の行の場所を空けておき、表示が後からずれないようにする
    @State var hasLoadedRank = false
    @State var showsLeaderboard = false
    /// 数量を左右スワイプで変えている最中の、スワイプを始めたときの数量
    @State var lotsAtDragStart: Int?
    @State var showsSkipConfirmation = false
    /// 「銘柄を変える」を選んだが、100株買える別の銘柄が無かった
    @State var showsNoStockToSwitch = false
    /// 「答えを見る」の広告を表示中（二重に押せないようにする）
    @State var isPresentingRewardedAd = false
    @State var showsGame = false
    @State var tradeMode: SurvivalTradeMode = .cash
    @State var showsMarginWarning = false
    @State var isPresentingMarginAd = false
    @State var showsMarginAdUnavailable = false
    @AppStorage(SurvivalGame.marginUnlockedKey) var marginUnlocked = false
    @State var showsTitleRestartConfirmation = false
    @AppStorage(SurvivalGame.bestAssetsKey) var bestAssets: Double = 0
    @AppStorage(SurvivalGame.bestAssetsDaysKey) var bestAssetsDays = 0
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    /// iPad など画面に余裕があるか。あればチャートを縦に大きくする
    var isRegularWidth: Bool { horizontalSizeClass == .regular }
    /// プレイ画面の縦の長さ。iPad や iPhone Duo の内側の画面で、チャートの高さを決めるのに使う
    @State var playViewportHeight: CGFloat = 0

    init(
        onShowLeaderboards: @escaping () -> Bool,
        loadRank: @escaping () async -> GameCenterManager.Rank?,
        loadLeaderboard: @escaping () async throws -> GameCenterManager.LeaderboardSnapshot,
        isGameCenterAuthenticated: Bool,
        rewardedAds: RewardedAdManager,
        marginUnlockAds: RewardedAdManager,
        interstitialAds: InterstitialAdManager
    ) {
        self.onShowLeaderboards = onShowLeaderboards
        self.loadRank = loadRank
        self.loadLeaderboard = loadLeaderboard
        self.isGameCenterAuthenticated = isGameCenterAuthenticated
        self.rewardedAds = rewardedAds
        self.marginUnlockAds = marginUnlockAds
        self.interstitialAds = interstitialAds
    }

#if DEBUG
    /// プレビュー用：ゲームの状態と、信用の解放・最高資産を外から渡す。
    /// 解放状態と最高資産は渡された保存先から読むので、本番の保存データやほかのプレビューと混ざらない
    init(
        preview game: SurvivalGame,
        showsTitle: Bool,
        tradeMode: SurvivalTradeMode = .cash,
        store: UserDefaults,
        adRemoval: AdRemovalSubscription,
        rank: GameCenterManager.Rank? = nil
    ) {
        self.onShowLeaderboards = { true }
        self.loadRank = { rank }
        self.loadLeaderboard = { SurvivalLeaderboardView.previewSnapshot }
        self.isGameCenterAuthenticated = rank != nil
        self.rewardedAds = RewardedAdManager(adRemoval: adRemoval, placement: .signalAnswer)
        self.marginUnlockAds = RewardedAdManager(adRemoval: adRemoval, placement: .marginUnlock)
        self.interstitialAds = InterstitialAdManager(adRemoval: adRemoval, placement: .survivalStockChange)
        _stockChangeCount = AppStorage(wrappedValue: 0, "survivalStockChangeCount", store: store)
        _game = State(initialValue: game)
        _showsGame = State(initialValue: !showsTitle)
        _tradeMode = State(initialValue: tradeMode)
        _marginUnlocked = AppStorage(wrappedValue: false, SurvivalGame.marginUnlockedKey, store: store)
        _bestAssets = AppStorage(wrappedValue: 0, SurvivalGame.bestAssetsKey, store: store)
        _bestAssetsDays = AppStorage(wrappedValue: 0, SurvivalGame.bestAssetsDaysKey, store: store)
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
                    introScreen
                }
            }
            .navigationTitle("実チャートで仮想トレード")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    navigationHeading
                }
            }
            .navigationDestination(isPresented: $showsGame) {
                gameScreen
            }
            .onChange(of: showsGame) { _, isShowing in
                // 銘柄の途中で戻ったときも今の総資産を最高資産に反映し、Game Center へ送る
                if !isShowing { game.recordCurrentAssets() }
            }
        }
        .task {
            // 銘柄が変わるときにすぐ出せるよう、タブを開いた時点で広告を読み込んでおく
            interstitialAds.loadAd()
            await game.loadIfNeeded()
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--screenshot-state=survival-play"), game.run != nil {
                showsGame = true
            }
#endif
        }
        .sheet(isPresented: $showsLeaderboard) {
            SurvivalLeaderboardView(
                load: loadLeaderboard,
                onLoaded: { snapshot in
                    if let loaded = snapshot.rank { rank = loaded }
                },
                onOpenGameCenter: { _ = onShowLeaderboards() }
            )
        }
        .alert("Game Centerにサインインしていません", isPresented: $showsGameCenterSignInHelp) {
            Button("閉じる", role: .cancel) {}
        } message: {
            Text("設定アプリの「Game Center」からサインインすると、ランキングに参加できます。")
        }
    }

    private var navigationHeading: some View {
        Label("実チャートで仮想トレード", systemImage: "chart.line.uptrend.xyaxis")
            .labelStyle(.titleAndIcon)
            .font(.headline)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private var gameScreen: some View {
        let run = game.run
        let stock = game.stock
        let todaySignals: [SurvivalMarket.Signal] = if let run, !run.isStageFinished, let stock {
            stock.signals(in: run.day...run.day)
        } else {
            []
        }
        let hasSignal = !todaySignals.isEmpty
        let title = hasSignal ? Text("酒田五法のサインが出現！") : Text(verbatim: "")

        return Group {
            if let run, let stock, let market = game.market {
                if run.isStageFinished {
                    SurvivalStageResultView(
                        run: run,
                        stock: stock,
                        market: market,
                        onNext: {
                            changeStock(count: 1) { game.nextStage() }
                        },
                        onRestart: {
                            lots = 1
                            game.restartRun()
                            showsGame = game.stock != nil
                        }
                    )
                } else {
                    playScreen(run: run, stock: stock, todaySignals: todaySignals)
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(
            hasSignal ? AnyShapeStyle(Color.orange.opacity(0.17)) : AnyShapeStyle(Material.bar),
            for: .navigationBar
        )
        .toolbarBackgroundVisibility(hasSignal ? .visible : .automatic, for: .navigationBar)
        .toolbarVisibility(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                if hasSignal {
                    Label {
                        title
                    } icon: {
                        Image(systemName: "lightbulb.fill")
                            .foregroundStyle(.orange)
                    }
                    .labelStyle(.titleAndIcon)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                }
            }
            if let run = game.run, !run.isStageFinished {
                // 再スタートはタイトル画面からできるので、ゲーム中は銘柄の変更だけを置く
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showsSkipConfirmation = true
                    } label: {
                        Label("銘柄を変える", systemImage: "arrow.triangle.2.circlepath")
                    }
                }
            }
        }
        .alert("銘柄を変えられませんでした", isPresented: $showsNoStockToSwitch) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("今の資金で100株買える別の銘柄がありません。この銘柄で取引を続けてください。")
        }
        .alert("銘柄を変えますか？", isPresented: $showsSkipConfirmation) {
            Button("キャンセル", role: .cancel) {}
            Button("銘柄を変える") {
                // 確認ダイアログが閉じきってから広告を出す（閉じる途中だと表示に失敗する）
                changeStock(count: 2, adDelay: 0.5) {
                    let changed = game.skipStock()
                    if !changed {
                        // 確認ダイアログが閉じきってから出す
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { showsNoStockToSwitch = true }
                    }
                    return changed
                }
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
                            game.earn(.marginUnlock)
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
    }

    // MARK: - 開始画面

    // MARK: - プレイ画面

    // MARK: - 表示ヘルパー

    static let upColor = Color(red: 0.85, green: 0.1, blue: 0.1)
    static let downColor = Color(red: 0.1, green: 0.3, blue: 0.85)

    static func changeColor(_ value: Double) -> Color {
        value > 0 ? upColor : (value < 0 ? downColor : .secondary)
    }

    /// 銘柄が変わった回数がこの数の倍数をまたぐたびにインタースティシャル広告を出す
    static let stockChangesPerAd = 5

    /// 銘柄を変える（取引終了後の「次の銘柄へ」は1、途中の「銘柄を変える」は2として数える）。
    /// 先に銘柄を変えて保存してから、数が stockChangesPerAd の倍数をまたいだらインタースティシャル広告を出す。
    /// 2ずつ増えると倍数ちょうどを飛ばすことがあるので、「ちょうど倍数」ではなく「またいだか」で見る
    func changeStock(count: Int, adDelay: TimeInterval = 0, _ change: () -> Bool) {
        lots = 1
        // 銘柄が変わらなかった（買える銘柄が無くゲームオーバーになった・今の銘柄のまま）ときは数えない
        guard change() else { return }
        let before = stockChangeCount
        stockChangeCount += count
        guard stockChangeCount / Self.stockChangesPerAd > before / Self.stockChangesPerAd else { return }
        if adDelay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + adDelay) {
                interstitialAds.present {}
            }
        } else {
            interstitialAds.present {}
        }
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

}
