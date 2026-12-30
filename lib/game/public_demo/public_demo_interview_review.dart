/// 面談の振り返り（Owner指示 2026-12-30: 面談サバイバルの要素）.
///
/// 何を聞かれて何を切り抜けたかと、印象・つじつま・営業の機嫌の3つのゲージ。
/// どれも合否を決めた進行（[PublicDemoInterviewRun]）を読み替えるだけで、
/// 合否の計算には使わない。合否は手応え（合格ライン60）で決まり、案件の難し
/// さや運も含むため、ゲージはあくまで受け答えの内訳の目安.
library;

import 'public_demo_interview_game.dart';

/// 1問をどう切り抜けたか.
enum PublicDemoReviewResult {
  cleared('切り抜けた'),
  clearedWithCost('切り抜けたが減点'),
  stumbled('詰まった');

  const PublicDemoReviewResult(this.label);

  final String label;
}

/// 聞かれたこと1つ.
class PublicDemoReviewItem {
  const PublicDemoReviewItem({
    required this.question,
    required this.answer,
    required this.result,
    this.note,
  });

  final String question;
  final String answer;
  final PublicDemoReviewResult result;

  /// 理由の補足（なければ null）.
  final String? note;
}

/// ゲージ1本（0〜100）と、その理由1行.
class PublicDemoReviewGauge {
  const PublicDemoReviewGauge({
    required this.label,
    required this.value,
    required this.reason,
  });

  final String label;
  final int value;
  final String reason;
}

/// 1回の面談（上位会社面談か客先面談）の振り返り.
class PublicDemoInterviewReviewSection {
  const PublicDemoInterviewReviewSection({
    required this.title,
    required this.passed,
    required this.mainReason,
    required this.gauges,
    required this.items,
  });

  final String title;
  final bool passed;

  /// 合否を分けた主な理由（合否と同じ進行から出す）.
  final String? mainReason;
  final List<PublicDemoReviewGauge> gauges;
  final List<PublicDemoReviewItem> items;

  /// [run] は最後まで終わった進行. [padded] はスキルシートを盛って出したか、
  /// [partnerGauge] は客先面談のときの上位会社面談の手応え（不明なら null）.
  factory PublicDemoInterviewReviewSection.of(
    PublicDemoInterviewRun run, {
    bool padded = false,
    int? partnerGauge,
  }) {
    final plan = run.plan;
    return PublicDemoInterviewReviewSection(
      title: plan.partner ? '上位会社面談' : '客先面談（担当から聞いた内容）',
      passed: run.passed ?? false,
      mainReason: run.reasonFactors.firstOrNull?.text,
      gauges: [
        _impression(run),
        _consistency(run, padded: padded),
        _salesMood(run, partnerGauge: partnerGauge),
      ],
      items: [for (final turn in run.turns) _item(plan, turn)],
    );
  }

  static PublicDemoReviewItem _item(
    PublicDemoInterviewPlan plan,
    PublicDemoInterviewTurn turn,
  ) {
    final overAdjust =
        turn.move == PublicDemoInterviewMove.adjust &&
        turn.reaction.contains('単価は少し下げ');
    final result = !turn.handled
        ? PublicDemoReviewResult.stumbled
        : turn.penaltyNote != null || overAdjust
        ? PublicDemoReviewResult.clearedWithCost
        : PublicDemoReviewResult.cleared;
    final how = !plan.attended
        ? null
        : switch (turn.move) {
            PublicDemoInterviewMove.support => '社長が補足',
            PublicDemoInterviewMove.adjust => '社長が期待値を調整',
            PublicDemoInterviewMove.leave => '本人に任せた',
          };
    final why = turn.probe
        ? '盛った経歴を突っ込まれた'
        : turn.penaltyNote ?? (overAdjust ? '期待値を下げすぎて単価が下がった' : null);
    final note = [?how, ?why].join('・');
    return PublicDemoReviewItem(
      question: turn.question.text,
      answer: turn.answer,
      result: result,
      note: note.isEmpty ? null : note,
    );
  }

