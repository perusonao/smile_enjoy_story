# 夜テストプレイ指摘 4件（高1・中3）の修正

日付: 2026-12-29 ／ 対象: Public Demo ／ PR #280 は取り込んでいない

## 修正内容と対応箇所

### 1. 面談の理由と合否を同じ判定から出す

原因: 上位会社面談の理由は「同席の勧め」の文で、合否とは別に作っていた
（不合格でも良い印、合格でも悪い印が出た）。見送りの1行は案件との相性だけから
作り、振る舞いの減点で落ちても「他社の候補者に決まった」と出た。客先の理由も
合否を見ていなかった。

- `lib/game/public_demo/public_demo_interview_game.dart`:
  `PublicDemoInterviewRun.reasonFactors`（合否を決めた進行から作る。全部が合否と
  同じ向き）と `playFailureReason`（選び方が合否を分けたときの理由）。
  合否と無関係だった `PublicDemoInterviewPlan.reasonFactors` は削除
- `lib/game/public_demo/public_demo_aggregate_client_book.dart`:
  `bookInterviewRunFor` を追加し、記録と表示が同じ計算を使う。客先の理由
  （手応えの文を含む）も合否に合わせる
- `public_demo_sales_decisions.dart`（見送りの1行）、
  `public_demo_interview_game_view.dart`（結果画面）

対象は帳簿の案件の面談（通常のプレイはこれ）。帳簿にない案件向けの旧ダイアログ
（`public_demo_project_interview_dialog.dart`）は変えていない。

### 2. 経営結果の内訳に全ての出金行を出し、合計を一致させる

原因: 会計タブの「月次の結果」カードは、認証（Pマーク）・移転・福利厚生などの
出金を「給与」に含めていた。融資返済は内訳にあるのに「支出合計」に入っていな
かった。月末の経営結果の表は行がそろっていて、認証の行名が「認証」だった。

- `public_demo_monthly_cash_flow_card.dart`: 経営結果と同じ集計
  （`PublicDemoMoneyMonth`）から全部の行を作る。支出合計＝行の合計。
  借入れは「借入れ（入金）」として合計の外に出す
- `public_demo_screen_accounting_tab.dart`: 「今月の支出」も同じ合計
  （返済を含む）
- `public_demo_monthly_report_dialog.dart`: 「認証」→「Pマーク・ISMS」

### 3. ニュース帯の件数

- `public_demo_news_view.dart`: 影響が続いているニュースの数を「全N件」と出す
  （押すと出る一覧の件数と同じ）

### 4. 接待の効果と会社名

- `public_demo_aggregate_contacts.dart`: `entertainEffectOf`／
  `entertainEffectLine`（実際に増える分。+0 は書かない）、`contactCompanyNameOf`
- `public_demo_contact_decisions.dart`: 判断の一覧とシートに会社名と数字
- 接待の出来事ログにも会社名と数字

以前は「面談の合格見込み+N」が段階の合計値で、+0 も出ていた。今は今回の接待で
増える分を出す。

## 仕様にない部分でAIが決めた点

- 件数の表記は「全N件」
- 理由の文言（「詰まる質問がN問あった」「面談の受け答えで減点され、合格ラインに
  届かなかった」など）
- 効果の%表記

## 見つけたが直していないこと

オフィス移転後の家賃の差額は「家賃」ではなく「人件費（給与）」の行に入る
（合計は一致する）。

## 検証

- `flutter analyze`: 指摘なし
- `flutter test`（全件）: 4009件すべて合格（`#383` を取り込んだ状態）
- 1000シード: `SES_SEEDS=1000 flutter test test/ui/public_demo/night_playtest_four_20261229_test.dart`
  が合格（通しプレイの実際の面談の理由と記録の一致、締めた月の出金の行の合計、
  接待の効果の表示。標準の方針。`#383` 取り込み後）
- 1000シード: `dart run tool/simulate_public_demo_economy_redesign.dart 1000 0 stage4`
  が完走（`#383` 取り込み前）。変更前との比較はしていない
- 未確認: 実機・実ブラウザでの人のプレイ確認、ローカルの Playwright
