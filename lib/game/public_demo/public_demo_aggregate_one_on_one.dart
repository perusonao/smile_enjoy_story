part of 'public_demo_aggregate.dart';

/// 1on1ミニゲーム（Owner決定 2026-12-19）の集約コマンド.
///
/// - 行動1は従来どおり。最初の聞き方を選んだ時点で行動を1つ使い、2問目
///   以降は使わない（画面を開いただけでは使わない）。1人につき月1回.
/// - セーブに残すのは聞き方の記録と、そのときの月末の満足度の増減
///   （[PublicDemoManagementState.oneOnOneGames]）だけ。手応え・表情・
///   分かったことは [PublicDemoOneOnOneGame.play] が (社員の性格・満足度・
///   参画先の状況, 聞き方) から毎回同じ結果として決める.
/// - 答えるたびにパラメータの「分かったこと」へ渡す。途中でやめても、
///   そこまでの結果が月末の満足度に入る（続きは今月中ならいつでも）.
/// - 相談イベント・引き抜きなどの特別な1on1は、このミニゲームを通らない.
/// - [holdOneOnOne]（固定の増分）は、前のセーブの読み込みと戦略ボット
///   （経済の1000シード検証）のために残してある.
extension PublicDemoOneOnOneCommands on PublicDemoAggregate {
  /// 今月の [engineerId] の聞き方と増減の記録（なければ null）.
  PublicDemoOneOnOneRecord? oneOnOneRecordOf(String engineerId) =>
      management.oneOnOneGameOf(engineerId, state.month);

  bool oneOnOneStarted(String engineerId) =>
      oneOnOneRecordOf(engineerId) != null;

  /// 1on1を始めたが、3問が終わっていない（続きから再開できる）.
  bool oneOnOnePending(String engineerId) {
    final record = oneOnOneRecordOf(engineerId);
    return record != null &&
        !record.ended &&
        record.choices.length < PublicDemoOneOnOneRun.questionCount &&
        !state.isCloseBlocked;
  }

  bool oneOnOneComplete(String engineerId) {
    final record = oneOnOneRecordOf(engineerId);
    return record != null &&
        (record.ended ||
            record.choices.length >= PublicDemoOneOnOneRun.questionCount);
  }

  /// 画面を開ける: これから始められる（行動が残っている）か、続きがある.
  bool canPlayOneOnOne(String engineerId) =>
      oneOnOnePending(engineerId) ||
      PublicDemoSatisfaction.canHoldOneOnOne(
        state: state,
        workflow: workflow,
        engineerId: engineerId,
      );

  /// 1on1を始められない理由（始められるなら null）。「今月はもう話した」は
  /// 本当に話したときだけ出す（2026-12-20: 5月前・入社前・月末の判断待ちでも
  /// 同じ文言が出ていた）.
  String? oneOnOneBlockReason(String engineerId) {
    if (oneOnOnePending(engineerId)) return null;
    if (!workflow.engineers.any((e) => e.id == engineerId)) {
      return 'まだ入社前です。入社してから話せます';
    }
    if (management.hadOneOnOne(engineerId, state.month)) return '今月はもう話した';
    if (state.isCloseBlocked) return '月末の決めごとを先に済ませる';
    if (state.month < 5) return '1on1は5月から';
    if (state.salesRemaining <= 0) return '今月の行動は使い切り（来月回復）';
    return null;
  }

