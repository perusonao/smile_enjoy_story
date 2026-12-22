import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_judgement.dart';

/// 同席判断（Owner決定 2026-12-21）: 担当のタイプと案件の厳しさで、同席した方が
/// いい場面と本人だけの方が伸びる場面が分かれる。同席は必ず有利にならない.
///
/// 勧め（2026-12-22 再テストプレイ）は、判定と同じ合格率の差（傾き）から決め、
/// 勧めた理由1行はその内訳から選ぶ.
void main() {
  PublicDemoAttendAdvice advice(
    int tilt, {
    PublicDemoInterviewerType type = PublicDemoInterviewerType.standard,
    PublicDemoInterviewStrictness strictness =
        PublicDemoInterviewStrictness.normal,
    bool prefersAlone = false,
    int weakCount = 0,
    int formatAloneAdjust = 0,
  }) => PublicDemoAttendAdvice.build(
    type: type,
    strictness: strictness,
    prefersAlone: prefersAlone,
    tilt: tilt,
    weakCount: weakCount,
    formatAloneAdjust: formatAloneAdjust,
  );

  test('取引先ごとに担当のタイプが決まっている', () {
    expect(
      PublicDemoInterviewerType.forClient('client-axis-soft'),
      PublicDemoInterviewerType.handsOn,
    );
    expect(
      PublicDemoInterviewerType.forClient('client-nova-infra'),
      PublicDemoInterviewerType.structure,
    );
    expect(
      PublicDemoInterviewerType.forClient('unknown'),
      PublicDemoInterviewerType.standard,
    );
  });

  test('案件の厳しさは上位面談の合格率から決まる', () {
    expect(
      PublicDemoInterviewStrictness.of(95),
      PublicDemoInterviewStrictness.easy,
    );
    expect(
      PublicDemoInterviewStrictness.of(75),
      PublicDemoInterviewStrictness.normal,
    );
    expect(
      PublicDemoInterviewStrictness.of(40),
      PublicDemoInterviewStrictness.strict,
    );
  });

  test('勧めは傾きの境（±3）で決まる', () {
    expect(advice(3).fit, PublicDemoAttendFit.attend);
    expect(advice(2).fit, PublicDemoAttendFit.either);
    expect(advice(-2).fit, PublicDemoAttendFit.either);
    expect(advice(-3).fit, PublicDemoAttendFit.alone);
  });

  test('本人だけを勧める理由は本人だけが有利な内訳、同席を勧める理由は同席が有利な内訳', () {
    // 本人重視型（-5）＋易しい案件（-3）＝-8: 一番効いた「相手のタイプ」が理由.
    final alone = advice(
      -8,
      type: PublicDemoInterviewerType.handsOn,
      strictness: PublicDemoInterviewStrictness.easy,
    );
    expect(alone.fit, PublicDemoAttendFit.alone);
    expect(alone.reason, contains('本人重視型'));
    expect(alone.headline, startsWith('本人だけ向き：'));
    // 体制重視型（+4）＋詰まる質問2問×8（+16）＝+20: 詰まる質問が理由.
    final attend = advice(
      20,
      type: PublicDemoInterviewerType.structure,
      strictness: PublicDemoInterviewStrictness.strict,
      weakCount: 2,
    );
    expect(attend.fit, PublicDemoAttendFit.attend);
    expect(attend.reason, contains('詰まる質問が2問'));
    expect(attend.headline, startsWith('同席向き：'));
    // どちらでもなら、理由は出さず差が小さいと言う.
    final either = advice(0);
    expect(either.reason, isNull);
    expect(either.headline, contains('大きな差はない'));
  });

  test('本人重視型でも、詰まる質問が多くて同席が有利なら同席向きと言い、補足の一般論は使わない', () {
    // 本人重視型（-5）＋詰まる質問3問×8（+24）＝+19.
    final a = advice(
      19,
      type: PublicDemoInterviewerType.handsOn,
      strictness: PublicDemoInterviewStrictness.strict,
      weakCount: 3,
    );
    expect(a.fit, PublicDemoAttendFit.attend);
    expect(a.reason, contains('詰まる質問が3問'));
    expect(a.reason, isNot(contains('補足を歓迎')));
  });

  test('理由は有利・不利の両方が材料として出る', () {
    final a = advice(
      -2,
      type: PublicDemoInterviewerType.talker,
      strictness: PublicDemoInterviewStrictness.strict,
      prefersAlone: true,
    );
    expect(a.attendFactors.any((f) => f.good), isTrue);
    expect(a.attendFactors.any((f) => !f.good), isTrue);
    expect(a.contextLine, contains('話好き型'));
    expect(a.contextLine, contains('厳しい案件'));
  });

  test('本人向きの人の差（8%）は、面談の計算の定数と一致する', () {
    expect(
      PublicDemoAttendAdvice.preferAloneGap,
      PublicDemoInterviewPlan.preferAloneAttendPenalty +
          PublicDemoInterviewPlan.preferAloneBonus,
    );
  });
}
