import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_enterprise_value.dart';
import '../asset_paths.dart';
import '../theme.dart';
import 'frame/public_demo_departed.dart';
import 'frame/public_demo_face.dart';
import 'frame/public_demo_value_breakdown.dart';
import 'public_demo_year_end_display_data.dart';

/// 年度末の金額は万円で出す（Owner決定 2026-12-20: ¥10,461,000 のような桁表示
/// はやめて「1,046万円」にそろえる）.
String publicDemoYearEndMan(int yen) {
  final man = (yen / 10000).round();
  final digits = man.abs().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '${man < 0 ? '−' : ''}$digits万円';
}

/// 増減（＋／−つき）.
String publicDemoYearEndSignedMan(int yen) {
  final text = publicDemoYearEndMan(yen.abs());
  return yen > 0 ? '+$text' : (yen < 0 ? '−$text' : text);
}

Color _titleColor(PublicDemoCompanyTitle title) => switch (title) {
  PublicDemoCompanyTitle.s => const Color(0xFFF9A825),
  PublicDemoCompanyTitle.a => const Color(0xFF2E7D32),
  PublicDemoCompanyTitle.b => const Color(0xFF1565C0),
  PublicDemoCompanyTitle.c => const Color(0xFF6D4C41),
  PublicDemoCompanyTitle.d => const Color(0xFF9E9E9E),
};

String _hiyoriAsset(PublicDemoCompanyTitle title) => switch (title) {
  PublicDemoCompanyTitle.s ||
  PublicDemoCompanyTitle.a ||
  PublicDemoCompanyTitle.b => AssetPaths.navigatorJoy,
  PublicDemoCompanyTitle.c => AssetPaths.navigatorNormal,
  PublicDemoCompanyTitle.d => AssetPaths.navigatorCaution,
};

Widget _hiyori(String asset, {double size = 88}) => ClipOval(
  child: Image.asset(
    asset,
    width: size,
    height: size,
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => SizedBox(
      width: size,
      height: size,
      child: const Icon(Icons.face, size: 40),
    ),
  ),
);

/// ひよりの吹き出し（顔＋ひとこと）.
class _HiyoriBubble extends StatelessWidget {
  const _HiyoriBubble({
    required this.asset,
    required this.text,
    this.textKey,
    this.avatarSize = 88,
  });

  final double avatarSize;

  final String asset;
  final String text;
  final Key? textKey;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      _hiyori(asset, size: avatarSize),
      const SizedBox(width: 10),
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: SesTheme.primaryBlue.withValues(alpha: .35),
            ),
          ),
          child: Text(
            text,
            key: textKey,
            style: const TextStyle(fontSize: 15, height: 1.4),
          ),
        ),
      ),
    ],
  );
}

/// 前年比（企業価値の増減）. 1年目や記録がないときは「前年なし」.
class _YearOverYear extends StatelessWidget {
  const _YearOverYear({super.key, required this.delta, required this.previous});

  final int? delta;
  final int? previous;

  @override
  Widget build(BuildContext context) {
    final d = delta;
    final p = previous;
    if (d == null || p == null) {
      return const Text(
        '前年比：なし（初めての決算）',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: Colors.black54),
      );
    }
    final color = d > 0
        ? const Color(0xFF2E7D32)
        : d < 0
        ? const Color(0xFFD32F2F)
        : Colors.black54;
    final percent = (d * 100 / p).round();
    final sign = d > 0 ? '+' : (d < 0 ? '−' : '±');
    return Text(
      '前年比 $sign${publicDemoYearEndMan(d.abs())}'
      '（$sign${percent.abs()}%）',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color),
    );
  }
}

/// C・B・A・S の線（その年の下限）. 今の企業価値がどの線まで届いたかを、
/// 4つの札で並べる（届いた線は塗る）.
class _TitleLines extends StatelessWidget {
  const _TitleLines({
    super.key,
    required this.year,
    required this.value,
    required this.reached,
  });

  final int year;
  final int value;
  final PublicDemoCompanyTitle reached;

  @override
  Widget build(BuildContext context) {
    final lines = PublicDemoCompanyTitle.linesForYear(year);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$year年目の称号の線',
          style: const TextStyle(fontSize: 11.5, color: Colors.black54),
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            for (final (title, line) in lines)
              Expanded(
                child: Container(
                  key: Key('public-demo-year-end-line-${title.label}'),
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: value >= line
                        ? _titleColor(title).withValues(alpha: .18)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: title == reached
                          ? _titleColor(title)
                          : Colors.black26,
                      width: title == reached ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title.label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: value >= line
                              ? _titleColor(title)
                              : Colors.black45,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          publicDemoYearEndMan(line),
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: color.withValues(alpha: .5)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 26),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 12)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );
}

