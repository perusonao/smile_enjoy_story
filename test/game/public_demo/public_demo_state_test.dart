import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';

void main() {
  group('PublicDemoState', () {
    test('April starts with baseline', () {
      final s = PublicDemoState.aprilStart();
      expect(s.month, 4);
      expect(s.cash, 4000000);
      expect(s.engineerCount, 2);
      expect(s.engineersWaiting, 2);
      expect(s.engineersAssigned, 0);
      // 再設計 第2段階: the base is 3 手番 (営業担当 adds +2).
      expect(s.salesRemaining, 3);
    });
    test('sales capacity cannot exceed the base three', () {
      var s = PublicDemoState.aprilStart();
      for (var i = 0; i < 5; i++) {
        s = s.useSalesSlot();
      }
      expect(s.salesUsed, 3);
      expect(s.salesRemaining, 0);
    });
    test('failed April starts May with two waiting', () {
      final s = PublicDemoState.aprilStart().advanceToMay(
        monthlyExpenses: 800000,
        orderedEngineers: 0,
      );
      expect(s.month, 5);
      expect(s.cash, 3200000);
      expect(s.engineersAssigned, 0);
      expect(s.engineersWaiting, 2);
    });
    test('accepted hire joins in June assigned with order', () {
      final may = PublicDemoState.aprilStart().advanceToMay(
        monthlyExpenses: 800000,
        orderedEngineers: 1,
      );
      final june = may.advanceToJune(
        monthlyExpenses: 800000,
        acceptedHires: 1,
        hiredWithOrders: 1,
      );
      expect(june.engineerCount, 3);
      expect(june.engineersAssigned, 2);
      expect(june.engineersWaiting, 1);
    });
    test('July recomputes assigned and waiting from next orders', () {
      final may = PublicDemoState.aprilStart().advanceToMay(
        monthlyExpenses: 800000,
        orderedEngineers: 1,
      );
      final june = may.advanceToJune(
        monthlyExpenses: 800000,
        acceptedHires: 1,
        hiredWithOrders: 1,
      );
      final july = june.advanceToJuly(
        monthlyExpenses: 800000,
        assignedInJuly: 1,
      );
      expect(july.month, 7);
      expect(july.cash, 1600000);
      expect(july.engineerCount, 3);
      expect(july.engineersAssigned, 1);
      expect(july.engineersWaiting, 2);
      expect(july.salesRemaining, 3);
    });
  });
}
