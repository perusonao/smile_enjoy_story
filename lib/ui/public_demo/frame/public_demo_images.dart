import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../asset_paths.dart';

/// 画像の描画を速くする（Owner指摘 2026-12-19）: 公開版でよく出る絵
/// （社員・候補者・ひよりの顔、ホームのオフィスのちびキャラ）を、決まった
/// 少数の大きさで読み込む.
///
/// 以前は表示の大きさ×画面の倍率ちょうどで読み込んでいたため、同じ顔でも
/// 22・30・36・40・50… と表示の大きさの数だけ別々に読み込み（取得と
/// デコード）が起き、タブを開くたびに顔が遅れて出ていた. ここでは読み込む
/// 大きさを段に切り上げ、同じ絵はどの画面でも同じ読み込み結果を使う.
/// 段は「表示の約2倍以内」で、描くときに縮める（絵の見た目は変えない）.
/// 元の絵より大きい段は元の大きさで読み込む（拡大はしない）.
abstract final class PublicDemoImages {
  /// 顔の絵（192×192、ひよりは256×256）を読み込む幅の段（物理ピクセル）.
  /// これを超える表示は元の大きさで読み込む.
  static const List<int> faceSteps = [96, 192];

  /// ちびキャラ（高さ288px）を読み込む高さの段（物理ピクセル）.
  static const List<int> chibiSteps = [144];

  /// [physical] を [steps] の段に切り上げる. 最後の段を超えたら null
  /// （元の大きさで読み込む）.
  @visibleForTesting
  static int? stepFor(double physical, List<int> steps) {
    for (final step in steps) {
      if (physical <= step) return step;
    }
    return null;
  }

  /// 顔の絵を [size]（論理ピクセルの幅）で描くときの読み込み.
  static ImageProvider face(
    String asset, {
    required double size,
    required double devicePixelRatio,
  }) => _resized(asset, width: stepFor(size * devicePixelRatio, faceSteps));

  /// ちびキャラを高さ [height]（論理ピクセル）で描くときの読み込み.
  static ImageProvider chibi(
    String asset, {
    required double height,
    required double devicePixelRatio,
  }) => _resized(asset, height: stepFor(height * devicePixelRatio, chibiSteps));

  static ImageProvider _resized(String asset, {int? width, int? height}) =>
      ResizeImage.resizeIfNeeded(width, height, AssetImage(asset));

  /// 先読みする顔の絵: ひよりの表情、創業メンバーと営業担当、候補者12型.
  static List<String> get warmUpFaces => [
    AssetPaths.navigatorHomeCompact,
    AssetPaths.navigatorNormal,
    AssetPaths.navigatorJoy,
    AssetPaths.navigatorCaution,
    AssetPaths.navigatorSerious,
    AssetPaths.portraitSatoKen,
    AssetPaths.portraitSuzukiAoi,
    AssetPaths.portraitHayakawaMakoto,
    ...AssetPaths.candidatePortraits.values,
    ...AssetPaths.addedApplicantPortraits.values,
  ];

  /// 先読みするちびキャラ（オフィスに座る全員分）.
  static List<String> get warmUpChibis => [
    AssetPaths.officeChibiSatoKen,
    AssetPaths.officeChibiSuzukiAoi,
    AssetPaths.officeChibiHiyori,
    AssetPaths.officeChibiHayakawaMakoto,
    ...AssetPaths.officeChibiCandidates.values,
  ];

  /// 先読みする読み込み（[face] / [chibi] が返しうるものすべて）. 画面の
  /// 倍率によらず同じ組み合わせなので、どの画面の顔もここで読んだものを使う.
  static List<ImageProvider> warmUpProviders() => [
    for (final asset in warmUpFaces) ...[
      for (final step in faceSteps) ResizeImage(AssetImage(asset), width: step),
      AssetImage(asset),
    ],
    for (final asset in warmUpChibis) ...[
      for (final step in chibiSteps)
        ResizeImage(AssetImage(asset), height: step),
      AssetImage(asset),
    ],
  ];
}

/// 公開版の画面の最初の描画のあとで、よく出る絵を1枚ずつ先読みしておく
/// （読み込んだ絵は画像キャッシュに残り、どの画面でもすぐ描ける）.
///
/// 最初の画面の描画を遅らせないよう、最初のフレームのあとに順番に読む.
/// 読み込みに失敗しても何もしない（各画面の絵の代わりの表示に任せる）.
class PublicDemoImageWarmUp extends StatefulWidget {
  const PublicDemoImageWarmUp({super.key, required this.child});

  final Widget child;

  @override
  State<PublicDemoImageWarmUp> createState() => _PublicDemoImageWarmUpState();
}

class _PublicDemoImageWarmUpState extends State<PublicDemoImageWarmUp> {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_warmUp()));
  }

  Future<void> _warmUp() async {
    for (final provider in PublicDemoImages.warmUpProviders()) {
      if (!mounted) return;
      try {
        await precacheImage(
          provider,
          context,
          onError: (exception, stackTrace) {},
        );
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
