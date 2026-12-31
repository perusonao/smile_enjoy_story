// 外国籍エンジニアの仕組み（2026-12-20）: 日本語研修・在留資格の更新と期限切れ・
// 帰国の予兆・セーブ互換.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_one_on_one_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _codec = PublicDemoSaveCodec();

/// 外国籍だけ採る方針で遊んだ盤面のうち、[test] を満たす最初の月のはじめ.
PublicDemoAggregate _scene(bool Function(PublicDemoAggregate a) test) {
  // 取引先の倒産の追加（2026-12-31）で抽選が変わり、条件に合う盤面が
  // seed 94 からになったので、探す範囲を広げた.
  for (var seed = 0; seed < 200; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan.withForeign(
        PublicDemoForeignStyle.only,
      ),
      playMode: PublicDemoPlayMode.fixedYears(2),
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

String? _foreignId(PublicDemoAggregate a) {
  for (final e in a.workflow.engineers) {
    if (a.isForeignEngineer(e.id)) return e.id;
  }
  return null;
}

/// [engineerId] の言語プロフィールを書き換えたセーブを読み直す.
PublicDemoAggregate _patch(
  PublicDemoAggregate game,
  String engineerId,
  Map<String, Object?> patch,
) {
  final json = (jsonDecode(_codec.encode(game)) as Map).cast<String, dynamic>();
  final state = ((json['aggregate'] as Map)['state'] as Map)
      .cast<String, dynamic>();
  for (final r in (state['engineerRuntimes'] as List).cast<Map>()) {
    if (r['engineerId'] != engineerId) continue;
    final lang = (r['language'] as Map).cast<String, dynamic>();
    for (final entry in patch.entries) {
      if (entry.value == null) {
        lang.remove(entry.key);
      } else {
        lang[entry.key] = entry.value;
      }
    }
    r['language'] = lang;
  }
  return _codec.decode(jsonEncode(json))!;
}

PublicDemoAggregate _foreignScene() => _scene(
  (a) =>
      a.state.month >= 7 &&
      a.state.month <= 9 &&
      _foreignId(a) != null &&
      a.languageProfileOf(_foreignId(a)!)!.homeReturnSignalMonth == null &&
      (a.satisfactionByEngineerId[_foreignId(a)!] ?? 0) >= 70 &&
      a.state.salesRemaining > 0,
);

void main() {
  group('日本語研修', () {
    test('始めると費用は締めで払い、行動を1つ使い、期間が終わるとレベルが1つ上がる', () {
      final game = _foreignScene();
      final id = _foreignId(game)!;
      final base = _patch(game, id, {'japaneseLevel': 2});
      expect(base.japaneseStudyBlockReason(id), isNull);
      final started = base.startJapaneseStudy(id);
      expect(started.state.salesRemaining, base.state.salesRemaining - 1);
      final profile = started.languageProfileOf(id)!;
      expect(profile.isStudying, isTrue);
      expect(profile.studyTargetLevel, 3);
      expect(started.japaneseStudyBlockReason(id), contains('研修中'));
      var current = started;
      final end = profile.studyEndMonth!;
      var guard = 0;
      while (current.state.month <= end && guard++ < 6) {
        current = current.closeMonthAsPlayed();
      }
      expect(current.languageProfileOf(id)?.japaneseLevel, 3);
      expect(current.languageProfileOf(id)?.isStudying, isFalse);
    });

    test('日本語が母語の人・N1の人は対象外', () {
      final game = _foreignScene();
      final id = _foreignId(game)!;
      expect(
        _patch(game, id, {'japaneseLevel': 5}).japaneseStudyBlockReason(id),
        isNotNull,
      );
      final native = game.workflow.engineers
          .map((e) => e.id)
          .firstWhere((e) => !game.isForeignEngineer(e));
      expect(game.japaneseStudyBlockReason(native), isNotNull);
    });
  });

  group('在留資格', () {
    test('期限の2か月前から手続きでき、期限の月は強制。更新すると延びる', () {
      final game = _foreignScene();
      final id = _foreignId(game)!;
      final month = game.state.month;
      final far = _patch(game, id, {'visaExpiryMonth': month + 6});
      expect(far.visaRenewalDue(id), isFalse);
      expect(far.visaRenewalBlockReason(id), isNotNull);
      final near = _patch(game, id, {'visaExpiryMonth': month + 2});
      expect(near.visaRenewalDue(id), isTrue);
      expect(near.visaRenewalForced(id), isFalse);
      final now = _patch(game, id, {'visaExpiryMonth': month});
      expect(now.visaRenewalForced(id), isTrue);
      final renewed = now.renewVisa(id);
      expect(renewed.state.salesRemaining, now.state.salesRemaining - 1);
      expect(
        renewed.languageProfileOf(id)!.visaExpiryMonth,
        greaterThan(month + 11),
      );
      expect(renewed.visaRenewalDue(id), isFalse);
    });

    test('更新しないと期限の月の締めで参画が止まり、再申請するまで案件に出せない', () {
      final game = _scene((a) {
        final id = _foreignId(a);
        return id != null &&
            a.state.month >= 7 &&
            a.workflow
                .assignedEngineerIds(month: a.state.month + 1)
                .contains(id);
      });
      final id = _foreignId(game)!;
      final month = game.state.month;
      final expiring = _patch(game, id, {'visaExpiryMonth': month});
      final closed = expiring.closeMonthAsPlayed();
      expect(closed.visaLapsedOf(id), isTrue);
      expect(
        closed.workflow.assignedEngineerIds(month: closed.state.month),
        isNot(contains(id)),
      );
      expect(closed.proposalBlockReason(id, 'p'), contains('在留資格'));
      expect(closed.visaRenewalDue(id), isTrue);
      final back = closed.renewVisa(id);
      expect(back.visaLapsedOf(id), isFalse);
      expect(
        back.visaRenewalCostOf(id),
        lessThan(closed.visaRenewalCostOf(id)),
      );
    });
  });

  group('帰国の予兆', () {
    test('気持ちの芽は1on1で察知できる（本人の希望に出る）', () {
      final game = _foreignScene();
      final id = _foreignId(game)!;
      final month = game.state.month;
      final hidden = _patch(game, id, {
        'homeReturnSignalMonth': month,
        'visaExpiryMonth': month + 30,
      });
      expect(hidden.oneOnOneSubjectFor(id)?.homeReturnRisk, isTrue);
      expect(
        PublicDemoOneOnOneGame.hopeOf(hidden.oneOnOneSubjectFor(id)!),
        PublicDemoOneOnOneHope.returnHome,
      );
      expect(game.oneOnOneSubjectFor(id)?.homeReturnRisk, isFalse);
    });
  });

  group('セーブ互換', () {
    test('外国籍の情報があるセーブは、読んで書き直しても同じ', () {
      final game = _foreignScene();
      final text = _codec.encode(game);
      expect(_codec.encode(_codec.decode(text)!), text);
      expect(text.contains('"language"'), isTrue);
    });

    test('日本人だけの盤面は、在留資格のキーを書かず同じに読み書きできる', () {
      PublicDemoAggregate? found;
      PublicDemoStrategyBot.run(
        1,
        PublicDemoStrategyPolicy.standard.withForeign(
          PublicDemoForeignStyle.avoid,
        ),
        playMode: PublicDemoPlayMode.trial,
        onMonthStart: (a) {
          if (found == null && a.state.month >= 7) found = a;
        },
      );
      final text = _codec.encode(found!);
      expect(text.contains('"visaExpiryMonth"'), isFalse);
      expect(_codec.encode(_codec.decode(text)!), text);
    });
  });
}
