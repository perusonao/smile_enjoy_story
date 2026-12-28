import 'package:flutter/foundation.dart';

import '../../../domain/generation/name_pool.dart';
import '../../../domain/models/gender.dart';

import '../../../game/public_demo/public_demo_candidate_archetype.dart';
import '../../../game/public_demo/public_demo_interview_game.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../asset_paths.dart';

/// ART-26: 割り当て表の年齢の帯. エンジニア歴（応募した時点の値で、月が
/// 進んでも変わらない）で分けるので、同じ人の顔は入社後も変わらない.
///
/// 表には年齢そのものの区切りがないため、年齢（[PublicDemoApplicant.ageAt]）
/// では分けない.
enum PublicDemoAgeBand {
  young,
  mid,
  veteran;

  /// 若手は3年未満、中堅は3年以上8年未満、ベテランは8年以上.
  static PublicDemoAgeBand ofExperienceMonths(int months) => months < 36
      ? young
      : months < 96
      ? mid
      : veteran;
}

/// 割り当て表の1枠（性別×年齢の帯）. 日本の見た目と外国籍の見た目の顔の鍵.
typedef PublicDemoFaceSlot = ({List<String> japanese, List<String> foreign});

/// ART-25: アニメ風AI生成の絵を人物の id から引く（表示専用）.
///
/// 絵の置き場所はドメインにもセーブにも持たせない。社員・候補者・客先・
/// 営業・ひよりは既に持っている id がそのまま鍵になる.
///
/// 公開版検証の指摘（小林 拓也が描いた丸顔のまま）: 求人で生成される応募者
/// （`recruitment-<月>-<媒体>-<番号>` など、名前付き12名以外）と、その人が
/// 入社した社員にも、候補者12枚のうち名前の性別に合う絵を id から決めて
/// 当てる。名前は画面が今の状態から [rememberNames] で覚える（表示専用）.
/// ART-26: 応募者（[rememberApplicants] で覚えた人）は、性別・年齢の帯・
/// 国籍に合う枠（[applicantFaces]）の24枚から決める. 営業担当はこれまでの
/// 性別ごとの6枚のまま.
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

  /// ART-26 の割り当て表（24枚）. 正本は
  /// docs/reports/SES_ART-26_Applicant_Faces_24_Plan.md.
  static const Map<Gender, Map<PublicDemoAgeBand, PublicDemoFaceSlot>>
  applicantFaces = {
    Gender.male: {
      PublicDemoAgeBand.young: (
        japanese: ['boaster', 'jobHopper', 'youngMaleJp'],
        foreign: ['youngMaleSea'],
      ),
      PublicDemoAgeBand.mid: (
        japanese: ['rateSeeker', 'infraConvert', 'freelancer'],
        foreign: ['midMaleSouthAsia'],
      ),
      PublicDemoAgeBand.veteran: (
        japanese: ['veteranLead', 'veteranMaleJp', 'veteranMaleJp2'],
        foreign: ['veteranMaleWest'],
      ),
    },
    Gender.female: {
      PublicDemoAgeBand.young: (
        japanese: ['rookie', 'certHunter', 'craftsman'],
        foreign: ['youngFemaleEastAsia'],
      ),
      PublicDemoAgeBand.mid: (
        japanese: ['fixedHours', 'returner', 'mentor', 'midFemaleJp'],
        foreign: [],
      ),
      PublicDemoAgeBand.veteran: (
        japanese: ['veteranFemaleJp', 'veteranFemaleJp2', 'veteranFemaleJp3'],
        foreign: ['veteranFemaleSea'],
      ),
    },
  };

  static final Map<String, String> _namesById = {};

  /// 応募者の年齢の帯と、外国籍か（応募者id → 値）. 表示専用.
  static final Map<String, ({PublicDemoAgeBand band, bool foreign})>
  _applicantsById = {};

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

  static const Map<String, String> _applicantAssets = {
    ...AssetPaths.candidatePortraits,
    ...AssetPaths.addedApplicantPortraits,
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

  /// 応募者（入社した人も応募者の記録が残る）の年齢の帯と国籍を覚える.
  static void rememberApplicants(Iterable<PublicDemoApplicant> applicants) {
    for (final applicant in applicants) {
      _applicantsById[applicant.id] = (
        band: PublicDemoAgeBand.ofExperienceMonths(applicant.experienceMonths),
        foreign: applicant.isForeign,
      );
    }
  }

  /// 判断シートの営業の吹き出しの顔（雇った営業担当. 表示専用）.
  static String salesVoicePersonId = _salesRepId;

  @visibleForTesting
  static void forgetNamesForTesting() {
    _namesById.clear();
    _gendersById.clear();
    _applicantsById.clear();
    _facesById.clear();
    salesVoicePersonId = _salesRepId;
  }

  /// 名前付き12名以外の人の絵. 同じ人（id）にはいつも同じ絵. 性別は
  /// [rememberGenders] で覚えた値、なければ名前から. 応募者は性別・年齢の帯の
  /// 枠から、外国籍の人は外国籍の見た目を優先し（枠にない女性の中堅は同じ枠の
  /// ほかの絵）、日本国籍の人は日本の見た目から選ぶ. 応募者でない人（営業
  /// 担当）は、性別に合うこれまでの6枚から選ぶ.
  static String generatedPortraitFor(String personId, String name) {
    final gender = _gendersById[personId] ?? genderOfPersonName(name);
    final List<String> keys;
    if (_applicantsById[personId] case final applicant?) {
      final slot = applicantFaces[gender]![applicant.band]!;
      keys = applicant.foreign && slot.foreign.isNotEmpty
          ? slot.foreign
          : slot.japanese;
    } else {
      keys = gender == Gender.female ? femaleCandidateKeys : maleCandidateKeys;
    }
    var hash = 0;
    for (final unit in personId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return _applicantAssets[keys[hash % keys.length]]!;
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
