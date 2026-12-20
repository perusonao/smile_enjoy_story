import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/domain.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_engineer_runtime.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_foreign.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_position.dart';

/// 外国籍の仕組み（2026-12-20）: 案件の日本語の要否・面談の不利・理由1行・
/// 英語の有利.
void main() {
  PublicDemoEngineerRuntime runtimeWith({
    int? japanese,
    int english = 3,
    String nationality = 'ベトナム',
  }) => publicDemoInitialEngineerRuntimes.first.copyWith(
    language: japanese == null
        ? null
        : PublicDemoLanguageProfile(
            nationality: nationality,
            japaneseLevel: japanese,
            englishLevel: english,
          ),
  );

  PublicDemoOfferFit fit(
    PublicDemoEngineerRuntime runtime, {
    required int required,
    bool global = false,
  }) => PublicDemoClientBook.fitFor(
    runtime: runtime,
    humanity: 60,
    clientId: PublicDemoClientBook.firstClientId,
    kind: PublicDemoOfferKind.firstEasy,
    trust: PublicDemoClientTrust.firstDeal,
    requiredJapaneseLevel: required,
    globalProject: global,
  );

  group('案件の日本語の要否', () {
    int need(
      Industry industry,
      RemotePolicy remote,
      WorkCategory category, [
      PublicDemoPosition? position,
    ]) => PublicDemoForeign.requiredJapaneseLevel(
      industry: industry,
      remotePolicy: remote,
      workCategory: category,
      position: position,
    );

    test('客先常駐・官公庁・金融は高く、開発中心・リモートは低い', () {
      final strict = need(
        Industry.finance,
        RemotePolicy.onsite,
        WorkCategory.maintenance,
      );
      final loose = need(
        Industry.other,
        RemotePolicy.remote,
        WorkCategory.development,
      );
      expect(strict, 5);
      expect(loose, 1);
      expect(
        need(Industry.publicSector, RemotePolicy.hybrid, WorkCategory.support),
        4,
      );
      expect(
        need(Industry.manufacturing, RemotePolicy.onsite, WorkCategory.support),
        greaterThan(
          need(
            Industry.manufacturing,
            RemotePolicy.remote,
            WorkCategory.development,
          ),
        ),
      );
    });

    test('格が上の案件ほど日本語が要る（日本語が上がると高単価に出せる）', () {
      final pg = need(
        Industry.telecom,
        RemotePolicy.hybrid,
        WorkCategory.maintenance,
        PublicDemoPosition.pg,
      );
      final sl = need(
        Industry.telecom,
        RemotePolicy.hybrid,
        WorkCategory.maintenance,
        PublicDemoPosition.sl,
      );
      expect(sl, pg + 1);
    });
  });

  group('面談の見込みと理由', () {
    test('日本語が足りないと見込みが下がり、理由が1行で出る', () {
      final native = fit(runtimeWith(), required: 4);
      final n3 = fit(runtimeWith(japanese: 3), required: 4);
      final n5 = fit(runtimeWith(japanese: 1), required: 4);
      expect(n3.chance, lessThan(native.chance));
      expect(n5.chance, lessThan(n3.chance));
      expect(n3.japaneseShort, 1);
      expect(n3.hurt, contains(PublicDemoInterviewKeyFactor.japaneseShort));
      expect(n5.hurt.first, PublicDemoInterviewKeyFactor.japaneseShort);
      expect(n5.failureReason, contains('日本語N5'));
      expect(n5.failureReason, contains('N2'));
      expect(n5.keyFactorLine(passed: false), contains('日本語N5'));
    });

    test('日本語が届いていれば不利にならない。日本人（記録なし）も関係ない', () {
      final base = fit(runtimeWith(), required: 5);
      final ok = fit(runtimeWith(japanese: 4), required: 3);
      final exact = fit(runtimeWith(japanese: 3), required: 3);
      expect(ok.japaneseShort, 0);
      expect(exact.japaneseShort, 0);
      expect(exact.chance, base.chance);
      expect(base.japaneseConditionLine, isNull);
      expect(exact.japaneseConditionLine, '日本語N3（求めるN3）');
    });

    test('国籍だけでは不利にならない: 国籍が違っても日本語が同じなら同じ見込み', () {
      final a = fit(runtimeWith(japanese: 3, nationality: 'ベトナム'), required: 4);
      final b = fit(runtimeWith(japanese: 3, nationality: 'ブラジル'), required: 4);
      expect(a.chance, b.chance);
    });

    test('日本語が上がると、同じ案件に出せる（見込みが戻る）', () {
      final before = fit(runtimeWith(japanese: 2), required: 4).chance;
      final after = fit(runtimeWith(japanese: 4), required: 4).chance;
      expect(after, greaterThan(before));
    });
  });

  group('英語（外資系・グローバル案件）', () {
    test('英語が使える人は有利。日本人でも外国籍でも同じ', () {
      final low = fit(runtimeWith(english: 2), required: 3, global: true);
      final nativeHigh = publicDemoInitialEngineerRuntimes.first.copyWith(
        language: const PublicDemoLanguageProfile(
          nationality: '日本',
          japaneseLevel: 5,
          englishLevel: 5,
        ),
      );
      final foreignHigh = runtimeWith(japanese: 5, english: 5);
      final a = fit(nativeHigh, required: 3, global: true);
      final b = fit(foreignHigh, required: 3, global: true);
      expect(a.chance, greaterThan(low.chance));
      expect(a.chance, b.chance);
      expect(a.helped, contains(PublicDemoInterviewKeyFactor.englishGlobal));
      expect(a.keyFactorLine(passed: true), contains('英語Lv.5'));
    });

    test('グローバルでない案件では英語は効かない', () {
      final plain = fit(runtimeWith(english: 5), required: 3);
      final low = fit(runtimeWith(english: 1), required: 3);
      expect(plain.chance, low.chance);
    });

    test('英語で話せる人は、グローバル案件の日本語の水準が1段階下がる', () {
      final without = fit(runtimeWith(japanese: 3, english: 2), required: 4);
      final withoutGlobal = fit(
        runtimeWith(japanese: 3, english: 2),
        required: 4,
        global: true,
      );
      final withEnglish = fit(
        runtimeWith(japanese: 3, english: 4),
        required: 4,
        global: true,
      );
      expect(without.japaneseShort, 1);
      expect(withoutGlobal.japaneseShort, 1);
      expect(withEnglish.japaneseShort, 0);
    });
  });

  test('グローバル案件は案件の id から決まり、毎回同じ', () {
    final ids = [for (var m = 5; m < 16; m++) 'project-$m-11'];
    final first = [
      for (final id in ids)
        PublicDemoForeign.isGlobalProject(
          projectId: id,
          industry: Industry.other,
        ),
    ];
    final second = [
      for (final id in ids)
        PublicDemoForeign.isGlobalProject(
          projectId: id,
          industry: Industry.other,
        ),
    ];
    expect(first, second);
    var count = 0;
    for (var i = 0; i < 1000; i++) {
      if (PublicDemoForeign.isGlobalProject(
        projectId: 'project-5-$i',
        industry: Industry.other,
      )) {
        count++;
      }
    }
    expect(count, inInclusiveRange(250, 350));
  });
}
