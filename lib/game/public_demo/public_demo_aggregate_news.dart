part of 'public_demo_aggregate.dart';

/// 業界ニュース（Owner決定 2026-12-20）: 今月のニュースと、悪いニュースへの対応.
extension PublicDemoIndustryNewsCommands on PublicDemoAggregate {
  PublicDemoNewsLog get newsLog => management.industryNews;

  /// 今月の始まりに出たニュース（5月より前は null）.
  PublicDemoNewsItem? get newsThisMonth => state.isCloseBlocked
      ? null
      : PublicDemoIndustryNews.startingIn(runSeed, state.month);

  /// 今月に影響が効いているニュース（新しい順。今月出たものを先頭に含む）.
  List<PublicDemoNewsItem> get activeNews => state.isCloseBlocked
      ? const []
      : PublicDemoIndustryNews.activeIn(runSeed, state.month);

  /// 業界ニュース: [assignment] の客先の分野のニュースで、契約更新・単価交渉の
  /// 見込み（%ポイント）がどれだけ動くか（分野が分からない契約は0）.
  int renewalNewsPointsFor(PublicDemoAssignment assignment, {int? month}) {
    final clientId = PublicDemoAssignmentPricing.clientIdFor(state, assignment);
    if (clientId == null) return 0;
    return PublicDemoIndustryNews.chanceBonusIn(
      management,
      runSeed,
      month ?? state.month,
      PublicDemoClientBook.specialtyFieldFor(clientId),
    );
  }

  bool newsResponded(PublicDemoNewsItem item) =>
      newsLog.hasResponded(item.startMonth);

  /// 対応の費用（その月の締めで払う）.
  int get newsResponseCost => PublicDemoIndustryNews.responseCost;

  /// このニュースに対応できない理由（対応できるなら null）.
  String? newsResponseBlockReason(PublicDemoNewsItem item) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう対応できません';
    if (!item.kind.canRespond) return '対応が要らないニュース';
    if (!item.activeIn(state.month)) return 'もう終わったニュース';
    if (newsResponded(item)) return '対応済み';
    if (!_canSpend(newsResponseCost)) {
      return publicDemoShortCashReason(newsResponseCost);
    }
    return null;
  }

  /// 悪いニュースに対応する（費用だけ。行動は使わない。費用は今月の締めで払う）。案件数の
  /// 減りを防ぎ、面談の通りにくさと応募の落ち込みを半分にする。単価の下落は市況なので防げない.
  PublicDemoAggregate respondToNews(int startMonth) {
    final item = activeNews
        .where((i) => i.startMonth == startMonth)
        .firstOrNull;
    if (item == null || newsResponseBlockReason(item) != null) return this;
    final kind = item.kind;
    final eased = [
      if (kind.offerDelta != 0) '案件の減りを防いだ',
      if (kind.chancePoints != 0) '面談・更新の通りにくさを半分にした',
      if (kind.applicantRoll != 0) '応募の落ち込みを半分にした',
    ].join('・');
    return _copyWith(
      state: state.withManagement(
        management
            .withEventCash(state.month, newsResponseCost)
            .copyWith(industryNews: newsLog.withResponded(startMonth))
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.industryNews,
                text:
                    '「${kind.short}」に対応した'
                    '（${newsResponseCost ~/ 10000}万円）。$eased',
              ),
            ),
      ),
    );
  }
}
