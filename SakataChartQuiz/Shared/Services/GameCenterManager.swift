import Combine
import GameKit
import UIKit

/// Game Center のサインインとランキングへの記録送信をまとめて扱う。
/// Game Center を使わない人でもアプリの機能はすべて今まで通り使えるようにする。
@MainActor
final class GameCenterManager: ObservableObject {
    /// App Store Connect で作成するランキングのID（ここと完全に一致させること）
    enum Leaderboard {
        /// 最高連続正解（通常クイズ・デイリー共通の自己ベスト）
        static let bestStreak = "sakatadojo.leaderboard.bestStreak"
        /// デイリーチャレンジの最長連続日数
        static let dailyBestStreak = "sakatadojo.leaderboard.dailyBestStreak"
        /// サバイバルの最高資産（円）
        static let survivalBestAssets = "sakatadojo.leaderboard.survivalBestAssets"
    }

    /// ランキングでの自分の順位
    struct Rank: Equatable {
        let rank: Int
        let playerCount: Int
    }

    /// ランキングの1行
    struct LeaderboardEntry: Identifiable, Equatable {
        let id: String
        let rank: Int
        let name: String
        let score: Int
        let isLocalPlayer: Bool
    }

    /// アプリ内に表示する全体ランキング
    struct LeaderboardSnapshot: Equatable {
        /// 上位
        let top: [LeaderboardEntry]
        /// 自分が上位に入っていないときの、自分の前後
        let aroundLocalPlayer: [LeaderboardEntry]
        let localPlayer: LeaderboardEntry?
        let playerCount: Int

        var rank: Rank? {
            localPlayer.map { Rank(rank: $0.rank, playerCount: playerCount) }
        }
    }

    /// アプリ内のランキングに出す上位の人数
    static let leaderboardTopCount = 50

    @Published private(set) var isAuthenticated = false

    /// 未サインイン時に GameKit から渡されるサインイン画面。起動直後には出さず、ランキングを開こうとしたときに出す
    private var signInViewController: UIViewController?
    private var hasStartedAuthentication = false
    /// サインイン前に送ろうとした記録。サインインできた時点でまとめて送る
    private var pendingScores: [String: Int] = [:]
    /// まだ Game Center へ送れていない実績の ID
    private var pendingAchievements: Set<String> = []
    private var isReportingAchievements = false

