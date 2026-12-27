# 紹介手当（社員紹介制度） 実装結果

日付: 2026-12-27 / ブランチ: `claude/beautiful-einstein-bed8yi`（main `61552ae` から）
仕様: [`docs/decisions/SES_REFERRAL-ALLOWANCE_2026-12-27.md`](../decisions/SES_REFERRAL-ALLOWANCE_2026-12-27.md)

## 調査

- PR（open / closed / draft）、全リモートブランチ、コミット履歴、Issue、docs、コード、
  テストを「紹介手当」「紹介料」「紹介制度」「リファラル」「referral」で検索した。
  「紹介手当」の PR・ブランチ・仕様はなかった。
- 近いものは、優先度文書の P4「リファラル採用」と、ランダムイベント「紹介の応募者」だけ。
- そのため、額・確率・条件は今回決めたもの（レビューで確認してほしい）。

## 検証（Flutter 3.44.9）

- `flutter analyze`: No issues found。
- `flutter test -r failures-only`: 3912件すべて成功。
  途中の版では、社員タブが文字2倍で横にはみ出して6件失敗した。直して再実行した。
- `dart run tool/report_public_demo_referral.dart 1000`: 不整合0件（下の表）。
- `dart run tool/simulate_public_demo_economy_redesign.dart 1000`: main の出力と1文字も
  違わない（紹介手当は初期値なし）。
- 360×800: widget テスト（文字 1.0 / 1.3 / 2.0 倍）と Web ビルドのスクリーンショット。

### 1000 seed: 手当ごとの結果

| 方針 | 手当 | 完走率% | 平均現金(万) | 平均企業価値(万) | 紹介/回 | 入社/回 | 支払(万)/回 |
|---|---|---|---|---|---|---|---|
| conservative | なし | 99.4 | 267.76 | 576.38 | 0.00 | 0.00 | 0.00 |
| conservative | 10万円 | 98.8 | 302.66 | 723.35 | 0.89 | 0.74 | 6.86 |
| conservative | 30万円 | 96.4 | 307.75 | 802.21 | 1.52 | 1.27 | 35.49 |
| standard | なし | 98.3 | 305.25 | 731.81 | 0.00 | 0.00 | 0.00 |
| standard | 10万円 | 98.0 | 309.76 | 758.05 | 0.90 | 0.15 | 1.42 |
| standard | 30万円 | 97.3 | 305.08 | 763.29 | 1.59 | 0.25 | 7.02 |
| growthWithLoan | なし | 83.7 | 365.07 | 865.69 | 0.00 | 0.00 | 0.00 |
| growthWithLoan | 10万円 | 82.2 | 356.66 | 870.49 | 0.51 | 0.30 | 2.79 |
| growthWithLoan | 30万円 | 79.5 | 336.20 | 850.30 | 0.92 | 0.55 | 15.27 |
| poorDecisions | なし | 23.6 | -61.78 | 181.59 | 0.00 | 0.00 | 0.00 |
| poorDecisions | 10万円 | 20.7 | -74.78 | 167.08 | 0.33 | 0.19 | 1.94 |
| poorDecisions | 30万円 | 18.0 | -91.55 | 143.80 | 0.63 | 0.39 | 11.73 |

読み方: 手当を出すと応募が増え、採用が増える。完走率は下がり（人件費が先に出る）、
企業価値は conservative と standard で上がる。poorDecisions はどちらも悪くなる。
conservative の企業価値の上がり幅（+147〜226万）は大きいので、10万円・12%などの数値は
調整の余地がある。

![社員タブ](screenshots/ses-referral-employees-360x800.png)
![シート](screenshots/ses-referral-sheet-360x800.png)

## 限界

- ボットは通年で同じ額を選ぶ。途中で切り替える遊び方は検証していない。
- Playwright は手元で実行していない（PR の CI で実行される）。
- 精算幅の PR #377 と `docs/DEVELOPMENT_PLAN.md`・`public_demo_rng.dart` が競合する。
  どちらも両方の行を残せばよい。2つを合わせた状態のテストはしていない。
- PR #280 は取り込んでいない。
