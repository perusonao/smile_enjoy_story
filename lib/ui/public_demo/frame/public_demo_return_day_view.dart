import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_return_day.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';

/// 帰社日（Owner決定 2026-12-17）の画面: ホームのオフィスの札・帰社日シート・
/// 案件の勤務形態の札・面談形式の札.
///
/// 絵と色が主役: 社員の顔に立場（出社／ハイブリッド／リモート／待機）の色札を
/// 付け、選んだ方針で満足度が上がるか下がるかを顔の口と矢印で見せる。数字は
/// 下の大きな4つ（上がる人・下がる人・分かる人・費用）だけ.

/// 勤務形態の色とアイコン.
class PublicDemoWorkStylePalette {
  const PublicDemoWorkStylePalette._();

  static const Color onsite = Color(0xFF1565C0);
  static const Color weeklyThree = Color(0xFF00695C);
  static const Color hybrid = Color(0xFF6A1B9A);
  static const Color remote = Color(0xFF00897B);
  static const Color waiting = Color(0xFF757575);

  static Color of(PublicDemoWorkStyle style) => switch (style) {
    PublicDemoWorkStyle.onsite => onsite,
    PublicDemoWorkStyle.weeklyThree => weeklyThree,
    PublicDemoWorkStyle.hybrid => hybrid,
    PublicDemoWorkStyle.remote => remote,
  };

  static IconData iconOf(PublicDemoWorkStyle style) => switch (style) {
    PublicDemoWorkStyle.onsite => Icons.apartment,
    PublicDemoWorkStyle.weeklyThree => Icons.directions_walk,
    PublicDemoWorkStyle.hybrid => Icons.home_work,
    PublicDemoWorkStyle.remote => Icons.laptop_mac,
  };

  static Color ofRole(PublicDemoReturnDayRole role) => switch (role) {
    PublicDemoReturnDayRole.onsite => onsite,
    PublicDemoReturnDayRole.weeklyThree => weeklyThree,
    PublicDemoReturnDayRole.hybrid => hybrid,
    PublicDemoReturnDayRole.remote => remote,
    PublicDemoReturnDayRole.waiting => waiting,
  };

  static IconData iconOfRole(PublicDemoReturnDayRole role) => switch (role) {
    PublicDemoReturnDayRole.onsite => Icons.apartment,
    PublicDemoReturnDayRole.weeklyThree => Icons.directions_walk,
    PublicDemoReturnDayRole.hybrid => Icons.home_work,
    PublicDemoReturnDayRole.remote => Icons.laptop_mac,
    PublicDemoReturnDayRole.waiting => Icons.hourglass_empty,
  };
}

/// 案件カードの勤務形態の札（色とアイコンと「リモート」など）.
class PublicDemoWorkStyleBadge extends StatelessWidget {
  const PublicDemoWorkStyleBadge({super.key, required this.style});

  final PublicDemoWorkStyle style;

