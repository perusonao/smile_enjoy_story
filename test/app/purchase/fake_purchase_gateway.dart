import 'dart:async';

import 'package:smile_enjoy_story/app/purchase/purchase_gateway.dart';

/// 実課金しない偽のストア. テストが通知を流す.
class FakePurchaseGateway implements PurchaseGateway {
  final _controller = StreamController<List<PurchaseEvent>>.broadcast();

  bool available = true;
  StoreProduct? storeProduct = const StoreProduct(
    id: fullVersionProductId,
    price: '¥800',
  );
  bool buyStarts = true;
  Object? buyError;
  Object? restoreError;

  /// 復元を呼んだときに流れる通知.
  List<PurchaseEvent> restoreEvents = const [];
  int buyCalls = 0;
  int restoreCalls = 0;

  @override
  bool restoresSilently = false;

  void emit(PurchaseEventStatus status, {String? productId, String? error}) =>
      _controller.add([event(status, productId: productId, error: error)]);

  /// ストアに「受け取った」と返した通知.
  final completed = <PurchaseEventStatus>[];

  PurchaseEvent event(
    PurchaseEventStatus status, {
    String? productId,
    String? error,
  }) => PurchaseEvent(
    productId: productId ?? fullVersionProductId,
    status: status,
    errorMessage: error,
    complete: status == PurchaseEventStatus.pending
        ? null
        : () async => completed.add(status),
  );

  @override
  Stream<List<PurchaseEvent>> get events => _controller.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<StoreProduct?> queryProduct(String productId) async => storeProduct;

  @override
  Future<bool> buy(String productId) async {
    buyCalls++;
    if (buyError case final error?) throw error;
    return buyStarts;
  }

  @override
  Future<void> restore() async {
    restoreCalls++;
    if (restoreError case final error?) throw error;
    if (restoreEvents.isNotEmpty) _controller.add(restoreEvents);
  }
}
