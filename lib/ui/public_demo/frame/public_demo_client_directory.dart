import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_assignment_pricing.dart';
import '../../../game/public_demo/public_demo_client_book.dart';
import '../../../game/public_demo/public_demo_client_catalog.dart';
import '../../../game/public_demo/public_demo_client_persona.dart';
import '../../../game/public_demo/public_demo_contract_period.dart';
import '../../../game/public_demo/public_demo_partner_staff.dart';
import '../../../game/public_demo/public_demo_position.dart';
import '../../../domain/models/sales_profile.dart' show Industry;
import 'public_demo_face.dart';
import 'public_demo_home_view.dart' show PublicDemoClientColors;

/// 取引先一覧（Owner決定 2026-12-20）: 上位会社とBP協力会社を分けて見られる.
/// 保存はしない。いまの帳簿・参画・履歴から毎回つくる（古いセーブでもそのまま出る）.
class PublicDemoClientRow {
  const PublicDemoClientRow({required this.label, required this.value});
  final String label;
  final String value;
}

/// 上位会社の1社.
class PublicDemoUpperClientEntry {
  const PublicDemoUpperClientEntry({
    required this.clientId,
    required this.name,
    required this.contactName,
    required this.role,
    required this.memo,
    required this.trust,
    required this.fieldLabel,
    required this.relation,
    required this.relationTierLabel,
    required this.siteRelations,
    required this.current,
    required this.past,
    required this.recentDeclines,
    required this.declineStrain,
    required this.projects,
    required this.isProspecting,
    required this.points,
    required this.nextLine,
    required this.referral,
    required this.traitLine,
    this.seatLine = '',
    this.seatUsers = '',
    this.fullReason,
  });

  final String clientId;
  final String name;
  final String contactName;
  final String role;
  final String memo;
  final PublicDemoClientTrust trust;
  final String fieldLabel;

  /// 担当者との関係（0〜100）. 接待の判断シートと同じ値.
  final int relation;

  /// 担当者との関係の段階（「面識なし」「顔見知り」など）.
  final String relationTierLabel;

  /// 客先との関係（参画中の社員ごと. 「佐藤 健 76」）.
  final List<String> siteRelations;
  final List<String> current;
  final List<String> past;
  final int recentDeclines;
  final int declineStrain;
  final List<String> projects;
  final bool isProspecting;

  /// 信頼度の数値（0〜100）・次に開くもの・紹介の傾向・会社の特徴.
  final int points;
  final String nextLine;
  final String referral;
  final String traitLine;

  /// 受け入れ枠（「枠1/2人（顔なじみ）」）と、満員のときの理由（Owner決定
  /// 2026-12-21: 取引先枠が満員の理由をその場で明示）.
  final String seatLine;

  /// 枠を使っている人の名前.
  final String seatUsers;
  final String? fullReason;

  /// 「信頼度 42/100」.
  String get pointsLabel => '信頼度 $points/100';

  /// 「35/100（顔見知り）」.
  String get relationLabel => '$relation/100（$relationTierLabel）';

  /// 「佐藤 健 76・鈴木 葵 52」. 参画中の人がいなければ、ないと書く.
  String get siteRelationLabel => siteRelations.isEmpty
      ? '参画中の人がいないので、まだない'
      : siteRelations.join('・');

  /// 断りの説明（1行）.
  String get declineLine => recentDeclines == 0
      ? '直近の断りはありません'
      : '直近${PublicDemoClientBook.declineWindow}か月に$recentDeclines回断った'
            '→面談の合格率 −$declineStrain%'
            '${recentDeclines >= 2 ? '。信頼度も下がりうる' : '（もう1回断ると信頼度が下がる）'}';

