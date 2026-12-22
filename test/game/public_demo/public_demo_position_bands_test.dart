// 単価帯をポジション（PG〜PM）に統合（Owner決定 2026-12-20）のテスト:
// 帯の定義・案件の種類のポジション・古いセーブの帯の名前の読み替え・
// 格の差（もったいない）の基準.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_position.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_price_tier.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_team_project.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';

PublicDemoAssignment _assignment(PublicDemoPosition? tier, int? rate) =>
    PublicDemoAssignment(
      engineerId: 'e',
      engineerName: '佐藤',
      projectName: 'P',
      deliveryPressure: 50,
      budgetHealth: 50,
      humanity: 60,
      priceTier: tier,
      monthlyRate: rate,
    );

void main() {
  test('ポジションの帯は決めた目安どおり（二重の帯にしない）', () {
    const bands = {
      PublicDemoPosition.pg: (450000, 600000),
      PublicDemoPosition.se: (600000, 750000),
      PublicDemoPosition.sl: (700000, 850000),
      PublicDemoPosition.tl: (800000, 900000),
      PublicDemoPosition.pl: (900000, 1000000),
      PublicDemoPosition.pm: (1000000, 1100000),
    };
    for (final entry in bands.entries) {
      expect(entry.key.minRate, entry.value.$1, reason: entry.key.short);
      expect(entry.key.maxRate, entry.value.$2, reason: entry.key.short);
    }
    expect(PublicDemoPosition.values.length, 6);
  });

  test('帯の中の単価の抽選はポジションの帯に収まる', () {
    for (final position in PublicDemoPosition.values) {
      for (var month = 4; month < 16; month++) {
        final rate = PublicDemoPriceTierRate.draw(
          tier: position,
          runSeed: 7,
          month: month,
          contractIdentity: 'x',
        );
        expect(rate, inInclusiveRange(position.minRate, position.maxRate));
        expect(rate % 10000, 0);
      }
    }
  });

  test('案件の種類のポジションは、その種類の単価の幅を含む帯', () {
    for (final kind in PublicDemoOfferKind.values) {
      final p = kind.position;
      expect(kind.minRate, greaterThanOrEqualTo(p.minRate), reason: kind.name);
      expect(kind.maxRate, lessThanOrEqualTo(p.maxRate), reason: kind.name);
    }
    expect(PublicDemoOfferKind.directPrime.position, PublicDemoPosition.pm);
    expect(
      PublicDemoTeamProject.tierFor(PublicDemoTeamProjectKind.lead),
      PublicDemoPosition.tl,
    );
    expect(
      PublicDemoTeamProject.tierFor(PublicDemoTeamProjectKind.team),
      PublicDemoPosition.pl,
    );
  });

  test('古いセーブの帯の名前（入門〜直契約）はポジションに読み替える', () {
    const legacy = {
      'entry': PublicDemoPosition.pg,
      'standard': PublicDemoPosition.se,
      'upper': PublicDemoPosition.sl,
      'lead': PublicDemoPosition.tl,
      'team': PublicDemoPosition.pl,
      'prime': PublicDemoPosition.pm,
    };
    for (final e in legacy.entries) {
      expect(PublicDemoPosition.fromName(e.key), e.value);
      expect(PublicDemoPosition.fromName(e.value.name), e.value);
      expect(e.value.saveName, e.key);
    }
    expect(PublicDemoPosition.fromName('unknown'), isNull);
    expect(PublicDemoPosition.fromName(null), isNull);
  });

  test('古い契約のJSON（帯の名前が upper など）が読め、保存し直しても同じ名前のまま', () {
    for (final (legacyName, rate, expected) in [
      ('entry', 500000, PublicDemoPosition.pg),
      ('standard', 650000, PublicDemoPosition.se),
      ('upper', 880000, PublicDemoPosition.sl),
      ('lead', 850000, PublicDemoPosition.tl),
      ('team', 950000, PublicDemoPosition.pl),
      ('prime', 970000, PublicDemoPosition.pm),
    ]) {
      final json =
          jsonDecode(jsonEncode(_assignment(expected, rate).toJson()))
              as Map<String, dynamic>;
      json['priceTier'] = legacyName;
      final loaded = PublicDemoAssignment.fromJson(json);
      expect(loaded.priceTier, expected, reason: legacyName);
      expect(loaded.monthlyRate, rate);
      // 保存し直しても同じ名前のまま（1バイトも変えない）.
      expect(loaded.toJson()['priceTier'], legacyName);
    }
  });

  test('格が上のポジションに通れば単価が付き、下に入れば下がる（帯で決まる）', () {
    expect(
      PublicDemoPosition.pg.maxRate,
      lessThan(PublicDemoPosition.sl.minRate),
    );
    expect(
      PublicDemoPosition.sl.minRate,
      greaterThan(PublicDemoPosition.pg.minRate),
    );
    for (var i = 1; i < PublicDemoPosition.values.length; i++) {
      final lower = PublicDemoPosition.values[i - 1];
      final upper = PublicDemoPosition.values[i];
      expect(upper.minRate, greaterThan(lower.minRate));
      expect(upper.maxRate, greaterThan(lower.maxRate));
    }
  });

  test('もったいない使い方の基準: 格が上の段数が多いほど満足度が下がる', () {
    expect(PublicDemoPositionRules.underusedDeltaFor(-1), 0);
    expect(PublicDemoPositionRules.underusedDeltaFor(0), 0);
    expect(PublicDemoPositionRules.underusedDeltaFor(1), -1);
    expect(PublicDemoPositionRules.underusedDeltaFor(2), -2);
    expect(PublicDemoPositionRules.underusedDeltaFor(3), -3);
    expect(
      PublicDemoPositionRules.gap(PublicDemoPosition.sl, PublicDemoPosition.pg),
      2,
    );
    expect(
      PublicDemoPositionRules.noteFor(
        PublicDemoPosition.sl,
        PublicDemoPosition.pg,
      ),
      contains('もったいない'),
    );
    expect(
      PublicDemoPositionRules.noteFor(
        PublicDemoPosition.se,
        PublicDemoPosition.sl,
      ),
      contains('挑戦'),
    );
    expect(
      PublicDemoPositionRules.noteFor(
        PublicDemoPosition.se,
        PublicDemoPosition.se,
      ),
      contains('格どおり'),
    );
  });

  test('案件のポジション表示: 帳簿の案件は種類、それ以外は単価から', () {
    expect(
      PublicDemoClientBook.positionFor(null, 650000),
      PublicDemoPosition.se,
    );
    expect(PublicDemoPosition.lineFor(700000), 'SL／単価70万円/月');
    expect(
      PublicDemoPosition.lineFor(700000, position: PublicDemoPosition.se),
      'SE／単価70万円/月',
    );
  });
}
