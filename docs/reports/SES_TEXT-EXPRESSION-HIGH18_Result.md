# Issue #324 高優先度18件 文言統一 結果報告

方針: 文言・表示のみ変更。数値・判定・経済バランスは不変。「統一すべきでない区別」（面談／面接、辞退／見送り／断る、内定／合格／参画決定、満足度／信頼度、決める／確定、閉じる／戻る／やめる／あとで、履歴書／スキルシート）は維持。

## 旧系画面の到達可能性の判断
- ルートURL・`/public-demo/`・`#/public-demo-01` はすべてPublic Demoに入る（`web/index.html` のリダイレクト）。
- 旧engine／prologue系（StartChoiceScreen、prologue、MainShell、`lib/game/engine/*`、`lib/ui/prologue`、`lib/ui/engineers`）は `?dev=1` のQA専用入口でのみ到達でき、通常の導線からは到達不能。
- 判断: 旧系だけで使われる文言は後回し。Public Demoと共有するファイル（`lib/presentation/home/*`、`ProjectInterviewEngine.failureReasons`）は修正済み。旧 `prologue_screen.dart` は1か所のみ軽微修正。
- 後回し: `progression_engine`、`weekly_summary_engine`、`home_task`、`task_engine`、`client_interview_screen`、`sales_engine` の◎○△表記、`client_interview_content`、`engineer_detail_screen`、`client_interview_engine`（面接官→担当者）。

## 18件の対応結果
| # | 内容 | 結果 |
|---|---|---|
| 1 | 協力会社の意味 | 対応（BP限定の表現に統一、客先との相性、BPの取り分／自社の粗利）。未対応: 顧客→取引先（story_event/decisions）|
| 2 | イベント選択肢の得失 | 対応（18選択肢にmerit/demerit）。未対応: 年度末ストーリー選択肢の再命名 |
| 3 | 稼ぐ力の期間 | 対応（6か月分を明記、用語集に定着係数ほか）|
| 4 | 単価の/月 | 対応（表示箇所に/月、単金→単価）|
| 5 | 採用面談→採用面接 | 対応（Public Demoと共有のHOME表示含む）|
| 6 | 候補者→応募者 | 対応（競合の候補者表現は維持）|
| 7 | スキルシート/モチベーション | 対応（SkillSheet→スキルシート、やる気・モチベーション→満足度）|
| 8 | 信頼の主語 | 対応（信頼度／担当者との関係／会社への信頼を区別）|
| 9 | 専門用語 | 対応（SES・BP・Pマーク/ISMS等の説明と用語集）。未対応: privacy_cardの`Pマーク・ISMS` |
| 10 | 不可理由 | 対応（「今は決められない」「お金が足りない」を具体理由に）|
| 11 | 目標の説明 | 対応（企業価値＝現金＋稼ぐ力、3月の決算で確定）|
| 12 | 行動チップ | 一部対応（HOME一覧は「行動1回使う」。決定シートは360×800のレイアウト制約で従来表記、用語集で説明）|
| 13 | 案件に出す→提案する | 対応 |
| 14 | 売上と入金 | 対応（売上月と入金月は別と明記）|
| 15 | 資格・福利厚生の効果文 | 対応 |
| 16 | 面談の振る舞いの損得 | 対応（ボタンに1行説明、盛り→経歴の盛り）|
| 17 | 効いたこと／不合格理由 | 対応（プラス／マイナスだった点、理由文の具体化）|
| 18 | 満足度の尺度 | 対応（N/100、30未満で予兆、35以上へ戻す）|

## テスト
- 文言依存テストを更新。新規 `test/game/public_demo/public_demo_text_unification_save_compat_test.dart` で、全フィクスチャのセーブがロード・再エンコード安定・決定シート生成できることを確認（旧文言を含むセーブも読込可。コードは表示文字列を解析しない）。
- `flutter analyze`: No issues found。
- `flutter test`: 3430件すべて合格（main基準は3405件、差分は新規テスト）。
- 1000シード（`tool/simulate_public_demo_economy_redesign.dart 1000`）: mainの出力と数値は完全一致。差分はイベント名の表示 `紹介の候補者`→`紹介の応募者` のみ。合格4件は維持。

## 備考
- PR #280 は取り込んでいない。Draft PRでありマージしない。