  static List<PublicDemoUpperClientEntry> of(PublicDemoAggregate game) {
    final book = game.state.management.clientBook;
    final month = game.state.month;
    final assigned = game.workflow.assignedEngineerIds(month: month);
    final ids = <String>[
      for (final id in PublicDemoClientBook.clientOrder)
        if (book.trust.containsKey(id) || book.clientTypes.containsKey(id)) id,
      for (final id in {...book.trust.keys, ...book.clientTypes.keys})
        if (!PublicDemoClientBook.clientOrder.contains(id) &&
            id != PublicDemoClientBook.directClientId)
          id,
    ];
    final candidates = game.projectCandidatesForMonth(month);
    String nameOf(String id) => PublicDemoCompanyCatalog.nameOf(id);
    return [
      for (final id in ids)
        () {
          final persona = PublicDemoClientPersona.forClientId(id);
          final trust = book.trust[id] ?? PublicDemoClientTrust.firstDeal;
          final name = nameOf(id);
          final mine = [
            for (final a in game.workflow.assignments)
              if (assigned.contains(a.engineerId) &&
                  PublicDemoAssignmentPricing.clientIdFor(game.state, a) == id)
                a,
          ];
          final company = PublicDemoCompanyCatalog.byId(id);
          final past = <String>[];
          for (final e in game.workflow.engineers) {
            final runtime = game.state.runtimeForOrNull(e.id);
            if (runtime == null) continue;
            for (final h in runtime.careerHistory.reversed) {
              if (h.clientNameSnapshot != name) continue;
              past.add(
                '${e.name}・${h.monthlyRate == null ? '' : '${(h.monthlyRate! / 10000).round()}万円・'}'
                '${h.experienceMonths}か月・${h.endReason ?? '契約満了'}'
                '${h.padded ? '（盛り）' : ''}',
              );
            }
          }
          return PublicDemoUpperClientEntry(
            clientId: id,
            name: name,
            contactName: persona?.contactName ?? company?.contactName ?? '担当者',
            role: persona?.role ?? company?.role ?? '',
            memo: book.bankruptMonths.containsKey(id)
                ? '倒産した会社（取引は終了）'
                : book.omenMonths.containsKey(id)
                ? '支払いが遅れている。新しい案件の募集は止まっている'
                : persona?.memo ?? company?.memo ?? '',
            trust: trust,
            fieldLabel: PublicDemoField.label(
              PublicDemoClientBook.specialtyFieldFor(id),
            ),
            relation: game.contactRelationOf(id),
            relationTierLabel: game.contactTierOf(id).label,
            siteRelations: [
              for (final a in mine)
                if (a.clientRelation != null)
                  '${a.engineerName} ${a.clientRelation}',
            ],
            current: [
              for (final a in mine)
                '${a.engineerName}・${game.assignmentTitleOf(a)}'
                    '${a.monthlyRate == null ? '' : '・${(a.monthlyRate! / 10000).round()}万円'}'
                    '${a.contractEndMonth == null ? '' : '・${game.contractPeriodLabelOf(a)}'}',
              for (final c in game.state.management.partnerContracts)
                if (c.clientId == id && c.worksIn(month))
                  'BP ${c.name}・${c.projectName}・${(c.rate / 10000).round()}万円'
                      '・${PublicDemoContractPeriod.label(month, c.startMonth, c.endMonth)}',
            ],
            past: past,
            recentDeclines: book.recentDeclines(id, month),
            declineStrain: book.declineStrain(id, month),
            projects: [
              for (final c in candidates)
                if (c.client.id == id)
                  '${c.title}・${PublicDemoPosition.lineFor(game.quotedRateOf(c.id, c.project.monthlyRate), position: PublicDemoClientBook.positionFor(c.id, c.project.monthlyRate), range: c.project.settlementRange)}'
                      '${game.rateNewsTagOf(c.id)}'
                      '・${PublicDemoField.label(c.project.industry)}',
            ],
            isProspecting: book.prospect?.clientId == id,
            points: book.pointsOf(id),
            nextLine: book.nextUnlockLine(id),
            referral: company?.referral ?? persona?.memo ?? '',
            traitLine: company?.traitLine ?? '',
            seatLine: game.clientSeatLine(id),
            seatUsers: game.clientSeatNames(id).join('・'),
            fullReason: game.clientFullReason(id),
          );
        }(),
    ];
  }
}

/// BP協力会社の1社.
class PublicDemoPartnerCompanyEntry {
  const PublicDemoPartnerCompanyEntry({
    required this.companyName,
    required this.contactName,
    required this.positions,
    required this.fieldLabel,
    required this.rateBand,
    required this.languages,
    required this.share,
    required this.current,
    required this.past,
    required this.available,
    required this.points,
    required this.nextLine,
    required this.referral,
    required this.traitLine,
  });

  final String companyName;
  final String contactName;

  /// 提供できる人材のポジション（「SE・SL」）.
  final String positions;
  final String fieldLabel;

  /// 単価帯（「60〜85万円」）.
  final String rateBand;
  final String languages;

  /// 協力会社の取り分（「80〜84%」）.
  final String share;
  final List<String> current;
  final List<String> past;
  final int available;
  final int points;
  final String nextLine;
  final String referral;
  final String traitLine;

  static const _families = ['石川', '森', '池田', '橋本', '山崎', '阿部', '藤田', '岡田'];
  static const _givens = ['拓也', '真由', '健二', '美咲', '悠斗', '千夏', '剛', '香織'];

