import Combine
import Foundation
import GoogleMobileAds
import UserMessagingPlatform

/// サバイバルのリワード広告（「答えを見る」と「信用取引の解放」で、広告ユニットを分けて1つずつ持つ）。
/// 広告を出せないとき（広告削除の購入者・同意なし・読み込み失敗）は、広告なしで報酬を渡して練習の邪魔をしない。
@MainActor
final class RewardedAdManager: NSObject, ObservableObject, FullScreenContentDelegate {
    enum Placement {
        /// サインの答え（パターン名）を見る
        case signalAnswer
        /// 信用取引を解放する
        case marginUnlock

        var adUnitID: String {
#if DEBUG
            return "ca-app-pub-3940256099942544/1712485313"
#else
            switch self {
            case .signalAnswer: return "ca-app-pub-8522231452310619/4762109069"
            case .marginUnlock: return "ca-app-pub-8522231452310619/6750067440"
            }
#endif
        }
    }

    /// リワード広告は読み込みから 1 時間で失効するため、少し余裕を持たせて破棄する
    private static let adExpirationInterval: TimeInterval = 55 * 60

    private var rewardedAd: RewardedAd?
    private var loadedAt: Date?
    private var isLoading = false
    private var didEarnReward = false
    enum Outcome {
        /// 最後まで見た（または広告削除・同意なしで広告を出さずに報酬を渡す）
        case earned
        /// 途中で閉じた
        case notEarned
        /// 広告を読み込めていない・表示に失敗した
        case unavailable
    }

    private var completion: ((Outcome) -> Void)?
    private var didFailToPresent = false
    private let adRemoval: AdRemovalSubscription
    private let adUnitID: String
    /// false のあいだは読み込まない（信用取引を解放済みなら、その広告はもう要らない）
    private let isNeeded: () -> Bool

    init(adRemoval: AdRemovalSubscription, placement: Placement, isNeeded: @escaping () -> Bool = { true }) {
        self.adRemoval = adRemoval
        self.adUnitID = placement.adUnitID
        self.isNeeded = isNeeded
        super.init()
    }

    /// 広告を見ないと答えを見られない状態か（ボタンの文言を変えるのに使う）
    var requiresAd: Bool {
        adRemoval.access == .free
    }

    func discardCachedAd() {
        rewardedAd = nil
        loadedAt = nil
    }

    func loadAd() {
        guard adRemoval.access == .free, ConsentInformation.shared.canRequestAds, isNeeded() else { return }
        discardExpiredAd()
        guard rewardedAd == nil, !isLoading else { return }
        isLoading = true

        Task { [weak self] in
            guard let self else { return }
            defer { isLoading = false }
            guard adRemoval.access == .free else { return }

            do {
                let ad = try await RewardedAd.load(with: adUnitID, request: Request())
                guard adRemoval.access == .free else { return }
                ad.fullScreenContentDelegate = self
                rewardedAd = ad
                loadedAt = Date()
            } catch {
                print("Failed to load rewarded ad: \(error.localizedDescription)")
            }
        }
    }

    /// 広告を出し、閉じたあとに結果を返す。
    /// 広告削除の購入者と、広告の同意がなく広告を出せない人には、広告なしで .earned を返す
    func present(completion: @escaping (Outcome) -> Void) {
        guard self.completion == nil else { return }
        guard adRemoval.access == .free, ConsentInformation.shared.canRequestAds else {
            completion(.earned)
            return
        }
        discardExpiredAd()
        guard let rewardedAd else {
            completion(.unavailable)
            loadAd()
            return
        }

        self.completion = completion
        didEarnReward = false
        didFailToPresent = false
        discardCachedAd()
        rewardedAd.present(from: nil) { [weak self] in
            self?.didEarnReward = true
        }
    }

    private func discardExpiredAd() {
        guard let loadedAt,
              Date().timeIntervalSince(loadedAt) > Self.adExpirationInterval else { return }
        discardCachedAd()
    }

    func ad(
        _ ad: FullScreenPresentingAd,
        didFailToPresentFullScreenContentWithError error: Error
    ) {
        print("Failed to present rewarded ad: \(error.localizedDescription)")
        didFailToPresent = true
        finishPresentation()
    }

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        finishPresentation()
    }

    private func finishPresentation() {
        let action = completion
        let outcome: Outcome = didFailToPresent ? .unavailable : (didEarnReward ? .earned : .notEarned)
        completion = nil
        didEarnReward = false
        didFailToPresent = false
        action?(outcome)
        loadAd()
    }
}
