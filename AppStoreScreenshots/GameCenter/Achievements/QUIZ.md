# クイズの Game Center 実績：App Store Connect 登録指示

このファイルは、App Store Connect に実績を登録する担当（人または AI）へそのまま渡せる指示書です。サバイバルの実績は [README.md](README.md) にあります。

## 作業の指示

App Store Connect の「酒田道場」アプリで、Game Center の実績を下の表のとおり **15個** 作成してください。

- 場所：App Store Connect →「アプリ」→ 酒田道場 →「サービス」タブ →「Game Center」→「実績」→「＋」
- 種類：すべて通常の実績です。「グループ実績」にはしないでください。
- **実績ID はアプリのコードと完全に一致させてください。** 1文字でも違うと、アプリから送った実績が届きません。実績ID は作成後に変更できません。
- 「複数回達成可能」は、すべて「いいえ」です。
- 「非表示」は、すべて「いいえ」です。
- ローカリゼーションは 5言語すべてで作成してください：日本語 (ja)、英語 (en)、韓国語 (ko)、ベトナム語 (vi)、繁体字中国語 (zh-Hant)。
- 画像は、全言語で同じものを使います。`AppStoreScreenshots/GameCenter/Achievements/Quiz/` の `<参照名>.png` を使ってください。1024×1024、透過なしの PNG です。
- 作成したら、アプリの次のバージョン（2.0.0）の「Game Center」欄に 15個すべてを追加してください。
- 既存のランキング（`sakatadojo.leaderboard.*`）と、サバイバルの実績（`sakatadojo.achievement.survival.*`）は変更しないでください。

## 一覧（参照名・実績ID・ポイント・非表示）

ポイントの合計は 300 です（サバイバルの 560 と合わせて 860。アプリ全体の上限は 1,000）。

| 参照名 | 実績ID | ポイント | 非表示 | 画像（Quiz/） |
|---|---|---|---|---|
| firstQuiz | sakatadojo.achievement.quiz.firstQuiz | 5 | いいえ | firstQuiz.png |
| basicsComplete | sakatadojo.achievement.quiz.basicsComplete | 5 | いいえ | basicsComplete.png |
| streak10 | sakatadojo.achievement.quiz.streak10 | 10 | いいえ | streak10.png |
| streak30 | sakatadojo.achievement.quiz.streak30 | 20 | いいえ | streak30.png |
| streak50 | sakatadojo.achievement.quiz.streak50 | 40 | いいえ | streak50.png |
| streak100 | sakatadojo.achievement.quiz.streak100 | 60 | いいえ | streak100.png |
| perfect10 | sakatadojo.achievement.quiz.perfect10 | 10 | いいえ | perfect10.png |
| perfect30 | sakatadojo.achievement.quiz.perfect30 | 30 | いいえ | perfect30.png |
| perfectExamples | sakatadojo.achievement.quiz.perfectExamples | 30 | いいえ | perfectExamples.png |
| dailyFirst | sakatadojo.achievement.quiz.dailyFirst | 5 | いいえ | dailyFirst.png |
| dailyPerfect | sakatadojo.achievement.quiz.dailyPerfect | 15 | いいえ | dailyPerfect.png |
| daily7 | sakatadojo.achievement.quiz.daily7 | 20 | いいえ | daily7.png |
| daily30 | sakatadojo.achievement.quiz.daily30 | 30 | いいえ | daily30.png |
| weaknessUnlock | sakatadojo.achievement.quiz.weaknessUnlock | 10 | いいえ | weaknessUnlock.png |
| allPatterns | sakatadojo.achievement.quiz.allPatterns | 10 | いいえ | allPatterns.png |

## ローカリゼーション

各実績について、言語ごとに「表示名」「達成前の説明」「達成後の説明」を入力してください。

