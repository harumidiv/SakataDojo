import SwiftUI
import UIKit
import StoreKit
import GoogleMobileAds

func signalLabel(for direction: String) -> String {
    direction == "bullish"
        ? String(localized: "上昇サイン", comment: "上昇を示すローソク足パターン")
        : String(localized: "下落サイン", comment: "下落を示すローソク足パターン")
}

enum AppScreen {
    /// タブ（ホーム・図鑑・記録・設定）を表示している状態
    case title
    case quiz
    case results
}

enum AppTab: Hashable {
    case home
    case study
    case survival
    case settings
}

enum QuizMode: String, CaseIterable, Identifiable {
    case direction = "上昇／下落"
    case patternName = "パターン名4択"

    var id: Self { self }

    var title: String {
        switch self {
        case .direction:
            return String(localized: "上昇／下落", comment: "出題形式: 上がるか下がるかを当てる")
        case .patternName:
            return String(localized: "パターン名4択", comment: "出題形式: パターン名を4択で当てる")
        }
    }

    var prompt: String {
        switch self {
        case .direction:
            return String(localized: "このサインの方向は？")
        case .patternName:
            return String(localized: "このローソク足パターンは？")
        }
    }

    var description: String {
        switch self {
        case .direction:
            return String(localized: "チャートを見て、その後に上がるか下がるかを当てます")
        case .patternName:
            return String(localized: "ローソク足の形から、パターン名を4つの候補から選びます")
        }
    }

    var systemImage: String {
        switch self {
        case .direction:
            return "arrow.up.arrow.down"
        case .patternName:
            return "square.grid.2x2"
        }
    }
}

enum QuizChartSource: String, CaseIterable, Identifiable {
    case ideals = "基本形"
    case examples = "実戦"

    var id: Self { self }

    var label: String {
        switch self {
        case .ideals:
            return String(localized: "基本形", comment: "チャート種別の切り替え: 模式図")
        case .examples:
            return String(localized: "実戦", comment: "チャート種別の切り替え: 実際の株価チャート")
        }
    }

    var title: String {
        switch self {
        case .examples:
            return String(localized: "実戦チャートで挑戦")
        case .ideals:
            return String(localized: "基本形チャートで練習")
        }
    }

    var description: String {
        switch self {
        case .examples:
            return String(localized: "実際の日本株市場で発生したローソク足パターンです")
        case .ideals:
            return String(localized: "特徴を強調した模式図で基本形を覚えます")
        }
    }

    var systemImage: String {
        switch self {
        case .examples:
            return "chart.xyaxis.line"
        case .ideals:
            return "star.fill"
        }
    }
}

enum StudySortOrder: String, CaseIterable, Identifiable {
    case direction
    case category
    case name

    var id: Self { self }

    var title: String {
        switch self {
        case .direction:
            return String(localized: "方向別", comment: "図鑑の並べ替え: 上昇・下落サインごと")
        case .category:
            return String(localized: "分類別", comment: "図鑑の並べ替え: 三山・三川などの分類ごと")
        case .name:
            return String(localized: "名前順", comment: "図鑑の並べ替え: パターン名の順")
        }
    }
}

struct StudySection: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    let color: Color
    let patterns: [QuizPattern]
}

struct QuestionResult: Identifiable {
    let id = UUID()
    let questionNumber: Int
    let patternID: String
    let patternName: String
    let patternDescription: String
    let signalDirection: String
    let chartSubtitle: String
    let candles: [Candle]
    let dividerIndex: Int?
    let showsMarketDetails: Bool
    let selectedAnswer: String
    let correctAnswer: String
    let isCorrect: Bool
}

