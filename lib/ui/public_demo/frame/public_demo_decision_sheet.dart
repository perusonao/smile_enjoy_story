import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_glossary.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_person_profile.dart';
import 'public_demo_person_profile_view.dart';
import 'public_demo_portraits.dart';

/// 再設計 第3段階「見た目と物語」: 判断シート.
///
/// Every decision in the frame opens the same bottom sheet: at most 78% of
/// the screen, at most three options, each with its cost and what happens
/// if the player does not pick it (やめた場合), and — where the outcome is a
/// roll — a 成功率 of 高／中／低 with its reason. ひより (慎重) and 営業
/// (攻め) always give opposite opinions: the sheet never marks one option
/// as the right answer.

/// 成功率の3段表示. Thresholds: 70%以上=高, 40%以上=中, それ未満=低.
enum PublicDemoChance {
  high('高'),
  medium('中'),
  low('低');

  const PublicDemoChance(this.label);
  final String label;

  /// 成功率（％）と高・中・低の境目（[ofPercent] と同じ区切り）.
  static const String percentLegend = '高=70%以上・中=40〜69%・低=39%以下';

  static PublicDemoChance ofPercent(int percent) {
    if (percent >= 70) return high;
    if (percent >= 40) return medium;
    return low;
  }
}

/// お金を払うタイミング（テストプレイ 2026-12-23）: 求人費・研修費などは
/// 選んだ瞬間に現金が減り、帰社日・祝い金・立て替えなどは月末の締めで払う.
/// 出費のある選択肢の札の下に出す.
enum PublicDemoPaymentTiming {
  now('今すぐ支払い'),
  monthEnd('月末に支払い');

  const PublicDemoPaymentTiming(this.label);
  final String label;
}

class PublicDemoDecisionOption {
  const PublicDemoDecisionOption({
    required this.id,
    required this.label,
    required this.cost,
    required this.ifDeclined,
    this.outcome,
    this.chance,
    this.chanceReason,
    this.disabledReason,
    this.personId,
    this.chanceNote,
    this.chanceStages,
    this.pass = false,
    this.merit,
    this.demerit,
    this.destructive = false,
    this.payment,
    this.warning,
    this.lowerNote,
    this.slotNote,
    this.peopleLine,
  });

  /// 提案先の取引先の枠（「枠1/2人」）. 見出しの行の右に出す（カードの高さを
  /// 増やさない. 360×800）.
  final String? slotNote;

  /// 誰の提案か・取引先の枠を誰が使っているか（2027-01-02: 顔のアイコンと
  /// 「枠2/3人」だけでは分からない）. 見出しの下の1行.
  final String? peopleLine;

  /// 同席などで成功率が下がるときの理由（赤の−の1行）.
  final String? lowerNote;

  /// 赤字など、確定の前に必ず読んでほしい注意（赤い帯）.
  final String? warning;

  /// 出費があるときの支払いのタイミング（出費がない・給与のような毎月の
  /// 費用は null）.
  final PublicDemoPaymentTiming? payment;

  /// 面談ミニゲーム（2026-12-17）: 選んだときのよい点・悪い点を1行ずつ
  /// （あれば「選ばないと」「成功率の理由」の行の代わりに出す）.
  final String? merit;
  final String? demerit;

  /// 取り返しにくい選択（撤退・契約を延長しない）: 赤い別ボタンで出し、
  /// 押したあとに確認を1回挟む（2026-12-20）.
  final bool destructive;

  /// 成功率の円の下に出す短い数字（「72点」「85%」）。同じ「高」でも
  /// 選択肢ごとの差が読めるようにする（プレイ検証の指摘2）.
  final String? chanceNote;

  /// 面談が2段階のときの内訳（「上位82%\n客先75%」）. [chanceNote] の下に出す.
  final String? chanceStages;

  /// 見送る・閉じる側と、何もしない・そのまま受ける側の選択肢。「選ばないと：」
  /// の行を出さない（「見送る」を選ばないと「採用する」、と逆に読めてしまう
  /// ため）.
  final bool pass;

