/// Central registry of bundled UI image asset paths — the S.E.S. UI asset
/// import (characters/events/locations crops from the UI material design
/// image; see pubspec.yaml's `assets:` section and README under
/// assets/images/ for provenance). Screens should reference these
/// constants instead of writing `'assets/images/...'` string literals
/// directly, so a renamed or moved file only needs updating here.
class AssetPaths {
  const AssetPaths._();

  static const String _charactersDir = 'assets/images/characters';
  static const String _eventsDir = 'assets/images/events';
  static const String _locationsDir = 'assets/images/locations';
  static const String _navigatorDir = 'assets/images/navigator';
  static const String _portraitsDir = 'assets/images/portraits';
  static const String _scenesDir = 'assets/images/scenes';
  static const String _officeDir = 'assets/images/office';

  static const String salesMale = '$_charactersDir/sales_male.webp';
  static const String salesFemale = '$_charactersDir/sales_female.webp';
  static const String clientContactPerson =
      '$_charactersDir/client_contact_person.webp';
  static const String recruiter = '$_charactersDir/recruiter.webp';
  static const String engineerJunior = '$_charactersDir/engineer_junior.webp';
  static const String engineerMidlevel =
      '$_charactersDir/engineer_midlevel.webp';
  static const String engineerVeteran = '$_charactersDir/engineer_veteran.webp';
  static const String applicantEngineer =
      '$_charactersDir/applicant_engineer.webp';

  static const String eventCompanyManagement =
      '$_eventsDir/company_management.webp';

  /// The two-businessmen handshake photo. FIRST-FUN-QUARTER-VISUAL-POLISH:
  /// no longer referenced by any interview screen — every 上位会社面談/
  /// 客先面談 surface now shows [locationMeetingRoom]/[locationCafeMeeting]
  /// instead, so this same photo could be freed up as [eventOrderDecision]'s
  /// replacement image (a handshake reads as "a deal was made" — a natural
  /// fit for 受注成功 — and is a strictly better, and now unique, use of the
  /// asset than being the one interchangeable photo behind every interview
  /// step). Kept as its own named constant since it is still a distinct,
  /// valid piece of art in the catalogue, independent of which event(s)
  /// reference it.
  static const String eventClientInterview =
      '$_eventsDir/client_interview.webp';
  static const String eventClientContact = '$_eventsDir/client_contact.webp';
  static const String eventRecruitmentApplication =
      '$_eventsDir/recruitment_application.webp';
  static const String eventSystemIncident = '$_eventsDir/system_incident.webp';

  /// FIRST-FUN-QUARTER-VISUAL-POLISH P1-B: the original `order_decision.jpg`
  /// this constant pointed to is corrupt on disk (a truncated JPEG missing
  /// its SOF marker — confirmed with a manual marker walk and with Pillow's
  /// decoder, both of which fail to identify it as an image at all).
  /// `Image.asset` therefore never decoded it and every "受注成功" moment
  /// (`_recordEngineerOrder`/`_recordOfferCandidateOrder`/
  /// `_recordApplicantJuneOrder` in `public_demo_01_placeholder_screen.dart`)
  /// silently fell back to `GameEventModal`'s generic bell-icon
  /// `errorBuilder` — the single biggest visual gap this audit found, and
  /// invisible to `test/ui/asset_paths_test.dart`'s own smoke test, which
  /// only checks the bundled bytes are non-empty, never that they decode.
  /// Repointed to reuse [eventClientInterview]'s handshake photo (see that
  /// constant's own doc for why it was free to reuse) rather than
  /// fabricating a new placeholder image; the broken source file has been
  /// deleted from `assets/images/events/`.
  static const String eventOrderDecision = '$_eventsDir/client_interview.webp';

