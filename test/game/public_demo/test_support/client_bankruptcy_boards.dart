import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_bankruptcy.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';

import 'public_demo_strategy_bot.dart';

/// Every month start the strategy bot plays through, seed by seed.
Iterable<PublicDemoAggregate> botMonthStarts({
  int seeds = 200,
  List<PublicDemoStrategyPolicy> policies = const [
    PublicDemoStrategyPolicy.standard,
    PublicDemoStrategyPolicy.growthWithLoan,
  ],
}) sync* {
  for (var seed = 0; seed < seeds; seed++) {
    for (final policy in policies) {
      final starts = <PublicDemoAggregate>[];
      PublicDemoStrategyBot.run(seed, policy, onMonthStart: starts.add);
      yield* starts;
    }
  }
}

/// The engineers billing this month, by the client they work at.
Map<String, List<String>> billingByClient(PublicDemoAggregate a) {
  final billed = a.workflow.assignedEngineerIds(month: a.state.month);
  final result = <String, List<String>>{};
  for (final row in a.workflow.assignments) {
    if (!billed.contains(row.engineerId) || !row.hasContractTerm) continue;
    final client = PublicDemoClientBankruptcy.clientOf(a.state, row);
    if (client != null) (result[client] ??= []).add(row.engineerId);
  }
  return result;
}

/// [a] with its saved JSON edited by [edit] (state.management).
PublicDemoAggregate editManagement(
  PublicDemoAggregate a,
  void Function(Map<String, dynamic> management) edit,
) {
  final json = _deepCopy(a.toJson()) as Map<String, dynamic>;
  final state = json['state'] as Map<String, dynamic>;
  edit(state['management'] as Map<String, dynamic>);
  return PublicDemoAggregate.fromJson(json);
}

/// [a] with the old 「取引先の倒産リスク」 decision open, as a save written
/// while it was still drawn would have it.
PublicDemoAggregate withSavedBankruptcyRisk(
  PublicDemoAggregate a,
  String engineerId,
) => editManagement(a, (m) {
  final month = a.state.month;
  (m['randomEvents'] ??=
      <String, dynamic>{})['$month'] = PublicDemoRandomEventInstance(
    kind: PublicDemoRandomEventKind.clientBankruptcy,
    month: month,
    clientEngineerId: engineerId,
  ).toJson();
  (m['randomEventChoices'] as Map?)?.remove('$month');
});

Object? _deepCopy(Object? value) => switch (value) {
  Map() => <String, dynamic>{
    for (final e in value.entries) e.key as String: _deepCopy(e.value),
  },
  List() => [for (final v in value) _deepCopy(v)],
  _ => value,
};
