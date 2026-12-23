part of 'public_demo_aggregate.dart';

/// 節目演出（Owner決定 2026-12-20）の操作.
///
/// 締めの終わりに [_withMilestonesAfterClose] が、新しく達成した節目の演出を
/// 「見せていない演出」に足す。画面が出し終えたら [acknowledgeScene]。
/// ゲームの数字（お金・満足度）は動かさない.
extension PublicDemoMilestoneCommands on PublicDemoAggregate {
  PublicDemoMilestones get milestones => management.journey.milestones;

  /// 今出す演出（なければ null）.
  PublicDemoScene? get pendingScene => milestones.nextScene;

  /// 演出を見せ終えた（次の演出があれば、次が先頭になる）.
  PublicDemoAggregate acknowledgeScene() {
    if (pendingScene == null) return this;
    final m = management;
    return _copyWith(
      state: state.withManagement(
        m.copyWith(
          journey: m.journey.copyWith(
            milestones: milestones.withoutFirstScene(),
          ),
        ),
      ),
    );
  }

  /// 通算の人月.
  int get personMonths => milestones.personMonths;

  /// 緊急融資を受けたあと、まだ見せていない企業価値の演出を、融資後の盤面の
  /// 企業価値にそろえる（2026-12-23）. 締めの時点（融資の判断待ち）の企業価値には
  /// 資金ショート歴の減点が入っておらず、融資のあとで数字が食い違った。節目に
  /// 届かなくなったら取り下げ（あとで届けばまた出る）、忘年会の数字は今の値にする.
  PublicDemoAggregate _withValueScenesRefreshed() {
    final before = milestones;
    if (before.pending.isEmpty) return this;
    final value = enterpriseValue.value;
    final reached = {...before.reached};
    var changed = false;
    final pending = <PublicDemoScene>[];
    for (final scene in before.pending) {
      if (scene.kind == PublicDemoMilestoneKind.valueReached &&
          value < scene.figure) {
        reached.remove(scene.key);
        changed = true;
      } else if (scene.kind == PublicDemoMilestoneKind.yearEndParty &&
          scene.figure != value) {
        pending.add(
          PublicDemoScene(
            kind: scene.kind,
            month: scene.month,
            figure: value,
            lines: scene.lines,
          ),
        );
        changed = true;
      } else {
        pending.add(scene);
      }
    }
    if (!changed) return this;
    final m = management;
    return _copyWith(
      state: state.withManagement(
        m.copyWith(
          journey: m.journey.copyWith(
            milestones: before.copyWith(reached: reached, pending: pending),
          ),
        ),
      ),
    );
  }

  /// 締めの最後に、節目の演出を足す。[before] は締める前の盤面（締めた月・
  /// 参画していた人数を読む）。締めの途中で止まった・終わった・満足度が動き
  /// 出す前の月は、足さない（今までどおり）.
  PublicDemoAggregate _withMilestonesIfClosed({
    required PublicDemoAggregate before,
  }) {
    final month = before.state.month;
    if (identical(this, before) ||
        month < PublicDemoSatisfaction.firstEffectiveMonth ||
        state.financialStatus.isTerminal) {
      return this;
    }
    return _withMilestonesAfterClose(
      this,
      month: month,
      yearEnd: month >= before.state.runEndMonth,
      billed: before.workflow.assignedEngineerIds(month: month).length,
    );
  }

