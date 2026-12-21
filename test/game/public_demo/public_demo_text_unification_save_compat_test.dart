// 文言統一（Issue #324 高優先度18件）: 画面の文言だけを変え、セーブは変えない。
// 過去の main で作ったセーブ（旧文言の記録を含む）が、そのまま読めて、
// 書き戻しても同じで、判断の一覧と各シートが（旧用語を出さずに）組み立てられる
// ことを確かめる。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

const _codec = PublicDemoSaveCodec();
const _dir = 'test/game/public_demo/fixtures';

/// 統一で画面から無くした言い方（どの判断シートにも出てはいけない）.
const _retired = <String>[
  '今は決められない',
  'お金が足りない',
  '単金',
  '採用面談',
  '協力会社のBPを案件に出すか',
  '今の顧客',
  '手元資金',
  '行動1を使って',
  '行動1つ',
  '退職予兆',
  '現預金',
  '隠れステータス',
  '出向先',
  '契約延長',
];

void main() {
  final fixtures =
      Directory(_dir)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('過去のセーブが1件以上ある', () {
    expect(fixtures, isNotEmpty);
  });

  for (final file in fixtures) {
    final name = file.uri.pathSegments.last;
    group(name, () {
      test('そのまま読めて、書き戻しても変わらない', () {
        final raw = file.readAsStringSync();
        final loaded = _codec.decode(raw);
        expect(loaded, isNotNull, reason: '旧セーブが読めない');
        final once = _codec.encode(loaded!);
        final again = _codec.decode(once);
        expect(again, isNotNull);
        expect(_codec.encode(again!), once);
      });

      test('判断の一覧と各シートが組み立てられ、旧用語を出さない', () {
        final loaded = _codec.decode(file.readAsStringSync())!;
        final decisions = PublicDemoDecisions.of(loaded);
        for (final decision in decisions) {
          // 昇給・創業メンバーの声かけなど、シートを別の画面（人のシート）で
          // 組み立てる判断は、一覧の文言だけを確かめる.
          PublicDemoDecisionSpec? spec;
          try {
            spec = PublicDemoDecisions.specFor(loaded, decision);
          } on StateError {
            spec = null;
          }
          final text = [
            decision.title,
            decision.detail,
            decision.costLabel,
            if (spec != null) ...[
              spec.title,
              spec.situation,
              for (final o in spec.options) ...[
                o.label,
                o.cost,
                o.outcome ?? '',
                o.merit ?? '',
                o.demerit ?? '',
                o.disabledReason ?? '',
              ],
            ],
          ].join('\n');
          for (final old in _retired) {
            expect(text, isNot(contains(old)), reason: '${decision.id}: $old');
          }
        }
      });
    });
  }
}
