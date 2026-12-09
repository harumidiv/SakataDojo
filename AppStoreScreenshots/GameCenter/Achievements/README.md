# サバイバルの Game Center 実績：App Store Connect 登録指示

このファイルは、App Store Connect に実績を登録する担当（人または AI）へそのまま渡せる指示書です。

## 作業の指示

App Store Connect の「酒田道場」アプリで、Game Center の実績を下の表のとおり **20個** 作成してください。

- 場所：App Store Connect →「アプリ」→ 酒田道場 →「サービス」タブ →「Game Center」→「実績」→「＋」
- 種類：すべて通常の実績です。「グループ実績」にはしないでください。
- **実績ID はアプリのコードと完全に一致させてください。** 1文字でも違うと、アプリから送った実績が届きません。実績ID は作成後に変更できません。
- 「複数回達成可能」は、すべて「いいえ」です。
- 「非表示」は、`gameOver` だけ「はい」、ほかはすべて「いいえ」です。
- ローカリゼーションは 5言語すべてで作成してください：日本語 (ja)、英語 (en)、韓国語 (ko)、ベトナム語 (vi)、繁体字中国語 (zh-Hant)。
- 画像は、全言語で同じものを使います。このフォルダ（`AppStoreScreenshots/GameCenter/Achievements/`）の `<参照名>.png` を使ってください。1024×1024、透過なしの PNG です。
- 作成したら、アプリの次のバージョンの「Game Center」欄に 20個すべてを追加してください。実績を初めて使うので、アプリの新しいバージョンと一緒に審査に提出する必要があります。
- 既存の 3つのランキング（`sakatadojo.leaderboard.*`）は変更しないでください。

## 一覧（参照名・実績ID・ポイント・非表示）

ポイントの合計は 560 です。

| 参照名 | 実績ID | ポイント | 非表示 | 画像 |
|---|---|---|---|---|
| firstTrade | sakatadojo.achievement.survival.firstTrade | 10 | いいえ | firstTrade.png |
| firstStageClear | sakatadojo.achievement.survival.firstStageClear | 10 | いいえ | firstStageClear.png |
| assets110 | sakatadojo.achievement.survival.assets110 | 5 | いいえ | assets110.png |
| assets120 | sakatadojo.achievement.survival.assets120 | 5 | いいえ | assets120.png |
| assets150 | sakatadojo.achievement.survival.assets150 | 10 | いいえ | assets150.png |
| assets200 | sakatadojo.achievement.survival.assets200 | 15 | いいえ | assets200.png |
| assets300 | sakatadojo.achievement.survival.assets300 | 20 | いいえ | assets300.png |
| assets500 | sakatadojo.achievement.survival.assets500 | 30 | いいえ | assets500.png |
| assets1000 | sakatadojo.achievement.survival.assets1000 | 40 | いいえ | assets1000.png |
| assets2000 | sakatadojo.achievement.survival.assets2000 | 50 | いいえ | assets2000.png |
| assets5000 | sakatadojo.achievement.survival.assets5000 | 70 | いいえ | assets5000.png |
| assets10000 | sakatadojo.achievement.survival.assets10000 | 100 | いいえ | assets10000.png |
| survive100Days | sakatadojo.achievement.survival.survive100Days | 30 | いいえ | survive100Days.png |
| survive300Days | sakatadojo.achievement.survival.survive300Days | 60 | いいえ | survive300Days.png |
| stageGain10 | sakatadojo.achievement.survival.stageGain10 | 30 | いいえ | stageGain10.png |
| marginUnlock | sakatadojo.achievement.survival.marginUnlock | 10 | いいえ | marginUnlock.png |
| shortProfit | sakatadojo.achievement.survival.shortProfit | 20 | いいえ | shortProfit.png |
| signalProfit | sakatadojo.achievement.survival.signalProfit | 20 | いいえ | signalProfit.png |
| gameOver | sakatadojo.achievement.survival.gameOver | 5 | **はい** | gameOver.png |
| comeback | sakatadojo.achievement.survival.comeback | 20 | いいえ | comeback.png |

## ローカリゼーション

各実績について、言語ごとに「表示名」「達成前の説明」「達成後の説明」を入力してください。

