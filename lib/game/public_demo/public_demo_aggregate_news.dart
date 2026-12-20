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

  bool newsResponded(PublicDemoNewsItem item) =>
      newsLog.hasResponded(item.startMonth);

  /// 対応の費用（その月の締めで払う）.
  int get newsResponseCost => PublicDemoIndustryNews.responseCost;

  /// このニュースに対応できない理由（対応できるなら null）.
  String? newsResponseBlockReason(PublicDemoNewsItem item) {
    if (state.isCloseBlocked) return '今は対応できない';
    if (!item.kind.canRespond) return '対応が要らないニュース';
    if (!item.activeIn(state.month)) return 'もう終わったニュース';
    if (newsResponded(item)) return '対応済み';
    if (state.salesRemaining <= 0) return '今月の行動が残っていません';
    if (newsResponseCost > _spendableCash) return 'お金が足りない';
    return null;
  }

  /// 悪いニュースに対応する（行動1回＋費用。費用は今月の締めで払う）。案件数の
  /// 減りを防ぎ、応募の落ち込みを半分にする。単価の下落は市況なので防げない.
  PublicDemoAggregate respondToNews(int startMonth) {
    final item = activeNews
        .where((i) => i.startMonth == startMonth)
        .firstOrNull;
    if (item == null || newsResponseBlockReason(item) != null) return this;
    final kind = item.kind;
    final eased = [
      if (kind.offerDelta != 0) '案件の減りを防いだ',
      if (kind.applicantRoll != 0) '応募の落ち込みを半分にした',
    ].join('・');
    return _copyWith(
      state: state.useSalesSlot().withManagement(
        management
            .withEventCash(state.month, newsResponseCost)
            .copyWith(industryNews: newsLog.withResponded(startMonth))
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.industryNews,
                text:
                    '「${kind.short}」に対応した'
                    '（行動1回・${newsResponseCost ~/ 10000}万円）。$eased',
              ),
            ),
      ),
    );
  }
}
