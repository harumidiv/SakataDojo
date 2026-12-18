import SwiftUI

extension SurvivalView {
    /// 「続きから」で再開できるゲームがあるか。ゲームオーバーになったゲームは続けられないので含めない
    var hasContinuableRun: Bool {
        guard let run = game.run, game.stock != nil else { return false }
        return !run.isGameOver
    }

    var introScreen: some View {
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
                        ruleRow("arrow.triangle.2.circlepath", "合わない銘柄は、プレイ中に右上のボタンからいつでも変えられます")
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
                            showsGame = true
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
                                showsGame = game.stock != nil
                            }
                        } message: {
                            Text(Self.restartWarning)
                        }
                    }
                } else {
                    Button {
                        lots = 1
                        game.startNewRun()
                        showsGame = game.stock != nil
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
        // タイトルに戻ってきたとき・最高資産が変わったとき・サインインできたときに順位を読み直す
        // （記録の送信が Game Center に反映されるまで少しかかるので、タイトルに戻るたびに読む）
        .task(id: RankReloadKey(showsGame: showsGame, bestAssets: bestAssets, isAuthenticated: isGameCenterAuthenticated)) {
            guard !showsGame else { return }
            // 通信の失敗などで読めなかったときは、前に読めた順位を残しておく
            if let loaded = await loadRank() {
                rank = loaded
            } else if !isGameCenterAuthenticated {
                rank = nil
            }
            if !Task.isCancelled { hasLoadedRank = true }
        }
    }

    /// タイトルに出す、進行中のゲームの状況
    /// 続きのゲームがあるときのタイトル上部。今の資産を大きく出し、最高資産との差をゲージで見せる
    func dashboardCard(_ run: SurvivalRun) -> some View {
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
                Text("通算\(run.totalDays)営業日目")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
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
    var recordCard: some View {
        bestAndRankingRow
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.secondary.opacity(0.08)))
    }

    var bestAndRankingRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("最高資産")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(bestAssets > 0 ? Self.yen(bestAssets) : "—")
                    .font(.headline.monospacedDigit())
                // 日数を残していなかった頃の記録（0日）は出さない
                if bestAssets > 0, bestAssetsDays > 0 {
                    Text("通算\(bestAssetsDays)営業日で到達")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                // サインイン済みで記録があれば順位が出るはずなので、読み終わる前から行の場所を取っておく。
                // 読み込み中は仮の順位をぼかして出し、読めなかったときは場所だけ残す（カードの高さを変えない）
                if let rank {
                    rankLabel(rank)
                } else if isGameCenterAuthenticated && bestAssets > 0 {
                    rankLabel(GameCenterManager.Rank(rank: 100, playerCount: 1_000))
                        .redacted(reason: .placeholder)
                        .opacity(hasLoadedRank ? 0 : 1)
                        .accessibilityHidden(true)
                }
            }
            Spacer()
            Button {
                if isGameCenterAuthenticated {
                    showsLeaderboard = true
                } else if !onShowLeaderboards() {
                    // 未サインインなら onShowLeaderboards がサインイン画面を出す。出せなければ案内する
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

    func rankLabel(_ rank: GameCenterManager.Rank) -> some View {
        Label {
            Text("全体 \(rank.rank)位（\(rank.playerCount)人中）")
        } icon: {
            Image(systemName: "trophy.fill")
        }
        .font(.caption.bold().monospacedDigit())
        .foregroundStyle(.orange)
        .padding(.top, 2)
    }

    func ruleRow(_ systemImage: String, _ text: LocalizedStringKey) -> some View {
        Label {
            Text(text).font(.subheadline)
        } icon: {
            Image(systemName: systemImage).foregroundStyle(.orange)
        }
    }
}

/// 順位を読み直すきっかけ
private struct RankReloadKey: Equatable {
    let showsGame: Bool
    let bestAssets: Double
    let isAuthenticated: Bool
}