### firstQuiz

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 初めてのクイズ | クイズを初めて最後まで解く。 | 稽古の始まり！ |
| en | First Quiz | Finish a quiz for the first time. | Your training begins! |
| ko | 첫 퀴즈 | 처음으로 퀴즈를 끝까지 푼다. | 수련의 시작! |
| vi | Bài đố đầu tiên | Làm xong một bài đố lần đầu tiên. | Buổi luyện tập bắt đầu! |
| zh-Hant | 第一次測驗 | 第一次把測驗答到最後。 | 修練開始了！ |

### basicsComplete

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 初心者モード修了 | 初心者モードの2つのテーマをどちらも最後まで学ぶ。 | ローソク足の読み方と酒田五法の成り立ちを覚えた |
| en | Beginner Course Complete | Finish both topics in Beginner mode. | You learned how to read candlesticks and where the Sakata method came from |
| ko | 초보자 모드 수료 | 초보자 모드의 두 가지 주제를 모두 끝까지 배운다. | 캔들 차트 읽는 법과 사카타 5법의 유래를 익혔다 |
| vi | Hoàn thành chế độ người mới | Học hết cả hai chủ đề trong chế độ người mới. | Bạn đã biết cách đọc nến và nguồn gốc của phương pháp Sakata |
| zh-Hant | 新手模式結業 | 把新手模式的兩個主題都學到最後。 | 學會了K線的看法與酒田五法的由來 |

### streak10

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 10問連続正解 | 1回のクイズの中で10問連続で正解する。 | 目が慣れてきた |
| en | 10 in a Row | Answer 10 questions in a row correctly in one quiz. | Your eyes are getting used to the charts |
| ko | 10문제 연속 정답 | 한 번의 퀴즈에서 10문제 연속으로 정답을 맞힌다. | 눈이 차트에 익숙해지고 있다 |
| vi | Đúng 10 câu liên tiếp | Trả lời đúng 10 câu liên tiếp trong một bài đố. | Mắt bạn đã quen dần với biểu đồ |
| zh-Hant | 連續答對10題 | 在一次測驗中連續答對10題。 | 眼睛漸漸習慣了 |

### streak30

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 30問連続正解 | 1回のクイズの中で30問連続で正解する。 | 迷いが消えてきた |
| en | 30 in a Row | Answer 30 questions in a row correctly in one quiz. | Your doubts are fading |
| ko | 30문제 연속 정답 | 한 번의 퀴즈에서 30문제 연속으로 정답을 맞힌다. | 망설임이 사라지고 있다 |
| vi | Đúng 30 câu liên tiếp | Trả lời đúng 30 câu liên tiếp trong một bài đố. | Sự do dự đang biến mất |
| zh-Hant | 連續答對30題 | 在一次測驗中連續答對30題。 | 猶豫漸漸消失了 |

### streak50

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 50問連続正解 | 1回のクイズの中で50問連続で正解する。 | 一目でわかる域に入った |
| en | 50 in a Row | Answer 50 questions in a row correctly in one quiz. | You can tell at a glance now |
| ko | 50문제 연속 정답 | 한 번의 퀴즈에서 50문제 연속으로 정답을 맞힌다. | 한눈에 알아보는 경지에 들어섰다 |
| vi | Đúng 50 câu liên tiếp | Trả lời đúng 50 câu liên tiếp trong một bài đố. | Giờ bạn chỉ cần nhìn qua là biết |
| zh-Hant | 連續答對50題 | 在一次測驗中連續答對50題。 | 已達到一眼看穿的境界 |

### streak100

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 100問連続正解 | 1回のクイズの中で100問連続で正解する。 | 酒田五法の師範代！ |
| en | 100 in a Row | Answer 100 questions in a row correctly in one quiz. | A true instructor of the Sakata method! |
| ko | 100문제 연속 정답 | 한 번의 퀴즈에서 100문제 연속으로 정답을 맞힌다. | 사카타 5법의 사범대리! |
| vi | Đúng 100 câu liên tiếp | Trả lời đúng 100 câu liên tiếp trong một bài đố. | Bậc thầy phương pháp Sakata! |
| zh-Hant | 連續答對100題 | 在一次測驗中連續答對100題。 | 酒田五法的代理師範！ |

