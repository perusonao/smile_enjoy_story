import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_exact_man.dart';
import '../../../game/public_demo/public_demo_hiyori.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';

/// ひよりの進路（Owner決定 2026-12-20）: 1年目の途中に出る強制イベント.
///
/// ひより本人の希望と会社の状況を見せて、3つの進路から必ず1つ選ぶ（見送りは
/// ない）。どの進路にも良い点と悪い点があり、会社によって合う進路が変わる.
class PublicDemoHiyoriDecisions {
  const PublicDemoHiyoriDecisions._();

  static const String decisionId = 'hiyori-path';

  /// 山場（10）の次に出す.
  static const int importance = 11;

  static const String optionPrefix = 'path:';

  /// 進路の強制イベントを出すか（製品では常に true）。月を進める流れを確かめる
  /// 既存のUIテストは、初回強制イベントと同じく false にして使う.
  @visibleForTesting
  static bool enabledForTesting = true;

  static PublicDemoPendingDecision? pending(PublicDemoAggregate aggregate) {
    if (!enabledForTesting || !aggregate.hiyoriOfferOpen) return null;
    return PublicDemoPendingDecision(
      id: decisionId,
      kind: PublicDemoDecisionKind.hiyoriPath,
      title: 'ひよりの進路',
      detail: 'ひよりの希望：${aggregate.hiyoriHope.label}',
      costLabel: 'なし',
      importance: importance,
      personId: 'hiyori',
      buttonLabel: '進路を決める',
      forced: true,
    );
  }

  /// ひよりの給与は、会計・社員タブと同じ正確な額（20.5万円を21万円に丸めない）.
  static String _man(int yen) => publicDemoExactManYen(yen);

  static String _salaryRange(PublicDemoHiyoriPath path) {
    final table = PublicDemoHiyoriRules.salaryByStage[path]!;
    // テストプレイ 2026-12-23: 「27万→40万」が今すぐの昇給に読めたので、
    // 最初の月給と、段階が上がった最大の月給だと分かる形にする.
    return '月給${_man(table.first)}（段階で最大${_man(table.last)}）';
  }

  /// 会社の状況の1行（希望の理由）.
  static String situationOf(PublicDemoAggregate a) {
    final hope = a.hiyoriHope;
    final why = switch (hope) {
      PublicDemoHiyoriPath.manager => 'みんなの満足度が気になっています',
      PublicDemoHiyoriPath.sales => '待機中の人が多く、仕事を取ってきたいと考えています',
      PublicDemoHiyoriPath.general => '会社は落ち着いていて、制度を整えたいと考えています',
    };
    return 'ひよりは「${hope.label}」を希望しています（$why）。'
        '決めると来月から効き、段階や2月の評価で給与が上がります。'
        '希望どおりが得とは限りません';
  }

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final hope = aggregate.hiyoriHope;
    PublicDemoDecisionOption option({
      required PublicDemoHiyoriPath path,
      required String merit,
      required String demerit,
    }) => PublicDemoDecisionOption(
      id: '$optionPrefix${path.key}',
      label: path.label,
      cost: _salaryRange(path),
      outcome: hope == path ? 'ひよりの希望' : null,
      merit: merit,
      demerit: demerit,
      ifDeclined: '',
    );
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: 'ひよりの進路を決める',
      situation: situationOf(aggregate),
      hiyoriOpinion: '私の進路は会社の形を変えます。どれを選んでも、あとから困ることがあります。',
      salesOpinion: '営業の手が増えるのは助かるけど、総務の土台も大事だよね。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      sceneAsset: null,
      options: [
        option(
          path: PublicDemoHiyoriPath.general,
          merit: '制度・福利厚生・帰社日の効果が上がり、満足度の下支えになる',
          demerit: '行動は増えない。給与の伸びはゆるやか',
        ),
        option(
          path: PublicDemoHiyoriPath.sales,
          merit: '営業として行動が増え、開拓と関係構築に効く（営業成績3軸の対象）',
          demerit: '総務の下支えがなくなる。給与（人件費）の伸びは最大。据え置くと効きが弱まる',
        ),
        option(
          path: PublicDemoHiyoriPath.manager,
          merit: '満足度の低下と退職の予兆を早く察知。1on1・相談が楽になる',
          demerit: '総務より給与の伸びが大きい。売上に直接は効かない',
        ),
      ],
    );
  }

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    String optionId,
  ) {
    if (!optionId.startsWith(optionPrefix)) {
      return PublicDemoDecisionResult(aggregate);
    }
    final path = PublicDemoHiyoriPath.fromKey(
      optionId.substring(optionPrefix.length),
    );
    if (path == null) return PublicDemoDecisionResult(aggregate);
    final next = aggregate.chooseHiyoriPath(path);
    if (identical(next, aggregate)) return PublicDemoDecisionResult(aggregate);
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: 'ひよりの進路：${path.label}',
        line: PublicDemoHiyoriVoice.chosenLine(path),
        personId: 'hiyori',
        detail: '来月から効く・${_salaryRange(path)}',
      ),
    );
  }
}