/// 年度末の結果報告（Owner決定 2026-12-20: スクロールの文字一覧をやめ、
/// タップで進めるページ送りにする）.
///
/// 1: 称号と企業価値　2: 資金と人員　3: 創業社員の成長　4: ひよりの年度総括
/// ＋ 次へのボタン. 各ページは360×800でスクロールなし. 進捗ドットと「次へ」.
class PublicDemoYearEndPager extends StatefulWidget {
  const PublicDemoYearEndPager({
    super.key,
    required this.data,
    required this.onReplay,
    this.onUpgrade,
    this.enterpriseValue,
    this.policyLine,
    this.termNumber = 1,
    this.onContinue,
    this.onNextTerm,
    this.nextTermLabel,
    this.replayLabel = '4月からもう一度',
    this.isReplaying = false,
    this.cardKey = const Key('public-demo-year-end-pager'),
    this.limitNotice,
  });

  /// [体験版1年制限] 最後のページに出す一文. 制限のない遊び方では null.
  final String? limitNotice;

  final PublicDemoYearEndDisplayData data;
  final PublicDemoEnterpriseValueBreakdown? enterpriseValue;
  final String? policyLine;
  final int termNumber;

  /// 「（N+1）年目へ進む」. 現金・社員・参画・取引先・信頼度を引き継ぐ.
  /// 進めない遊び方では `null`.
  final VoidCallback? onContinue;

  /// 進めないとき、同じ遊び方で新しい会社を始める.
  final VoidCallback? onNextTerm;
  final String? nextTermLabel;
  final VoidCallback onReplay;

  /// 未購入で体験版を終えたときの、製品版の購入の入口. それ以外は null.
  final VoidCallback? onUpgrade;
  final String replayLabel;
  final bool isReplaying;
  final Key cardKey;

  static const int pageCount = 4;

  @override
  State<PublicDemoYearEndPager> createState() => _PublicDemoYearEndPagerState();
}

