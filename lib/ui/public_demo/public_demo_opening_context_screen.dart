import 'package:flutter/material.dart';

import 'frame/public_demo_face.dart';

/// FIRST-FUN-YEAR P1 (Issue #229) の開始画面.
///
/// 第3.5段階プレイ検証の補足（Owner承認済み）: 5枚の文字カードを「次へ」で
/// 送る形をやめ、モックv3とつながる1枚の開始画面にする。
///
/// - 上部は青地にタイトル「SES会社、はじめます」と、ひより（中央・大）・
///   創業メンバー2人の大きな顔。髪の色はモックv3と同じ（佐藤＝紺、鈴木＝茶、
///   ひより＝ピンク）、縁取りは待機＝灰、総務＝紫。名前と役割チップだけ添える。
/// - 目標は大きく2つだけ（1年の目標と4月の目標）。説明の段落はない。
/// - お金は大きな数字と棒（資金と毎月の出費、何もしないときの来月末）。
///   細かい金額は出さず、万円単位にする。
/// - ひよりの吹き出し1行と、大きな橙の「経営を始める」ボタン1つ.
///
/// 表示する数字（[startingCash]・[monthlyFixedCost]・[founders]）は今までどおり
/// 呼び出し側が Finance/Payroll/名簿から渡す。この画面は計算し直さず、
/// セーブにも触れない（開始フローの挙動は変えない）.
class PublicDemoOpeningContextScreen extends StatelessWidget {
  const PublicDemoOpeningContextScreen({
    super.key,
    required this.startingCash,
    required this.monthlyFixedCost,
    required this.founders,
    required this.onStart,
  });

  /// `PublicDemoState.aprilStart().cash` のまま.
  final int startingCash;

  /// `PublicDemoSalary.baselineMonthlyExpenses` のまま.
  final int monthlyFixedCost;

  /// 創業メンバー（`publicDemoInitialEngineers` のまま）.
  final List<PublicDemoOpeningFounder> founders;

  /// 開始画面を閉じて4月のホームへ進む。見たことの記録は呼び出し側が行う.
  final VoidCallback onStart;

  static const Color blue = Color(0xFF3F5A8C);
  static const Color orange = Color(0xFFEF6C00);
  static const Color red = Color(0xFFD32F2F);
  static const Color cashBlue = Color(0xFF1565C0);

  static String manYen(int yen) => '${(yen / 10000).round()}万円';