struct ContentView: View {
    @Environment(\.scenePhase) var scenePhase
    @Environment(\.requestReview) var requestReview
    @ObservedObject var adRemoval: AdRemovalSubscription
    @StateObject var adConsentManager: AdConsentManager
    @StateObject var interstitialAdManager: InterstitialAdManager
    /// サバイバルで銘柄が変わるときのインタースティシャル広告（クイズとは別の広告ユニット）
    @StateObject var survivalInterstitialAdManager: InterstitialAdManager
    @StateObject var rewardedAdManager: RewardedAdManager
    @StateObject var marginUnlockAdManager: RewardedAdManager
    @StateObject var studyNativeAds: StudyNativeAdManager
    @StateObject var gameCenter = GameCenterManager()
    @State var allPatterns: [QuizPattern] = []
    @State var currentPattern: QuizPattern?
    @State var currentExample: QuizExample?
    @State var quizChartSource: QuizChartSource = .ideals
    @State var quizMode: QuizMode = .direction
    @State var appScreen: AppScreen = .title
    @State var selectedTab: AppTab = .home
    @State var selectedAnswer: String?
    @State var patternChoices: [String] = []
    @State var showAnswer = false
    @State var studySearchText = ""
    @State var errorMessage: String?
    @State var questionLimit: Int? = 10  // nil = 無限
    @State var questionNumber: Int = 0
    @State var correctCount: Int = 0
    @State var patternQueue: [QuizPattern] = []
    @State var weaknessMode: Bool = false
    @State var currentStreak: Int = 0
    @State var bestStreakThisSession: Int = 0
    @State var isCompletingQuiz = false
    @State var questionResults: [QuestionResult] = []
    @State var isCorrectResultsExpanded = false
    @State var isIncorrectResultsExpanded = false
    @State var resultDate = Date()
    @State var shareImage: ResultShareImage?
    @State var showsShareError = false
    @AppStorage("patternMistakesData") var patternMistakesData: Data = Data()
    @AppStorage("allTimeBestStreak") var allTimeBestStreak: Int = 0
    @AppStorage("lastReviewRequestVersion") var lastReviewRequestVersion = ""
    @AppStorage("patternIDMigrationVersion") var patternIDMigrationVersion = 0
    @AppStorage("studySortOrder") var studySortOrder: StudySortOrder = .direction
    @AppStorage(SurvivalGame.bestAssetsKey) var survivalBestAssets: Double = 0
    @AppStorage(SurvivalAchievement.storageKey) var survivalAchievements = ""
    @AppStorage(QuizAchievement.storageKey) var quizAchievements = ""

    // デイリーチャレンジ
    @State var isDailyChallenge = false
    @State var dailyQueue: [DailyQuestion] = []
    @State var dailyStartDate = Date()
    @State var todayKey = DailyChallenge.dayKey()
    @State var homeSampleCandles: [Candle] = []
    @State var settingsBeforeDaily: (source: QuizChartSource, mode: QuizMode, limit: Int?, weakness: Bool)?
    @AppStorage("dailyLastCompletedDay") var dailyLastCompletedDay = ""
    @AppStorage("dailyStreak") var dailyStreak = 0
    @AppStorage("dailyBestStreak") var dailyBestStreak = 0
    @AppStorage("dailyLastResults") var dailyLastResults = ""  // 例: "10111"（1=正解）

    init(adRemoval: AdRemovalSubscription) {
        self.adRemoval = adRemoval
        _adConsentManager = StateObject(wrappedValue: AdConsentManager(adRemoval: adRemoval))
        _interstitialAdManager = StateObject(wrappedValue: InterstitialAdManager(adRemoval: adRemoval))
        _survivalInterstitialAdManager = StateObject(wrappedValue: InterstitialAdManager(
            adRemoval: adRemoval,
            placement: .survivalStockChange
        ))
        _rewardedAdManager = StateObject(wrappedValue: RewardedAdManager(adRemoval: adRemoval, placement: .signalAnswer))
        _marginUnlockAdManager = StateObject(wrappedValue: RewardedAdManager(
            adRemoval: adRemoval,
            placement: .marginUnlock,
            isNeeded: { !UserDefaults.standard.bool(forKey: SurvivalGame.marginUnlockedKey) }
        ))
        _studyNativeAds = StateObject(wrappedValue: StudyNativeAdManager(adRemoval: adRemoval))
    }