  /// 「入社・初参画！」のお知らせの絵.
  ///
  /// Owner指示 2026-12-19: 以前の `first_assignment.jpg` は途中で切れた壊れた
  /// JPEG で一度もデコードできず、お知らせには代わりのアイコンが出ていた.
  /// ほかの出来事の絵と同じ素材シートの切り抜き（スーツの若手エンジニアと
  /// 昼のオフィス）を組み合わせた 199×177 の WebP に差し替えた.
  /// 作り方は `tool/image_assets/make_first_assignment_event.py`.
  static const String eventFirstAssignment =
      '$_eventsDir/first_assignment.webp';

  static const String locationOfficeDay = '$_locationsDir/office_day.webp';

  /// FIRST-FUN-QUARTER-VISUAL-POLISH P1-A: 上位会社面談 (the formal
  /// negotiation with the prime/partner company one pipeline stage before
  /// the end client) — a boardroom conference table, distinct from
  /// [locationCafeMeeting]'s more relaxed client-facing setting below.
  static const String locationMeetingRoom = '$_locationsDir/meeting_room.webp';
  static const String locationOfficeNight = '$_locationsDir/office_night.webp';

  /// FIRST-FUN-QUARTER-VISUAL-POLISH P1-A: 客先面談 (the interview with the
  /// actual end client) — previously indistinguishable from 上位会社面談,
  /// which shared the exact same [eventClientInterview] handshake photo
  /// regardless of interview type. Every interview surface (the legacy
  /// `PublicDemoInterviewResultDialog` and the interactive
  /// `PublicDemoProjectInterviewDialog`) now picks between this and
  /// [locationMeetingRoom] by `PublicDemoInterviewType`, so the two events
  /// read as visually distinct at a glance.
  static const String locationCafeMeeting = '$_locationsDir/cafe_meeting.webp';

  /// HOME-COMPACT-1B.3 — a dedicated wide-aspect office banner for the
  /// compact "社員の様子" summary (`HomeOfficeStageSection`), replacing
  /// [locationOfficeDay] as that section's default background. Sourced from
  /// `SES_HOME_COMPACT_Assets_v1.zip`'s
  /// `location_office_day_home_banner_v1.png`, resized/re-encoded to match
  /// this catalogue's existing small-file convention. No text is baked into
  /// the image — every label the section shows is drawn by Flutter on top.
  static const String locationOfficeDayHomeBanner =
      '$_locationsDir/office_day_home_banner.webp';

  /// NAVIGATOR-1A — 佐倉 ひより's normal-expression portrait, cropped from
  /// the character reference for use at small circular sizes. Resolved
  /// through `HomeNavigatorIdentity.portraitAssetFor`, never referenced as
  /// a literal, and never stored in a domain model or a save file.
  static const String navigatorNormal = '$_navigatorDir/navigator_normal.webp';
  static const String navigatorCaution =
      '$_navigatorDir/navigator_caution.webp';

  /// HOME-COMPACT-1B.3 — an alternate normal-expression portrait sized and
  /// cropped specifically for HOME's compact circular avatar
  /// (`char_hiyori_home_compact_v1.png` in `SES_HOME_COMPACT_Assets_v1.zip`,
  /// resized/re-encoded to match this catalogue's existing convention).
  /// Used only for [NavigatorExpression.normal] — the distinct
  /// [navigatorCaution] artwork is untouched, so the caution/normal visual
  /// distinction the cash-advice integration relies on is preserved.
  static const String navigatorHomeCompact =
      '$_navigatorDir/navigator_home_compact.webp';

  /// ART-25 — 佐倉 ひより's 喜び / 真剣 expressions (アニメ風AI生成で確定,
  /// cropped from `hiyori-expressions`). [navigatorCaution] now holds the
  /// 困り顔 of the same sheet, and [navigatorNormal] /
  /// [navigatorHomeCompact] the new single portrait.
  static const String navigatorJoy = '$_navigatorDir/navigator_joy.webp';
  static const String navigatorSerious =
      '$_navigatorDir/navigator_serious.webp';

