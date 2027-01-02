import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// 専門用語の短い説明（2026-12-20 テストプレイ）.
///
/// 単価・参画・待機・信頼度・BP などは、初めて見る人には分からない。
/// 用語の横の「？」やラベルを押すと、1〜2行の説明が出る.
class PublicDemoGlossary {
  const PublicDemoGlossary._();

  /// 用語 → 1〜2行の説明.
  static const Map<String, String> terms = {
    '単価': '客先から毎月もらう、その人1人ぶんの料金。ここから人件費を引いたものが会社の粗利です。',
    '単価の変動':
        '同じ取引先の同じ案件は、元の単価が毎月同じです。募集中の単価が月で変わるのは、'
        '①業界ニュースが出ている間（案件に「ニュース±N万」。終わると戻る）、'
        '②営業担当の上乗せがあるとき（営業担当で額が変わる）です。'
        '盛る・期待値の調整は人ごとに加減します。'
        '参画中の契約の単価は、更新の交渉や出来事がなければ変わりません。',
    '参画': '社員が客先の案件に入って働き始めること。参画中の人の単価が売上になります。',
    '待機': '案件に入れていない状態。売上がないまま、人件費だけが毎月かかります。',
    '稼ぐ力':
        '参画中の人の「単価−人件費」の月合計（BPを含む。人件費に賞与は含みません）。企業価値では、参画決定の人（来月から稼働）の分も足して6か月分を数え、実績の浅い分・定着の割引・BP契約の残り分は別の行で引きます。',
    '定着係数':
        '社員の満足度の平均で決まる、稼ぐ力に掛ける係数。平均70以上で1.0、50以上で0.85、それ未満で0.7。引かれる分を「定着の割引」と呼びます。',
    '定着の割引': '自社社員の稼ぐ力（6か月分）のうち、定着係数で数えない分。社員の満足度の平均が70以上なら0です。',
    'BP契約の残り分': 'BPの契約が6か月より先に終わるため、企業価値に数えない分。',
    '行動':
        '毎月使える行動の回数。営業・面談・1on1・接待などで1回ずつ減り、月を進めると回復します。「行動1」は行動を1回使う、「なし」は行動もお金もかからない、という意味です。',
    '粗利':
        '1人ぶんの「単価−人件費」（BPなら「単価−支払い」）。人件費は月給+社会保険など15%で、賞与は含みません（賞与は払う月に別に出ます）。採用の提示画面の目安だけは、賞与を含む年収で計算します。',
    '待機コスト': '待機中の人の人件費（月）×6か月分。企業価値からその分を引きます。',
    '企業価値':
        '年度末の通信簿。純資金+稼ぐ力（6か月分）−実績の浅い分−定着の割引−BP契約の残り分+自社開発−待機コスト−固定費・賞与−退職の損失−資金ショート歴。目標に届くと達成です。',
    '実績の浅い分': '黒字の自社社員は、今の契約で請求した月数（最大6か月）までしか稼ぐ力に数えません（参画決定の人は参画した最初の月と同じ扱い）。その数えない分です。',
    '固定費・賞与': '稼ぐ力と同じ6か月に出ていく費用。総務・営業の人件費、福利厚生、手当、家賃、社員の標準の賞与の積立（月給1か月分）です。',
    '純資金': '現金+売掛金−借入残（+オフィスの敷金）。会社が自由に使える資金の目安です。',
    '人件費': '月給に社会保険など15%を足した、会社が実際に払う額（月給×1.15）。',
    '信頼度': '会社としての信頼。取引先の会社が、こちらの会社を信頼している度合い（0〜100）。取引先枠の人数と面談の通りやすさに響きます。断りが続いたり、トラブル対応を誤ると下がります。単価交渉が通らなくても下がりません（受託の納期交渉が通らないと下がります）。',
    '担当者との関係': '担当者個人との関係。取引先の担当者との親しさ（0〜100）で、会社の信頼度とは別です。接待や帰社日で上がり、面談の合格見込みと単価交渉に効きます。単価交渉が通らなくても下がりません。担当者が異動すると0からです。',
    '客先との関係': '参画中の社員ごとの、現場の客先との関係（0〜100）。社員の満足度で毎月動き、契約更新と単価交渉に効きます。単価交渉が通らないと下がるのはこの数字で、会社の信頼度と担当者との関係は下がりません。',
    '評判': '会社の世間での評判。高いと応募者が集まりやすく、希望給与も下がります。',
    'SES': '社員（エンジニア）を客先の案件に出して、その月額料金（単価）で稼ぐ事業です。',
    '上位会社': '案件を出す元請けの会社。まず上位会社の面談に通り、そのあと実際に働く客先の面談に通ると参画できます。',
    'BP':
        'ビジネスパートナー（協力会社）。自社の社員が足りない案件に、協力会社の人を出してもらう仕組みです。単価から協力会社への支払いを引いた差額が自社の粗利になります。',
    '取り分': '協力会社（BP）に支払う割合。取り分が高いほど、自社の粗利は少なくなります。',
    'ポジション': '案件で求められる役割（PG・SE・SLなど）。上のポジションほど単価の帯が高く、社員の「格」が足りないと面談が厳しくなります。',
    '格': '社員が入れるポジションの帯。案件のポジションより格が高いと「もったいない」（面談の合否は不利にならないが、参画中の満足度が毎月少し下がる）、低いと面談が厳しくなります。',
    '直契約': '元請けを通さず、客先と直接結ぶ契約。単価は高いですが、入るための条件（Lv4の人数など）が厳しく、BPは出せません。',
    'Pマーク・ISMS':
        '情報の扱いが適切だと認められるセキュリティ認証。取ると客先面談に通りやすく、上位の案件や直契約に入りやすくなり、情報漏洩も減ります。',
    '盛る':
        'スキルシートの経験を1年長く書くこと。単価帯が1段（5万円/月）上がり面談も通りやすくなりますが、'
        '面談で突っ込まれると見送り、参画後にばれると契約終了・評判ダウンです。',
    '満足度':
        '社員が今の会社に感じている満足の度合い（0〜100）。70以上で「満足」、30を下回ると退職の予兆が出て、2か月以内に35以上へ戻せないと退職します（外国籍の社員の帰国の予兆は、55以上、1on1で話せば45以上）。',
    '1on1': '社員と社長が1対1で話す場。行動を1回使って本音や不満を聞き、満足度を回復できます。',
    '帰社日': '社員が会社に集まる日。毎月の方針（強制・任意・オンライン・廃止）と実施内容を選び、満足度や客先担当者との関係に影響します。',
    '契約更新': '契約期間の終わりに、同じ客先で続けるか・単価交渉するか・別案件へ切り替えるかを決める手続きです。',
    '合格オファー': '客先面談に合格して得た参画枠。月末まで保持でき、複数あれば比べて1つ選べます。',
    'Lv': '社員の習熟段階（Lv1〜Lv4）。参画経験や育成で上がり、直契約やチーム案件の参加条件（Lv4のリーダーなど）になります。',
  };

