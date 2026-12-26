// ART-26（Owner決定 2026-12-26）: 生成応募者の顔を24枚に増やす。
//
// 追加の12枚（AI生成）は割り当て表
// docs/reports/SES_ART-26_Applicant_Faces_24_Plan.md の鍵の名前で
// assets/images/portraits/candidate_<鍵>.webp に置いた。性別・国籍の作業
// （PR #367）が同じ割り当てのコードを触っているため、割り当てへの組み込みは
// その後に行う。ここでは素材が表どおりに揃っていることだけを確かめる。
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// 割り当て表の24枚（性別 → 年齢の帯 → 顔の鍵）. 各枠4枚.
const Map<String, Map<String, List<String>>> _table = {
  'male': {
    'young': ['boaster', 'jobHopper', 'youngMaleJp', 'youngMaleSea'],
    'mid': ['rateSeeker', 'infraConvert', 'freelancer', 'midMaleSouthAsia'],
    'veteran': [
      'veteranLead',
      'veteranMaleJp',
      'veteranMaleJp2',
      'veteranMaleWest',
    ],
  },
  'female': {
    'young': ['rookie', 'certHunter', 'craftsman', 'youngFemaleEastAsia'],
    'mid': ['fixedHours', 'returner', 'mentor', 'midFemaleJp'],
    'veteran': [
      'veteranFemaleJp',
      'veteranFemaleJp2',
      'veteranFemaleJp3',
      'veteranFemaleSea',
    ],
  },
};

/// 外国籍の見た目の5枚.
const Set<String> _foreignLook = {
  'youngMaleSea',
  'midMaleSouthAsia',
  'veteranMaleWest',
  'youngFemaleEastAsia',
  'veteranFemaleSea',
};

File _fileFor(String key) =>
    File('assets/images/portraits/candidate_$key.webp');

void main() {
  final keys = [
    for (final ages in _table.values)
      for (final faces in ages.values) ...faces,
  ];

  test('割り当て表は24枚で重なりがなく、各「性別×年齢」に4枚ずつ', () {
    expect(keys, hasLength(24));
    expect(keys.toSet(), hasLength(24));
    for (final ages in _table.values) {
      expect(ages.keys, ['young', 'mid', 'veteran']);
      for (final faces in ages.values) {
        expect(faces, hasLength(4));
      }
    }
    expect(_foreignLook.every(keys.contains), isTrue);
  });

  test('24枚すべてが 192×192 の WebP で、1枚10KB以下', () async {
    for (final key in keys) {
      final file = _fileFor(key);
      expect(file.existsSync(), isTrue, reason: '${file.path} がない');
      final bytes = file.readAsBytesSync();
      expect(bytes.length, lessThanOrEqualTo(10 * 1024), reason: key);
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF', reason: key);
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WEBP', reason: key);
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 192, reason: key);
      expect(frame.image.height, 192, reason: key);
      frame.image.dispose();
      codec.dispose();
    }
  });
}
