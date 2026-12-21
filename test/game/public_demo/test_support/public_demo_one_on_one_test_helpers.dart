// 1on1ミニゲーム（Owner決定 2026-12-19）のテスト補助: 3問×3択の27通りを
// 全部試して、その社員にいちばん合う／合わない聞き方を求める.
import 'package:smile_enjoy_story/game/public_demo/public_demo_one_on_one_game.dart';

/// 27通りの聞き方の中で、月末の満足度がいちばん大きくなる選び方.
List<int> bestOneOnOneChoices(PublicDemoOneOnOneSubject subject) {
  List<int>? best;
  var bestDelta = -999;
  var bestGauge = -1;
  for (var a = 0; a < 3; a++) {
    for (var b = 0; b < 3; b++) {
      for (var c = 0; c < 3; c++) {
        final run = PublicDemoOneOnOneGame.play(subject, [a, b, c]);
        if (run.satisfactionDelta > bestDelta ||
            (run.satisfactionDelta == bestDelta && run.gauge > bestGauge)) {
          best = [a, b, c];
          bestDelta = run.satisfactionDelta;
          bestGauge = run.gauge;
        }
      }
    }
  }
  return best!;
}

/// 何も聞き出せない（分かったことが最も少ない）聞き方.
List<int> leastRevealedOneOnOneChoices(PublicDemoOneOnOneSubject subject) {
  List<int>? pick;
  var key = (999, 999);
  for (var a = 0; a < 3; a++) {
    for (var b = 0; b < 3; b++) {
      for (var c = 0; c < 3; c++) {
        final run = PublicDemoOneOnOneGame.play(subject, [a, b, c]);
        final k = (run.revealedFacts().length, run.gauge);
        if (k.$1 < key.$1 || (k.$1 == key.$1 && k.$2 < key.$2)) {
          pick = [a, b, c];
          key = k;
        }
      }
    }
  }
  return pick!;
}

List<int> worstOneOnOneChoices(PublicDemoOneOnOneSubject subject) {
  List<int>? worst;
  var worstDelta = 999;
  for (var a = 0; a < 3; a++) {
    for (var b = 0; b < 3; b++) {
      for (var c = 0; c < 3; c++) {
        final run = PublicDemoOneOnOneGame.play(subject, [a, b, c]);
        if (run.satisfactionDelta < worstDelta) {
          worst = [a, b, c];
          worstDelta = run.satisfactionDelta;
        }
      }
    }
  }
  return worst!;
}

