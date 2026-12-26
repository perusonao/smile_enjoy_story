part of 'public_demo_aggregate.dart';

/// 外国籍エンジニアの仕組み（Owner依頼 2026-12-20）の集約コマンド:
/// 日本語研修・在留資格の更新・毎月の締め（研修の修了・在留期限）.
///
/// 帰国・母国転職の予兆は退職予兆の仕組み（[_afterCloseManagement]）に載せて
/// いる。数値は [PublicDemoForeign].
extension PublicDemoForeignCommands on PublicDemoAggregate {
  PublicDemoLanguageProfile? languageProfileOf(String engineerId) =>
      state.runtimeForOrNull(engineerId)?.language;

  /// 社員の性別. 創業メンバーは固定（佐藤 健＝男性、鈴木 葵＝女性）、
  /// 入社した人は応募のときの性別.
  Gender genderOfEngineer(String engineerId) =>
      switch (engineerId) {
        'eng-01' => Gender.male,
        'eng-02' => Gender.female,
        _ => null,
      } ??
      _applicantOf(engineerId)?.effectiveGender ??
      genderOfPersonName(_engineerName(engineerId));

  /// 社員の国籍（記録のない人は日本）.
  String nationalityOfEngineer(String engineerId) =>
      languageProfileOf(engineerId)?.nationality ??
      _applicantOf(engineerId)?.effectiveNationality ??
      nativeNationality;

  /// 社員の今の年齢.
  int ageOfEngineer(String engineerId) {
    final founder = PublicDemoAge.founders[engineerId];
    if (founder != null) {
      return PublicDemoAge.at(inYearOne: founder, month: state.month);
    }
    final applicant = _applicantOf(engineerId);
    return applicant == null
        ? PublicDemoAge.at(
            inYearOne: PublicDemoAge.fallback(0),
            month: state.month,
          )
        : ageOfApplicant(applicant);
  }

  /// 応募者の今の年齢.
  int ageOfApplicant(PublicDemoApplicant applicant) => applicant.ageAt(
    state.month,
    appliedMonth: management.clientBook.appliedMonthOf(applicant.id),
  );

  /// 佐倉 ひよりの今の年齢.
  int get hiyoriAge =>
      PublicDemoAge.at(inYearOne: PublicDemoAge.hiyori, month: state.month);

  /// 応募者の「年齢・性別・国籍」の一行.
  String profileLineOfApplicant(PublicDemoApplicant applicant) =>
      '${ageOfApplicant(applicant)}歳・${applicant.profileLine}';

  /// 年齢とエンジニア歴の見立て. 面接で技術を確かめた人には、伸びしろも出す
  /// （はっきり聞けていなければ「かも」、聞けていなければ出さない）.
  String careerReadingOf(PublicDemoApplicant applicant) {
    final reading = PublicDemoCareerReading.resume(
      age: ageOfApplicant(applicant),
      experienceMonths: applicant.experienceMonths,
    );
    if (!applicant.hasBeenInterviewed) return reading;
    final clarity = hiringRunFor(
      applicant.id,
    )?.clarityOf(PublicDemoHiringTopic.skill);
    if (clarity == PublicDemoHiringClarity.none) return reading;
    final runtime = _runtimeForJoined(applicant, state.runSeed);
    final speed =
        (0.70 + runtime.hidden.growthPotential * 0.15) *
        (runtime.abilities.contains(EmployeeAbility.fastLearner) ? 1.20 : 1.0);
    final growth = PublicDemoCareerReading.growth(speed);
    return '$reading・$growth'
        '${clarity == PublicDemoHiringClarity.faint ? 'かも' : ''}';
  }

  /// 社員詳細の「年齢・性別・国籍」の一行. 例：「27歳・男性・日本」.
  String profileLineOfEngineer(String engineerId) =>
      '${ageOfEngineer(engineerId)}歳・${genderOfEngineer(engineerId).label}・'
      '${nationalityOfEngineer(engineerId)}'
      '${isForeignEngineer(engineerId) ? '（日本語${PublicDemoForeign.label(japaneseLevelOf(engineerId))}）' : ''}';

  PublicDemoApplicant? _applicantOf(String id) =>
      workflow.applicants.where((a) => a.id == id).firstOrNull;

  /// 外国籍の人か（この仕組みより前に入社した人・創業メンバーは false）.
  bool isForeignEngineer(String engineerId) =>
      languageProfileOf(engineerId)?.isForeign ?? false;

  /// 日本語レベル（1〜5。記録がなければ母語のLv5）.
  int japaneseLevelOf(String engineerId) =>
      languageProfileOf(engineerId)?.japaneseLevel ?? 5;

  PublicDemoAggregate _withLanguageProfile(
    String engineerId,
    PublicDemoLanguageProfile Function(PublicDemoLanguageProfile) update, {
    PublicDemoManagementState? managed,
    PublicDemoState? base,
  }) {
    final source = base ?? state;
    final next = source.copyWith(
      engineerRuntimes: [
        for (final runtime in source.engineerRuntimes)
          if (runtime.engineerId == engineerId && runtime.language != null)
            runtime.copyWith(language: update(runtime.language!))
          else
            runtime,
      ],
    );
    return _copyWith(
      state: managed == null ? next : next.withManagement(managed),
    );
  }

