import 'public_demo_founding_loan.dart';
import 'public_demo_satisfaction.dart';
import 'public_demo_state.dart';
import 'public_demo_management_state.dart';
import 'public_demo_workflow_state.dart';

/// 再設計 第3段階「見た目と物語」: 山場5件.
///
/// The year's five peaks (資料 §2): 5月 the founding loan, 6月 the first
/// hire, 10月 the team project, 1月 the poaching offer (or, with no hire
/// yet, the founder's choice between going independent and leading), and
/// 3月 the year end. Each is announced by ひより at the start of its month
/// and taken through a 山場カード and a 判断シート.
///
/// 5月・6月・10月 use the stage 1/2 commands as they are (融資,
/// 採用面接, チーム案件の提案). 1月・3月 add only what the player explicitly
/// chooses ([PublicDemoStoryOption]): leaving an event alone changes
/// nothing, so the stage 1/2 seeded numbers (where no bot chooses) stay
/// exactly as they were.
enum PublicDemoStoryEventKind {
  foundingLoan(month: PublicDemoFoundingLoan.offerMonth, title: '創業融資の面談'),
  firstHire(month: 6, title: 'はじめての採用面接'),
  teamProject(month: 10, title: '1次のチーム案件の公募'),
  poaching(month: 13, title: '他社からの引き抜き'),
  founderBranch(month: 13, title: '創業メンバーの岐路'),
  yearEnd(month: 15, title: '決算と来期の方針');

  const PublicDemoStoryEventKind({required this.month, required this.title});

  final int month;
  final String title;

  String get key => name;
}

/// An option of a 1月/3月 event and what choosing it does.
class PublicDemoStoryOption {
  const PublicDemoStoryOption({
    required this.id,
    required this.label,
    this.usesTurn = false,
    this.satisfactionDelta = 0,
    required this.result,
  });

  final String id;
  final String label;

  /// Spends one 手番 (the 1on1-type options).
  final bool usesTurn;

  /// Added to the target's satisfaction.
  final int satisfactionDelta;

  /// The line recorded in 最近の出来事 / the year-end card.
  final String result;
}

class PublicDemoStoryEvent {
  const PublicDemoStoryEvent._();

  static const String founderId = 'eng-01';

  /// Recorded when the player passes on a peak that has no option of its
  /// own here (5月・6月・10月).
  static const String skipOptionId = 'skip';

  /// The 1月 peak is a poaching offer when the company has hired someone
  /// who is working; otherwise it is the founder's branch.
  static PublicDemoStoryEventKind januaryKindFor({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) => poachingTargetFor(state: state, workflow: workflow) == null
      ? PublicDemoStoryEventKind.founderBranch
      : PublicDemoStoryEventKind.poaching;

  /// The event that peaks in [month] (null for the other months).
  static PublicDemoStoryEventKind? kindFor({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) => switch (state.month) {
    5 => PublicDemoStoryEventKind.foundingLoan,
    6 => PublicDemoStoryEventKind.firstHire,
    10 => PublicDemoStoryEventKind.teamProject,
    13 => januaryKindFor(state: state, workflow: workflow),
    15 => PublicDemoStoryEventKind.yearEnd,
    _ => null,
  };

  /// The hired engineer a competitor approaches: the working hire with the
  /// highest satisfaction risk (lowest satisfaction), ties by roster order.
  static String? poachingTargetFor({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) {
    final billing = workflow.assignedEngineerIds(month: state.month);
    final satisfaction = PublicDemoSatisfaction.byEngineerId(
      state: state,
      workflow: workflow,
    );
    String? target;
    var lowest = 1 << 30;
    for (final engineer in workflow.engineers) {
      if (PublicDemoSatisfaction.isFounder(engineer.id) ||
          !billing.contains(engineer.id)) {
        continue;
      }
      final value = satisfaction[engineer.id] ?? 50;
      if (value < lowest) {
        lowest = value;
        target = engineer.id;
      }
    }
    return target;
  }

  /// Whose story the 1月 event is.
  static String? targetFor({
    required PublicDemoStoryEventKind kind,
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) => switch (kind) {
    PublicDemoStoryEventKind.poaching => poachingTargetFor(
      state: state,
      workflow: workflow,
    ),
    PublicDemoStoryEventKind.founderBranch =>
      workflow.engineers.any((e) => e.id == founderId) ? founderId : null,
    _ => null,
  };

  static const poachingOptions = [
    PublicDemoStoryOption(
      id: 'talk',
      label: '1on1で本音を聞く',
      usesTurn: true,
      satisfactionDelta: 12,
      result: '1on1で本音を聞き、引き留めた',
    ),
    PublicDemoStoryOption(
      id: 'promise',
      label: '来期の昇給を約束する',
      satisfactionDelta: 8,
      result: '来期の昇給を約束した（来期の人件費が3万円/月増える）',
    ),
    PublicDemoStoryOption(
      id: 'leave',
      label: '本人に任せる',
      result: '本人の判断に任せた',
    ),
  ];

  static const founderOptions = [
    PublicDemoStoryOption(
      id: 'lead',
      label: 'リーダーに任命する',
      usesTurn: true,
      satisfactionDelta: 10,
      result: 'リーダーに任命した。来期はメンバーを率いる',
    ),
    PublicDemoStoryOption(
      id: 'support',
      label: '独立を応援する（年度末まで残る）',
      satisfactionDelta: 5,
      result: '独立を応援すると伝えた。年度末までは残る',
    ),
    PublicDemoStoryOption(
      id: 'hold',
      label: '返事を保留する',
      result: '返事を保留した',
    ),
  ];

  static const yearEndOptions = [
    PublicDemoStoryOption(
      id: 'attack',
      label: '攻める：採用を増やして上を狙う',
      result: '来期は採用を増やして上の単価帯を狙う',
    ),
    PublicDemoStoryOption(
      id: 'solidify',
      label: '固める：今の取引先と社員を守る',
      result: '来期は今の取引先と社員を守る',
    ),
    PublicDemoStoryOption(
      id: 'grow',
      label: '育てる：研修と1on1で社員を伸ばす',
      result: '来期は研修と1on1で社員を育てる',
    ),
  ];

  static List<PublicDemoStoryOption> optionsFor(PublicDemoStoryEventKind kind) =>
      switch (kind) {
        PublicDemoStoryEventKind.poaching => poachingOptions,
        PublicDemoStoryEventKind.founderBranch => founderOptions,
        PublicDemoStoryEventKind.yearEnd => yearEndOptions,
        _ => const [],
      };

  static PublicDemoStoryOption? optionFor(
    PublicDemoStoryEventKind kind,
    String optionId,
  ) => optionsFor(kind).where((o) => o.id == optionId).firstOrNull;

  /// Team project kind of the October peak.
  static const PublicDemoTeamProjectKind octoberTeamKind =
      PublicDemoTeamProjectKind.team;
}
