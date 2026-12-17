import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_applicant.dart';

/// [aggregate] の経営の記録だけを JSON で書き換える（テスト用）.
PublicDemoAggregate _withManagement(
  PublicDemoAggregate aggregate,
  Map<String, dynamic> Function(Map<String, dynamic>) update,
) {
  final json = aggregate.toJson();
  final state = Map<String, dynamic>.from(json['state'] as Map);
  final management = Map<String, dynamic>.from(
    (state['management'] as Map?) ?? const {},
  );
  state['management'] = update(management);
  return PublicDemoAggregate.fromJson({...json, 'state': state});
}

/// 営業担当を [month]（省略時は今月）に雇った後のセーブ.
/// 2026-12-17 から営業担当は応募者の面接と採用の提示でしか雇えないが、
/// それより前のセーブ（4月に雇ったもの）はそのまま読み込める.
PublicDemoAggregate withSalesRepHired(
  PublicDemoAggregate aggregate, {
  int? month,
}) => _withManagement(
  aggregate,
  (m) => {...m, 'salesRepHiredMonth': month ?? aggregate.state.month},
);

/// 営業の応募者が来ている状態（[interviewed] なら面接済み）.
PublicDemoAggregate withSalesApplicant(
  PublicDemoAggregate aggregate, {
  bool interviewed = false,
  String name = '早川 誠',
}) => _withManagement(
  aggregate,
  (m) => {
    ...m,
    'salesApplicant': PublicDemoSalesApplicant(
      id: 'sales-applicant-1',
      name: name,
      background: '法人営業6年・SES営業の経験あり',
      appliedMonth: aggregate.state.month,
      interviewed: interviewed,
    ).toJson(),
    'salesApplicantsMet': 1,
  },
);