  /// 聞き方への反応を決める、社員の真の値. 社員でなければ null.
  PublicDemoOneOnOneSubject? oneOnOneSubjectFor(String engineerId) {
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null) return null;
    final month = state.month;
    final traits = traitsOf(engineerId);
    final reasons = PublicDemoSatisfaction.monthlyDeltaFor(
      state: state,
      workflow: workflow,
      engineerId: engineerId,
      month: month,
      summerBonusPaidThisMonth: false,
    ).reasons;
    final assignment = workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull;
    final working = workflow
        .assignedEngineerIds(month: month)
        .contains(engineerId);
    final situation = management.isTransferredToSales(engineerId)
        ? PublicDemoOneOnOneSituation.sales
        : state.trainingSelections.containsKey(engineerId)
        ? PublicDemoOneOnOneSituation.training
        : working
        ? PublicDemoOneOnOneSituation.working
        : PublicDemoOneOnOneSituation.waiting;
    return PublicDemoOneOnOneSubject(
      engineerId: engineerId,
      name: engineer.name,
      satisfaction: satisfactionByEngineerId[engineerId] ?? 50,
      situation: situation,
      complaint: PublicDemoOneOnOneGame.complaintOf(
        reasons,
        clientRelationLow:
            working &&
            assignment?.clientRelation != null &&
            assignment!.clientRelation! < 35,
      ),
      sociability: traits.bandOf(PublicDemoTrait.sociability),
      patience: traits.bandOf(PublicDemoTrait.patience),
      ambition: traits.bandOf(PublicDemoTrait.ambition),
      dislikesEngineering: traits.dislikesEngineering,
      repeated: management.hadOneOnOne(engineerId, month - 1),
      homeReturnRisk:
          languageProfileOf(engineerId)?.homeReturnSignalMonth != null,
    );
  }

  /// 記録から再現した1on1の結果（まだ始めていなければ、0問の結果）.
  PublicDemoOneOnOneRun? oneOnOneRunFor(String engineerId) {
    final subject = oneOnOneSubjectFor(engineerId);
    if (subject == null) return null;
    final record = oneOnOneRecordOf(engineerId);
    return PublicDemoOneOnOneGame.play(
      subject,
      record?.choices ?? const [],
      ended: record?.ended ?? false,
    );
  }

  /// 3問に満たなくても、ここで1on1を終える（2026-12-20）。1問以上聞いて
  /// いれば、そこまでの手応えで月末の満足度が決まる。新しく行動は使わない.
  PublicDemoAggregate endOneOnOneEarly(String engineerId) {
    final record = oneOnOneRecordOf(engineerId);
    if (record == null ||
        record.ended ||
        record.choices.isEmpty ||
        record.choices.length >= PublicDemoOneOnOneRun.questionCount ||
        state.isCloseBlocked) {
      return this;
    }
    final subject = oneOnOneSubjectFor(engineerId);
    if (subject == null) return this;
    final run = PublicDemoOneOnOneGame.play(
      subject,
      record.choices,
      ended: true,
    );
    var management = this.management.copyWith(
      oneOnOneGames: {
        ...this.management.oneOnOneGames,
        PublicDemoOneOnOneRecord.keyOf(
          state.month,
          engineerId,
        ): PublicDemoOneOnOneRecord(
          run.choices,
          run.satisfactionDelta,
          ended: true,
        ).encode(),
      },
    );
    if (run.revealedFacts().isNotEmpty) {
      management = management.withEvent(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.oneOnOne,
          engineerId: engineerId,
          text: '${subject.name}の本音：${run.revealedFacts().join('／')}',
        ),
      );
    }
    return _copyWith(state: state.withManagement(management));
  }

  /// 聞き方 [choice]（0〜2）を選ぶ. 最初の1問で行動1を使い、結果を記録する。
  /// 2問目以降は行動を使わない。条件を満たさなければ変えない.
  PublicDemoAggregate answerOneOnOneQuestion(String engineerId, int choice) {
    if (choice < 0 || choice > 2) return this;
    final existing = oneOnOneRecordOf(engineerId)?.choices ?? const <int>[];
    if (existing.length >= PublicDemoOneOnOneRun.questionCount ||
        oneOnOneRecordOf(engineerId)?.ended == true) {
      return this;
    }
    var next = this;
    if (existing.isEmpty) {
      if (oneOnOneStarted(engineerId)) return this;
      next = _startOneOnOne(engineerId);
      if (identical(next, this)) return this;
    } else if (state.isCloseBlocked) {
      return this;
    }
    final subject = next.oneOnOneSubjectFor(engineerId);
    if (subject == null) return this;
    final run = PublicDemoOneOnOneGame.play(subject, [...existing, choice]);
    final record = PublicDemoOneOnOneRecord(run.choices, run.satisfactionDelta);
    var management = next.management.copyWith(
      oneOnOneGames: {
        ...next.management.oneOnOneGames,
        PublicDemoOneOnOneRecord.keyOf(state.month, engineerId): record
            .encode(),
      },
    );
    if (run.complete && run.revealedFacts().isNotEmpty) {
      management = management.withEvent(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.oneOnOne,
          engineerId: engineerId,
          text: '${subject.name}の本音：${run.revealedFacts().join('／')}',
        ),
      );
    }
    next = next._copyWith(state: next.state.withManagement(management));
    return next._revealFromOneOnOneTurn(engineerId, run);
  }

  /// 直近の1問で分かった忍耐力・向上心・本音を、社員パラメータの
  /// 「分かったこと」へ.
  PublicDemoAggregate _revealFromOneOnOneTurn(
    String engineerId,
    PublicDemoOneOnOneRun run,
  ) {
    final turn = run.turns.last;
    final clarity = switch (turn.clarity) {
      PublicDemoOneOnOneClarity.none => null,
      PublicDemoOneOnOneClarity.faint => PublicDemoTraitClarity.faint,
      PublicDemoOneOnOneClarity.clear => PublicDemoTraitClarity.clear,
    };
    if (clarity == null) return this;
    return switch (turn.topic) {
      PublicDemoOneOnOneTopic.work => _withKnowledge(engineerId, const [
        PublicDemoTrait.patience,
      ], clarity),
      PublicDemoOneOnOneTopic.trouble => this,
      PublicDemoOneOnOneTopic.future => _withKnowledge(
        engineerId,
        const [PublicDemoTrait.ambition],
        clarity,
        feelings: clarity == PublicDemoTraitClarity.clear,
      ),
    };
  }
}