    func authenticate() {
        guard !hasStartedAuthentication else { return }
        hasStartedAuthentication = true

        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    print("Game Center authentication failed: \(error.localizedDescription)")
                }
                self.signInViewController = viewController
                self.isAuthenticated = GKLocalPlayer.local.isAuthenticated
                if self.isAuthenticated {
                    self.submitPendingScores()
                    self.submitPendingAchievements()
                }
            }
        }
    }

    /// 自己ベストを送る。Game Center 側で最高値だけが残るので、同じ値を何度送っても問題ない
    func submit(_ score: Int, to leaderboardID: String) {
        guard score > 0 else { return }
        pendingScores[leaderboardID] = max(pendingScores[leaderboardID] ?? 0, score)
        if isAuthenticated {
            submitPendingScores()
        }
    }

    /// 取った実績を送る。Game Center で達成済みのものは送り直さない（取ったときのバナーを何度も出さない）
    func reportAchievements(_ ids: Set<String>) {
        pendingAchievements.formUnion(ids)
        if isAuthenticated {
            submitPendingAchievements()
        }
    }

    private func submitPendingAchievements() {
        guard !isReportingAchievements, !pendingAchievements.isEmpty else { return }
        isReportingAchievements = true
        let ids = pendingAchievements
        pendingAchievements = []
        Task {
            defer {
                isReportingAchievements = false
                // 送っている間に増えた分があれば続けて送る
                if !pendingAchievements.isEmpty { submitPendingAchievements() }
            }
            do {
                let completed = Set(try await GKAchievement.loadAchievements()
                    .filter(\.isCompleted)
                    .map(\.identifier))
                let achievements = ids.subtracting(completed).map { id in
                    let achievement = GKAchievement(identifier: id)
                    achievement.percentComplete = 100
                    achievement.showsCompletionBanner = true
                    return achievement
                }
                guard !achievements.isEmpty else { return }
                try await GKAchievement.report(achievements)
            } catch {
                print("Failed to report achievements: \(error.localizedDescription)")
                // 次にサインインしたときや、次に実績を取ったときに送り直す
                pendingAchievements.formUnion(ids)
            }
        }
    }

    /// ランキングを表示する。サインインできず表示できなかったときは false を返す
    /// - Parameter leaderboardID: 指定するとランキング一覧を挟まず、そのランキングを直接開く（自分の順位の付近が見える）
    func showLeaderboards(leaderboardID: String? = nil) -> Bool {
        if isAuthenticated {
            // iOS 26 の Game Center の画面は playerScope の指定を無視して友達のランキングで開くことがある。
            // 全体の順位を確実に見せたいところでは loadGlobalLeaderboard で読んでアプリ内に表示する
            if let leaderboardID {
                GKAccessPoint.shared.trigger(leaderboardID: leaderboardID, playerScope: .global, timeScope: .allTime) { }
            } else {
                GKAccessPoint.shared.trigger(state: .leaderboards) { }
            }
            return true
        }
        if let signInViewController, let presenter = Self.topViewController() {
            presenter.present(signInViewController, animated: true)
            return true
        }
        // 一度サインインを閉じると、同じ起動中は GameKit がサインイン画面を出し直さない
        return false
    }

    /// 全体・全期間のランキングでの自分の順位を読み込む。未サインイン・未参加・通信できないときは nil
    func loadRank(leaderboardID: String) async -> Rank? {
        guard isAuthenticated else { return nil }
        do {
            guard let leaderboard = try await GKLeaderboard.loadLeaderboards(IDs: [leaderboardID]).first else { return nil }
            // 自分の順位と参加人数だけが欲しいので、ほかの人の記録は1件だけ読む
            let (localEntry, _, playerCount) = try await leaderboard.loadEntries(
                for: .global,
                timeScope: .allTime,
                range: NSRange(location: 1, length: 1)
            )
            guard let localEntry, localEntry.rank > 0 else { return nil }
            return Rank(rank: localEntry.rank, playerCount: playerCount)
        } catch {
            print("Failed to load rank for \(leaderboardID): \(error.localizedDescription)")
            return nil
        }
    }

    /// 全体・全期間のランキングを読み込む。自分が上位に入っていなければ、自分の前後2人も読む
    func loadGlobalLeaderboard(leaderboardID: String) async throws -> LeaderboardSnapshot {
        guard let leaderboard = try await GKLeaderboard.loadLeaderboards(IDs: [leaderboardID]).first else {
            throw GKError(.unknown)
        }
        // range は1始まりの NSRange（location が順位、length が人数）
        let (localEntry, topEntries, playerCount) = try await leaderboard.loadEntries(
            for: .global,
            timeScope: .allTime,
            range: NSRange(location: 1, length: Self.leaderboardTopCount)
        )
        let localPlayerID = GKLocalPlayer.local.gamePlayerID
        func convert(_ entry: GKLeaderboard.Entry) -> LeaderboardEntry {
            LeaderboardEntry(
                id: entry.player.gamePlayerID,
                rank: entry.rank,
                name: entry.player.displayName,
                score: entry.score,
                isLocalPlayer: entry.player.gamePlayerID == localPlayerID
            )
        }

        var around: [LeaderboardEntry] = []
        if let localEntry, localEntry.rank > Self.leaderboardTopCount {
            let lower = max(Self.leaderboardTopCount + 1, localEntry.rank - 2)
            let (_, aroundEntries, _) = try await leaderboard.loadEntries(
                for: .global,
                timeScope: .allTime,
                range: NSRange(location: lower, length: localEntry.rank + 2 - lower + 1)
            )
            around = aroundEntries.map(convert)
        }

        return LeaderboardSnapshot(
            top: topEntries.map(convert),
            aroundLocalPlayer: around,
            localPlayer: localEntry.flatMap { $0.rank > 0 ? convert($0) : nil },
            playerCount: playerCount
        )
    }

    private func submitPendingScores() {
        let scores = pendingScores
        pendingScores = [:]
        for (leaderboardID, score) in scores {
            Task {
                do {
                    try await GKLeaderboard.submitScore(
                        score,
                        context: 0,
                        player: GKLocalPlayer.local,
                        leaderboardIDs: [leaderboardID]
                    )
                } catch {
                    print("Failed to submit score to \(leaderboardID): \(error.localizedDescription)")
                    // 次の機会に送り直す
                    pendingScores[leaderboardID] = max(pendingScores[leaderboardID] ?? 0, score)
                }
            }
        }
    }

    private static func topViewController() -> UIViewController? {
        let root = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController
        var top = root
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
