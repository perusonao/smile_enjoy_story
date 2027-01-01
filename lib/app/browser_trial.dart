import 'package:flutter/foundation.dart' show kIsWeb;

import '../game/persistence/public_demo_guide_store.dart';

/// ブラウザ体験版の表示と、アプリ版への導線の設定.
///
/// 1年制限の切り替えはここではなく `PublicDemoPlayMode.trialUnlimitedYears`
/// （一覧は `docs/TRIAL_BUILD_SWITCHES.md`）.
class BrowserTrial {
  const BrowserTrial._();

  /// テスト用の上書き（null ならビルドの種類で決める）.
  static bool? isBrowserTrialForTesting;

  /// ブラウザで動く体験版か. アプリ（iOS／Android）と製品版ビルド
  /// （`SES_PRODUCT_BUILD`）では false で、バッジも導線も出さない.
  static bool get isBrowserTrial =>
      isBrowserTrialForTesting ??
      (kIsWeb && !PublicDemoGuideStore.productBuild);

  /// アプリ版の配信ページ. 公開 URL がまだ決まっていないので既定は空.
  /// 決まったら `--dart-define=SES_APP_STORE_URL=https://...` を公開ビルドに
  /// 足す（コードの変更は不要）.
  static const String _appStoreUrl = String.fromEnvironment(
    'SES_APP_STORE_URL',
  );

  /// テスト用の上書き（null なら `SES_APP_STORE_URL` を使う）.
  static String? appStoreUrlForTesting;

  /// 開ける配信ページ. 未設定や https 以外は null（画面は「準備中」）.
  static Uri? get appStoreUri {
    final uri = Uri.tryParse(appStoreUrlForTesting ?? _appStoreUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri;
  }
}
