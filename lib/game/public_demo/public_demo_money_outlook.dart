import 'public_demo_bonus_reserve.dart';
import 'public_demo_numbers.dart';
import 'public_demo_monthly_cash_flow.dart';

/// お金の見込み統一（2026-12-17）: one month's money in the four groups the
/// player sees everywhere — 入金・人件費・家賃・その他.
///
/// Built only from a [PublicDemoMonthlyCashFlow] the real monthly close
/// wrote ([PublicDemoMoneyMonth.fromFlow]). The outlook for the month being
/// played is the same record from a trial run of that month's close
/// (`PublicDemoMoneyCommands.moneyOutlook`), so the home, the 内訳シート,
/// the 会計 tab and the month-end result can never show different numbers
/// for the same month.

/// Who a part of the money is (a person's monthly billing).
class PublicDemoMoneyShare {
  const PublicDemoMoneyShare({
    required this.engineerId,
    required this.name,
    required this.amount,
    this.adjustment = 0,
  });

  /// [amount] のうち、精算（超過は正・控除は負）の分（円）.
  final int adjustment;

  /// `null` for billing the close counted without a named engineer.
  final String? engineerId;
  final String name;
  final int amount;
}

/// What a line of その他 is.
enum PublicDemoMoneyItemKind {
  /// 夏の賞与.
  bonus('賞与'),

  /// 研修費 (paid when chosen, during the month).
  training('研修'),

  /// 求人費 (paid when chosen, during the month).
  recruitment('求人'),

  /// 出来事の精算 (a random event's money, settled at the close).
  event('出来事'),

  /// オフィスの移転費用（敷金＋礼金＋引っ越し−戻る敷金、締めで払う）.
  office('移転'),

  /// 帰社日（2026-12-17）: 来た人の交通費・会場費.
  returnDay('帰社日'),

  /// BP人材（2026-12-18）: 協力会社への支払い（締めで払う）.
  partner('協力会社'),

  /// 福利厚生パッケージ（2026-12-18）: 1人あたりの費用（締めで払う）.
  welfare('福利厚生'),

  /// 紹介手当（2026-12-27）: 紹介で入社した人の手当（締めで払う）.
  referral('紹介手当'),

  /// 定年・再雇用: 退職金（締めで払う）.
  retirement('退職金'),

  /// Pマーク／ISMS（2026-12-20）: 申請費用と維持費（締めで払う）.
  certification('認証'),

  /// 自社開発（2026-12-21）: 開発費（締めで払う）.
  inHouse('自社開発'),

  /// 受託案件（2026-12-21）: 残業代・違約金・納品の報酬（締めで動く）.
  contractWork('受託'),

  /// 借入れの返済.
  loanRepaid('返済'),

  /// 緊急融資の利息（2026-12-20. 締めで払う）.
  interest('利息'),

  /// 創業融資の入金 (May).
  foundingLoan('融資'),

  /// 銀行の追加融資など、締めの記録に行がない入出金.
  extraLoan('借入れ');

  const PublicDemoMoneyItemKind(this.label);
  final String label;

  /// Money that moves the moment the player chooses it (during the
  /// month), not at the close.
  bool get settlesInMonth => switch (this) {
    training || recruitment || foundingLoan || extraLoan => true,
    bonus ||
    event ||
    office ||
    returnDay ||
    partner ||
    welfare ||
    referral ||
    retirement ||
    certification ||
    inHouse ||
    contractWork ||
    interest ||
    loanRepaid => false,
  };
}

/// One line of その他. [amount] is money going out (negative = coming in).
class PublicDemoMoneyItem {
  const PublicDemoMoneyItem(this.kind, this.amount);

  final PublicDemoMoneyItemKind kind;
  final int amount;
}