  bool get isPass =>
      pass ||
      id == 'skip' ||
      id == 'wait' ||
      id == 'decline' ||
      id == 'hold' ||
      // 「見送る」「断る」「取り下げる」は、選ばないと逆のことが起きる側。
      // 「選ばないと：採用する」のような逆向きの説明は出さない（2026-12-20）.
      label.contains('見送') ||
      label.contains('断る') ||
      label.contains('取り下げ');

  /// 選択肢が人なら、その人の顔を出す.
  final String? personId;

  final String id;
  final String label;

  /// What it costs: "行動1", "10万円", "なし", ...
  final String cost;

  /// やめた場合: what happens if the player does not choose this.
  final String ifDeclined;

  /// One line on what choosing it does.
  final String? outcome;
  final PublicDemoChance? chance;
  final String? chanceReason;

  /// Non-null when the option cannot be chosen now (e.g. no 行動 left).
  final String? disabledReason;

  bool get enabled => disabledReason == null;

  /// 強制イベント（Owner決定 2026-12-19）: 「選ばないと」の行を出さない版
  /// （選ばずに閉じることができないため）.
  PublicDemoDecisionOption forced() => PublicDemoDecisionOption(
    id: id,
    label: label,
    cost: cost,
    ifDeclined: '',
    outcome: outcome,
    chance: chance,
    chanceReason: chanceReason,
    disabledReason: disabledReason,
    personId: personId,
    chanceNote: chanceNote,
    chanceStages: chanceStages,
    pass: pass,
    merit: merit,
    demerit: demerit,
    destructive: destructive,
    payment: payment,
    warning: warning,
    lowerNote: lowerNote,
    slotNote: slotNote,
    peopleLine: peopleLine,
  );
}

class PublicDemoDecisionSpec {
  const PublicDemoDecisionSpec({
    required this.id,
    required this.title,
    required this.situation,
    required this.hiyoriOpinion,
    required this.salesOpinion,
    required this.options,
    this.salesVoiceName,
    this.ifNothing,
    this.ifNothingBad = true,
    this.sceneAsset,
    this.facts = const [],
    this.factsNote,
    this.profile,
    this.tall = false,
    this.profileActionsLabel = '研修・1on1',
    this.profileAggregate,
    this.chanceLegend,
  }) : assert(options.length >= 1 && options.length <= absoluteMaxOptions);

  /// 社員パラメータ（2026-12-16）: 分かったことを短い札で並べる
  /// （「社交性 高・誰とでも打ち解ける」）。空なら出さない.
  final List<String> facts;

  /// 札の下の一行（「まだ分からない：あと7項目」）。null なら出さない.
  final String? factsNote;

  /// 社員詳細（Owner決定 2026-12-18）: パラメータ欄とスキルシート欄.
  /// null でなければ、意見と選択肢を「研修・1on1」タブに入れ、
  /// 「パラメータ」「スキルシート」タブと切り替えて出す.
  final PublicDemoPersonProfile? profile;

  /// 選択肢タブの名前.
  final String profileActionsLabel;

  /// 育成とエピソード（2026-12-18）:「育成」タブの操作に使う集約.
  final PublicDemoAggregate? profileAggregate;

  /// ART-25: 山場の場面の絵（シートの上に細い帯で出す）. null なら出さない.
  final String? sceneAsset;

  static const double sceneHeight = 84;

  /// 同じ判断で、選択肢だけを差し替える（強制イベントが選択肢を絞るのに使う）.
  PublicDemoDecisionSpec withOptions(List<PublicDemoDecisionOption> next) =>
      PublicDemoDecisionSpec(
        id: id,
        title: title,
        situation: situation,
        hiyoriOpinion: hiyoriOpinion,
        salesOpinion: salesOpinion,
        options: next,
        salesVoiceName: salesVoiceName,
        ifNothing: ifNothing,
        ifNothingBad: ifNothingBad,
        sceneAsset: sceneAsset,
        facts: facts,
        factsNote: factsNote,
        profile: profile,
        profileActionsLabel: profileActionsLabel,
        profileAggregate: profileAggregate,
        chanceLegend: chanceLegend,
        tall: tall,
      );

