import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_settlement.dart';
import '../../../game/public_demo/public_demo_contract_talks.dart';
import '../../../game/public_demo/public_demo_partner_staff.dart';
import '../../../game/public_demo/public_demo_satisfaction.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';
import '../../../game/public_demo/public_demo_numbers.dart';

/// 撤退・契約終了・相談イベント（Owner決定 2026-12-18）: 社員からの相談と、
/// 即日退職で空いた現場の判断待ち＋判断シート.
class PublicDemoTalkDecisions {
  const PublicDemoTalkDecisions._();

  /// 空いた現場はランダムイベント（判断待ちの上のほう）のすぐ後.
  static const int vacancyImportance = 16;

  /// 相談は退職予兆の1on1（20）より前.
  static const int consultationImportance = 18;

  static const String _skip = 'skip';
  static const String listen = 'listen';
  static const String remedyPrefix = 'remedy:';

  static String _nameOf(PublicDemoAggregate aggregate, String id) =>
      aggregate.workflow.engineers.where((e) => e.id == id).firstOrNull?.name ??
      id;

  static List<PublicDemoPendingDecision> pending(
    PublicDemoAggregate aggregate,
  ) {
    final state = aggregate.state;
    if (state.isCloseBlocked) return const [];
    return [
      for (final vacancy in aggregate.openVacancies)
        if (vacancy.fill == null)
          PublicDemoPendingDecision(
            id: 'vacancy-${vacancy.key}',
            kind: PublicDemoDecisionKind.vacancy,
            title: '${vacancy.projectName}に穴が空いた',
            detail: '${vacancy.quitterName}が辞めた。今月中に代わりを当てないと契約が終わる',
            costLabel: '行動1',
            importance: vacancyImportance,
            projectId: vacancy.projectId,
            personId: vacancy.key,
            applicantId: vacancy.key,
            buttonLabel: '代わりを決める',
          ),
      for (final consultation in aggregate.openConsultations)
        PublicDemoPendingDecision(
          id: 'consult-${consultation.engineerId}',
          kind: PublicDemoDecisionKind.consultation,
          title:
              '${_nameOf(aggregate, consultation.engineerId)}から「${consultation.kind.label}」',
          detail: consultation.heard
              ? '理由：${consultation.reason.label}。引き留めの手を選ぶ'
              : '今月中に答えないと満足度が下がり、退職の予兆が出る',
          costLabel: consultation.heard ? '手による' : '話を聞くなら行動1',
          importance: consultationImportance,
          engineerId: consultation.engineerId,
          personId: consultation.engineerId,
          buttonLabel: consultation.heard ? '引き留める' : '話を聞く',
        ),
    ];
  }

  /// 「現場を変える」で失う売上まで見せる（契約が終わることだけでは、損の
  /// 大きさが分からない）.
  static String _reassignCost(PublicDemoAggregate aggregate, String id) {
    final rate = aggregate.workingContractOf(id)?.monthlyRate;
    return rate == null
        ? '今月末で契約が終わる'
        : '今月末で契約終了・売上−${publicDemoManYen(rate)}/月';
  }

