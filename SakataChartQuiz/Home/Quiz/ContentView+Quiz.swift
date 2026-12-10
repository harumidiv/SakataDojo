import SwiftUI
import UIKit
import StoreKit
import GoogleMobileAds

extension ContentView {
    var patternMistakes: [String: Int] {
        (try? JSONDecoder().decode([String: Int].self, from: patternMistakesData)) ?? [:]
    }

    func recordResult(patternName: String, correct: Bool) {
        var m = patternMistakes
        m[patternName] = correct
            ? max(0, (m[patternName] ?? 0) - 1)
            : (m[patternName] ?? 0) + 1
        patternMistakesData = (try? JSONEncoder().encode(m)) ?? Data()
    }

    func weightedRandom(from patterns: [QuizPattern]) -> QuizPattern? {
        guard !patterns.isEmpty else { return nil }
        let m = patternMistakes
        let weights = patterns.map { max(1, (m[$0.pattern] ?? 0) * 2 + 1) }
        let total = weights.reduce(0, +)
        var rand = Int.random(in: 0..<total)
        for (p, w) in zip(patterns, weights) {
            rand -= w
            if rand < 0 { return p }
        }
        return patterns.last
    }

    var displayCandles: [Candle] {
        switch quizChartSource {
        case .examples:
            guard let ex = currentExample else { return [] }
            return showAnswer ? ex.quizCandles + ex.answerCandles : ex.quizCandles
        case .ideals:
            guard let pattern = currentPattern else { return [] }
            let base = idealPatternCandles[pattern.pattern] ?? []
            if showAnswer, let answer = idealPatternAnswerCandles[pattern.pattern] {
                return base + answer
            }
            return base
        }
    }

    var dividerIndex: Int? {
        guard showAnswer else { return nil }
        switch quizChartSource {
        case .examples:
            guard let ex = currentExample else { return nil }
            return ex.quizCandles.count
        case .ideals:
            guard let pattern = currentPattern,
                  idealPatternAnswerCandles[pattern.pattern] != nil else { return nil }
            return idealPatternCandles[pattern.pattern]?.count
        }
    }

    var answerOptions: [String] {
        switch quizMode {
        case .direction:
            return ["bullish", "bearish"]
        case .patternName:
            return patternChoices
        }
    }

    var correctAnswer: String? {
        guard let pattern = currentPattern else { return nil }
        switch quizMode {
        case .direction:
            return pattern.direction
        case .patternName:
            return pattern.pattern
        }
    }

    var isCorrect: Bool? {
        guard let selectedAnswer, let correctAnswer else { return nil }
        return selectedAnswer == correctAnswer
    }

    var isLastQuestion: Bool {
        guard let questionLimit else { return false }
        return questionNumber >= questionLimit
    }

