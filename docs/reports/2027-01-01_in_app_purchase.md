# 製品版の買い切り課金（Owner指示 2027-01-01）

## 変えたこと

- 公式プラグイン `in_app_purchase` を追加。処理は `lib/app/purchase/`、画面は `lib/ui/public_demo/public_demo_full_version_sheet.dart`。
- 体験版を1年制限にした（`SES_TRIAL_UNLIMITED_YEARS` の既定を `true` → `false`）。
- 購入済みなら、既存の遊び方の選択（年数を決める／目的達成／破産まで）が出る。
- 購入の入口は、設定タブと、体験版の年度末（会計タブのカードと年度結果の最後のページ）。
- 購入状態は SharedPreferences の `ses_full_version_owned_v1`。ゲームのセーブとは別で、「新しく始める」「セーブを削除」では消えない。

## 挙動

| 場面 | 動き |
|---|---|
| 購入成功 | 記録してからストアに受け取りを返し、「遊び方を選ぶ」を出す |
| キャンセル／失敗 | 解放せず、理由を1行出す。もう一度押せる |
| 承認待ち（保留） | 解放しない。支払い完了の通知で解放する |
| 復元 | 購入があれば解放、なければ「見つかりませんでした」 |
| 起動時（Android） | 未購入なら黙って読み直す（アプリ外で終わった支払いを受け取るため） |
| 遊んでいる途中で遊び方を選ぶ | 「今の会社に戻る」がある。始める前に確認し、今の進行を消して4月から |
| Web・デスクトップ | 課金は使えず、購入の入口を出さない。体験版（1年）のみ |

Android の `restorePurchases` は保留の購入にも `restored` を付けて返すため、元の支払い状態を見て保留のままにする。

## ストア側で必要な作業（未実施）

- 製品ID `com.perusonao.sesstory.full_version` は仮。App Store Connect（非消耗型）と Google Play Console（アプリ内アイテム）に800円で登録する。別のIDにする場合は `lib/app/purchase/purchase_gateway.dart` の既定値か `--dart-define=SES_FULL_VERSION_PRODUCT_ID=...` を変える。
- App Store Connect の有料アプリ契約・税務・口座、審査用スクリーンショット。
- Sandbox（iOS）とライセンステスター（Android）での実機確認。

## 未対応

- サーバーでのレシート検証はない。端末の記録を信じる。
- 返金・取り消しで解放を戻す処理はない。
- 体験版の会社を引き継いで2年目へ進むことはできない（購入後は新しい会社で始める）。
- テストプレイ版で作った2年目以降のセーブは、未購入でもそのセーブの遊び方のまま続けられる。
- Android / iOS のネイティブビルドと実機での課金は未確認。

## テストプレイ

体験版の年数制限を外す: `--dart-define=SES_TRIAL_UNLIMITED_YEARS=true`。購入済みの状態を試す: `--dart-define=SES_PRODUCT_BUILD=true`（これまでどおり）。

年度末以降も続ける前提の既存テスト9ファイルと、シミュレーションツール2本には、この前提をコードで明記した。

## 検証

結果は PR 本文に記載。