/// A whole month, from the month's opening cash to its month-end cash.
///
/// openingCash + received − labor − rent − other == closingCash, always.
class PublicDemoMoneyMonth {
  const PublicDemoMoneyMonth({
    required this.month,
    required this.openingCash,
    required this.received,
    required this.receivedShares,
    required this.labor,
    required this.salesRepLabor,
    required this.departureLabor,
    this.laborParts = const [],
    required this.rent,
    required this.otherItems,
    required this.billed,
    required this.billedShares,
    required this.closingCash,
  });

  /// [flow] is the close's own record. [eventCash] is the random-event
  /// money that close settled (it rides inside the record's salary line),
  /// [salesRepLabor]/[departureLabor] the parts of 人件費 that are not the
  /// staff's own pay. [receivedShares]/[billedShares] say whose billing
  /// [PublicDemoMonthlyCashFlow.cashReceived]/[PublicDemoMonthlyCashFlow
  /// .revenue] is; any part they do not name is added as one unnamed line.
  factory PublicDemoMoneyMonth.fromFlow(
    PublicDemoMonthlyCashFlow flow, {
    required int eventCash,
    int officeMoveCash = 0,
    int returnDayCash = 0,
    int partnerPaid = 0,
    int welfareCost = 0,
    int referralCost = 0,
    int retirementCost = 0,
    int certificationCost = 0,
    int inHouseCost = 0,
    int contractCash = 0,
    int salesRepLabor = 0,
    int departureLabor = 0,
    List<PublicDemoMoneyShare> laborParts = const [],
    List<PublicDemoMoneyShare> receivedShares = const [],
    List<PublicDemoMoneyShare> billedShares = const [],
  }) {
    final labor =
        flow.salaryPaid -
        eventCash -
        officeMoveCash -
        returnDayCash -
        partnerPaid -
        welfareCost -
        referralCost -
        retirementCost -
        certificationCost -
        inHouseCost -
        contractCash;
    final items = <PublicDemoMoneyItem>[
      if (flow.bonusPaid != 0)
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.bonus, flow.bonusPaid),
      if (flow.trainingCost != 0)
        PublicDemoMoneyItem(
          PublicDemoMoneyItemKind.training,
          flow.trainingCost,
        ),
      if (flow.recruitmentCost != 0)
        PublicDemoMoneyItem(
          PublicDemoMoneyItemKind.recruitment,
          flow.recruitmentCost,
        ),
      if (eventCash != 0)
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.event, eventCash),
      if (officeMoveCash != 0)
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.office, officeMoveCash),
      if (returnDayCash != 0)
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.returnDay, returnDayCash),
      if (partnerPaid != 0)
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.partner, partnerPaid),
      if (welfareCost != 0)
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.welfare, welfareCost),
      if (referralCost != 0)
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.referral, referralCost),
      if (retirementCost != 0)
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.retirement, retirementCost),
      if (certificationCost != 0)
        PublicDemoMoneyItem(
          PublicDemoMoneyItemKind.certification,
          certificationCost,
        ),
      if (inHouseCost != 0)
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.inHouse, inHouseCost),
      if (contractCash != 0)
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.contractWork, contractCash),
      if (flow.loanRepaid != 0)
        PublicDemoMoneyItem(
          PublicDemoMoneyItemKind.loanRepaid,
          flow.loanRepaid,
        ),
      if (flow.interestPaid != 0)
        PublicDemoMoneyItem(
          PublicDemoMoneyItemKind.interest,
          flow.interestPaid,
        ),
      if (flow.loanReceived != 0)
        PublicDemoMoneyItem(
          PublicDemoMoneyItemKind.foundingLoan,
          -flow.loanReceived,
        ),
    ];
    final explained =
        flow.openingCash +
        flow.cashReceived -
        labor -
        flow.fixedCostsPaid -
        items.fold<int>(0, (sum, item) => sum + item.amount);
    // The bank's extra loan (a random event) is paid in during the month
    // but the close's record has no line for it: whatever the record does
    // not explain is shown, never hidden.
    final unexplained = flow.closingCash - explained;
    if (unexplained != 0) {
      items.add(
        PublicDemoMoneyItem(PublicDemoMoneyItemKind.extraLoan, -unexplained),
      );
    }
    return PublicDemoMoneyMonth(
      month: flow.month,
      openingCash: flow.openingCash,
      received: flow.cashReceived,
      receivedShares: _reconciled(receivedShares, flow.cashReceived),
      labor: labor,
      salesRepLabor: salesRepLabor,
      departureLabor: departureLabor,
      laborParts: List.unmodifiable(laborParts),
      rent: flow.fixedCostsPaid,
      otherItems: List.unmodifiable(items),
      billed: flow.revenue,
      billedShares: _reconciled(billedShares, flow.revenue),
      closingCash: flow.closingCash,
    );
  }

  static List<PublicDemoMoneyShare> _reconciled(
    List<PublicDemoMoneyShare> shares,
    int total,
  ) {
    final named = shares.where((share) => share.amount != 0).toList();
    final rest = total - named.fold<int>(0, (sum, s) => sum + s.amount);
    return List.unmodifiable([
      ...named..sort((a, b) => b.amount.compareTo(a.amount)),
      if (rest != 0)
        PublicDemoMoneyShare(engineerId: null, name: 'その他', amount: rest),
    ]);
  }

  /// The internal month number (4-15).
  final int month;
  final int openingCash;

  /// 入金: last month's billing, paid in at this month's close.
  final int received;
  final List<PublicDemoMoneyShare> receivedShares;

  /// 人件費: everyone's pay ×1.15, the sales rep, and the month after a
  /// departure.
  final int labor;
  final int salesRepLabor;
  final int departureLabor;

  /// 人件費のうち、社員の給与以外の分（テストプレイ 2026-12-23）: 総務・営業の
  /// ひより、営業担当、リーダー手当、引き留めの昇給、退職の費用. 社員タブの
  /// 人件費と会計の人件費の差はこの分.
  final List<PublicDemoMoneyShare> laborParts;

  /// 家賃（家賃・光熱費などの固定費）.
  final int rent;

  /// その他: 賞与・研修・求人・出来事・返済, and loans coming in (negative).
  final List<PublicDemoMoneyItem> otherItems;

  /// This month's billing — paid in at next month's close (来月入るお金).
  final int billed;
  final List<PublicDemoMoneyShare> billedShares;
  final int closingCash;

  int get other => otherItems.fold(0, (sum, item) => sum + item.amount);

  /// Borrowed money that came in this month (融資・借入れ), as a positive
  /// amount.
  int get borrowed =>
      -(amountOf(PublicDemoMoneyItemKind.foundingLoan) +
          amountOf(PublicDemoMoneyItemKind.extraLoan));

  /// その他 without the borrowed money: what was spent on 賞与・研修・求人・
  /// 出来事・返済.
  int get otherSpent => other + borrowed;

  /// Everything paid out this month (人件費・家賃・その他), never counting
  /// borrowed money as a negative payment.
  int get paidOut => labor + rent + otherSpent;

  /// 画面に出す出金（円. 万円の単位）: 人件費・家賃・その他の各項目を、
  /// それぞれ万円に四捨五入してから足す（月末の経営結果の表の行を足した値と
  /// 一致する）.
  int get shownPaidOut => PublicDemoNumbers.sumYen([
    labor,
    rent,
    for (final item in otherItems)
      if (item.kind != PublicDemoMoneyItemKind.foundingLoan &&
          item.kind != PublicDemoMoneyItemKind.extraLoan)
        item.amount,
  ]);

  /// 画面の「入金−出金+借入」と、現金の増減（画面の2つの現金の差）の食い違い
  /// （万円）。現金も各項目もそれぞれ円の端数を四捨五入するので、±1〜2万円
  /// ずれることがある。画面はこの値を「端数」として出す.
  int get roundingResidualMan =>
      PublicDemoNumbers.man(closingCash) -
      PublicDemoNumbers.man(openingCash) -
      (PublicDemoNumbers.man(received) +
          PublicDemoNumbers.man(borrowed) -
          PublicDemoNumbers.man(shownPaidOut));

  /// 現金の増減（月初→月末）, borrowed money included.
  int get cashChange => closingCash - openingCash;

  /// 現金の増減 from the business itself: [cashChange] without the
  /// borrowed money (入金 − 出金).
  int get operatingChange => cashChange - borrowed;

  bool get cashIncreased => cashChange >= 0;

  /// 黒字 when the business's own cash grew (or stayed) this month, 赤字
  /// when it shrank. Borrowed money is shown on its own line, so a month
  /// carried by a loan reads 赤字 with the loan beside it, and no month
  /// reads 黒字 while its cash went down.
  bool get isSurplus => operatingChange >= 0;

  String get resultLabel => isSurplus ? '黒字' : '赤字';

  int amountOf(PublicDemoMoneyItemKind kind) => otherItems
      .where((item) => item.kind == kind)
      .fold(0, (sum, item) => sum + item.amount);

  /// 売上（今月の請求）と現金の増減の向きが違う月（売上は翌月入金なので起きる）.
  bool get billingDisagreesWithCash => (billed - paidOut >= 0) != isSurplus;
}