  PublicDemoDecisionSpec withScene(String? asset) => PublicDemoDecisionSpec(
    id: id,
    title: title,
    situation: situation,
    hiyoriOpinion: hiyoriOpinion,
    salesOpinion: salesOpinion,
    options: options,
    salesVoiceName: salesVoiceName,
    ifNothing: ifNothing,
    ifNothingBad: ifNothingBad,
    sceneAsset: asset,
    facts: facts,
    factsNote: factsNote,
    profile: profile,
    profileActionsLabel: profileActionsLabel,
    profileAggregate: profileAggregate,
    chanceLegend: chanceLegend,
    tall: tall,
  );

  /// 成功率の円の高・中・低が何の境目かの1行. null なら ％ の目安を出す
  /// （円のない判断では出さない）.
  final String? chanceLegend;

  /// 画面に出す境目の1行.
  String? get chanceLegendLine => options.any((o) => o.chance != null)
      ? chanceLegend ?? '成功率の目安：${PublicDemoChance.percentLegend}'
      : null;

  /// 再設計 第4段階: どれも選ばなかった場合（ランダムイベント）。null なら
  /// 出さない.
  final String? ifNothing;

  /// 何もしない場合が痛手か（赤）、何も起きないだけか（灰）.
  final bool ifNothingBad;

  static const int maxOptions = 3;

  /// 帰社日（2026-12-20）の決め方・やることだけは、選択肢を7つまで出せる.
  static const int absoluteMaxOptions = 7;

  /// Max share of the screen height the sheet may take.
  static const double maxHeightFactor = 0.78;

  /// 社員詳細（タブつき）は、提案ボタンまで入るので少し高く取る（Owner決定
  /// 2026-12-21. 360×800 でスクロールなしに収める）.
  static const double profileMaxHeightFactor = 0.9;

  /// 案件名が長い盤面でも 360×800 でスクロールしないよう、高めに取る（BPの紹介、
  /// 対象と利用中の名前の行がある提案シート）.
  final bool tall;

  final String id;
  final String title;

  /// Up to two lines on what is at stake.
  final String situation;

  /// ひより（慎重）.
  final String hiyoriOpinion;

  /// 営業（攻め）.
  final String salesOpinion;

  /// 営業の吹き出しの名前。null のとき（営業担当がいない間）は出さない.
  final String? salesVoiceName;
  final List<PublicDemoDecisionOption> options;
}

/// Opens [spec] and returns the chosen option's id (null when closed).
///
/// [forced]（強制イベント, Owner決定 2026-12-19）: 外を押す・下へ引く・戻る
/// で閉じられない。選択肢のどれかを選ぶまで進めない.
Future<String?> showPublicDemoDecisionSheet(
  BuildContext context,
  PublicDemoDecisionSpec spec, {
  bool forced = false,
}) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    isDismissible: !forced,
    enableDrag: !forced,
    showDragHandle: !forced,
    constraints: BoxConstraints(
      // 公開版4〜9月検証: 広い画面で全幅に伸ばさない（本文と成功率の円を近くに）.
      maxWidth: PublicDemoSheetMetrics.maxWidth,
      // 画面の大きさが分からないとき（0）は高さを絞らない.
      maxHeight: height > 0
          ? height *
                (spec.profile != null || spec.tall
                    ? PublicDemoDecisionSpec.profileMaxHeightFactor
                    : PublicDemoDecisionSpec.maxHeightFactor)
          : double.infinity,
    ),
    builder: (sheetContext) => PopScope(
      canPop: !forced,
      child: Padding(
        padding: forced ? const EdgeInsets.only(top: 12) : EdgeInsets.zero,
        child: PublicDemoDecisionSheet(
          spec: spec,
          onChoose: (id) => Navigator.of(sheetContext).pop(id),
        ),
      ),
    ),
  );
}

Color publicDemoChanceColor(PublicDemoChance chance) => switch (chance) {
  PublicDemoChance.high => PublicDemoFacePalette.working,
  PublicDemoChance.medium => const Color(0xFFEF6C00),
  PublicDemoChance.low => PublicDemoFacePalette.danger,
};

