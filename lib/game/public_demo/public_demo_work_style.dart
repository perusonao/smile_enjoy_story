import '../../domain/domain.dart' show RemotePolicy, WorkStyle;
import 'public_demo_client_book.dart';
import 'public_demo_project_generator.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_recruitment_candidate_generator.dart';
import 'public_demo_rng.dart';

/// 市場の常駐化（Owner承認 2026-12-24）: 案件の勤務形態4段階と、社員の勤務
/// 形態の希望.
///
/// 調査では常駐案件の増加を82.1%が実感し、フルリモート案件は営業担当者112名
/// 全員が減ったと回答した。完全常駐は単価が高いが希望の合う人が少なく、合わない
/// 人は満足度が下がる。フルリモートは単価が低いが、誰にも不満が出ず、応募が
/// 集まりやすい.
///
/// 勤務形態も希望も (runSeed, id) から決まり、セーブには増えない.
///
/// 生成比率（Owner承認 2026-12-28）: 根拠はフリーランスボード掲載632,244件の
/// うち一部リモートが47.9%であること。ここでの一部リモートは週3出社と
/// ハイブリッドの合計（48%）で、内訳は従来の25:20を保って27:21。残り52%は
/// 掲載データに配分の根拠がないため、従来の完全常駐:フルリモート=45:10を
/// 保って43:9（いずれも整数に丸めた）。
enum PublicDemoWorkStyle {
  onsite('完全常駐', 43),
  weeklyThree('週3出社', 27),
  hybrid('ハイブリッド', 21),
  remote('フルリモート', 9);

  const PublicDemoWorkStyle(this.label, this.weight);

  final String label;

  /// 案件の生成比率（%）.
  final int weight;

  /// 単価の増減（円/月）。募集ポジションの帯の中で動かす.
  static const int rateStep = 50000;

  int get rateAdjustment => switch (this) {
    onsite => rateStep,
    remote => -rateStep,
    weeklyThree || hybrid => 0,
  };

  RemotePolicy get policy => switch (this) {
    onsite => RemotePolicy.onsite,
    weeklyThree => RemotePolicy.weeklyThree,
    hybrid => RemotePolicy.hybrid,
    remote => RemotePolicy.remote,
  };

  static PublicDemoWorkStyle of(RemotePolicy policy) => switch (policy) {
    RemotePolicy.onsite => onsite,
    RemotePolicy.weeklyThree => weeklyThree,
    RemotePolicy.hybrid => hybrid,
    RemotePolicy.remote => remote,
  };

  /// 案件 [projectId] の勤務形態の抽選.
  static PublicDemoWorkStyle draw({
    required int runSeed,
    required String projectId,
  }) {
    // 取引先の帳簿の案件は、月が違っても同じ案件なら同じ勤務形態（テストプレイ
    // 2026-12-24 夜）.
    final offer = PublicDemoClientBook.parseId(projectId);
    final key = offer == null
        ? projectId
        : 'book:${offer.clientId}:${offer.kind.name}';
    var roll = PublicDemoRng.random(
      runSeed: runSeed,
      month: 0,
      namespace: PublicDemoRngNamespace.clientBook,
      identifier: 'work-style:$key',
    ).nextInt(100);
    for (final style in values) {
      if (roll < style.weight) return style;
      roll -= style.weight;
    }
    return onsite;
  }

  /// 案件 [projectId] の勤務形態（作れない id なら null）.
  static PublicDemoWorkStyle? ofProject({
    required int runSeed,
    required String projectId,
  }) {
    final candidate = PublicDemoSeededProjectGenerator.regenerate(
      runSeed: runSeed,
      projectId: projectId,
    );
    return candidate == null ? null : of(candidate.project.remotePolicy);
  }
}

/// 希望と勤務形態の合い方.
enum PublicDemoWorkFit {
  ok(satisfactionDelta: 0, interviewPenalty: 0),
  mild(satisfactionDelta: -2, interviewPenalty: 5),
  bad(satisfactionDelta: -4, interviewPenalty: 10);

  const PublicDemoWorkFit({
    required this.satisfactionDelta,
    required this.interviewPenalty,
  });

  /// 参画中、毎月の満足度の増減.
  final int satisfactionDelta;

  /// 本人の気が進まないぶんの、面談の見込みの減点（%）.
  final int interviewPenalty;
}

/// 社員・応募者の勤務形態の希望.
enum PublicDemoWorkPreference {
  remoteWish('リモート希望'),
  officeOk('出社可（週3まで）'),
  any('こだわりなし');

  const PublicDemoWorkPreference(this.label);

  final String label;

  PublicDemoWorkFit fitFor(PublicDemoWorkStyle style) => switch (this) {
    remoteWish => switch (style) {
      PublicDemoWorkStyle.onsite => PublicDemoWorkFit.bad,
      PublicDemoWorkStyle.weeklyThree => PublicDemoWorkFit.mild,
      PublicDemoWorkStyle.hybrid ||
      PublicDemoWorkStyle.remote => PublicDemoWorkFit.ok,
    },
    officeOk =>
      style == PublicDemoWorkStyle.onsite
          ? PublicDemoWorkFit.mild
          : PublicDemoWorkFit.ok,
    any => PublicDemoWorkFit.ok,
  };

  /// 提案・オファーの画面の1行: 「希望：リモート希望 → ✕ 合わない（満足度 毎月−4）」.
  String matchLine(PublicDemoWorkStyle style) {
    final fit = fitFor(style);
    final verdict = switch (fit) {
      PublicDemoWorkFit.ok => '○ 合う',
      PublicDemoWorkFit.mild => '△ 少し合わない（満足度 毎月−${-fit.satisfactionDelta}）',
      PublicDemoWorkFit.bad => '✕ 合わない（満足度 毎月−${-fit.satisfactionDelta}）',
    };
    return '希望：$label → $verdict';
  }

  /// 社員・応募者 [personId] の希望。創業メンバーは固定、生成された人は本人の
  /// 応募書類の希望（面接の受け答えと同じ）、それ以外は (runSeed, id) の抽選.
  ///
  /// [stored] はその人の応募書類。以前の規則で作られた人を、同じ人のまま
  /// 扱うために使う.
  static PublicDemoWorkPreference of({
    required int runSeed,
    required String personId,
    PublicDemoApplicant? stored,
  }) {
    switch (personId) {
      case 'eng-01':
        return any;
      case 'eng-02':
        return officeOk;
    }
    // 特徴のある候補者: 本人の言葉（スキルシート・面接メモ）に合わせる.
    if (personId.startsWith('archetype-')) {
      if (personId.contains('fixedHours') || personId.contains('jobHopper')) {
        return remoteWish;
      }
      if (personId.contains('veteranLead')) return officeOk;
    }
    final applicant =
        PublicDemoSeededRecruitmentGenerator.regenerateDomainApplicant(
          runSeed: runSeed,
          applicantId: personId,
          legacyAgeCappedExperience:
              stored != null &&
              PublicDemoSeededRecruitmentGenerator.usesLegacyAgeCap(
                runSeed: runSeed,
                stored: stored,
              ),
        );
    if (applicant != null) {
      return switch (applicant.desiredWorkStyle) {
        WorkStyle.fullRemote => remoteWish,
        WorkStyle.hybrid => officeOk,
        WorkStyle.onsite => any,
      };
    }
    final roll = PublicDemoRng.random(
      runSeed: runSeed,
      month: 0,
      namespace: PublicDemoRngNamespace.clientBook,
      identifier: 'work-preference:$personId',
    ).nextInt(100);
    return roll < 25 ? remoteWish : (roll < 70 ? officeOk : any);
  }
}