/// The month being played, as of now: the same [PublicDemoMoneyMonth] the
/// month's close will record if nothing else is done, split into what has
/// already moved this month and what the close still moves.
class PublicDemoMoneyOutlook {
  const PublicDemoMoneyOutlook({
    required this.cashNow,
    required this.month,
    this.bonusReserve,
  });

  /// 次の賞与の積立（表示用。合計の計算には含めない）.
  final PublicDemoBonusReserve? bonusReserve;

  final int cashNow;
  final PublicDemoMoneyMonth month;

  int get monthNumber => month.month;

  /// 月末の現金の見込み.
  int get closingCash => month.closingCash;

  /// 今から月末までの増減（画面の「今の現金」と「月末の現金」の差と一致）.
  int get changeFromNow => PublicDemoNumbers.diffYen(closingCash, cashNow);

  /// 画面に出す、月末に締めで動く「その他」（項目ごとに丸めて足す）.
  int get shownOtherAtClose =>
      PublicDemoNumbers.sumYen(otherAtClose.map((item) => item.amount));

  /// 画面の「今の現金＋入金−人件費−家賃−その他」と月末の現金の食い違い
  /// （万円。丸めによる端数）.
  int get roundingResidualMan =>
      PublicDemoNumbers.man(changeFromNow) -
      (PublicDemoNumbers.man(incomeThisMonth) -
          PublicDemoNumbers.man(labor) -
          PublicDemoNumbers.man(rent) -
          PublicDemoNumbers.man(shownOtherAtClose));

