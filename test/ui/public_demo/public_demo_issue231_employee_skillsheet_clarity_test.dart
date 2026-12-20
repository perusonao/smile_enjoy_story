// Issue #231 FIRST-FUN-YEAR P1: Initial Employee / SkillSheet Gate Clarity.
//
// Fresh Audit found that `engineerStatus`'s '待機' label was shared by every
// still-`waiting` engineer regardless of real field-sales readiness — a
// fresh April player could not tell 佐藤健 (founding capability 78, already
// field-sales ready) apart from 鈴木葵 (52, below the threshold) without
// scrolling from Section 1 (社員一覧・現在状態) down to Section 2's
// per-engineer action card. `PublicDemoEngineerRuntime.isReadyForFieldSales`
// / `fieldSalesCapabilityRequirement` already carried this fact
// authoritatively; only the roster's own presentation was silent about it.
//
// These tests cover the resulting `_currentEmployeeStatusLabel`/
// `_employeeStatusTone` roster changes: real-authority-derived labels
// ('営業可能'/'研修が必要'), the reason caption reusing the exact same
// authority the existing Section 2 lock banner already reads (never a
// duplicated or re-hardcoded threshold/capability), the label flipping once
// training genuinely raises capability past the threshold (proving the
// training-effect authority is what drives the roster, not a UI-local
// state), and that the fact survives a real save/reload round trip.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import '../../game/public_demo/test_support/public_demo_recovery_test_helpers.dart';
import 'public_demo_tab_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

Key _rosterRowKey(String engineerId) =>
    Key('public-demo-employee-roster-row-$engineerId');

Future<void> _pumpDemoWith(
  WidgetTester tester,
  PublicDemoAggregate aggregate,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: PublicDemo01PlaceholderScreen(
        saveService: _FixedSaveService(aggregate),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await switchPublicDemoTab(tester, PublicDemoTab.employees);
}

void main() {
  group('Roster readiness labels read PublicDemoEngineerRuntime authority', () {
    // 序盤の選択肢を絞る（2026-12-16）: 初期社員は2人とも提案できるので、
    // 実力の足切り（研修が必要）を前提にした2件のテストは外した.
    // 研修の新しい開く条件は public_demo_client_book_test.dart で確かめる.

    group('PR #233 Codex review (P2): 営業可能 must not be shown in a month '
        'with no actual sales-flow control to act on it — narrowed by Issue '
        '#243 FIRST-FUN-YEAR P1 (Fresh Audit Finding 1) to March only, the '
        'one remaining month with no ec(i) render site', () {
      testWidgets(
        'May (month 5): eng-01 is genuinely ready and still waiting — Issue '
        '#243 (Fresh Audit Finding 1) now renders ec(i) here for every '
        'not-yet-ordered engineer (previously nobody), so the roster '
        'correctly reads 営業可能 instead of naming a now-reachable action '
        '待機',
        (tester) async {
          final aggregate = publicDemoAggregateAtMonth(5);
          expect(
            aggregate.state.runtimeForOrNull('eng-01')!.isReadyForFieldSales,
            isTrue,
          );

          await _pumpDemoWith(tester, aggregate);

          expect(
            find.descendant(
              of: find.byKey(_rosterRowKey('eng-01')),
              matching: find.text('営業可能'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(_rosterRowKey('eng-01')),
              matching: find.text('待機'),
            ),
            findsNothing,
          );
        },
      );

      testWidgets(
        'March (month 15): eng-01 is genuinely ready but still waiting — '
        'ec(i) never renders in March (the one month Issue #243 leaves '
        'unreached, matching RECOVERY-LOOP-1\'s own last-eligible-month '
        'boundary), so the roster still reads 待機, never 営業可能',
        (tester) async {
          // runSeed を固定する（未指定だと時刻で決まり、eng-01 が抜ける回で不安定だった）.
          final aggregate = publicDemoAggregateAtMonth(15, runSeed: 1);
          expect(aggregate.state.month, 15);
          expect(
            aggregate.state.runtimeForOrNull('eng-01')!.isReadyForFieldSales,
            isTrue,
          );

          await _pumpDemoWith(tester, aggregate);

          expect(
            find.descendant(
              of: find.byKey(_rosterRowKey('eng-01')),
              matching: find.text('待機'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(_rosterRowKey('eng-01')),
              matching: find.text('営業可能'),
            ),
            findsNothing,
          );
        },
      );

      testWidgets(
        'June (month 6): a founding engineer (never in joinedApplicantIds) '
        'now gets the same widened ec(i) render site Issue #243 gives May — '
        'no longer restricted to a later-joined hire — so the roster reads '
        '営業可能, not 待機',
        (tester) async {
          final aggregate = publicDemoAggregateAtMonth(6);
          expect(
            aggregate.state.runtimeForOrNull('eng-01')!.isReadyForFieldSales,
            isTrue,
          );
          expect(aggregate.workflow.applicants.any(
            (a) => a.id == 'eng-01',
          ), isFalse);

          await _pumpDemoWith(tester, aggregate);

          expect(
            find.descendant(
              of: find.byKey(_rosterRowKey('eng-01')),
              matching: find.text('営業可能'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(_rosterRowKey('eng-01')),
              matching: find.text('待機'),
            ),
            findsNothing,
          );
        },
      );

      testWidgets(
        'July (month 8, inside the RECOVERY-LOOP-1 window): the same '
        'still-waiting, ready eng-01 now DOES read 営業可能 — proving the '
        'gate is month/reachability-specific, not a blanket suppression',
        (tester) async {
          final aggregate = publicDemoAggregateAtMonth(8);
          expect(
            aggregate.state.runtimeForOrNull('eng-01')!.isReadyForFieldSales,
            isTrue,
          );

          await _pumpDemoWith(tester, aggregate);

          expect(
            find.descendant(
              of: find.byKey(_rosterRowKey('eng-01')),
              matching: find.text('営業可能'),
            ),
            findsOneWidget,
          );
        },
      );
    });

    test(
      'save/reload (PublicDemoSaveCodec round trip) preserves the same '
      'readiness fact the roster label is derived from — no UI-local state '
      'is persisted or duplicated for this label',
      () {
        const codec = PublicDemoSaveCodec();
        final aggregate = PublicDemoAggregate.initial();
        final before = (
          eng01: aggregate.state.runtimeForOrNull('eng-01')!.isReadyForFieldSales,
          eng02: aggregate.state.runtimeForOrNull('eng-02')!.isReadyForFieldSales,
        );

        final restored = codec.decode(codec.encode(aggregate));
        expect(restored, isNotNull);
        final after = (
          eng01: restored!.state.runtimeForOrNull('eng-01')!.isReadyForFieldSales,
          eng02: restored.state.runtimeForOrNull('eng-02')!.isReadyForFieldSales,
        );

        expect(after, equals(before));
        expect(before.eng01, isTrue);
        expect(before.eng02, isTrue);
      },
    );
  });
}
