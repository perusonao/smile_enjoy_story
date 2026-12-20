import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/models/sales_profile.dart'
    show Industry;
import 'package:smile_enjoy_story/game/public_demo/public_demo_position.dart';

void main() {
  group('募集ポジション（単価帯の主軸）', () {
    test('単価から PG/SE/SL/TL/PL/PM が決まる', () {
      expect(PublicDemoPosition.forRate(450000), PublicDemoPosition.pg);
      expect(PublicDemoPosition.forRate(599999), PublicDemoPosition.pg);
      expect(PublicDemoPosition.forRate(600000), PublicDemoPosition.se);
      expect(PublicDemoPosition.forRate(700000), PublicDemoPosition.sl);
      expect(PublicDemoPosition.forRate(800000), PublicDemoPosition.tl);
      expect(PublicDemoPosition.forRate(900000), PublicDemoPosition.pl);
      expect(PublicDemoPosition.forRate(1000000), PublicDemoPosition.pm);
    });

    test('短い表示は「SE／単価70万円」の形', () {
      expect(PublicDemoPosition.lineFor(700000), 'SL／単価70万円/月');
      expect(PublicDemoPosition.lineFor(650000), 'SE／単価65万円/月');
    });

    test('単価の目安帯は仕様どおり', () {
      expect(PublicDemoPosition.pg.bandLabel, '45〜60万円');
      expect(PublicDemoPosition.pm.bandLabel, '100〜110万円');
    });
  });

  group('技術者の格', () {
    test('経験が浅いと能力が高くても上限で止まる', () {
      final p = PublicDemoEngineerPosition.of(
        capability: 90,
        experienceMonths: 6,
        assignedMonths: 0,
      );
      expect(p, PublicDemoPosition.pg);
    });

    test('格は能力と経験の両方で上がる', () {
      PublicDemoPosition at(int cap, int exp, int assigned) =>
          PublicDemoEngineerPosition.of(
            capability: cap,
            experienceMonths: exp,
            assignedMonths: assigned,
          );
      expect(at(95, 200, 30).rank, greaterThanOrEqualTo(at(95, 40, 0).rank));
      expect(at(95, 200, 30), PublicDemoPosition.pm);
      expect(at(95, 130, 12), PublicDemoPosition.pl);
    });
  });

  group('分野', () {
    test('分野経験の効きは3か月1%、上限8%', () {
      expect(PublicDemoField.bonusFor(0), 0);
      expect(PublicDemoField.bonusFor(2), 0);
      expect(PublicDemoField.bonusFor(18), 6);
      expect(PublicDemoField.bonusFor(120), PublicDemoField.maxBonus);
    });

    test('厳しい分野は金融と官公庁だけ、全分野に表示名がある', () {
      expect(PublicDemoField.strict, {Industry.finance, Industry.publicSector});
      for (final i in Industry.values) {
        expect(PublicDemoField.label(i), isNotEmpty);
      }
    });
  });
}
