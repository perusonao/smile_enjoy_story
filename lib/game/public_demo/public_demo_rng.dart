import 'dart:math';

import '../engine/rng.dart';

/// The independently-reproducible content streams Public Demo's future
/// gameplay (Phase 2/3 -- SES_DEVELOPMENT-PRIORITY_2026-09-02) will derive
/// from [PublicDemoState.runSeed] via [PublicDemoRng]. Phase 1 only defines
/// these identifiers; nothing in the current build calls [PublicDemoRng]
/// yet, since recruitment/project generation and interview UI stay on their
/// existing deterministic template selection (see
/// `PublicDemoRecruitmentCalculation._generateApplicants`'s own doc) until
/// those phases actually rewire it.
///
/// Each value is its own hash-salt namespace (see [PublicDemoRng]), so
/// drawing from one stream can never perturb another even when both are
/// requested for the same month and the same candidate/engineer id.
enum PublicDemoRngNamespace {
  recruitmentCandidate,
  recruitmentInterview,
  projectGeneration,
  projectInterview,

  /// 再設計 第1段階: a contract's unit price inside its price band
  /// ([PublicDemoPriceTierRate.draw]).
  contractPricing,

  /// 再設計 第2段階: contract terms and renewal outcomes
  /// ([PublicDemoContract]).
  contract,

  /// 再設計 第2段階: lead/team project proposals ([PublicDemoTeamProject]).
  teamProject,

  /// 再設計 第4段階: the month's random event and its outcomes
  /// ([PublicDemoRandomEvent]).
  randomEvent,

  /// 序盤の選択肢を絞る（2026-12-16）: 取引先の案件の単価と面談の合否.
  clientBook,

  /// 社員パラメータと配置転換（2026-12-16）: 社員パラメータ11種の値と、
  /// 健康・勤怠・素行の問題が起きるかどうか.
  employeeTraits,

  /// BP人材（2026-12-18）: 協力会社から紹介される候補と、その面談の合否.
  partnerStaff,

  /// 福利厚生パッケージ（2026-12-18）: 手厚いときに退職予兆が出るか.
  welfare,

  /// 単価交渉（2026-12-18）: 面談合格直後の交渉の結果.
  rateNegotiation,

  /// 撤退・契約終了・相談（2026-12-18）: 相談が出るか、即日退職が起きるか.
  contractTalks,

  /// トラブルイベント（2026-12-18）: 社員のトラブルが起きるか、どれが出るか.
  troubles,

  /// 育成とエピソード（2026-12-18）: 隠れステータス・社員の物語が起きるか、どれが出るか.
  nurture,

  /// 面白さ追加（2026-12-20）: 社員の私生活エピソードが起きるか、どれが出るか.
  lifeEvents,

  /// 面白さ追加（2026-12-20）: 客先担当者の異動・名前.
  clientContacts,

  /// 面白さ追加（2026-12-20）: 節目の演出（忘年会の本音）.
  milestones,
  salesTeam,

  /// 外国籍の仕組み（2026-12-20）: 在留期間・帰国の予兆.
  foreign,

  /// 業界ニュース（2026-12-20）: 月の始まりに出るニュースの並び（良い・悪い・種類）.
  industryNews,

  /// 自社開発（2026-12-21）: 開発の結果の乱数と、毎月の手応えの種.
  inHouse,

  /// 受託案件（2026-12-21）: オファーの有無・内容、月ごとの進みのぶれ、
  /// 納期交渉の成否.
  contractWork,

  /// 精算幅（2026-12-27）: 案件ごとの精算幅.
  settlementRange,

  /// 精算幅（2026-12-27）: 月ごと・現場ごとの稼働時間.
  workHours,

  /// 紹介手当（2026-12-27）: 紹介が来るか、だれが紹介するか.
  referral,

  /// 取引先の倒産: 兆しが始まるか、どの取引先か.
  clientBankruptcy,
}

/// Public Demo's adapter onto the main game's authoritative seeded-RNG
/// primitives (`lib/game/engine/rng.dart`) -- reused as-is, not
/// reimplemented (SEEDED-RNG-REUSE-1). This is intentionally the only place
/// Public Demo code should ever import `rng.dart`: every future generator
/// derives its `Random`/seed through here instead of calling
/// [seededRandom]/[weekSeed] directly, so the (namespace, identifier)
/// convention below stays uniform across recruitment, interviews, and
/// project generation.
///
/// A derived stream is a pure function of `(runSeed, month, namespace,
/// identifier)` -- nothing here holds or threads a live [Random] instance,
/// exactly like [seededRandom] itself: every stream can be recomputed on
/// demand, in any order, including after a save reload, purely from
/// [PublicDemoState.runSeed] and whichever month/id the caller already has.
class PublicDemoRng {
  const PublicDemoRng._();

  /// The deterministic seed for one `(namespace, identifier)` stream within
  /// [month], derived from the playthrough's [runSeed]. Reuses [weekSeed]'s
  /// own `(seed, week, salt)` hashing (`month` standing in for the main
  /// game's `week`) rather than a new derivation, so this inherits the same
  /// collision-avoidance guarantee `weekSeed` already gives every other
  /// `(seed, week, salt)` stream in the main engine.
  static int derivedSeed({
    required int runSeed,
    required int month,
    required PublicDemoRngNamespace namespace,
    required String identifier,
  }) => weekSeed(runSeed, month, '${namespace.name}:$identifier');

  /// A fresh [Random] for one `(namespace, identifier)` stream within
  /// [month]. Callers should build a new one per draw (or per short-lived
  /// sequence of draws) from the same inputs rather than caching it, the
  /// same way every [seededRandom] call site in the main engine does.
  static Random random({
    required int runSeed,
    required int month,
    required PublicDemoRngNamespace namespace,
    required String identifier,
  }) => Random(
    derivedSeed(
      runSeed: runSeed,
      month: month,
      namespace: namespace,
      identifier: identifier,
    ),
  );

  /// Deterministic seed for the narrow legacy-fixture interview fallback
  /// (`PublicDemoRecruitmentInterview` -- CORE-GAMEPLAY Phase 3). Deliberately
  /// NOT `runSeed`-derived: the hand-authored founding-pool fixtures
  /// (`app-01`, `app-02`, `free-template-*`) predate
  /// [PublicDemoSeededRecruitmentGenerator] and were never produced by
  /// `ApplicantGenerator` in the first place, so there is no `runSeed`-linked
  /// domain `Applicant` to recover for them -- only a stable, id-only seed
  /// so the interview engine still has consistent (if not "real") flavor
  /// data to draw from across reloads. This is the one other sanctioned use
  /// of `rng.dart`'s primitives outside [derivedSeed]/[random] above, kept
  /// here rather than duplicated in the interview adapter so every
  /// Public Demo file still reaches `rng.dart` through this one adapter.
  static int legacyFixtureSeed(String applicantId) =>
      stableHash('legacy-recruitment-interview:$applicantId');
}
