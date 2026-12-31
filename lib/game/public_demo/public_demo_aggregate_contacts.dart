part of 'public_demo_aggregate.dart';

/// 客先担当者との関係（Owner決定 2026-12-20）の操作.
///
/// 関係値は面談の合格見込み（優先紹介）と単価交渉に効く。帰社日の締めと接待で
/// 上がり、担当者が異動すると0に戻る。数値と表は [PublicDemoContacts].
extension PublicDemoContactCommands on PublicDemoAggregate {
  PublicDemoContacts get contacts => management.journey.contacts;

  PublicDemoAggregate _withContacts(
    PublicDemoContacts next, {
    PublicDemoState? base,
    PublicDemoManagementState? managed,
  }) {
    final m = managed ?? management;
    return _copyWith(
      state: (base ?? state).withManagement(
        m.copyWith(journey: m.journey.copyWith(contacts: next)),
      ),
    );
  }

  /// [clientId] の今の担当者の名前.
  String contactNameOf(String clientId) =>
      contacts.nameOf(clientId, runSeed: runSeed);

  /// 担当者の顔（取引先の絵を使い回す）の鍵 = 取引先 id.
  String contactFaceIdOf(String clientId) => clientId;

  PublicDemoContactTier contactTierOf(String clientId) =>
      contacts.tierOf(clientId);

  int contactRelationOf(String clientId) => contacts.relationOf(clientId);

  /// 帳簿の取引先（担当者がいる取引先）.
  List<String> get contactClientIds => [
    for (final id in clientBook.trust.keys)
      // 取引先の倒産: 倒れた会社の担当者はもういない.
      if (!clientBook.bankruptMonths.containsKey(id)) id,
  ];

  /// 取引先の会社名（担当者が勤める会社）.
  String contactCompanyNameOf(String clientId) =>
      PublicDemoCompanyCatalog.byId(clientId)?.name ?? clientId;

  /// 接待1回で実際に増える分（関係値は上限まで。合格見込み・単価交渉は
  /// 段階が上がったときだけ増える）.
  ({int relation, int proposal, int negotiation}) entertainEffectOf(
    String clientId,
  ) {
    final before = contacts.tierOf(clientId);
    final relation = contacts.relationOf(clientId);
    final next = (relation + entertainGainNow).clamp(
      0,
      PublicDemoContacts.maxRelation,
    );
    final after = PublicDemoContactTier.of(next);
    return (
      relation: next - relation,
      proposal: after.proposalBonus - before.proposalBonus,
      negotiation: after.negotiationBonus - before.negotiationBonus,
    );
  }

  /// 「担当者との関係+15・面談の合格見込み+2%」. 増えない（+0の）効果は書かない.
  String entertainEffectLine(String clientId) {
    final e = entertainEffectOf(clientId);
    return [
      if (e.relation > 0) '担当者との関係+${e.relation}',
      if (e.proposal > 0) '面談の合格見込み+${e.proposal}%',
      if (e.negotiation > 0) '単価交渉+${e.negotiation}%',
    ].join('・');
  }

  /// 接待の費用（円）.
  int get entertainCost =>
      (PublicDemoContacts.entertainCost * _troubleScalePercent / 100).round();

  /// 接待できない理由（できるなら null）.
  String? entertainBlockReason(String clientId) {
    if (clientBook.trustOf(clientId) == null) return 'まだ取引がない';
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (state.month < PublicDemoSatisfaction.firstEffectiveMonth) {
      return '${PublicDemoSatisfaction.firstEffectiveMonth}月から';
    }
    if (state.month >= state.runEndMonth) return '最後の月はできない';
    if (contacts.stateOf(clientId).lastEntertainMonth == state.month) {
      return '今月はもう接待した';
    }
    if (contacts.relationOf(clientId) >= PublicDemoContacts.maxRelation) {
      return 'これ以上は深まらない';
    }
    if (state.salesRemaining <= 0) return '今月の行動は使い切り（来月回復）';
    if (!_canSpend(entertainCost)) {
      return publicDemoShortCashReason(entertainCost);
    }
    return null;
  }

  /// 接待で上がる関係値（社交性の高い営業がいると、上がり方が大きい）.
  int get entertainGainNow =>
      PublicDemoContacts.entertainGain +
      PublicDemoSalesRep.contactGainBonusIn(state, month: state.month);