  static String? of(String term) => terms[term];

  /// [term] の説明を小さなダイアログで出す.
  static Future<void> show(BuildContext context, String term) {
    final text = terms[term];
    if (text == null) return Future.value();
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('public-demo-glossary-dialog'),
        title: Text(term, style: const TextStyle(fontSize: 17)),
        content: Text(text, style: const TextStyle(fontSize: 14, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }
}

/// 用語の見出し: 押すと説明が出る（右に小さな「？」）.
class PublicDemoTerm extends StatelessWidget {
  const PublicDemoTerm({
    super.key,
    required this.term,
    required this.child,
    this.label,
    this.showIcon = true,
  });

  final String term;
  final Widget child;

  /// 場所が狭いときは「？」を出さず、タップだけ効かせる.
  final bool showIcon;

  /// 読み上げ用. 省略すると「[term]の説明」.
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label ?? '$termの説明',
    excludeSemantics: true,
    child: GestureDetector(
      key: Key('public-demo-term-$term'),
      behavior: HitTestBehavior.opaque,
      onTap: () => PublicDemoGlossary.show(context, term),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: child),
          if (showIcon) ...[
            const SizedBox(width: 2),
            Icon(
              Icons.help_outline,
              size: 13,
              color: Theme.of(context).colorScheme.outline,
            ),
          ],
        ],
      ),
    ),
  );
}

/// 文中の専門用語（最初の1回だけ）に点線を引き、押すと説明が出る文章.
class PublicDemoGlossaryText extends StatefulWidget {
  const PublicDemoGlossaryText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.terms = _defaultTerms,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final List<String> terms;

  static const List<String> _defaultTerms = [
    '企業価値',
    '待機コスト',
    '固定費・賞与',
    '稼ぐ力',
    '定着係数',
    '実績の浅い分',
    '定着の割引',
    'BP契約の残り分',
    'SES',
    '上位会社',
    '直契約',
    '粗利',
    '行動',
    '純資金',
    '信頼度',
    '担当者との関係',
    '客先との関係',
    '単価',
    '参画',
    '待機',
    '評判',
    'BP',
    '盛る',
    '1on1',
    '帰社日',
    '契約更新',
    '合格オファー',
  ];

  @override
  State<PublicDemoGlossaryText> createState() => _PublicDemoGlossaryTextState();
}

class _PublicDemoGlossaryTextState extends State<PublicDemoGlossaryText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  List<InlineSpan> _spans(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    final text = widget.text;
    // 長い用語を先に探し、重ならない最初の1回だけを拾う.
    final found = <(int, String)>[];
    final used = <String>{};
    final terms = [...widget.terms]
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final term in terms) {
      if (PublicDemoGlossary.of(term) == null || used.contains(term)) continue;
      final at = text.indexOf(term);
      if (at < 0) continue;
      final end = at + term.length;
      if (found.any((f) => at < f.$1 + f.$2.length && f.$1 < end)) continue;
      found.add((at, term));
      used.add(term);
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final (at, term) in found) {
      if (at > cursor) spans.add(TextSpan(text: text.substring(cursor, at)));
      final recognizer = TapGestureRecognizer()
        ..onTap = () => PublicDemoGlossary.show(context, term);
      _recognizers.add(recognizer);
      spans.add(
        TextSpan(
          text: term,
          recognizer: recognizer,
          style: const TextStyle(
            decoration: TextDecoration.underline,
            decorationStyle: TextDecorationStyle.dotted,
          ),
        ),
      );
      cursor = at + term.length;
    }
    if (cursor < text.length) spans.add(TextSpan(text: text.substring(cursor)));
    return spans;
  }

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(children: _spans(context)),
    style: widget.style,
    maxLines: widget.maxLines,
    overflow: widget.maxLines == null ? null : TextOverflow.ellipsis,
  );
}
