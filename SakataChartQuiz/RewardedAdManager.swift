import Combine
import Foundation
import GoogleMobileAds
import UserMessagingPlatform

/// サバイバルで「答えを見る」ときのリワード広告。
/// 広告を出せないとき（広告削除の購入者・同意なし・読み込み失敗）は、広告なしで報酬を渡して練習の邪魔をしない。
@MainActor
final class RewardedAdManager: NSObject, ObservableObject, FullScreenContentDelegate {
#if DEBUG
    private static let adUnitID = "ca-app-pub-3940256099942544/1712485313"
#else
    private static let adUnitID = "ca-app-pub-8522231452310619/4762109069"
#endif

    /// リワード広告は読み込みから 1 時間で失効するため、少し余裕を持たせて破棄する
    private static let adExpirationInterval: TimeInterval = 55 * 60

    private var rewardedAd: RewardedAd?
    private var loadedAt: Date?
    private var isLoading = false
    private var didEarnReward = false
    private var completion: ((Bool) -> Void)?
    private let adRemoval: AdRemovalSubscription

    init(adRemoval: AdRemovalSubscription) {
        self.adRemoval = adRemoval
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
        guard adRemoval.access == .free, ConsentInformation.shared.canRequestAds else { return }
        discardExpiredAd()
        guard rewardedAd == nil, !isLoading else { return }
        isLoading = true

        Task { [weak self] in
            guard let self else { return }
            defer { isLoading = false }
            guard adRemoval.access == .free else { return }

            do {
                let ad = try await RewardedAd.load(with: Self.adUnitID, request: Request())
                guard adRemoval.access == .free else { return }
                ad.fullScreenContentDelegate = self
                rewardedAd = ad
                loadedAt = Date()
            } catch {
                print("Failed to load rewarded ad: \(error.localizedDescription)")
            }
        }
    }

    /// 広告を出し、閉じたあとに報酬を渡すかどうかを返す。
    /// 最後まで見ずに閉じたら false。広告を出せないときは広告なしで true を返す
    func present(completion: @escaping (Bool) -> Void) {
        guard self.completion == nil else { return }
        guard adRemoval.access == .free, ConsentInformation.shared.canRequestAds else {
            completion(true)
            return
        }
        discardExpiredAd()
        guard let rewardedAd else {
            completion(true)
            loadAd()
            return
        }

        self.completion = completion
        didEarnReward = false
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
        // 出せなかったのはユーザーのせいではないので、答えは見せる
        didEarnReward = true
        finishPresentation()
    }

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        finishPresentation()
    }

    private func finishPresentation() {
        let action = completion
        let earned = didEarnReward
        completion = nil
        didEarnReward = false
        action?(earned)
        loadAd()
    }
}
