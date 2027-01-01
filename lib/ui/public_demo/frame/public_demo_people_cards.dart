import '../../../game/public_demo/public_demo_exact_man.dart';
import 'dart:math' as math;

import '../../../game/public_demo/public_demo_settlement.dart';
import '../../../domain/models/settlement_range.dart';
import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_offer_candidate.dart';
import '../../../game/public_demo/public_demo_client_book.dart';
import '../../../game/public_demo/public_demo_position.dart';
import '../../../game/public_demo/public_demo_client_persona.dart';
import '../../../game/public_demo/public_demo_enterprise_value.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_return_day.dart';
import '../../../game/public_demo/public_demo_sales.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_guide_widgets.dart' show PublicDemoGuideGlow;
import 'public_demo_home_view.dart' show PublicDemoClientColors;
import 'public_demo_sales_decisions.dart' show PublicDemoSalesDecisions;
import 'public_demo_portraits.dart';
import 'public_demo_return_day_view.dart' show PublicDemoWorkStyleBadge;
import '../../../game/public_demo/public_demo_numbers.dart';
import '../../../game/public_demo/public_demo_money_outlook.dart';
import 'public_demo_person_name.dart';

/// 第3.5段階（見た目はモックv3）: 社員カード・候補者カード・案件カード・
/// 営業のパイプライン。顔と色が主役で、文字は1行まで。
class PublicDemoCardMetrics {
  const PublicDemoCardMetrics._();

  static const double employeeMaxHeight = 72;
  static const double employeeTileMaxHeight = 62;
  static const double candidateMaxHeight = 70;
  static const double projectMaxHeight = 90;
  static const double pipelineMaxHeight = 70;

  /// 社員タブに並べる候補者カードの上限（残りは「ほかN名」）.
  static const int candidateLimit = 2;
}

// ---------------------------------------------------------------------------
// 社員カード
// ---------------------------------------------------------------------------

class PublicDemoEmployeeCardData {
  /// 参画が決まって稼働を待つ人の居場所の言い方.
  static const String pendingPlace = '参画決定・来月から稼働';

  /// 参画が決まっている（待機ではない）.
  bool get pendingStart => place == pendingPlace;

  const PublicDemoEmployeeCardData({
    required this.engineerId,
    required this.name,
    required this.working,
    required this.rate,
    required this.laborCost,
    required this.satisfaction,
    required this.mood,
    required this.place,
    required this.ring,
    this.inSales = false,
  });

  /// 社員パラメータと配置転換: 営業へ配置転換した（人件費は営業の費用）.
  final bool inSales;

  final String engineerId;
  final String name;
  final bool working;

  /// 単価（稼働中だけ）.
  final int? rate;
  final int laborCost;
  final int satisfaction;
  final PublicDemoMoodLevel mood;

  /// 「Java業務改修」/「待機中」/「参画決定・来月から稼働」.
  final String place;
  final PublicDemoFaceRing ring;

  /// 粗利（円）: 単価−人件費（[PublicDemoNumbers.grossYen] と同じ定義）.
  int get grossProfit => PublicDemoNumbers.grossYen(rate ?? 0, laborCost);

  static List<PublicDemoEmployeeCardData> ofAll(PublicDemoAggregate aggregate) {
    final workflow = aggregate.workflow;
    final satisfaction = aggregate.satisfactionByEngineerId;
    // 粗利は上部の稼ぐ力と同じ請求の名簿・単価から出す（合計が一致する）.
    final billed = PublicDemoEnterpriseValue.billedRatesOf(
      workflow,
      month: aggregate.state.month,
    );
    final faces = {
      for (final f in PublicDemoFrameDisplay.facesOf(aggregate))
        f.engineerId: f,
    };
    return [
      for (final engineer in workflow.engineers)
        if (satisfaction.containsKey(engineer.id))
          () {
            final assignment = workflow.assignments
                .where((a) => a.engineerId == engineer.id)
                .firstOrNull;
            final inSales = PublicDemoFrameDisplay.isInSales(
              aggregate,
              engineer.id,
            );
            // 今月の請求がある人は、営業段階が何であれ稼働中として粗利を出す
            // （稼ぐ力に入っているのにカードに出ない、を防ぐ）.
            final working =
                PublicDemoFrameDisplay.isWorking(aggregate, engineer.id) ||
                (!inSales && billed.containsKey(engineer.id));
            final face = faces[engineer.id];
            final sat = satisfaction[engineer.id]!;
            final mood =
                face?.mood ??
                PublicDemoMoodLevel.of(
                  satisfaction: sat,
                  warned: aggregate.management.warningMonths.containsKey(
                    engineer.id,
                  ),
                  earlyMargin: aggregate.hiyoriEarlyMargin,
                );
            return PublicDemoEmployeeCardData(
              engineerId: engineer.id,
              name: engineer.name,
              working: working,
              rate: working && !inSales ? billed[engineer.id] : null,
              laborCost: PublicDemoFrameDisplay.laborCostOf(
                aggregate,
                engineer.id,
              ),
              satisfaction: sat,
              mood: mood,
              ring: face?.ring ?? PublicDemoFaceRing.waiting,
              inSales: PublicDemoFrameDisplay.isInSales(aggregate, engineer.id),
              place: PublicDemoFrameDisplay.isInSales(aggregate, engineer.id)
                  ? PublicDemoFrameDisplay.salesPlaceOf(aggregate, engineer.id)
                  : working && assignment != null
                  ? '${aggregate.contractPeriodRangeOf(assignment) ?? ''} '
                            '${PublicDemoSalesDecisions.assignmentTitle(aggregate, assignment)}'
                        .trim()
                  : face?.workState == PublicDemoFaceState.pending
                  ? PublicDemoEmployeeCardData.pendingPlace
                  : aggregate.isInHouseDeveloper(engineer.id)
                  ? '自社開発中（参画に出せない）'
                  : '待機中',
            );
          }(),
    ];
  }
}

Color _moodColor(PublicDemoMoodLevel mood) => switch (mood) {
  PublicDemoMoodLevel.stable => PublicDemoFacePalette.working,
  PublicDemoMoodLevel.watch => const Color(0xFFEF6C00),
  PublicDemoMoodLevel.danger => PublicDemoFacePalette.danger,
};

/// 社員1人のカード。[compact] は2列・3列で並べる小さいタイル.
class PublicDemoEmployeeCard extends StatelessWidget {
  const PublicDemoEmployeeCard({
    super.key,
    required this.data,
    this.onTap,
    this.compact = false,
  });

