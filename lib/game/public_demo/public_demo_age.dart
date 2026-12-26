import 'public_demo_play_mode.dart';

/// 年齢（Owner決定 2026-12-26）. 4月に年が変わると1つ上がる.
///
/// 表示と採用判断の読み物だけに使う。能力・給与・合否・成長の計算は年齢を
/// 見ない.
abstract final class PublicDemoAge {
  /// 固定キャラの1年目の年齢（佐藤 健・鈴木 葵）.
  static const Map<String, int> founders = {'eng-01': 27, 'eng-02': 25};

  /// 総務の佐倉 ひよりの1年目の年齢.
  static const int hiyori = 24;

  /// 履歴書に年齢の記載がない固定の応募者の、1年目の年齢.
  static const Map<String, int> fixedApplicants = {
    'app-01': 29,
    'app-02': 27,
    'free-template-inexperienced-01': 23,
    'free-template-experienced-01': 26,
  };

  /// どれからも分からないときの年齢（エンジニア歴に合わせる）.
  static int fallback(int experienceMonths) => 23 + experienceMonths ~/ 12;

  /// 1年目の年齢が [inYearOne] の人の、[month] 時点の年齢.
  static int at({required int inYearOne, required int month}) =>
      inYearOne + PublicDemoCalendar.yearOf(month) - 1;

  /// [month] に [age] 歳だった人の、1年目の年齢.
  static int inYearOneFrom({required int age, required int month}) =>
      age - (PublicDemoCalendar.yearOf(month) - 1);

  static final RegExp _inSummary = RegExp(r'(\d+)歳');

  /// 履歴書の1行に書かれた年齢（書かれていなければ null）.
  static int? inSummary(String summary) {
    final match = _inSummary.firstMatch(summary);
    return match == null ? null : int.parse(match.group(1)!);
  }

  /// 履歴書の1行の年齢を [age] に直す（年齢の記載がなければそのまま）.
  static String summaryAt(String summary, int age) =>
      summary.replaceFirst(_inSummary, '$age歳');
}

/// 年齢とエンジニア歴から読める「即戦力か・育てる前提か」と、面接で分かった
/// 伸びしろ（実際に成長の速さを決める値から出す。年齢からは出さない）.
abstract final class PublicDemoCareerReading {
  /// 即戦力とみなすエンジニア歴（月）.
  static const int readyMonths = 60;

  /// 履歴書から読める一言.
  static String resume({required int age, required int experienceMonths}) {
    final young = age <= 27;
    if (experienceMonths <= 0) {
      return young ? '未経験の若手（育てる前提）' : '未経験からの転身（育てる前提）';
    }
    if (experienceMonths >= readyMonths) {
      return age - experienceMonths ~/ 12 <= 22 ? '即戦力（早くから現場）' : '即戦力';
    }
    if (experienceMonths >= 36) return 'あと一歩で即戦力';
    return young ? '経験浅めの若手（育てる前提）' : '経験浅めの転身組（育てる前提）';
  }

  /// 伸びしろ。[speed] は成長の速さの倍率（成長の計算と同じ値）.
  static String growth(double speed) => speed >= 1.29
      ? '伸びしろ大'
      : speed >= 1.14
      ? '伸びしろ普通'
      : '伸びしろ小';
}