  /// 接待する（行動1＋費用）. 関係値が上がる.
  PublicDemoAggregate entertainContact(String clientId) {
    if (entertainBlockReason(clientId) != null) return this;
    final cost = entertainCost;
    final s = contacts.stateOf(clientId);
    final before = contacts.tierOf(clientId);
    final next = contacts.withState(
      clientId,
      s.copyWith(
        relation: (s.relation + entertainGainNow).clamp(
          0,
          PublicDemoContacts.maxRelation,
        ),
        lastEntertainMonth: state.month,
      ),
    );
    final after = next.tierOf(clientId);
    final effect = entertainEffectLine(clientId);
    return _withContacts(
      next,
      base: state.useSalesSlot(),
      managed: management
          .withEventCash(state.month, cost)
          .withEvent(
            PublicDemoManagementEvent(
              month: state.month,
              kind: PublicDemoManagementEventKind.journey,
              text:
                  '${contactCompanyNameOf(clientId)}の'
                  '${contactNameOf(clientId)}さんを接待した（${_manYen(cost)}）。'
                  '$effect（${before.label}${after == before ? '' : '→${after.label}'}）',
            ),
          ),
    );
  }

  /// 接待をすすめる取引先（今月の判断待ちに出す）: 社員が参画している取引先で、
  /// 関係が浅い順（盟友の取引先は出さない）.
  String? get entertainCandidate {
    if (state.isCloseBlocked || workflow.engineers.isEmpty) return null;
    String? best;
    var bestRelation = 1 << 30;
    for (final id in contactClientIds) {
      if (clientHeadcount(id).isEmpty) continue;
      final relation = contacts.relationOf(id);
      if (relation >= PublicDemoContactTier.ally.from) continue;
      if (relation < bestRelation) {
        bestRelation = relation;
        best = id;
      }
    }
    return best;
  }

  // ---- 締め ----

  /// 締めで: 帰社日の報告で関係値が上がり、担当者の異動が起きる.
  PublicDemoManagementState _closeContacts({
    required PublicDemoManagementState m,
    required int month,
    required bool yearEnd,
    required List<PublicDemoManagementEvent> events,
  }) {
    var book = m.journey.contacts;
    // 帰社日（来た人がいる現場の担当者に報告する）.
    final policy = returnDayPolicy;
    if (!yearEnd && returnDayActive && policy != null) {
      final gained = <String>{};
      for (final person in returnDayPreview(policy)) {
        if (!person.attends) continue;
        final clientId = troubleClientOf(person.engineerId);
        if (clientId != null) gained.add(clientId);
      }
      for (final id in gained) {
        final before = book.tierOf(id);
        book = book.withRelationDelta(
          id,
          PublicDemoContacts.returnDayGain +
              (returnDayActivity == PublicDemoReturnDayActivity.fieldShare
                  ? PublicDemoReturnDayActivity.fieldShareRelationGain
                  : 0),
        );
        final after = book.tierOf(id);
        if (after != before) {
          m = PublicDemoSalesReview.credit(
            m,
            month: month,
            kind: PublicDemoSalesCredit.trust,
          );
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.journey,
              text:
                  '帰社日に${book.nameOf(id, runSeed: runSeed)}さんへ報告した。'
                  '担当者との関係 ${before.label}→${after.label}',
            ),
          );
        }
      }
    }
    // 担当者の異動.
    if (!yearEnd && month + 1 < state.runEndMonth) {
      for (final id in m.clientBook.trust.keys) {
        if (m.clientBook.bankruptMonths.containsKey(id)) continue;
        if (!book.transfers(runSeed: runSeed, month: month, clientId: id)) {
          continue;
        }
        final oldName = book.nameOf(id, runSeed: runSeed);
        final wasTier = book.tierOf(id);
        book = book.transferred(id, month + 1);
        final newName = book.nameOf(id, runSeed: runSeed);
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.journey,
            text:
                '$oldNameさんが異動。新しい担当は$newNameさん'
                '${wasTier == PublicDemoContactTier.stranger ? '' : '（関係は振り出しに戻る）'}',
          ),
        );
      }
    }
    return m.copyWith(journey: m.journey.copyWith(contacts: book));
  }
}