### firstTrade

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 初めての取引 | サバイバルで初めて株を売買する。 | 最初の一歩を踏み出した。相場の世界へようこそ。 |
| en | First Trade | Make your first trade in Survival. | You took the first step. Welcome to the market. |
| ko | 첫 거래 | 서바이벌에서 처음으로 주식을 매매한다. | 첫걸음을 내디뎠다. 시장에 온 것을 환영한다. |
| vi | Giao dịch đầu tiên | Thực hiện giao dịch đầu tiên trong chế độ Sinh tồn. | Bạn đã bước bước đầu tiên. Chào mừng đến với thị trường. |
| zh-Hant | 第一次交易 | 在生存模式中第一次買賣股票。 | 踏出了第一步。歡迎來到市場。 |

### firstStageClear

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 30営業日をやり切る | ゲームオーバーにならずに、1銘柄の30営業日を最後まで取引する。 | 1銘柄を最後までやり切った。次の銘柄が待っている。 |
| en | Full 30 Days | Trade one stock for all 30 trading days without a game over. | You saw one stock through to the end. The next one awaits. |
| ko | 30거래일 완주 | 게임 오버 없이 한 종목을 30거래일 끝까지 거래한다. | 한 종목을 끝까지 해냈다. 다음 종목이 기다리고 있다. |
| vi | Trọn 30 phiên | Giao dịch một mã đủ 30 phiên mà không bị thua cuộc. | Bạn đã đi hết một mã. Mã tiếp theo đang chờ. |
| zh-Hant | 撐完30個交易日 | 不遊戲結束，把一檔股票的30個交易日交易到最後。 | 把一檔股票撐到了最後。下一檔正在等你。 |

### assets110

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 資産110万円 | 総資産を110万円以上にする。 | 初めての利益。ここからが勝負。 |
| en | ¥1.1M in Assets | Reach total assets of ¥1,100,000. | Your first profit. The real game starts now. |
| ko | 자산 110만 엔 | 총자산을 110만 엔 이상으로 만든다. | 첫 수익. 진짜 승부는 지금부터다. |
| vi | Tài sản 1,1 triệu yên | Đạt tổng tài sản từ 1.100.000 yên trở lên. | Khoản lời đầu tiên. Cuộc chơi thật sự bắt đầu từ đây. |
| zh-Hant | 資產110萬日圓 | 讓總資產達到110萬日圓以上。 | 第一次獲利。真正的勝負從現在開始。 |

### assets120

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 資産120万円 | 総資産を120万円以上にする。 | 利益を積み上げ始めた。 |
| en | ¥1.2M in Assets | Reach total assets of ¥1,200,000. | You're starting to stack up gains. |
| ko | 자산 120만 엔 | 총자산을 120만 엔 이상으로 만든다. | 수익을 쌓기 시작했다. |
| vi | Tài sản 1,2 triệu yên | Đạt tổng tài sản từ 1.200.000 yên trở lên. | Bạn đã bắt đầu tích lũy lợi nhuận. |
| zh-Hant | 資產120萬日圓 | 讓總資產達到120萬日圓以上。 | 開始累積獲利了。 |

### assets150

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 資産150万円 | 総資産を150万円以上にする。 | 元手の1.5倍。流れに乗ってきた。 |
| en | ¥1.5M in Assets | Reach total assets of ¥1,500,000. | 1.5 times your starting money. You're riding the trend. |
| ko | 자산 150만 엔 | 총자산을 150만 엔 이상으로 만든다. | 원금의 1.5배. 흐름을 타기 시작했다. |
| vi | Tài sản 1,5 triệu yên | Đạt tổng tài sản từ 1.500.000 yên trở lên. | Gấp 1,5 lần vốn ban đầu. Bạn đã bắt được nhịp. |
| zh-Hant | 資產150萬日圓 | 讓總資產達到150萬日圓以上。 | 本金的1.5倍。開始跟上趨勢了。 |

### assets200

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 資産200万円 | 総資産を200万円以上にする。 | 元手を2倍にした。 |
| en | ¥2M in Assets | Reach total assets of ¥2,000,000. | You doubled your starting money. |
| ko | 자산 200만 엔 | 총자산을 200만 엔 이상으로 만든다. | 원금을 두 배로 불렸다. |
| vi | Tài sản 2 triệu yên | Đạt tổng tài sản từ 2.000.000 yên trở lên. | Bạn đã nhân đôi số vốn ban đầu. |
| zh-Hant | 資產200萬日圓 | 讓總資產達到200萬日圓以上。 | 把本金翻了一倍。 |

