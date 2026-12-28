import '../../game/public_demo/public_demo_numbers.dart';
import '../../game/public_demo/public_demo_engineer_runtime.dart';
import '../../game/public_demo/public_demo_enterprise_value.dart';
import '../../game/public_demo/public_demo_sales.dart';
import '../../game/public_demo/public_demo_state.dart';
import 'frame/public_demo_departed.dart';
import 'public_demo_year_end_result_card.dart' show publicDemoYearEndMan;

/// SES YEAR-END-PHASE-1: one founding engineer's capability at company
/// founding vs. at fiscal-year end.
///
/// [engineerId] and [name] come from [publicDemoInitialEngineers] — the same
/// founding roster Issue #167's founder follow-up already treats as
/// authoritative (`publicDemoFounderEngineerIds`). [initialCapability] comes
/// from [publicDemoInitialEngineerRuntimes] (this founder's capability the
/// moment the company was founded); [currentCapability] is read from the
/// live [PublicDemoState.engineerRuntimes] at fiscal-year end. Neither value
/// is recomputed or estimated here — both are the same
/// `actualCapability` getter every other Public Demo screen already reads.
class PublicDemoFounderGrowthDisplay {
  const PublicDemoFounderGrowthDisplay({
    required this.engineerId,
    required this.name,
    required this.initialCapability,
    required this.currentCapability,
  });

  final String engineerId;
  final String name;
  final int initialCapability;
  final int currentCapability;

  /// Positive: grew since founding. Zero: unchanged. Never negative under
  /// current growth rules, but this does not assume that — it is a plain
  /// subtraction of two authoritative snapshots.
  int get capabilityDelta => currentCapability - initialCapability;
}

/// SES YEAR-END-PHASE-1 (accounting tab's existing "第1期終了" area): a
/// read-only presentation projection of the facts a completed fiscal year
/// already makes available, built once from an authoritative
/// [PublicDemoState] snapshot.
///
/// Every field here is either read verbatim from [PublicDemoState] (or the
/// existing founding-roster constants [publicDemoInitialEngineers] /
/// [publicDemoInitialEngineerRuntimes]) or is a plain arithmetic difference
/// between two such values ([cashDelta], [PublicDemoFounderGrowthDisplay
/// .capabilityDelta]). Nothing here is estimated, aggregated across months
/// the state does not retain, or otherwise fabricated — see the Year-End
/// Phase 1 implementation result report for the full authority audit this
/// class deliberately stays inside of. In particular, this class carries no
/// annual revenue, sales-activity count, crisis count, or recovery count:
/// [PublicDemoState] does not retain any of those as a year-spanning total,
/// so none of them appear here.
class PublicDemoYearEndDisplayData {
  const PublicDemoYearEndDisplayData({
    required this.startingCash,
    required this.finalCash,
    required this.finalEmployeeCount,
    required this.annualHireCount,
    required this.finalParticipatingCount,
    required this.finalWaitingCount,
    required this.founderGrowth,
    this.finalAdminCount = 1,
    this.previousYearValue,
    this.departed = const [],
  });

  /// Cash at company founding — [PublicDemoState.aprilStart]'s own `cash`,
  /// the exact same canonical constant [PublicDemoAggregate.initial] (and
  /// therefore every fresh/replayed playthrough, including the "4月から
  /// もう一度" CTA this screen offers) starts from. Not a separately tracked
  /// field: Public Demo 0.1 has exactly one starting cash value, so reading
  /// it directly here can never drift from what a replay would show.
  final int startingCash;

  /// Cash at fiscal-year end — [PublicDemoState.cash] verbatim.
  final int finalCash;

  /// Net change in cash across the fiscal year, computed for display only —
  /// [finalCash] minus [startingCash]. Never itself stored or reused as a
  /// finance authority.
  int get cashDelta => PublicDemoNumbers.diffYen(finalCash, startingCash);

  /// 年度末の社員（技術者）数 — 社員タブの「社員 N名」および
  /// 参画＋待機の合計と一致させる（[PublicDemoState.engineerCount]）.
  final int finalEmployeeCount;

