import 'dart:math' as math;
import 'dart:ui';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_editor.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import 'public_demo_dispatch_board.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_sales_decisions.dart';

/// 観戦モード（Owner決定 2026-12-18、パワプロ・ファイプロ風の第3弾）の舞台.
///
/// ゲームの状態は何も変えない（セーブにも何も増えない）。今の状態から「この月の
/// 見守り」を組み立て、時間 [t]（秒）だけで全員の動きが決まる（同じ時間なら同じ
/// 絵）。1か月 = [cycle] 秒で、売上の数字が納品のたびに積み上がる.
enum PublicDemoWatchRole {
  /// 客先に出ている（参画中）.
  worker,

  /// 面談の提案中の待機の人（面談室へ向かう）.
  interviewee,

  /// 待機（自分の机）.
  idle,

  /// 参画決定（来月から稼働。入口で待つ）.
  pending,

  /// 総務・営業をしている人.
  staff,
}

/// 舞台の上の1人.
class PublicDemoWatchActor {
  const PublicDemoWatchActor({
    required this.id,
    required this.name,
    required this.role,
    required this.hair,
    required this.slot,
    required this.index,
    this.clientName,
    this.monthlyRate,
    this.billedAmount,
    this.remainingMonths,
    this.periodLabel,
    this.chance,
    this.personality,
    this.growthSteps = 0,
  });

  final String id;
  final String name;
  final PublicDemoWatchRole role;
  final Color hair;

  /// 机の番号（オフィス）または客先の席の番号.
  final int slot;

  /// 舞台の中での並び（動き出しをずらす）.
  final int index;
  final String? clientName;
  final int? monthlyRate;

  /// 今月の精算後の請求額（円）.
  final int? billedAmount;
  final int? remainingMonths;

  /// 「5月〜9月末（あと3か月）」（参画中だけ）.
  final String? periodLabel;

  /// 面談の見込み（%）.
  final int? chance;
  final PublicDemoPersonality? personality;

  /// 元の能力から成長した段数.
  final int growthSteps;

  String get plate {
    final parts = name.trim().split(RegExp(r'[ 　]+'));
    return parts.isEmpty || parts.first.isEmpty ? name : parts.first;
  }

  /// 吹き出しの台詞（性格があれば性格の台詞）.
  String get line => personality?.line ?? 'よろしくお願いします';
}

/// ある時間の1人の絵.
class PublicDemoWatchFrame {
  const PublicDemoWatchFrame({
    required this.position,
    required this.walking,
    required this.facingLeft,
    required this.seated,
    this.bubble,
    this.popupYen,
  });

  /// 舞台の格子（[PublicDemoWatchScene.cols]×[PublicDemoWatchScene.rows]）上の足元.
  final Offset position;
  final bool walking;
  final bool facingLeft;
  final bool seated;
  final String? bubble;

  /// 納品の「＋〇万」を出している（円）.
  final int? popupYen;
}

/// 観戦の記録の1行.
class PublicDemoWatchFeedLine {
  const PublicDemoWatchFeedLine(this.time, this.text, {this.highlight = false});

  final double time;
  final String text;
  final bool highlight;
}

class PublicDemoWatchScene {
  const PublicDemoWatchScene({
    required this.actors,
    required this.monthLabel,
    required this.cash,
    required this.workingCount,
    required this.headcount,
    required this.growthTotal,
    required this.salesTotal,
  });

  /// 舞台の大きさ（ドット絵の格子）.
  static const int cols = 80;
  static const int rows = 64;

  /// 観戦する1か月の長さ（秒）.
  static const double cycle = 12;

  /// 画面に並べる人数の上限.
  static const int maxActors = 10;

  final List<PublicDemoWatchActor> actors;
  final String monthLabel;
  final int cash;
  final int workingCount;
  final int headcount;
  final int growthTotal;

  /// 月の売上見込み（参画中の単価の合計。円）.
  final int salesTotal;

  bool get isEmpty => actors.isEmpty;

  // ---- 舞台の場所（格子）----
  static const List<Offset> deskSlots = [
    Offset(8, 22),
    Offset(22, 22),
    Offset(36, 22),
    Offset(8, 36),
    Offset(22, 36),
    Offset(36, 36),
  ];
  static const List<Offset> clientSlots = [
    Offset(58, 24),
    Offset(70, 24),
    Offset(58, 37),
    Offset(70, 37),
    Offset(58, 50),
    Offset(70, 50),
  ];
  static const Offset meetingSeat = Offset(14, 57);
  static const Offset meetingSeat2 = Offset(22, 57);
  static const Offset doorway = Offset(48, 58);