class _PublicDemoYearEndPagerState extends State<PublicDemoYearEndPager> {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int page) => _controller.animateToPage(
    page.clamp(0, PublicDemoYearEndPager.pageCount - 1),
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOut,
  );

  PublicDemoCompanyTitle get _title =>
      widget.enterpriseValue?.title ?? PublicDemoCompanyTitle.c;

  /// 1ページ分. 入りきるときは中央寄せ、入りきらない（画面が低い・文字を
  /// 大きくしている・下のボタンが多い）ときは縦にスクロールする. 以前は
  /// スクロールできない Column だったので、下が切れて読めなかった.
  Widget _pageShell(List<Widget> children, {String? heading}) =>
      _ScrollablePage(
        children: [
          if (heading != null) ...[
            Text(
              heading,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
          ],
          ...children,
        ],
      );

  Widget _page1() {
    final value = widget.enterpriseValue;
    final title = _title;
    final color = _titleColor(title);
    final year = widget.termNumber;
    return _pageShell(heading: '第$year期 決算', [
      Center(
        child: Container(
          key: const Key('public-demo-year-end-title-badge'),
          width: 88,
          height: 88,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: .15),
            border: Border.all(color: color, width: 5),
          ),
          child: Text(
            title.label,
            style: TextStyle(
              fontSize: 52,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        '称号 ${title.label}（${title.description}）',
        key: const Key('public-demo-year-end-title'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14),
      ),
      const SizedBox(height: 14),
      const Text('企業価値', textAlign: TextAlign.center),
      if (value != null)
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            publicDemoYearEndMan(value.value),
            key: const Key('public-demo-year-end-enterprise-value'),
            style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900),
          ),
        ),
      if (value != null)
        _YearOverYear(
          key: const Key('public-demo-year-end-yoy'),
          delta: publicDemoYearEndDelta(
            value.value,
            widget.data.previousYearValue,
          ),
          previous: widget.data.previousYearValue,
        ),
      const SizedBox(height: 8),
      _TitleLines(
        key: const Key('public-demo-year-end-lines'),
        year: year,
        value: value?.value ?? 0,
        reached: title,
      ),
      const SizedBox(height: 12),
      _HiyoriBubble(
        avatarSize: 60,
        asset: _hiyoriAsset(title),
        textKey: const Key('public-demo-year-end-hiyori-line'),
        text: publicDemoYearEndHiyoriLine(
          title: title,
          value: value?.value ?? 0,
          year: year,
          previousYearValue: widget.data.previousYearValue,
        ),
      ),
    ]);
  }

  Widget _page2() {
    final d = widget.data;
    final value = widget.enterpriseValue;
    final up = d.cashDelta >= 0;
    final deltaColor = up ? const Color(0xFF2E7D32) : const Color(0xFFD32F2F);
    return _pageShell(heading: '資金と人員', [
      Container(
        key: const Key('public-demo-year-end-cash'),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: deltaColor.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: deltaColor.withValues(alpha: .5)),
        ),
        child: Column(
          children: [
            const Text('現金'),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                publicDemoYearEndMan(d.finalCash),
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Text(
              '期首 ${publicDemoYearEndMan(d.startingCash)} → '
              '${d.cashDelta == 0 ? '±0万円' : '${d.cashDelta > 0 ? '+' : '−'}${publicDemoYearEndMan(d.cashDelta.abs())}'}',
              key: const Key('public-demo-year-end-cash-delta'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: deltaColor,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: _StatTile(
              icon: Icons.groups,
              color: SesTheme.primaryBlue,
              label: '社員',
              value: '${d.finalEmployeeCount}名',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatTile(
              icon: Icons.work,
              color: const Color(0xFF2E7D32),
              label: '参画',
              value: '${d.finalParticipatingCount}名',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatTile(
              icon: Icons.hourglass_bottom,
              color: d.finalWaitingCount > 0
                  ? const Color(0xFFEF6C00)
                  : const Color(0xFF9E9E9E),
              label: '待機',
              value: '${d.finalWaitingCount}名',
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        d.annualHireCount > 0 ? 'この一年の採用 ${d.annualHireCount}名' : 'この一年の採用 なし',
        key: const Key('public-demo-year-end-hires'),
        textAlign: TextAlign.center,
      ),
      if (d.departed.isNotEmpty) ...[
        const SizedBox(height: 8),
        PublicDemoYearDepartedBlock(list: d.departed),
      ],
      if (value != null) ...[
        const SizedBox(height: 6),
        Text(
          '企業価値の内訳  '
          '${PublicDemoValueBreakdownText.line(value, publicDemoYearEndMan)}',
          key: const Key('public-demo-year-end-breakdown'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
      ],
    ]);
  }

  Widget _page3() {
    final founders = widget.data.founderGrowth;
    return _pageShell(heading: '創業社員の成長', [
      for (final f in founders)
        Padding(
          key: Key('public-demo-year-end-founder-growth-${f.engineerId}'),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              PublicDemoFace(
                personId: f.engineerId,
                size: 84,
                mouth: f.capabilityDelta > 0
                    ? PublicDemoMouth.smile
                    : PublicDemoMouth.flat,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text('能力 ${f.initialCapability} → ${f.currentCapability}'),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (f.capabilityDelta > 0
                                    ? const Color(0xFF2E7D32)
                                    : Colors.grey)
                                .withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${f.capabilityDelta >= 0 ? '+' : '−'}${f.capabilityDelta.abs()}',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: f.capabilityDelta > 0
                              ? const Color(0xFF2E7D32)
                              : Colors.black54,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
    ]);
  }

  Widget _page4() {
    final policy = widget.policyLine;
    return _pageShell(heading: 'ひよりの年度総括', [
      _HiyoriBubble(
        asset: _hiyoriAsset(_title),
        text: publicDemoYearEndHiyoriSummary(widget.data),
        textKey: const Key('public-demo-year-end-hiyori-summary'),
      ),
      if (policy != null) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: SesTheme.primaryBlue.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            policy,
            key: const Key('public-demo-year-end-policy'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ]);
  }

  Widget _dots() => Row(
    key: const Key('public-demo-year-end-dots'),
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < PublicDemoYearEndPager.pageCount; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: i == _page ? 22 : 9,
          height: 9,
          decoration: BoxDecoration(
            color: i == _page ? SesTheme.primaryBlue : Colors.black26,
            borderRadius: BorderRadius.circular(5),
          ),
        ),
    ],
  );

  Widget _lastPageButtons() {
    final w = widget;
    final continueCb = w.onContinue;
    final nextCb = w.onNextTerm;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (w.limitNotice != null) ...[
          Text(
            w.limitNotice!,
            key: const Key('public-demo-year-end-limit-notice'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
        ],
        if (w.onUpgrade != null) ...[
          FilledButton.tonal(
            key: const Key('public-demo-year-end-upgrade-button'),
            onPressed: w.isReplaying ? null : w.onUpgrade,
            child: const Text('製品版で遊び方を増やす'),
          ),
          const SizedBox(height: 6),
        ],
        if (continueCb != null) ...[
          FilledButton(
            key: const Key('public-demo-year-end-continue-button'),
            onPressed: w.isReplaying ? null : continueCb,
            child: Text('${w.termNumber + 1}年目へ進む'),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 3, bottom: 6),
            child: Text(
              '現金・社員・参画・取引先・信頼度を引き継ぎます。',
              key: Key('public-demo-year-end-continue-note'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
        ] else if (nextCb != null) ...[
          FilledButton(
            key: const Key('public-demo-year-end-next-term-button'),
            onPressed: w.isReplaying ? null : nextCb,
            child: Text(
              w.isReplaying
                  ? '準備中…'
                  : '新しい会社を最初から始める'
                        '${w.nextTermLabel == null ? '' : '（${w.nextTermLabel}）'}',
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 3, bottom: 6),
            child: Text(
              '引き継ぎなし・同じ遊び方で1年目4月から新規開始します。',
              key: Key('public-demo-year-end-next-term-note'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
        ],
        (continueCb != null || nextCb != null)
            ? OutlinedButton(
                key: const Key('public-demo-year-end-replay-button'),
                onPressed: w.isReplaying ? null : w.onReplay,
                child: Text(w.isReplaying ? '再開準備中…' : w.replayLabel),
              )
            : FilledButton(
                key: const Key('public-demo-year-end-replay-button'),
                onPressed: w.isReplaying ? null : w.onReplay,
                child: Text(w.isReplaying ? '再開準備中…' : w.replayLabel),
              ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == PublicDemoYearEndPager.pageCount - 1;
    return LayoutBuilder(
      key: widget.cardKey,
      builder: (context, constraints) => Column(
        children: [
          Expanded(
            child: PageView(
              key: const Key('public-demo-year-end-pages'),
              controller: _controller,
              onPageChanged: (i) => setState(() => _page = i),
              children: [_page1(), _page2(), _page3(), _page4()],
            ),
          ),
          _dots(),
          // 最後のページはボタンが多い. 画面が低いときにボタンが画面の外へ
          // 出ないよう、高さの上限を決めてその中でスクロールさせる.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * .6),
            child: SingleChildScrollView(
              key: const Key('public-demo-year-end-actions-scroll'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: last
                  ? _lastPageButtons()
                  : Row(
                      children: [
                        if (_page > 0)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: OutlinedButton(
                              key: const Key('public-demo-year-end-page-prev'),
                              onPressed: () => _go(_page - 1),
                              child: const Text('戻る'),
                            ),
                          ),
                        Expanded(
                          child: FilledButton(
                            key: const Key('public-demo-year-end-page-next'),
                            onPressed: () => _go(_page + 1),
                            child: const Text('次へ'),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 年度結果の1ページ. 高さが足りないときだけスクロールし、そのときは
/// スクロールバーで「下がある」ことを示す.
class _ScrollablePage extends StatefulWidget {
  const _ScrollablePage({required this.children});

  final List<Widget> children;

  @override
  State<_ScrollablePage> createState() => _ScrollablePageState();
}

class _ScrollablePageState extends State<_ScrollablePage> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Scrollbar(
      controller: _scroll,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - 12).clamp(0, double.infinity),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: widget.children,
          ),
        ),
      ),
    ),
  );
}

/// 会計タブの「第N期終了」の入口（結果そのものはページ送りで見る）.
class PublicDemoYearEndResultCard extends StatelessWidget {
  const PublicDemoYearEndResultCard({
    super.key,
    required this.data,
    required this.onReplay,
    this.onUpgrade,
    this.onOpenResult,
    this.onContinue,
    this.onNextTerm,
    this.nextTermLabel,
    this.replayLabel = '4月からもう一度',
    this.termNumber = 1,
    this.isReplaying = false,
    this.enterpriseValue,
    this.cardKey = const Key('public-demo-fiscal-year-complete'),
    this.limitNotice,
  });

  /// [体験版1年制限] 制限のない遊び方では null.
  final String? limitNotice;

  final Key cardKey;
  final PublicDemoEnterpriseValueBreakdown? enterpriseValue;
  final PublicDemoYearEndDisplayData data;
  final VoidCallback onReplay;

  /// 未購入で体験版を終えたときの、製品版の購入の入口. それ以外は null.
  final VoidCallback? onUpgrade;

  /// ページ送りの結果を開く.
  final VoidCallback? onOpenResult;
  final VoidCallback? onContinue;
  final VoidCallback? onNextTerm;
  final String? nextTermLabel;
  final String replayLabel;
  final int termNumber;
  final bool isReplaying;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: cardKey,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('第$termNumber期終了', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text('1年間の経営が終了しました。'),
            if (limitNotice != null) ...[
              const SizedBox(height: 4),
              Text(
                limitNotice!,
                key: const Key('public-demo-year-end-card-limit-notice'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
            if (enterpriseValue != null) ...[
              const SizedBox(height: 8),
              Text(
                '企業価値 ${publicDemoYearEndMan(enterpriseValue!.value)}'
                '・称号 ${enterpriseValue!.title.label}',
                key: const Key('public-demo-year-end-card-value'),
                style: theme.textTheme.titleMedium,
              ),
            ],
            const SizedBox(height: 12),
            if (onUpgrade != null) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  key: const Key('public-demo-year-end-upgrade-button'),
                  onPressed: isReplaying ? null : onUpgrade,
                  child: const Text('製品版で遊び方を増やす'),
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (onOpenResult != null)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const Key('public-demo-year-end-open-result'),
                  onPressed: onOpenResult,
                  child: const Text('年度結果を見る'),
                ),
              ),
            if (onContinue != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('public-demo-year-end-continue-button'),
                  onPressed: isReplaying ? null : onContinue,
                  child: Text('${termNumber + 1}年目へ進む'),
                ),
              ),
            ] else if (onNextTerm != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('public-demo-year-end-next-term-button'),
                  onPressed: isReplaying ? null : onNextTerm,
                  child: Text(
                    isReplaying
                        ? '準備中…'
                        : '新しい会社を最初から始める'
                              '${nextTermLabel == null ? '' : '（$nextTermLabel）'}',
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '引き継ぎなし・同じ遊び方で1年目4月から新規開始します。',
                key: Key('public-demo-year-end-next-term-note'),
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: (onContinue == null && onNextTerm == null)
                  ? FilledButton(
                      key: const Key('public-demo-year-end-replay-button'),
                      onPressed: isReplaying ? null : onReplay,
                      child: Text(isReplaying ? '再開準備中…' : replayLabel),
                    )
                  : OutlinedButton(
                      key: const Key('public-demo-year-end-replay-button'),
                      onPressed: isReplaying ? null : onReplay,
                      child: Text(isReplaying ? '再開準備中…' : replayLabel),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 年度結果のシート（ページ送り）. 3月の経営結果のあと、ホームの「年度結果を
/// 見る」、会計タブの入口から開く.
Future<void> showPublicDemoYearEndSheet(
  BuildContext context, {
  required PublicDemoYearEndDisplayData data,
  required PublicDemoEnterpriseValueBreakdown enterpriseValue,
  required String? policyLine,
  required VoidCallback onReplay,
  required bool isReplaying,
  VoidCallback? onUpgrade,
  VoidCallback? onContinue,
  VoidCallback? onNextTerm,
  String? nextTermLabel,
  String replayLabel = '4月からもう一度',
  int termNumber = 1,
  String? limitNotice,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  // ステータスバー・ノッチの下から始める（付けないと上の余白が消されて、
  // 「閉じる」が隠れる端末がある）.
  useSafeArea: true,
  enableDrag: false,
  constraints: const BoxConstraints(maxWidth: 480),
  builder: (sheetContext) => SafeArea(
    child: SizedBox(
      key: const Key('public-demo-year-end-sheet'),
      height: MediaQuery.sizeOf(sheetContext).height * 0.94,
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const Key('public-demo-year-end-sheet-close'),
              onPressed: () => Navigator.of(sheetContext).pop(),
              icon: const Icon(Icons.close),
              label: const Text('閉じる'),
            ),
          ),
          Expanded(
            child: PublicDemoYearEndPager(
              cardKey: const Key('public-demo-year-end-sheet-card'),
              data: data,
              enterpriseValue: enterpriseValue,
              policyLine: policyLine,
              isReplaying: isReplaying,
              termNumber: termNumber,
              nextTermLabel: nextTermLabel,
              replayLabel: replayLabel,
              limitNotice: limitNotice,
              onContinue: onContinue == null
                  ? null
                  : () {
                      Navigator.of(sheetContext).pop();
                      onContinue();
                    },
              onNextTerm: onNextTerm == null
                  ? null
                  : () {
                      Navigator.of(sheetContext).pop();
                      onNextTerm();
                    },
              onReplay: () {
                Navigator.of(sheetContext).pop();
                onReplay();
              },
              onUpgrade: onUpgrade == null
                  ? null
                  : () {
                      Navigator.of(sheetContext).pop();
                      onUpgrade();
                    },
            ),
          ),
        ],
      ),
    ),
  ),
);