### assets300

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 資産300万円 | 総資産を300万円以上にする。 | 元手の3倍。腕が本物になってきた。 |
| en | ¥3M in Assets | Reach total assets of ¥3,000,000. | Three times your starting money. Your skills are getting real. |
| ko | 자산 300만 엔 | 총자산을 300만 엔 이상으로 만든다. | 원금의 3배. 실력이 진짜가 되어 간다. |
| vi | Tài sản 3 triệu yên | Đạt tổng tài sản từ 3.000.000 yên trở lên. | Gấp 3 lần vốn ban đầu. Tay nghề của bạn đã thật sự lên tầm. |
| zh-Hant | 資產300萬日圓 | 讓總資產達到300萬日圓以上。 | 本金的3倍。實力越來越扎實了。 |

### assets500

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 資産500万円 | 総資産を500万円以上にする。 | 元手の5倍。相場を読む目が育ってきた。 |
| en | ¥5M in Assets | Reach total assets of ¥5,000,000. | Five times your starting money. You're learning to read the market. |
| ko | 자산 500만 엔 | 총자산을 500만 엔 이상으로 만든다. | 원금의 5배. 시장을 읽는 눈이 자라고 있다. |
| vi | Tài sản 5 triệu yên | Đạt tổng tài sản từ 5.000.000 yên trở lên. | Gấp 5 lần vốn ban đầu. Bạn đang dần đọc được thị trường. |
| zh-Hant | 資產500萬日圓 | 讓總資產達到500萬日圓以上。 | 本金的5倍。看盤的眼光越來越準了。 |

### assets1000

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 資産1,000万円 | 総資産を1,000万円以上にする。 | 元手の10倍。もう立派な相場師。 |
| en | ¥10M in Assets | Reach total assets of ¥10,000,000. | Ten times your starting money. You're a true trader now. |
| ko | 자산 1,000만 엔 | 총자산을 1,000만 엔 이상으로 만든다. | 원금의 10배. 이제 어엿한 트레이더다. |
| vi | Tài sản 10 triệu yên | Đạt tổng tài sản từ 10.000.000 yên trở lên. | Gấp 10 lần vốn ban đầu. Giờ bạn đã là một nhà giao dịch thực thụ. |
| zh-Hant | 資產1,000萬日圓 | 讓總資產達到1,000萬日圓以上。 | 本金的10倍。已經是名副其實的操盤手了。 |

### assets2000

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 資産2,000万円 | 総資産を2,000万円以上にする。 | 元手の20倍。道場でも指折りの腕前。 |
| en | ¥20M in Assets | Reach total assets of ¥20,000,000. | Twenty times your starting money. One of the best in the dojo. |
| ko | 자산 2,000만 엔 | 총자산을 2,000만 엔 이상으로 만든다. | 원금의 20배. 도장에서도 손꼽히는 실력이다. |
| vi | Tài sản 20 triệu yên | Đạt tổng tài sản từ 20.000.000 yên trở lên. | Gấp 20 lần vốn ban đầu. Bạn thuộc hàng giỏi nhất võ đường. |
| zh-Hant | 資產2,000萬日圓 | 讓總資產達到2,000萬日圓以上。 | 本金的20倍。在道場裡也是數一數二的高手。 |

### assets5000

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 資産5,000万円 | 総資産を5,000万円以上にする。 | 元手の50倍。相場の達人の域に入った。 |
| en | ¥50M in Assets | Reach total assets of ¥50,000,000. | Fifty times your starting money. You've become a market master. |
| ko | 자산 5,000만 엔 | 총자산을 5,000만 엔 이상으로 만든다. | 원금의 50배. 시장의 달인 경지에 들어섰다. |
| vi | Tài sản 50 triệu yên | Đạt tổng tài sản từ 50.000.000 yên trở lên. | Gấp 50 lần vốn ban đầu. Bạn đã đạt tầm bậc thầy thị trường. |
| zh-Hant | 資產5,000萬日圓 | 讓總資產達到5,000萬日圓以上。 | 本金的50倍。已達到市場高手的境界。 |

