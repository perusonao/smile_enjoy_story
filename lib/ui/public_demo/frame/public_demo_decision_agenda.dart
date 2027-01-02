import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'public_demo_decision_queue.dart';
import 'public_demo_decisions.dart';

/// 判断の「今月の必須」と「任意・繰越」の振り分け（Owner依頼 2026-12-28
/// 夜テストプレイ: 必須は月3〜4件、同種は一括、任意は繰越表示）.
///
/// 「件」はキューのカード1枚で、区分（[PublicDemoDecisionTopic]）ごとに1枚
/// （同じ区分の判断は1枚にまとめる）。
/// * 月を進める前に必ず決める判断と、今月末で期限の契約更新は、枠が埋まって
///   いても必ず必須に出す（ゲームのルールは変えない）。
/// * ほかの重要な判断は区分ごとに1枠を使い、合計
///   [publicDemoRequiredSlots] 枠まで。枠はその月のあいだ固定で、1件
///   片づけても次の区分は繰り上がらない。
/// * 入りきらない重要な判断と任意の判断は「任意・繰越」に常に出す。
///   前の月から残っているものは「◯月から繰越」と示す。
const int publicDemoRequiredSlots = 4;

/// 同じ区分としてまとめて扱う判断.
enum PublicDemoDecisionTopic {
  renewal('契約更新'),
  contract('継続・次の案件'),
  sales('営業'),
  hiring('採用'),
  staff('社員の相談'),
  event('出来事'),
  company('会社の手続き'),
  task('月末の行動');

  const PublicDemoDecisionTopic(this.label);
  final String label;
}

PublicDemoDecisionTopic publicDemoDecisionTopicOf(
  PublicDemoDecisionKind kind,
) => switch (kind) {
  PublicDemoDecisionKind.renewal => PublicDemoDecisionTopic.renewal,
  PublicDemoDecisionKind.continuation ||
  PublicDemoDecisionKind.replacement => PublicDemoDecisionTopic.contract,
  PublicDemoDecisionKind.candidateInterview ||
  PublicDemoDecisionKind.hireDecision ||
  PublicDemoDecisionKind.recruit ||
  PublicDemoDecisionKind.preEntrySales => PublicDemoDecisionTopic.hiring,
  PublicDemoDecisionKind.departureWarning ||
  PublicDemoDecisionKind.consultation ||
  PublicDemoDecisionKind.trouble ||
  PublicDemoDecisionKind.vacancy ||
  PublicDemoDecisionKind.raise ||
  PublicDemoDecisionKind.visaRenewal ||
  PublicDemoDecisionKind.retirement => PublicDemoDecisionTopic.staff,
  PublicDemoDecisionKind.story ||
  PublicDemoDecisionKind.randomEvent ||
  PublicDemoDecisionKind.hiyoriPath => PublicDemoDecisionTopic.event,
  PublicDemoDecisionKind.summerBonus ||
  PublicDemoDecisionKind.returnDay ||
  PublicDemoDecisionKind.salesReview => PublicDemoDecisionTopic.company,
  PublicDemoDecisionKind.monthTask => PublicDemoDecisionTopic.task,
  _ => PublicDemoDecisionTopic.sales,
};

/// その月を過ぎると消える（次の月へ繰り越さない）判断.
bool publicDemoExpiresThisMonth(PublicDemoPendingDecision d) =>
    switch (d.kind) {
      PublicDemoDecisionKind.contractOffer ||
      PublicDemoDecisionKind.randomEvent ||
      PublicDemoDecisionKind.trouble ||
      PublicDemoDecisionKind.life ||
      PublicDemoDecisionKind.episode => true,
      _ => false,
    };

/// 振り分けの結果.
class PublicDemoAgendaPlan {
  const PublicDemoAgendaPlan({
    required this.required,
    required this.carry,
    required this.dismissed,
  });

  /// 今月の必須に出す判断.
  final List<PublicDemoPendingDecision> required;

  /// 任意・繰越（枠に入りきらない重要な判断を含む）.
  final List<PublicDemoPendingDecision> carry;

  /// 今月は見送りにした判断（一覧に残し、決め直せる）.
  final List<PublicDemoPendingDecision> dismissed;
}

/// 今月の枠と、判断がいつから残っているかの記録（画面だけの状態. ゲームの
/// セーブには入れない）.
class PublicDemoAgendaLedger {
  int? _runSeed;
  int? _month;
  final Set<String> _slots = {};
  final Map<String, int> _firstSeen = {};

  /// 保存が必要な変更があった.
  bool dirty = false;

  /// [id] が今月より前から残っていれば、最初に出た月.
  int? carriedSince(String id) {
    final since = _firstSeen[id];
    return since != null && since < (_month ?? since) ? since : null;
  }