### perfect10

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 10問全問正解 | 10問以上のクイズで全問正解する。 | 免状にふさわしい腕前 |
| en | Perfect 10 | Get every question right in a quiz of 10 or more questions. | Skills worthy of a certificate |
| ko | 10문제 전부 정답 | 10문제 이상의 퀴즈에서 모두 정답을 맞힌다. | 면허장에 걸맞은 실력 |
| vi | Đúng hết 10 câu | Trả lời đúng tất cả câu trong một bài đố từ 10 câu trở lên. | Tay nghề xứng đáng với giấy chứng nhận |
| zh-Hant | 10題全對 | 在10題以上的測驗中全部答對。 | 配得上證書的實力 |

### perfect30

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 30問全問正解 | 30問のクイズで全問正解する。 | 一問も落とさない集中力 |
| en | Perfect 30 | Get every question right in a 30-question quiz. | Focus that never misses a single question |
| ko | 30문제 전부 정답 | 30문제 퀴즈에서 모두 정답을 맞힌다. | 한 문제도 놓치지 않는 집중력 |
| vi | Đúng hết 30 câu | Trả lời đúng tất cả câu trong bài đố 30 câu. | Sự tập trung không bỏ sót câu nào |
| zh-Hant | 30題全對 | 在30題的測驗中全部答對。 | 一題都不失手的專注力 |

### perfectExamples

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 実戦で全問正解 | 実戦チャートのパターン名4択（10問以上）で全問正解する。 | 本物のチャートでも見抜ける！ |
| en | Perfect on Real Charts | Get every question right in a real-chart pattern-name quiz (4 choices, 10 or more questions). | You can spot patterns on real charts too! |
| ko | 실전에서 전부 정답 | 실전 차트의 패턴 이름 4지선다(10문제 이상)에서 모두 정답을 맞힌다. | 진짜 차트에서도 꿰뚫어 볼 수 있다! |
| vi | Đúng hết với biểu đồ thực | Trả lời đúng tất cả câu trong bài đố tên mẫu hình 4 lựa chọn với biểu đồ thực (từ 10 câu). | Bạn nhận ra mẫu hình cả trên biểu đồ thực! |
| zh-Hant | 實戰全對 | 在實戰圖表的型態名稱四選一（10題以上）中全部答對。 | 在真實圖表上也能看穿！ |

### dailyFirst

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | デイリー初挑戦 | デイリーチャレンジを初めて最後まで解く。 | 毎日の稽古が始まった |
| en | First Daily Challenge | Finish the Daily Challenge for the first time. | Your daily training has begun |
| ko | 데일리 첫 도전 | 데일리 챌린지를 처음으로 끝까지 푼다. | 매일의 수련이 시작되었다 |
| vi | Thử thách ngày đầu tiên | Làm xong Thử thách hằng ngày lần đầu tiên. | Buổi luyện tập mỗi ngày đã bắt đầu |
| zh-Hant | 首次每日挑戰 | 第一次把每日挑戰答到最後。 | 每天的修練開始了 |

### dailyPerfect

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | デイリー全問正解 | デイリーチャレンジで全問正解する。 | 今日の相場は読み切った！ |
| en | Perfect Daily | Get every question right in the Daily Challenge. | You read today's market perfectly! |
| ko | 데일리 전부 정답 | 데일리 챌린지에서 모두 정답을 맞힌다. | 오늘의 시장은 완벽하게 읽었다! |
| vi | Đúng hết thử thách ngày | Trả lời đúng tất cả câu trong Thử thách hằng ngày. | Bạn đã đọc trọn thị trường hôm nay! |
| zh-Hant | 每日挑戰全對 | 在每日挑戰中全部答對。 | 今天的行情完全看透了！ |