  /// ART-25 — named people of the Public Demo (192×192 face crops).
  /// Resolved by person id through `PublicDemoPortraits`, never stored in
  /// a domain model or a save file.
  static const String portraitSatoKen = '$_portraitsDir/sato_ken.webp';
  static const String portraitSuzukiAoi = '$_portraitsDir/suzuki_aoi.webp';
  static const String portraitHayakawaMakoto =
      '$_portraitsDir/hayakawa_makoto.webp';

  /// The 12 recruitment candidates, by `PublicDemoCandidateArchetype.key`.
  static const Map<String, String> candidatePortraits = {
    'boaster': '$_portraitsDir/candidate_boaster.webp',
    'craftsman': '$_portraitsDir/candidate_craftsman.webp',
    'certHunter': '$_portraitsDir/candidate_certHunter.webp',
    'returner': '$_portraitsDir/candidate_returner.webp',
    'rateSeeker': '$_portraitsDir/candidate_rateSeeker.webp',
    'veteranLead': '$_portraitsDir/candidate_veteranLead.webp',
    'jobHopper': '$_portraitsDir/candidate_jobHopper.webp',
    'rookie': '$_portraitsDir/candidate_rookie.webp',
    'fixedHours': '$_portraitsDir/candidate_fixedHours.webp',
    'freelancer': '$_portraitsDir/candidate_freelancer.webp',
    'infraConvert': '$_portraitsDir/candidate_infraConvert.webp',
    'mentor': '$_portraitsDir/candidate_mentor.webp',
  };

  /// ART-26: 生成応募者とその人が入社した社員だけに使う追加の12枚. 鍵は
  /// 割り当て表の鍵. ちびキャラも社員エディットの選択肢もないので、
  /// [candidatePortraits] には混ぜない.
  static const Map<String, String> addedApplicantPortraits = {
    'youngMaleJp': '$_portraitsDir/candidate_youngMaleJp.webp',
    'youngMaleSea': '$_portraitsDir/candidate_youngMaleSea.webp',
    'midMaleSouthAsia': '$_portraitsDir/candidate_midMaleSouthAsia.webp',
    'veteranMaleJp': '$_portraitsDir/candidate_veteranMaleJp.webp',
    'veteranMaleJp2': '$_portraitsDir/candidate_veteranMaleJp2.webp',
    'veteranMaleWest': '$_portraitsDir/candidate_veteranMaleWest.webp',
    'youngFemaleEastAsia': '$_portraitsDir/candidate_youngFemaleEastAsia.webp',
    'midFemaleJp': '$_portraitsDir/candidate_midFemaleJp.webp',
    'veteranFemaleJp': '$_portraitsDir/candidate_veteranFemaleJp.webp',
    'veteranFemaleJp2': '$_portraitsDir/candidate_veteranFemaleJp2.webp',
    'veteranFemaleJp3': '$_portraitsDir/candidate_veteranFemaleJp3.webp',
    'veteranFemaleSea': '$_portraitsDir/candidate_veteranFemaleSea.webp',
  };

  /// The 4 client contacts, by `PublicDemoClientPersona.clientId`.
  static const Map<String, String> clientPortraits = {
    'client-bright-solutions': '$_portraitsDir/client_window.webp',
    'client-axis-soft': '$_portraitsDir/client_sierPm.webp',
    'client-nova-infra': '$_portraitsDir/client_majorSierManager.webp',
    'client-future-web': '$_portraitsDir/client_startupCto.webp',
  };

  /// The 山場 scenes (480×320), by `PublicDemoStoryEventKind.key`. 創業メンバー
  /// の岐路 has no scene of its own (it shows 佐藤 健's face instead).
  static const Map<String, String> storyScenes = {
    'foundingLoan': '$_scenesDir/scene_foundingLoan.webp',
    'firstHire': '$_scenesDir/scene_firstHire.webp',
    'teamProject': '$_scenesDir/scene_teamProject.webp',
    'poaching': '$_scenesDir/scene_poaching.webp',
    'yearEnd': '$_scenesDir/scene_yearEnd.webp',
  };

