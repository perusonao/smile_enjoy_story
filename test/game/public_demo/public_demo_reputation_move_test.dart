// 評判が動いた理由の内訳（2026-12-22）: 月末の1行を前後の値と理由ごとに読める.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_reputation.dart';

void main() {
  test('評判の動きの1行を、前後の値と理由ごとの増減に分けられる', () {
    final move = PublicDemoReputation.parseMove(
      '会社の評判 52→40（退職1人 −10／満足度の低い社員1人 −2）',
    )!;
    expect(move.from, 52);
    expect(move.to, 40);
    expect(move.delta, -12);
    expect(move.reasons, ['退職1人 −10', '満足度の低い社員1人 −2']);
    expect(move.oneLine, '評判 52→40：退職1人 −10／満足度の低い社員1人 −2');
  });

  test('読めない形は null', () {
    expect(PublicDemoReputation.parseMove('会社の評判が下がった'), isNull);
  });

  test('増減は符号つきで表す', () {
    expect(PublicDemoReputation.signedText(2), '+2');
    expect(PublicDemoReputation.signedText(-8), '−8');
  });
}
