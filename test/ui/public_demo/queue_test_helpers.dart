import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// ホームの「今月の必須」から1件ずつ進め、題名が [title]（または判断の id が
/// [id]）の判断を開く。なければ「任意・繰越」の一覧から開く。見つかれば true.
/// 目的の判断でないカードは「あとで」で次へ送る。必須の判断のカード
/// （「あとで」がない）は、その場で決めずに閉じる.
Future<bool> openQueuedDecision(
  WidgetTester tester, {
  String? title,
  String? id,
}) async {
  assert(title != null || id != null);
  if (await _openFromRequiredQueue(tester, title: title, id: id)) return true;
  return _openFromCarryList(tester, title: title, id: id);
}

/// 「任意・繰越」の一覧から開く（2026-12-28）.
Future<bool> _openFromCarryList(
  WidgetTester tester, {
  String? title,
  String? id,
}) async {
  final close = find.byKey(const Key('public-demo-queue-close'));
  if (close.evaluate().isNotEmpty) {
    await tester.tap(close);
    await tester.pumpAndSettle();
  }
  final carry = find.byKey(const Key('public-demo-carry-decisions'));
  if (carry.evaluate().isEmpty) return false;
  await tester.tap(carry);
  await tester.pumpAndSettle();
  final list = find.byKey(const Key('public-demo-carry-list'));
  if (list.evaluate().isEmpty) return false;
  final row = id != null
      ? find.byKey(Key('public-demo-decision-row-$id'))
      // 種類の見出しにも同じ言葉があるので、行の中の題名だけを探す.
      : find.descendant(
          of: find.byWidgetPredicate((w) {
            final k = w.key;
            return k is ValueKey<String> &&
                k.value.startsWith('public-demo-decision-row-');
          }),
          matching: find.textContaining(title!),
        );
  if (row.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      row,
      120,
      scrollable: find
          .descendant(of: list, matching: find.byType(Scrollable))
          .first,
      maxScrolls: 40,
    ).catchError((_) {});
  }
  if (row.evaluate().isEmpty) {
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    return false;
  }
  await tester.ensureVisible(row.first);
  await tester.tap(row.first);
  await tester.pumpAndSettle();
  return true;
}

Future<bool> _openFromRequiredQueue(
  WidgetTester tester, {
  String? title,
  String? id,
}) async {
  assert(title != null || id != null);
  final more = find.byKey(const Key('public-demo-more-decisions'));
  if (more.evaluate().isEmpty) return false;
  await tester.ensureVisible(more);
  await tester.tap(more);
  await tester.pumpAndSettle();
  for (var i = 0; i < 60; i++) {
    final titleFinder = find.byKey(const Key('public-demo-queue-title'));
    if (titleFinder.evaluate().isEmpty) return false;
    final shown = (tester.widget<Text>(titleFinder).data) ?? '';
    final shownId = _cardId(tester);
    final members = _memberIds(tester);
    final match = id != null ? shownId == id : shown.contains(title!);
    if (match) {
      await tester.tap(find.byKey(const Key('public-demo-queue-decide')));
      await tester.pumpAndSettle();
      return true;
    }
    // 同じ区分の判断は1枚のカードに束ねてある（2026-12-21）. 目的の判断が
    // 束の中にあれば、「一覧」から開く.
    if (id != null && members.contains(id)) {
      final list = find.byKey(const Key('public-demo-queue-open-list'));
      if (list.evaluate().isNotEmpty) {
        await tester.tap(list);
        await tester.pumpAndSettle();
        final row = find.byKey(Key('public-demo-decision-row-$id'));
        if (row.evaluate().isNotEmpty) {
          await tester.ensureVisible(row);
          await tester.tap(row);
          await tester.pumpAndSettle();
          return true;
        }
      }
    }
    if (id == null && _memberTitles(tester).any((t) => t.contains(title!))) {
      final list = find.byKey(const Key('public-demo-queue-open-list'));
      if (list.evaluate().isNotEmpty) {
        await tester.tap(list);
        await tester.pumpAndSettle();
        final row = find.descendant(
          of: find.byKey(const Key('public-demo-pending-list')),
          matching: find.textContaining(title!),
        );
        if (row.evaluate().isNotEmpty) {
          await tester.ensureVisible(row.first);
          await tester.tap(row.first);
          await tester.pumpAndSettle();
          return true;
        }
        // 見つからない束は、一覧を閉じてキューを抜ける.
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        return false;
      }
    }
    final later = find.byKey(const Key('public-demo-queue-later'));
    if (later.evaluate().isEmpty) {
      await tester.tap(find.byKey(const Key('public-demo-queue-close')));
      await tester.pumpAndSettle();
      return false;
    }
    await tester.tap(later);
    await tester.pumpAndSettle();
  }
  return false;
}

/// カードが束ねている判断の題名.
List<String> _memberTitles(WidgetTester tester) {
  const prefix = 'public-demo-queue-titles:';
  for (final e in find.byWidgetPredicate((w) {
    final k = w.key;
    return k is ValueKey<String> && k.value.startsWith(prefix);
  }).evaluate()) {
    return (e.widget.key! as ValueKey<String>).value
        .substring(prefix.length)
        .split('|');
  }
  return const [];
}

/// カードが束ねている判断の id（1件だけならその1件）.
List<String> _memberIds(WidgetTester tester) {
  const prefix = 'public-demo-queue-members:';
  for (final e in find.byWidgetPredicate((w) {
    final k = w.key;
    return k is ValueKey<String> && k.value.startsWith(prefix);
  }).evaluate()) {
    return (e.widget.key! as ValueKey<String>).value
        .substring(prefix.length)
        .split(',');
  }
  return const [];
}

String? _cardId(WidgetTester tester) {
  const prefix = 'public-demo-queue-card-';
  for (final e in find.byWidgetPredicate((w) {
    final k = w.key;
    return k is ValueKey<String> && k.value.startsWith(prefix);
  }).evaluate()) {
    return (e.widget.key! as ValueKey<String>).value.substring(prefix.length);
  }
  return null;
}

/// 月を進める前に必須の判断が2件以上残っていると、1件ずつのカード
/// （n/N件目）が出る。出ていれば「判断する」を押して判断シートへ進む.
Future<void> confirmQueueCard(WidgetTester tester) async {
  final decide = find.byKey(const Key('public-demo-queue-decide'));
  if (decide.evaluate().isEmpty) return;
  await tester.tap(decide);
  await tester.pumpAndSettle();
}

/// 1件決めたあとは次の1件のカードが続く。残りを今は処理しないなら閉じる.
Future<void> closeQueueCardIfAny(WidgetTester tester) async {
  final close = find.byKey(const Key('public-demo-queue-close'));
  if (close.evaluate().isEmpty) return;
  await tester.tap(close);
  await tester.pumpAndSettle();
}
