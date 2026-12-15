import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';

/// 12MONTH-3: month's valid range extends from 4-8 to 4-15, and a new
/// [PublicDemoState.fiscalYearCompleted] field is added. Neither change may
/// break loading a save created before this change, and both new-range
/// values must round trip.
void main() {
  group('month JSON round trip across the extended range', () {
    test('months 13, 14, and 15 round trip', () {
      for (final month in [13, 14, 15]) {
        final state = PublicDemoState.aprilStart().copyWith(month: month);
        final loaded = PublicDemoState.fromJson(state.toJson());
        expect(loaded.month, month);
      }
    });

    test('old-save months 4 through 8 still round trip (regression)', () {
      for (var month = 4; month <= 8; month++) {
        final state = PublicDemoState.aprilStart().copyWith(month: month);
        final loaded = PublicDemoState.fromJson(state.toJson());
        expect(loaded.month, month);
      }
    });
  });

  group('fiscalYearCompleted JSON round trip', () {
    test('true round trips', () {
      final state = PublicDemoState.aprilStart().copyWith(
        month: 15,
        fiscalYearCompleted: true,
      );
      expect(
        PublicDemoState.fromJson(state.toJson()).fiscalYearCompleted,
        isTrue,
      );
    });

    test('false round trips', () {
      final state = PublicDemoState.aprilStart();
      expect(
        PublicDemoState.fromJson(state.toJson()).fiscalYearCompleted,
        isFalse,
      );
    });

    test('an old save with no fiscalYearCompleted key normalizes to false', () {
      final old = PublicDemoState.aprilStart().toJson()
        ..remove('fiscalYearCompleted');
      expect(PublicDemoState.fromJson(old).fiscalYearCompleted, isFalse);
    });

    test('a malformed fiscalYearCompleted value normalizes to false', () {
      final malformed = PublicDemoState.aprilStart().toJson()
        ..['fiscalYearCompleted'] = 'yes';
      expect(PublicDemoState.fromJson(malformed).fiscalYearCompleted, isFalse);
    });
  });

  group('recruitment media is open April-February (再設計 第2段階)', () {
    // 12MONTH-3-FIX1 P1-2 had reverted the window to 4-8 because no UI past
    // month 5 could process an applicant. The Sales tab now renders the
    // applicant funnel every month and 再設計 第2段階 makes hiring a
    // year-round decision; March stays closed because a March hire would
    // join after the fiscal year ends (a paid dead end).
    test('months 4 through 14 are valid', () {
      final state = PublicDemoState.aprilStart();
      for (var month = 4; month <= 14; month++) {
        expect(
          state.canUseRecruitmentMediaInMonth(month),
          isTrue,
          reason: 'month $month',
        );
      }
    });

    test('March (15) and month 16 are rejected', () {
      final state = PublicDemoState.aprilStart();
      expect(state.canUseRecruitmentMediaInMonth(15), isFalse);
      expect(state.canUseRecruitmentMediaInMonth(16), isFalse);
    });

    test('markRecruitmentMediaUsed for March is a no-op', () {
      final start = PublicDemoState.aprilStart();
      final used = start.markRecruitmentMediaUsed(15);
      expect(used, same(start));
      expect(used.recruitmentMediumUsedMonth, isNull);
    });

    test('markRecruitmentMediaUsed records a winter month', () {
      final used = PublicDemoState.aprilStart().markRecruitmentMediaUsed(13);
      expect(used.recruitmentMediumUsedMonth, 13);
    });
  });
}
