import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'purchase_gateway.dart';

/// `in_app_purchase`（公式プラグイン）を使う本番の実装. iOS / Android だけ.
class StorePurchaseGateway implements PurchaseGateway {
  StorePurchaseGateway([InAppPurchase? store])
    : _store = store ?? InAppPurchase.instance;

  /// このビルドで課金が使えるか（Web とデスクトップは使えない）.
  static bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  final InAppPurchase _store;
  final Map<String, ProductDetails> _products = {};

  @override
  bool get restoresSilently => defaultTargetPlatform == TargetPlatform.android;

  @override
  Stream<List<PurchaseEvent>> get events => _store.purchaseStream.map(
    (purchases) => [
      for (final purchase in purchases)
        toEvent(purchase, _store.completePurchase),
    ],
  );

  @visibleForTesting
  static PurchaseEvent toEvent(
    PurchaseDetails purchase,
    Future<void> Function(PurchaseDetails) completePurchase,
  ) {
    // Android の restorePurchases は、支払いが終わっていない購入にも
    // restored を付けて返す. 元の状態を見て、保留は保留のままにする.
    final unpaid =
        purchase is GooglePlayPurchaseDetails &&
        purchase.billingClientPurchase.purchaseState !=
            PurchaseStateWrapper.purchased;
    final status = switch (purchase.status) {
      PurchaseStatus.purchased ||
      PurchaseStatus.restored when unpaid => PurchaseEventStatus.pending,
      PurchaseStatus.purchased => PurchaseEventStatus.purchased,
      PurchaseStatus.restored => PurchaseEventStatus.restored,
      PurchaseStatus.pending => PurchaseEventStatus.pending,
      PurchaseStatus.canceled => PurchaseEventStatus.canceled,
      PurchaseStatus.error => PurchaseEventStatus.error,
    };
    return PurchaseEvent(
      productId: purchase.productID,
      status: status,
      errorMessage: purchase.error?.message,
      complete:
          purchase.pendingCompletePurchase &&
              status != PurchaseEventStatus.pending
          ? () => completePurchase(purchase)
          : null,
    );
  }

  @override
  Future<bool> isAvailable() => _store.isAvailable();

  @override
  Future<StoreProduct?> queryProduct(String productId) async {
    final response = await _store.queryProductDetails({productId});
    for (final details in response.productDetails) {
      if (details.id != productId) continue;
      _products[productId] = details;
      return StoreProduct(id: productId, price: details.price);
    }
    return null;
  }

  @override
  Future<bool> buy(String productId) async {
    if (!_products.containsKey(productId) &&
        await queryProduct(productId) == null) {
      return false;
    }
    return _store.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: _products[productId]!),
    );
  }

  @override
  Future<void> restore() => _store.restorePurchases();
}
