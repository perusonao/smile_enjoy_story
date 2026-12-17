# SES 社員パラメータと配置転換 — Result

## STATUS

IMPLEMENTATION IN PROGRESS（Draft PR #286、未マージ。PR #280は取り込まない）。
1000シード経済検証は未実施（下の「検証」を参照）。

## BASE / HEAD

- BASE: main `8bbf72b`（PR #285 マージ後）
- HEAD: ブランチ `claude/employee-params`（最新のSHAはPR #286を参照）

## 背景

Owner決定（2026-12-16）。これまで社員の違いは経験年数と言語だけで、人柄や向き不向きが
なかった。案件面談の合否は経験と案件条件の差と「人柄」の点数で決まり、結果で何が
効いたかは分からなかった。営業の人は早川さんを雇う以外に増やせなかった。

## Owner決定の内容

正本は `docs/decisions/SES_DEVELOPMENT-PRIORITY_2026-09-02.md` の
「Owner決定（2026-12-16）— 社員パラメータと配置転換」節。

## 実装

| 項目 | 場所 |
| --- | --- |
| パラメータ11種・帯と一言・分かったこと・面談の係数 | `lib/game/public_demo/public_demo_employee_traits.dart` |
| 判明のきっかけ・月末の問題・配置転換 | `lib/game/public_demo/public_demo_aggregate_traits.dart` |
| セーブ（`traitKnowledge` / `salesTransfers` / `attendanceIssueMonths`、空なら書かない） | `lib/game/public_demo/public_demo_management_state.dart` |
| 案件面談の見込み（上位会社面談・客先面談を別に計算）と「何が効いたか」 | `lib/game/public_demo/public_demo_client_book.dart` |
| 営業の効き（交渉力で変わる） | `lib/game/public_demo/public_demo_sales_rep.dart` |
| 社員カードから開くシートの札、1on1・配置転換の結果 | `lib/ui/public_demo/frame/public_demo_sales_decisions.dart` |

### 判明のきっかけ

| きっかけ | 分かるもの | 分かり方 |
| --- | --- | --- |
| 採用面接 | 得意な言語の分野の技術力、社交性 | うっすら（「高そう」） |
| 面談同席（上位会社面談） | 社交性、提案力 | はっきり |
| 参画1か月 | その案件の種類の技術力 | はっきり |
| 1on1 | 忍耐力、向上心、本音 | はっきり |
| 問題が起きたとき | 健康・勤怠・素行 | はっきり |
| 営業として1か月 | 交渉力 | はっきり |

### 案件面談の係数（画面には出さない）

| 要素 | 効き |
| --- | --- |
| 案件の種類の技術力 | 高: 経験を4か月多く見る / 低: 4か月少なく見る |
| 社交性 | 高: 不足を最大5ポイント埋める（不足なしなら+2） / 低: −5（同席する上位会社面談は−2） |
| 満足度30未満 | −10 |
| 勤怠問題（翌月から2か月） | −10 |
| 営業の交渉力 | 高+14 / 中+10 / 低+5 |
| リード／チーム案件の提案力（平均） | 高+6 / 中0 / 低−4 |

## 検証

| 条件 | 結果 |
| --- | --- |
| flutter test 全件 | CIで確認中 |
| flutter analyze 指摘なし | CIで確認中 |
| 1000シード経済検証（合格4件） | 未実施（手元にFlutterがない） |
| 360×800 スクロールなし | `test/ui/public_demo/employee_traits_flow_test.dart`（CIで確認中） |
| 既存セーブが読める | `test/game/public_demo/public_demo_employee_traits_test.dart`「既存セーブ」 |
| CI | 確認中 |

## 仕様外で決めた点

PR #286 の本文「仕様外で決めた点（AIの判断）」を参照。
