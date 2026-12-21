import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';

void main() {
  test('案件名のない出来事見出しは種類名のまま落ちずに出せる', () {
    final aggregate = PublicDemoAggregate.initial();
    expect(aggregate.assignmentPlaceOf('nobody'), isNull);
  });
}