  final PublicDemoEmployeeCardData data;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final earning = data.working && data.rate != null;
    final money = earning ? data.grossProfit : -data.laborCost;
    final moneyColor = money >= 0
        ? PublicDemoFacePalette.working
        : PublicDemoFacePalette.danger;
    final moneyText = Text(
      publicDemoManYen(money, signed: true),
      key: earning
          ? Key('public-demo-employee-gross-${data.engineerId}')
          : Key('public-demo-employee-waiting-${data.engineerId}'),
      maxLines: 1,
      style: TextStyle(
        fontSize: compact ? 16 : 20,
        fontWeight: FontWeight.w800,
        color: moneyColor,
      ),
    );
    final moodLabel = Text(
      data.mood.label,
      key: Key(
        'public-demo-employee-mood-${data.engineerId}-${data.mood.name}',
      ),
      style: TextStyle(fontSize: 10, color: _moodColor(data.mood)),
    );
    final face = PublicDemoFace(
      personId: data.engineerId,
      mouth: data.mood.mouth,
      ring: data.ring,
      size: compact ? 40 : 50,
      showMoodBand: true,
      semanticLabel: '${data.name}（${data.mood.label}）',
    );
    final body = compact
        ? Row(
            children: [
              face,
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    PublicDemoPersonName(
                      data.name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: moneyText,
                    ),
                  ],
                ),
              ),
            ],
          )
        : Row(
            children: [
              face,
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: PublicDemoPersonName(
                            data.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(child: moodLabel),
                      ],
                    ),
                    Text(
                      data.place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 96),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      moneyText,
                      Text(
                        earning
                            ? '粗利/月(賞与別)'
                            : data.inSales || data.pendingStart
                            ? '人件費/月'
                            : '待機/月',
                        style: TextStyle(
                          fontSize: 10,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
    final danger = data.mood == PublicDemoMoodLevel.danger;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          compact
              ? PublicDemoCardMetrics.employeeTileMaxHeight
              : PublicDemoCardMetrics.employeeMaxHeight,
        ),
      ),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('public-demo-employee-card-${data.engineerId}'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 6 : 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: danger
                    ? PublicDemoFacePalette.danger
                    : scheme.outlineVariant,
                width: danger ? 2 : 1,
              ),
            ),
            child: compact
                ? Stack(
                    children: [
                      body,
                      Positioned(right: 0, top: 0, child: moodLabel),
                    ],
                  )
                : body,
          ),
        ),
      ),
    );
  }
}

/// 社員タブの表示の大きさ（Owner決定 2026-12-20）: 人数が多いほど小さくする.
///
/// 6人まではカード（顔を大きく・満足度のハート・一言）、7〜10人は
/// 顔＋名前＋状態だけの行にして、スクロールなしに収める.
enum PublicDemoPeopleDensity {
  large(80, 44),
  medium(58, 34),
  compact(30, 24);

  const PublicDemoPeopleDensity(this.height, this.face);

  /// 1枚の高さの上限.
  final double height;

  /// カードどうしの間.
  double get gap => this == compact ? 2 : 4;
  final double face;

  /// 並べる人数（社員＋総務のひより）から大きさを決める.
  static PublicDemoPeopleDensity forCount(int count) => count <= 4
      ? large
      : count <= 6
      ? medium
      : compact;
}

/// 状態バッジ（参画中は緑・待機は灰・危険は赤・総務は紫）.
class PublicDemoStatusBadge extends StatelessWidget {
  const PublicDemoStatusBadge({
    super.key,
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  /// 総務（ひより）の紫.
  static const Color generalAffairs = Color(0xFF7B1FA2);
  static const Color waitingGrey = Color(0xFF757575);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      maxLines: 1,
      style: const TextStyle(
        fontSize: 10,
        height: 1.3,
        color: Colors.white,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// 満足度のハート（5個。20ごとに1つ）.
class PublicDemoHearts extends StatelessWidget {
  const PublicDemoHearts({
    super.key,
    required this.satisfaction,
    this.size = 12,
  });

  final int satisfaction;
  final double size;

  static int filledOf(int satisfaction) =>
      (satisfaction / 20).round().clamp(0, 5);

  @override
  Widget build(BuildContext context) {
    final filled = filledOf(satisfaction);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++)
          Icon(
            i < filled ? Icons.favorite : Icons.favorite_border,
            size: size,
            color: i < filled
                ? const Color(0xFFE91E63)
                : const Color(0xFFBDBDBD),
          ),
      ],
    );
  }
}

/// 社員タブの1人（顔カード＋状態バッジ＋一言。人数が多いと行にたたむ）.
class PublicDemoEmployeeRow extends StatelessWidget {
  const PublicDemoEmployeeRow({
    super.key,
    required this.data,
    this.onTap,
    this.density = PublicDemoPeopleDensity.large,
    this.actionLabel,
  });

  final PublicDemoEmployeeCardData data;
  final VoidCallback? onTap;
  final PublicDemoPeopleDensity density;

  /// 判断が必要な人だけ: その人に実際にできる行動（「1on1する」「研修させる」…）.
  /// あれば「！」と行動ボタンを出す.
  final String? actionLabel;

  /// 1行の高さ（大きい表示）.
  static const double height = 88;

