import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_judgement.dart';

/// 同席判断（Owner決定 2026-12-21）: 担当のタイプと案件の厳しさで、同席した方が
/// いい場面と本人だけの方が伸びる場面が分かれる。同席は必ず有利にならない.
void main() {
  PublicDemoAttendFit fitOf(
    PublicDemoInterviewerType type,
    PublicDemoInterviewStrictness strictness, {
    bool prefersAlone = false,
  }) => PublicDemoAttendAdvice.build(
    type: type,
    strictness: strictness,
    prefersAlone: prefersAlone,
  ).fit;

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

  test('同席が有利な場面と、本人だけが有利な場面の両方がある', () {
    final fits = {
      for (final t in PublicDemoInterviewerType.values)
        for (final s in PublicDemoInterviewStrictness.values)
          for (final alone in [false, true]) fitOf(t, s, prefersAlone: alone),
    };
    expect(fits, containsAll(PublicDemoAttendFit.values));
    expect(
      fitOf(
        PublicDemoInterviewerType.structure,
        PublicDemoInterviewStrictness.strict,
      ),
      PublicDemoAttendFit.attend,
    );
    expect(
      fitOf(
        PublicDemoInterviewerType.handsOn,
        PublicDemoInterviewStrictness.easy,
      ),
      PublicDemoAttendFit.alone,
    );
  });

  test('理由は有利・不利の両方が材料として出る', () {
    final advice = PublicDemoAttendAdvice.build(
      type: PublicDemoInterviewerType.talker,
      strictness: PublicDemoInterviewStrictness.strict,
      prefersAlone: true,
    );
    expect(advice.attendFactors.any((f) => f.good), isTrue);
    expect(advice.attendFactors.any((f) => !f.good), isTrue);
    expect(advice.contextLine, contains('話好き型'));
    expect(advice.contextLine, contains('厳しい案件'));
  });

  test('本人重視型には、厳しい案件でも同席・補足を勧める助言を出さない（2026-12-22）', () {
    for (final strictness in PublicDemoInterviewStrictness.values) {
      final advice = PublicDemoAttendAdvice.build(
        type: PublicDemoInterviewerType.handsOn,
        strictness: strictness,
        prefersAlone: false,
      );
      expect(advice.contextLine, contains('本人重視型'));
      // 同席の材料に「補足で支えられる」という有利な理由は出ない.
      expect(
        advice.attendFactors.where((f) => f.good && f.text.contains('補足')),
        isEmpty,
      );
      if (advice.fit != PublicDemoAttendFit.alone) {
        expect(advice.headline, contains('補足は嫌がります'));
      }
      expect(advice.headline, isNot(contains('補足で支えられる')));
    }
  });
}
