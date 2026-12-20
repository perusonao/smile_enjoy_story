// 取引先の開拓（Owner決定 2026-12-20）: 具体的な会社名で開拓し、信頼度が数値
// （0〜100）で上がる。3段階は数値と連動し、二重管理にならない.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_catalog.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_partner_staff.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';

const _first = PublicDemoClientBook.firstClientId;

PublicDemoClientBook _book([
  PublicDemoClientTrust t = PublicDemoClientTrust.firstDeal,
]) => PublicDemoClientBook.initial.copyWith(trust: {_first: t});

PublicDemoAggregate _satoOrdered() {
  for (var seed = 1; seed < 60; seed++) {
    var a = PublicDemoAggregate.initial(runSeed: seed);
    final stage = a.workflow.engineers
        .firstWhere((e) => e.id == 'eng-01')
        .stage;
    if (stage == PublicDemoSalesStage.waiting) {
      a = a.startSkillSheetReview('eng-01');
    }
    a = a.beginSelling('eng-01');
    a = a
        .proposeMatch(engineerId: 'eng-01', projectId: 'project-4-12')
        .introduceProject('eng-01')
        .recordEngineerInterviewResult(
          engineerId: 'eng-01',
          type: PublicDemoInterviewType.partner,
        )
        .recordEngineerInterviewResult(
          engineerId: 'eng-01',
          type: PublicDemoInterviewType.client,
        );
    final after = a.workflow.engineers
        .firstWhere((e) => e.id == 'eng-01')
        .stage;
    if (after == PublicDemoSalesStage.clientInterviewPassed) {
      return a.recordOrder('eng-01');
    }
  }
  throw StateError('no seed');
}