  @override
  Widget build(BuildContext context) {
    final nextMonthEnd = startingCash - monthlyFixedCost;
    return Scaffold(
      key: const Key('public-demo-opening-context-screen'),
      backgroundColor: const Color(0xFFF5F7FB),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final content = _content(nextMonthEnd);
            // 縦が足りない画面（横向き・小さい窓）は、設計の高さで組んでから
            // 全体を縮める（はみ出しもスクロールも出さない）.
            if (constraints.maxHeight >= minDesignHeight) return content;
            final scale = constraints.maxHeight / minDesignHeight;
            return FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: constraints.maxWidth / scale,
                height: minDesignHeight,
                child: content,
              ),
            );
          },
        ),
      ),
    );
  }

  /// これより低い画面では全体を縮める.
  static const double minDesignHeight = 700;

  Widget _content(int nextMonthEnd) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(flex: 11, child: _hero()),
      Expanded(
        flex: 17,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: _goals()),
              const SizedBox(height: 8),
              Expanded(flex: 5, child: _money(nextMonthEnd)),
              const SizedBox(height: 8),
              Expanded(flex: 2, child: _hiyoriLine()),
              const SizedBox(height: 10),
              SizedBox(
                height: 60,
                child: FilledButton(
                  key: const Key('public-demo-opening-start-button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: orange,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: onStart,
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '経営を始める',
                      style: TextStyle(
                        fontSize: 22,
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
    ],
  );

  /// 青地のタイトルと3人の大きな顔.
  Widget _hero() => Container(
    key: const Key('public-demo-opening-hero'),
    color: blue,
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'SES会社、はじめます',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (founders.isNotEmpty) _person(founders.first, 88),
              const SizedBox(width: 14),
              _personBadge(
                key: const Key('public-demo-opening-hiyori'),
                face: const PublicDemoFace(
                  personId: 'hiyori',
                  ring: PublicDemoFaceRing.staff,
                  size: 120,
                  semanticLabel: '佐倉ひより（総務）',
                ),
                name: '佐倉ひより',
                role: '総務',
                roleColor: PublicDemoFacePalette.staff,
              ),
              const SizedBox(width: 14),
              if (founders.length > 1) _person(founders[1], 88),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _person(PublicDemoOpeningFounder founder, double size) => _personBadge(
    key: Key('public-demo-opening-founder-${founder.id}'),
    face: PublicDemoFace(
      personId: founder.id,
      ring: PublicDemoFaceRing.waiting,
      size: size,
      semanticLabel: '${founder.name}（待機）',
    ),
    name: founder.name,
    role: '待機',
    roleColor: PublicDemoFacePalette.waiting,
  );

  Widget _personBadge({
    required Key key,
    required Widget face,
    required String name,
    required String role,
    required Color roleColor,
  }) => Column(
    key: key,
    mainAxisSize: MainAxisSize.min,
    children: [
      face,
      const SizedBox(height: 6),
      Text(
        name,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 3),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: roleColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: Text(
          role,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ],
  );

  /// 白いカード. 中身が入りきらないときは中身ごと縮める（はみ出さない）.
  Widget _card({required Key key, required Widget child}) => Container(
    key: key,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFDDE3EE)),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: constraints.maxWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(child: child),
          ),
        ),
      ),
    ),
  );

  /// 目標は2つだけ.
  Widget _goals() => _card(
    key: const Key('public-demo-opening-goal'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _goalRow(
          key: const Key('public-demo-opening-goal-year'),
          label: '1年の目標',
          text: '企業価値を上げる',
          trailing: const Icon(Icons.trending_up, color: cashBlue, size: 30),
        ),
        const Divider(height: 1),
        _goalRow(
          key: const Key('public-demo-opening-goal-april'),
          label: '4月',
          text: '2人を案件に入れる',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final founder in founders.take(2))
                Padding(
                  padding: const EdgeInsets.only(right: 2),
                  child: PublicDemoFace(
                    personId: founder.id,
                    ring: PublicDemoFaceRing.waiting,
                    size: 30,
                  ),
                ),
              const Icon(Icons.arrow_forward, color: orange, size: 26),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _goalRow({
    required Key key,
    required String label,
    required String text,
    required Widget trailing,
  }) => Row(
    key: key,
    children: [
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label：',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.black54,
                  ),
                ),
                TextSpan(
                  text: text,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(width: 6),
      trailing,
    ],
  );

  /// 資金と毎月の出費を大きな数字と棒で.
  Widget _money(int nextMonthEnd) => _card(
    key: const Key('public-demo-opening-money'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _moneyRow(
          key: const Key('public-demo-opening-cash'),
          label: '資金',
          value: manYen(startingCash),
          color: cashBlue,
          barFactor: 1,
        ),
        _moneyRow(
          key: const Key('public-demo-opening-expense'),
          label: '毎月の出費',
          value: '−${manYen(monthlyFixedCost)}',
          color: red,
          barFactor: startingCash <= 0
              ? 0.05
              : (monthlyFixedCost / startingCash).clamp(0.05, 1.0),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            key: const Key('public-demo-opening-risk'),
            TextSpan(
              children: [
                const TextSpan(text: '何もしないと、来月末は'),
                TextSpan(
                  text: manYen(nextMonthEnd),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: red,
                  ),
                ),
              ],
            ),
            style: const TextStyle(fontSize: 15, color: Colors.black87),
          ),
        ),
      ],
    ),
  );

  Widget _moneyRow({
    required Key key,
    required String label,
    required String value,
    required Color color,
    required double barFactor,
  }) => Column(
    key: key,
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$label　',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.black54,
                ),
              ),
              TextSpan(
                text: value,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 3),
      FractionallySizedBox(
        widthFactor: barFactor,
        child: Container(
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(5),
          ),
        ),
      ),
    ],
  );

  /// ひよりの吹き出し1行.
  Widget _hiyoriLine() => Row(
    key: const Key('public-demo-opening-hiyori-line'),
    children: [
      const PublicDemoFace(
        personId: 'hiyori',
        ring: PublicDemoFaceRing.staff,
        size: 40,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFCE4EC),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'まずは2人を案件に入れましょう。私が案内します',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    ],
  );
}

class PublicDemoOpeningFounder {
  const PublicDemoOpeningFounder({
    required this.name,
    required this.summary,
    this.id = '',
  });

  /// 顔の髪の色を決める社員ID（`eng-01` など）.
  final String id;
  final String name;
  final String summary;
}
