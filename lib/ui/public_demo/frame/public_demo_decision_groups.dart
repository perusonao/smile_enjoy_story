import 'public_demo_decision_agenda.dart';
import 'public_demo_decision_queue.dart';
import 'public_demo_decisions.dart';

/// 判断キューの圧縮（5年・10年テストプレイ 2026-12-21 改善案2）.
///
/// 判断が常時11〜22件積み上がったため、同じ区分の判断を1件のキュー項目に束ねる。
/// 束ねるのは見せ方だけで、判断そのもの（id・シート・適用）は変えない。束の
/// カードから「1件ずつ決める」と、中身を重要度の順に1件ずつ開く.
///
/// 束ねないもの（1件ずつ出る）:
/// * 必須の判断（[PublicDemoPendingDecision.mustDecide]）と、月を締められなく
///   する・期限のある判断（賞与・在留資格・山場・ひよりの進路・帰社日など）.
///   月を進める前に処理する既存仕様のため、ほかの判断に埋もれさせない.
///
/// 束ねるもの:
/// * 期限つき契約更新は、更新どうしを1件に束ねる（まとめて同条件で更新できる）.
/// * 一括処理できる区分（[publicDemoBatchConfirmKinds]。選ぶ余地がなく、行動も
///   お金もかからない確認）が2件以上あれば、区分ごとに1件に束ねる（例: 佐藤・
///   鈴木の「7月以降を確かめる」→「継続の確認（2件）」）。束から「まとめて
///   確かめる」で一括処理できる.
/// * 区分が1件だけの任意の判断は、種類をまたいで1件に束ねる.
/// * 残りの重要判断（採用・昇給の相談・待機の人の提案・研修・出来事など）は
///   1件に束ねる.
enum PublicDemoDecisionBundle {
  /// 今月末で期限の契約更新.
  renewal('契約更新'),

  /// 同じ区分の判断が2件以上（区分ごとの束。題名は区分名）.
  sameKind('同じ区分'),

  /// 重要だが、月を締められない・期限のない判断.
  important('ほかの判断'),

  /// 今月の必須の、同じ区分（[PublicDemoDecisionTopic]）の束.
  topic('同じ区分'),

  /// 今月見送っても進められる任意の判断（見送り可）.
  optional('任意の判断');

  const PublicDemoDecisionBundle(this.label);
  final String label;
}

/// 束ねずに1件ずつ出す種類（月を締められない・期限がある・流れが大きく変わる）.
const Set<PublicDemoDecisionKind> publicDemoUngroupedKinds = {
  PublicDemoDecisionKind.story,
  PublicDemoDecisionKind.summerBonus,
  PublicDemoDecisionKind.visaRenewal,
  PublicDemoDecisionKind.retirement,
  PublicDemoDecisionKind.hiyoriPath,
  PublicDemoDecisionKind.joinOffer,
  PublicDemoDecisionKind.rateOffer,
  PublicDemoDecisionKind.returnDay,
  PublicDemoDecisionKind.salesReview,
};

/// 同じ区分が2件以上あれば束ねて一括で処理できる区分（確かめるだけの確認）.
const Set<PublicDemoDecisionKind> publicDemoBatchConfirmKinds = {
  PublicDemoDecisionKind.continuation,
};

/// 束の中身が全部同じ種類なら、まとめて実行できる区分（選ぶ余地がなく、
/// 行動もお金もかからないもの）と、そのときの選択肢の id.
const Map<PublicDemoDecisionKind, String> publicDemoBatchApplyOptions = {
  PublicDemoDecisionKind.continuation: 'confirm',
  PublicDemoDecisionKind.startWork: 'start',
};

/// キューに1件として出る判断（1件だけの判断か、同じ区分の判断の束）.
class PublicDemoDecisionGroup {
  PublicDemoDecisionGroup({
    required this.id,
    required this.bundle,
    required List<PublicDemoPendingDecision> members,
  }) : members = List.unmodifiable(members);