void main() {
  group('信頼度の数値と3段階は連動する（二重管理なし）', () {
    test('段階に入った直後の数値: 初取引20・顔なじみ40・信頼70', () {
      expect(_book().pointsOf(_first), 20);
      final familiar = _book().withOrder(
        engineerId: 'eng-01',
        clientId: _first,
      );
      expect(familiar.trustOf(_first), PublicDemoClientTrust.familiar);
      expect(familiar.pointsOf(_first), 40);
      final trusted = familiar.withRenewal(_first);
      expect(trusted.trustOf(_first), PublicDemoClientTrust.trusted);
      expect(trusted.pointsOf(_first), 70);
    });

    test('数値は段階の範囲に収まり、更新のたびに+8（上限100）', () {
      var b = _book(PublicDemoClientTrust.trusted).withPoints(_first, 70);
      for (var i = 0; i < 6; i++) {
        b = b.withRenewal(_first);
      }
      expect(b.pointsOf(_first), 100);
      // 初取引の範囲（0〜39）を超える値は入らない.
      final capped = _book().withPoints(_first, 90);
      expect(capped.pointsOf(_first), 39);
      // 段階が下がると数値も下がる（読み出し時に範囲へ収める）.
      final lowered = b.copyWith(
        trust: {_first: PublicDemoClientTrust.familiar},
      );
      expect(lowered.pointsOf(_first), 69);
    });

    test('合格見込みへの上乗せは数値で連続的に変わる', () {
      expect(PublicDemoClientBook.chanceBonusForPoints(20), 0);
      expect(PublicDemoClientBook.chanceBonusForPoints(40), 3);
      expect(PublicDemoClientBook.chanceBonusForPoints(70), 8);
      expect(PublicDemoClientBook.chanceBonusForPoints(100), 13);
      expect(
        PublicDemoClientBook.chanceBonusForPoints(55),
        greaterThan(PublicDemoClientBook.chanceBonusForPoints(45)),
      );
    });

    test('信頼度90以上で、リードを任される案件が加わる（件数・ポジションが変わる）', () {
      var b = _book(PublicDemoClientTrust.trusted).withPoints(_first, 70);
      expect(
        b.kindsFor(_first),
        isNot(contains(PublicDemoOfferKind.trustedLead)),
      );
      b = b.withPoints(_first, 90);
      expect(b.kindsFor(_first), contains(PublicDemoOfferKind.trustedLead));
      expect(
        PublicDemoOfferKind.trustedLead.position.requiredLevel,
        greaterThan(PublicDemoOfferKind.trustedPremium.position.requiredLevel),
      );
      // 次に何が開くかの1行.
      expect(_book().nextUnlockLine(_first), contains('40'));
      expect(
        _book(
          PublicDemoClientTrust.trusted,
        ).withPoints(_first, 72).nextUnlockLine(_first),
        contains('90'),
      );
    });
  });

  group('具体的な会社名', () {
    test('開拓候補は架空の会社名で、会社ごとに特徴が違う', () {
      final names = PublicDemoCompanyCatalog.all.map((c) => c.name).toSet();
      expect(names.length, PublicDemoCompanyCatalog.all.length);
      final upper = PublicDemoCompanyCatalog.upper;
      expect(upper.length, 8);
      // 単価傾向も厳しさも、会社によって違う（いつも同じ会社が最適にならない）.
      expect(upper.map((c) => c.ratePercent).toSet().length, greaterThan(3));
      expect(upper.map((c) => c.strictness).toSet().length, greaterThan(3));
      expect(upper.map((c) => c.field).toSet().length, greaterThan(3));
      final crest = PublicDemoCompanyCatalog.byId('client-crest-bank')!;
      final orbit = PublicDemoCompanyCatalog.byId('client-orbit-retail')!;
      // 高単価の会社は厳しく、通りやすい会社は単価が低い（トレードオフ）.
      expect(crest.ratePercent, greaterThan(orbit.ratePercent));
      expect(crest.strictness, lessThan(orbit.strictness));
    });

    test('会社の単価傾向が、同じ種類の案件の単価に出る', () {
      int rate(String id) => PublicDemoClientBook.rateFor(
        runSeed: 3,
        month: 6,
        clientId: id,
        kind: PublicDemoOfferKind.prospectPremium,
      );
      var higher = 0;
      for (var month = 5; month < 15; month++) {
        int at(String id) => PublicDemoClientBook.rateFor(
          runSeed: 3,
          month: month,
          clientId: id,
          kind: PublicDemoOfferKind.prospectPremium,
        );
        if (at('client-crest-bank') >= at('client-orbit-retail')) higher++;
      }
      expect(higher, greaterThanOrEqualTo(8));
      // 単価はポジションの帯を出ない.
      final position = PublicDemoOfferKind.prospectPremium.position;
      for (final id in PublicDemoClientBook.clientOrder) {
        expect(rate(id), inInclusiveRange(position.minRate, position.maxRate));
      }
    });

    test('新しい会社の案件idは、これまでの会社の案件idを変えない', () {
      expect(PublicDemoClientBook.clientOrder.take(4).toList(), [
        'client-axis-soft',
        'client-future-web',
        'client-nova-infra',
        'client-bright-solutions',
      ]);
      final id = PublicDemoClientBook.idFor(
        7,
        'client-crest-bank',
        PublicDemoOfferKind.prospectPremium,
      );
      final parsed = PublicDemoClientBook.parseId(id)!;
      expect(parsed.clientId, 'client-crest-bank');
      expect(parsed.kind, PublicDemoOfferKind.prospectPremium);
      expect(parsed.month, 7);
    });
  });

  group('会社を指定した開拓', () {
    test('候補は会社名の一覧で、指定した会社の開拓が始まる', () {
      final a = _satoOrdered();
      final names = a.prospectCandidates.map((c) => c.name).toList();
      expect(names, isNotEmpty);
      expect(names.length, lessThanOrEqualTo(5));
      expect(names, isNot(contains('Axis Soft'))); // 取引中の会社は出ない
      final pick = a.prospectCandidates.last;
      final started = a.startProspectingCompany(pick.id);
      expect(started.clientBook.prospect?.clientId, pick.id);
      // 候補にない会社は始められない.
      expect(
        identical(a.startProspectingCompany('client-axis-soft'), a),
        isTrue,
      );
    });

    test('開拓が終わると、営業の力に応じた信頼度から取引が始まる', () {
      const id = 'client-orbit-retail';
      PublicDemoClientBook finish(int bonus) {
        var b = _book().copyWith(
          prospect: const PublicDemoProspect(
            type: PublicDemoProspectType.easy,
            clientId: id,
            startedMonth: 5,
          ),
        );
        for (var m = 5; b.prospect != null && m < 30; m++) {
          b = b
              .closeMonth(
                closedMonth: m,
                idleEngineerIds: const [],
                busyEngineerIds: const [],
                salesDevelopmentBonus: bonus,
              )
              .book;
        }
        return b;
      }

      final weak = finish(0);
      final strong = finish(2);
      expect(weak.trustOf(id), PublicDemoClientTrust.firstDeal);
      expect(weak.pointsOf(id), 20);
      expect(strong.pointsOf(id), greaterThan(weak.pointsOf(id)));
      expect(strong.pointsOf(id), lessThan(40));
    });

    test('BP協力会社を開拓すると信頼度が上がり、紹介される人の質と取り分が変わる', () {
      final partner = PublicDemoCompanyCatalog.partners.first;
      var b = _book().copyWith(
        prospect: PublicDemoProspect(
          type: PublicDemoProspectType.easy,
          clientId: partner.id,
          startedMonth: 5,
        ),
      );
      for (var m = 5; b.prospect != null && m < 30; m++) {
        b = b
            .closeMonth(
              closedMonth: m,
              idleEngineerIds: const [],
              busyEngineerIds: const [],
              salesDevelopmentBonus: 0,
            )
            .book;
      }
      expect(
        b.pointsOf(partner.id),
        greaterThan(PublicDemoClientBook.partnerStartPoints),
      );
      expect(b.trust.containsKey(partner.id), isFalse); // 帳簿の上位会社には入らない
      // 信頼度が高いほど経験が長く、取り分は低い.
      expect(
        PublicDemoPartnerStaff.qualityShiftFor(80),
        greaterThan(PublicDemoPartnerStaff.qualityShiftFor(20)),
      );
      var found = false;
      for (var month = 5; month < 15 && !found; month++) {
        final base = PublicDemoPartnerStaff.candidatesFor(
          runSeed: 4,
          month: month,
          languages: const [],
        );
        final trusted = PublicDemoPartnerStaff.candidatesFor(
          runSeed: 4,
          month: month,
          languages: const [],
          partnerPoints: {
            for (final c in PublicDemoCompanyCatalog.partners) c.id: 90,
          },
        );
        for (var i = 0; i < base.length; i++) {
          expect(
            trusted[i].experienceYears,
            greaterThanOrEqualTo(base[i].experienceYears),
          );
          if (trusted[i].experienceYears > base[i].experienceYears) {
            found = true;
          }
        }
      }
      expect(found, isTrue);
    });
  });

  group('セーブ互換', () {
    test('信頼度の数値が基準値のままなら、古いセーブと同じJSON', () {
      final json = _book()
          .withOrder(engineerId: 'eng-01', clientId: _first)
          .toJson();
      expect(json.containsKey('trustPoints'), isFalse);
      final restored = PublicDemoClientBook.fromJson(json);
      expect(restored.toJson(), json);
      expect(restored.pointsOf(_first), 40);
    });

    test('数値を持つセーブは往復しても同じ', () {
      final b = _book(PublicDemoClientTrust.trusted).withPoints(_first, 83);
      final json = b.toJson();
      expect(json['trustPoints'], {_first: 83});
      expect(PublicDemoClientBook.fromJson(json).pointsOf(_first), 83);
    });

    test('開拓中のセーブ（会社指定）を保存して読み直せる', () {
      final a = _satoOrdered();
      final pick = a.prospectCandidates.first;
      final started = a.startProspectingCompany(pick.id);
      const codec = PublicDemoSaveCodec();
      final restored = codec.decode(codec.encode(started))!;
      expect(restored.clientBook.prospect?.clientId, pick.id);
      expect(
        restored.clientBook.pointsOf(_first),
        started.clientBook.pointsOf(_first),
      );
    });
  });
}