  /// 総務（ひより等）の人数（[PublicDemoState.adminCount]）.
  final int finalAdminCount;

  /// 前の年の企業価値（円. 1年目、または記録がなければ null）.
  /// 年度結果の「前年比」に使う（Owner決定 2026-12-21）.
  final int? previousYearValue;

  /// Applicants hired at any point during the fiscal year —
  /// [PublicDemoState.joinedApplicantIds]'s length. That field is itself a
  /// derived projection of [PublicDemoWorkflowState]'s own
  /// `hasJoined`-applicant list (see that field's own doc), and Public Demo
  /// 0.1 only ever accepts hires once, during the May-to-June close — so
  /// this count is exactly this year's hiring total, not a running total
  /// across years.
  final int annualHireCount;

  /// Engineers assigned to a project at fiscal-year end —
  /// [PublicDemoState.engineersAssigned] verbatim.
  final int finalParticipatingCount;

  /// Engineers not on a project at fiscal-year end —
  /// [PublicDemoState.engineersWaiting] verbatim.
  final int finalWaitingCount;

  /// Founding-engineer growth, one entry per [publicDemoInitialEngineers]
  /// roster member (currently the two founders, `eng-01`/`eng-02`), in that
  /// roster's own order.
  final List<PublicDemoFounderGrowthDisplay> founderGrowth;

  /// この一年に入社した人数（年初までの累計との差. 負にはしない）.
  static int _annualHiresOf(PublicDemoState state) {
    final hires =
        state.joinedApplicantIds.length -
        (state.playMode.startHiresOf(state.year) ?? 0);
    return hires < 0 ? 0 : hires;
  }

  static int? _previousYearValueOf(PublicDemoState state) {
    final index = state.year - 2;
    final values = state.playMode.yearValues;
    if (index < 0 || index >= values.length || values[index] <= 0) return null;
    return values[index];
  }

  /// 退職の記録（2026-12-21）: この年度に退職した人（新しい順）. 退職の記録
  /// （[PublicDemoState.management] の退職）をそのまま読む. 古いセーブで
  /// 理由が無い人も、人数と月は出る.
  final List<PublicDemoDepartedData> departed;

  /// Builds this projection from the authoritative fiscal-year-end
  /// [state]. Pure and read-only — [state] is never mutated.
  factory PublicDemoYearEndDisplayData.fromPublicDemoState(
    PublicDemoState state,
  ) {
    final nameById = {
      for (final engineer in publicDemoInitialEngineers)
        engineer.id: engineer.name,
    };
    return PublicDemoYearEndDisplayData(
      // 2年目以降は、その年の4月（期首）の現金から数える.
      startingCash:
          state.playMode.startCashOf(state.year) ??
          PublicDemoState.aprilStart().cash,
      finalCash: state.cash,
      finalEmployeeCount: state.engineerCount,
      finalAdminCount: state.adminCount,
      annualHireCount: _annualHiresOf(state),
      finalParticipatingCount: state.engineersAssigned,
      finalWaitingCount: state.engineersWaiting,
      previousYearValue: _previousYearValueOf(state),
      departed: PublicDemoDepartedData.of(
        state.management,
        year: PublicDemoCalendar.yearOf(state.month),
      ),
      founderGrowth: [
        for (final baseline in publicDemoInitialEngineerRuntimes)
          PublicDemoFounderGrowthDisplay(
            engineerId: baseline.engineerId,
            name: nameById[baseline.engineerId] ?? baseline.engineerId,
            initialCapability: baseline.actualCapability,
            currentCapability:
                state.runtimeForOrNull(baseline.engineerId)?.actualCapability ??
                baseline.actualCapability,
          ),
      ],
    );
  }
}