  /// 1件だけの判断.
  factory PublicDemoDecisionGroup.single(PublicDemoPendingDecision decision) =>
      PublicDemoDecisionGroup(
        id: decision.id,
        bundle: null,
        members: [decision],
      );

  /// 1件だけなら、その判断の id. 束ねたときは `group:<区分>`.
  final String id;

  /// 束の区分（1件だけの判断は null）.
  final PublicDemoDecisionBundle? bundle;

  /// 順番に処理する判断（先頭から出す）.
  final List<PublicDemoPendingDecision> members;

  PublicDemoPendingDecision get focus => members.first;
  bool get isSingle => members.length == 1;
  int get count => members.length;

  PublicDemoDecisionTier get tier => publicDemoDecisionTierOf(focus);

  /// 期限つき契約更新の束か（まとめて同条件で更新できる）.
  bool get isRenewalBundle =>
      !isSingle && bundle == PublicDemoDecisionBundle.renewal;

  /// 同じ区分の束か（まとめて処理できる区分のときがある）.
  bool get isSameKindBundle =>
      !isSingle && bundle == PublicDemoDecisionBundle.sameKind;

  /// 束の中身を、客先に確かめるだけの継続の確認をまとめて処理できるか
  /// （選ぶ余地がなく、行動もお金もかからない判断だけ）.
  bool get canConfirmAll =>
      !isSingle &&
      (bundle == PublicDemoDecisionBundle.sameKind ||
          bundle == PublicDemoDecisionBundle.topic) &&
      !hasMust &&
      publicDemoBatchApplyOptions.containsKey(focus.kind) &&
      members.every((d) => d.kind == focus.kind);

  /// 必須の判断を含むか（必須は束ねないので、1件の必須の判断だけ）.
  bool get hasMust => members.any((d) => d.mustDecide);

  /// 束をまとめて今月見送れるか（必須・期限つき契約更新は見送れない）.
  bool get canDismissAll =>
      !isSingle &&
      !hasMust &&
      bundle != PublicDemoDecisionBundle.renewal &&
      // 区分の束は、まとめて見送らず1件ずつ決める（継続の確認は一括で確かめる）.
      !isSameKindBundle &&
      !canConfirmAll;

  /// カードの題名.
  String get title {
    if (isSingle) return focus.title;
    return switch (bundle) {
      PublicDemoDecisionBundle.renewal => '契約更新（$count件）',
      PublicDemoDecisionBundle.sameKind => '${focus.kind.shortLabel}（$count件）',
      PublicDemoDecisionBundle.optional => '任意の判断（$count件・見送り可）',
      PublicDemoDecisionBundle.topic =>
        '${publicDemoDecisionTopicOf(focus.kind).label}（$count件）',
      _ => 'ほかの判断（$count件）',
    };
  }

  /// カードの1行説明. 束のときは中身を種類ごとの件数で示す.
  String get detail {
    if (isSingle) return focus.detail;
    if (isRenewalBundle) return '今月末で期限。まとめて同条件で更新するか、1件ずつ決める';
    if (isSameKindBundle || canConfirmAll) {
      final names = members.map((d) => d.title).join('・');
      return canConfirmAll ? '$names。まとめて確かめるか、1件ずつ決める' : names;
    }
    final counts = <String, int>{};
    for (final d in members) {
      counts.update(d.kind.shortLabel, (n) => n + 1, ifAbsent: () => 1);
    }
    return counts.entries
        .map((e) => e.value == 1 ? e.key : '${e.key}×${e.value}')
        .join('・');
  }

  /// 「決める」ボタンの文言（束のときは、先頭の1件から順に決める）.
  String get buttonLabel => isSingle ? focus.buttonLabel : '1件ずつ決める';
}