  /// ホームのオフィスのちびキャラ（Owner決定 2026-12-17）: 机に座る2頭身の
  /// 全身（机・椅子・モニターごと切り抜いた透過の絵、高さ288px）. 顔の絵
  /// （[candidatePortraits] など）から引く. ホームのオフィスだけで使い、
  /// 社員カード・ミッション・履歴書などの小さい表示は顔の絵のまま.
  static const String officeChibiSatoKen = '$_officeDir/chibi_sato_ken.webp';
  static const String officeChibiSuzukiAoi =
      '$_officeDir/chibi_suzuki_aoi.webp';
  static const String officeChibiHiyori = '$_officeDir/chibi_hiyori.webp';

  /// 営業担当（早川 誠）. 素材の絵がないため、佐藤 健の絵の髪を茶色、
  /// シャツを紺の上着に塗り替え、モニターを売上のグラフにした（同じ画風で補う）.
  static const String officeChibiHayakawaMakoto =
      '$_officeDir/chibi_hayakawa_makoto.webp';

  /// 候補者12型のちびキャラ（[candidatePortraits] と同じ鍵）.
  static const Map<String, String> officeChibiCandidates = {
    'boaster': '$_officeDir/chibi_boaster.webp',
    'craftsman': '$_officeDir/chibi_craftsman.webp',
    'certHunter': '$_officeDir/chibi_certHunter.webp',
    'returner': '$_officeDir/chibi_returner.webp',
    'rateSeeker': '$_officeDir/chibi_rateSeeker.webp',
    'veteranLead': '$_officeDir/chibi_veteranLead.webp',
    'jobHopper': '$_officeDir/chibi_jobHopper.webp',
    'rookie': '$_officeDir/chibi_rookie.webp',
    'fixedHours': '$_officeDir/chibi_fixedHours.webp',
    'freelancer': '$_officeDir/chibi_freelancer.webp',
    'infraConvert': '$_officeDir/chibi_infraConvert.webp',
    'mentor': '$_officeDir/chibi_mentor.webp',
  };

  /// 顔の絵 → ちびキャラ. 同じ人はいつも同じ組み合わせになる.
  static final Map<String, String> officeChibiByPortrait = {
    portraitSatoKen: officeChibiSatoKen,
    portraitSuzukiAoi: officeChibiSuzukiAoi,
    portraitHayakawaMakoto: officeChibiHayakawaMakoto,
    navigatorNormal: officeChibiHiyori,
    for (final entry in candidatePortraits.entries)
      entry.value: officeChibiCandidates[entry.key]!,
  };

  static final List<String> all = [
    salesMale,
    salesFemale,
    clientContactPerson,
    recruiter,
    engineerJunior,
    engineerMidlevel,
    engineerVeteran,
    applicantEngineer,
    eventCompanyManagement,
    eventClientInterview,
    eventClientContact,
    eventRecruitmentApplication,
    eventSystemIncident,
    eventOrderDecision,
    eventFirstAssignment,
    locationOfficeDay,
    locationOfficeDayHomeBanner,
    locationMeetingRoom,
    locationOfficeNight,
    locationCafeMeeting,
    navigatorNormal,
    navigatorHomeCompact,
    navigatorCaution,
    navigatorJoy,
    navigatorSerious,
    portraitSatoKen,
    portraitSuzukiAoi,
    portraitHayakawaMakoto,
    ...candidatePortraits.values,
    ...addedApplicantPortraits.values,
    ...clientPortraits.values,
    ...storyScenes.values,
    officeChibiSatoKen,
    officeChibiSuzukiAoi,
    officeChibiHiyori,
    officeChibiHayakawaMakoto,
    ...officeChibiCandidates.values,
  ];
}