  static PublicDemoWatchScene of(PublicDemoAggregate aggregate) {
    final faces = PublicDemoFrameDisplay.facesOf(aggregate);
    final board = PublicDemoDispatchBoard.of(aggregate);
    final byId = {for (final e in board.entries) e.engineerId: e};
    final actors = <PublicDemoWatchActor>[];
    var desk = 0;
    var client = 0;
    var working = 0;
    var growth = 0;
    var sales = 0;
    for (final face in faces) {
      growth += aggregate.growthStepsOf(face.engineerId);
      if (actors.length >= maxActors) continue;
      final id = face.engineerId;
      final edit = aggregate.editOf(id);
      final hair = PublicDemoFacePalette.hairFor(edit?.face ?? id);
      final inSales = PublicDemoFrameDisplay.isInSales(aggregate, id);
      final entry = byId[id];
      final proposal = aggregate.matchingProposalFor(id);
      PublicDemoWatchRole role;
      if (inSales) {
        role = PublicDemoWatchRole.staff;
      } else if (face.workState == PublicDemoFaceState.working &&
          entry != null) {
        role = PublicDemoWatchRole.worker;
      } else if (face.workState == PublicDemoFaceState.pending &&
          entry != null) {
        role = PublicDemoWatchRole.pending;
      } else if (proposal != null) {
        role = PublicDemoWatchRole.interviewee;
      } else {
        role = PublicDemoWatchRole.idle;
      }
      if (role == PublicDemoWatchRole.worker) {
        working++;
        sales += entry?.billedAmount ?? 0;
      }
      int? chance;
      String? clientName = entry?.clientName;
      if (role == PublicDemoWatchRole.interviewee) {
        final fit = aggregate.offerFitFor(id, proposal!.projectId);
        chance = fit?.clientChance;
        clientName =
            PublicDemoSalesDecisions.projectById(
              aggregate,
              proposal.projectId,
            )?.clientName ??
            '客先';
      }
      final isClientSide = role == PublicDemoWatchRole.worker;
      final slot = isClientSide
          ? (client++) % clientSlots.length
          : (desk++) % deskSlots.length;
      actors.add(
        PublicDemoWatchActor(
          id: id,
          name: face.name,
          role: role,
          hair: hair,
          slot: slot,
          index: actors.length,
          clientName: clientName,
          monthlyRate: entry?.monthlyRate,
          billedAmount: entry?.billedAmount,
          remainingMonths: entry?.remainingMonths,
          periodLabel: entry?.remainingMonths == null
              ? null
              : entry?.remainingLabel,
          chance: chance,
          personality: aggregate.personalityOf(id),
          growthSteps: aggregate.growthStepsOf(id),
        ),
      );
    }
    return PublicDemoWatchScene(
      actors: List.unmodifiable(actors),
      monthLabel: publicDemoMonthLabel(aggregate.state.month),
      cash: aggregate.state.cash,
      workingCount: working,
      headcount: faces.length,
      growthTotal: growth,
      salesTotal: sales,
    );
  }

  // ---- 時間 → 絵 ----

  /// 1か月の中の時間（0〜[cycle)）.
  static double phaseOf(double t) {
    final u = t % cycle;
    return u < 0 ? u + cycle : u;
  }

  /// 何か月目の見守りか（0から）.
  static int cycleIndexOf(double t) => (t / cycle).floor();

  /// 納品（売上が積み上がる）の時間.
  static double deliveryTime(int workerOrder) =>
      1.6 + 0.85 * math.min(workerOrder, 10);

  List<PublicDemoWatchActor> get workers =>
      actors.where((a) => a.role == PublicDemoWatchRole.worker).toList();

  /// [t] までに積み上がった今月の売上（円）.
  int earnedAt(double t) {
    final u = phaseOf(t);
    var sum = 0;
    final list = workers;
    for (var i = 0; i < list.length; i++) {
      if (u >= deliveryTime(i)) sum += list[i].billedAmount ?? 0;
    }
    return sum;
  }

  /// 月の進み（0〜1）.
  double progressAt(double t) => phaseOf(t) / cycle;

