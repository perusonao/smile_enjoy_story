import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../game/public_demo/public_demo_contract_period.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_watch_scene.dart';
import '../../theme.dart' show SesTheme;

/// 観戦モード（Owner決定 2026-12-18、パワプロ・ファイプロ風の第3弾）.
///
/// ドット絵のオフィスで社員が動く。面談室へ向かう人、客先で納品する人、机で
/// 待つ人を眺めているだけで楽しく、売上の数字が納品のたびに積み上がる.
/// 表示専用: ゲームの状態は何も変えず、セーブにも何も増えない.
Future<void> showPublicDemoWatch(
  BuildContext context, {
  required PublicDemoAggregate Function() read,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => PublicDemoWatchView(aggregate: read()),
  ),
);

class PublicDemoWatchView extends StatefulWidget {
  const PublicDemoWatchView({super.key, required this.aggregate});

  final PublicDemoAggregate aggregate;

  @override
  State<PublicDemoWatchView> createState() => _PublicDemoWatchViewState();
}

class _PublicDemoWatchViewState extends State<PublicDemoWatchView>
    with SingleTickerProviderStateMixin {
  late final PublicDemoWatchScene _scene = PublicDemoWatchScene.of(
    widget.aggregate,
  );
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier<double>(0.01);
  Duration _last = Duration.zero;
  double _speed = 1;
  bool _paused = false;
  String? _focusId;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final dt = (elapsed - _last).inMicroseconds / 1e6;
      _last = elapsed;
      if (!_paused) _time.value += dt * _speed;
    })..start();
    if (_scene.actors.isNotEmpty) _focusId = _scene.actors.first.id;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 動きを減らす設定のときは、止めた状態から始める.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _paused = true;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  PublicDemoWatchActor? get _focus =>
      _scene.actors.where((a) => a.id == _focusId).firstOrNull;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('public-demo-watch'),
      backgroundColor: const Color(0xFF263238),
      appBar: AppBar(
        backgroundColor: const Color(0xFF263238),
        foregroundColor: Colors.white,
        toolbarHeight: 44,
        title: Text(
          '観戦モード・${_scene.monthLabel}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: _scene.isEmpty
            ? const Center(
                child: Text(
                  '見守る社員がいません',
                  style: TextStyle(color: Colors.white),
                ),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _hud(),
                    const SizedBox(height: 6),
                    AspectRatio(
                      aspectRatio:
                          PublicDemoWatchScene.cols / PublicDemoWatchScene.rows,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: GestureDetector(
                          key: const Key('public-demo-watch-stage'),
                          onTapUp: (d) => _tapStage(d.localPosition),
                          child: LayoutBuilder(
                            builder: (context, box) => CustomPaint(
                              size: box.biggest,
                              painter: _StagePainter(
                                scene: _scene,
                                time: _time,
                                focusId: _focusId,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _strip(),
                    const SizedBox(height: 6),
                    _focusCard(),
                    const SizedBox(height: 6),
                    Expanded(child: _feed()),
                    _controls(),
                  ],
                ),
              ),
      ),
    );
  }

  void _tapStage(Offset local) {
    final box = context.findRenderObject();
    if (box is! RenderBox) return;
    // 舞台の幅は画面幅−16.
    final width = box.size.width - 16;
    final cell = width / PublicDemoWatchScene.cols;
    final t = _time.value;
    PublicDemoWatchActor? best;
    var bestDistance = 12.0;
    for (final actor in _scene.actors) {
      final frame = _scene.frameOf(actor, t);
      final center = Offset(
        frame.position.dx * cell,
        (frame.position.dy - 5) * cell,
      );
      final distance = (center - local).distance / cell;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = actor;
      }
    }
    if (best != null) setState(() => _focusId = best!.id);
  }

  // ---- 上の数字 ----

  Widget _hud() => ValueListenableBuilder<double>(
    valueListenable: _time,
    builder: (context, t, _) {
      final earned = _scene.earnedAt(t);
      return Container(
        key: const Key('public-demo-watch-hud'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF37474F),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _stat(
                    '今月の売上',
                    publicDemoManYen(earned),
                    key: 'public-demo-watch-earned',
                    color: const Color(0xFFFFD54F),
                  ),
                ),
                Expanded(
                  child: _stat(
                    '見込み',
                    publicDemoManYen(_scene.salesTotal),
                    key: 'public-demo-watch-sales-total',
                  ),
                ),
                Expanded(
                  child: _stat(
                    '参画',
                    '${_scene.workingCount}/${_scene.headcount}人',
                    key: 'public-demo-watch-working',
                  ),
                ),
                Expanded(
                  child: _stat(
                    '成長',
                    '+${_scene.growthTotal}段',
                    key: 'public-demo-watch-growth',
                    color: const Color(0xFF81C784),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                key: const Key('public-demo-watch-progress'),
                value: _scene.progressAt(t),
                minHeight: 6,
                backgroundColor: const Color(0xFF546E7A),
                valueColor: const AlwaysStoppedAnimation(Color(0xFFFFD54F)),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _stat(String label, String value, {String? key, Color? color}) =>
      Column(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: Color(0xFFB0BEC5)),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              key: key == null ? null : Key(key),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: color ?? Colors.white,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      );

  // ---- 人の一覧と注目 ----

  Widget _strip() => SizedBox(
    height: 34,
    child: ListView(
      key: const Key('public-demo-watch-strip'),
      scrollDirection: Axis.horizontal,
      children: [
        for (final a in _scene.actors)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ChoiceChip(
              key: Key('public-demo-watch-pick-${a.id}'),
              label: Text(a.plate, style: const TextStyle(fontSize: 12)),
              visualDensity: VisualDensity.compact,
              selected: a.id == _focusId,
              onSelected: (_) => setState(() => _focusId = a.id),
            ),
          ),
      ],
    ),
  );

  String _roleLabel(PublicDemoWatchActor a) => switch (a.role) {
    PublicDemoWatchRole.worker => '参画中・${a.clientName ?? '客先'}',
    PublicDemoWatchRole.interviewee => '面談の提案中・${a.clientName ?? '客先'}',
    PublicDemoWatchRole.pending => '参画決定・${a.clientName ?? '客先'}',
    PublicDemoWatchRole.idle => '待機中',
    PublicDemoWatchRole.staff => '営業をしている',
  };

  Widget _focusCard() {
    final a = _focus;
    if (a == null) return const SizedBox.shrink();
    final bits = <String>[
      _roleLabel(a),
      if (a.monthlyRate != null) '単価${publicDemoManYen(a.monthlyRate!)}/月',
      if (a.remainingMonths case final left?)
        PublicDemoContractPeriod.remainingLabel(
          widget.aggregate.state.month,
          widget.aggregate.state.month + left - 1,
        ),
      if (a.chance != null) '面談の見込み${a.chance}%',
      '成長+${a.growthSteps}段',
    ];
    return Container(
      key: const Key('public-demo-watch-focus'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            a.personality == null
                ? a.name
                : '${a.name}（${a.personality!.label}）',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            bits.join('・'),
            style: const TextStyle(color: Color(0xFFCFD8DC), fontSize: 12),
          ),
        ],
      ),
    );
  }

  // ---- 記録 ----

  Widget _feed() => ValueListenableBuilder<double>(
    valueListenable: _time,
    builder: (context, t, _) {
      final lines = _scene.feedAt(t);
      final shown = lines.length > 6 ? lines.sublist(lines.length - 6) : lines;
      return Container(
        key: const Key('public-demo-watch-feed'),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF1C262B),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in shown)
              Text(
                '▶ ${line.text}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: line.highlight
                      ? const Color(0xFFFFD54F)
                      : const Color(0xFFCFD8DC),
                ),
              ),
          ],
        ),
      );
    },
  );

  // ---- 操作 ----

  Widget _controls() => Row(
    children: [
      IconButton.filled(
        key: const Key('public-demo-watch-pause'),
        tooltip: _paused ? '再生' : '一時停止',
        onPressed: () => setState(() => _paused = !_paused),
        icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
      ),
      const SizedBox(width: 4),
      for (final speed in const [1.0, 2.0, 4.0])
        Padding(
          padding: const EdgeInsets.only(right: 2),
          child: ChoiceChip(
            key: Key('public-demo-watch-speed-${speed.toInt()}'),
            label: Text('×${speed.toInt()}'),
            visualDensity: VisualDensity.compact,
            labelPadding: const EdgeInsets.symmetric(horizontal: 2),
            selected: _speed == speed,
            onSelected: (_) => setState(() => _speed = speed),
          ),
        ),
      const SizedBox(width: 4),
      Expanded(
        child: FilledButton(
          key: const Key('public-demo-watch-close'),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('閉じる'),
        ),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// ドット絵
// ---------------------------------------------------------------------------

/// 8×12 のドット絵（H=髪 S=肌 E=目 C=服 P=ズボン B=靴）.
const List<String> _spriteTop = [
  '..HHHH..',
  '.HHHHHH.',
  '.HSSSSH.',
  '.SESSES.',
  '.SSSSSS.',
  '..CCCC..',
  '.CCCCCC.',
  'SCCCCCCS',
  '.CCCCCC.',
];
const List<String> _legsStand = ['..PPPP..', '..P..P..', '..B..B..'];
const List<String> _legsWalkA = ['..PPPP..', '.P....P.', '.B....B.'];
const List<String> _legsWalkB = ['..PPPP..', '..PP.P..', '..BB.B..'];

Color _shirtOf(PublicDemoWatchRole role) => switch (role) {
  PublicDemoWatchRole.worker => const Color(0xFF43A047),
  PublicDemoWatchRole.interviewee => const Color(0xFF1E88E5),
  PublicDemoWatchRole.idle => const Color(0xFF90A4AE),
  PublicDemoWatchRole.pending => const Color(0xFF81C784),
  PublicDemoWatchRole.staff => const Color(0xFF8E24AA),
};

class _StagePainter extends CustomPainter {
  _StagePainter({
    required this.scene,
    required this.time,
    required this.focusId,
  }) : super(repaint: time);

  final PublicDemoWatchScene scene;
  final ValueNotifier<double> time;
  final String? focusId;

  static const Color wall = Color(0xFFFFF3E0);
  static const Color floorA = Color(0xFFE8D5B5);
  static const Color floorB = Color(0xFFE0CBA6);
  static const Color desk = Color(0xFFBF8F5B);
  static const Color deskDark = Color(0xFF8D6A3F);
  static const Color skin = Color(0xFFFFCC99);
  static const Color pants = Color(0xFF37474F);
  static const Color shoes = Color(0xFF4E342E);

  late final Paint _paint = Paint()..isAntiAlias = false;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / PublicDemoWatchScene.cols;
    void rect(double x, double y, double w, double h, Color color) {
      canvas.drawRect(
        Rect.fromLTWH(x * cell, y * cell, w * cell + 0.5, h * cell + 0.5),
        _paint..color = color,
      );
    }

    _drawRoom(rect, canvas, cell);
    final t = time.value;
    // 奥の人から描く（足元の縦の位置が小さい順）.
    final order = [...scene.actors]
      ..sort(
        (a, b) => scene
            .frameOf(a, t)
            .position
            .dy
            .compareTo(scene.frameOf(b, t).position.dy),
      );
    for (final actor in order) {
      _drawActor(canvas, cell, actor, scene.frameOf(actor, t), t, rect);
    }
  }

  void _drawRoom(
    void Function(double, double, double, double, Color) rect,
    Canvas canvas,
    double cell,
  ) {
    const cols = PublicDemoWatchScene.cols;
    const rows = PublicDemoWatchScene.rows;
    // 壁と床（市松）.
    rect(0, 0, cols.toDouble(), 14, wall);
    rect(0, 13, cols.toDouble(), 1, const Color(0xFFC9A57A));
    for (var y = 14; y < rows; y += 4) {
      for (var x = 0; x < cols; x += 4) {
        rect(
          x.toDouble(),
          y.toDouble(),
          4,
          4,
          ((x + y) ~/ 4).isEven ? floorA : floorB,
        );
      }
    }
    // 窓.
    for (var i = 0; i < 2; i++) {
      final x = 6.0 + i * 15;
      rect(x, 3, 11, 7, const Color(0xFF90CAF9));
      rect(x + 5, 3, 1, 7, Colors.white);
      rect(x, 6, 11, 1, Colors.white);
    }
    // 会社の看板.
    rect(35, 2, 15, 8, const Color(0xFF1565C0));
    rect(36, 3, 13, 6, const Color(0xFF1E88E5));
    _text(canvas, cell, 'S.E.S.', const Offset(36.6, 3.4), 11, Colors.white);

    // 机（オフィス）.
    for (final slot in PublicDemoWatchScene.deskSlots) {
      rect(slot.dx - 5, slot.dy - 1, 12, 5, desk);
      rect(slot.dx - 5, slot.dy + 3, 12, 1, deskDark);
      // モニター.
      rect(slot.dx - 1, slot.dy - 5, 6, 4, const Color(0xFF263238));
      rect(slot.dx, slot.dy - 4, 4, 2, const Color(0xFF4FC3F7));
      rect(slot.dx + 1, slot.dy - 1, 2, 1, const Color(0xFF263238));
    }

    // 面談室（ガラスの部屋）.
    rect(4, 47, 28, 16, const Color(0xFFB3E5FC));
    rect(5, 48, 26, 14, const Color(0xFFE1F5FE));
    rect(4, 47, 28, 1, Colors.white);
    rect(4, 62, 28, 1, Colors.white);
    rect(4, 47, 1, 16, Colors.white);
    rect(31, 47, 1, 16, Colors.white);
    rect(10, 57, 16, 4, const Color(0xFF8D6E63));
    rect(10, 61, 16, 1, const Color(0xFF5D4037));
    _text(
      canvas,
      cell,
      '面談室',
      const Offset(6, 48.4),
      9,
      const Color(0xFF01579B),
    );

    // 観葉植物.
    rect(41, 55, 4, 4, const Color(0xFF6D4C41));
    rect(40, 51, 6, 4, const Color(0xFF2E7D32));
    rect(41, 49, 4, 3, const Color(0xFF43A047));

    // 道（入口から客先ビルへ）.
    rect(46, 60, 34, 4, const Color(0xFFCFD8DC));
    rect(46, 60, 34, 1, const Color(0xFFB0BEC5));

    // 客先ビル.
    rect(53, 12, 26, 48, const Color(0xFF90A4AE));
    rect(54, 13, 24, 46, const Color(0xFFB0BEC5));
    for (var r = 0; r < 5; r++) {
      for (var c = 0; c < 4; c++) {
        rect(
          55.0 + c * 6,
          15.0 + r * 4,
          4,
          2,
          (r + c) % 3 == 0 ? const Color(0xFFFFF59D) : const Color(0xFF81D4FA),
        );
      }
    }
    // 客先の席.
    for (final slot in PublicDemoWatchScene.clientSlots) {
      rect(slot.dx - 4, slot.dy - 1, 9, 3, const Color(0xFFEEEEEE));
      rect(slot.dx - 4, slot.dy + 2, 9, 1, const Color(0xFFBDBDBD));
      rect(slot.dx - 1, slot.dy - 4, 4, 3, const Color(0xFF263238));
      rect(slot.dx, slot.dy - 3, 2, 1, const Color(0xFF4FC3F7));
    }
    _text(
      canvas,
      cell,
      '客先',
      const Offset(54, 12.2),
      9,
      const Color(0xFF37474F),
    );
    // 入口.
    rect(46, 52, 7, 8, const Color(0xFF8D6E63));
    rect(47, 53, 5, 7, const Color(0xFFBCAAA4));
  }

  void _text(
    Canvas canvas,
    double cell,
    String text,
    Offset at,
    double fontCells,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: SesTheme.fontFamily,
          color: color,
          fontSize: fontCells * cell * 0.34,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(canvas, Offset(at.dx * cell, at.dy * cell));
  }

  void _drawActor(
    Canvas canvas,
    double cell,
    PublicDemoWatchActor actor,
    PublicDemoWatchFrame frame,
    double t,
    void Function(double, double, double, double, Color) rect,
  ) {
    // 足元が frame.position、8×12 のドットを格子に合わせて置く.
    final bob = frame.walking && (t * 6).floor().isOdd ? 0.0 : 0.0;
    final left = frame.position.dx - 4;
    final topFull = frame.position.dy - 12 + bob;
    final typing = frame.seated && (t * 5).floor().isOdd;
    final legs = frame.seated
        ? null
        : frame.walking
        ? ((t * 6).floor().isEven ? _legsWalkA : _legsWalkB)
        : _legsStand;
    final colors = <String, Color>{
      'H': actor.hair,
      'S': skin,
      'E': const Color(0xFF212121),
      'C': _shirtOf(actor.role),
      'P': pants,
      'B': shoes,
    };
    void sprite(List<String> rowsData, double top) {
      for (var y = 0; y < rowsData.length; y++) {
        final row = rowsData[y];
        for (var x = 0; x < row.length; x++) {
          final color = colors[row[x]];
          if (color == null) continue;
          final px = frame.facingLeft ? (row.length - 1 - x) : x;
          rect(left + px, top + y, 1, 1, color);
        }
      }
    }

    if (frame.seated) {
      // 座っている人は上半身だけ（机の奥）。タイピングで手が動く.
      sprite(_spriteTop.sublist(0, typing ? 8 : 9), frame.position.dy - 9);
    } else {
      sprite(_spriteTop, topFull);
      sprite(legs!, topFull + _spriteTop.length);
    }
    if (actor.id == focusId) {
      // 注目の人の頭の上に▼.
      rect(frame.position.dx - 1, frame.position.dy - 15.5, 3, 1, Colors.red);
      rect(frame.position.dx - 0.5, frame.position.dy - 14.5, 2, 1, Colors.red);
    }
    // 名札.
    _label(
      canvas,
      cell,
      actor.plate,
      Offset(frame.position.dx, frame.position.dy + 1.2),
      const Color(0xCC263238),
      Colors.white,
      8,
    );
    if (frame.bubble != null) {
      _bubble(canvas, cell, frame.bubble!, frame.position, actor.id);
    }
    if (frame.popupYen != null) {
      final rise = ((t % PublicDemoWatchScene.cycle) * 3) % 5;
      _label(
        canvas,
        cell,
        '+${(frame.popupYen! / 10000).round()}万',
        Offset(frame.position.dx, frame.position.dy - 15 - rise),
        const Color(0xFFFFD54F),
        const Color(0xFF3E2723),
        9,
      );
    }
  }

  void _label(
    Canvas canvas,
    double cell,
    String text,
    Offset center,
    Color background,
    Color color,
    double fontCells,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: SesTheme.fontFamily,
          color: color,
          fontSize: fontCells * cell * 0.34,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = painter.width + cell * 1.2;
    final h = painter.height + cell * 0.4;
    final origin = Offset(center.dx * cell - w / 2, center.dy * cell);
    final x = origin.dx.clamp(0.0, cell * PublicDemoWatchScene.cols - w);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, origin.dy, w, h),
        Radius.circular(cell * 0.6),
      ),
      Paint()..color = background,
    );
    painter.paint(canvas, Offset(x + cell * 0.6, origin.dy + cell * 0.2));
  }

  void _bubble(
    Canvas canvas,
    double cell,
    String text,
    Offset foot,
    String id,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: SesTheme.fontFamily,
          color: const Color(0xFF263238),
          fontSize: 8 * cell * 0.34,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: cell * 30);
    final w = painter.width + cell * 2;
    final h = painter.height + cell * 0.8;
    final x = (foot.dx * cell - w / 2).clamp(
      0.0,
      cell * PublicDemoWatchScene.cols - w,
    );
    final y = math.max(0.0, (foot.dy - 22) * cell);
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, w, h),
      Radius.circular(cell),
    );
    canvas
      ..drawRRect(box, Paint()..color = Colors.white)
      ..drawRRect(
        box,
        Paint()
          ..color = const Color(0xFF263238)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, cell * 0.3),
      );
    painter.paint(canvas, Offset(x + cell, y + cell * 0.4));
  }

  @override
  bool shouldRepaint(_StagePainter oldDelegate) =>
      oldDelegate.scene != scene || oldDelegate.focusId != focusId;
}