  @override
  Widget build(BuildContext context) {
    final color = PublicDemoWorkStylePalette.of(style);
    return Semantics(
      label: '勤務形態 ${style.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              PublicDemoWorkStylePalette.iconOf(style),
              size: 13,
              color: Colors.white,
            ),
            const SizedBox(width: 3),
            Text(
              style.label,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 面談画面の、面談形式の札（「オンライン」「対面」）.
class PublicDemoInterviewFormatBadge extends StatelessWidget {
  const PublicDemoInterviewFormatBadge({super.key, required this.format});

  final PublicDemoInterviewFormat format;

  static Color colorOf(PublicDemoInterviewFormat format) => switch (format) {
    PublicDemoInterviewFormat.online => PublicDemoWorkStylePalette.remote,
    PublicDemoInterviewFormat.inPerson => PublicDemoWorkStylePalette.onsite,
  };

  static IconData iconOf(PublicDemoInterviewFormat format) => switch (format) {
    PublicDemoInterviewFormat.online => Icons.videocam,
    PublicDemoInterviewFormat.inPerson => Icons.groups,
  };

  @override
  Widget build(BuildContext context) => Semantics(
    label: format.label,
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: colorOf(format),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconOf(format), size: 14, color: Colors.white),
          const SizedBox(width: 3),
          Text(
            format.shortLabel,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    ),
  );
}

/// ホームのオフィスの札に出す、今月の帰社日.
class PublicDemoReturnDayStatus {
  const PublicDemoReturnDayStatus({
    required this.policy,
    required this.decidedThisMonth,
  });

  /// 今の方針（一度も決めていなければ null＝「未定」）.
  final PublicDemoReturnDayPolicy? policy;

  /// 今月決めたか（決めていなければ点を付ける）.
  final bool decidedThisMonth;

  /// 今月決められないなら null（札を出さない）.
  static PublicDemoReturnDayStatus? of(PublicDemoAggregate aggregate) {
    if (aggregate.returnDayBlockReason != null) return null;
    return PublicDemoReturnDayStatus(
      policy: aggregate.returnDayPolicy,
      // 前回の方針が続くので、決める必要があるのは未定のときだけ.
      decidedThisMonth:
          aggregate.returnDayPolicy != null ||
          aggregate.management.returnDayChosenIn(aggregate.state.month),
    );
  }
}

/// 方針ごとの色・アイコン・短い名前・ひと言.
extension PublicDemoReturnDayPolicyLook on PublicDemoReturnDayPolicy {
  Color get color => switch (this) {
    PublicDemoReturnDayPolicy.forced => const Color(0xFFC62828),
    PublicDemoReturnDayPolicy.voluntary => const Color(0xFF2E7D32),
    PublicDemoReturnDayPolicy.onlineHybrid => const Color(0xFF1565C0),
    PublicDemoReturnDayPolicy.abolished => const Color(0xFF616161),
  };

  IconData get icon => switch (this) {
    PublicDemoReturnDayPolicy.forced => Icons.campaign,
    PublicDemoReturnDayPolicy.voluntary => Icons.waving_hand,
    PublicDemoReturnDayPolicy.onlineHybrid => Icons.video_call,
    PublicDemoReturnDayPolicy.abolished => Icons.block,
  };

  /// オフィスの札に収まる短い名前.
  String get shortLabel => switch (this) {
    PublicDemoReturnDayPolicy.onlineHybrid => 'オンライン',
    _ => label,
  };

  /// ボタンの下の1行.
  String get effectLine => switch (this) {
    PublicDemoReturnDayPolicy.forced => '全員来る・不満大',
    PublicDemoReturnDayPolicy.voluntary => '来たい人だけ',
    PublicDemoReturnDayPolicy.onlineHybrid => '効果も不満も半分',
    PublicDemoReturnDayPolicy.abolished => '待機の人が不満',
  };

  /// ひよりのひと言.
  String get hiyoriLine => switch (this) {
    PublicDemoReturnDayPolicy.forced => '全員そろえば、みんなのことがよく分かります。でも嫌がる人もいます。',
    PublicDemoReturnDayPolicy.voluntary => '来たい人だけ集まります。来た人は少しうれしそうです。',
    PublicDemoReturnDayPolicy.onlineHybrid => '画面越しなので、分かることも不満も半分くらいです。',
    PublicDemoReturnDayPolicy.abolished => '何も起きません。ただ、待機中の人はさみしくなります。',
  };
}

/// オフィスの絵の右上の札（「帰社日 任意」）. 押すと帰社日シートが開く.
class PublicDemoReturnDayChip extends StatelessWidget {
  const PublicDemoReturnDayChip({super.key, required this.status, this.onTap});

  final PublicDemoReturnDayStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final policy = status.policy;
    final color = policy?.color ?? const Color(0xFFEF6C00);
    return Semantics(
      button: true,
      label: '帰社日 ${policy?.label ?? '未定'}',
      excludeSemantics: true,
      child: Material(
        key: const Key('public-demo-return-day-chip'),
        color: color,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  policy?.icon ?? Icons.event,
                  size: 13,
                  color: Colors.white,
                ),
                const SizedBox(width: 3),
                Text(
                  '帰社日 ${policy?.shortLabel ?? '未定'}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                if (!status.decidedThisMonth) ...[
                  const SizedBox(width: 4),
                  Container(
                    key: const Key('public-demo-return-day-chip-dot'),
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFEB3B),
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 帰社日シートを開く。決めた方針を返す（閉じたら null）.
Future<PublicDemoReturnDayPolicy?> showPublicDemoReturnDaySheet(
  BuildContext context,
  PublicDemoAggregate aggregate,
) => showGeneralDialog<PublicDemoReturnDayPolicy>(
  context: context,
  barrierDismissible: true,
  barrierLabel: '閉じる',
  barrierColor: Colors.black54,
  pageBuilder: (dialogContext, _, _) =>
      PublicDemoReturnDayView(aggregate: aggregate),
);

/// 帰社日シート本体（360×800 でスクロールなし）.
class PublicDemoReturnDayView extends StatefulWidget {
  const PublicDemoReturnDayView({super.key, required this.aggregate});

  final PublicDemoAggregate aggregate;

  /// 強制を選んだときの、ひよりの「嫌がる人もいます」.
  static PublicDemoDecisionSpec forcedConfirmSpec(
    PublicDemoAggregate aggregate,
  ) {
    const policy = PublicDemoReturnDayPolicy.forced;
    final preview = aggregate.returnDayPreview(policy);
    final remote = preview
        .where((p) => p.role == PublicDemoReturnDayRole.remote)
        .length;
    final down = preview.where((p) => p.satisfactionDelta < 0).length;
    final streak = aggregate.management.returnDayPressureStreakBefore(
      aggregate.state.month,
    );
    final cost = aggregate.returnDayCostOf(policy);
    return PublicDemoDecisionSpec(
      id: 'return-day-forced-confirm',
      title: '嫌がる人もいます',
      situation: '強制にすると全員が来ます。満足度が$down人下がります',
      hiyoriOpinion: [
        '嫌がる人もいます。無理に集めると逆効果です。',
        if (remote > 0) 'フルリモートの案件で働いている$remote人は、特に嫌がります。',
        if (streak > 0) '強制が続いているので、不満はもっと大きくなります。',
      ].join(''),
      salesOpinion: '顔を合わせれば、みんなのことがよく分かります。',
      options: [
        const PublicDemoDecisionOption(
          id: 'stop',
          label: 'やめておく',
          cost: 'なし',
          outcome: '帰社日シートに戻って選び直す',
          ifDeclined: '強制にする',
          pass: true,
        ),
        PublicDemoDecisionOption(
          id: 'force',
          label: '強制にする',
          cost: _moneyLabel(cost),
          payment: cost == 0 ? null : PublicDemoPaymentTiming.monthEnd,
          outcome: '全員が来て、1人1つずつ分かる。$down人の満足度が下がる',
          ifDeclined: '強制にしない',
        ),
      ],
    );
  }

  static String _moneyLabel(int yen) {
    if (yen == 0) return '0円';
    final man = yen / 10000;
    return man == man.roundToDouble()
        ? '${man.round()}万円'
        : '${man.toStringAsFixed(1)}万円';
  }

  @override
  State<PublicDemoReturnDayView> createState() =>
      _PublicDemoReturnDayViewState();
}

class _PublicDemoReturnDayViewState extends State<PublicDemoReturnDayView> {
  late PublicDemoReturnDayPolicy? _selected = widget.aggregate.returnDayPolicy;

  PublicDemoAggregate get _game => widget.aggregate;

  Future<void> _confirm() async {
    final policy = _selected;
    if (policy == null) return;
    final alreadyForced =
        _game.returnDayPolicy == PublicDemoReturnDayPolicy.forced;
    if (policy == PublicDemoReturnDayPolicy.forced && !alreadyForced) {
      final answer = await showPublicDemoDecisionSheet(
        context,
        PublicDemoReturnDayView.forcedConfirmSpec(_game),
      );
      if (!mounted || answer != 'force') return;
    }
    Navigator.of(context).pop(policy);
  }

  bool _canReveal(String engineerId) {
    final knowledge = _game.traitKnowledgeOf(engineerId);
    return PublicDemoReturnDay.revealOrder.any(
      (t) => knowledge.clarityOf(t) == null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final policy = _selected;
    final preview = policy == null
        ? const <PublicDemoReturnDayPerson>[]
        : _game.returnDayPreview(policy);
    final faces = {
      for (final f in PublicDemoFrameDisplay.facesOf(_game)) f.engineerId: f,
    };
    final people = [
      for (final engineer in _game.workflow.engineers)
        (
          id: engineer.id,
          name: faces[engineer.id]?.name ?? engineer.name,
          role: _game.returnDayRoleOf(engineer.id),
          person: preview.where((p) => p.engineerId == engineer.id).firstOrNull,
        ),
    ];
    final up = preview.where((p) => p.satisfactionDelta > 0).length;
    final down = preview.where((p) => p.satisfactionDelta < 0).length;
    final reveal = preview
        .where((p) => p.revealChance > 0 && _canReveal(p.engineerId))
        .length;
    final cost = policy == null ? 0 : _game.returnDayCostOf(policy);
    final current = _game.returnDayPolicy;
    final decided =
        current != null ||
        _game.management.returnDayChosenIn(_game.state.month);
    final unchanged = policy == current && decided;
    return Material(
      color: const Color(0xFFFFF8E1),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: Column(
            key: const Key('public-demo-return-day-sheet'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.apartment, size: 26, color: Colors.brown),
                  const SizedBox(width: 6),
                  Text(
                    '${_game.state.month}月の帰社日',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    key: const Key('public-demo-return-day-close'),
                    tooltip: '閉じる',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              _HiyoriLine(
                text: policy?.hiyoriLine ?? '今月の帰社日をどうしますか？ 押すと、みんなの顔が変わります。',
              ),
              const SizedBox(height: 8),
              Expanded(child: _Faces(people: people)),
              const SizedBox(height: 8),
              _Summary(
                up: up,
                down: down,
                reveal: reveal,
                cost: PublicDemoReturnDayView._moneyLabel(cost),
                visible: policy != null,
              ),
              const SizedBox(height: 10),
              for (final row in const [
                [
                  PublicDemoReturnDayPolicy.forced,
                  PublicDemoReturnDayPolicy.voluntary,
                ],
                [
                  PublicDemoReturnDayPolicy.onlineHybrid,
                  PublicDemoReturnDayPolicy.abolished,
                ],
              ]) ...[
                Row(
                  children: [
                    for (final p in row) ...[
                      if (p != row.first) const SizedBox(width: 8),
                      Expanded(
                        child: _PolicyButton(
                          policy: p,
                          selected: p == policy,
                          current: p == current,
                          onTap: () => setState(() => _selected = p),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 2),
              SizedBox(
                height: 56,
                child: FilledButton(
                  key: const Key('public-demo-return-day-confirm'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFF8F00),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  // 方針が同じでも、やること（前回から続く）は変えられる.
                  onPressed:
                      policy == null ||
                          (unchanged &&
                              policy == PublicDemoReturnDayPolicy.abolished)
                      ? null
                      : _confirm,
                  child: Text(
                    policy == null
                        ? '方針を選んでください'
                        : unchanged
                        ? (policy == PublicDemoReturnDayPolicy.abolished
                              ? '今月は「${policy.label}」（前回から継続）'
                              : '「${policy.label}」のまま、やることを選ぶ')
                        : '「${policy.label}」に決める',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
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
}

class _HiyoriLine extends StatelessWidget {
  const _HiyoriLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const PublicDemoFace(personId: 'hiyori', size: 44, semanticLabel: 'ひより'),
      const SizedBox(width: 8),
      Expanded(
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFFCC80)),
          ),
          child: Text(
            text,
            key: const Key('public-demo-return-day-hiyori'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, height: 1.3),
          ),
        ),
      ),
    ],
  );
}

typedef _PersonRow = ({
  String id,
  String name,
  PublicDemoReturnDayRole role,
  PublicDemoReturnDayPerson? person,
});

/// 社員の顔（立場の色札・満足度の矢印・来るか）. 人数が多いほど小さくする.
class _Faces extends StatelessWidget {
  const _Faces({required this.people});

  /// 顔はタイルの横幅の 0.86 倍、その下に名札（高さ [_tileLabel]）.
  static const double _tileFace = 0.86;
  static const double _tileLabel = 20;

  final List<_PersonRow> people;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (people.isEmpty) {
        return const Center(
          child: Text('まだ社員がいません', style: TextStyle(fontSize: 16)),
        );
      }
      // 列数を増やしながら、収まる一番大きい顔の大きさを探す.
      const spacing = 6.0;
      var tile = 0.0;
      for (var columns = 1; columns <= people.length; columns++) {
        final rows = (people.length / columns).ceil();
        final byWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        // 顔の下に名札の分.
        final byHeight =
            ((constraints.maxHeight - spacing * (rows - 1)) / rows -
                _Faces._tileLabel) /
            _Faces._tileFace;
        final size = byWidth < byHeight ? byWidth : byHeight;
        if (size > tile) tile = size;
      }
      tile = tile.clamp(28.0, 120.0);
      final face = tile * _Faces._tileFace;
      return Center(
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final row in people)
              SizedBox(
                width: tile,
                height: face + _Faces._tileLabel,
                child: _PersonTile(row: row, face: face),
              ),
          ],
        ),
      );
    },
  );
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.row, required this.face});

  final _PersonRow row;
  final double face;

  @override
  Widget build(BuildContext context) {
    final delta = row.person?.satisfactionDelta;
    final mouth = delta == null || delta == 0
        ? PublicDemoMouth.flat
        : delta > 0
        ? PublicDemoMouth.smile
        : PublicDemoMouth.frown;
    final roleColor = PublicDemoWorkStylePalette.ofRole(row.role);
    final arrow = delta == null || delta == 0
        ? null
        : delta > 0
        ? (Icons.arrow_upward, PublicDemoFacePalette.working)
        : (
            delta <= -3
                ? Icons.keyboard_double_arrow_down
                : Icons.arrow_downward,
            PublicDemoFacePalette.danger,
          );
    final attends = row.person?.attends ?? false;
    final semantics = [
      row.name,
      row.role.label,
      if (row.person != null) attends ? '来る' : '来ない',
      if (delta != null && delta != 0) delta > 0 ? '満足度が上がる' : '満足度が下がる',
    ].join('・');
    return Semantics(
      label: semantics,
      excludeSemantics: true,
      child: Column(
        key: Key('public-demo-return-day-person-${row.id}'),
        children: [
          SizedBox(
            width: face + 8,
            height: face,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 4,
                  top: 0,
                  child: Opacity(
                    opacity: row.person == null || attends ? 1 : 0.55,
                    child: PublicDemoFace(
                      personId: row.id,
                      size: face,
                      mouth: mouth,
                      ring: PublicDemoFaceRing.working,
                      ringColor: roleColor,
                    ),
                  ),
                ),
                if (arrow != null)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      key: Key('public-demo-return-day-arrow-${row.id}'),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: arrow.$2, width: 2),
                      ),
                      child: Icon(arrow.$1, size: face * 0.32, color: arrow.$2),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          // 名札の段の高さは固定なので、文字を大きくすると入らない. 縮める.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: roleColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      PublicDemoWorkStylePalette.iconOfRole(row.role),
                      size: 11,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      row.name.split(RegExp(r'[ 　]+')).first,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 大きな数字4つ: 上がる人・下がる人・分かる人・費用.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.up,
    required this.down,
    required this.reveal,
    required this.cost,
    required this.visible,
  });

  final int up;
  final int down;
  final int reveal;
  final String cost;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    Widget cell(
      Key key,
      IconData icon,
      Color color,
      String value,
      String label,
    ) => Expanded(
      child: Semantics(
        label: '$label $value',
        excludeSemantics: true,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: color),
                const SizedBox(width: 2),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      visible ? value : '－',
                      key: key,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: color,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          cell(
            const Key('public-demo-return-day-up'),
            Icons.sentiment_satisfied_alt,
            PublicDemoFacePalette.working,
            '$up人',
            'うれしい',
          ),
          cell(
            const Key('public-demo-return-day-down'),
            Icons.sentiment_dissatisfied,
            PublicDemoFacePalette.danger,
            '$down人',
            '不満',
          ),
          cell(
            const Key('public-demo-return-day-reveal'),
            Icons.visibility,
            const Color(0xFF1565C0),
            '$reveal人',
            '分かるかも',
          ),
          cell(
            const Key('public-demo-return-day-cost'),
            Icons.payments,
            const Color(0xFF6D4C41),
            cost,
            cost == '0円' ? '費用' : '費用・月末払い',
          ),
        ],
      ),
    );
  }
}

class _PolicyButton extends StatelessWidget {
  const _PolicyButton({
    required this.policy,
    required this.selected,
    required this.current,
    required this.onTap,
  });

  final PublicDemoReturnDayPolicy policy;
  final bool selected;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: '${policy.label}・${policy.effectLine}',
    excludeSemantics: true,
    child: Material(
      color: selected ? policy.color : policy.color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('public-demo-return-day-${policy.name}'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: policy.color, width: selected ? 3 : 1.5),
          ),
          child: Row(
            children: [
              Icon(
                policy.icon,
                size: 28,
                color: selected ? Colors.white : policy.color,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        current ? '${policy.label}（今）' : policy.label,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: selected ? Colors.white : policy.color,
                        ),
                      ),
                    ),
                    Text(
                      policy.effectLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: selected ? Colors.white : Colors.black87,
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
  );
}
