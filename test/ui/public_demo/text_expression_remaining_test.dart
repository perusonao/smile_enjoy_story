import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';

/// Issue #324 残り分（文言のみ）の回帰ガード.
void main() {
  group('費用チップの言い換え（項目12）', () {
    test('「なし」「行動1」は単体で読める形に言い換える', () {
      expect(publicDemoCostChipText('なし'), '行動・費用なし');
      expect(publicDemoCostChipText('行動1'), '行動1回使う');
      expect(publicDemoCostChipText('同席は行動1'), '同席は行動1回');
      expect(publicDemoCostChipText('10万円+行動1'), '10万円+行動1回');
    });

    test('すでに「回」が付いている・別の数字・金額は変えない', () {
      expect(publicDemoCostChipText('行動1回'), '行動1回');
      expect(publicDemoCostChipText('行動10'), '行動10');
      expect(publicDemoCostChipText('30万円'), '30万円');
    });
  });

  group('Public Demo の表示文言に残さない言い回し', () {
    final files = Directory('lib/ui/public_demo')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    final gameFiles = Directory('lib/game/public_demo')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    List<String> hits(List<File> fs, Pattern p) {
      final out = <String>[];
      for (final f in fs) {
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final t = lines[i].trimLeft();
          if (t.startsWith('//')) continue;
          if (lines[i].contains(p)) out.add('${f.path}:${i + 1}');
        }
      }
      return out;
    }

    test('ボタンの「キャンセル」は「やめる」に統一', () {
      expect(hits(files, "'キャンセル'"), isEmpty);
    });

    test('英字の「OK」を画面文言に使わない', () {
      expect(hits(files, RegExp(r'[ぁ-んァ-ヶ一-龥]OK')), isEmpty);
    });

    test('全角「＋」を画面文言に使わない（「+」に統一）', () {
      expect(hits(files, '＋'), isEmpty);
      expect(hits(gameFiles, '＋'), isEmpty);
    });

    test('不可理由に「今は決められない」「お金が足りない」を使わない', () {
      expect(hits(gameFiles, "'今は決められない'"), isEmpty);
      expect(hits(gameFiles, "'お金が足りない'"), isEmpty);
    });
  });
}
