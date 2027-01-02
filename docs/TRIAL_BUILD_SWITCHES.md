# 体験版の切り替え箇所

コード内の目印は `[体験版1年制限]`。

```bash
grep -rn "\[体験版1年制限\]" lib
```

## 1年制限のオン／オフ（変えるのはここだけ）

`lib/game/public_demo/public_demo_play_mode.dart` の
`PublicDemoPlayMode.trialUnlimitedYears`。

| 値 | 体験版の動き |
| --- | --- |
| `false`（**現在の既定**、Owner指示 2027-01-01 の課金実装） | 1年目の3月で終了。2年目へは進めない |
| `true` | 年数制限なし。年度末から次の年へ進める（テストプレイ用） |

制限を外すには、ビルドに
`--dart-define=SES_TRIAL_UNLIMITED_YEARS=true` を足す。既定は全ビルド
（Web・iOS・Android）に効き、公開サイトの Web ビルド
（`.github/workflows/e2e.yml`）も指定なしなので1年制限になる。

テストでは `PublicDemoPlayMode.trialUnlimitedYearsForTesting` で上書きする。

## この値を読む分岐

| 場所 | 内容 |
| --- | --- |
| `public_demo_play_mode.dart` `canContinueAfterYearEnd` | 次の年へ進めるかの判定。下の分岐はすべてこれを読む |
| `public_demo_aggregate_continue.dart` | 「2年目へ進む」を出せるか |
| `public_demo_aggregate_client_book.dart` | 取引先の開拓が期限内に開通するか、開通月の表示 |
| `public_demo_aggregate_management.dart` | 3月の締めでの定年退職の扱い |
| `public_demo_aggregate_bonus.dart` | プレイ終了より先の賞与の積み立てを出すか |
| `ui/public_demo/public_demo_opening_context_screen.dart` | 開始画面の条件の1行（この値を直接読む） |
| `ui/public_demo/public_demo_trial_limit_notice.dart` | 「体験版は1年まで」の一文。年度末の結果・会計タブの年度末カード・遊び方のダイアログ・3月の締めボタンの説明がこれを読む（2027-01-02の深夜テストプレイ対応） |

「1年の目標」などの固定の文言と、1年目の最後の月
（`PublicDemoCalendar.firstYearLastMonth`）は、この切り替えでは変わらない。

## 製品版の解放（買い切り課金）

`lib/app/purchase/`。iOS／Android で購入済みなら、遊び方の選択（3モード）が出る。
体験版の周回そのものは上の1年制限のまま。

## ブラウザ体験版のバッジとアプリ版への導線

`lib/app/browser_trial.dart`。

- 表示条件: Web ビルドで、製品版（`SES_PRODUCT_BUILD`）でないとき
- アプリ版の配信ページ: `--dart-define=SES_APP_STORE_URL=https://...`。
  **未設定（現在）は「準備中」と表示し、ボタンは押せない**