/// 第3.5段階（モックv3）: 大きな選択肢ボタン、成功率は色付きの大きな円、理由1行。
/// ひよりと営業の意見は顔＋吹き出しの一言.
class PublicDemoDecisionSheet extends StatelessWidget {
  const PublicDemoDecisionSheet({
    super.key,
    required this.spec,
    required this.onChoose,
  });

  final PublicDemoDecisionSpec spec;
  final ValueChanged<String> onChoose;

  List<Widget> _actions() => [
    const SizedBox(height: 8),
    // 公開版4〜9月検証: 営業の名札が顔より広く、横に2つ並べると吹き出しの
    // 本文に食い込んで3行に潰れていた。助言は縦に並べ、名札は吹き出しの
    // 1行目に入れる.
    _Opinion(
      key: const Key('public-demo-decision-opinion-hiyori'),
      speaker: 'ひより',
      text: spec.hiyoriOpinion,
      color: PublicDemoFrameColors.hiyori,
      face: const PublicDemoHiyoriFace(
        mood: PublicDemoHiyoriMood.serious,
        size: 30,
      ),
    ),
    if (spec.salesVoiceName case final voice?) ...[
      const SizedBox(height: 6),
      _Opinion(
        key: const Key('public-demo-decision-opinion-sales'),
        speaker: voice,
        text: spec.salesOpinion,
        color: PublicDemoFrameColors.sales,
        face: PublicDemoFace(
          personId: PublicDemoPortraits.salesVoicePersonId,
          ring: PublicDemoFaceRing.staff,
          size: 30,
        ),
      ),
    ],
    SizedBox(height: spec.chanceLegendLine == null ? 10 : 2),
    if (spec.chanceLegendLine case final legend?)
      Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text(
          legend,
          key: const Key('public-demo-decision-chance-legend'),
          style: const TextStyle(fontSize: 10.5, color: Colors.black54),
        ),
      ),
    for (final option in spec.options)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _OptionButton(
          option: option,
          onTap: option.enabled ? () => onChoose(option.id) : null,
        ),
      ),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      key: Key('public-demo-decision-sheet-${spec.id}'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (spec.sceneAsset case final scene?)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: PublicDemoDecisionSpec.sceneHeight,
                  child: Image.asset(
                    scene,
                    key: const Key('public-demo-decision-scene'),
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.2),
                    cacheWidth: 480,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          Text(
            spec.title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          PublicDemoGlossaryText(
            spec.situation,
            key: const Key('public-demo-decision-situation'),
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          if (spec.facts.isNotEmpty || spec.factsNote != null)
            Padding(
              key: const Key('public-demo-decision-facts'),
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 4,
                runSpacing: 3,
                children: [
                  for (final fact in spec.facts)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: PublicDemoGlossaryText(
                        fact,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  if (spec.factsNote case final note?)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1),
                      child: Text(
                        note,
                        key: const Key('public-demo-decision-facts-note'),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.black45,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (spec.ifNothing case final ifNothing?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Container(
                key: const Key('public-demo-decision-if-nothing'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: spec.ifNothingBad
                      ? const Color(0xFFFFEBEE)
                      : const Color(0xFFF2F2F2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '選ばない場合：$ifNothing',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: spec.ifNothingBad
                        ? PublicDemoFacePalette.danger
                        : Colors.black54,
                  ),
                ),
              ),
            ),
          if (spec.profile case final profile?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: PublicDemoProfileTabs(
                profile: profile,
                aggregate: spec.profileAggregate,
                onAction: onChoose,
                actionsLabel: spec.profileActionsLabel,
                actions: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: _actions(),
                ),
              ),
            )
          else
            ..._actions(),
        ],
      ),
    ),
  );
}

class _Opinion extends StatelessWidget {
  const _Opinion({
    super.key,
    required this.speaker,
    required this.text,
    required this.color,
    required this.face,
  });

