// 製品版の買い切り: 購入・復元・キャンセル・失敗・保留と、購入状態の保持.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smile_enjoy_story/app/purchase/full_version_controller.dart';
import 'package:smile_enjoy_story/app/purchase/purchase_gateway.dart';

import 'fake_purchase_gateway.dart';

void main() {
  late FakePurchaseGateway gateway;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    gateway = FakePurchaseGateway();
  });

  Future<FullVersionController> started() async {
    final controller = FullVersionController(
      gateway,
      restoreGrace: Duration.zero,
    );
    addTearDown(controller.dispose);
    await controller.start();
    return controller;
  }

  Future<bool> savedOwned() async =>
      (await SharedPreferences.getInstance()).getBool(
        FullVersionController.ownedKey,
      ) ??
      false;

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('最初は未購入で、商品の価格はストアから読む', () async {
    final c = await started();
    expect(c.isOwned, isFalse);
    await c.loadProduct();
    expect(c.product!.price, '¥800');
    expect(c.message, isNull);
  });

  test('購入できたら解放して記録し、ストアに受け取りを返す', () async {
    final c = await started();
    await c.buy();
    expect(c.activity, FullVersionActivity.purchasing);
    gateway.emit(PurchaseEventStatus.purchased);
    await settle();
    expect(c.isOwned, isTrue);
    expect(c.activity, FullVersionActivity.idle);
    expect(await savedOwned(), isTrue);
    expect(gateway.completed, [PurchaseEventStatus.purchased]);
  });

  test('購入状態は次の起動でも残る', () async {
    SharedPreferences.setMockInitialValues({
      FullVersionController.ownedKey: true,
    });
    gateway.restoresSilently = true;
    final c = await started();
    expect(c.isOwned, isTrue);
    expect(gateway.restoreCalls, 0);
    await c.buy();
    expect(gateway.buyCalls, 0, reason: '購入済みは二重に買わない');
  });

  for (final (status, id, text) in [
    (PurchaseEventStatus.canceled, '', 'キャンセル'),
    (PurchaseEventStatus.canceled, null, 'キャンセル'),
    (PurchaseEventStatus.error, '', '購入できませんでした'),
    (PurchaseEventStatus.error, null, '購入できませんでした'),
    (PurchaseEventStatus.pending, null, '承認待ち'),
  ]) {
    test('$status（ID「${id ?? 'あり'}」）は解放せず、もう一度押せる', () async {
      final c = await started();
      await c.buy();
      gateway.emit(status, productId: id);
      await settle();
      expect(c.isOwned, isFalse);
      expect(c.activity, FullVersionActivity.idle);
      expect(c.message, contains(text));
      expect(await savedOwned(), isFalse);
      await c.buy();
      expect(gateway.buyCalls, 2);
    });
  }

  test('保留のあとで支払いが終わると解放する', () async {
    final c = await started();
    await c.buy();
    gateway.emit(PurchaseEventStatus.pending);
    await settle();
    gateway.emit(PurchaseEventStatus.purchased);
    await settle();
    expect(c.isOwned, isTrue);
    expect(c.message, isNull);
  });

  test('ほかの製品の通知は無視する', () async {
    final c = await started();
    gateway.emit(PurchaseEventStatus.purchased, productId: 'other');
    await settle();
    expect(c.isOwned, isFalse);
    expect(gateway.completed, isEmpty);
  });

  test('復元: 購入があれば解放する', () async {
    gateway.restoreEvents = [gateway.event(PurchaseEventStatus.restored)];
    final c = await started();
    await c.restore();
    expect(c.isOwned, isTrue);
    expect(c.message, isNull);
    expect(await savedOwned(), isTrue);
  });

  test('復元: 購入がなければ知らせて、未購入のまま', () async {
    final c = await started();
    await c.restore();
    expect(c.isOwned, isFalse);
    expect(c.activity, FullVersionActivity.idle);
    expect(c.message, contains('見つかりません'));
  });

  test('復元の失敗は知らせる', () async {
    gateway.restoreError = Exception('offline');
    final c = await started();
    await c.restore();
    expect(c.activity, FullVersionActivity.idle);
    expect(c.message, contains('復元できませんでした'));
  });

  test('購入中に通知が返らなくても、復元は押せる', () async {
    final c = await started();
    await c.buy();
    await c.restore();
    expect(gateway.restoreCalls, 1);
    expect(c.activity, FullVersionActivity.idle);
  });

  test('購入画面が開けないときは、復元を試してから失敗を知らせる', () async {
    gateway.buyError = Exception('no store');
    final c = await started();
    await c.buy();
    expect(gateway.restoreCalls, 1);
    expect(c.activity, FullVersionActivity.idle);
    expect(c.message, contains('始められませんでした'));
  });

  test('すでに購入済みで開けないときは、復元して解放する', () async {
    gateway.buyStarts = false;
    gateway.restoreEvents = [gateway.event(PurchaseEventStatus.restored)];
    final c = await started();
    await c.buy();
    expect(c.isOwned, isTrue);
  });

  test('itemAlreadyOwned のエラーは復元して解放する', () async {
    gateway.restoreEvents = [gateway.event(PurchaseEventStatus.restored)];
    final c = await started();
    gateway.emit(
      PurchaseEventStatus.error,
      productId: '',
      error: 'BillingResponse.itemAlreadyOwned',
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(c.isOwned, isTrue);
  });

  test('黙って読み直せるストア（Android）は、起動時に読み直す', () async {
    gateway
      ..restoresSilently = true
      ..restoreEvents = [gateway.event(PurchaseEventStatus.restored)];
    final c = await started();
    await settle();
    expect(c.isOwned, isTrue);
    expect(c.message, isNull);
  });

  test('商品が読めないときは知らせる（ストア未登録など）', () async {
    gateway.storeProduct = null;
    final c = await started();
    await c.loadProduct();
    expect(c.product, isNull);
    expect(c.message, contains('取得できませんでした'));
  });
}