### assets10000

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 資産1億円 | 総資産を1億円以上にする。 | 元手の100倍。本間宗久の再来。 |
| en | ¥100M in Assets | Reach total assets of ¥100,000,000. | 100 times your starting money. Homma Munehisa reborn. |
| ko | 자산 1억 엔 | 총자산을 1억 엔 이상으로 만든다. | 원금의 100배. 혼마 무네히사의 재래다. |
| vi | Tài sản 100 triệu yên | Đạt tổng tài sản từ 100.000.000 yên trở lên. | Gấp 100 lần vốn ban đầu. Homma Munehisa tái thế. |
| zh-Hant | 資產1億日圓 | 讓總資產達到1億日圓以上。 | 本金的100倍。本間宗久再世。 |

### survive100Days

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 通算100営業日 | 1つのゲームで、ゲームオーバーにならずに通算100営業日を進める。 | 100営業日を生き抜いた。続けることも才能。 |
| en | 100 Trading Days | Play 100 trading days in a single game without a game over. | You survived 100 trading days. Staying in the game is a skill too. |
| ko | 누적 100거래일 | 한 게임에서 게임 오버 없이 누적 100거래일을 진행한다. | 100거래일을 살아남았다. 버티는 것도 재능이다. |
| vi | 100 phiên giao dịch | Chơi tổng cộng 100 phiên trong một ván mà không bị thua cuộc. | Bạn đã trụ vững 100 phiên. Bền bỉ cũng là một tài năng. |
| zh-Hant | 累計100個交易日 | 在同一局遊戲中不遊戲結束，累計進行100個交易日。 | 撐過了100個交易日。能堅持下去也是一種才能。 |

### survive300Days

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 通算300営業日 | 1つのゲームで、ゲームオーバーにならずに通算300営業日を進める。 | 300営業日を生き抜いた。退場しないことこそ最強の技。 |
| en | 300 Trading Days | Play 300 trading days in a single game without a game over. | You survived 300 trading days. Never getting knocked out is the strongest skill. |
| ko | 누적 300거래일 | 한 게임에서 게임 오버 없이 누적 300거래일을 진행한다. | 300거래일을 살아남았다. 퇴장하지 않는 것이야말로 최강의 기술이다. |
| vi | 300 phiên giao dịch | Chơi tổng cộng 300 phiên trong một ván mà không bị thua cuộc. | Bạn đã trụ vững 300 phiên. Không bị loại mới là kỹ năng mạnh nhất. |
| zh-Hant | 累計300個交易日 | 在同一局遊戲中不遊戲結束，累計進行300個交易日。 | 撐過了300個交易日。不被淘汰才是最強的本事。 |

### stageGain10

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 1銘柄で+10% | 1銘柄の30営業日を取引し終えたとき、始めたときより資産を10%以上増やしている。 | 1銘柄で資産を10%増やした。狙いどおりの取引。 |
| en | +10% on One Stock | Finish a stock's 30 trading days with at least 10% more assets than you started with. | You grew your assets 10% on one stock. Right on target. |
| ko | 한 종목에서 +10% | 한 종목의 30거래일을 마쳤을 때 시작할 때보다 자산을 10% 이상 늘린다. | 한 종목에서 자산을 10% 늘렸다. 노린 대로의 거래다. |
| vi | +10% với một mã | Kết thúc 30 phiên của một mã với tài sản tăng ít nhất 10% so với lúc bắt đầu. | Bạn đã tăng tài sản 10% với một mã. Đúng như kế hoạch. |
| zh-Hant | 單檔+10% | 交易完一檔股票的30個交易日時，資產比開始時增加10%以上。 | 靠一檔股票讓資產增加了10%。完全照計畫進行。 |

### marginUnlock

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 信用取引デビュー | 信用取引を解放する。 | 信用取引が使えるようになった。リスク管理を忘れずに。 |
| en | Margin Debut | Unlock margin trading. | Margin trading is unlocked. Don't forget to manage your risk. |
| ko | 신용거래 데뷔 | 신용거래를 해제한다. | 신용거래를 쓸 수 있게 되었다. 리스크 관리를 잊지 말자. |
| vi | Ra mắt giao dịch ký quỹ | Mở khóa giao dịch ký quỹ. | Giao dịch ký quỹ đã được mở khóa. Đừng quên quản lý rủi ro. |
| zh-Hant | 信用交易初登場 | 解鎖信用交易。 | 可以使用信用交易了。別忘了控管風險。 |

