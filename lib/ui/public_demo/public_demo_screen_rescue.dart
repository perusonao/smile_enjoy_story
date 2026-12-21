part of 'public_demo_01_placeholder_screen.dart';

/// 月末の資金ショート（Owner決定 2026-12-20）: 強制イベントの進行と
/// ゲームオーバー画面. 月末の締めで現金がマイナスになったら、月を進める前に
/// 緊急融資を受けるか、受けずにゲームオーバーにするかを必ず選ぶ（選ぶまで
/// シートは閉じられず、月も進まない）. 融資を受けると演出を見せ、受けない
/// と（または融資のあとにもう一度マイナスになると）ゲームオーバー画面を出す.
extension _SRescue on _S {
  /// 資金ショートの判断・ゲームオーバー画面を、いま開いてよい状態か
  /// （開始画面・ほかのダイアログの上では開かない）.
  bool get _rescueReady =>
      mounted &&
      PublicDemo01PlaceholderScreen.rescueEventForTesting &&
      !_isRestoring &&
      !_isRestarting &&
      !_showOpening &&
      !_showModeSelect &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  /// 判断待ち（緊急融資かゲームオーバーか）、または締めの直後にゲーム
  /// オーバーになったばかりなら、そのイベントを進める. 何もなければ何もしない.
  Future<void> _runRescueEvent() async {
    if (_rescueBusy || !_rescueReady) return;
    if (!_game.isRescuePending && !_gameOverPending) return;
    _rescueBusy = true;
    try {
      if (_game.isRescuePending) {
        final choice = await showPublicDemoDecisionSheet(
          context,
          PublicDemoRescueSheet.spec(_game),
          forced: true,
        );
        if (!mounted) return;
        if (choice == PublicDemoRescueSheet.borrowId) {
          await _borrowEmergencyLoan();
        } else if (choice == PublicDemoRescueSheet.gameOverId) {
          _commitAggregate(_game.declineEmergencyLoan());
        }
        // 選ばずに閉じた（強制なので普通は起きない）ときは、月は進めないまま
        // 次の機会（月を進めるボタン・ホームのカード）に回す.
      }
      if (mounted && _gameOverPending && s.isFinanciallyTerminal) {
        _gameOverPending = false;
        await _showGameOver();
      }
    } finally {
      _rescueBusy = false;
    }
  }

  /// 緊急融資を受ける: 入金して、演出を見せる. 最終月の締めなら、続けて
  /// 年度結果を出す.
  Future<void> _borrowEmergencyLoan() async {
    final cashBefore = s.cash;
    final next = _game.takeEmergencyLoan();
    if (identical(next, _game)) return;
    final principal = next.state.emergencyLoanPrincipal;
    _commitAggregate(next);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PublicDemoRescueEffectDialog(
        cashBefore: cashBefore,
        principal: principal,
      ),
    );
    if (!mounted) return;
    if (s.fiscalYearCompleted && !s.isFinanciallyTerminal) {
      await _showYearEndResult();
    }
    _resetMonthScroll();
  }

  /// ゲームオーバー画面を出す. 「最初からやり直す」ならやり直し、
  /// 「会社の様子を見る」ならホームに戻る（ホームの終了カードが残る）.
  Future<void> _showGameOver() async {
    final choice = await Navigator.of(context).push<PublicDemoGameOverChoice>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PublicDemoGameOverScreen(aggregate: _game),
      ),
    );
    if (!mounted) return;
    if (choice == PublicDemoGameOverChoice.restart) {
      await _restartGame();
    }
  }

  /// 終了カードの「結果を見る」: もう一度ゲームオーバー画面を開く.
  void _openGameOverFromCard() => unawaited(_showGameOver());
}
