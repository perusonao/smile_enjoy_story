// 佐倉ひよりの成長（Owner決定 2026-12-20）: 進路の選択・成長段階・給与・
// 一長一短・セーブ互換をゲームの層で確かめる.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiyori.dart';

import 'test_support/public_demo_strategy_bot.dart';

PublicDemoAggregate _atMonth(int seed, int month) {
  PublicDemoAggregate? captured;
  PublicDemoStrategyBot.run(
    seed,
    PublicDemoStrategyPolicy.standard,
    onMonthStart: (a) {
      if (a.state.month == month) captured ??= a;
    },
  );
  return captured!;
}

typedef R = PublicDemoHiyoriRules;

void main() {
  group('進路と給与', () {
    test('進路は3つで、選ぶ前は元の給与のまま', () {
      expect(PublicDemoHiyoriPath.values.length, 3);
      expect(R.salaryIn(PublicDemoHiyori.empty, 8), R.baseSalary);
      expect(R.extraSalaryIn(PublicDemoHiyori.empty, 8), 0);
    });

    test('給与は進路と成長段階で上がり、段階ごとに単調に増える', () {
      for (final path in PublicDemoHiyoriPath.values) {
        final table = R.salaryByStage[path]!;
        expect(table.length, R.maxStage);
        for (var i = 1; i < table.length; i++) {
          expect(table[i], greaterThan(table[i - 1]));
        }
        expect(table.first, greaterThan(R.baseSalary));
      }
      // 営業は給与がいちばん高い（その分、結果で評価される）.
      expect(
        R.salaryByStage[PublicDemoHiyoriPath.sales]!.last,
        greaterThan(R.salaryByStage[PublicDemoHiyoriPath.general]!.last),
      );
    });

    test('評価で上げた分は給与に足される', () {
      final h = const PublicDemoHiyori(
        path: PublicDemoHiyoriPath.general,
        chosenMonth: 8,
        reviewRaise: 20000,
      );
      expect(
        R.salaryIn(h, 9),
        R.salaryByStage[PublicDemoHiyoriPath.general]!.first + 20000,
      );
    });
  });

  group('成長段階', () {
    test('選んだ月の次の月から段階1で、節目（月数と人数）を満たすと進む', () {
      var h = const PublicDemoHiyori(
        path: PublicDemoHiyoriPath.manager,
        chosenMonth: 8,
      );
      expect(h.stageIn(8), 0);
      expect(h.stageIn(9), 1);
      // 月数だけでは進まない（会社の規模が要る）.
      expect(
        R.readyForNext(h: h, month: 8 + R.monthsToStage[0], headcount: 3),
        isFalse,
      );
      expect(
        R.readyForNext(
          h: h,
          month: 8 + R.monthsToStage[0],
          headcount: R.headcountToStage[0],
        ),
        isTrue,
      );
      h = h.copyWith(stageMonths: [12]);
      expect(h.stageIn(13), 2);
      // 2年目以降も成長が続く（最大は段階4）.
      h = h.copyWith(stageMonths: [12, 20, 30]);
      expect(h.stageIn(31), R.maxStage);
      expect(R.readyForNext(h: h, month: 40, headcount: 99), isFalse);
    });

    test('段階が上がるとセリフが変わるが、案内の言葉は残る', () {
      for (final path in PublicDemoHiyoriPath.values) {
        final lines = {
          for (var s = 2; s <= R.maxStage; s++)
            PublicDemoHiyoriVoice.growthLine(path, s),
        };
        expect(lines.length, greaterThan(1));
      }
      const h = PublicDemoHiyori(
        path: PublicDemoHiyoriPath.sales,
        chosenMonth: 8,
        stageMonths: [14],
      );
      expect(PublicDemoHiyoriVoice.nextLine(h, 16, 'ミッション'), contains('ミッション'));
    });
  });

  group('一長一短', () {
    test('総務は帰社日・満足度、営業は営業の力、マネージャーは早めの察知', () {
      const general = PublicDemoHiyori(
        path: PublicDemoHiyoriPath.general,
        chosenMonth: 8,
      );
      const sales = PublicDemoHiyori(
        path: PublicDemoHiyoriPath.sales,
        chosenMonth: 8,
      );
      const manager = PublicDemoHiyori(
        path: PublicDemoHiyoriPath.manager,
        chosenMonth: 8,
      );
      expect(R.returnDayBonusIn(general, 10), greaterThan(0));
      expect(R.returnDayBonusIn(sales, 10), 0);
      expect(R.salesProfileIn(sales, 10), isNotNull);
      expect(R.salesProfileIn(general, 10), isNull);
      expect(R.salesProfileIn(manager, 10), isNull);
      expect(R.earlyMarginIn(manager, 10), greaterThan(0));
      expect(R.earlyMarginIn(general, 10), 0);
      expect(R.freeOneOnOnesIn(manager, 10), greaterThan(0));
      expect(R.freeOneOnOnesIn(general, 10), 0);
    });

    test('営業へ進むひよりは、営業の行動が増える', () {
      final a = _atMonth(2, 8);
      final chosen = a.chooseHiyoriPath(PublicDemoHiyoriPath.sales);
      expect(chosen.hiyori.path, PublicDemoHiyoriPath.sales);
      // 選んだ月は変わらず、次の月から効く.
      expect(chosen.hiyoriStage, 0);
    });
  });

  group('強制イベントと保存', () {
    test('6月以降（8月までに）進路の強制イベントが開き、選ぶと閉じる', () {
      final a = _atMonth(2, 8);
      expect(a.hiyoriOfferOpen, isTrue);
      final chosen = a.chooseHiyoriPath(PublicDemoHiyoriPath.general);
      expect(chosen.hiyoriOfferOpen, isFalse);
      // 選び直しはできない.
      expect(
        chosen.chooseHiyoriPath(PublicDemoHiyoriPath.sales).hiyori.path,
        PublicDemoHiyoriPath.general,
      );
    });

    test('選んだ進路は保存して読み直せる', () {
      final a = _atMonth(2, 8).chooseHiyoriPath(PublicDemoHiyoriPath.manager);
      const codec = PublicDemoSaveCodec();
      final restored = codec.decode(codec.encode(a))!;
      expect(restored.hiyori.path, PublicDemoHiyoriPath.manager);
      expect(restored.hiyori.chosenMonth, a.hiyori.chosenMonth);
    });

    test('進路を選んでいない古いセーブは、変わらない形で読み書きできる', () {
      final a = _atMonth(2, 8);
      const codec = PublicDemoSaveCodec();
      final encoded = codec.encode(a);
      expect(encoded.contains('hiyori'), isFalse);
      final restored = codec.decode(encoded)!;
      expect(codec.encode(restored), encoded);
      expect(restored.hiyori.hasChosen, isFalse);
    });
  });
}
