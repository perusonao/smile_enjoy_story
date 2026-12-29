import 'package:shared_preferences/shared_preferences.dart';

/// 1年目のガイド（Owner決定 2026-12-17）の設定: オン/オフと、一度出した
/// 「初めての判断」の1行案内.
///
/// [PublicDemoOpeningMarker] と同じく、セーブ（[PublicDemoSaveCodec]）とは
/// 分けた画面だけの設定。ガイドの進み具合はゲームの状態から読み直すので
/// ここには持たない（だからオンに戻すと続きから案内でき、既存のセーブも
/// そのまま読める）.
///
/// 既定（Owner決定 2026-12-27）:
/// - 新しいゲームは、いつもオンで始まる（初回・最初からやり直し・次の期。
///   [startNewRun]）.
/// - 続きから遊ぶときは、プレイヤーが選んだオン/オフのまま.
///
/// 引数なしのコンストラクタは何も保存しない（テストが画面を直接組む既定。
/// [enabledByDefault] で初期値を決める）。`main.dart` だけが
/// [PublicDemoGuideStore.persistent] で SharedPreferences に保存する.
class PublicDemoGuideStore {
  PublicDemoGuideStore({this.enabledByDefault = false}) : _persistent = false;

  PublicDemoGuideStore.persistent()
    : _persistent = true,
      enabledByDefault = true;

  final bool _persistent;

  /// SharedPreferences に保存する（本番）か.
  bool get persistent => _persistent;

  /// 保存がないときのオン/オフ.
  final bool enabledByDefault;

  /// 製品版の印（遊び方の選択画面を出す）. ビルド時の定義で切り替える.
  static const bool productBuild = bool.fromEnvironment('SES_PRODUCT_BUILD');

  static const enabledKey = 'ses_public_demo_01_guide_enabled_v1';
  static const seenTipsKey = 'ses_public_demo_01_guide_seen_tips_v1';

  bool? _memoryEnabled;
  Set<String> _memorySeen = <String>{};

  static const _timeout = Duration(milliseconds: 300);

  Future<SharedPreferences?> _prefs() async {
    try {
      return await SharedPreferences.getInstance().timeout(_timeout);
    } catch (_) {
      return null;
    }
  }

  /// 今の設定を読む（読めなければ既定）.
  Future<PublicDemoGuideSettings> load() async {
    if (!_persistent) {
      return PublicDemoGuideSettings(
        enabled: _memoryEnabled ?? enabledByDefault,
        seenTips: {..._memorySeen},
      );
    }
    final prefs = await _prefs();
    if (prefs == null) {
      return PublicDemoGuideSettings(
        enabled: enabledByDefault,
        seenTips: const {},
      );
    }
    return PublicDemoGuideSettings(
      enabled: prefs.getBool(enabledKey) ?? enabledByDefault,
      seenTips: {...?prefs.getStringList(seenTipsKey)},
    );
  }

  Future<void> setEnabled(bool enabled) async {
    if (!_persistent) {
      _memoryEnabled = enabled;
      return;
    }
    final prefs = await _prefs();
    try {
      await prefs?.setBool(enabledKey, enabled).timeout(_timeout);
    } catch (_) {
      // 保存はできる範囲で（セーブと同じ扱い）.
    }
  }

  Future<void> markTipSeen(String tip) async {
    if (!_persistent) {
      _memorySeen = {..._memorySeen, tip};
      return;
    }
    final prefs = await _prefs();
    if (prefs == null) return;
    final seen = {...?prefs.getStringList(seenTipsKey), tip};
    try {
      await prefs.setStringList(seenTipsKey, seen.toList()).timeout(_timeout);
    } catch (_) {}
  }

  /// 新しいゲームを始めるとき: 初めての判断の案内を消し、ガイドを既定
  /// （本番はオン）に戻す.
  Future<void> startNewRun() async {
    if (!_persistent) {
      _memorySeen = <String>{};
      _memoryEnabled = null;
      return;
    }
    final prefs = await _prefs();
    if (prefs == null) return;
    try {
      await prefs.remove(seenTipsKey).timeout(_timeout);
      await prefs.remove(enabledKey).timeout(_timeout);
    } catch (_) {}
  }
}

class PublicDemoGuideSettings {
  const PublicDemoGuideSettings({
    required this.enabled,
    required this.seenTips,
  });

  final bool enabled;
  final Set<String> seenTips;
}