  final String speaker;
  final String text;
  final Color color;
  final Widget face;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      face,
      const SizedBox(width: 6),
      Expanded(
        child: Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.only(
              topRight: Radius.circular(12),
              bottomLeft: Radius.circular(12),
              bottomRight: Radius.circular(12),
              topLeft: Radius.circular(3),
            ),
          ),
          // Owner実プレイ指摘: 吹き出しは省略記号で切らない.
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$speaker　',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.black54,
                  ),
                ),
                TextSpan(text: text),
              ],
            ),
            style: const TextStyle(fontSize: 12, height: 1.3),
          ),
        ),
      ),
    ],
  );
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.option, required this.onTap});

  final PublicDemoDecisionOption option;
  final VoidCallback? onTap;

  /// プレイ検証の指摘2: 成功率の円は結果が運や評価で決まる選択肢にだけ出す
  /// （確実に決まる選択肢に「高」を付けると、両方「高」で推奨が読めない）。
  /// 2行目は選んだときに起きること、3行目は成功率の理由か「選ばないと」.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    final chance = option.chance;
    final second = option.disabledReason ?? option.outcome ?? '';
    final third = chance != null
        ? (option.chanceReason ?? '')
        : option.isPass || option.ifDeclined.isEmpty
        ? ''
        : '選ばないと：${option.ifDeclined}';
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: enabled ? Colors.white : const Color(0xFFF2F2F2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: !enabled
                ? Colors.black12
                : option.destructive
                ? PublicDemoFrameColors.danger
                : scheme.primary,
            width: enabled ? 2 : 1,
          ),
        ),
        child: InkWell(
          key: Key('public-demo-decision-option-${option.id}'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Row(
              children: [
                if (option.personId case final personId?) ...[
                  PublicDemoFace(personId: personId, size: 40),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 支払いのタイミングは見出しと同じ行に出す（カードの
                      // 高さを増やさない. 360×800）.
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              option.label,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: !enabled
                                    ? Colors.black38
                                    : option.destructive
                                    ? PublicDemoFrameColors.danger
                                    : scheme.primary,
                              ),
                            ),
                          ),
                          if (option.slotNote case final slot?)
                            Text(
                              slot,
                              key: Key(
                                'public-demo-decision-slot-${option.id}',
                              ),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.black54,
                              ),
                            ),
                          if (option.payment case final payment?)
                            Text(
                              payment.label,
                              key: Key(
                                'public-demo-decision-payment-${option.id}',
                              ),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.black54,
                              ),
                            ),
                        ],
                      ),
                      if (option.peopleLine case final people?)
                        // 長い名前が並んでも1行のまま（高さを増やさない）.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            people,
                            key: Key(
                              'public-demo-decision-people-${option.id}',
                            ),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          _Chip(text: option.cost),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              second,
                              key: Key(
                                'public-demo-decision-outcome-${option.id}',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: option.disabledReason != null
                                    ? PublicDemoFrameColors.danger
                                    : Colors.black87,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (option.warning case final warning?)
                        PublicDemoDeficitBanner(
                          warning,
                          key: Key(
                            'public-demo-decision-warning-${option.id}',
                          ),
                        ),
                      // 2行目と同じ文の「＋」の行は出さない（二度読ませない）.
                      if (option.merit case final merit? when merit != second)
                        _ProsConsLine(
                          textKey: Key(
                            'public-demo-decision-merit-${option.id}',
                          ),
                          good: true,
                          text: merit,
                        ),
                      if (option.demerit case final demerit?)
                        _ProsConsLine(
                          textKey: Key(
                            'public-demo-decision-demerit-${option.id}',
                          ),
                          good: false,
                          text: demerit,
                        ),
                      if (option.lowerNote case final lower?)
                        _ProsConsLine(
                          textKey: Key(
                            'public-demo-decision-lower-${option.id}',
                          ),
                          good: false,
                          text: lower,
                        ),
                      if (third.isNotEmpty &&
                          option.merit == null &&
                          option.demerit == null)
                        Text(
                          third,
                          key: Key('public-demo-decision-note-${option.id}'),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.black54,
                          ),
                        ),
                    ],
                  ),
                ),
                if (chance != null) ...[
                  const SizedBox(width: 8),
                  _ChanceCircle(
                    optionId: option.id,
                    chance: chance,
                    note: option.chanceNote,
                    stages: option.chanceStages,
                    enabled: enabled,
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

/// よい点（緑の＋）・悪い点（赤の−）の1行.
class _ProsConsLine extends StatelessWidget {
  const _ProsConsLine({
    required this.textKey,
    required this.good,
    required this.text,
  });

  final Key textKey;
  final bool good;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = good ? const Color(0xFF2E7D32) : PublicDemoFrameColors.danger;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            good ? Icons.add_circle : Icons.remove_circle,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              text,
              key: textKey,
              style: TextStyle(fontSize: 11.5, color: color, height: 1.25),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChanceCircle extends StatelessWidget {
  const _ChanceCircle({
    required this.optionId,
    required this.chance,
    required this.note,
    required this.enabled,
    this.stages,
  });

  final String? stages;

  final String optionId;
  final PublicDemoChance chance;
  final String? note;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final color = publicDemoChanceColor(chance);
    return Semantics(
      label:
          '成功率 ${chance.label}${note == null ? '' : ' $note'}'
          '${stages == null ? '' : ' ${stages!.replaceAll('\n', ' ')}'}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 高／中／低だけでは何の値か分からないので必ず「成功率」と添える.
          Text(
            '成功率',
            key: Key('public-demo-decision-chance-label-$optionId'),
            maxLines: 1,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Colors.black54,
            ),
          ),
          Container(
            key: Key('public-demo-decision-chance-$optionId-${chance.name}'),
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: enabled ? color : color.withValues(alpha: 0.35),
            ),
            child: Text(
              chance.label,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          if (note != null)
            Text(
              note!,
              key: Key('public-demo-decision-chance-note-$optionId'),
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: enabled ? color : Colors.black38,
              ),
            ),
          if (stages != null)
            Text(
              stages!,
              key: Key('public-demo-decision-chance-stages-$optionId'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 9.5,
                height: 1.2,
                color: Colors.black54,
              ),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});

  final String text;

  /// 「行動1」「なし」だけでは何が減る・かからないのか分かりにくい（Issue #324
  /// 項目12）。チップの幅は変えられない（360×800）ので、長押し・読み上げに
  /// 「行動1回使う」「行動・費用なし」の言い換えを出す.
  @override
  Widget build(BuildContext context) {
    final full = publicDemoCostChipText(text);
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
    if (full == text) return chip;
    return Tooltip(message: full, child: chip);
  }
}

/// 判断の結果（面談の結果など）を大きく出すシート.
Future<void> showPublicDemoOutcomeSheet(
  BuildContext context, {
  required bool success,
  required String title,
  required String line,
  String? personId,
  String? detail,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: PublicDemoSheetMetrics.maxWidth),
  builder: (sheetContext) => SafeArea(
    top: false,
    child: Padding(
      key: const Key('public-demo-outcome-sheet'),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (personId != null)
            PublicDemoFace(
              personId: personId,
              size: 72,
              mouth: success ? PublicDemoMouth.smile : PublicDemoMouth.flat,
              ring: success
                  ? PublicDemoFaceRing.working
                  : PublicDemoFaceRing.waiting,
            ),
          const SizedBox(height: 8),
          Text(
            title,
            key: const Key('public-demo-outcome-title'),
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: success
                  ? PublicDemoFacePalette.working
                  : PublicDemoFacePalette.danger,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            line,
            key: const Key('public-demo-outcome-line'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14),
          ),
          // 社員パラメータ（2026-12-16）: 何が効いたか（1行）.
          if (detail != null) ...[
            const SizedBox(height: 4),
            Text(
              detail,
              key: const Key('public-demo-outcome-detail'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('public-demo-outcome-close'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('閉じる', style: TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
    ),
  ),
);

/// 赤字警告の見た目（判断シート・参画先の比較・入社前のカード）.
class PublicDemoDeficitBanner extends StatelessWidget {
  const PublicDemoDeficitBanner(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 3),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xFFFFEBEE),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: PublicDemoFacePalette.danger),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 11.5,
        height: 1.25,
        fontWeight: FontWeight.w800,
        color: PublicDemoFacePalette.danger,
      ),
    ),
  );
}
