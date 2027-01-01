// ストアの通知の読み替え. Android の「復元」は保留の購入にも restored が付く.
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:smile_enjoy_story/app/purchase/purchase_gateway.dart';
import 'package:smile_enjoy_story/app/purchase/store_purchase_gateway.dart';

GooglePlayPurchaseDetails _android(PurchaseStateWrapper state) =>
    GooglePlayPurchaseDetails.fromPurchase(
      PurchaseWrapper(
        orderId: 'order',
        packageName: 'com.perusonao.sesstory',
        purchaseTime: 0,
        purchaseToken: 'token',
        signature: '',
        products: const [fullVersionProductId],
        isAutoRenewing: false,
        originalJson: '{}',
        isAcknowledged: false,
        purchaseState: state,
      ),
    ).single..status = PurchaseStatus.restored;

void main() {
  Future<void> complete(PurchaseDetails _) async {}

  test('支払い済みの復元は restored で、受け取りを返す', () {
    final event = StorePurchaseGateway.toEvent(
      _android(PurchaseStateWrapper.purchased),
      complete,
    );
    expect(event.status, PurchaseEventStatus.restored);
    expect(event.complete, isNotNull);
  });

  test('保留の購入は、復元でも保留のまま（解放しない・受け取りを返さない）', () {
    final event = StorePurchaseGateway.toEvent(
      _android(PurchaseStateWrapper.pending),
      complete,
    );
    expect(event.status, PurchaseEventStatus.pending);
    expect(event.complete, isNull);
  });
}