    let patternNames = PatternCatalog.ids

    /// Game Center にサインインし、これまでの自己ベストも送っておく（アップデート前の記録もランキングに反映される）
    func startGameCenterIfNeeded() {
        if ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("--screenshot-state=") }) { return }
        gameCenter.authenticate()
        gameCenter.submit(allTimeBestStreak, to: GameCenterManager.Leaderboard.bestStreak)
        gameCenter.submit(dailyBestStreak, to: GameCenterManager.Leaderboard.dailyBestStreak)
        gameCenter.submit(Int(survivalBestAssets.rounded()), to: GameCenterManager.Leaderboard.survivalBestAssets)
        reportAchievements()
    }

    /// 取った実績（サバイバル・クイズ）を Game Center へ送る。送り済みのものは GameCenterManager が除く
    func reportAchievements() {
        let survival = SurvivalAchievement.decode(survivalAchievements).map(\.gameCenterID)
        let quiz = QuizAchievement.decode(quizAchievements).map(\.gameCenterID)
        gameCenter.reportAchievements(Set(survival + quiz))
    }

    /// パターンIDを改名したので、保存済みの苦手記録を新しいIDへ一度だけ付け替える
    func migratePatternIDsIfNeeded() {
        guard patternIDMigrationVersion < PatternCatalog.currentMigrationVersion else { return }
        let migrated = PatternCatalog.migrateMistakes(patternMistakes)
        patternMistakesData = (try? JSONEncoder().encode(migrated)) ?? Data()
        patternIDMigrationVersion = PatternCatalog.currentMigrationVersion
    }

    var body: some View {
        Group {
            switch appScreen {
            case .title:
                mainTabs
            case .quiz:
                quizScreen
            case .results:
                resultsScreen
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            todayKey = DailyChallenge.dayKey()
            Task {
                await adRemoval.refresh()
                await adConsentManager.gatherConsentIfNeeded()
            }
        }
        .onChange(of: adRemoval.access) { _, access in
            if access == .free, scenePhase == .active {
                Task { await adConsentManager.gatherConsentIfNeeded() }
                if adConsentManager.canRequestAds {
                    interstitialAdManager.loadAd()
                    survivalInterstitialAdManager.loadAd()
                    rewardedAdManager.loadAd()
                    marginUnlockAdManager.loadAd()
                    studyNativeAds.loadAdsIfNeeded()
                }
            } else {
                interstitialAdManager.discardCachedAd()
                survivalInterstitialAdManager.discardCachedAd()
                rewardedAdManager.discardCachedAd()
                marginUnlockAdManager.discardCachedAd()
                studyNativeAds.discardAds()
            }
        }
        .onChange(of: adConsentManager.canRequestAds) { _, canRequestAds in
            if canRequestAds {
                interstitialAdManager.loadAd()
                survivalInterstitialAdManager.loadAd()
                rewardedAdManager.loadAd()
                marginUnlockAdManager.loadAd()
                studyNativeAds.loadAdsIfNeeded()
            }
        }
        .onAppear {
            if allPatterns.isEmpty, errorMessage == nil {
                migratePatternIDsIfNeeded()
                loadAllPatterns()
#if DEBUG
                configureScreenshotStateIfNeeded()
#endif
            }
            startGameCenterIfNeeded()
        }
        // 自己ベストが更新されたらランキングへ送る
        .onChange(of: allTimeBestStreak) { _, newValue in
            gameCenter.submit(newValue, to: GameCenterManager.Leaderboard.bestStreak)
        }
        .onChange(of: dailyBestStreak) { _, newValue in
            gameCenter.submit(newValue, to: GameCenterManager.Leaderboard.dailyBestStreak)
        }
        .onChange(of: survivalBestAssets) { _, newValue in
            gameCenter.submit(Int(newValue.rounded()), to: GameCenterManager.Leaderboard.survivalBestAssets)
        }
        .onChange(of: survivalAchievements) { _, _ in
            reportAchievements()
        }
        .onChange(of: quizAchievements) { _, _ in
            reportAchievements()
        }
    }

    var mainTabs: some View {
        TabView(selection: $selectedTab) {
            titleScreen
                .tabItem { Label("ホーム", systemImage: "house.fill") }
                .tag(AppTab.home)

            studyScreen
                .tabItem { Label("図鑑", systemImage: "books.vertical.fill") }
                .tag(AppTab.study)

            SurvivalView(
                onShowLeaderboards: {
                    gameCenter.showLeaderboards(leaderboardID: GameCenterManager.Leaderboard.survivalBestAssets)
                },
                loadRank: {
                    await gameCenter.loadRank(leaderboardID: GameCenterManager.Leaderboard.survivalBestAssets)
                },
                loadLeaderboard: {
                    try await gameCenter.loadGlobalLeaderboard(
                        leaderboardID: GameCenterManager.Leaderboard.survivalBestAssets
                    )
                },
                isGameCenterAuthenticated: gameCenter.isAuthenticated,
                rewardedAds: rewardedAdManager,
                marginUnlockAds: marginUnlockAdManager,
                interstitialAds: survivalInterstitialAdManager
            )
                .tabItem { Label("サバイバル", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(AppTab.survival)

            SettingsView(
                adRemoval: adRemoval,
                bestStreak: allTimeBestStreak,
                dailyStreak: displayedDailyStreak,
                dailyBestStreak: dailyBestStreak,
                hasMistakes: patternMistakes.values.contains(where: { $0 > 0 }),
                isPrivacyOptionsRequired: adConsentManager.isPrivacyOptionsRequired,
                onResetMistakes: { patternMistakesData = Data() },
                onShowLeaderboards: { gameCenter.showLeaderboards() },
                onPresentPrivacyOptions: { await adConsentManager.presentPrivacyOptionsForm() }
            )
            .tabItem { Label("記録・設定", systemImage: "gearshape.fill") }
            .tag(AppTab.settings)
        }
    }

    // MARK: - ホームの出題設定

    // MARK: - ホームの例チャート

    func loadAllPatterns() {
        var loaded: [QuizPattern] = []
        for name in patternNames {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let pattern = try? JSONDecoder().decode(QuizPattern.self, from: data) else {
                continue
            }
            loaded.append(pattern)
        }
        if loaded.isEmpty {
            errorMessage = String(localized: "JSONが見つかりません。\nXcodeで全パターンのJSONをターゲットに追加してください。", comment: "開発者向けのエラー表示")
            return
        }
        allPatterns = loaded
        pickRandom()
    }

    func returnToTitle() {
        if let saved = settingsBeforeDaily {
            quizChartSource = saved.source
            quizMode = saved.mode
            questionLimit = saved.limit
            weaknessMode = saved.weakness
            settingsBeforeDaily = nil
        }
        isDailyChallenge = false
        dailyQueue = []
        todayKey = DailyChallenge.dayKey()
        // ホームが見えていないうちに次の例を選んでおき、戻る遷移中に絵が切り替わらないようにする
        refreshHomeSampleChart()
        withAnimation(.easeInOut(duration: 0.25)) {
            appScreen = .title
            showAnswer = false
            selectedAnswer = nil
            isCompletingQuiz = false
        }
    }

    var currentAppVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "unknown"
    }

    var shouldRequestReviewForCurrentVersion: Bool {
        questionLimit != nil && lastReviewRequestVersion != currentAppVersion
    }
}

#Preview {
    ContentView(adRemoval: AdRemovalSubscription())
}
