import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_editor.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';

/// 社員エディット（Owner決定 2026-12-18、パワプロ・ファイプロ風の第3弾）.
void main() {
  const codec = PublicDemoSaveCodec();

  PublicDemoAggregate start() => PublicDemoAggregate.initial(runSeed: 7);

  Map<PublicDemoTrait, int> spread(List<int> values) => {
    for (var i = 0; i < PublicDemoEditorBudget.traits.length; i++)
      PublicDemoEditorBudget.traits[i]: values[i],
  };

  group('名前', () {
    test('整える・長すぎる・空は使えない', () {
      expect(PublicDemoEditorCommands.cleanName('  山田　 太郎 '), '山田 太郎');
      expect(PublicDemoEditorCommands.cleanName(''), isNull);
      expect(PublicDemoEditorCommands.cleanName('   '), isNull);
      expect(PublicDemoEditorCommands.cleanName('あ' * 13), isNull);
      expect(PublicDemoEditorCommands.cleanName('あ' * 12), isNotNull);
      expect(PublicDemoEditorCommands.cleanName('a<b'), isNull);
    });

    test('名前を変えると、社員・契約の名前が変わり、セーブを通しても残る', () {
      final a = start();
      final id = a.workflow.engineers.first.id;
      final next = a.renameEmployee(id, '山田 太郎');
      expect(
        next.workflow.engineers.firstWhere((e) => e.id == id).name,
        '山田 太郎',
      );
      for (final assignment in next.workflow.assignments.where(
        (x) => x.engineerId == id,
      )) {
        expect(assignment.engineerName, '山田 太郎');
      }
      expect(next.management.events.last.text, contains('山田 太郎'));
      final back = codec.decode(codec.encode(next))!;
      expect(
        back.workflow.engineers.firstWhere((e) => e.id == id).name,
        '山田 太郎',
      );
      expect(codec.encode(back), codec.encode(next));
    });

    test('同じ名前・使えない名前・いない人は何もしない', () {
      final a = start();
      final e = a.workflow.engineers.first;
      expect(identical(a.renameEmployee(e.id, e.name), a), isTrue);
      expect(identical(a.renameEmployee(e.id, ' '), a), isTrue);
      expect(identical(a.renameEmployee('nobody', '山田'), a), isTrue);
    });
  });

  group('顔と性格', () {
    test('顔・性格を決めてセーブを通しても残り、能力は変わらない', () {
      final a = start();
      final id = a.workflow.engineers.first.id;
      final before = {
        for (final t in PublicDemoTrait.values) t: a.traitsOf(id).bandOf(t),
      };
      final next = a
          .setFace(id, 'mentor')
          .setPersonality(id, PublicDemoPersonality.bold);
      expect(next.faceKeyOf(id), 'mentor');
      expect(next.personalityOf(id), PublicDemoPersonality.bold);
      expect(next.taglineOf(id), PublicDemoPersonality.bold.tagline);
      for (final t in PublicDemoTrait.values) {
        expect(next.traitsOf(id).bandOf(t), before[t]);
      }
      final back = codec.decode(codec.encode(next))!;
      expect(back.faceKeyOf(id), 'mentor');
      expect(back.personalityOf(id), PublicDemoPersonality.bold);
      expect(identical(next.setFace(id, 'mentor'), next), isTrue);
      expect(identical(next.setFace(id, 'zzz'), next), isTrue);
    });

    test('名前・顔・性格だけでは、1か月進めたお金は変わらない', () {
      final a = start();
      final id = a.workflow.engineers.first.id;
      final edited = a
          .renameEmployee(id, '山田 太郎')
          .setFace(id, 'rookie')
          .setPersonality(id, PublicDemoPersonality.sociable);
      expect(
        edited.closeMonthAsPlayed().state.cash,
        a.closeMonthAsPlayed().state.cash,
      );
    });
  });

  group('能力の配分', () {
    test('性格の初期配分は、どれも合計が決まった点になる', () {
      for (final p in PublicDemoPersonality.values) {
        expect(
          PublicDemoEditorBudget.isValid(p.preset),
          isTrue,
          reason: p.name,
        );
      }
    });

    test('合計が違う・範囲外・足りない配分は決められない', () {
      final a = start();
      final id = a.workflow.engineers.first.id;
      for (final bad in [
        spread([2, 2, 2, 2, 2, 2, 2, 2]),
        spread([1, 1, 1, 1, 1, 1, 1, 0]),
        spread([3, 0, 0, 1, 1, 1, 1, 1]),
        spread([-1, 2, 1, 1, 1, 1, 1, 1]),
      ]) {
        expect(identical(a.authorAbilities(id, bad), a), isTrue);
      }
      expect(
        identical(a.authorAbilities(id, {PublicDemoTrait.techDev: 2}), a),
        isTrue,
      );
    });

    test('決めた能力が元の能力になり、全部分かり、2回目は決められない', () {
      final a = start();
      final id = a.workflow.engineers.first.id;
      final points = PublicDemoPersonality.diligent.preset;
      final next = a.authorAbilities(id, points);
      expect(identical(next, a), isFalse);
      expect(next.hasAuthoredAbilities(id), isTrue);
      for (final t in PublicDemoEditorBudget.traits) {
        expect(
          next.traitsOf(id).bandOf(t),
          PublicDemoEditorBudget.bandOfPoints(points[t]!),
        );
        expect(next.traitKnowledgeOf(id).knowsClearly(t), isTrue);
      }
      // 健康・勤怠・素行は元のまま.
      for (final t in [
        PublicDemoTrait.health,
        PublicDemoTrait.attendance,
        PublicDemoTrait.conduct,
      ]) {
        expect(next.traitsOf(id).bandOf(t), a.traitsOf(id).bandOf(t));
      }
      expect(
        identical(
          next.authorAbilities(id, spread([1, 1, 1, 1, 1, 1, 1, 1])),
          next,
        ),
        isTrue,
      );
      final back = codec.decode(codec.encode(next))!;
      expect(codec.encode(back), codec.encode(next));
      expect(back.hasAuthoredAbilities(id), isTrue);
    });
  });

  group('セーブ', () {
    test('壊れたエディットは黙って捨てず読み込みを止める', () {
      for (final bad in <Object?>[
        'x',
        {'e': 1},
        {
          'e': {'face': 'nope'},
        },
        {
          'e': {'personality': 'nope'},
        },
        {
          'e': {'unknown': 1},
        },
        {
          'e': {
            'abilities': {'techDev': 'high'},
          },
        },
        {
          'e': {
            'abilities': {
              for (final t in PublicDemoEditorBudget.traits) t.name: 'high',
            },
          },
        },
        {
          'e': {
            'abilities': {'health': 'high'},
          },
        },
      ]) {
        expect(() => PublicDemoEditor.fromJson(bad), throwsFormatException);
      }
      expect(PublicDemoEditor.empty.toJson(), isEmpty);
    });

    test('これまでのセーブを読めて、再保存でバイト一致し、月を進められる', () {
      final dir = Directory('test/game/public_demo/fixtures');
      var checked = 0;
      for (final f in dir.listSync()) {
        if (f is! File || !f.path.endsWith('.json')) continue;
        final raw = f.readAsStringSync();
        if (!raw.contains('"aggregate"')) continue;
        final loaded = codec.decode(raw);
        expect(loaded, isNotNull, reason: f.path);
        expect(raw.contains('"editor"'), isFalse, reason: f.path);
        expect(codec.encode(loaded!), raw, reason: f.path);
        expect(loaded.editor.isEmpty, isTrue, reason: f.path);
        final next = loaded.closeMonthAsPlayed();
        expect(next.state.month, loaded.state.month + 1, reason: f.path);
        checked++;
      }
      expect(checked, greaterThanOrEqualTo(10));
    });
  });
}
