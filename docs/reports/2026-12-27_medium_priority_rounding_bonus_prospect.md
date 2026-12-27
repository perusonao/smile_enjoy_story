# 中優先度3件: 1万円ずれ・粗利の賞与・PHP未経験の見込み（2026-12-27）

フェーズ: First Fun Year の明瞭さ（金額と見込みの信頼性）。
PR #368 とは別のPR。PR #280 の内容は取り込んでいない。

## 1. 1万円ずれ

### 根本原因
金額は円で持ち、画面は万円に四捨五入して出す。そのため次の場所で、画面の数字どうしが合わなかった。

| 場所 | 原因 |
|---|---|
| 差（月末の見込み・月次レポート・年度末・ホーム上部） | 円で引いてから丸めていた（36.5万→35.4万が「−1万」だが、画面は37−35） |
| 内訳の合計・その他・入金の名前の並び | 項目ごとの丸めと合計の丸めが別 |
| 昇給相談シート | `~/ 10000` の切り捨て（29.7万が「29万」） |
| 給与の提示ダイアログ・社員カード・育成ボード | 千円単位の月給を丸める場所と丸めない場所が混在 |
| 採用画面の人件費・粗利の目安 | 表示の「単価−人件費」と粗利が別の丸め |

### 正と決めたもの
- 台帳の円の値が正（計算と経済は変えていない）。
- 画面の差・合計は「画面に出している万円の数字」の足し引きにする（`PublicDemoNumbers.diffYen` / `sumYen`）。
- 個人の月給は千円単位まで出す（`publicDemoExactManYen`）。
- 「今の現金＋入金−人件費−家賃−その他」と月末現金は、別々の丸めでは必ずは一致しない。数字は書き換えず、差を「（端数±N万円）」と表示する。

### 主な変更ファイル
`public_demo_numbers.dart`, `public_demo_money_outlook.dart`, `public_demo_frame_display.dart`, `public_demo_money_sheet.dart`, `public_demo_monthly_report_display_data.dart`, `public_demo_monthly_report_dialog.dart`, `public_demo_year_end_display_data.dart`, `public_demo_nurture_board.dart`, `public_demo_nurture_card.dart`, `public_demo_people_cards.dart`, `public_demo_people_decision_specs.dart`, `public_demo_salary_offer_dialog.dart`, `public_demo_hiring_offer_outlook.dart`, `public_demo_hiring_interview_view.dart`

## 2. 粗利に賞与を含むか

### 実際の計算
| 画面 | 式 | 賞与 |
|---|---|---|
| 参画中の粗利・稼ぐ力（社員カード・内訳・企業価値） | 単価 − 月給×1.15 | 含まない |
| 採用の提示画面の目安（Owner決定 2026-12-21） | 単価 − 年収÷12×1.15 | 含む |

### 解決の方向
どちらの計算も決定どおりなので、**計算は変えず、表示に明記した**。
- 社員カード「粗利/月(賞与別)」、稼ぐ力の内訳シートと用語集に「賞与は含まない」。
- 採用画面は「賞与込み」と明記し、参画後の画面の値（賞与を含まない）も併記した。

## 3. PHP未経験なのに見込み「高」

### 根本原因
`PublicDemoClientBook.fitFor` は言語の不一致を減点するだけで上限がなく、IT経験・営業力などの加点で70以上（「高」）になった。

### 修正
- 案件の言語が実務未経験なら、確率の上限を69（「中」まで）にする（`noExperienceChanceCap`）。
- スキルシートの盛りは実務経験に数えない。
- 面談の段の札も「中」まで（合格率の％は実際の値のまま）。
- BP人材も同じ上限。
- PHP以外の言語にも同じ規則を適用する。
- 経験者の「高」は変わらない。

主な変更: `public_demo_client_book.dart`, `public_demo_partner_staff.dart`, `public_demo_sales_decisions.dart`

## テスト
- 追加: `test/game/public_demo/playtest_medium_three_20261227b_test.dart`（10件: PHP未経験・盛り・経験者・BP・1000シード走査、1万円ずれの恒等式1000シード）。
- 更新: 見込みの上限で結果が変わる戦略ボットの finalCash 固定値7件、採用画面の粗利の期待値2ファイル、オフィス絵の10人盤面のシード（6→7）。
- 上限を95に戻すと固定値と盤面のテストは元の値で通ることを確認した（差の原因は上限のみ）。
- 最新の `main`（PR #373 まで）を取り込んだ状態で、`flutter analyze` は指摘なし、`flutter test` は3908件すべて成功。1000シードの出力は取り込み前と同一。
- `flutter test` は `screenshots/ses-core-gameplay-phase2-recruitment-*.png` を上書きするので、実行後に元に戻した。

## 1000シードシミュレーション
`dart run tool/simulate_public_demo_economy_redesign.dart 1000`（完走率／平均企業価値、変更前→変更後）

| 方針 | 変更前 | 変更後 |
|---|---|---|
| conservative | 99.4% / 576万 | 99.4% / 579万 |
| standard | 98.3% / 732万 | 98.2% / 731万 |
| growthWithLoan | 83.7% / 866万 | 82.9% / 865万 |
| poorDecisions | 23.6% / 182万 | 24.0% / 187万 |
| growth | 70.6% / 754万 | 70.3% / 754万 |
| balanced | 90.8% / 675万 | 90.6% / 675万 |

方針の順位は変わらない。

## 360×800 の確認
一時的なウィジェットテストで、日本語フォント（IPAゴシック）を読み込み、360×800（画像は2倍）で撮影して目視した。画像は `screenshots/medium-rounding-bonus-prospect/`。実機・ブラウザでの確認はしていない。

- 撮影時に例外（はみ出し）はなし。
- 会計タブで「（端数−1万円）」が途中で切れるのを見つけ、入らない幅では縮める形に直して撮り直した。
- 育成ボードのタブ名「契約と給与」は右端が欠けて見える。今回変えていない部品なので直していない。

## 残っていること
- 入社前提案は案件を言語で絞らず、見込みは営業力の点で決まる。PHP未経験の内定者をPHP案件に入れられる（今回の範囲外）。
- 面談の合格率の％は、未経験でも70%を超えることがある（札は「中」）。
- チーム参画の案件には言語がない。
