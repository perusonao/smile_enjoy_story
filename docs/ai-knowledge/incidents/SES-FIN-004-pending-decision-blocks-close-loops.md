---
id: SES-FIN-004
title: A pending forced decision turns month closes into no-ops; "close until X" loops must answer it
scope: project
category: finance
status: incident
confidence: medium
observations: 1
last_verified: 2026-12-20
---

## Problem / Context

月末の資金ショート（Owner決定 2026-12-20）で、現金がマイナスになった締めは
`financialStatus == cashShortage`（緊急融資かゲームオーバーかの判断待ち）になり、
判断するまで `isMonthCloseBlocked` が true になって以降の締めはすべて何もしない。
`while (!state.isCloseBlocked && month <= 15) closeOrdinaryMonth(...)` のような
「締めを繰り返す」テストは、判断待ちで月が進まず、**同期の無限ループでテスト全体が
止まった**（タイムアウトも効かない）。

## Evidence

`test/ui/public_demo/public_demo_01_single_month_advance_cta_test.dart` の
ループが該当。全件実行が20分以上止まり、`flutter_tester` が1つ残った。
`isMonthCloseBlocked`（判断待ちを含む）と `isCloseBlocked`（終了のみ）は別物。

## Decision / Pattern

- 締めを繰り返すループでは、判断待ち（`isRescuePending`）なら
  `takeEmergencyLoan()` か `declineEmergencyLoan()` で必ず答えてから次へ進む。
- 回数の上限（`for` か、進まなければ break）を置き、無限ループを避ける。
- 画面テストは `public_demo_forced_decision_test_helpers.dart` の `rescueAnswer` で
  答え方（borrow / gameOver / leaveOpen）を決める。

## When to use

月の締めを複数回まとめて進めるテスト・ボット・ツール。

## When NOT to use

判断待ちを作らない経路（現金が常にプラス）のテスト。

## Related files

`lib/game/public_demo/public_demo_state.dart`（`isMonthCloseBlocked`）、
`test/ui/public_demo/public_demo_forced_decision_test_helpers.dart`、
`docs/reports/SES_CASH-SHORTAGE-RESCUE_Result.md`.
