import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_aim.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_home_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

/// 2年目以降も、ひよりが「今年の採用目安」を案内し続け、判断の先頭は
/// 「待機中の人を提案」に固定する（Owner決定 2026-12-21）.
void main() {
  const codec = PublicDemoSaveCodec();
  PublicDemoAggregate load() => codec.decode(
    File(
      'test/game/public_demo/fixtures/save_main_9391649_2y_month18.json',
    ).readAsStringSync(),
  )!;

  test('2年目以降は今年の採用目安が出る（1年目は出ない）', () {
    final game = load();
    expect(game.state.year, 2);
    expect(PublicDemoHiringAim.appliesTo(game), isTrue);
    final aim = PublicDemoHiringAim.of(game);
    expect(aim.aim, inInclusiveRange(2, 4));
    expect(aim.line, contains('今年の採用目安は${aim.aim}人です'));

    final first = PublicDemoAggregate.initial(runSeed: 1);
    expect(PublicDemoHiringAim.appliesTo(first), isFalse);
  });

  test('待機が2人以上なら、先に案件へ提案するよう案内する', () {
    const waiting = PublicDemoHiringAim(
      year: 3,
      aim: 3,
      hired: 0,
      waiting: 2,
      officeRoom: 4,
    );
    expect(waiting.remaining, 0);
    expect(waiting.line, contains('先に案件へ提案'));

    const open = PublicDemoHiringAim(
      year: 3,
      aim: 3,
      hired: 1,
      waiting: 0,
      officeRoom: 4,
    );
    expect(open.remaining, 2);
    expect(open.line, contains('あと2人'));

    const full = PublicDemoHiringAim(
      year: 3,
      aim: 3,
      hired: 0,
      waiting: 0,
      officeRoom: 0,
    );
    expect(full.remaining, 0);
    expect(full.line, contains('満員'));
  });

  test('ひよりの行に、2年目以降は今年の採用目安が入る', () {
    final game = load();
    final lines = PublicDemoHiyoriLines.of(game, PublicDemoDecisions.of(game));
    expect(lines.where((l) => l.contains('今年の採用目安')), hasLength(1));
  });

  test('判断の先頭は、待機中の人を提案する判断に固定される', () {
    // 4月: 佐藤・鈴木が待機。初回だけ強制の問い以外では、提案が先頭.
    final game = PublicDemoAggregate.initial(runSeed: 7);
    final decisions = PublicDemoDecisions.of(game);
    final place = decisions
        .where((d) => d.kind == PublicDemoDecisionKind.placeIdle)
        .toList();
    expect(place, isNotEmpty);
    expect(decisions.first.kind, PublicDemoDecisionKind.placeIdle);
    // 初回だけ強制の問い（重要度4・5）より前には来ない.
    expect(PublicDemoSalesDecisions.placeIdleImportance, greaterThan(5));
    expect(PublicDemoSalesDecisions.placeIdleImportance, lessThan(8));
  });

  test('2年目以降のガイドは、待機中の人の提案を先に案内する', () {
    final game = load();
    final listed = [
      for (final d in PublicDemoDecisions.of(game))
        if (d.listed) d,
    ];
    final mission = PublicDemoMonthMission.of(game, listed);
    final hint = PublicDemoGuide.hintFor(
      game,
      listed: listed,
      mission: mission,
      // 解放の告知（1回だけ）は見たあとの案内を確かめる.
      seenTips: const {
        PublicDemoGuide.contractUnlockKey,
        PublicDemoGuide.contractWaitKey,
        PublicDemoGuide.inHouseUnlockKey,
        PublicDemoGuide.inHouseWaitKey,
      },
    );
    final head = mission.decision;
    if (head != null && head.kind == PublicDemoDecisionKind.placeIdle) {
      expect(hint, isNotNull);
      expect(hint!.text, contains('待機中の'));
      expect(hint.decisionId, head.id);
    }
  });
}
