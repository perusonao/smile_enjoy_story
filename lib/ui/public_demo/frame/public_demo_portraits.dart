import 'package:flutter/foundation.dart';

import '../../../domain/generation/name_pool.dart';
import '../../../domain/models/gender.dart';

import '../../../game/public_demo/public_demo_candidate_archetype.dart';
import '../../../game/public_demo/public_demo_interview_game.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../asset_paths.dart';

/// ART-25: アニメ風AI生成の絵を人物の id から引く（表示専用）.
///
/// 絵の置き場所はドメインにもセーブにも持たせない。社員・候補者・客先・
/// 営業・ひよりは既に持っている id がそのまま鍵になる.
///
/// 公開版検証の指摘（小林 拓也が描いた丸顔のまま）: 求人で生成される応募者
/// （`recruitment-<月>-<媒体>-<番号>` など、名前付き12名以外）と、その人が
/// 入社した社員にも、候補者12枚のうち名前の性別に合う絵を id から決めて
/// 当てる。名前は画面が今の状態から [rememberNames] で覚える（表示専用）.
/// 名前が分からない人だけ null を返し、顔の仮絵（[PublicDemoFace] の描画）に
/// 戻る.
abstract final class PublicDemoPortraits {
  static const String _salesRepId = 'sales-rep';

  /// 候補者12枚のうち、男性の顔と女性の顔（[AssetPaths.candidatePortraits]
  /// の鍵）. 生成された応募者には、名前の性別に合う側から選ぶ.
  static const List<String> maleCandidateKeys = [
    'boaster',
    'rateSeeker',
    'veteranLead',
    'jobHopper',
    'freelancer',
    'infraConvert',
  ];
  static const List<String> femaleCandidateKeys = [
    'craftsman',
    'certHunter',
    'returner',
    'rookie',
    'fixedHours',
    'mentor',
  ];

  static final Map<String, String> _namesById = {};

  /// 性別（社員・応募者id → 性別）. 表示専用.
  static final Map<String, Gender> _gendersById = {};

  /// 社員エディット（2026-12-18）: 自分で選んだ顔（社員id → 顔の鍵）. 表示専用.
  static final Map<String, String> _facesById = {};

  /// 顔の鍵 → 絵（[PublicDemoFaceChoice.keys] と同じ鍵）.
  static final Map<String, String> faceAssets = {
    'satoKen': AssetPaths.portraitSatoKen,
    'suzukiAoi': AssetPaths.portraitSuzukiAoi,
    'hayakawaMakoto': AssetPaths.portraitHayakawaMakoto,
    ...AssetPaths.candidatePortraits,
  };

  /// 選んだ顔を今の状態から覚え直す（セーブには持たない）.
  static void rememberFaces(Map<String, String> facesById) {
    _facesById
      ..clear()
      ..addAll(facesById);
  }

  /// 絵を名前から決める人（生成された応募者・その人が入社した社員）の
  /// 名前を覚える. 画面を描くたびに今の状態から呼ぶ. セーブには持たない.
  static void rememberNames(Map<String, String> namesById) =>
      _namesById.addAll(namesById);

  /// 性別を覚える. 名前を変えても絵の性別が変わらないようにする.
  static void rememberGenders(Map<String, Gender> gendersById) =>
      _gendersById.addAll(gendersById);

  /// 判断シートの営業の吹き出しの顔（雇った営業担当. 表示専用）.
  static String salesVoicePersonId = _salesRepId;

  @visibleForTesting
  static void forgetNamesForTesting() {
    _namesById.clear();
    _gendersById.clear();
    _facesById.clear();
    salesVoicePersonId = _salesRepId;
  }

  /// 名前付き12名以外の人の絵. 性別に合う側から選び、同じ人（id）には
  /// いつも同じ絵. 性別は [rememberGenders] で覚えた値、なければ名前から.
  static String generatedPortraitFor(String personId, String name) {
    final gender = _gendersById[personId] ?? genderOfPersonName(name);
    final keys = gender == Gender.female
        ? femaleCandidateKeys
        : maleCandidateKeys;
    var hash = 0;
    for (final unit in personId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return AssetPaths.candidatePortraits[keys[hash % keys.length]]!;
  }

  static String? forPersonId(String personId) {
    if (_facesById[personId] case final key?) {
      if (faceAssets[key] case final asset?) return asset;
    }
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
    // 名前つき候補者は専用の絵. 生成した名前つき枠（`gen-`）には専用の絵が
    // ないので、下の名前・性別から決める.
    if (personId.startsWith(PublicDemoCandidateArchetype.idPrefix)) {
      if (AssetPaths.candidatePortraits[personId.substring(
            PublicDemoCandidateArchetype.idPrefix.length,
          )]
          case final portrait?) {
        return portrait;
      }
    }
    if (AssetPaths.clientPortraits[personId] case final client?) {
      return client;
    }
    // 客先リーダー（客先面談の面接官）: 仮の描き顔ではなく、客先の PM の絵.
    if (personId == PublicDemoInterviewPlan.clientInterviewerId) {
      return AssetPaths.clientPortraits['client-axis-soft'];
    }
    if (_namesById[personId] case final name?) {
      return generatedPortraitFor(personId, name);
    }
    return null;
  }

  /// ホームのオフィスに座らせるちびキャラ（Owner決定 2026-12-17）. 顔の絵と
  /// 同じ人の組み合わせ（[forPersonId] の絵から引く）. 絵がない人は null.
  static String? officeChibiFor(String personId) =>
      switch (forPersonId(personId)) {
        final String portrait => AssetPaths.officeChibiByPortrait[portrait],
        null => null,
      };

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
