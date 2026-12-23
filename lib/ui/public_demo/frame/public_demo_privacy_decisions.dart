import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_privacy_cert.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// Pマーク／ISMSの取得（Owner決定 2026-12-20）: 判断イベントと申請のシート.
///
/// 会社が少し育った頃（エンジニア3名以上、または7月以降）に「判断待ち」へ1回
/// 並ぶ。答えたあとは営業タブ・メニューの入口から、いつでも同じシートを開ける。
/// 選ぶ前に、費用・期間・効果を明記する。行動は申請では使わない（審査中の
/// 毎月に1回ずつ減る）.
class PublicDemoPrivacyDecisions {
  const PublicDemoPrivacyDecisions._();

  /// 福利厚生（36）の次.
  static const int importance = 37;

  static const String decisionId = 'privacy-cert';

  static const String _skip = PublicDemoStoryEvent.skipOptionId;

  static String _man(int yen) => publicDemoManYen(yen);

  /// 判断イベントを出す時期なら、判断待ちに並べる（答えるまで毎月並ぶ）.
  static PublicDemoPendingDecision? pending(PublicDemoAggregate aggregate) {
    if (!aggregate.privacyOfferOpen) return null;
    return decisionFor(aggregate);
  }

  /// 営業タブ・メニューの入口から開く判断.
  static PublicDemoPendingDecision decisionFor(PublicDemoAggregate aggregate) {
    final kind = nextKindOf(aggregate);
    return PublicDemoPendingDecision(
      id: decisionId,
      kind: PublicDemoDecisionKind.privacyCert,
      title: kind == PublicDemoCertKind.pmark
          ? 'Pマークを取りますか'
          : '${kind.label}を取りますか',
      detail: summaryOf(kind),
      costLabel: _man(kind.applyCost),
      importance: importance,
      buttonLabel: '費用と効果を見る',
    );
  }

  /// 次に申請できる（または検討する）認証. Pマーク取得済みなら ISMS.
  static PublicDemoCertKind nextKindOf(PublicDemoAggregate aggregate) =>
      aggregate.privacyCert.holdsIn(
        PublicDemoCertKind.pmark,
        aggregate.state.month,
      )
      ? PublicDemoCertKind.isms
      : PublicDemoCertKind.pmark;

  /// 「費用50万円・審査3か月・維持費年15万円」.
  static String summaryOf(PublicDemoCertKind kind) =>
      '費用${_man(kind.applyCost)}・審査${kind.reviewMonths}か月'
      '・維持費 年${_man(kind.annualCost)}';

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final kind = nextKindOf(aggregate);
    final blockers = aggregate.certApplyBlockers(kind);
    final effective = aggregate.certEffectiveMonthIfAppliedNow(kind);
    final isIsms = kind == PublicDemoCertKind.isms;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '${kind.label}を取るか',
      situation: isIsms
          ? '${kind.fullName}。Pマークの上位版。申請費用${_man(kind.applyCost)}は今月の締めで払い、'
                '審査は来月から${kind.reviewMonths}か月（そのあいだ毎月、行動が1回減る）。'
                '取得後は年${_man(kind.annualCost)}（Pマークの維持費は含む）'
          : '${kind.fullName}。申請費用${_man(kind.applyCost)}は今月の締めで払い、'
                '審査は来月から${kind.reviewMonths}か月（そのあいだ毎月、行動が1回減る）。'
                '取得後は年${_man(kind.annualCost)}',
      hiyoriOpinion: isIsms
          ? '費用は重いですが、直契約や上位の案件に入りやすくなります。会社の規模と相談です。'
          : '取らなくても会社は回ります。余裕がある月に、審査のあいだの行動を使えるか考えましょう。',
      salesOpinion:
          '${publicDemoMonthLabel(effective)}から効きます。'
          '取引先の信頼が上がり、情報漏洩の被害も減ります。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: '今のまま。あとから営業タブ・メニューで申請できる',
      ifNothingBad: false,
      options: [
        PublicDemoDecisionOption(
          id: 'apply:${kind.name}',
          label: '${kind.label}を申請する',
          cost: _man(kind.applyCost),
          payment: PublicDemoPaymentTiming.monthEnd,
          outcome:
              '審査${kind.reviewMonths}か月・${publicDemoMonthLabel(effective)}から効く',
          merit: kind.effectLabel,
          demerit: '審査中は毎月 行動−1。取得後は年${_man(kind.annualCost)}',
          ifDeclined: '',
          disabledReason: blockers.firstOrNull,
        ),
        PublicDemoDecisionOption(
          id: _skip,
          label: '今は取らない',
          cost: 'なし',
          outcome: 'あとから営業タブ・メニューで申請できる',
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
    if (optionId == _skip) {
      return PublicDemoDecisionResult(aggregate.declinePrivacyOffer());
    }
    if (!optionId.startsWith('apply:')) {
      return PublicDemoDecisionResult(aggregate);
    }
    final kind = PublicDemoCertKind.fromName(
      optionId.substring('apply:'.length),
    );
    if (kind == null) return PublicDemoDecisionResult(aggregate);
    final applied = aggregate.applyForCertification(kind);
    if (identical(applied, aggregate)) {
      return PublicDemoDecisionResult(aggregate);
    }
    final effective = aggregate.certEffectiveMonthIfAppliedNow(kind);
    return PublicDemoDecisionResult(
      applied,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: '${kind.label}を申請した',
        line:
            '申請費用${_man(kind.applyCost)}は今月の締めで払う。'
            '審査は来月から${kind.reviewMonths}か月（毎月 行動−1）',
        detail: '${publicDemoMonthLabel(effective)}から効く：${kind.effectLabel}',
      ),
    );
  }
}