    var quizScreen: some View {
        VStack(spacing: 0) {
            // ヘッダー
            if let pattern = currentPattern {
                HStack(spacing: 12) {
                    Button {
                        returnToTitle()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.subheadline.bold())
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            if showAnswer {
                                Circle()
                                    .fill(pattern.direction == "bullish" ? Color.red : Color.blue)
                                    .frame(width: 14, height: 14)
                            }
                            Text(showAnswer ? pattern.localizedName : "???")
                                .font(.title2).bold()
                            if showAnswer {
                                Text(signalLabel(for: pattern.direction))
                                    .font(.caption).bold()
                                    .foregroundStyle(pattern.direction == "bullish" ? .red : .blue)
                            }
                        }
                        Text(quizSubtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        if let limit = questionLimit {
                            Text("\(questionNumber)/\(limit)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        if currentStreak >= 2 {
                            HStack(spacing: 2) {
                                Image(systemName: "bolt.fill")
                                    .font(.caption2)
                                Text("\(currentStreak)連続")
                                    .font(.caption.monospacedDigit())
                            }
                            .foregroundStyle(.orange)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }

            if let limit = questionLimit {
                GeometryReader { geo in
                    let progress = CGFloat(questionNumber) / CGFloat(limit)
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(Color(.systemFill))
                        Rectangle()
                            .fill(Color.accentColor)
                            .frame(width: geo.size.width * progress)
                            .animation(.easeInOut(duration: 0.3), value: progress)
                    }
                }
                .frame(height: 3)
            } else {
                Divider()
            }

            // チャート
            if let error = errorMessage {
                Spacer()
                Text(error)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding()
                Spacer()
            } else if displayCandles.isEmpty {
                Spacer()
                ProgressView("データ読み込み中...")
                Spacer()
            } else {
                CandlestickChartView(
                    candles: displayCandles,
                    dividerIndex: dividerIndex,
                    showsVolume: quizChartSource == .examples,
                    showsMovingAverages: quizChartSource == .examples
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }

            Divider()

            // クイズ操作
            VStack(spacing: 12) {
                if currentPattern != nil {
                    if !showAnswer {
                        Text(quizMode.prompt)
                            .font(.headline)

                        LazyVGrid(
                            columns: [GridItem(.flexible()), GridItem(.flexible())],
                            spacing: 10
                        ) {
                            ForEach(answerOptions, id: \.self) { answer in
                                Button {
                                    submitAnswer(answer)
                                } label: {
                                    Text(answerLabel(for: answer))
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .lineLimit(2)
                                        .minimumScaleFactor(0.8)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    } else if let pattern = currentPattern, let isCorrect {
                        Label(
                            isCorrect ? String(localized: "正解！") : String(localized: "不正解"),
                            systemImage: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill"
                        )
                        .font(.headline)
                        .foregroundStyle(isCorrect ? Color.green : Color.orange)

                        if !isCorrect, let correctAnswer {
                            Text("正解: \(answerLabel(for: correctAnswer))")
                                .font(.subheadline).bold()
                        }

                        Text(pattern.localizedDescription)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Button {
                            nextQuestion()
                        } label: {
                            Text(isLastQuestion ? String(localized: "結果を見る") : String(localized: "次の問題"))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(isCompletingQuiz)
                    }
                }
            }
            .frame(maxWidth: 600)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    func pickRandom() {
        if isDailyChallenge {
            guard !dailyQueue.isEmpty else { return }
            let question = dailyQueue.removeFirst()
            currentPattern = question.pattern
            currentExample = question.example
            patternChoices = question.choices
            return
        }

        let pattern: QuizPattern
        if !weaknessMode && quizChartSource == .ideals {
            if patternQueue.isEmpty { buildPatternQueue() }
            guard !patternQueue.isEmpty else { return }
            pattern = patternQueue.removeFirst()
        } else {
            let available: [QuizPattern]
            switch quizChartSource {
            case .examples:
                available = allPatterns.filter { !$0.examples.isEmpty }
            case .ideals:
                available = allPatterns.filter { !(idealPatternCandles[$0.pattern] ?? []).isEmpty }
            }
            let candidates = available.count > 1
                ? available.filter { $0.pattern != currentPattern?.pattern }
                : available
            guard let picked = weaknessMode
                ? weightedRandom(from: candidates)
                : candidates.randomElement()
            else { return }
            pattern = picked
        }
        currentPattern = pattern
        currentExample = quizChartSource == .examples ? pattern.examples.randomElement() : nil
        patternChoices = makePatternChoices(correctPattern: pattern.pattern)
    }

#if DEBUG
    func configureScreenshotStateIfNeeded() {
        guard let argument = ProcessInfo.processInfo.arguments.first(where: {
            $0.hasPrefix("--screenshot-state=")
        }) else { return }

        let state = String(argument.dropFirst("--screenshot-state=".count))

        // スクショごとに見た目が被らないよう、画面ごとに別のパターンを表示する
        let screenshotPatterns: [String: (pattern: String, choices: [String])] = [
            "direction": ("宵の明星", ["宵の明星", "明けの明星", "三羽烏", "赤三兵"]),
            "pattern": ("陽の包み線", ["陽のはらみ線", "陽の包み線", "毛抜き底", "切り込み線"]),
            "answer": ("三羽烏", ["三羽烏", "赤三兵", "宵の明星", "明けの明星"]),
            "ideal": ("赤三兵", ["赤三兵", "三羽烏", "明けの明星", "宵の明星"])
        ]
        let screenshotPattern = screenshotPatterns[state] ?? screenshotPatterns["ideal"]!

        if let pattern = allPatterns.first(where: { $0.pattern == screenshotPattern.pattern }),
           let example = pattern.examples.first {
            currentPattern = pattern
            currentExample = example
            patternChoices = screenshotPattern.choices
        }

        selectedAnswer = nil
        showAnswer = false
        questionNumber = 0

        switch state {
        case "direction":
            quizMode = .direction
            appScreen = .quiz
        case "pattern":
            quizMode = .patternName
            appScreen = .quiz
        case "answer":
            quizMode = .direction
            selectedAnswer = currentPattern?.direction
            showAnswer = true
            questionNumber = 1
            appScreen = .quiz
        case "ideal":
            quizChartSource = .ideals
            quizMode = .patternName
            currentExample = nil
            appScreen = .quiz
        case "study":
            selectedTab = .study
            appScreen = .title
        case "settings":
            selectedTab = .settings
            appScreen = .title
        case "survival", "survival-play":
            selectedTab = .survival
            appScreen = .title
        case "results":
            // 間違いが多くて下に長くなる結果画面を確認するためのダミー結果
            quizChartSource = .ideals
            quizMode = .patternName
            questionResults = allPatterns.prefix(10).enumerated().map { index, pattern in
                let isCorrect = index % 3 == 0
                return QuestionResult(
                    questionNumber: index + 1,
                    patternID: pattern.pattern,
                    patternName: pattern.localizedName,
                    patternDescription: pattern.localizedDescription,
                    signalDirection: pattern.direction,
                    chartSubtitle: String(localized: "お手本チャート（模式図）"),
                    candles: idealPatternCandles[pattern.pattern] ?? [],
                    dividerIndex: nil,
                    showsMarketDetails: false,
                    selectedAnswer: isCorrect ? pattern.localizedName : allPatterns[(index + 1) % allPatterns.count].localizedName,
                    correctAnswer: pattern.localizedName,
                    isCorrect: isCorrect
                )
            }
            questionNumber = questionResults.count
            correctCount = questionResults.filter(\.isCorrect).count
            isIncorrectResultsExpanded = true
            appScreen = .results
        default:
            appScreen = .title
        }
    }
#endif

    func makePatternChoices(correctPattern: String) -> [String] {
        let distractors = allPatterns
            .map(\.pattern)
            .filter { $0 != correctPattern && !PatternCatalog.areLookAlike($0, correctPattern) }
            .shuffled()
            .prefix(3)
        return ([correctPattern] + Array(distractors)).shuffled()
    }

    func answerLabel(for answer: String) -> String {
        switch answer {
        case "bullish":
            return String(localized: "上昇 ↗", comment: "回答ボタン: 上昇")
        case "bearish":
            return String(localized: "下落 ↘", comment: "回答ボタン: 下落")
        default:
            return PatternText.name(for: answer)
        }
    }

    var quizSubtitle: String {
        switch quizChartSource {
        case .examples:
            guard let ex = currentExample else { return String(localized: "実例チャート") }
            return "\(ex.ticker) \(ex.name)  \(ex.quizCandles.last?.date ?? "")"
        case .ideals:
            return String(localized: "お手本チャート（模式図）")
        }
    }

    func submitAnswer(_ answer: String) {
        guard !showAnswer else { return }

        let isCorrect = answer == correctAnswer
        let feedbackGenerator = UINotificationFeedbackGenerator()
        feedbackGenerator.notificationOccurred(isCorrect ? .success : .error)
        SoundEffectPlayer.shared.play(isCorrect ? .correct : .wrong)

        withAnimation {
            selectedAnswer = answer
            showAnswer = true
            questionNumber += 1
        }
    }

    func startQuiz() {
        showAnswer = false
        selectedAnswer = nil
        isCompletingQuiz = false
        questionNumber = 0
        correctCount = 0
        currentStreak = 0
        bestStreakThisSession = 0
        questionResults = []
        isCorrectResultsExpanded = false
        isIncorrectResultsExpanded = false
        interstitialAdManager.loadAd()
        SoundEffectPlayer.shared.prepare()
        buildPatternQueue()
        pickRandom()
        withAnimation(.easeInOut(duration: 0.25)) {
            appScreen = .quiz
        }
    }

    func buildPatternQueue() {
        guard quizChartSource == .ideals else {
            patternQueue = []
            return
        }
        let available = allPatterns.filter { !(idealPatternCandles[$0.pattern] ?? []).isEmpty }
        patternQueue = available.shuffled()
    }

    func nextQuestion() {
        guard !isCompletingQuiz else { return }

        if let pattern = currentPattern, let correct = isCorrect {
            saveQuestionResult(pattern: pattern, isCorrect: correct)
            if correct {
                correctCount += 1
                currentStreak += 1
                if currentStreak > bestStreakThisSession { bestStreakThisSession = currentStreak }
                if currentStreak > allTimeBestStreak { allTimeBestStreak = currentStreak }
            } else {
                currentStreak = 0
            }
            recordResult(patternName: pattern.pattern, correct: correct)
            checkAnswerAchievements(pattern: pattern, correct: correct)
        }

        if isLastQuestion {
            checkQuizCompletionAchievements()
            isIncorrectResultsExpanded = !incorrectQuestionResults.isEmpty
            isCorrectResultsExpanded = incorrectQuestionResults.isEmpty && !correctQuestionResults.isEmpty
            if isDailyChallenge { completeDailyChallenge() }

            // 先に結果画面へ切り替えてから広告を出し、閉じたときに最後の問題が一瞬見えないようにする
            isCompletingQuiz = true
            showAnswer = false
            selectedAnswer = nil
            resultDate = Date()
            appScreen = .results

            if shouldRequestReviewForCurrentVersion {
                lastReviewRequestVersion = currentAppVersion
                Task { @MainActor in
                    // 結果画面へ切り替わってからレビュー依頼を表示する
                    try? await Task.sleep(for: .milliseconds(500))
                    requestReview()
                    isCompletingQuiz = false
                }
                return
            }

            Task { @MainActor in
                interstitialAdManager.present {
                    isCompletingQuiz = false
                }
            }
            return
        }

        showAnswer = false
        selectedAnswer = nil
        pickRandom()
    }

    /// 1問答えたあとの実績（連続正解・全パターン・弱点強化モードの解放）
    func checkAnswerAchievements(pattern: QuizPattern, correct: Bool) {
        if correct {
            for tier in QuizAchievement.streakTiers where currentStreak >= tier.streak {
                QuizAchievement.earn(tier.achievement)
            }
            let correctPatterns = QuizAchievement.insert(pattern.pattern, intoSetAt: QuizAchievement.correctPatternsKey)
            let allIDs = Set(allPatterns.map(\.pattern))
            if !allIDs.isEmpty, allIDs.isSubset(of: correctPatterns) {
                QuizAchievement.earn(.allPatterns)
            }
        } else if patternMistakes.values.reduce(0, +) >= 50 {
            // ホーム画面の「あと○問ミスで弱点強化モード解放」と同じ条件
            QuizAchievement.earn(.weaknessUnlock)
        }
    }

    /// クイズを最後まで解いたときの実績（初クリア・全問正解・デイリー）
    func checkQuizCompletionAchievements() {
        QuizAchievement.earn(.firstQuiz)
        let isPerfect = questionNumber > 0 && correctCount == questionNumber
        if isDailyChallenge {
            QuizAchievement.earn(.dailyFirst)
            if isPerfect { QuizAchievement.earn(.dailyPerfect) }
            return
        }
        guard isPerfect, let questionLimit else { return }
        if questionLimit >= 10 { QuizAchievement.earn(.perfect10) }
        if questionLimit >= 30 { QuizAchievement.earn(.perfect30) }
        if questionLimit >= 10, quizMode == .patternName, quizChartSource == .examples {
            QuizAchievement.earn(.perfectExamples)
        }
    }

    func saveQuestionResult(pattern: QuizPattern, isCorrect: Bool) {
        guard let selectedAnswer, let correctAnswer else { return }

        questionResults.append(
            QuestionResult(
                questionNumber: questionNumber,
                patternID: pattern.pattern,
                patternName: pattern.localizedName,
                patternDescription: pattern.localizedDescription,
                signalDirection: pattern.direction,
                chartSubtitle: quizSubtitle,
                candles: displayCandles,
                dividerIndex: dividerIndex,
                showsMarketDetails: quizChartSource == .examples,
                selectedAnswer: answerLabel(for: selectedAnswer),
                correctAnswer: answerLabel(for: correctAnswer),
                isCorrect: isCorrect
            )
        )
    }
}