### daily7

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | デイリー7日連続 | デイリーチャレンジを7日続けて解く。 | 1週間休まず稽古した |
| en | 7-Day Daily Streak | Finish the Daily Challenge 7 days in a row. | A full week of training without a break |
| ko | 데일리 7일 연속 | 데일리 챌린지를 7일 연속으로 푼다. | 일주일 동안 쉬지 않고 수련했다 |
| vi | 7 ngày liên tiếp | Làm Thử thách hằng ngày 7 ngày liên tiếp. | Một tuần luyện tập không nghỉ |
| zh-Hant | 每日挑戰連續7天 | 連續7天完成每日挑戰。 | 一整週不間斷地修練 |

### daily30

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | デイリー30日連続 | デイリーチャレンジを30日続けて解く。 | 続けることこそ上達の近道 |
| en | 30-Day Daily Streak | Finish the Daily Challenge 30 days in a row. | Keeping at it is the fastest way to improve |
| ko | 데일리 30일 연속 | 데일리 챌린지를 30일 연속으로 푼다. | 꾸준함이야말로 실력 향상의 지름길 |
| vi | 30 ngày liên tiếp | Làm Thử thách hằng ngày 30 ngày liên tiếp. | Bền bỉ chính là con đường tiến bộ nhanh nhất |
| zh-Hant | 每日挑戰連續30天 | 連續30天完成每日挑戰。 | 持之以恆才是進步的捷徑 |

### weaknessUnlock

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 弱点強化モード解放 | 苦手の記録をためて、弱点強化モードを解放する。 | 間違いは伸びしろ！ |
| en | Weak Spot Mode Unlocked | Build up your record of mistakes and unlock Weak Spot mode. | Every mistake is room to grow! |
| ko | 약점 강화 모드 해제 | 틀린 기록을 쌓아 약점 강화 모드를 해제한다. | 실수는 성장의 여지! |
| vi | Mở khóa chế độ luyện điểm yếu | Tích lũy các lần sai để mở khóa chế độ luyện điểm yếu. | Mỗi lần sai là một cơ hội tiến bộ! |
| zh-Hant | 解鎖弱點強化模式 | 累積答錯的紀錄，解鎖弱點強化模式。 | 錯誤就是成長的空間！ |

### allPatterns

| 言語 | 表示名 | 達成前の説明 | 達成後の説明 |
|---|---|---|---|
| ja | 全パターン制覇 | すべてのパターンを、どの出題形式でもよいので1回ずつ正解する。 | 図鑑のすべてを見抜いた！ |
| en | All Patterns Mastered | Answer every pattern correctly at least once, in any quiz format. | You've seen through every pattern in the guide! |
| ko | 모든 패턴 정복 | 모든 패턴을 출제 형식과 관계없이 한 번씩 맞힌다. | 도감의 모든 패턴을 꿰뚫어 봤다! |
| vi | Chinh phục mọi mẫu hình | Trả lời đúng mỗi mẫu hình ít nhất một lần, ở bất kỳ dạng câu hỏi nào. | Bạn đã nhìn thấu mọi mẫu hình trong sổ tay! |
| zh-Hant | 制霸所有型態 | 不論出題形式，每種型態都至少答對一次。 | 看穿了圖鑑裡的所有型態！ |

## 画像の作り直し

画像は `AppStoreScreenshots/GameCenter/render_achievements.swift` で書き出しています（サバイバルと共通）。直すときは、そのスクリプトを編集してから、リポジトリのルートで次を実行してください。

```sh
swift AppStoreScreenshots/GameCenter/render_achievements.swift
```

## アプリ側の判定（参考）

実績ID は `SakataChartQuiz/Home/Achievements/QuizAchievement.swift` に定義し、判定はクイズ（`ContentView+Quiz.swift`）、デイリー（`ContentView+DailyChallenge.swift`）、初心者モード（`CandlestickBasicsView.swift`）で行っています。2.0.0 より前の記録からはさかのぼって付けません。
