// Pマーク／ISMSの取得（Owner決定 2026-12-20）: 費用・審査・維持費・効果・セーブ.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_privacy_cert.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_troubles.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _codec = PublicDemoSaveCodec();

/// ボットが standard で遊んだ盤面のうち、[test] を満たす最初の月のはじめ.
PublicDemoAggregate _scene(
  bool Function(PublicDemoAggregate a) test, {
  PublicDemoPlayMode playMode = PublicDemoPlayMode.trial,
}) {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      playMode: playMode,
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

PublicDemoAggregate _juneOrLater() =>
    _scene((a) => a.state.month >= 6 && a.state.month <= 8);

PublicDemoAggregate _year2(int month) => _scene(
  (a) => a.state.month == month,
  playMode: PublicDemoPlayMode.fixedYears(2),
);

/// [cert] を申請した盤面（申請済みのセーブを作って読む）.
PublicDemoAggregate _withApplied(
  PublicDemoAggregate game,
  Map<String, int> applied,
) {
  final json = (jsonDecode(_codec.encode(game)) as Map).cast<String, dynamic>();
  final state = ((json['aggregate'] as Map)['state'] as Map)
      .cast<String, dynamic>();
  final management = (state['management'] as Map? ?? {})
      .cast<String, dynamic>();
  management['privacy'] = {'applied': applied, 'offerAnswered': true};
  state['management'] = management;
  (json['aggregate'] as Map)['state'] = state;
  return _codec.decode(jsonEncode(json))!;
}

void main() {
  group('費用・審査・維持費の表', () {
    test('Pマーク: 申請月に50万円、審査3か月、取得後は12か月ごとに15万円', () {
      const cert = PublicDemoPrivacyCert(applied: {'pmark': 7});
      expect(cert.costIn(7), 500000);
      expect(cert.costIn(8), 0);
      expect(cert.reviewingIn(8), PublicDemoCertKind.pmark);
      expect(cert.reviewingIn(10), PublicDemoCertKind.pmark);
      expect(cert.reviewingIn(11), isNull);
      // 11月から効く（7+3+1）。維持費は効き始めてから12か月ごと.
      expect(cert.holdsIn(PublicDemoCertKind.pmark, 10), isFalse);
      expect(cert.holdsIn(PublicDemoCertKind.pmark, 11), isTrue);
      expect(cert.costIn(11), 0);
      expect(cert.costIn(23), 150000);
      expect(cert.costIn(35), 150000);
      expect(cert.costIn(24), 0);
    });

    test('ISMS: 申請月に150万円、審査6か月、維持費40万円（Pマークの維持費を含む）', () {
      const cert = PublicDemoPrivacyCert(applied: {'pmark': 6, 'isms': 17});
      // Pマークは10月から効く。2年目の維持費は22月（=10+12）.
      expect(cert.costIn(22), 150000);
      expect(cert.costIn(17), 1500000);
      // ISMSは17+6+1=24から効く。24の次の維持費は36、Pマークの分はもう払わない.
      expect(cert.holdsIn(PublicDemoCertKind.isms, 24), isTrue);
      expect(cert.costIn(34), 0);
      expect(cert.costIn(36), 400000);
      expect(cert.heldIn(24), PublicDemoCertKind.isms);
    });
  });

  group('申請', () {
    test('4月は申請できない。5月以降の資金があるときに申請できる', () {
      final april = PublicDemoAggregate.initial(runSeed: 3);
      expect(
        april.certApplyBlockers(PublicDemoCertKind.pmark),
        contains('5月から申請できます'),
      );
      expect(
        identical(april.applyForCertification(PublicDemoCertKind.pmark), april),
        isTrue,
      );
      final june = _juneOrLater();
      expect(june.certApplyBlockers(PublicDemoCertKind.pmark), isEmpty);
    });

    test('申請しても行動は使わず、お金は今月の締めで払う', () {
      final game = _juneOrLater();
      final applied = game.applyForCertification(PublicDemoCertKind.pmark);
      expect(applied.state.salesRemaining, game.state.salesRemaining);
      expect(applied.state.cash, game.state.cash);
      expect(
        applied.management.events.last.kind,
        PublicDemoManagementEventKind.privacyCert,
      );
      final item = applied.moneyOutlook!.month.otherItems
          .where((i) => i.kind == PublicDemoMoneyItemKind.certification)
          .single;
      expect(item.amount, 500000);
      final plain = game.closeMonthAsPlayed();
      final closed = applied.closeMonthAsPlayed();
      expect(plain.state.cash - closed.state.cash, 500000);
      expect(
        closed.latestMoneyResult!.actual.otherItems
            .where((i) => i.kind == PublicDemoMoneyItemKind.certification)
            .single
            .amount,
        500000,
      );
    });

    test('二重に申請できない。審査中は別の認証を申請できない', () {
      final game = _juneOrLater().applyForCertification(
        PublicDemoCertKind.pmark,
      );
      expect(
        game.certApplyBlockers(PublicDemoCertKind.pmark),
        contains('すでに申請しています'),
      );
      expect(
        game.certApplyBlockers(PublicDemoCertKind.isms),
        contains('Pマークを取得してから申請できます'),
      );
    });

    test('審査が終わる前に年度が終わる月は申請できない（1年の体験版）', () {
      final late = _scene((a) => a.state.month == 13);
      expect(
        late.certApplyBlockers(PublicDemoCertKind.pmark),
        contains('審査が終わる前に年度が終わります'),
      );
    });

    test('判断イベントは3名以上か7月以降、1回だけ', () {
      final may = PublicDemoAggregate.initial(
        runSeed: 3,
      ).closeApril(monthlyExpenses: 0);
      final early = _scene(
        (a) =>
            a.state.month >= 5 &&
            a.state.month < 7 &&
            a.state.engineerCount < PublicDemoPrivacy.offerEngineerCount,
      );
      expect(early.privacyOfferOpen, isFalse);
      final july = _scene((a) => a.state.month == 7);
      expect(july.privacyOfferOpen, isTrue);
      final declined = july.declinePrivacyOffer();
      expect(declined.privacyOfferOpen, isFalse);
      // 見送ったあとも、あとから申請できる.
      expect(declined.certApplyBlockers(PublicDemoCertKind.pmark), isEmpty);
      expect(may.state.month, 5);
    });
  });

  group('審査中は行動が1回減る', () {
    test('審査の月のはじめは、行動を1回使った状態になる', () {
      final game = _juneOrLater();
      final applied = game.applyForCertification(PublicDemoCertKind.pmark);
      final review = applied.closeMonthAsPlayed();
      expect(review.certReviewing, PublicDemoCertKind.pmark);
      expect(review.state.salesUsed, greaterThanOrEqualTo(1));
      expect(
        review.state.salesRemaining,
        game.closeMonthAsPlayed().state.salesRemaining - 1,
      );
    });

    test('取得すると行動は元に戻り、取得の出来事が残る', () {
      var game = _scene(
        (a) => a.state.month == 5,
      ).applyForCertification(PublicDemoCertKind.pmark);
      expect(game.state.month, 5);
      for (var i = 0; i < 3; i++) {
        game = game.closeMonthAsPlayed();
        expect(game.certReviewing, PublicDemoCertKind.pmark);
      }
      // 審査の最後の月（8月）の締めで取得（9月から効く）.
      game = game.closeMonthAsPlayed();
      expect(game.state.month, 9);
      expect(game.certReviewing, isNull);
      expect(game.certHeld, PublicDemoCertKind.pmark);
      expect(game.state.salesUsed, 0);
      expect(
        game.management.events.any(
          (e) =>
              e.kind == PublicDemoManagementEventKind.privacyCert &&
              e.text.contains('取得した'),
        ),
        isTrue,
      );
    });
  });

  group('効果', () {
    test('客先面談の見込みが上がる（上位の帯はさらに上がる）', () {
      final base = _scene(
        (a) => a.state.month >= 9 && a.workflow.engineers.isNotEmpty,
      );
      final held = _withApplied(base, {'pmark': 4});
      expect(PublicDemoPrivacy.trustBonusIn(held.management, 9), 6);
      expect(PublicDemoPrivacy.upperBandBonusIn(held.management, 9), 10);
      final fit = PublicDemoClientBook.fitFor(
        runtime: base.state.runtimeForOrNull(base.workflow.engineers.first.id)!,
        humanity: 60,
        clientId: PublicDemoClientBook.firstClientId,
        kind: PublicDemoOfferKind.values.first,
        trust: PublicDemoClientTrust.familiar,
      );
      final withCert = PublicDemoClientBook.fitFor(
        runtime: base.state.runtimeForOrNull(base.workflow.engineers.first.id)!,
        humanity: 60,
        clientId: PublicDemoClientBook.firstClientId,
        kind: PublicDemoOfferKind.values.first,
        trust: PublicDemoClientTrust.familiar,
        certTrustBonus: 6,
        certUpperBandBonus: 10,
      );
      expect(withCert.clientChance, greaterThanOrEqualTo(fit.clientChance));
    });

    test('上位・直契約の人数の条件が緩む', () {
      final m = const PublicDemoManagementState().copyWith(
        privacy: const PublicDemoPrivacyCert(applied: {'pmark': 4}),
      );
      expect(PublicDemoPrivacy.headcountReliefIn(m, 7), 0);
      expect(PublicDemoPrivacy.headcountReliefIn(m, 8), 2);
      final isms = const PublicDemoManagementState().copyWith(
        privacy: const PublicDemoPrivacyCert(applied: {'pmark': 4, 'isms': 8}),
      );
      expect(PublicDemoPrivacy.headcountReliefIn(isms, 15), 3);
    });

    test('情報漏洩系トラブルが起きにくく、被害も小さい', () {
      final leak = PublicDemoTroubleKind.values.firstWhere((k) => k.isSecurity);
      const troubles = PublicDemoTroubles.empty;
      final bp = troubles.chanceBp(
        kind: leak,
        band: PublicDemoTraitBand.low,
        engineerId: 'e',
        month: 9,
      );
      final halved = troubles.chanceBp(
        kind: leak,
        band: PublicDemoTraitBand.low,
        engineerId: 'e',
        month: 9,
        certChancePercent: 50,
      );
      expect(halved, bp * 50 ~/ 100);
      final response = leak.responses.firstWhere(
        (r) => r.cash > 0,
        orElse: () => leak.responses.first,
      );
      expect(
        PublicDemoTroubles.costOf(
          leak,
          response,
          trained: false,
          certDamagePercent: 40,
        ),
        response.cash * 40 ~/ 100,
      );
    });
  });

  group('セーブ', () {
    test('申請していなければセーブに何も書かない（既存セーブとバイト一致）', () {
      final game = _juneOrLater();
      final json = _codec.encode(game);
      expect(json, isNot(contains('privacy')));
      expect(_codec.encode(_codec.decode(json)!), json);
    });

    test('既存の全セーブ fixture を読み、再保存でバイト一致する', () {
      final files = Directory(
        'test/game/public_demo/fixtures',
      ).listSync().whereType<File>().where((f) => f.path.endsWith('.json'));
      expect(files, isNotEmpty);
      for (final file in files) {
        final raw = file.readAsStringSync();
        final loaded = _codec.decode(raw);
        expect(loaded, isNotNull, reason: file.path);
        expect(loaded!.management.privacyValue, isNull, reason: file.path);
        // 再保存しても、認証の項目は足されない（ほかの項目も変わらない）.
        expect(
          jsonDecode(_codec.encode(loaded)),
          jsonDecode(raw),
          reason: file.path,
        );
      }
    });

    test('申請した状態は残り、読み直しても同じ', () {
      final applied = _juneOrLater().applyForCertification(
        PublicDemoCertKind.pmark,
      );
      final json = _codec.encode(applied);
      expect(json, contains('privacy'));
      final reloaded = _codec.decode(json)!;
      expect(
        reloaded.privacyCert.appliedMonthOf(PublicDemoCertKind.pmark),
        applied.state.month,
      );
      expect(_codec.encode(reloaded), json);
    });

    test('壊れた値は読めない（落ちずに null）', () {
      final applied = _juneOrLater().applyForCertification(
        PublicDemoCertKind.pmark,
      );
      final json = _codec.encode(applied).replaceFirst('"pmark"', '"unknown"');
      expect(() => _codec.decode(json), returnsNormally);
    });
  });

  group('2年目: ISMS', () {
    test('Pマークを取得済みの2年目に申請できる。1年目と未取得では申請できない', () {
      final april2 = _year2(16);
      expect(
        april2.certApplyBlockers(PublicDemoCertKind.isms),
        contains('Pマークを取得してから申請できます'),
      );
      final held = _withApplied(april2, {'pmark': 5});
      expect(held.certHeld, PublicDemoCertKind.pmark);
      expect(held.certApplyBlockers(PublicDemoCertKind.isms), isEmpty);
      final applied = held.applyForCertification(PublicDemoCertKind.isms);
      expect(applied.privacyCert.appliedMonthOf(PublicDemoCertKind.isms), 16);
      expect(
        applied.moneyOutlook!.month.otherItems
            .where((i) => i.kind == PublicDemoMoneyItemKind.certification)
            .single
            .amount,
        1500000,
      );
    });
  });
}
