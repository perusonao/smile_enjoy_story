import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'purchase_gateway.dart';

enum FullVersionActivity { idle, purchasing, restoring }

/// 製品版（買い切り）の購入状態.
///
/// 購入済みかは端末の SharedPreferences に残す（ゲームのセーブとは別の鍵.
/// 「新しく始める」「セーブを削除」では消えない）. オフラインでも起動できる
/// ように、残した記録をそのまま信じる. サーバーでのレシート検証はしない.
class FullVersionController extends ChangeNotifier {
  FullVersionController(
    this._gateway, {
    this.productId = fullVersionProductId,
    this.restoreGrace = const Duration(seconds: 2),
  });

  static const ownedKey = 'ses_full_version_owned_v1';

  final PurchaseGateway _gateway;
  final String productId;

  /// 復元を呼んだあと、結果の通知が届くまで待つ時間.
  final Duration restoreGrace;

  StreamSubscription<List<PurchaseEvent>>? _subscription;
  Future<void>? _ready;
  bool _disposed = false;

  bool _owned = false;
  bool get isOwned => _owned;

  FullVersionActivity _activity = FullVersionActivity.idle;
  FullVersionActivity get activity => _activity;

  /// 画面に出す直近の知らせ（キャンセル・失敗・保留など）.
  String? _message;
  String? get message => _message;

  /// ストアから読めた商品. 読めていなければ null.
  StoreProduct? _product;
  StoreProduct? get product => _product;

  bool _loadingProduct = false;
  bool get isLoadingProduct => _loadingProduct;

  /// 起動時に1回呼ぶ. 返る Future は、端末の記録を読み終えたら完了する.
  Future<void> start() => _ready ??= _start();

  Future<void> _start() async {
    try {
      // 起動直後の通知（前回終えられなかった購入）を取りこぼさないように、
      // 記録を読むより先に受け取り始める.
      _subscription = _gateway.events.listen(
        (events) => unawaited(_handle(events)),
        onError: (Object _) => _finish('ストアとの通信でエラーが起きました。'),
      );
    } catch (_) {
      // ストアが使えない端末. 記録の読み込みだけ続ける.
    }
    try {
      final preferences = await SharedPreferences.getInstance();
      if (preferences.getBool(ownedKey) ?? false) _owned = true;
    } catch (_) {
      // 読めないときは未購入扱い（復元で取り戻せる）.
    }
    _notify();
    if (!_owned && _gateway.restoresSilently) unawaited(_restoreSilently());
  }

  Future<void> _restoreSilently() async {
    try {
      await _gateway.restore();
    } catch (_) {}
  }

  Future<void> loadProduct() async {
    if (_product != null || _loadingProduct) return;
    _loadingProduct = true;
    _message = null;
    _notify();
    try {
      if (await _gateway.isAvailable()) {
        _product = await _gateway.queryProduct(productId);
      }
    } catch (_) {
      _product = null;
    }
    _loadingProduct = false;
    if (_product == null && !_owned) {
      _message = 'ストアから商品の情報を取得できませんでした。通信状況を確かめて、もう一度お試しください。';
    }
    _notify();
  }

  Future<void> buy() async {
    if (_owned || _activity != FullVersionActivity.idle) return;
    _activity = FullVersionActivity.purchasing;
    _message = null;
    _notify();
    var started = false;
    try {
      started = await _gateway.buy(productId);
    } catch (_) {
      started = false;
    }
    if (started || _owned) return;
    // 開けない理由が「購入済み」のことがあるので、復元を試してから知らせる.
    await _restore(failureMessage: '購入を始められませんでした。時間をおいてもう一度お試しください。');
  }

  Future<void> restore() async {
    // 購入の通知が返らないときの逃げ道として、購入中でも復元は押せる.
    if (_owned || _activity == FullVersionActivity.restoring) return;
    await _restore(failureMessage: '復元できる購入が見つかりませんでした。');
  }

  Future<void> _restore({required String failureMessage}) async {
    _activity = FullVersionActivity.restoring;
    _message = null;
    _notify();
    try {
      await _gateway.restore();
      await Future<void>.delayed(restoreGrace);
    } catch (_) {
      failureMessage = '復元できませんでした。通信状況とストアのアカウントを確かめてください。';
    }
    if (!_owned && _activity == FullVersionActivity.restoring) {
      // 通知のほうで理由（保留など）が出ていれば、それを残す.
      _finish(_message ?? failureMessage);
    }
  }

  Future<void> _handle(List<PurchaseEvent> events) async {
    for (final event in events) {
      final ours = event.productId == productId;
      // 失敗・キャンセルは製品IDが空で届くことがある.
      if (!ours && event.productId.isNotEmpty) continue;
      switch (event.status) {
        case PurchaseEventStatus.purchased:
        case PurchaseEventStatus.restored:
          if (!ours) continue;
          await _grant();
        case PurchaseEventStatus.pending:
          _finish('お支払いの承認待ちです。完了すると自動で解放されます。');
        case PurchaseEventStatus.canceled:
          _finish('購入をキャンセルしました。料金はかかっていません。');
        case PurchaseEventStatus.error:
          // 「すでに持っている」は失敗ではないので、復元して解放する.
          if (event.errorMessage?.contains('itemAlreadyOwned') ?? false) {
            unawaited(_restore(failureMessage: '購入済みのようです。「購入を復元」をお試しください。'));
          } else {
            _finish('購入できませんでした。時間をおいてもう一度お試しください。');
          }
      }
      // 解放を記録したあとで、受け取りをストアに返す.
      try {
        await event.complete?.call();
      } catch (_) {
        // 返せなかった購入は次の起動でもう一度届く.
      }
    }
  }

  Future<void> _grant() async {
    _owned = true;
    _finish(null);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(ownedKey, true);
    } catch (_) {
      // 残せなくても今回は遊べる. 次回は復元で戻る.
    }
  }

  void _finish(String? message) {
    _activity = FullVersionActivity.idle;
    _message = message;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
