import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';

import 'test_support/public_demo_sales_rep_test_helpers.dart';

/// 面接のあと返事を保留した応募者は、1〜2か月で他社に決まる
/// （Owner決定 2026-12-21: 10年テストプレイで保留が17か月残って採用が詰まった）.
void main() {
  const codec = PublicDemoSaveCodec();
  PublicDemoAggregate load() => codec.decode(
    File(
      'test/game/public_demo/fixtures/save_main_9391649_2y_month18.json',
    ).readAsStringSync(),
  )!;

  PublicDemoApplicantStage stageOf(PublicDemoAggregate game, String id) =>
      game.workflow.applicants.firstWhere((a) => a.id == id).stage;

  test('面接済みで保留した応募者は、応募から2か月目の月末に他社へ流れる', () {
    var game = load();
    // 7月応募の保留（11か月前）と、17月応募の保留.
    expect(
      stageOf(game, 'archetype-certHunter'),
      PublicDemoApplicantStage.interviewed,
    );
    expect(
      stageOf(game, 'archetype-gen-17-certHunter-2154'),
      PublicDemoApplicantStage.interviewed,
    );

    game = game.closeMonthAsPlayed();
    expect(game.state.month, 19);
    expect(
      stageOf(game, 'archetype-certHunter'),
      PublicDemoApplicantStage.rejected,
    );
    // 17月応募は、18月末ではまだ待ってくれる.
    expect(
      stageOf(game, 'archetype-gen-17-certHunter-2154'),
      PublicDemoApplicantStage.interviewed,
    );

    game = game.closeMonthAsPlayed();
    expect(
      stageOf(game, 'archetype-gen-17-certHunter-2154'),
      PublicDemoApplicantStage.rejected,
    );
    // 流れた月に「◯◯さんは他社に決まりました」の1行が出る（2026-12-22）.
    final lost = game.management
        .eventsFor(game.state.month - 1)
        .where((e) => PublicDemoClientBook.isLostToOtherLine(e.text))
        .toList();
    expect(lost, isNotEmpty);
    final name = game.workflow.applicants
        .firstWhere((a) => a.id == 'archetype-gen-17-certHunter-2154')
        .name;
    expect(lost.map((e) => e.text), contains('$nameさんは他社に決まりました'));
  });

  test('保留の応募者は、採用の判断キューからも消える', () {
    var game = load();
    game = game.closeMonthAsPlayed().closeMonthAsPlayed();
    for (final id in [
      'archetype-certHunter',
      'archetype-gen-17-certHunter-2154',
    ]) {
      expect(
        game.workflow.applicants.firstWhere((a) => a.id == id).stage,
        PublicDemoApplicantStage.rejected,
      );
    }
  });

  test('営業の応募者も、面接済みなら2か月目・未面接なら翌月末で他社へ', () {
    final base = load();
    var waiting = withSalesApplicant(base);
    expect(waiting.management.salesApplicant, isNotNull);
    waiting = waiting.closeMonthAsPlayed();
    expect(waiting.management.salesApplicant, isNotNull);
    waiting = waiting.closeMonthAsPlayed();
    expect(waiting.management.salesApplicant, isNull);

    var held = withSalesApplicant(base, interviewed: true);
    held = held.closeMonthAsPlayed();
    expect(held.management.salesApplicant, isNotNull);
    held = held.closeMonthAsPlayed();
    expect(held.management.salesApplicant, isNotNull);
    held = held.closeMonthAsPlayed();
    expect(held.management.salesApplicant, isNull);
  });
}
