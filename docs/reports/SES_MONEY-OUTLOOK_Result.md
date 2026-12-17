# SES お金の見込み統一 — Result

## STATUS

IMPLEMENTATION COMPLETE（Draft PR #284、未マージ。PR #280は取り込まない）。

## BASE / HEAD

- BASE: main `7baa734`（PR #283 マージ後）
- HEAD: ブランチ `claude/money-outlook-unify`（最新のSHAはPR #284を参照）

## 背景（初見テストプレイ 4〜9月の指摘）

- 9月の見込み「来月末380万円」に対し実績339万円で約40万円ずれた。
- 支出211万円のうち約68万円の中身が分からなかった。
- ホームと会計タブで同じ月の見込みが違った。
- 現金が減っても「黒字」と出た。
- 売上計上と入金（翌月）のずれが隠れていた。

## 原因

1. 見込み（`PublicDemoCashForecast`）と月末の締めが別々の式だった。見込みは
   営業担当の人件費・出来事の精算・退職月の人件費・創業メンバー退職後の減額を
   知らず、締めはそれらを給与の中に足していた（＝「中身不明の68万円」）。
2. ホームは見込みの1か月目（実際は今月の締め）を「来月末」と表示していた。
3. 会計タブは12か月分の見込みの1か月目を、ホームは1か月分の見込みを別々に
   計算していた。
4. 月末結果の黒字／赤字は「売上 − 支出」（売上は翌月入金）の符号だった。

## 実施内容

1. **見込みを1か所に統一**（`lib/game/public_demo/public_demo_aggregate_money.dart`）。
   見込みは「その月の月末ボタンと同じ締めを試しに回し、締めが書く入出金の
   記録を読む」ことで作る（`moneyOutlook`）。数字の式を別に持たないので、
   何もしなければ見込みと月末の結果は1円も違わない。月末ボタンが渡す費用・
   継続数も同じ場所（`monthEndExpenses` / `juneAssignedInJuly` /
   `closeMonthAsPlayed`）から取る。
2. **内訳は入金・人件費・家賃・その他**（`public_demo_money_outlook.dart`）。
   人件費は営業担当・退職月・創業メンバー退職後の増減を含む給与×1.15、
   家賃は固定費5万円、その他は賞与・研修・求人・出来事・返済。借入れ（創業
   融資・銀行の追加融資）は別の行。
3. **今月入るお金／来月入るお金を人ごとに**。締めのたびに「誰の分がいくら
   請求されたか」を経営状態（`receivableShares`）に残し、翌月の入金の内訳に使う。
4. **ホーム上部の現金ピル**：「9月末 121万円（▼111万円）›」。押すと内訳シート
   （月末の現金、4つの内訳と棒、今月入る／来月入るお金と人ごとの金額）。
5. **会計タブ**：同じ内訳を大きな数字と棒で。現金の推移の点線は見込みの月末から
   始め、その先は従来の見込みの月ごとの増減を足していく。
6. **月末の経営結果**：入金・出金・月末の現金、見込み／実績／差の表（入金・
   人件費・家賃・その他・借入れ・月末現金）、ずれた理由1行、「今月の売上は
   来月入金されます」の1行。月初の見込みは締めのたびに経営状態（`monthPlans`）
   に残す。
7. **黒字／赤字**：借入れを除いた現金の増減（入金 − 出金）の符号。現金が減った
   月を黒字と言うことはない。借入れで現金が増えた月は表に借入れの行が出る。
8. 数字は大きく、ラベルは小さく、説明は1行。360×800でスクロールなし。

## 仕様外で決めた点

- **見込みの作り方**：独立した見込み計算を直すのではなく、月末の締めを試しに
  回す方式にした（ずれが原理的に出ないため）。
- **上部の表示を「来月末」から「◯月末」に**：これまでの「来月末」は実際には
  今月の締めの数字だったため、月名つきに直した。
- **家賃＝固定費（月5万円）**：コード上の `otherMonthlyFixedCost` を家賃として表示。
- **黒字／赤字の定義**：借入れを除いた現金の増減（入金 − 出金）。現金の増減を
  そのまま使うと融資の月が黒字になるため、借入れは別の行にした。