  /// 今月入るお金（月末の締めで入る、先月分の売上）.
  int get incomeThisMonth => month.received;
  List<PublicDemoMoneyShare> get incomeThisMonthShares => month.receivedShares;

  /// 来月入るお金（今月の売上、来月の締めで入る）.
  int get incomeNextMonth => month.billed;
  List<PublicDemoMoneyShare> get incomeNextMonthShares => month.billedShares;

  int get labor => month.labor;
  int get rent => month.rent;

  /// その他のうち、月末の締めで動くもの（賞与・出来事・返済）.
  List<PublicDemoMoneyItem> get otherAtClose => [
    for (final item in month.otherItems)
      if (!item.kind.settlesInMonth) item,
  ];

  int get otherAtCloseTotal =>
      otherAtClose.fold(0, (sum, item) => sum + item.amount);

  /// 今月すでに動いたお金（研修・求人・借入れ）. Already inside [cashNow].
  List<PublicDemoMoneyItem> get settledThisMonth => [
    for (final item in month.otherItems)
      if (item.kind.settlesInMonth) item,
  ];

  /// 月末の締めで出ていくお金の合計.
  int get paidOutAtClose => labor + rent + otherAtCloseTotal;
}

/// The outlook a month had just before its close (月末直前の見込み), kept so
/// the month-end result can show 見込み／実績／差 (2026-12-23: it used to be
/// the outlook the month started with, which showed everything the player
/// chose during the month as a ずれ). Stored flat in
/// `PublicDemoManagementState.monthPlans`.
class PublicDemoMoneyPlan {
  const PublicDemoMoneyPlan({
    required this.month,
    required this.openingCash,
    required this.received,
    required this.labor,
    required this.rent,
    required this.other,
    required this.closingCash,
    this.items = const {},
  });

