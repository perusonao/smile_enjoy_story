import 'public_demo_aggregate.dart';
import 'public_demo_play_mode.dart';
import 'public_demo_recruitment.dart';

/// 今年の採用目安（Owner決定 2026-12-21）.
///
/// 10年テストプレイで、ひよりの採用の案内が1年目だけで終わり、2年目以降は
/// 採用の判断が止まって4年目の採用がゼロになった。2年目以降も、ひよりが
/// 「今年の採用目安」として毎年あと何人かを案内し続ける.
///
/// 目安は社員数の3割（2〜4人）。オフィスの空きを超えず、待機の人が多い
/// 年は先に待機を減らすよう、あと0人として案内する.
class PublicDemoHiringAim {
  const PublicDemoHiringAim({
    required this.year,
    required this.aim,
    required this.hired,
    required this.waiting,
    required this.officeRoom,
  });

  /// 何年目か.
  final int year;

  /// 今年の採用目安（人）.
  final int aim;

  /// 今年すでに採用を決めた人数（まだ入社していない人を含む）.
  final int hired;

  /// いま待機中の技術者.
  final int waiting;

  /// オフィスの空き（人）.
  final int officeRoom;

  /// 待機が多い（2人以上）あいだは、採用より待機を減らすのが先.
  bool get waitingFirst => waiting >= 2;

  /// 目安まで、あと何人.
  int get remaining {
    if (waitingFirst || officeRoom <= 0) return 0;
    final left = aim - hired;
    if (left <= 0) return 0;
    return left > officeRoom ? officeRoom : left;
  }

  static const int minAim = 2;
  static const int maxAim = 4;

  /// 2年目以降だけ出す（1年目は従来の案内）.
  static bool appliesTo(PublicDemoAggregate aggregate) =>
      aggregate.state.year >= 2;

  static PublicDemoHiringAim of(PublicDemoAggregate aggregate) {
    final state = aggregate.state;
    final year = state.year;
    final first = PublicDemoCalendar.monthFor(year: year, inYear: 4);
    final last = PublicDemoCalendar.lastMonthOfYear(year);
    var hired = 0;
    for (final applicant in aggregate.workflow.applicants) {
      final offer = applicant.bindingOffer;
      if (offer == null ||
          applicant.stage == PublicDemoApplicantStage.rejected ||
          applicant.stage == PublicDemoApplicantStage.offerDeclined) {
        continue;
      }
      final month = offer.fiscalCloseId.internalMonth;
      if (month >= first && month <= last) hired++;
    }
    final people = state.engineerCount;
    final raw = (people * 3 + 9) ~/ 10;
    final aim = raw < minAim
        ? minAim
        : raw > maxAim
        ? maxAim
        : raw;
    final room = aggregate.officeStage.capacity - aggregate.officeHeadcount;
    return PublicDemoHiringAim(
      year: year,
      aim: aim,
      hired: hired,
      waiting: state.engineersWaiting,
      officeRoom: room < 0 ? 0 : room,
    );
  }

  /// ひよりの1行（「今年の採用目安」）.
  String get line {
    final base = '今年の採用目安は$aim人です（今年$hired人を決めました）。';
    if (waitingFirst) {
      return '$base待機中の人が$waiting人いるので、先に案件へ提案しましょう。';
    }
    if (officeRoom <= 0) {
      return '$baseオフィスが満員です。採用するなら先に移転しましょう。';
    }
    if (remaining <= 0) {
      return '$base目安には届きました。無理に増やさず、今の人を稼働させましょう。';
    }
    return '$baseあと$remaining人、採用を考えましょう。';
  }
}