  // ---- 日本語研修 ----

  int japaneseStudyCostOf(int fromLevel) =>
      _scaledCost(PublicDemoForeign.studyCostFor(fromLevel));

  int japaneseStudyMonthsOf(int fromLevel) =>
      PublicDemoForeign.studyMonthsFor(fromLevel);

  /// 日本語研修を始められない理由（始められるなら null）.
  String? japaneseStudyBlockReason(String engineerId) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    final profile = languageProfileOf(engineerId);
    if (profile == null || !profile.isForeign) return '日本語が母語の人は対象外';
    if (!_isOnRoster(engineerId)) return 'この社員はいない';
    if (management.isTransferredToSales(engineerId)) return '営業として働いている';
    if (profile.isStudying) {
      return '研修中（${publicDemoMonthLabel(profile.studyEndMonth!)}まで）';
    }
    if (profile.japaneseLevel >= PublicDemoForeign.maxLevel) {
      return '日本語はもう最高レベル（N1）';
    }
    if (state.month < PublicDemoSatisfaction.firstEffectiveMonth) {
      return '${publicDemoMonthLabel(PublicDemoSatisfaction.firstEffectiveMonth)}から決められます';
    }
    final months = japaneseStudyMonthsOf(profile.japaneseLevel);
    if (state.month + months > state.runEndMonth) {
      return '研修が終わる前に年度が終わる';
    }
    if (state.salesRemaining <= 0) return '今月の行動が残っていません';
    if (japaneseStudyCostOf(profile.japaneseLevel) > _spendableCash) {
      return publicDemoShortCashReason(
        japaneseStudyCostOf(profile.japaneseLevel),
      );
    }
    return null;
  }

  /// 日本語研修を始める（費用は今月の締めで払い、行動を1つ使う。期間が
  /// 終わる月の締めでレベルが1つ上がる）.
  PublicDemoAggregate startJapaneseStudy(String engineerId) {
    if (japaneseStudyBlockReason(engineerId) != null) return this;
    final profile = languageProfileOf(engineerId)!;
    final from = profile.japaneseLevel;
    final months = japaneseStudyMonthsOf(from);
    final cost = japaneseStudyCostOf(from);
    final m = management
        .withEventCash(state.month, cost)
        .withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.foreign,
            engineerId: engineerId,
            text:
                '${_engineerName(engineerId)}が日本語研修を始めた'
                '（${PublicDemoForeign.label(from)}→${PublicDemoForeign.label(from + 1)}'
                '・$monthsか月・${_manYen(cost)}）',
          ),
        );
    return _withLanguageProfile(
      engineerId,
      (p) => p.copyWith(
        studyTargetLevel: from + 1,
        studyEndMonth: state.month + months,
      ),
      managed: m,
      base: state.useSalesSlot(),
    );
  }

  // ---- 在留資格の更新 ----

  /// 在留期限までの月数（今月が期限の月なら0。期限が切れていれば負）.
  int? visaMonthsLeft(String engineerId) {
    final expiry = languageProfileOf(engineerId)?.visaExpiryMonth;
    return expiry == null ? null : expiry - state.month;
  }

  bool visaLapsedOf(String engineerId) =>
      languageProfileOf(engineerId)?.visaLapsed ?? false;

  int visaRenewalCostOf(String engineerId) => _scaledCost(
    visaLapsedOf(engineerId)
        ? PublicDemoForeign.visaReapplyCost
        : PublicDemoForeign.visaRenewalCost,
  );

  /// 更新の手続きが判断待ちに出る時期か（期限の2か月前から。期限が切れて
  /// 参画が止まっている人は、更新するまで出る）.
  bool visaRenewalDue(String engineerId) {
    if (!_isOnRoster(engineerId) || state.isCloseBlocked) return false;
    final profile = languageProfileOf(engineerId);
    if (profile == null || profile.visaExpiryMonth == null) return false;
    if (profile.visaLapsed) return true;
    return profile.visaExpiryMonth! - state.month <=
        PublicDemoForeign.visaWindowMonths;
  }

  /// 今月が在留期限の月で、まだ更新していない（月を進める前に必ず選ばせる）.
  bool visaRenewalForced(String engineerId) {
    if (!visaRenewalDue(engineerId)) return false;
    final profile = languageProfileOf(engineerId)!;
    return !profile.visaLapsed && profile.visaExpiryMonth! <= state.month;
  }

  /// 更新を手続きできない理由（できるなら null）.
  String? visaRenewalBlockReason(String engineerId) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (!_isOnRoster(engineerId)) return 'この社員はいない';
    final profile = languageProfileOf(engineerId);
    if (profile == null || profile.visaExpiryMonth == null) {
      return '在留資格の手続きは要らない';
    }
    if (!profile.visaLapsed &&
        profile.visaExpiryMonth! - state.month >
            PublicDemoForeign.visaWindowMonths) {
      return '期限の${PublicDemoForeign.visaWindowMonths}か月前から手続きできる';
    }
    if (state.salesRemaining <= 0) return '今月の行動が残っていません';
    if (visaRenewalCostOf(engineerId) > _spendableCash) {
      return publicDemoShortCashReason(visaRenewalCostOf(engineerId));
    }
    return null;
  }

  /// 在留資格を更新する（手続き費用は今月の締めで払い、行動を1つ使う）。
  /// 期限が切れていた人は、再申請になって費用が重い。更新すれば、また
  /// 案件に出せる.
  PublicDemoAggregate renewVisa(String engineerId) {
    if (visaRenewalBlockReason(engineerId) != null) return this;
    final profile = languageProfileOf(engineerId)!;
    final cost = visaRenewalCostOf(engineerId);
    final years = PublicDemoForeign.renewalYearsFor(
      runSeed: state.runSeed,
      month: state.month,
      engineerId: engineerId,
    );
    // 期限の月から数えて延ばす（切れていたときは今月から）.
    final base = profile.visaLapsed ? state.month : profile.visaExpiryMonth!;
    final lapsed = profile.visaLapsed;
    final m = management
        .withEventCash(state.month, cost)
        .withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.foreign,
            engineerId: engineerId,
            text: lapsed
                ? '${_engineerName(engineerId)}の在留資格を再申請した'
                      '（${_manYen(cost)}・在留$years年）。また提案できる'
                : '${_engineerName(engineerId)}の在留資格を更新した'
                      '（${_manYen(cost)}・在留$years年）',
          ),
        );
    return _withLanguageProfile(
      engineerId,
      (p) => PublicDemoLanguageProfile(
        nationality: p.nationality,
        japaneseLevel: p.japaneseLevel,
        englishLevel: p.englishLevel,
        visaExpiryMonth: base + years * 12,
        visaLapsed: false,
        studyTargetLevel: p.studyTargetLevel,
        studyEndMonth: p.studyEndMonth,
        homeReturnSignalMonth: p.homeReturnSignalMonth,
      ),
      managed: m,
      base: state.useSalesSlot(),
    );
  }

  /// 在留期限が切れて、参画が止まっている人（案件に提案できない）.
  bool visaBlocksProposal(String engineerId) => visaLapsedOf(engineerId);

  // ---- 毎月の締め ----

  /// 締めのあと（[closedMonth] を締めた直後）: 日本語研修の修了と、在留期限が
  /// 切れた人の記録（参画の終了は [_afterCloseManagement] で済んでいる）.
  PublicDemoAggregate _afterForeignClose({required int closedMonth}) {
    if (state.financialStatus.isTerminal) return this;
    var runtimes = state.engineerRuntimes;
    var events = management.events;
    var changed = false;
    for (var i = 0; i < runtimes.length; i++) {
      final runtime = runtimes[i];
      final profile = runtime.language;
      if (profile == null || !_isOnRoster(runtime.engineerId)) continue;
      var next = profile;
      final name = _engineerName(runtime.engineerId);
      // 日本語研修が終わった.
      if (profile.isStudying && profile.studyEndMonth! <= closedMonth) {
        final from = profile.japaneseLevel;
        final to = profile.studyTargetLevel!;
        next = next.copyWith(japaneseLevel: to, clearStudy: true);
        events = [
          ...events,
          PublicDemoManagementEvent(
            month: closedMonth,
            kind: PublicDemoManagementEventKind.foreign,
            engineerId: runtime.engineerId,
            text:
                '$nameの日本語研修が終わった'
                '（${PublicDemoForeign.label(from)}→${PublicDemoForeign.label(to)}）。'
                '日本語が${PublicDemoForeign.label(to)}以上の案件にも提案できる',
          ),
        ];
      }
      // 在留期限が切れた（更新していない）.
      final expiry = profile.visaExpiryMonth;
      if (expiry != null && !profile.visaLapsed && expiry <= closedMonth) {
        next = next.copyWith(visaLapsed: true);
        events = [
          ...events,
          PublicDemoManagementEvent(
            month: closedMonth,
            kind: PublicDemoManagementEventKind.foreign,
            engineerId: runtime.engineerId,
            text:
                '$nameの在留期限が切れた。参画は止まり、更新の再申請をする'
                'まで案件に提案できない（費用${_manYen(_scaledCost(PublicDemoForeign.visaReapplyCost))}・行動1）',
          ),
        ];
      }
      if (!identical(next, profile)) {
        runtimes = [
          for (final r in runtimes)
            if (r.engineerId == runtime.engineerId)
              r.copyWith(language: next)
            else
              r,
        ];
        changed = true;
      }
    }
    if (!changed) return this;
    return _copyWith(
      state: state
          .copyWith(engineerRuntimes: runtimes)
          .withManagement(management.copyWith(events: events)),
    );
  }
}