  void reset() {
    _runSeed = null;
    _month = null;
    _slots.clear();
    _firstSeen.clear();
    dirty = true;
  }

  /// [listed] は一覧に出る判断（見送り分を含んでよい）. [head] はホームの
  /// ミッションのカードの判断で、区分の枠を先に取る.
  PublicDemoAgendaPlan plan({
    required int runSeed,
    required int month,
    required List<PublicDemoPendingDecision> listed,
    Set<String> dismissed = const {},
    PublicDemoPendingDecision? head,
  }) {
    if (_runSeed != runSeed || (_month != null && month < _month!)) {
      reset();
      _runSeed = runSeed;
    }
    final ids = {for (final d in listed) d.id};
    if (_month != month) {
      _month = month;
      _slots.clear();
      // 片づいた判断の記録は消す（翌年の同じ id を「繰越」にしない）.
      _firstSeen.removeWhere((id, _) => !ids.contains(id));
      dirty = true;
    }
    for (final d in listed) {
      _firstSeen.putIfAbsent(d.id, () {
        dirty = true;
        return month;
      });
    }

    final open = [
      for (final d in listed)
        if (d.mustDecide || !dismissed.contains(d.id)) d,
    ];
    bool fixed(PublicDemoPendingDecision d) =>
        d.mustDecide ||
        publicDemoIsDeadlineDecision(d) ||
        // 継続の確認は、決めずに6月を終えると参画が終わる（2027-01-02）.
        d.kind == PublicDemoDecisionKind.continuation;
    String topicKey(PublicDemoPendingDecision d) =>
        'topic:${publicDemoDecisionTopicOf(d.kind).name}';

    void take(String key) {
      if (_slots.add(key)) dirty = true;
    }

    // 必ず出すもの（枠を超えてもよい）. 同じ区分の枠があれば使い回す.
    for (final d in open) {
      if (fixed(d)) take(topicKey(d));
    }

    // 残りの枠: ミッションの判断 → 今月限りの判断 → 重要度の順.
    int rank(PublicDemoPendingDecision d) => d.id == head?.id
        ? 0
        : publicDemoExpiresThisMonth(d)
        ? 1
        : 2;
    final candidates =
        [
          for (final d in open)
            if (!fixed(d) &&
                publicDemoDecisionTierOf(d) != PublicDemoDecisionTier.optional)
              d,
        ]..sort((a, b) {
          final byRank = rank(a).compareTo(rank(b));
          return byRank != 0 ? byRank : a.importance.compareTo(b.importance);
        });
    for (final d in candidates) {
      if (_slots.length >= publicDemoRequiredSlots) break;
      take(topicKey(d));
    }

    bool isRequired(PublicDemoPendingDecision d) =>
        fixed(d) ||
        (publicDemoDecisionTierOf(d) != PublicDemoDecisionTier.optional &&
            _slots.contains(topicKey(d)));

    return PublicDemoAgendaPlan(
      required: [
        for (final d in open)
          if (isRequired(d)) d,
      ],
      carry: [
        for (final d in open)
          if (!isRequired(d)) d,
      ],
      dismissed: [
        for (final d in listed)
          if (!d.mustDecide && dismissed.contains(d.id)) d,
      ],
    );
  }

  String encode() => jsonEncode({
    'seed': _runSeed,
    'month': _month,
    'slots': _slots.toList(),
    'seen': _firstSeen,
  });

  /// 読めない内容は無視して、空から始める.
  void decode(String? source) {
    _runSeed = null;
    _month = null;
    _slots.clear();
    _firstSeen.clear();
    dirty = false;
    if (source == null) return;
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      final seed = json['seed'] as int?;
      final month = json['month'] as int?;
      final slots = (json['slots'] as List).cast<String>().toList();
      final seen = (json['seen'] as Map).cast<String, int>();
      _runSeed = seed;
      _month = month;
      _slots.addAll(slots);
      _firstSeen.addAll({...seen});
    } catch (_) {}
  }
}

/// [PublicDemoAgendaLedger] の保存. [persistent] でなければ何も保存しない
/// （テストが画面を直接組む既定. ガイドの設定と同じ扱い）.
class PublicDemoAgendaStore {
  const PublicDemoAgendaStore({required this.persistent});

  final bool persistent;

  static const key = 'ses_public_demo_01_decision_agenda_v1';
  static const _timeout = Duration(milliseconds: 300);

  Future<String?> load() async {
    if (!persistent) return null;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(_timeout);
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  /// null なら消す.
  Future<void> save(String? value) async {
    if (!persistent) return;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(_timeout);
      if (value == null) {
        await prefs.remove(key).timeout(_timeout);
      } else {
        await prefs.setString(key, value).timeout(_timeout);
      }
    } catch (_) {
      // 保存はできる範囲で（セーブと同じ扱い）.
    }
  }
}
