# 精算幅（超過・控除精算） 実装結果

日付: 2026-12-27 / ブランチ: `claude/brave-meitner-1ux8jz`
設計と根拠: [`docs/decisions/SES_SETTLEMENT-RANGE_2026-12-27.md`](../decisions/SES_SETTLEMENT-RANGE_2026-12-27.md)

## 調査（変更前）

- 案件は `Project`（`PublicDemoProjectGenerator` が帳簿から生成）。単価は円/月の固定額。
- 請求額は `PublicDemoAssignmentPricing` が作り、締め（`public_demo_aggregate_money.dart`）で
  売掛金になる。資金の見込みは `public_demo_cash_forecast.dart`。
- 稼働時間の概念はなかった。

## 設計の要点

- `Project.settlementRange`（下限・上限）。分布は 140-180h 74% ほか（決定文書の表）。
- 上下割: 超過 = 単価 × 超過時間 ÷ 上限、控除 = 単価 × 不足時間 ÷ 下限（各々円未満切り捨て）。
- 稼働時間は暦の月の標準 + ぶれ。`(runSeed, 月, 社員, 案件)` から決定的に出る。
- セーブ形式は変えていない。
- 単価の隣に精算幅を表示。判断する画面（参画条件・オファー比較・単価の判断）には
  「繁忙190h / 閑散135h」の受取額も出す。案件カードとホームには幅だけを出す。

## 順位が入れ替わる例

| 稼働 | A: 60万円・140-160h | B: 65万円・140-180h | 多い方 |
|---|---|---|---|
| 160h | 600,000円 | 650,000円 | B |
| 190h（繁忙） | 712,500円 | 686,111円 | **A** |

控除側: 144h では 65万円・160-200h が 585,000円、60万円・140-180h が 600,000円で、安い方が多い。

## 検証

- `flutter analyze`（Flutter 3.44.8）: No issues found。
- `flutter test`（全件）: 実行中（このコミット時点で未確定。完了後に更新する）
- 追加テスト: `test/game/public_demo/public_demo_settlement_test.dart`（境界・逆転・分布・請求/売掛）、
  `test/ui/public_demo/public_demo_settlement_range_360x800_test.dart`（360×800、overflow なし）。

### 1000 seed: 分布と精算（`dart run tool/report_public_demo_settlement.dart 1000`）

- 48,000案件: 140-180h 74.0% / 150-180h 8.0% / 150-200h 7.0% / 140-160h 6.0% / 160-200h 5.0%
- 12,000稼働月: 超過 10.7% / 控除 6.3% / 140-180h 内の稼働 89.0% / 平均請求は単価の 100.40%

### 1000 seed: 経済（`tool/simulate_public_demo_economy_redesign.dart 1000`、変更前 → 後）

| 方針 | 完走率 % | 平均企業価値（万、非完走を含む） | 緊急融資率 % |
|---|---|---|---|
| conservative | 99.4 → 99.4 | 576 → 581 | 1.0 → 1.0 |
| standard | 98.3 → 98.4 | 732 → 739 | 5.1 → 4.8 |
| growthWithLoan | 83.7 → 84.3 | 866 → 882 | 30.2 → 28.9 |
| poorDecisions | 23.6 → 24.3 | 182 → 190 | 83.2 → 83.3 |
| growth | 70.6 → 71.5 | 754 → 766 | 48.0 → 47.4 |
| balanced | 90.8 → 91.4 | 675 → 685 | 18.0 → 17.8 |

方針の順位は変わらず、経済はわずかに有利側（超過が控除より多いため）。

### 360×800（Web ビルド）

![営業](screenshots/ses-settlement-range-sales-360x800.png)
![ホーム](screenshots/ses-settlement-range-home-360x800.png)

## 限界・対象外

- 出典ページは直接開けず、74% は Web 検索の抜粋で確認した。1社の集計で市場統計ではない。
- 74% 以外の分布と稼働時間は、ゲーム用に決めた値。
- BP・受託・自社開発・旧開発版（`?dev=1`）は時間精算の対象外。
- 進行中の古いセーブの契約は、次の締めから精算される。
- PR #280 は取り込んでいない。