  static int _hash(String text) =>
      text.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0x7fffffff);

  static PublicDemoPosition _positionFor(int years) => years < 1
      ? PublicDemoPosition.pg
      : years < 3
      ? PublicDemoPosition.se
      : years < 6
      ? PublicDemoPosition.sl
      : years < 10
      ? PublicDemoPosition.tl
      : PublicDemoPosition.pl;

  static List<PublicDemoPartnerCompanyEntry> of(PublicDemoAggregate game) {
    final month = game.state.month;
    final contracts = game.state.management.partnerContracts;
    List<PublicDemoPartnerCandidate> candidates;
    try {
      candidates = game.partnerCandidates;
    } catch (_) {
      candidates = const [];
    }
    final names = <String>{
      for (final c in contracts) c.companyName,
      for (final c in candidates) c.companyName,
    }.toList()..sort();
    return [
      for (final company in names)
        () {
          final mine = [
            for (final c in candidates)
              if (c.companyName == company) c,
          ];
          final myContracts = [
            for (final c in contracts)
              if (c.companyName == company) c,
          ];
          final h = _hash(company);
          final positions = <PublicDemoPosition>{
            for (final c in mine) _positionFor(c.experienceYears),
          }.toList()..sort((a, b) => a.rank.compareTo(b.rank));
          if (positions.isEmpty) positions.add(PublicDemoPosition.se);
          final shares = [for (final c in mine) c.sharePercent]..sort();
          return PublicDemoPartnerCompanyEntry(
            companyName: company,
            contactName:
                '${_families[h % _families.length]} '
                '${_givens[(h ~/ 8) % _givens.length]}',
            positions: positions.map((p) => p.short).join('・'),
            // 得意分野は会社のカタログ（特徴の欄と同じ）。カタログにない
            // 会社だけ名前から決める.
            fieldLabel: PublicDemoField.label(
              PublicDemoCompanyCatalog.partnerByName(company)?.field ??
                  Industry.values[(h ~/ 64) % Industry.values.length],
            ),
            rateBand:
                '${positions.first.minRate ~/ 10000}〜'
                '${positions.last.maxRate ~/ 10000}万円',
            languages: {
              for (final c in mine)
                PublicDemoClientBook.languageLabel(c.language),
            }.join('・'),
            share: shares.isEmpty
                ? '—'
                : (shares.first == shares.last
                      ? '${shares.first}%'
                      : '${shares.first}〜${shares.last}%'),
            current: [
              for (final c in myContracts)
                if (c.worksIn(month))
                  '${c.name}・${c.projectName}・${(c.rate / 10000).round()}万円'
                      '・${PublicDemoContractPeriod.label(month, c.startMonth, c.endMonth)}',
            ],
            past: [
              for (final c in myContracts.reversed)
                if (c.endMonth < month)
                  '${c.name}・${c.projectName}・${(c.rate / 10000).round()}万円'
                      '・${PublicDemoContractPeriod.range(c.startMonth, c.endMonth)}・契約満了',
            ],
            available: mine.length,
            points: game.clientBook.pointsOf(
              PublicDemoCompanyCatalog.partnerIdFor(company),
            ),
            nextLine: game.clientBook.nextUnlockLine(
              PublicDemoCompanyCatalog.partnerIdFor(company),
            ),
            referral:
                PublicDemoCompanyCatalog.partnerByName(company)?.referral ?? '',
            traitLine:
                PublicDemoCompanyCatalog.partnerByName(company)?.traitLine ??
                '',
          );
        }(),
    ];
  }
}

/// 取引先一覧のシート（一覧 → 詳細. 詳細は3つのタブで切り替え、360×800で
/// スクロールなし）.
Future<void> showPublicDemoClientDirectory(
  BuildContext context,
  PublicDemoAggregate game,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: 480),
  builder: (sheetContext) => SafeArea(
    child: SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.92,
      child: PublicDemoClientDirectory(game: game),
    ),
  ),
);

class PublicDemoClientDirectory extends StatefulWidget {
  const PublicDemoClientDirectory({super.key, required this.game});

  final PublicDemoAggregate game;

  @override
  State<PublicDemoClientDirectory> createState() =>
      _PublicDemoClientDirectoryState();
}

class _PublicDemoClientDirectoryState extends State<PublicDemoClientDirectory> {
  PublicDemoUpperClientEntry? _upper;
  PublicDemoPartnerCompanyEntry? _partner;
  int _tab = 0;

  static const int _maxRows = 5;

  void _back() => setState(() {
    _upper = null;
    _partner = null;
    _tab = 0;
  });

