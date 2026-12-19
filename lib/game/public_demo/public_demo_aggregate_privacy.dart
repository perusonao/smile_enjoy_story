part of 'public_demo_aggregate.dart';

/// Pマーク／ISMSの取得（Owner決定 2026-12-20）: 状態・申請・審査・維持費.
extension PublicDemoPrivacyCommands on PublicDemoAggregate {
  PublicDemoPrivacyCert get privacyCert => management.privacy;

  /// 今月、効いている認証（なければ null）.
  PublicDemoCertKind? get certHeld => privacyCert.heldIn(state.month);

  /// 今月、審査中の認証（審査中でなければ null）.
  PublicDemoCertKind? get certReviewing => privacyCert.reviewingIn(state.month);

  /// 申請すると、効き始める月.
  int certEffectiveMonthIfAppliedNow(PublicDemoCertKind kind) =>
      state.month + kind.reviewMonths + 1;

  /// [kind] を申請できない理由（空なら申請できる）.
  List<String> certApplyBlockers(PublicDemoCertKind kind) => [
    if (state.isCloseBlocked) '年度が終わっています',
    if (state.month < PublicDemoPrivacy.firstApplyMonth) '5月から申請できます',
    if (privacyCert.appliedMonthOf(kind) != null)
      privacyCert.holdsIn(kind, state.month) ? '取得済みです' : 'すでに申請しています',
    if (privacyCert.appliedMonthOf(kind) == null &&
        certReviewing != null &&
        certReviewing != kind)
      '${certReviewing!.label}の審査中です',
    if (kind == PublicDemoCertKind.isms &&
        !privacyCert.holdsIn(PublicDemoCertKind.pmark, state.month))
      'Pマークを取得してから申請できます',
    if (kind == PublicDemoCertKind.isms &&
        state.year < PublicDemoPrivacy.ismsFirstYear)
      '2年目から申請できます',
    if (certEffectiveMonthIfAppliedNow(kind) > state.runEndMonth)
      '審査が終わる前に年度が終わります',
    if (state.isFinanciallyRestricted) '資金が足りないあいだは申請できません',
    if (_spendableCash < kind.applyCost)
      '現金が足りません（申請費用${kind.applyCost ~/ 10000}万円）',
  ];

  /// 判断イベント「Pマークを取りますか」を出す時期か（エンジニア3名以上、
  /// または7月以降。1回答えたら出さない。申請できる状態のときだけ）.
  bool get privacyOfferOpen =>
      !privacyCert.offerAnswered &&
      privacyCert.appliedMonthOf(PublicDemoCertKind.pmark) == null &&
      !state.isCloseBlocked &&
      state.month >= PublicDemoPrivacy.firstApplyMonth &&
      state.month < state.runEndMonth &&
      certEffectiveMonthIfAppliedNow(PublicDemoCertKind.pmark) <=
          state.runEndMonth &&
      (state.engineerCount >= PublicDemoPrivacy.offerEngineerCount ||
          state.month >= PublicDemoPrivacy.offerMonthOfYear);

  /// 営業タブ・設定の入口を出すか（まだ取っていない、または上位がある）.
  bool get privacyEntryVisible =>
      !state.isCloseBlocked && state.month >= PublicDemoPrivacy.firstApplyMonth;

  /// [kind] を申請する（行動は使わない）。申請費用は今月の締めで払い、
  /// 審査は来月から。審査中は毎月、行動が1回減る.
  PublicDemoAggregate applyForCertification(PublicDemoCertKind kind) {
    if (certApplyBlockers(kind).isNotEmpty) return this;
    final effective = certEffectiveMonthIfAppliedNow(kind);
    return _copyWith(
      state: state.withManagement(
        management
            .copyWith(privacy: privacyCert.withApplied(kind, state.month))
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.privacyCert,
                text:
                    '${kind.label}を申請した'
                    '（${_manYen(kind.applyCost)}・審査${kind.reviewMonths}か月・'
                    '${publicDemoMonthLabel(effective)}から効く）',
              ),
            ),
      ),
    );
  }

  /// 判断イベントに「今は取らない」と答える（取ったあとも、あとから申請できる）.
  PublicDemoAggregate declinePrivacyOffer() {
    if (privacyCert.offerAnswered) return this;
    return _copyWith(
      state: state.withManagement(
        management.copyWith(privacy: privacyCert.withOfferAnswered()),
      ),
    );
  }

  /// 締めのあと（[closedMonth] を締めた直後）: 取得できた・維持費を払った記録と、
  /// 新しい月が審査中なら行動を1回減らす.
  PublicDemoAggregate _afterPrivacyClose({required int closedMonth}) {
    if (state.financialStatus.isTerminal) return this;
    final cert = management.privacy;
    if (cert.applied.isEmpty) return this;
    var next = state;
    var events = management.events;
    for (final kind in PublicDemoCertKind.values) {
      final at = cert.appliedMonthOf(kind);
      if (at == null) continue;
      if (closedMonth == at + kind.reviewMonths) {
        events = [
          ...events,
          PublicDemoManagementEvent(
            month: closedMonth,
            kind: PublicDemoManagementEventKind.privacyCert,
            text: '${kind.label}を取得した（${kind.effectLabel}）',
          ),
        ];
      }
    }
    final paid = cert.costIn(closedMonth);
    final maintenance = paid - _applyCostIn(cert, closedMonth);
    if (maintenance > 0) {
      events = [
        ...events,
        PublicDemoManagementEvent(
          month: closedMonth,
          kind: PublicDemoManagementEventKind.privacyCert,
          text: '認証の維持費を払った（${_manYen(maintenance)}）',
        ),
      ];
    }
    if (!identical(events, management.events)) {
      next = next.withManagement(management.copyWith(events: events));
    }
    // 審査中の月は、月のはじめに行動が1回減っている.
    if (PublicDemoPrivacy.actionLoadIn(management, next.month) > 0 &&
        next.salesUsed == 0) {
      next = next.useSalesSlot();
    }
    return identical(next, state) ? this : _copyWith(state: next);
  }

  int _applyCostIn(PublicDemoPrivacyCert cert, int month) {
    var cost = 0;
    for (final kind in PublicDemoCertKind.values) {
      if (cert.appliedMonthOf(kind) == month) cost += kind.applyCost;
    }
    return cost;
  }
}
