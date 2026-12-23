import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_client_contacts.dart';
import '../../../game/public_demo/public_demo_client_persona.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// 客先担当者との関係（Owner決定 2026-12-20）: 接待の判断待ち＋判断シート.
/// いつでもできる任意の判断（月を進めるのを止めない）.
class PublicDemoContactDecisions {
  const PublicDemoContactDecisions._();

  /// 判断待ちのいちばん後ろ.
  static const int contactImportance = 70;

  static const String _idPrefix = 'contact-';
  static const String _entertain = 'entertain';
  static const String _skip = 'skip';

  static String _clientName(PublicDemoAggregate aggregate, String clientId) =>
      aggregate.clientBook.trust.containsKey(clientId)
      ? (PublicDemoClientPersona.forClientId(clientId)?.role ?? clientId)
      : clientId;

  static List<PublicDemoPendingDecision> pending(
    PublicDemoAggregate aggregate,
  ) {
    final clientId = aggregate.entertainCandidate;
    if (clientId == null || aggregate.entertainBlockReason(clientId) != null) {
      return const [];
    }
    final name = aggregate.contactNameOf(clientId);
    final tier = aggregate.contactTierOf(clientId);
    return [
      PublicDemoPendingDecision(
        id: '$_idPrefix$clientId',
        kind: PublicDemoDecisionKind.contact,
        title: '$nameさん（客先担当）を接待する',
        detail: '担当者との関係：${tier.label}。深まると面談と単価交渉が通りやすい',
        costLabel: '行動1・${publicDemoManYen(aggregate.entertainCost)}',
        importance: contactImportance,
        personId: clientId,
        buttonLabel: '接待を決める',
      ),
    ];
  }

  static String _clientIdOf(PublicDemoPendingDecision decision) =>
      decision.id.substring(_idPrefix.length);

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final clientId = _clientIdOf(decision);
    final name = aggregate.contactNameOf(clientId);
    final tier = aggregate.contactTierOf(clientId);
    final relation = aggregate.contactRelationOf(clientId);
    final next = PublicDemoContactTier.of(
      relation + aggregate.entertainGainNow,
    );
    final role = _clientName(aggregate, clientId);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameさんを接待するか',
      situation:
          '$name（$role）との関係は「${tier.label}」（$relation/100）。'
          '関係が深いほど、この取引先の案件の面談に通りやすく、単価交渉も通りやすい。'
          '担当者が異動すると、関係はまた0から',
      hiyoriOpinion: '人と人のつながりは、数字には出ないけれど効きます。行動に余裕があるときに。',
      salesOpinion: '',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: '今のまま。関係は変わらない',
      ifNothingBad: false,
      options: [
        PublicDemoDecisionOption(
          id: _entertain,
          label: '接待する',
          cost: '行動1・${publicDemoManYen(aggregate.entertainCost)}',
          payment: PublicDemoPaymentTiming.monthEnd,
          outcome:
              '担当者との関係+${aggregate.entertainGainNow}'
              '${next == tier ? '' : '（${tier.label}→${next.label}）'}'
              '。面談の合格見込み+${next.proposalBonus}・単価交渉+${next.negotiationBonus}',
          ifDeclined: '',
          disabledReason: aggregate.entertainBlockReason(clientId),
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '今月はしない',
          cost: 'なし',
          outcome: '費用はかからない',
          ifDeclined: '',
          pass: true,
        ),
      ],
    );
  }

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
    String optionId,
  ) => PublicDemoDecisionResult(
    optionId == _entertain
        ? aggregate.entertainContact(_clientIdOf(decision))
        : aggregate,
  );
}
