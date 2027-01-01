# 体験版の切り替え箇所の明記と、ブラウザ体験版の表示

## 変更内容

- 1年制限の切り替え箇所: `docs/TRIAL_BUILD_SWITCHES.md` を追加し、関係する分岐に
  `[体験版1年制限]` の目印コメントを付けた。値（既定 `true`＝年数制限なし）は
  変えていない。
- 「ブラウザ体験版」の札: 開始画面と上部バー、⚙設定。Webビルドかつ製品版でない
  ときだけ出る（`lib/app/browser_trial.dart`）。
- アプリ版への導線: 開始画面の「アプリ版はこちら ›」と⚙設定のカード。
- 経済の数値・セーブ形式・進行は変えていない。

## アプリ版のURL

リポジトリ内のコード・設定・ドキュメントを検索したが、配信ページのURLは
見つからなかった。推測せず、未設定の間は「準備中」（ボタンは押せない）とした。
`--dart-define=SES_APP_STORE_URL=https://...` で有効になる。

## 検証（Flutter 3.44.9）

| 項目 | 結果 |
| --- | --- |
| `flutter analyze` | 指摘なし |
| `flutter test`（全件） | 4,140件すべて成功（新規4件を含む） |
| 1000シード（`simulate_public_demo_economy_redesign.dart 1000 0 stage4`） | 変更前（bc7438c）と出力が完全に一致 |
| `flutter build web --release` | 成功。360×800で開始画面・ホーム・設定の表示を確認 |
| Playwright `public-demo-fresh-start`（mobile-chromium） | 2件成功 |
| Playwright `close-reopen-persistence`・`month-guard` | 失敗。下記 |
| iOSビルド | 未実施（指示どおり起動していない） |

Playwrightの失敗は変更前のビルドでも同じ箇所で起きる（`close-reopen-persistence`
4件は「スキルシート確認」ボタンがない、`month-guard` は「1年目 4月」の表示が
ない）。今の画面に合っていない古いテストで、今回は直していない。`month-guard`
の390pxは変更後のみ実行した（同じ文言で失敗）。