  PublicDemoWatchFrame frameOf(PublicDemoWatchActor actor, double t) {
    final u = phaseOf(t + actor.index * 1.1);
    final desk = deskSlots[actor.slot % deskSlots.length];
    final seat = Offset(desk.dx, desk.dy);
    switch (actor.role) {
      case PublicDemoWatchRole.worker:
        final site = clientSlots[actor.slot % clientSlots.length];
        final order = workers.indexOf(actor);
        final delivered = phaseOf(t);
        final popup =
            delivered >= deliveryTime(order) &&
                delivered < deliveryTime(order) + 1.6
            ? actor.billedAmount
            : null;
        // 月の頭に入口から客先の席へ歩く.
        if (delivered < 1.4) {
          return _walk(doorway, site, delivered / 1.4, bubble: null);
        }
        return PublicDemoWatchFrame(
          position: site,
          walking: false,
          facingLeft: false,
          seated: true,
          popupYen: popup,
          bubble: popup == null ? null : '納品！',
        );
      case PublicDemoWatchRole.interviewee:
        final room = actor.index.isEven ? meetingSeat : meetingSeat2;
        if (u < 3) return _walk(seat, room, u / 3);
        if (u < 9) {
          return PublicDemoWatchFrame(
            position: room,
            walking: false,
            facingLeft: false,
            seated: true,
            bubble: u < 5.5
                ? '面談します！'
                : actor.chance == null
                ? actor.line
                : '見込み${actor.chance}%',
          );
        }
        return _walk(room, seat, (u - 9) / 3);
      case PublicDemoWatchRole.pending:
        final wait = Offset(doorway.dx - 4 * (actor.index % 2), doorway.dy);
        return PublicDemoWatchFrame(
          position: wait,
          walking: false,
          facingLeft: false,
          seated: false,
          bubble: u > 4 && u < 8 ? '来月から参画！' : null,
        );
      case PublicDemoWatchRole.idle:
      case PublicDemoWatchRole.staff:
        return PublicDemoWatchFrame(
          position: seat,
          walking: false,
          facingLeft: false,
          seated: true,
          bubble: u > 5.5 && u < 9 ? actor.line : null,
        );
    }
  }

  /// [from] から [to] へ、横→縦の順に歩く（[progress] は 0〜1）.
  static PublicDemoWatchFrame _walk(
    Offset from,
    Offset to,
    double progress, {
    String? bubble,
  }) {
    final p = progress.clamp(0.0, 1.0);
    final dx = (to.dx - from.dx).abs();
    final dy = (to.dy - from.dy).abs();
    final total = dx + dy;
    final travelled = total * p;
    Offset pos;
    if (travelled <= dx) {
      pos = Offset(from.dx + (to.dx - from.dx).sign * travelled, from.dy);
    } else {
      pos = Offset(to.dx, from.dy + (to.dy - from.dy).sign * (travelled - dx));
    }
    final moving = p > 0 && p < 1 && total > 0;
    return PublicDemoWatchFrame(
      position: pos,
      walking: moving,
      facingLeft: to.dx < from.dx,
      seated: false,
      bubble: bubble,
    );
  }

  /// [t] までの見守りの記録（古い順）.
  List<PublicDemoWatchFeedLine> feedAt(double t) {
    final u = phaseOf(t);
    final lines = <PublicDemoWatchFeedLine>[
      PublicDemoWatchFeedLine(0, '$monthLabelの見守りを始めます'),
    ];
    final list = workers;
    for (var i = 0; i < list.length; i++) {
      final w = list[i];
      lines.add(
        PublicDemoWatchFeedLine(
          deliveryTime(i),
          '${w.name} 納品 +${publicDemoManYen(w.monthlyRate ?? 0)}'
          '（${w.clientName ?? '客先'}）',
          highlight: true,
        ),
      );
    }
    for (final a in actors) {
      final offset = a.index * 1.1;
      switch (a.role) {
        case PublicDemoWatchRole.interviewee:
          lines.add(
            PublicDemoWatchFeedLine(
              (3 - offset) % cycle,
              '${a.name}が${a.clientName ?? '客先'}の面談へ'
              '${a.chance == null ? '' : '（見込み${a.chance}%）'}',
            ),
          );
        case PublicDemoWatchRole.pending:
          lines.add(
            PublicDemoWatchFeedLine(
              4.5,
              '${a.name}は来月から${a.clientName ?? '客先'}へ',
            ),
          );
        case PublicDemoWatchRole.idle || PublicDemoWatchRole.staff:
          if (a.personality != null) {
            lines.add(
              PublicDemoWatchFeedLine(
                (6 - offset) % cycle,
                '${a.name}「${a.line}」',
              ),
            );
          }
        case PublicDemoWatchRole.worker:
          break;
      }
    }
    final seen = lines.where((l) => l.time <= u).toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    return seen;
  }
}