  /// 締めた直後の [built]（来月の盤面）に、節目の演出を足す. [billed] は
  /// 締めた月に参画していた人数.
  PublicDemoAggregate _withMilestonesAfterClose(
    PublicDemoAggregate built, {
    required int month,
    required bool yearEnd,
    required int billed,
  }) {
    final m = built.management;
    final before = m.journey.milestones;
    final personMonths = before.personMonths + billed;
    final scenes = <PublicDemoScene>[];
    if (before.personMonths < 100 && personMonths >= 100) {
      scenes.add(
        PublicDemoScene(
          kind: PublicDemoMilestoneKind.personMonths100,
          month: month,
          figure: 100,
        ),
      );
    }
    if (PublicDemoCalendar.yearOf(month) == 1 &&
        PublicDemoCalendar.monthOfYear(month) == 15) {
      scenes.add(
        PublicDemoScene(
          kind: PublicDemoMilestoneKind.firstAnniversary,
          month: month,
          figure: 1,
        ),
      );
    }
    if (built.workflow.engineers.length >= 10) {
      scenes.add(
        PublicDemoScene(
          kind: PublicDemoMilestoneKind.staff10,
          month: month,
          figure: 10,
        ),
      );
    }
    if (!built.state.financialStatus.isTerminal) {
      final step = before.valueStepFor(built.enterpriseValue.value);
      if (step != null) {
        scenes.add(
          PublicDemoScene(
            kind: PublicDemoMilestoneKind.valueReached,
            month: month,
            figure: step,
          ),
        );
      }
    }
    if (!yearEnd &&
        PublicDemoCalendar.monthOfYear(month) == 12 &&
        built.workflow.engineers.isNotEmpty) {
      final satisfaction = built.satisfactionByEngineerId;
      final assignedNext = built.workflow.assignedEngineerIds(month: month + 1);
      scenes.add(
        PublicDemoScene(
          kind: PublicDemoMilestoneKind.yearEndParty,
          month: month,
          figure: built.enterpriseValue.value,
          lines: [
            for (final e in built.workflow.engineers)
              if (!m.isTransferredToSales(e.id))
                (
                  engineerId: e.id,
                  text: PublicDemoPartyTalk.lineFor(
                    runSeed: runSeed,
                    month: month,
                    engineerId: e.id,
                    satisfaction: satisfaction[e.id] ?? 50,
                    warned: m.isWarned(e.id),
                    waiting: !assignedNext.contains(e.id),
                    highAmbition:
                        built.traitsOf(e.id).bandOf(PublicDemoTrait.ambition) ==
                        PublicDemoTraitBand.high,
                  ),
                ),
          ],
        ),
      );
    }
    // 社員旅行（2026-12-20）: 行った月の締めに、行った人の本音と私生活の話.
    final tripEvent = m.randomEventFor(month);
    final tripDestination = PublicDemoCompanyTrip.choiceIn(m, month);
    if (!yearEnd &&
        tripEvent != null &&
        tripDestination != null &&
        tripEvent.attendeeIds.isNotEmpty) {
      final satisfaction = built.satisfactionByEngineerId;
      final going = [
        for (final id in tripEvent.attendeeIds)
          if (built.workflow.engineers.any((e) => e.id == id)) id,
      ];
      if (going.isNotEmpty) {
        scenes.add(
          PublicDemoScene(
            kind: PublicDemoMilestoneKind.companyTrip,
            month: month,
            figure: going.length,
            lines: [
              for (final id in going)
                (
                  engineerId: id,
                  text: PublicDemoTripTalk.lineFor(
                    runSeed: runSeed,
                    month: month,
                    engineerId: id,
                    satisfaction: satisfaction[id] ?? 50,
                    warned: m.isWarned(id),
                    highAmbition:
                        built.traitsOf(id).bandOf(PublicDemoTrait.ambition) ==
                        PublicDemoTraitBand.high,
                    destination: tripDestination,
                  ),
                ),
            ],
          ),
        );
      }
    }
    var next = before.copyWith(personMonths: personMonths).withScenes(scenes);
    if (personMonths == before.personMonths &&
        identical(next.pending, before.pending) &&
        next.reached == before.reached) {
      return built;
    }
    var managed = m.copyWith(journey: m.journey.copyWith(milestones: next));
    final added = next.pending.length - before.pending.length;
    if (added > 0) {
      for (final s in next.pending.skip(before.pending.length)) {
        managed = managed.withEvent(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.journey,
            text: '節目：${s.kind.title}',
          ),
        );
      }
    }
    return built._copyWith(state: built.state.withManagement(managed));
  }
}