/// 判断を、キューに1件として出す束にまとめる. 順番は [publicDemoDecisionQueue]
/// と同じ（期限つき契約更新 → 必須 → 重要 → 任意）で、束は先頭の判断の位置に出る.
/// [deferred] は「あとで」で送った判断の id（束ごと送ると、束の中身がすべて入る）.
List<PublicDemoDecisionGroup> publicDemoDecisionGroups(
  List<PublicDemoPendingDecision> listed, {
  PublicDemoPendingDecision? head,
  Set<String> deferred = const {},
  bool mustOnly = false,
}) {
  final ordered = publicDemoDecisionQueue(
    listed,
    head: head,
    deferred: deferred,
    mustOnly: mustOnly,
  );
  // 同じ区分の判断が2件以上ある区分（束ねないものは除く）.
  final kindCount = <PublicDemoDecisionKind, int>{};
  for (final d in ordered) {
    if (publicDemoIsDeadlineDecision(d) ||
        d.mustDecide ||
        publicDemoUngroupedKinds.contains(d.kind) ||
        !publicDemoBatchConfirmKinds.contains(d.kind)) {
      continue;
    }
    kindCount.update(d.kind, (n) => n + 1, ifAbsent: () => 1);
  }
  final order = <String>[];
  final byKey = <String, List<PublicDemoPendingDecision>>{};
  final bundleOfKey = <String, PublicDemoDecisionBundle>{};
  for (final d in ordered) {
    final PublicDemoDecisionBundle? bundle;
    if (publicDemoIsDeadlineDecision(d)) {
      bundle = PublicDemoDecisionBundle.renewal;
    } else if (d.mustDecide || publicDemoUngroupedKinds.contains(d.kind)) {
      bundle = null;
    } else if ((kindCount[d.kind] ?? 0) >= 2) {
      bundle = PublicDemoDecisionBundle.sameKind;
    } else if (publicDemoDecisionTierOf(d) == PublicDemoDecisionTier.optional) {
      bundle = PublicDemoDecisionBundle.optional;
    } else {
      bundle = PublicDemoDecisionBundle.important;
    }
    final key = bundle == null
        ? d.id
        : bundle == PublicDemoDecisionBundle.sameKind
        ? 'group:kind:${d.kind.name}'
        : 'group:${bundle.name}';
    if (!byKey.containsKey(key)) order.add(key);
    byKey.putIfAbsent(key, () => []).add(d);
    if (bundle != null) bundleOfKey[key] = bundle;
  }
  return [
    for (final key in order)
      PublicDemoDecisionGroup(
        id: byKey[key]!.length == 1 ? byKey[key]!.first.id : key,
        bundle: bundleOfKey[key],
        members: byKey[key]!,
      ),
  ];
}

/// 今月の必須（[PublicDemoAgendaPlan.required]）をカードにまとめる.
/// 期限の契約更新は更新どうしで1枚、ほかは区分ごとに1枚（月を進める前に決める
/// 判断も同じ区分のカードに入り、そのカードの先頭になる）. 月を進める前の
/// 確認は [publicDemoDecisionGroups] で今までどおり1件ずつ出す.
List<PublicDemoDecisionGroup> publicDemoRequiredGroups(
  List<PublicDemoPendingDecision> required, {
  PublicDemoPendingDecision? head,
  Set<String> deferred = const {},
}) {
  final byKey = <String, List<PublicDemoPendingDecision>>{};
  final bundleOfKey = <String, PublicDemoDecisionBundle>{};
  for (final d in publicDemoDecisionQueue(
    required,
    head: head,
    deferred: deferred,
  )) {
    final String key;
    if (publicDemoIsDeadlineDecision(d)) {
      key = 'group:renewal';
      bundleOfKey[key] = PublicDemoDecisionBundle.renewal;
    } else {
      key = 'group:topic:${publicDemoDecisionTopicOf(d.kind).name}';
      bundleOfKey[key] = PublicDemoDecisionBundle.topic;
    }
    byKey.putIfAbsent(key, () => []).add(d);
  }
  return [
    for (final MapEntry(:key, :value) in byKey.entries)
      PublicDemoDecisionGroup(
        id: value.length == 1 ? value.first.id : key,
        bundle: bundleOfKey[key],
        members: value,
      ),
  ];
}
