import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../../game/public_demo/public_demo_welfare.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// 福利厚生パッケージ3段階（Owner決定 2026-12-18）: 見直しの判断.
///
/// 2年目以降の4月と10月に「判断待ち」に並ぶ（急がない判断。行動は使わない）.
/// 段階を変えたら、その月はもう並ばない.
class PublicDemoWelfareDecisions {
  const PublicDemoWelfareDecisions._();

  /// オフィスの移転（35）の次.
  static const int importance = 36;

  static const String decisionId = 'welfare-review';

  static const String _skip = PublicDemoStoryEvent.skipOptionId;

  static String _man(int yen) => publicDemoManYen(yen);

  /// 見直せる月で、まだ今月変えていないとき、判断待ちに並べる.
  static PublicDemoPendingDecision? pending(PublicDemoAggregate aggregate) {
    if (!aggregate.canReviewWelfare) return null;
    if (PublicDemoWelfare.changedIn(
      aggregate.management,
      aggregate.state.month,
    )) {
      return null;
    }
    final current = aggregate.welfarePackage;
    return PublicDemoPendingDecision(
      id: decisionId,
      kind: PublicDemoDecisionKind.welfare,
      title: '福利厚生を見直せる月（今は${current.label}）',
      detail: '変えられるのは4月と10月だけ。上げると満足度が下がりにくく応募が増える（費用は全員分を毎月）',
      costLabel: 'なし',
      importance: importance,
      buttonLabel: '段階を選ぶ',
    );
  }

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final current = aggregate.welfarePackage;
    final headcount = aggregate.welfareHeadcount;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '福利厚生を見直すか',
      situation:
          '今は${current.label}（${current.contents}）。'
          '費用はエンジニア1人ごとに月末の締めで払う（今$headcount人）',
      hiyoriOpinion: '次に変えられるのは半年後です。下げると、しばらくみんな不満そうです。',
      salesOpinion: '手厚いと、応募の人が希望する給与も少し下がります。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: '今の${current.label}のまま半年続く',
      ifNothingBad: false,
      options: [
        for (final package in PublicDemoWelfarePackage.values)
          if (package != current)
            PublicDemoDecisionOption(
              id: 'welfare:${package.level}',
              label:
                  '${package.label}にする'
                  '${package.monthlyCostPerPerson == 0 ? '（追加0円）' : '（1人月${_man(package.monthlyCostPerPerson)}）'}',
              cost: package.monthlyCostPerPerson == 0
                  ? 'なし'
                  : '月${_man(aggregate.welfareMonthlyCostOf(package))}',
              payment: package.monthlyCostPerPerson > 0
                  ? PublicDemoPaymentTiming.monthEnd
                  : null,
              outcome: package.level < current.level
                  ? '${package.effectLabel}。満足度が一時的に下がる'
                  : package.effectLabel,
              ifDeclined: '',
              disabledReason: aggregate
                  .welfareChangeBlockers(package)
                  .firstOrNull,
            ),
        PublicDemoDecisionOption(
          id: _skip,
          label: '今のまま',
          cost: 'なし',
          outcome: current.monthlyCostPerPerson == 0
              ? '費用はかからない'
              : '月${_man(aggregate.welfareMonthlyCostOf(current))}のまま',
          ifDeclined: '',
          pass: true,
        ),
      ],
    );
  }

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    String optionId,
  ) {
    if (!optionId.startsWith('welfare:')) {
      return PublicDemoDecisionResult(aggregate);
    }
    final package = PublicDemoWelfarePackage.fromLevel(
      int.tryParse(optionId.substring('welfare:'.length)),
    );
    if (package == null) return PublicDemoDecisionResult(aggregate);
    final before = aggregate.welfarePackage;
    final changed = aggregate.changeWelfare(package);
    if (identical(changed, aggregate)) {
      return PublicDemoDecisionResult(aggregate);
    }
    final cost = changed.welfareMonthlyCostOf(package);
    return PublicDemoDecisionResult(
      changed,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: '福利厚生を${package.label}にした',
        line: package.level < before.level
            ? '費用は月${_man(cost)}。しばらく満足度が下がる'
            : '費用は月${_man(cost)}（今月の締めから）',
        detail: package.effectLabel,
      ),
    );
  }
}