/// A short, fact-based year-end line attributed to ひより (the existing
/// navigator character's voice already used elsewhere in Public Demo, e.g.
/// "ひよりからのご案内" dialogs) — never the HOME navigator widget/state
/// itself, which stays untouched (HOME is frozen). Every sentence here is a
/// direct restatement of a field already on [data]; nothing is invented
/// (no revenue, no sales-activity count, no crisis/recovery count) and
/// nothing here decides what shows — this only chooses which already-true
/// sentence fits.
String publicDemoYearEndHiyoriSummary(PublicDemoYearEndDisplayData data) {
  final sentences = <String>[];

  final delta = data.cashDelta;
  if (delta > 0) {
    sentences.add(
      '資金は${publicDemoYearEndMan(data.startingCash)}から${publicDemoYearEndMan(data.finalCash)}に、'
      '${publicDemoYearEndMan(delta)}増えて一年を終えました。',
    );
  } else if (delta < 0) {
    sentences.add(
      '資金は${publicDemoYearEndMan(data.startingCash)}から${publicDemoYearEndMan(data.finalCash)}に、'
      '${publicDemoYearEndMan(-delta)}減って一年を終えました。',
    );
  } else {
    sentences.add(
      '資金は${publicDemoYearEndMan(data.startingCash)}のまま、増減なく一年を終えました。',
    );
  }

  sentences.add(
    data.annualHireCount > 0
        ? 'この一年で${data.annualHireCount}名を新たに採用しました。'
        : 'この一年、新規採用はありませんでした。',
  );

  sentences.add(
    '現在、${data.finalParticipatingCount}名が案件に参画し、'
    '${data.finalWaitingCount}名が待機中です。',
  );

  final grown = data.founderGrowth.where((f) => f.capabilityDelta > 0).toList();
  if (grown.isNotEmpty) {
    final names = grown.map((f) => f.name).join('・');
    sentences.add('創業メンバーの$namesは、入社時から着実に力をつけています。');
  } else {
    sentences.add('創業メンバーの実力は、入社時からまだ大きくは変わっていません。');
  }

  return sentences.join('');
}

/// 前年比（円）. 前年の記録がなければ null.
int? publicDemoYearEndDelta(int value, int? previousYearValue) =>
    previousYearValue == null ? null : value - previousYearValue;

/// 年度結果のひよりの一言（Owner決定 2026-12-21）. 称号だけで決めず、前年比と
/// 次の称号の線までの距離で言い分ける. D でも前の年より伸びていれば励まし、
/// 苦しいと言うのは前年より下がったときだけ.
String publicDemoYearEndHiyoriLine({
  required PublicDemoCompanyTitle title,
  required int value,
  required int year,
  int? previousYearValue,
}) {
  final delta = publicDemoYearEndDelta(value, previousYearValue);
  final next = PublicDemoCompanyTitle.nextLine(value, year: year);
  final gap = next == null
      ? ''
      : '${next.$1.label}の線まであと${publicDemoYearEndMan(next.$2)}。';
  final rose = delta != null && delta > 0;
  final fell = delta != null && delta < 0;
  final trend = delta == null
      ? ''
      : rose
      ? '前年より${publicDemoYearEndMan(delta)}伸びました。'
      : fell
      ? '前年より${publicDemoYearEndMan(-delta)}下がりました。'
      : '前年と同じ水準でした。';
  switch (title) {
    case PublicDemoCompanyTitle.s:
      return rose || delta == null
          ? 'すごいです！業界で名前が出る会社になりました！'
          : 'Sを守りました。業界で名前が出る会社です。$trend';
    case PublicDemoCompanyTitle.a:
      return fell ? '頼られる会社です。$trend$gap' : '頼られる会社になれましたね。$trend$gap';
    case PublicDemoCompanyTitle.b:
      return fell ? '手堅い会社です。$trend$gap' : '手堅く伸びた一年でした。$trend$gap';
    case PublicDemoCompanyTitle.c:
      return fell ? '堅実に走り切りました。$trend$gap' : '小さくても、堅実に走り切りました。$trend$gap';
    case PublicDemoCompanyTitle.d:
      if (fell) return '苦しい一年でしたね。$trend$gap立て直しましょう。';
      if (rose) return '$trend$gap伸びています。この調子です。';
      return '$trend$gapここからが勝負です。';
  }
}