  static PublicDemoReviewGauge _impression(PublicDemoInterviewRun run) {
    var value = 55;
    var pleased = 0;
    var neutral = 0;
    var doubtful = 0;
    for (final turn in run.turns) {
      switch (turn.mood) {
        case PublicDemoInterviewMood.pleased:
          pleased++;
          value += 15;
        case PublicDemoInterviewMood.neutral:
          neutral++;
        case PublicDemoInterviewMood.doubtful:
          doubtful++;
          value -= 15;
      }
    }
    return PublicDemoReviewGauge(
      label: '印象',
      value: value.clamp(0, 100),
      reason: '担当の反応：好感触$pleased・ふつう$neutral・いまいち$doubtful',
    );
  }

  static PublicDemoReviewGauge _consistency(
    PublicDemoInterviewRun run, {
    required bool padded,
  }) {
    var value = 100;
    var stumbled = 0;
    var covered = 0;
    var probed = false;
    for (final turn in run.turns) {
      if (turn.probe) {
        probed = true;
        value -= 70;
      } else if (!turn.handled) {
        stumbled++;
        value -= 25;
      } else if (!turn.strong) {
        covered++;
        value -= 10;
      }
    }
    if (padded && !probed) value -= 10;
    final parts = [
      if (probed) 'スキルシートと話が合わなかった',
      if (stumbled > 0) '言葉に詰まった$stumbled問',
      if (covered > 0) '社長の支えで通した$covered問',
      if (padded && !probed) 'スキルシートは盛ったまま',
    ];
    return PublicDemoReviewGauge(
      label: 'つじつま',
      value: value.clamp(0, 100),
      reason: parts.isEmpty ? '経歴と答えは食い違わなかった' : parts.join('・'),
    );
  }

  static PublicDemoReviewGauge _salesMood(
    PublicDemoInterviewRun run, {
    required int? partnerGauge,
  }) {
    final plan = run.plan;
    if (!plan.partner) {
      // 客先面談は、上位会社の営業がどれだけ推してくれたかで決まる.
      final bonus = partnerGauge == null
          ? 0
          : PublicDemoInterviewPlan.clientBonusFor(partnerGauge);
      return PublicDemoReviewGauge(
        label: '営業の機嫌',
        value: (70 + bonus * 3).clamp(0, 100),
        reason: partnerGauge == null
            ? '上位会社の営業はいつもどおり推した'
            : bonus >= 2
            ? '上位面談の手応え$partnerGaugeで、強く推してくれた'
            : bonus <= -2
            ? '上位面談の手応え$partnerGaugeで、推しは弱め'
            : '上位面談の手応え$partnerGaugeで、いつもどおり推した',
      );
    }
    var value = 70;
    var interrupted = 0;
    var refused = false;
    var probed = false;
    var stumbled = 0;
    var supports = 0;
    for (final turn in run.turns) {
      if (turn.probe) probed = true;
      if (!turn.handled) stumbled++;
      if (!plan.attended) continue;
      if (turn.move == PublicDemoInterviewMove.support) {
        if (plan.interviewerType.refusesSupport) {
          refused = true;
          value -= 20;
        } else if (turn.strong || supports > 0) {
          interrupted++;
          value -= 15;
        }
        supports++;
      }
    }
    if (probed) value -= 45;
    if (run.rateLowered) value -= 15;
    value -= stumbled * 10;
    final parts = [
      if (probed) '盛った経歴がばれて顔をつぶした',
      if (refused) '口を挟まれるのを嫌がった',
      if (interrupted > 0) '補足の出しゃばりが気になった',
      if (run.rateLowered) '期待値を下げすぎて単価を下げた',
      if (stumbled > 0) '答えに詰まる場面があった',
    ];
    return PublicDemoReviewGauge(
      label: '営業の機嫌',
      value: value.clamp(0, 100),
      reason: parts.isEmpty ? '気持ちよく紹介できた' : parts.join('・'),
    );
  }
}

/// 単価と月給の違いの注意（単価は給料ではない）.
class PublicDemoInterviewPayNote {
  const PublicDemoInterviewPayNote({
    required this.engineerName,
    required this.monthlyRate,
    required this.monthlySalary,
    required this.monthlyLaborCost,
  });

  final String engineerName;

  /// この案件の単価（円／月）.
  final int monthlyRate;

  /// 本人の月給（円）.
  final int monthlySalary;

  /// 社会保険などを含む会社の負担（円）.
  final int monthlyLaborCost;

  PublicDemoInterviewPayNote withRate(int rate) => PublicDemoInterviewPayNote(
    engineerName: engineerName,
    monthlyRate: rate,
    monthlySalary: monthlySalary,
    monthlyLaborCost: monthlyLaborCost,
  );
}