  factory PublicDemoMoneyPlan.of(PublicDemoMoneyMonth m) => PublicDemoMoneyPlan(
    month: m.month,
    openingCash: m.openingCash,
    received: m.received,
    labor: m.labor,
    rent: m.rent,
    other: m.other,
    closingCash: m.closingCash,
    items: {
      for (final kind in PublicDemoMoneyItemKind.values)
        if (m.amountOf(kind) != 0) kind: m.amountOf(kind),
    },
  );

  final int month;
  final int openingCash;
  final int received;
  final int labor;
  final int rent;
  final int other;
  final int closingCash;
  final Map<PublicDemoMoneyItemKind, int> items;

  int itemOf(PublicDemoMoneyItemKind kind) => items[kind] ?? 0;

  /// Borrowed money the plan expected (positive).
  int get borrowed =>
      -(itemOf(PublicDemoMoneyItemKind.foundingLoan) +
          itemOf(PublicDemoMoneyItemKind.extraLoan));

  /// その他 without the borrowed money.
  int get otherSpent => other + borrowed;

  static const _keys = [
    'opening',
    'received',
    'labor',
    'rent',
    'other',
    'closing',
  ];

  Map<String, int> toEntries() => {
    '$month:opening': openingCash,
    '$month:received': received,
    '$month:labor': labor,
    '$month:rent': rent,
    '$month:other': other,
    '$month:closing': closingCash,
    for (final entry in items.entries) '$month:${entry.key.name}': entry.value,
  };

  /// The plan stored for [month] in [entries], or `null`.
  static PublicDemoMoneyPlan? fromEntries(Map<String, int> entries, int month) {
    int? read(String key) => entries['$month:$key'];
    if (_keys.any((key) => read(key) == null)) return null;
    return PublicDemoMoneyPlan(
      month: month,
      openingCash: read('opening')!,
      received: read('received')!,
      labor: read('labor')!,
      rent: read('rent')!,
      other: read('other')!,
      closingCash: read('closing')!,
      items: {
        for (final kind in PublicDemoMoneyItemKind.values)
          if (read(kind.name) != null) kind: read(kind.name)!,
      },
    );
  }
}

/// 月末の経営結果: 見込み（月末直前）／実績／差, and the one-line reason.
class PublicDemoMoneyResult {
  const PublicDemoMoneyResult({required this.plan, required this.actual});

  /// The outlook the month started with (`null` if none was kept).
  final PublicDemoMoneyPlan? plan;
  final PublicDemoMoneyMonth actual;

  /// 自分で決めたお金（2026-12-20 テストプレイ）: 賞与・研修・求人・融資・返済・
  /// 移転・福利厚生・BP. 月末直前の見込みには入っている（2026-12-23）が、
  /// 締めのあとに決めた分（緊急融資など）は、決めた時点で見込みの一部になる.
  /// これらの差は「ずれ」ではない（予想外ではない）.
  static const Set<PublicDemoMoneyItemKind> decidedKinds = {
    PublicDemoMoneyItemKind.bonus,
    PublicDemoMoneyItemKind.training,
    PublicDemoMoneyItemKind.recruitment,
    PublicDemoMoneyItemKind.foundingLoan,
    PublicDemoMoneyItemKind.extraLoan,
    PublicDemoMoneyItemKind.loanRepaid,
    PublicDemoMoneyItemKind.office,
    PublicDemoMoneyItemKind.welfare,
    PublicDemoMoneyItemKind.referral,
    PublicDemoMoneyItemKind.partner,
  };