- **銀行の追加融資**：入出金の記録（セーブ互換のため変えていない）に行がない
  ので、記録の差額を「借入れ」として出す（月中の現金の動きのうち記録にない
  ものは今のところ追加融資だけ。テストでは差額が出金側になる月はなかった）。PR #279 の「追加融資の月に
  入金の行がない」はこれで内訳シート・月末結果に出る。
- **4月の見込み**：月初の見込みを残す仕組みは締めで動くので、4月だけは同じ
  シードの新しいゲームの見込みを使う。
- **6月の人件費**：6月の月末ボタンは「承諾済みでまだ入社していない人」も人件費に
  含める（従来どおり）。見込みも同じ式を使うので一致するが、締めの仕様として
  気になる点として残す（変えていない）。
- **会計タブの点線の2か月目以降**：従来の12か月見込みの月ごとの増減を、
  見込みの月末から足している（2か月目以降の式は従来のまま）。
- **会計タブでは人ごとの金額を出さない**：360×800に収めるため、今月入る／
  来月入るの合計だけ。人ごとは内訳シートで見られる。
- **万円の丸め**：各項目を万円に丸めて出すので、内訳の合計と月末の現金が1万円
  ずれて見えることがある。

## 変更ファイル

- 追加: `lib/game/public_demo/public_demo_aggregate_money.dart`,
  `lib/game/public_demo/public_demo_money_outlook.dart`,
  `lib/ui/public_demo/frame/public_demo_money_sheet.dart`,
  `test/game/public_demo/public_demo_money_outlook_test.dart`,
  `test/ui/public_demo/money_outlook_flow_test.dart`,
  `docs/reports/screenshots/money_outlook/`（撮影と metrics.txt）
- 変更: `public_demo_aggregate.dart`（締めに請求の内訳を残す）,
  `public_demo_aggregate_management.dart`（締めのあとに月初の見込みを残す）,
  `public_demo_assignment_pricing.dart`（単価の行に誰の分かを持たせる。並び・金額は同じ）,
  `public_demo_management_state.dart`（`receivableShares` / `monthPlans`、空のときはセーブに書かない）,
  UI: `public_demo_frame_display.dart`, `public_demo_frame_widgets.dart`,
  `public_demo_home_view.dart`, `public_demo_accounting_view.dart`,
  `public_demo_monthly_report_dialog.dart`, `public_demo_monthly_report_display_data.dart`,
  `public_demo_screen_frame.dart`, `public_demo_screen_month_flow.dart`,
  `public_demo_01_placeholder_screen.dart`
- テスト更新: `small_fixes_flow_test.dart`（会計の内訳のキー）,
  `public_demo_monthly_report_display_data_test.dart`（黒字／赤字は現金どおり）

## テスト結果

- `flutter test`：2687件 全件合格
- `flutter analyze`：指摘なし
- 1000シード経済検証（`dart run tool/simulate_public_demo_economy_redesign.dart 1000`）：
  main（#283後）の出力と**完全一致**。合格4件維持（成長＋融資1003万＞標準757万＞
  慎重619万、成長＋融資の完走率81.0%、慎重S 0.0%、判断ミス多め最下位183万）。
  ゲームのお金の動きは変えていない。
- 見込み＝結果の検証：3戦略×12シードのすべての手番で、見込みと月末ボタンの
  結果が全項目一致（`public_demo_money_outlook_test.dart`）。
- 360×800：4〜9月のホーム・内訳シート・会計タブ、8人が請求する月の内訳シート、
  5・7・9月の月末結果でスクロールなし（`money_outlook_flow_test.dart`、
  `SES_MONEY_OUTLOOK_SCREENSHOTS=1` で撮影）。既存の4タブ実測テストも合格。

## 未解決事項 / Known Issues

- 6月の人件費に入社前の承諾者が含まれる点（上記、従来どおり）。
- 開始画面の「何もしないと、来月末は」は4月の締めのことで、今回は触れていない。
- PR #279 の「7月以降に受注つきで入社した人が待機と出る」はお金の表示ではない
  ため対象外。

## PR / Merge Readiness

Draft PR #284（マージしない）。CIの結果はPR本文に記録する。
