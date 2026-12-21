# 受託案件 実装結果（Owner決定 2026-12-21）

## 実装
- ドメイン: `public_demo_contract_work.dart` / `public_demo_aggregate_contract_work.dart`（オファー生成、担当割当、月次進捗、遅延判断、納品/失敗の精算、資金台帳）。
- 解放: エンジニア5名以上、または信頼度「信頼」の取引先がある。オファーは6か月目以降、月50%、金額・納期・必要人数が見える（難易度は非表示、価格に弱く相関）。
- 遅延判断: 残業／増員（最大2名）／納期交渉（1回、成功率は進捗依存）／何もしない。
- 結果: 納品で一括入金（翌月）・信頼+4・評判+2、失敗で違約金（報酬の40%）・信頼−10・評判−8。
- UI: メニューのカード、判断シート（`contract-offer` / `contract-delay`）、360×800でスクロールなし。
- 共有部分は既存の仕組み（SelectionFlow系の判断枠、clientBook、PublicDemoRng、money outlook、cash forecast）に合わせた小さなフックのみ。旧セーブは受託なしの場合バイト同一。

## 競合しやすいファイル（自社開発セッション側）
management_state / aggregate.dart / aggregate_management.dart / aggregate_money.dart / money_outlook / cash_forecast / satisfaction / decisions / frame_display / strategy bot / 検証ツール。

## 仕様外で決めた数値
報酬単価 41万＋難易度加算/人月、期間2〜4か月、人数1〜4、違約金40%、残業 出力125%・給与40%、増員の立ち上がり50%、納期交渉 報酬90%、信頼+4/−10、評判+2/−8。

## 経済検証（1000シード、`contract` モード、全文は `SES_CONTRACT-WORK_sim1000.txt`）
growthWithLoan 3年の平均企業価値: 断る 4423万 / いつも受ける・そのまま 4413万 / ・残業 4551万 / ・状況 4568万 / 選んで受ける 4453万。
- 何も対処せず常に受けると断るに負ける（シード別でも断るが勝つ割合13.3%）。
- 遅延に正しく対処すると約+3%だが、失敗率14%・破産率も絡み、毎回の判断が必要。
- 常に断る／常に受けるのどちらも最適にならない（状況対応つきで受ける方が平均では上回るが、断るが勝つシードが13〜5%残る）。poorDecisionsでは受ける側が有利になりやすい点は残課題。

## 既存合格条件
- 既定モード1000シードの出力は main とバイト同一（合格4件維持）。
- `flutter analyze`: 指摘なし。`flutter test`: 3620件全件合格。
