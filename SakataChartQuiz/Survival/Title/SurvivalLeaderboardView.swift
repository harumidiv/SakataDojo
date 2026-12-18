import SwiftUI

/// サバイバル最高資産の全体ランキング。
/// iOS 26 の Game Center の画面は全体を指定しても友達のランキングで開くので、アプリ内で全体の順位を見せる
struct SurvivalLeaderboardView: View {
    typealias Snapshot = GameCenterManager.LeaderboardSnapshot
    typealias Entry = GameCenterManager.LeaderboardEntry

    let load: () async throws -> Snapshot
    /// 読み込めたときに呼ぶ（タイトルの順位も新しくする）
    let onLoaded: (Snapshot) -> Void
    let onOpenGameCenter: () -> Void

    private enum LoadState: Equatable {
        case loading
        case loaded(Snapshot)
        case failed
    }

    @State private var state: LoadState = .loading
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("最高資産ランキング")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("閉じる") { dismiss() }
                    }
                    ToolbarItem(placement: .bottomBar) {
                        Button("Game Centerで見る", action: onOpenGameCenter)
                            .font(.footnote)
                    }
                }
        }
        .task { await reload() }
    }

    @ViewBuilder
    private var content: some View {
        switch state {
        case .loading:
            // 読み込み後と同じ形のリストを、仮の行をぼかして先に出しておく（読み終わっても表示がずれない）
            list(Self.placeholderSnapshot)
                .redacted(reason: .placeholder)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .overlay { ProgressView() }
        case .failed:
            ContentUnavailableView {
                Label("ランキングを読み込めませんでした", systemImage: "wifi.exclamationmark")
            } actions: {
                Button("もう一度読み込む") {
                    Task { await reload() }
                }
                .buttonStyle(.bordered)
            }
        case .loaded(let snapshot) where snapshot.top.isEmpty:
            ContentUnavailableView("まだ記録がありません", systemImage: "trophy")
        case .loaded(let snapshot):
            list(snapshot)
                .refreshable { await reload(showsLoading: false) }
        }
    }

    private func list(_ snapshot: Snapshot) -> some View {
        List {
            if let rank = snapshot.rank {
                Section {
                    Label {
                        Text("全体 \(rank.rank)位（\(rank.playerCount)人中）")
                    } icon: {
                        Image(systemName: "trophy.fill")
                    }
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.orange)
                }
            }
            Section("上位") {
                ForEach(snapshot.top) { row($0) }
            }
            if !snapshot.aroundLocalPlayer.isEmpty {
                Section("あなたの周り") {
                    ForEach(snapshot.aroundLocalPlayer) { row($0) }
                }
            }
        }
    }

    /// 読み込み中に出す仮のランキング（ぼかして表示するので中身は見えない）
    private static let placeholderSnapshot: Snapshot = {
        let top = (1...12).map { rank in
            Entry(id: "placeholder\(rank)", rank: rank, name: "Player Name", score: 1_000_000, isLocalPlayer: false)
        }
        return Snapshot(
            top: top,
            aroundLocalPlayer: [],
            localPlayer: Entry(id: "placeholderMe", rank: 100, name: "Player Name", score: 1_000_000, isLocalPlayer: false),
            playerCount: 1_000
        )
    }()

    private func row(_ entry: Entry) -> some View {
        HStack(spacing: 12) {
            Text("\(entry.rank)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(Self.medalColor(for: entry.rank) ?? .secondary)
                .frame(minWidth: 32, alignment: .trailing)
            Text(entry.name)
                .lineLimit(1)
            if entry.isLocalPlayer {
                Text("あなた")
                    .font(.caption2.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(.orange))
            }
            Spacer(minLength: 8)
            Text(SurvivalView.yen(Double(entry.score)))
                .font(.subheadline.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .fontWeight(entry.isLocalPlayer ? .bold : nil)
        .listRowBackground(entry.isLocalPlayer ? Color.orange.opacity(0.15) : nil)
        .accessibilityElement(children: .combine)
    }

    private func reload(showsLoading: Bool = true) async {
        if showsLoading { state = .loading }
        do {
            let snapshot = try await load()
            state = .loaded(snapshot)
            onLoaded(snapshot)
        } catch is CancellationError {
            return
        } catch {
            // 引っ張って更新したときに失敗しても、表示中のランキングは残す
            if showsLoading || state == .loading { state = .failed }
        }
    }

    private static func medalColor(for rank: Int) -> Color? {
        switch rank {
        case 1: return Color(red: 0.85, green: 0.65, blue: 0.1)
        case 2: return Color(red: 0.6, green: 0.6, blue: 0.65)
        case 3: return Color(red: 0.7, green: 0.45, blue: 0.25)
        default: return nil
        }
    }
}

#if DEBUG
extension SurvivalLeaderboardView {
    static let previewSnapshot: Snapshot = {
        let names = ["Kabu Master", "ローソク職人", "酒田の鬼", "Trader_K", "ひよこ投資家", "三空マニア", "Bull Run", "様子見太郎"]
        let top = names.enumerated().map { index, name in
            Entry(id: "p\(index)", rank: index + 1, name: name, score: 9_800_000 - index * 870_000, isLocalPlayer: false)
        }
        let local = Entry(id: "me", rank: 128, name: "わたし", score: 1_240_000, isLocalPlayer: true)
        let around = [
            Entry(id: "a1", rank: 126, name: "Player 126", score: 1_262_000, isLocalPlayer: false),
            Entry(id: "a2", rank: 127, name: "Player 127", score: 1_250_000, isLocalPlayer: false),
            local,
            Entry(id: "a3", rank: 129, name: "Player 129", score: 1_231_000, isLocalPlayer: false),
            Entry(id: "a4", rank: 130, name: "Player 130", score: 1_228_000, isLocalPlayer: false),
        ]
        return Snapshot(top: top, aroundLocalPlayer: around, localPlayer: local, playerCount: 3_456)
    }()
}

#Preview("ランキング") {
    SurvivalLeaderboardView(
        load: { SurvivalLeaderboardView.previewSnapshot },
        onLoaded: { _ in },
        onOpenGameCenter: {}
    )
}
#endif