  @override
  Widget build(BuildContext context) {
    final upper = _upper;
    final partner = _partner;
    return Padding(
      key: const Key('public-demo-client-directory-sheet'),
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      child: upper != null
          ? _upperDetail(upper)
          : partner != null
          ? _partnerDetail(partner)
          : _list(),
    );
  }

  Widget _header(String title, {VoidCallback? onBack}) => Row(
    children: [
      if (onBack != null)
        IconButton(
          key: const Key('public-demo-client-back'),
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
      Expanded(
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      TextButton(
        key: const Key('public-demo-client-close'),
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('閉じる'),
      ),
    ],
  );

  Widget _section(String title, int count) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 4),
    child: Text(
      '$title（$count社）',
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
    ),
  );

  Widget _more(int hidden) => hidden <= 0
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(left: 4, top: 2),
          child: Text('ほか$hidden社', style: const TextStyle(fontSize: 12)),
        );

  Widget _list() {
    final uppers = PublicDemoUpperClientEntry.of(widget.game);
    final partners = PublicDemoPartnerCompanyEntry.of(widget.game);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header('取引先'),
        if (widget.game.clientBook.prospect case final prospect?)
          Container(
            key: const Key('public-demo-client-prospect-info'),
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '開拓中：${PublicDemoCompanyCatalog.nameOf(prospect.clientId)}'
              '（${prospect.progress}/${PublicDemoClientBook.prospectGoal}・'
              '${widget.game.prospectProposableLabel}）\n'
              '${widget.game.prospectStallNote ?? widget.game.prospectConditionLine}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        _section('上位会社', uppers.length),
        for (final u in uppers.take(_maxRows))
          _row(
            key: Key('public-demo-client-row-${u.clientId}'),
            lead: PublicDemoFace(
              personId: u.clientId,
              size: 40,
              ringColor: PublicDemoClientColors.of(u.clientId),
            ),
            title: u.name,
            sub:
                '${u.pointsLabel}（${u.trust.label}）・得意 ${u.fieldLabel}・参画${u.current.length}人'
                '${u.isProspecting ? '・開拓中' : ''}',
            onTap: () => setState(() => _upper = u),
          ),
        _more(uppers.length - _maxRows),
        _section('協力会社のBP', partners.length),
        if (partners.isEmpty)
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 4),
            child: Text(
              'まだ取引はありません（2年目、または技術者5人から協力会社の紹介が来ます）',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
        for (final p in partners.take(_maxRows))
          _row(
            key: Key('public-demo-partner-row-${p.companyName}'),
            lead: CircleAvatar(
              radius: 20,
              backgroundColor: const Color(0xFF7B1FA2).withValues(alpha: .15),
              child: Text(
                p.companyName.isEmpty ? '?' : p.companyName.substring(0, 1),
              ),
            ),
            title: p.companyName,
            sub:
                '信頼度 ${p.points}/100・${p.positions}・${p.rateBand}・参画${p.current.length}人',
            onTap: () => setState(() => _partner = p),
          ),
        _more(partners.length - _maxRows),
      ],
    );
  }

  Widget _row({
    required Key key,
    required Widget lead,
    required String title,
    required String sub,
    required VoidCallback onTap,
  }) => InkWell(
    key: key,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          lead,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    ),
  );

  Widget _tabs(List<String> labels) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: ChoiceChip(
                key: Key('public-demo-client-tab-$i'),
                label: SizedBox(
                  width: double.infinity,
                  child: Text(labels[i], textAlign: TextAlign.center),
                ),
                selected: _tab == i,
                onSelected: (_) => setState(() => _tab = i),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _lines(String title, List<String> lines, {String empty = 'なし'}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (lines.isEmpty)
              Text(empty, style: const TextStyle(color: Colors.black54))
            else ...[
              for (final line in lines.take(_maxRows - 1))
                Text('・$line', style: const TextStyle(fontSize: 13)),
              if (lines.length > _maxRows - 1)
                Text(
                  'ほか${lines.length - (_maxRows - 1)}件',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
            ],
          ],
        ),
      );

  /// 数字が何を表すかの1行.
  Widget _note(String text) => Padding(
    padding: const EdgeInsets.only(left: 84, bottom: 2),
    child: Text(
      text,
      style: const TextStyle(fontSize: 11, color: Colors.black54),
    ),
  );

  Widget _oneLine(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        SizedBox(
          width: 84,
          child: Text(k, style: const TextStyle(color: Colors.black54)),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(v, maxLines: 1),
          ),
        ),
      ],
    ),
  );

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 84,
          child: Text(k, style: const TextStyle(color: Colors.black54)),
        ),
        Expanded(child: Text(v)),
      ],
    ),
  );

  Widget _upperDetail(PublicDemoUpperClientEntry u) {
    final body = switch (_tab) {
      0 => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PublicDemoFace(
                personId: u.clientId,
                size: 52,
                ringColor: PublicDemoClientColors.of(u.clientId),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.contactName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(u.role, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            '会社の信頼と担当者個人の関係は別（0〜100）',
            key: Key('public-demo-client-relation-numbers'),
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          _kv('会社の信頼', '${u.points}/100（${u.trust.label}）'),
          PublicDemoTrustBar(
            points: u.points,
            key: Key('public-demo-trust-bar-${u.clientId}'),
          ),
          _note('枠と面談に効く。単価交渉では減らない'),
          _kv('担当者個人', u.relationLabel),
          _note('面談と交渉に効く。単価交渉では減らない'),
          _kv('客先', u.siteRelationLabel),
          _note('社員ごと。単価交渉の失敗で減るのはこれ'),
          _kv('次に開く', u.nextLine),
          _kv('取引先枠', u.seatLine),
          // 満員なら理由の行に名前が出る. 空きがあるときは、誰が使っているかを
          // 1行で出す（1画面に収める）.
          if (u.fullReason != null)
            _kv('満員の理由', u.fullReason!)
          else if (u.seatUsers.isNotEmpty)
            _oneLine('利用中', u.seatUsers),
          _kv('得意分野', u.fieldLabel),
          if (u.traitLine.isNotEmpty) _kv('特徴', u.traitLine),
          if (u.referral.isNotEmpty) _kv('紹介の傾向', u.referral),
          _kv('断り', u.declineLine),
          if (u.memo.isNotEmpty) _kv('メモ', u.memo),
        ],
      ),
      1 => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lines('現在参画中', u.current),
          _lines('進行中の案件（今月）', u.projects),
        ],
      ),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lines('過去の参画実績（誰が・単価・期間・終わり方）', u.past, empty: 'まだありません'),
          _lines('断りと信頼度', [u.declineLine]),
        ],
      ),
    };
    return Column(
      key: Key('public-demo-client-detail-${u.clientId}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(u.name, onBack: _back),
        _tabs(const ['概要', '参画・案件', '実績']),
        Expanded(child: body),
      ],
    );
  }

  Widget _partnerDetail(PublicDemoPartnerCompanyEntry p) {
    final body = switch (_tab) {
      0 => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: const Color(0xFF7B1FA2).withValues(alpha: .15),
                child: Text(
                  p.contactName.substring(0, 1),
                  style: const TextStyle(fontSize: 24),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.contactName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text('協力会社のBPの営業', style: TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _kv('信頼度', '${p.points}/100'),
          PublicDemoTrustBar(
            points: p.points,
            key: Key('public-demo-trust-bar-partner-${p.companyName}'),
          ),
          _kv('次に開く', p.nextLine),
          if (p.referral.isNotEmpty) _kv('紹介の傾向', p.referral),
          _kv('ポジション', p.positions),
          _kv('得意分野', p.fieldLabel),
          _kv('単価帯', p.rateBand),
          _kv('技術', p.languages.isEmpty ? '—' : p.languages),
          _kv('BPの取り分', p.share),
          _kv('今月の紹介', '${p.available}人'),
        ],
      ),
      1 => _lines('現在参画中のBP人材', p.current),
      _ => _lines('過去の実績', p.past, empty: 'まだありません'),
    };
    return Column(
      key: Key('public-demo-partner-detail-${p.companyName}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(p.companyName, onBack: _back),
        _tabs(const ['概要', '参画中', '実績']),
        Expanded(child: body),
      ],
    );
  }
}

/// 信頼度のバー（0〜100。40と70に段階の目印）.
class PublicDemoTrustBar extends StatelessWidget {
  const PublicDemoTrustBar({super.key, required this.points, this.height = 8});

  final int points;
  final double height;

  @override
  Widget build(BuildContext context) {
    final color = points >= 70
        ? const Color(0xFF2E7D32)
        : points >= 40
        ? const Color(0xFF1565C0)
        : const Color(0xFFEF6C00);
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        height: height,
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.black12,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
            FractionallySizedBox(
              widthFactor: (points / 100).clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
            for (final mark in const [40, 70])
              Positioned(
                left: box.maxWidth * mark / 100,
                top: 0,
                bottom: 0,
                child: Container(width: 1.5, color: Colors.white),
              ),
          ],
        ),
      ),
    );
  }
}