  /// 待機中を先に、次に参画決定、営業、稼働中の順に並べる.
  static List<PublicDemoEmployeeCardData> sorted(
    List<PublicDemoEmployeeCardData> employees,
  ) {
    int rank(PublicDemoEmployeeCardData e) => e.inSales
        ? 2
        : e.working
        ? 3
        : e.place == '参画決定・来月から稼働'
        ? 1
        : 0;
    return [...employees]..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  ({String label, Color color}) get _badge {
    if (data.mood == PublicDemoMoodLevel.danger) {
      return (label: '危険', color: PublicDemoFacePalette.danger);
    }
    if (data.inSales) return (label: '営業', color: const Color(0xFF1565C0));
    if (data.working) {
      return (label: '参画中', color: PublicDemoFacePalette.working);
    }
    if (data.pendingStart) {
      return (label: '参画決定', color: PublicDemoFacePalette.working);
    }
    return (label: '待機', color: PublicDemoStatusBadge.waitingGrey);
  }

  /// 一言コメント（いまの状態から）.
  String get comment => switch (data.mood) {
    PublicDemoMoodLevel.danger => '最近、つらそう…。話を聞きたい',
    PublicDemoMoodLevel.watch => '少し元気がないみたい',
    PublicDemoMoodLevel.stable =>
      data.inSales
          ? '営業でがんばっています'
          : data.working
          ? '${data.place}、順調です'
          : data.pendingStart
          ? data.place
          : '次の案件を待っています',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final earning = data.working && data.rate != null;
    final money = earning ? data.grossProfit : -data.laborCost;
    final waiting = !data.working && !data.inSales;
    final danger = data.mood == PublicDemoMoodLevel.danger;
    final needs = actionLabel != null;
    final badge = _badge;
    final compact = density == PublicDemoPeopleDensity.compact;
    final large = density == PublicDemoPeopleDensity.large;
    final face = PublicDemoFace(
      personId: data.engineerId,
      mouth: data.mood.mouth,
      ring: data.ring,
      size: density.face,
      showMoodBand: true,
      semanticLabel: '${data.name}（${data.mood.label}）',
    );
    final alert = needs
        ? Container(
            key: Key('public-demo-employee-alert-${data.engineerId}'),
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: PublicDemoFacePalette.danger,
              shape: BoxShape.circle,
            ),
            child: const Text(
              '！',
              style: TextStyle(
                fontSize: 11,
                height: 1,
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
          )
        : null;
    final nameText = Flexible(
      child: PublicDemoPersonName(
        data.name,
        style: TextStyle(
          fontSize: compact ? 13 : 14,
          height: 1.2,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    final moodKey = Key(
      'public-demo-employee-mood-${data.engineerId}-${data.mood.name}',
    );
    final Widget content;
    if (compact) {
      // 縮小表示: 顔＋名前＋状態だけ（判断が必要な人は「！」で目立たせる）.
      content = Row(
        children: [
          face,
          const SizedBox(width: 8),
          nameText,
          const SizedBox(width: 6),
          PublicDemoStatusBadge(label: badge.label, color: badge.color),
          const SizedBox(width: 4),
          // 満足度の見出しは行に出さない（テストと読み上げ用に幅0で残す）.
          SizedBox(
            width: 0,
            height: 0,
            child: Text(data.mood.label, key: moodKey),
          ),
          const Spacer(),
          ?alert,
        ],
      );
    } else {
      content = Row(
        children: [
          face,
          const SizedBox(width: 10),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 190,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        nameText,
                        const SizedBox(width: 6),
                        PublicDemoStatusBadge(
                          label: badge.label,
                          color: badge.color,
                        ),
                        const SizedBox(width: 4),
                        ?alert,
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        PublicDemoHearts(satisfaction: data.satisfaction),
                        const SizedBox(width: 4),
                        Text(
                          data.mood.label,
                          key: moodKey,
                          style: TextStyle(
                            fontSize: 10,
                            color: _moodColor(data.mood),
                          ),
                        ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        comment,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.25,
                          fontWeight: waiting ? FontWeight.w700 : null,
                          color: waiting
                              ? const Color(0xFFE65100)
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 104),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${publicDemoManYen(money, signed: true)}/月',
                      key: earning
                          ? Key('public-demo-employee-gross-${data.engineerId}')
                          : Key(
                              'public-demo-employee-waiting-${data.engineerId}',
                            ),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: large ? 16 : 14,
                        fontWeight: FontWeight.w800,
                        color: money >= 0
                            ? PublicDemoFacePalette.working
                            : PublicDemoFacePalette.danger,
                      ),
                    ),
                  ),
                  if (needs)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: SizedBox(
                        height: 26,
                        child: FilledButton(
                          key: Key(
                            'public-demo-employee-action-${data.engineerId}',
                          ),
                          onPressed: onTap,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 26),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            backgroundColor: PublicDemoFacePalette.danger,
                          ),
                          child: Text(
                            actionLabel!,
                            maxLines: 1,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                    )
                  else
                    Text(
                      earning
                          ? '粗利(賞与別)'
                          : data.inSales
                          ? '人件費'
                          : data.pendingStart
                          ? '参画決定'
                          : '待機',
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(context, density.height),
      ),
      child: Material(
        color: needs
            ? const Color(0xFFFFEBEE)
            : waiting
            ? const Color(0xFFFFF8E1)
            : scheme.surface,
        borderRadius: BorderRadius.circular(compact ? 8 : 12),
        child: InkWell(
          key: Key('public-demo-employee-card-${data.engineerId}'),
          borderRadius: BorderRadius.circular(compact ? 8 : 12),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 10,
              vertical: compact ? 3 : 6,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(compact ? 8 : 12),
              border: Border.all(
                color: danger || needs
                    ? PublicDemoFacePalette.danger
                    : scheme.outlineVariant,
                width: danger || needs ? 2 : 1,
              ),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// 社員タブの総務（佐倉ひより）の行. 状態バッジは紫.
class PublicDemoStaffRow extends StatelessWidget {
  const PublicDemoStaffRow({
    super.key,
    required this.personId,
    required this.name,
    required this.badge,
    required this.comment,
    required this.density,
    this.notice,
    this.onTap,
    this.attention = false,
    this.ageLabel,
  });

  /// 名前の後ろに出す年齢（「24歳」）.
  final String? ageLabel;

  final String personId;
  final String name;
  final String badge;
  final String comment;
  final PublicDemoPeopleDensity density;
  final VoidCallback? onTap;

  /// 来月から変わる肩書き・月給の予告. あれば一言の代わりに出す（詰めた表示
  /// では状態バッジの代わり）.
  final String? notice;

  /// 進路を選ぶなど、判断が必要なとき.
  final bool attention;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = density == PublicDemoPeopleDensity.compact;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(context, density.height),
      ),
      child: Material(
        color: attention ? const Color(0xFFFFEBEE) : const Color(0xFFF8F0FB),
        borderRadius: BorderRadius.circular(compact ? 8 : 12),
        child: InkWell(
          key: Key('public-demo-staff-row-$personId'),
          borderRadius: BorderRadius.circular(compact ? 8 : 12),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 10,
              vertical: compact ? 3 : 6,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(compact ? 8 : 12),
              border: Border.all(
                color: attention
                    ? PublicDemoFacePalette.danger
                    : PublicDemoStatusBadge.generalAffairs.withValues(
                        alpha: 0.4,
                      ),
                width: attention ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                PublicDemoFace(personId: personId, size: density.face),
                const SizedBox(width: 10),
                Expanded(
                  child: compact
                      ? Row(
                          children: [
                            Flexible(
                              child: PublicDemoPersonName(
                                name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (ageLabel case final age?) ...[
                              const SizedBox(width: 4),
                              Text(age, style: const TextStyle(fontSize: 11)),
                            ],
                            const SizedBox(width: 6),
                            if (notice case final text?)
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    text,
                                    key: const Key(
                                      'public-demo-staff-row-notice',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              )
                            else
                              PublicDemoStatusBadge(
                                label: badge,
                                color: PublicDemoStatusBadge.generalAffairs,
                              ),
                          ],
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: 220,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: PublicDemoPersonName(
                                        name,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    if (ageLabel case final age?) ...[
                                      const SizedBox(width: 4),
                                      Text(
                                        age,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ],
                                    const SizedBox(width: 6),
                                    PublicDemoStatusBadge(
                                      label: badge,
                                      color:
                                          PublicDemoStatusBadge.generalAffairs,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  notice ?? comment,
                                  key: notice == null
                                      ? null
                                      : const Key(
                                          'public-demo-staff-row-notice',
                                        ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    height: 1.25,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
                if (attention)
                  Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: PublicDemoFacePalette.danger,
                      shape: BoxShape.circle,
                    ),
                    child: const Text(
                      '！',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1,
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// プレイ検証の指摘6: 社員タブの下の空き（空白帯）に出す「今月の人件費」.
/// 大きな数字は人件費の合計、内訳は稼働中の粗利と待機中の人件費.
class PublicDemoPeopleCostPanel extends StatelessWidget {
  const PublicDemoPeopleCostPanel({
    super.key,
    required this.employees,
    this.accountingLabor,
    this.accountingLaborParts = const [],
  });

  final List<PublicDemoEmployeeCardData> employees;

  /// 会計タブの今月の人件費（円）。社員の内訳と差があれば理由を1行添える.
  final int? accountingLabor;

  /// 差の中身（社員以外の人件費。名前と金額）.
  final List<PublicDemoMoneyShare> accountingLaborParts;

  static const double minHeight = 70;

  @override
  Widget build(BuildContext context) => PublicDemoNoIntrinsicHeight(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
        // 見出しと3つの数字（文字の大きさ設定に合わせて見積もる）.
        // 数字は1人ずつの表示（万円に四捨五入）の合計に揃える（2026-12-20:
        // 35＋29＝64なのに合計63と出ていた）.
        int man(int yen) => PublicDemoNumbers.man(yen);
        var laborMan = 0;
        for (final e in employees) {
          laborMan += man(e.laborCost);
        }
        // 合計は会計（今月の収支）の人件費と同じ値。内訳は「社員」とそれ以外で、
        // 足すと合計になる（テストプレイ 2026-12-24 夜: 合計が画面で違った）.
        final totalMan = accountingLabor == null
            ? laborMan
            : man(accountingLabor!);
        final staffMan =
            totalMan -
            accountingLaborParts.fold<int>(0, (a, p) => a + man(p.amount));
        // 1人ずつの表示は、足すと「社員」の合計になるよう丸める（丸めは合計側に
        // 合わせる。2026-12-25: 個人の合計と内訳が1万円ずれた）.
        final shownMan = PublicDemoNumbers.apportionMan([
          for (final e in employees) e.laborCost,
        ], staffMan);
        final manById = {
          for (var i = 0; i < employees.length; i++)
            employees[i].engineerId: shownMan[i],
        };
        var waitingMan = 0, grossMan = 0;
        for (final e in employees) {
          if (e.working && e.rate != null) {
            // 粗利は社員カード・上部の稼ぐ力と同じ値（単価と人件費を万円に
            // してから引く）。下の棒の丸め合わせを持ち込むと1万円ずれた.
            grossMan += PublicDemoNumbers.man(e.grossProfit);
          } else if (!e.pendingStart) {
            // 参画が決まった人は待機の人件費に数えない（2026-12-26）.
            waitingMan += manById[e.engineerId]!;
          }
        }
        final note = totalMan == laborMan && accountingLaborParts.isEmpty
            ? null
            : '内訳：社員$staffMan万'
                  '${[for (final p in accountingLaborParts) '・${p.name}${man(p.amount)}万'].join()}';
        final headerHeight = (104.0 + (note == null ? 0 : 44)) * textScale;
        if (constraints.maxHeight < headerHeight || employees.isEmpty) {
          return const SizedBox.shrink();
        }
        final scheme = Theme.of(context).colorScheme;
        final labor = totalMan * 10000;
        final waitingLabor = waitingMan * 10000;
        final gross = grossMan * 10000;
        Widget figure(String label, String value, Color color, Key key) =>
            Expanded(
              child: Padding(
                // 隣の数字とくっつかないように右に少し空ける.
                padding: const EdgeInsets.only(right: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        key: key,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
        // 1人ずつの人件費の棒（緑＝稼働中、灰＝待機中）. 入る行数だけ出す.
        final rowHeight = math.max(26.0, 18.0 * textScale);
        final rows = ((constraints.maxHeight - headerHeight) / rowHeight)
            .floor()
            .clamp(0, employees.length);
        final sorted = [...employees]
          ..sort((a, b) => b.laborCost.compareTo(a.laborCost));
        // 入りきらないときは、最後の行を「ほかN人」の合計にする（棒が黙って
        // 消えると、見える行を足しても合計にならなかった）.
        final shownRows = rows < sorted.length
            ? math.max(0, rows - 1)
            : sorted.length;
        final hidden = sorted.sublist(shownRows);
        final hiddenMan = hidden.fold<int>(
          0,
          (a, e) => a + manById[e.engineerId]!,
        );
        final maxCost = sorted.isEmpty
            ? 1
            : math.max(1, sorted.first.laborCost);
        Widget personBar(PublicDemoEmployeeCardData e) => SizedBox(
          height: rowHeight,
          child: Row(
            key: Key('public-demo-people-cost-row-${e.engineerId}'),
            children: [
              PublicDemoFace(
                personId: e.engineerId,
                mouth: e.mood.mouth,
                ring: e.ring,
                size: 22,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, bar) => Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: bar.maxWidth * e.laborCost / maxCost,
                      height: 10,
                      decoration: BoxDecoration(
                        color: e.working
                            ? PublicDemoFacePalette.working
                            : PublicDemoFacePalette.waiting,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 52,
                child: Text(
                  '${manById[e.engineerId]}万円',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        );
        return Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 6),
            child: Container(
              key: const Key('public-demo-people-cost'),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '今月の人件費',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      figure(
                        '合計',
                        publicDemoManYen(labor),
                        scheme.onSurface,
                        const Key('public-demo-people-cost-total'),
                      ),
                      figure(
                        '稼働の粗利(賞与別)',
                        publicDemoManYen(gross, signed: true),
                        gross >= 0
                            ? PublicDemoFacePalette.working
                            : PublicDemoFacePalette.danger,
                        const Key('public-demo-people-cost-gross'),
                      ),
                      figure(
                        '待機の人件費',
                        publicDemoManYen(-waitingLabor),
                        waitingLabor > 0
                            ? PublicDemoFacePalette.danger
                            : scheme.outline,
                        const Key('public-demo-people-cost-waiting'),
                      ),
                    ],
                  ),
                  if (note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        note,
                        key: const Key('public-demo-people-cost-diff-note'),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.3,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (rows > 0) ...[
                    const SizedBox(height: 4),
                    for (final e in sorted.take(shownRows)) personBar(e),
                    if (hidden.isNotEmpty)
                      SizedBox(
                        height: rowHeight,
                        child: Row(
                          key: const Key('public-demo-people-cost-rest'),
                          children: [
                            Expanded(
                              child: Text(
                                'ほか${hidden.length}人',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Text(
                              '$hiddenMan万円',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------------
// 候補者カード
// ---------------------------------------------------------------------------

class PublicDemoCandidateCardData {
  const PublicDemoCandidateCardData({
    required this.applicantId,
    required this.name,
    required this.salary,
    required this.rateRange,
    required this.stage,
    this.referrerName,
  });

  final String applicantId;
  final String name;
  final int salary;

  /// 入社前提案で狙える単価の幅（円/月）. 出せる案件がなければ null.
  final (int, int)? rateRange;
  final PublicDemoApplicantStage stage;

  /// 社員の紹介で来た人なら、紹介した社員の名前.
  final String? referrerName;

  static const stages = {
    PublicDemoApplicantStage.applied,
    PublicDemoApplicantStage.resumeReviewed,
    PublicDemoApplicantStage.interviewed,
  };

  bool get interviewed => stage == PublicDemoApplicantStage.interviewed;

  static List<PublicDemoCandidateCardData> ofAll(
    PublicDemoAggregate aggregate,
  ) {
    final hired = {for (final e in aggregate.workflow.engineers) e.id};
    return [
      for (final applicant in aggregate.workflow.applicants)
        if (stages.contains(applicant.stage) && !hired.contains(applicant.id))
          PublicDemoCandidateCardData(
            applicantId: applicant.id,
            name: applicant.name,
            salary: applicant.requestedMonthlySalary,
            rateRange: aggregate.preEntryRateRangeFor(applicant.id),
            stage: applicant.stage,
            referrerName: aggregate.referrerNameOf(applicant.id),
          ),
    ];
  }
}

class PublicDemoCandidateCard extends StatelessWidget {
  const PublicDemoCandidateCard({
    super.key,
    required this.data,
    required this.onDecide,
    this.onOpen,
    this.glow = false,
  });

  /// 1年目のガイドが「面接する」を指しているか.
  final bool glow;

  final PublicDemoCandidateCardData data;

  /// 判断シート（面接する／採用する）を開く。null は行動切れ.
  final VoidCallback? onDecide;

  /// カードを押したとき: 履歴書シートを開く（Owner決定 2026-12-18）.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoCardMetrics.candidateMaxHeight,
        ),
      ),
      child: Semantics(
        button: onOpen != null,
        label: onOpen == null ? null : '${data.name}の履歴書を見る',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: Container(
            key: Key('public-demo-candidate-card-${data.applicantId}'),
            padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: PublicDemoFacePalette.pending,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                PublicDemoFace(
                  personId: data.applicantId,
                  ring: PublicDemoFaceRing.pending,
                  size: 40,
                  semanticLabel: '応募者 ${data.name}',
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      PublicDemoPersonName(
                        data.name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      // 「希望37万円」の円まで必ず見せる（はみ出すときは縮める）.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '希望',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              TextSpan(
                                text: publicDemoExactManYen(data.salary),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (data.referrerName case final referrer?)
                                TextSpan(
                                  text: '　$referrerさんの紹介',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: scheme.primary,
                                  ),
                                ),
                            ],
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                PublicDemoGuideGlow(
                  active: glow,
                  radius: 20,
                  child: SizedBox(
                    height: 40,
                    child: FilledButton(
                      key: Key(
                        'public-demo-candidate-interview-${data.applicantId}',
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: onDecide,
                      child: Text(
                        data.interviewed ? '採用を決める' : '面接する',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 案件カード
// ---------------------------------------------------------------------------

class PublicDemoProjectCardData {
  const PublicDemoProjectCardData({
    required this.projectId,
    required this.clientId,
    required this.title,
    this.clientName = '',
    required this.contact,
    required this.rateBand,
    required this.fitSymbol,
    required this.staffIds,
    required this.staffable,
    required this.gap,
    this.condition,
    this.staffMouths = const {},
    this.workStyle,
    this.fieldLabel = '',
    this.fitMargin,
    this.settlement,
  });

  /// 精算幅（単価の横に出す）.
  final SettlementRange? settlement;

  /// [fitSymbol] を決めた人の、経験と案件の条件の差（「余裕1年」など）.
  final String? fitMargin;

  /// 帰社日（2026-12-17）: 案件の勤務形態（出社／ハイブリッド／リモート）.
  final PublicDemoWorkStyle? workStyle;

  /// 分野（2026-12-20）: 「金融」「製造業」など.
  final String fieldLabel;

  /// 一番通りやすい人の経験と、案件の条件（「Java 3年（求める経験4年）」）.
  final String? condition;

  /// 出せる人の満足度（顔の口と色帯）.
  final Map<String, PublicDemoMouth> staffMouths;

  final String projectId;
  final String clientId;
  final String title;

  /// 客先の会社名（同じ案件名が並ぶときの見分け）.
  final String clientName;

  /// 客先担当（「藤原 沙織」）.
  final String contact;
  final String rateBand;

  /// ◎ / ○ / △（出せる人の中で一番合う人）.
  final String fitSymbol;

  /// 出せる人の id（顔で出す）.
  final List<String> staffIds;
  final bool staffable;

  /// 不足条件（出せない案件だけ）.
  final String? gap;

  Color get clientColor => PublicDemoClientColors.of(clientId);

  static String rateBandFor(int rate) {
    final low = (rate ~/ 50000) * 5;
    return '$low〜${low + 5}万円';
  }

  static List<PublicDemoProjectCardData> ofMonth(
    PublicDemoAggregate aggregate,
  ) {
    final state = aggregate.state;
    // 出せる人＝待機中で、まだどこにも提案していない人.
    final idle = {
      for (final e in PublicDemoSalesDecisions.idleEngineers(aggregate)) e.id,
    };
    final engineers = [
      for (final e in aggregate.availableEngineersForMatching)
        if (idle.contains(e.id)) e,
    ];
    final mouths = {
      for (final f in PublicDemoFrameDisplay.facesOf(aggregate))
        f.engineerId: f.mood.mouth,
    };
    // 受注済みの案件は、もう出せない（営業タブに「今出せる人なし」で残さない）.
    final takenProjectIds = <String>{
      for (final c in aggregate.offerCandidates)
        if (c.stage == PublicDemoOfferCandidateStage.ordered &&
            aggregate.orderedOfferCandidateProjectIdFor(c.engineerId) ==
                c.projectId)
          c.projectId,
    };
    return [
      for (final candidate in aggregate.projectCandidatesForMonth(state.month))
        if (!takenProjectIds.contains(candidate.id))
          () {
            // 序盤の選択肢を絞る（2026-12-16）: 力や相性の点数ではなく、
            // 経験・技術と案件の条件の差（「Java 3年（求める経験4年）」）で示す.
            final fits = <(String, PublicDemoOfferFit)>[
              for (final engineer in engineers)
                if (aggregate.offerFitFor(engineer.id, candidate.id)
                    case final fit?)
                  (engineer.id, fit),
            ]..sort((a, b) => b.$2.chance.compareTo(a.$2.chance));
            final able = [
              for (final fit in fits)
                if (aggregate.proposalBlockReason(fit.$1, candidate.id) == null)
                  fit,
            ];
            final best = able.firstOrNull;
            final blockReason = fits.isEmpty
                ? null
                : aggregate.proposalBlockReason(fits.first.$1, candidate.id);
            final persona = PublicDemoClientPersona.forClientId(
              candidate.client.id,
            );
            final parsed = PublicDemoClientBook.parseId(candidate.id);
            final trust = parsed == null
                ? null
                : aggregate.clientBook.trustOf(parsed.clientId);
            return PublicDemoProjectCardData(
              projectId: candidate.id,
              clientId: candidate.client.id,
              title: candidate.title,
              clientName: trust == null
                  ? candidate.clientName
                  : '${candidate.clientName}・${trust.label}',
              contact: persona == null
                  ? candidate.clientName
                  : aggregate.contactNameOf(candidate.client.id),
              // 募集ポジションが単価帯の主軸（2026-12-20）: 「SE／単価70万円」.
              rateBand:
                  PublicDemoPosition.lineFor(
                    aggregate.quotedRateOf(candidate.id, candidate.monthlyRate),
                    position: PublicDemoClientBook.positionFor(
                      candidate.id,
                      candidate.monthlyRate,
                    ),
                  ) +
                  aggregate.rateNewsTagOf(candidate.id),
              settlement: candidate.project.settlementRange,
              fieldLabel: PublicDemoField.label(candidate.project.industry),
              workStyle: PublicDemoWorkStyle.of(candidate.project.remotePolicy),
              fitSymbol: best == null ? '－' : _outlookSymbol(best.$2.outlook),
              fitMargin: best == null
                  ? null
                  : PublicDemoSalesDecisions.matchMargin(best.$2),
              condition: best == null
                  ? null
                  : _conditionWithNote(best.$2) +
                        (best.$2.workFit == null ||
                                best.$2.workFit == PublicDemoWorkFit.ok
                            ? ''
                            : '・${best.$2.workMatchShort!.substring(0, 3)}'),
              staffable: able.isNotEmpty,
              staffIds: [for (final fit in able.take(3)) fit.$1],
              staffMouths: {
                for (final fit in able.take(3))
                  if (mouths[fit.$1] case final mouth?) fit.$1: mouth,
              },
              gap: able.isNotEmpty
                  ? null
                  : engineers.isEmpty
                  ? '今は提案不可'
                  : blockReason ?? '今月は提案不可',
            );
          }(),
    ];
  }

  /// レイアウトレビュー: 必要スキルの補足。「Java 3年（求める経験4年・
  /// 1年不足）」のように、足りるか足りないかを添える.
  static String _conditionWithNote(PublicDemoOfferFit fit) {
    final line = fit.conditionLine;
    if (!fit.holdsLanguage || !line.endsWith('）')) return line;
    final note = fit.shortMonths > 0
        ? '${PublicDemoClientBook.yearsLabel(fit.shortMonths)}不足'
        : '足りている';
    return '${line.substring(0, line.length - 1)}・$note）';
  }

  static String _outlookSymbol(PublicDemoOfferOutlook outlook) =>
      switch (outlook) {
        PublicDemoOfferOutlook.high => '◎',
        PublicDemoOfferOutlook.medium => '○',
        PublicDemoOfferOutlook.low => '△',
      };
}

/// 公開版4〜9月検証: 案件カードの「相性」の記号の凡例（営業タブの見出しの右）.
/// 相性は客先面談の通りやすさ（いま出せる人のうち一番合う人で見る）.
class PublicDemoFitLegend extends StatelessWidget {
  const PublicDemoFitLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    TextSpan mark(String symbol, String word, Color color) => TextSpan(
      children: [
        TextSpan(
          text: symbol,
          style: TextStyle(fontWeight: FontWeight.w800, color: color),
        ),
        TextSpan(text: '$word '),
      ],
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: '見込み '),
            mark('◎', '高', PublicDemoFacePalette.working),
            mark('○', '中', const Color(0xFFEF6C00)),
            mark('△', '低', PublicDemoFacePalette.danger),
            // カードの「－」: 今出せる人がいない（記号の意味を揃える）.
            mark('－', '提案不可', scheme.onSurfaceVariant),
          ],
        ),
        key: const Key('public-demo-fit-legend'),
        maxLines: 1,
        style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
      ),
    );
  }
}

class PublicDemoProjectCard extends StatelessWidget {
  const PublicDemoProjectCard({
    super.key,
    required this.data,
    this.onTap,
    this.highlighted = false,
  });

  final PublicDemoProjectCardData data;
  final VoidCallback? onTap;

  /// ホームの「次にやること」から来た案件（橙の縁）.
  final bool highlighted;

  /// 赤い札の文. 満員は「枠満員：佐藤 健・鈴木 葵」の形にして、埋めている
  /// 人の名前を全部残す（会社名はカードの見出しにある）. ほかは最初の1文.
  static String _gapLabel(String reason) {
    final full = RegExp(
      r'(取引先枠は満員|募集は満員)：今\d+人／上限\d+人（([^（）]+)）',
    ).firstMatch(reason);
    if (full != null) {
      final head = full.group(1) == '募集は満員' ? '募集満員' : '枠満員';
      return '$head：${full.group(2)}';
    }
    return reason.split('。').first;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const orange = Color(0xFFEF6C00);
    final fitColor = switch (data.fitSymbol) {
      '◎' => PublicDemoFacePalette.working,
      '○' => orange,
      _ => PublicDemoFacePalette.danger,
    };
    Widget chip(String text, {Color? color, Key? key}) => Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color ?? scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: color == null ? FontWeight.w400 : FontWeight.w700,
          color: color == null ? null : Colors.white,
        ),
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoCardMetrics.projectMaxHeight,
        ),
      ),
      // 押すと判断シートが開くのでボタンとして読み上げる。ホームの
      // 「次にやること」から来た案件は「おすすめの案件」と先に読む.
      child: Semantics(
        button: true,
        label: highlighted ? 'おすすめの案件' : null,
        child: Material(
          color: highlighted ? const Color(0xFFFFF3E0) : scheme.surface,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('public-demo-project-card-${data.projectId}'),
            onTap: onTap,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: highlighted ? orange : scheme.outlineVariant,
                  width: highlighted ? 3 : 1,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    key: Key('public-demo-project-color-${data.projectId}'),
                    width: 8,
                    color: data.clientColor,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 5, 4, 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Owner実プレイ指摘: 同じ案件名が並んでも客先で見分ける.
                          // 客先名を省略しない（長いときは縮めて1行に収める）.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text.rich(
                              TextSpan(
                                text: data.title,
                                children: [
                                  if (data.clientName.isNotEmpty)
                                    TextSpan(
                                      text: '  客先 ${data.clientName}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w400,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                              key: Key(
                                'public-demo-project-title-${data.projectId}',
                              ),
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          // 単価の横に精算幅。行の幅を全部使い、読める大きさを保つ.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text.rich(
                              TextSpan(
                                text: data.rateBand,
                                children: [
                                  if (data.settlement case final range?)
                                    TextSpan(
                                      text: PublicDemoSettlement.suffix(range),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.black87,
                                      ),
                                    ),
                                ],
                              ),
                              key: Key(
                                'public-demo-project-rate-${data.projectId}',
                              ),
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: data.clientColor,
                                height: 1.2,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              if (data.staffable)
                                for (final id in data.staffIds)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 3),
                                    child: PublicDemoFace(
                                      key: Key(
                                        'public-demo-project-staff-${data.projectId}-$id',
                                      ),
                                      personId: id,
                                      ring: PublicDemoFaceRing.waiting,
                                      mouth:
                                          data.staffMouths[id] ??
                                          PublicDemoMouth.smile,
                                      // プレイ検証の指摘6: 顔を大きく、満足度の帯を付ける.
                                      size: 26,
                                      showMoodBand: true,
                                    ),
                                  )
                              else
                                const SizedBox.shrink(),
                              // 条件の札の下に、分野と勤務形態を重ねる（単価の
                              // 行は精算幅に譲る）.
                              const SizedBox(width: 4),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // 出せない理由を1つの赤いバッジにまとめる.
                                    // 名前は切らず、入らないときは縮める.
                                    if (!data.staffable)
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: chip(
                                          _gapLabel(data.gap ?? '今月は提案不可'),
                                          color: PublicDemoFacePalette.danger,
                                          key: Key(
                                            'public-demo-project-short-${data.projectId}',
                                          ),
                                        ),
                                      ),
                                    if (data.staffable)
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: chip(
                                          data.condition ??
                                              '担当：${data.contact}',
                                          key: Key(
                                            'public-demo-project-contact-${data.projectId}',
                                          ),
                                        ),
                                      ),
                                    // 文字を大きくしても収まるように、行ごと縮める.
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (data.fieldLabel.isNotEmpty) ...[
                                            Text(
                                              data.fieldLabel,
                                              key: Key(
                                                'public-demo-project-field-${data.projectId}',
                                              ),
                                              maxLines: 1,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                          ],
                                          // 帰社日（2026-12-17）: 勤務形態を色の札で出す.
                                          if (data.workStyle case final style?)
                                            PublicDemoWorkStyleBadge(
                                              key: Key(
                                                'public-demo-project-style-${data.projectId}',
                                              ),
                                              style: style,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  // ART-25: 客先の担当者の顔（客先の色で縁取る）.
                  if (PublicDemoPortraits.forPersonId(data.clientId) != null)
                    Center(
                      child: PublicDemoFace(
                        key: Key(
                          'public-demo-project-contact-face-${data.projectId}',
                        ),
                        personId: data.clientId,
                        ringColor: data.clientColor,
                        size: 34,
                        semanticLabel: data.contact,
                      ),
                    ),
                  SizedBox(
                    width: 48,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '見込み',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          data.fitSymbol,
                          key: Key('public-demo-project-fit-${data.projectId}'),
                          style: TextStyle(
                            fontSize: 28,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            color: fitColor,
                          ),
                        ),
                        if (data.fitMargin case final margin?)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              margin,
                              key: Key(
                                'public-demo-project-margin-${data.projectId}',
                              ),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.1,
                                fontWeight: FontWeight.w700,
                                color: fitColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 進行中の営業（人ごとの行: 提案中 › 客先面談 › 参画決定）
// ---------------------------------------------------------------------------

/// Owner実プレイ指摘: 上位会社面談と客先面談を分けて出し、受注が決まった人は
/// 「結果待ち」ではなく「参画決定」に進める.
enum PublicDemoSalesPhase {
  proposing('提案中', '次：上位会社面談'),
  clientInterview('客先面談', '上位会社面談は合格'),
  joined('参画決定', '来月から稼働'),

  /// プレイ検証の指摘10: 案件で働いている人も営業タブで参画中と分かるように
  /// 並べる（進行中が空の箱だけにならない）.
  working('参画中', '案件で稼働中');

  bool get isSelling => this != working;

  const PublicDemoSalesPhase(this.label, this.note);
  final String label;
  final String note;

  /// Internal stage → displayed phase (null: not in the pipeline).
  static PublicDemoSalesPhase? ofEngineer(PublicDemoSalesStage stage) =>
      switch (stage) {
        PublicDemoSalesStage.introduced => proposing,
        PublicDemoSalesStage.partnerInterviewPassed => clientInterview,
        PublicDemoSalesStage.clientInterviewPassed ||
        PublicDemoSalesStage.ordered => joined,
        _ => null,
      };

  static PublicDemoSalesPhase? ofApplicant(PublicDemoApplicantStage stage) =>
      switch (stage) {
        PublicDemoApplicantStage.preEntryIntroduced => proposing,
        PublicDemoApplicantStage.preEntryPartnerPassed => clientInterview,
        PublicDemoApplicantStage.preEntryClientPassed ||
        PublicDemoApplicantStage.juneOrdered => joined,
        _ => null,
      };

  /// 進行中の人ごとの行（同じ人・複数人の並行を1行ずつ）.
  static List<PublicDemoSalesRow> of(PublicDemoAggregate aggregate) {
    final rows = <PublicDemoSalesRow>[];
    final workingRows = <PublicDemoSalesRow>[];
    for (final engineer in aggregate.workflow.engineers) {
      if (PublicDemoFrameDisplay.isWorking(aggregate, engineer.id)) {
        final assignment = aggregate.workflow.assignments
            .where((a) => a.engineerId == engineer.id)
            .firstOrNull;
        workingRows.add(
          PublicDemoSalesRow(
            personId: engineer.id,
            name: engineer.name,
            phase: working,
            projectTitle:
                PublicDemoFrameDisplay.isInSales(aggregate, engineer.id)
                ? PublicDemoFrameDisplay.salesPlaceOf(aggregate, engineer.id)
                : assignment == null
                ? null
                : [
                    ?aggregate.contractPeriodRangeOf(assignment),
                    PublicDemoSalesDecisions.assignmentTitle(
                      aggregate,
                      assignment,
                    ),
                  ].join(' '),
          ),
        );
        continue;
      }
      if (PublicDemoFrameDisplay.isReleased(aggregate, engineer.id)) continue;
      final phase = ofEngineer(engineer.stage);
      if (phase == null) continue;
      final proposal = aggregate.matchingProposalFor(engineer.id);
      final project = proposal == null
          ? null
          : PublicDemoSalesDecisions.projectById(aggregate, proposal.projectId);
      final assignment = aggregate.workflow.assignments
          .where((a) => a.engineerId == engineer.id)
          .firstOrNull;
      rows.add(
        PublicDemoSalesRow(
          personId: engineer.id,
          name: engineer.name,
          phase: phase,
          projectTitle:
              project?.title ??
              (assignment == null
                  ? null
                  : PublicDemoSalesDecisions.assignmentTitle(
                      aggregate,
                      assignment,
                    )),
          clientName: project?.clientName,
        ),
      );
    }
    final hiredIds = {for (final e in aggregate.workflow.engineers) e.id};
    for (final applicant in aggregate.workflow.applicants) {
      // 採用済みの人は社員側で数える（応募者側の段階は古いまま残る）。
      if (hiredIds.contains(applicant.id)) continue;
      final phase = ofApplicant(applicant.stage);
      if (phase == null) continue;
      rows.add(
        PublicDemoSalesRow(
          personId: applicant.id,
          name: applicant.name,
          phase: phase,
          documentOnly: true,
          projectTitle: applicant.preEntryProjectId == null
              ? '入社前の営業'
              : PublicDemoSalesDecisions.projectById(
                      aggregate,
                      applicant.preEntryProjectId!,
                    )?.title ??
                    '入社前の営業',
        ),
      );
    }
    // 営業中の人を先に、参画中の人をあとに並べる.
    return [...rows, ...workingRows];
  }
}

class PublicDemoSalesRow {
  const PublicDemoSalesRow({
    required this.personId,
    required this.name,
    required this.phase,
    this.projectTitle,
    this.clientName,
    this.documentOnly = false,
  });

  final String personId;
  final String name;
  final PublicDemoSalesPhase phase;
  final String? projectTitle;
  final String? clientName;

  /// 入社前の提案の人（面談なし・書類選考のみ、Owner指示 2027-01-01）.
  final bool documentOnly;

  String get label => documentOnly && phase == PublicDemoSalesPhase.clientInterview
      ? '書類選考'
      : phase.label;

  String get note => !documentOnly
      ? phase.note
      : switch (phase) {
          PublicDemoSalesPhase.proposing => '次：上位会社の書類選考',
          PublicDemoSalesPhase.clientInterview => '上位会社の書類選考は合格',
          _ => phase.note,
        };
}

class PublicDemoSalesPipeline extends StatelessWidget {
  const PublicDemoSalesPipeline({super.key, required this.rows});

  final List<PublicDemoSalesRow> rows;

  static const double rowHeight = 30;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxHeight = publicDemoScaledMaxHeight(
      context,
      PublicDemoCardMetrics.pipelineMaxHeight,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final perRow = rowHeight * textScale;
    final capacity = math.max(1, ((maxHeight - 8) / perRow).floor());
    // 参画中の人は1行にまとめる（営業中の行を押し出さない）.
    final selling = [
      for (final r in rows)
        if (r.phase.isSelling) r,
    ];
    final working = [
      for (final r in rows)
        if (!r.phase.isSelling) r,
    ];
    final sellingCapacity = math.max(
      1,
      capacity - (working.isEmpty || selling.isEmpty ? 0 : 1),
    );
    final shown = selling.take(sellingCapacity).toList();
    // 入りきらない営業は、最後の行の右に「ほかN件」と添える.
    final hidden = selling.length - shown.length;
    return Container(
      key: const Key('public-demo-sales-pipeline'),
      constraints: BoxConstraints(maxHeight: maxHeight),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: rows.isEmpty
            ? scheme.surfaceContainerLow
            : const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(10),
      ),
      child: rows.isEmpty
          ? SizedBox(
              height: perRow,
              child: Center(
                child: Text(
                  '進行中の営業はありません。待機中の人を案件に提案すると、ここに並びます',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: scheme.outline),
                ),
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (index, row) in shown.indexed)
                  _row(
                    context,
                    row,
                    perRow,
                    more: index == shown.length - 1 ? hidden : 0,
                  ),
                if (working.isNotEmpty) _workingRow(context, working, perRow),
              ],
            ),
    );
  }

  /// 参画中の人を1行にまとめる: 「参画中」チップ＋顔＋名前（多いときは人数）.
  Widget _workingRow(
    BuildContext context,
    List<PublicDemoSalesRow> working,
    double height,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final faces = working.take(4).toList();
    final names = working.length == 1
        ? '${working.single.name}　${working.single.projectTitle ?? PublicDemoSalesPhase.working.note}'
        : '${working.map((r) => r.name.split(RegExp(r'\s')).first).join('・')}　${working.length}人';
    return SizedBox(
      key: const Key('public-demo-sales-phase-working'),
      height: height,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: PublicDemoFacePalette.working,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '参画中',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 6),
          for (final row in faces)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: PublicDemoFace(
                key: Key('public-demo-sales-phase-working-${row.personId}'),
                personId: row.personId,
                ring: PublicDemoFaceRing.working,
                size: 22,
                semanticLabel: '${row.name}（参画中）',
              ),
            ),
          const SizedBox(width: 4),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                names,
                maxLines: 1,
                style: TextStyle(fontSize: 12, color: scheme.onSurface),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    PublicDemoSalesRow row,
    double height, {
    int more = 0,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (row.phase) {
      PublicDemoSalesPhase.proposing => const Color(0xFFEF6C00),
      PublicDemoSalesPhase.clientInterview => const Color(0xFF1565C0),
      PublicDemoSalesPhase.joined => const Color(0xFF00897B),
      PublicDemoSalesPhase.working => PublicDemoFacePalette.working,
    };
    final project = [
      if (row.projectTitle case final title?) title,
      if (row.clientName case final client?) '客先 $client',
    ].join('・');
    return SizedBox(
      key: Key('public-demo-sales-phase-${row.phase.name}-${row.personId}'),
      height: height,
      child: Row(
        children: [
          PublicDemoFace(
            personId: row.personId,
            ring: switch (row.phase) {
              PublicDemoSalesPhase.joined => PublicDemoFaceRing.pending,
              PublicDemoSalesPhase.working => PublicDemoFaceRing.working,
              _ => PublicDemoFaceRing.waiting,
            },
            size: 24,
            semanticLabel: '${row.name}（${row.label}）',
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              row.label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            // 客先名は省略しない. 入りきらないときは案件名を外し、それでも
            // 長ければ縮めて1行に収める.
            child: LayoutBuilder(
              builder: (context, constraints) {
                final style = TextStyle(fontSize: 12, color: scheme.onSurface);
                final short = [
                  row.name,
                  if (row.clientName case final client?)
                    '客先 $client'
                  else if (project.isEmpty)
                    row.note
                  else
                    project,
                ].join('　');
                final full =
                    '${row.name}　${project.isEmpty ? row.note : project}';
                final painter = TextPainter(
                  text: TextSpan(text: full, style: style),
                  maxLines: 1,
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                )..layout();
                final fits = painter.width <= constraints.maxWidth;
                painter.dispose();
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    fits ? full : short,
                    key: Key('public-demo-sales-row-text-${row.personId}'),
                    maxLines: 1,
                    style: style,
                  ),
                );
              },
            ),
          ),
          if (more > 0)
            Text(
              'ほか$more件',
              key: const Key('public-demo-sales-pipeline-more'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}

/// Owner実プレイ指摘: 営業タブの次アクション. ホームの「次にやること」と同じ
/// 形（橙の縁・見出し・顔・ボタン）で、タブの一番上に固定する.
class PublicDemoNextActionBand extends StatelessWidget {
  const PublicDemoNextActionBand({
    super.key,
    required this.title,
    required this.onTap,
    this.personId,
    this.buttonLabel = '決める',
    this.glow = false,
  });

  final String title;
  final String? personId;
  final String buttonLabel;
  final VoidCallback onTap;

  /// 1年目のガイドが、このボタンを押すよう案内しているか（2026-12-17）.
  final bool glow;

  static const Color orange = Color(0xFFEF6C00);

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: orange, width: 2),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: const Key('public-demo-sales-next-action'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
        child: Row(
          children: [
            if (personId case final id?)
              PublicDemoFace(
                personId: id,
                ring: PublicDemoFaceRing.pending,
                size: 36,
              )
            else
              const Icon(Icons.bolt, color: orange, size: 32),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '次にやること',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: orange,
                    ),
                  ),
                  Text(
                    title,
                    key: const Key('public-demo-sales-next-action-title'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            IgnorePointer(
              child: PublicDemoGuideGlow(
                active: glow,
                radius: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: orange,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    buttonLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 営業タブ: カードに出しきれない案件への入口「ほかの案件 N件」.
class PublicDemoMoreProjectsRow extends StatelessWidget {
  const PublicDemoMoreProjectsRow({
    super.key,
    required this.count,
    required this.onTap,
  });

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      key: const Key('public-demo-more-projects'),
      color: scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: Row(
            children: [
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'ほかの案件 $count件',
                  key: const Key('public-demo-more-projects-count'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// 「ほかの案件」の一覧（押した案件を返す）.
Future<PublicDemoProjectCardData?> showPublicDemoProjectListSheet(
  BuildContext context,
  List<PublicDemoProjectCardData> projects,
) => showModalBottomSheet<PublicDemoProjectCardData>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: PublicDemoSheetMetrics.maxWidth),
  builder: (sheetContext) => DraggableScrollableSheet(
    key: const Key('public-demo-project-list-sheet'),
    expand: false,
    initialChildSize: 0.7,
    minChildSize: 0.3,
    maxChildSize: 0.9,
    builder: (sheetContext, controller) => SafeArea(
      top: false,
      child: ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'ほかの案件 ${projects.length}件',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          for (final (index, data) in projects.indexed) ...[
            if (index > 0) const SizedBox(height: 5),
            PublicDemoProjectCard(
              data: data,
              onTap: () => Navigator.of(sheetContext).pop(data),
            ),
          ],
        ],
      ),
    ),
  ),
);
