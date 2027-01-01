/// ストア（App Store / Google Play）との境界. 画面と判定は
/// [FullVersionController] がこの型だけを見るので、テストは偽物で差し替える.
library;

/// 製品版（買い切り・非消耗型）の製品ID.
///
/// **仮のID**: App Store Connect / Google Play Console にはまだ登録して
/// いない. 登録するIDをこれに合わせるか、別のIDにする場合は
/// `--dart-define=SES_FULL_VERSION_PRODUCT_ID=...` かこの既定値を変える.
/// 価格（800円）はストア側で設定し、画面にはストアが返す価格を出す.
const String fullVersionProductId = String.fromEnvironment(
  'SES_FULL_VERSION_PRODUCT_ID',
  defaultValue: 'com.perusonao.sesstory.full_version',
);

enum PurchaseEventStatus { pending, purchased, restored, canceled, error }

class PurchaseEvent {
  const PurchaseEvent({
    required this.productId,
    required this.status,
    this.errorMessage,
    this.complete,
  });

  /// 失敗・キャンセルの通知では空のことがある（Android）.
  final String productId;
  final PurchaseEventStatus status;
  final String? errorMessage;

  /// ストアに「受け取った」と返す処理. 不要なら null.
  final Future<void> Function()? complete;
}

class StoreProduct {
  const StoreProduct({required this.id, required this.price});

  final String id;

  /// ストアが返す表示用の価格（例: ¥800）.
  final String price;
}

abstract class PurchaseGateway {
  /// 購入の通知. 購入・復元・キャンセル・失敗がここに流れる.
  Stream<List<PurchaseEvent>> get events;

  /// 起動のたびに、黙って購入済みを読み直してよいか. Android は保留の
  /// 支払いがアプリの外で終わったときに、読み直さないと受け取れない.
  bool get restoresSilently;

  Future<bool> isAvailable();

  /// 商品が見つからなければ null.
  Future<StoreProduct?> queryProduct(String productId);

  /// 購入画面を出す. false はストアが開けなかった.
  Future<bool> buy(String productId);

  Future<void> restore();
}