  /// 決定後の見込み: 月末直前の [plan] に、自分で決めたお金（[decidedKinds]）の
  /// 実績を織り込んだもの。見込み列と差はこれで出す。ずれるのは、入金・
  /// 人件費・出来事など、決めていないものだけ（月末直前の見込みは、月の途中で
  /// 決めた支出・採用を含むので、ふつうは見込みどおりになる）.
  PublicDemoMoneyPlan? get expected {
    final p = plan;
    if (p == null) return null;
    var extraOut = 0;
    final items = {...p.items};
    for (final kind in decidedKinds) {
      final done = actual.amountOf(kind);
      extraOut += done - p.itemOf(kind);
      if (done == 0) {
        items.remove(kind);
      } else {
        items[kind] = done;
      }
    }
    return PublicDemoMoneyPlan(
      month: p.month,
      openingCash: p.openingCash,
      received: p.received,
      labor: p.labor,
      rent: p.rent,
      other: p.other + extraOut,
      closingCash: p.closingCash - extraOut,
      items: items,
    );
  }

  int? get closingGap =>
      expected == null ? null : actual.closingCash - expected!.closingCash;

  int? get receivedGap =>
      expected == null ? null : actual.received - expected!.received;
  int? get laborGap => expected == null ? null : actual.labor - expected!.labor;
  int? get rentGap => expected == null ? null : actual.rent - expected!.rent;
  int? get otherGap =>
      expected == null ? null : actual.otherSpent - expected!.otherSpent;

  /// ずれた理由（1行）.
  String get reasonLine {
    final p = expected;
    if (p == null) return '見込みの記録がない月です';
    // 表の「差」と同じ、万円に丸めた値どうしの差.
    int diff(int after, int before) => PublicDemoNumbers.diffYen(after, before);
    if (diff(actual.closingCash, p.closingCash) == 0) return '見込みどおりでした';
    // Each cause and its effect on month-end cash (+ = more cash).
    final causes = <(int, String)>[
      (diff(actual.received, p.received), '入金'),
      (-diff(actual.labor, p.labor), '人件費'),
      (-diff(actual.rent, p.rent), '家賃'),
      for (final kind in PublicDemoMoneyItemKind.values)
        (-diff(actual.amountOf(kind), p.itemOf(kind)), kind.label),
    ]..sort((a, b) => b.$1.abs().compareTo(a.$1.abs()));
    final top = causes.first;
    final effect = top.$1;
    if (effect == 0) return 'ずれの主な理由：万円未満の端数の積み重ね';
    final amount = publicDemoMoneyManYen(effect.abs());
    final cause = switch (top.$2) {
      '入金' => '入金が見込みより$amount${effect > 0 ? '多かった' : '少なかった'}',
      '人件費' => '人件費が$amount${effect < 0 ? '増えた（入社・退職など）' : '減った'}',
      '借入れ' || '融資' => '借入れ$amountが${effect > 0 ? '入った' : '減った'}',
      '出来事' => '出来事の精算で$amount${effect < 0 ? '出た' : '入った'}',
      final label => '$label$amountを${effect < 0 ? '使った' : '使わなかった'}',
    };
    return 'ずれの主な理由：$cause';
  }
}

/// 万円表記（四捨五入, 1万未満は「1万未満」ではなく0万にしない）.
String publicDemoMoneyManYen(int yen) {
  final negative = yen < 0;
  final abs = yen.abs();
  final man = (abs / 10000).round();
  final text = man == 0 && abs > 0 ? '1万円未満' : '$man万円';
  return negative ? '−$text' : text;
}
