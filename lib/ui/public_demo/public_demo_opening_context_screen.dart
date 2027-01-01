import 'package:flutter/material.dart';

import '../../app/browser_trial.dart';
import '../../game/public_demo/public_demo_play_mode.dart';
import '../../game/public_demo/public_demo_sales.dart';
import 'frame/public_demo_face.dart';
import 'public_demo_browser_trial.dart';

/// FIRST-FUN-YEAR P1 (Issue #229) の開始画面.
///
/// 1年目のガイドと開始画面の改良（Owner決定 2026-12-17、モックv4）:
///
/// - 上部は青地にタイトル「SES会社、はじめます」と、ひより（中央・大）・
///   創業メンバー2人の顔。2人の下にエンジニア歴と技術力の帯（数値ではなく
///   高／中／低＋一言）、ひよりの下に「総務・案内役」.
/// - 大きな橙の「経営を始める」ボタンは、画面の縦の真ん中に置く.
/// - そのすぐ下にガイドのオン/オフ（設定画面と同じ設定）.
/// - その下に目標（1年の目標と「4月：佐藤を案件に入れる」）と、お金
///   （資金と毎月の出費、何もしないときの来月末）.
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
    this.guideEnabled = true,
    this.onGuideChanged,
    this.productModeLabel,
  });

  /// `PublicDemoState.aprilStart().cash` のまま.
  final int startingCash;

  /// `PublicDemoSalary.baselineMonthlyExpenses` のまま.
  final int monthlyFixedCost;

  /// 創業メンバー（`publicDemoInitialEngineers` のまま）.
  final List<PublicDemoOpeningFounder> founders;

  /// 開始画面を閉じて4月のホームへ進む。見たことの記録は呼び出し側が行う.
  final VoidCallback onStart;

  /// 1年目のガイドのオン/オフ（設定画面と同じ設定）. [onGuideChanged] が
  /// null なら切り替えは出さない.
  final bool guideEnabled;
  final ValueChanged<bool>? onGuideChanged;

  /// 製品版の周回の遊び方の名前. 体験版は null.
  final String? productModeLabel;

  static const Color blue = Color(0xFF3F5A8C);
  static const Color orange = Color(0xFFEF6C00);
  static const Color red = Color(0xFFD32F2F);
  static const Color cashBlue = Color(0xFF1565C0);

  static String manYen(int yen) => '${(yen / 10000).round()}万円';

  /// 「経営を始める」ボタンの高さ.
  static const double startButtonHeight = 60;

  @override
  Widget build(BuildContext context) {
    final nextMonthEnd = startingCash - monthlyFixedCost;
    return Scaffold(
      key: const Key('public-demo-opening-context-screen'),
      backgroundColor: const Color(0xFFF5F7FB),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 縦が足りない画面（横向き・小さい窓）は、設計の高さで組んでから
            // 全体を縮める（はみ出しもスクロールも出さない）.
            if (constraints.maxHeight >= minDesignHeight) {
              return _content(nextMonthEnd, constraints.maxHeight);
            }
            final scale = constraints.maxHeight / minDesignHeight;
            return FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: constraints.maxWidth / scale,
                height: minDesignHeight,
                child: _content(nextMonthEnd, minDesignHeight),
              ),
            );
          },
        ),
      ),
    );
  }

  /// これより低い画面では全体を縮める.
  static const double minDesignHeight = 700;

  /// ボタンの中心が画面の縦の真ん中に来るよう、上の青地の高さを決める.
  Widget _content(int nextMonthEnd, double height) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(height: height / 2 - startButtonHeight / 2 - 14, child: _hero()),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          height: startButtonHeight,
          child: FilledButton(
            key: const Key('public-demo-opening-start-button'),
            style: FilledButton.styleFrom(
              backgroundColor: orange,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            onPressed: onStart,
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '経営を始める',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(width: 10),
                  Icon(Icons.chevron_right, size: 30),
                ],
              ),
            ),
          ),
        ),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (onGuideChanged != null) ...[
                _guideToggle(),
                const SizedBox(height: 8),
              ],
              Expanded(flex: 4, child: _goals()),
              const SizedBox(height: 8),
              Expanded(flex: 5, child: _money(nextMonthEnd)),
            ],
          ),
        ),
      ),
    ],
  );

  /// ガイドのオン/オフ（「経営を始める」のすぐ下）.
  Widget _guideToggle() => Container(
    key: const Key('public-demo-opening-guide'),
    padding: const EdgeInsets.fromLTRB(12, 2, 4, 4),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFDDE3EE)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Icon(Icons.support_agent, color: Color(0xFF2E7D32), size: 22),
            const SizedBox(width: 8),
            const Text(
              'ガイド',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const Spacer(),
            Text(
              guideEnabled ? 'オン' : 'オフ',
              key: const Key('public-demo-opening-guide-state'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: guideEnabled ? cashBlue : Colors.black54,
              ),
            ),
            Switch(
              key: const Key('public-demo-opening-guide-toggle'),
              value: guideEnabled,
              onChanged: onGuideChanged,
            ),
          ],
        ),
        const Text(
          'ひよりが9月まで次にやることを案内します。設定で変えられます',
          style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.2),
        ),
      ],
    ),
  );

  /// 青地のタイトルと3人の顔、2人の経歴と技術力.
  Widget _hero() => Container(
    key: const Key('public-demo-opening-hero'),
    decoration: const BoxDecoration(
      color: blue,
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
    ),
    padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 352,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (BrowserTrial.isBrowserTrial) _browserTrialRow(),
            const Text(
              'SES会社、はじめます',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              '社員を客先の案件に出して、その料金で稼ぐ会社です',
              key: Key('public-demo-opening-subtitle'),
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Container(
              key: const Key('public-demo-opening-play-rules'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              // [体験版1年制限] docs/TRIAL_BUILD_SWITCHES.md
              child: Text(
                productModeLabel != null
                    ? '製品版「$productModeLabel」（赤字続きで倒産）'
                    : PublicDemoPlayMode.isTrialUnlimitedYears
                    ? 'テスト版のため年数制限なし（年度末から継続可／赤字続きで倒産）'
                    : '体験版は1年経営（3月決算で終了／赤字続きで倒産）',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: founders.isNotEmpty
                      ? _founder(founders.first)
                      : const SizedBox.shrink(),
                ),
                const SizedBox(width: 6),
                Expanded(child: _hiyori()),
                const SizedBox(width: 6),
                Expanded(
                  child: founders.length > 1
                      ? _founder(founders[1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  /// ブラウザ体験版の札と、アプリ版の案内を開くボタン.
  Widget _browserTrialRow() => Builder(
    builder: (context) => Row(
      key: const Key('public-demo-opening-browser-trial'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const PublicDemoBrowserTrialBadge(fontSize: 12),
        const SizedBox(width: 4),
        TextButton(
          key: const Key('public-demo-opening-app-version'),
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            visualDensity: VisualDensity.compact,
          ),
          onPressed: () => showPublicDemoAppVersionDialog(context),
          child: const Text(
            'アプリ版はこちら ›',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              decoration: TextDecoration.underline,
              decorationColor: Colors.white,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _founder(PublicDemoOpeningFounder founder) => Column(
    key: Key('public-demo-opening-founder-${founder.id}'),
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(height: 14),
      PublicDemoFace(
        personId: founder.id,
        ring: PublicDemoFaceRing.waiting,
        size: 76,
        semanticLabel: '${founder.name}（待機）',
      ),
      const SizedBox(height: 4),
      _name(founder.name),
      const SizedBox(height: 4),
      _infoCard(
        key: Key('public-demo-opening-skill-${founder.id}'),
        children: [
          Text(
            'エンジニア歴${founder.years}年',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          Text(
            founder.language,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: const Color(0xFFE3ECFA),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '技術力 ${founder.techBand}',
              key: Key('public-demo-opening-tech-${founder.id}'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: cashBlue,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            founder.comment,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    ],
  );

  Widget _hiyori() => Column(
    key: const Key('public-demo-opening-hiyori'),
    mainAxisSize: MainAxisSize.min,
    children: [
      const PublicDemoFace(
        personId: 'hiyori',
        ring: PublicDemoFaceRing.staff,
        size: 96,
        semanticLabel: '佐倉ひより（総務）',
      ),
      const SizedBox(height: 4),
      _name('佐倉ひより'),
      const SizedBox(height: 4),
      _infoCard(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(
              color: PublicDemoFacePalette.staff,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '総務・案内役',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'ようこそ！最初は佐藤さんの提案からです',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    ],
  );

  Widget _name(String name) => Text(
    name,
    maxLines: 1,
    style: const TextStyle(
      color: Colors.white,
      fontSize: 15,
      fontWeight: FontWeight.w800,
    ),
  );

  Widget _infoCard({Key? key, required List<Widget> children}) => Container(
    key: key,
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(mainAxisSize: MainAxisSize.min, children: children),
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
          text: '企業価値（純資金+稼ぐ力−待機・固定費など）を上げる',
          trailing: const Icon(Icons.trending_up, color: cashBlue, size: 30),
        ),
        const Divider(height: 1),
        _goalRow(
          key: const Key('public-demo-opening-goal-april'),
          label: '4月',
          text: '${founders.isEmpty ? '佐藤' : founders.first.surname}を案件に提案する',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final founder in founders.take(1))
                Padding(
                  padding: const EdgeInsets.only(right: 2),
                  child: PublicDemoFace(
                    personId: founder.id,
                    ring: PublicDemoFaceRing.waiting,
                    size: 30,
                  ),
                ),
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

  /// 「Java / SQL・開発経験3年」（名簿のまま）.
  final String summary;

  /// 姓（「佐藤」）.
  String get surname => name.split(' ').first;

  /// エンジニア歴（[summary] の「経験3年」から）.
  int get years =>
      int.tryParse(RegExp(r'経験(\d+)年').firstMatch(summary)?.group(1) ?? '') ??
      0;

  /// 主な言語（[summary] の先頭）.
  String get language => summary.split(RegExp(r'[ /・]')).first;

  /// 技術力の帯（数値は出さない）: 面談でのスキルの合い（名簿の値）から.
  String get techBand {
    final fit = _skillFit;
    if (fit == null) return '中';
    return fit >= 85
        ? '高'
        : fit >= 65
        ? '中'
        : '低〜中';
  }

  /// 技術力の一言.
  String get comment {
    final fit = _skillFit;
    if (fit == null) return '';
    return fit >= 65 ? '面談に通りやすい' : '伸びしろあり';
  }

  int? get _skillFit => publicDemoInitialEngineers
      .where((e) => e.id == id)
      .firstOrNull
      ?.interviewProfile
      .skillFit;
}
