import '../../../game/public_demo/public_demo_candidate_archetype.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../asset_paths.dart';

/// ART-25: アニメ風AI生成の絵を人物の id から引く（表示専用）.
///
/// 絵の置き場所はドメインにもセーブにも持たせない。社員・候補者・客先・
/// 営業・ひよりは既に持っている id がそのまま鍵になる。絵がない人（候補者
/// 生成で作られる応募者など）は null を返し、顔の仮絵（[PublicDemoFace] の
/// 描画）に戻る.
abstract final class PublicDemoPortraits {
  static const String _salesRepId = 'sales-rep';

  static String? forPersonId(String personId) {
    switch (personId) {
      case 'eng-01':
        return AssetPaths.portraitSatoKen;
      case 'eng-02':
        return AssetPaths.portraitSuzukiAoi;
      case _salesRepId:
        return AssetPaths.portraitHayakawaMakoto;
      case 'hiyori':
        return AssetPaths.navigatorNormal;
    }
    if (personId.startsWith(PublicDemoCandidateArchetype.idPrefix)) {
      return AssetPaths.candidatePortraits[personId.substring(
        PublicDemoCandidateArchetype.idPrefix.length,
      )];
    }
    return AssetPaths.clientPortraits[personId];
  }

  /// 山場の場面の絵。創業メンバーの岐路は場面ではなく佐藤 健の顔.
  static String? sceneFor(PublicDemoStoryEventKind kind) =>
      AssetPaths.storyScenes[kind.key] ??
      (kind == PublicDemoStoryEventKind.founderBranch
          ? AssetPaths.portraitSatoKen
          : null);

  /// 判断シートの横長の帯に使う場面. 場面の絵がない山場（佐藤健の独立）は
  /// 顔の絵を横長に切ると目元だけになるため、帯を出さない.
  static String? bannerFor(PublicDemoStoryEventKind kind) =>
      AssetPaths.storyScenes[kind.key];
}
