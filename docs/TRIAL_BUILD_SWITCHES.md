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
| `true`（**現在の既定**） | 年数制限なし。年度末から次の年へ進める |
| `false` | 1年目の3月で終了。2年目へは進めない |

切り替え方はどちらか一方。

- ビルドごと: `flutter build ... --dart-define=SES_TRIAL_UNLIMITED_YEARS=false`
- 全ビルドの既定: 定数の `defaultValue: true` を `false` にする

定数の既定を変えると、iOS／Androidのビルドにも効く。ブラウザ版だけを制限する
なら、Web のビルドコマンドにだけ `--dart-define` を足す。公開サイトの Web
ビルドは `.github/workflows/e2e.yml` の「flutter build web」ステップ
（現在は指定なし＝年数制限なし）。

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

「1年の目標」などの固定の文言と、1年目の最後の月
（`PublicDemoCalendar.firstYearLastMonth`）は、この切り替えでは変わらない。

## ブラウザ体験版のバッジとアプリ版への導線

`lib/app/browser_trial.dart`。

- 表示条件: Web ビルドで、製品版（`SES_PRODUCT_BUILD`）でないとき
- アプリ版の配信ページ: `--dart-define=SES_APP_STORE_URL=https://...`。
  **未設定（現在）は「準備中」と表示し、ボタンは押せない**