  /// 引き留めのときの、ひよりの一言（相談の理由ごと）.
  static String hiyoriLineFor(PublicDemoConsultationReason reason) =>
      switch (reason) {
        PublicDemoConsultationReason.underused =>
          '力が余っているようです。現場を変えると喜びますが、次が決まるまで売上は止まります。',
        PublicDemoConsultationReason.padded =>
          '盛った経歴の現場が重荷です。現場を変えて、次はそのまま出しましょう。',
        PublicDemoConsultationReason.burnout =>
          '今の現場で疲れきっています。売上は減りますが、離れるのが一番です。',
        PublicDemoConsultationReason.underpaid =>
          '自分の単価と月給を見比べたようです。昇給がいちばん伝わります。',
        PublicDemoConsultationReason.lowPay =>
          '月給が相場より低いと感じています。昇給はずっと続く出費です。',
        PublicDemoConsultationReason.skillGap =>
          '仕事についていけず困っています。研修で土台を作りましょう。',
        PublicDemoConsultationReason.longWait =>
          '待機が長くて不安なんです。研修で次の手ごたえを作りましょう。',
        PublicDemoConsultationReason.growth =>
          '成長できるか心配しています。研修で先を見せてあげましょう。',
      };

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) => decision.kind == PublicDemoDecisionKind.vacancy
      ? _vacancySpec(aggregate, decision)
      : _consultationSpec(aggregate, decision);

  static PublicDemoDecisionSpec _consultationSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final name = _nameOf(aggregate, id);
    final c = aggregate.consultationOf(id)!;
    final sat = aggregate.satisfactionByEngineerId[id] ?? 50;
    final quit = c.kind == PublicDemoConsultationKind.quitCompany;
    if (!c.heard) {
      return PublicDemoDecisionSpec(
        id: decision.id,
        title: '$nameの「${c.kind.label}」にどう答えるか',
        situation:
            '満足度$sat/100（${PublicDemoSatisfaction.labelFor(sat)}）。理由はまだ分からない',
        hiyoriOpinion: quit
            ? '$nameさん、思いつめた顔でした。まずは理由を聞いてあげてください。'
            : '今の現場で何かあったみたいです。話を聞けば手が打てます。',
        salesOpinion: '',
        ifNothing: '満足度が下がり、退職の予兆が出る',
        options: [
          PublicDemoDecisionOption(
            id: listen,
            label: '話を聞く',
            cost: '行動1',
            outcome: '理由が分かり、現場変更・研修・昇給で引き留められる',
            ifDeclined: '理由が分からないまま答える',
            disabledReason: aggregate.state.salesRemaining > 0
                ? null
                : '今月の行動は使い切り（来月回復）',
          ),
          PublicDemoDecisionOption(
            id: PublicDemoConsultationResponse.keepGoing.name,
            label: 'そのまま続けるよう伝える',
            cost: 'なし',
            outcome:
                '満足度${PublicDemoContractTalks.pressedDelta}・退職の予兆。無理が続くと急に辞めることがある',
            ifDeclined: '',
          ),
          if (quit)
            PublicDemoDecisionOption(
              id: PublicDemoConsultationResponse.acceptResignation.name,
              label: '退職を受け入れる',
              cost: '今月末で退職',
              outcome: '会社の評判が下がり、仲間の満足度も少し下がる',
              ifDeclined: '',
              disabledReason: aggregate.responseBlockReason(
                id,
                PublicDemoConsultationResponse.acceptResignation,
              ),
            )
          else
            PublicDemoDecisionOption(
              id: PublicDemoConsultationResponse.pullOut.name,
              label: '現場から引き上げる',
              cost:
                  '評判−${PublicDemoContractTalks.withdrawalReputation}・同じ取引先の関係−${PublicDemoContractTalks.withdrawalColleagueRelation}',
              outcome:
                  '満足度+${PublicDemoContractTalks.pulledOutDelta}。今月末で抜けて来月は待機',
              ifDeclined: '',
              disabledReason: aggregate.responseBlockReason(
                id,
                PublicDemoConsultationResponse.pullOut,
              ),
            ),
        ],
      );
    }
    final best = c.reason.remedy;
    String cost(PublicDemoRetentionRemedy remedy) => switch (remedy) {
      PublicDemoRetentionRemedy.reassign => _reassignCost(aggregate, id),
      PublicDemoRetentionRemedy.training => publicDemoManYen(
        PublicDemoContractTalks.trainingCost,
      ),
      PublicDemoRetentionRemedy.raise =>
        '月${publicDemoManYen(PublicDemoContractTalks.raiseAmount)}（来月から）',
    };
    String outcome(PublicDemoRetentionRemedy remedy) {
      final delta = remedy == best
          ? PublicDemoContractTalks.matchedRemedyDelta
          : PublicDemoContractTalks.otherRemedyDelta;
      final tail = switch (remedy) {
        PublicDemoRetentionRemedy.reassign => '。来月は待機で、別の案件に提案できる',
        PublicDemoRetentionRemedy.training => '。外部の研修を受けさせる',
        PublicDemoRetentionRemedy.raise => '。給与がずっと上がる',
      };
      return '満足度+$delta${remedy == best ? '（理由に合う）' : ''}$tail';
    }

    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameをどう引き留めるか',
      situation: '理由：${c.reason.label}。満足度$sat/100',
      hiyoriOpinion: hiyoriLineFor(c.reason),
      salesOpinion: '',
      ifNothing: '話を聞いてもらえただけで満足度+${PublicDemoContractTalks.heardOnlyDelta}',
      ifNothingBad: false,
      options: [
        for (final remedy in PublicDemoRetentionRemedy.values)
          PublicDemoDecisionOption(
            id: '$remedyPrefix${remedy.name}',
            label: remedy == best ? '${remedy.label}（おすすめ）' : remedy.label,
            cost: cost(remedy),
            payment: remedy == PublicDemoRetentionRemedy.training
                ? PublicDemoPaymentTiming.now
                : null,
            outcome: outcome(remedy),
            ifDeclined: '',
            disabledReason: aggregate.remedyBlockReason(id, remedy),
          ),
      ],
    );
  }

  static PublicDemoDecisionSpec _vacancySpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final key = decision.id.substring('vacancy-'.length);
    final vacancy = aggregate.vacancyOf(key)!;
    final block = aggregate.vacancyBlockReason(vacancy);
    final staff = aggregate.replacementStaffFor(vacancy);
    final partner = aggregate.replacementPartnerFor(vacancy);
    final trust = vacancy.clientId == null
        ? null
        : aggregate.management.clientBook.trustOf(vacancy.clientId!);
    final range = PublicDemoSettlement.suffix(
      PublicDemoSettlement.rangeFor(
        runSeed: aggregate.state.runSeed,
        caseId: vacancy.projectId ?? vacancy.projectName,
      ),
    );
    final warning = trust == null
        ? ''
        : trust.index < 2
        ? '。当てないと信頼が底を割り、この取引先の全員の契約が終わる'
        : '。当てないと信頼が2段下がる';
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '${vacancy.projectName}の穴をどう埋めるか',
      situation:
          '${vacancy.quitterName}が急に辞めた。単価${publicDemoManYen(vacancy.rate)}/月$range$warning',
      hiyoriOpinion: '取引先はかなりお怒りです。すぐに代わりの人を出しましょう。',
      salesOpinion: '',
      ifNothing: '契約が終わり、取引先の信頼が大きく下がる',
      options: [
        PublicDemoDecisionOption(
          id: 'staff',
          label: staff == null
              ? '待機中の社員を当てる'
              : '${_nameOf(aggregate, staff)}を当てる',
          cost: '行動1',
          outcome:
              '来月から単価${publicDemoManYen(vacancy.rate)}/月$rangeで参画。信頼は1段下がる',
          ifDeclined: '',
          personId: staff,
          disabledReason: block ?? (staff == null ? '待機中の社員がいない' : null),
        ),
        PublicDemoDecisionOption(
          id: 'partner',
          label: partner == null
              ? 'BPを当てる'
              : 'BPの${partner.name}（${partner.companyName}）を当てる',
          cost: '行動1',
          outcome: partner == null
              ? '協力会社（BP）の人を案件に提案する'
              : '来月から。粗利${publicDemoManYen(PublicDemoNumbers.grossYen(vacancy.rate, PublicDemoPartnerStaff.paymentFor(vacancy.rate, partner.sharePercent)))}。信頼は1段下がる',
          ifDeclined: '',
          disabledReason:
              block ??
              (partner == null
                  ? (aggregate.partnerLockReason ?? 'この案件にはBPを出せない')
                  : null),
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '当てない',
          cost: 'なし',
          outcome: '契約は終わる',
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
  ) {
    if (decision.kind == PublicDemoDecisionKind.vacancy) {
      final key = decision.id.substring('vacancy-'.length);
      return PublicDemoDecisionResult(switch (optionId) {
        'staff' => aggregate.fillVacancyWithStaff(key),
        'partner' => aggregate.fillVacancyWithPartner(key),
        _ => aggregate,
      });
    }
    final id = decision.engineerId!;
    if (optionId == listen) {
      return PublicDemoDecisionResult(aggregate.listenToConsultation(id));
    }
    if (optionId.startsWith(remedyPrefix)) {
      final remedy = PublicDemoRetentionRemedy.fromName(
        optionId.substring(remedyPrefix.length),
      );
      if (remedy == null) return PublicDemoDecisionResult(aggregate);
      return PublicDemoDecisionResult(aggregate.retainWith(id, remedy));
    }
    final response = PublicDemoConsultationResponse.fromName(optionId);
    if (response == null) return PublicDemoDecisionResult(aggregate);
    return PublicDemoDecisionResult(
      aggregate.respondToConsultation(id, response),
    );
  }
}