### shortProfit

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 空売りで利益 | 空売りした株を、売った値段より安く買い戻して利益を出す。 | 下げ相場でも稼げることを知った。 |
| en | Short Sale Profit | Buy back shares you sold short at a lower price than you sold them for. | You learned you can profit from a falling market too. |
| ko | 공매도로 수익 | 공매도한 주식을 판 가격보다 싸게 되사서 수익을 낸다. | 하락장에서도 벌 수 있다는 것을 알게 되었다. |
| vi | Lời từ bán khống | Mua lại cổ phiếu đã bán khống với giá thấp hơn giá đã bán. | Bạn đã biết rằng thị trường giảm cũng có thể kiếm lời. |
| zh-Hant | 放空獲利 | 把放空的股票以低於賣出的價格買回，賺取利潤。 | 學會了在下跌行情中也能賺錢。 |

### signalProfit

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | サインに従って利益 | 上昇のサインが出た日に買う、または下落のサインが出た日に空売りし、その取引で利益を出す。 | 酒田五法のサインを読み、利益につなげた。 |
| en | Profit from a Signal | Buy on a day a bullish signal appears, or sell short on a day a bearish signal appears, and profit from that trade. | You read a Sakata signal and turned it into profit. |
| ko | 신호를 따라 수익 | 상승 신호가 나온 날 매수하거나 하락 신호가 나온 날 공매도해서 그 거래로 수익을 낸다. | 사카타 5법의 신호를 읽고 수익으로 연결했다. |
| vi | Lời theo tín hiệu | Mua vào ngày có tín hiệu tăng, hoặc bán khống vào ngày có tín hiệu giảm, rồi có lời từ giao dịch đó. | Bạn đã đọc được tín hiệu Sakata và biến nó thành lợi nhuận. |
| zh-Hant | 順著訊號獲利 | 在出現上漲訊號的那天買進，或在出現下跌訊號的那天放空，並在該筆交易中獲利。 | 讀懂了酒田五法的訊號，並轉化為獲利。 |

### gameOver（非表示）

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 退場 | 総資産が50万円を下回り、ゲームオーバーになる。 | 相場の厳しさを知った。損切りは早めに。 |
| en | Knocked Out | Let your total assets fall below ¥500,000 and get a game over. | You learned how harsh the market can be. Cut your losses early. |
| ko | 퇴장 | 총자산이 50만 엔 아래로 떨어져 게임 오버가 된다. | 시장의 냉혹함을 알게 되었다. 손절은 빠르게. |
| vi | Bị loại | Để tổng tài sản xuống dưới 500.000 yên và thua cuộc. | Bạn đã thấy thị trường khắc nghiệt thế nào. Hãy cắt lỗ sớm. |
| zh-Hant | 退場 | 總資產跌破50萬日圓，遊戲結束。 | 見識到了市場的嚴酷。停損要趁早。 |

### comeback

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 再起 | ゲームオーバーのあとに再スタートしたゲームで、総資産を100万円より増やす。 | 負けから学んだ者は強い。 |
| en | Comeback | After a game over, start again and grow your total assets above ¥1,000,000. | Those who learn from defeat come back stronger. |
| ko | 재기 | 게임 오버 후 다시 시작한 게임에서 총자산을 100만 엔보다 늘린다. | 패배에서 배운 자는 강하다. |
| vi | Vực dậy | Sau khi thua cuộc, chơi lại và đưa tổng tài sản vượt 1.000.000 yên. | Ai học được từ thất bại sẽ trở lại mạnh mẽ hơn. |
| zh-Hant | 東山再起 | 遊戲結束後重新開始，讓總資產超過100萬日圓。 | 從失敗中學習的人更強大。 |

## 画像の作り直し

画像は `AppStoreScreenshots/GameCenter/render_achievements.swift` で書き出しています。直すときは、そのスクリプトを編集してから、リポジトリのルートで次を実行してください。

```sh
swift AppStoreScreenshots/GameCenter/render_achievements.swift
```

## アプリ側の判定（参考）

判定はアプリの `SakataChartQuiz/Survival/Model/SurvivalGame.swift` で行い、実績ID は `SurvivalAchievement.swift` に定義しています。総資産は、持ち株と信用の建玉をその日の終値で評価した金額です。
