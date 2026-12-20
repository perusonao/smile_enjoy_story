# Issue #324 中優先度20件 文言統一 結果報告

方針: 文言・表示のみ変更。数値・判定・経済バランス・RNG・セーブ形式（JSON キー/スキーマ）は不変。
「統一すべきでない区別」（面談／面接、辞退／見送り／断る、内定／合格／参画決定、満足度／信頼度、決める／確定、閉じる／戻る／やめる／あとで、履歴書／スキルシート）は維持。

## 前提・対象選定について
- Issue #324 本文には高優先度18件のみが記載されており、原本 `text-expression-audit-2026-12-20.md` はリポジトリ外資料のため参照できなかった。
- ユーザー指示に基づき、現行 `main`（`b0e239b`、PR #328 マージ後）の Public Demo 系および共有 `lib/presentation/`（245 ファイル・5,242 日本語文字列）を走査し、PR #328 の未対応残件を含む中優先度相当の20件を洗い出して修正対象とした。
- 起点: `main`（`b0e239b`）。PR #280 は取り込んでいない。
- Draft PR として作成（PR #329）し、マージは行わない。

## 旧系画面の到達可能性の判断
PR #328 と同様。
- ルートURL・`/public-demo/`・`#/public-demo-01` はすべて Public Demo に入る（`web/index.html` のリダイレクト）。
- 旧 engine／prologue 系は `?dev=1` の QA 専用入口でのみ到達でき、通常の導線からは到達不能。
- 旧系だけの文言は後回しとし、Public Demo と共有する `lib/presentation/home/*` は修正対象に含めた。

## 中優先度20件の対応結果
| # | 内容 | 結果 | 主な変更ファイル |
|---|---|---|---|
| 1 | 「顧客」→「取引先／客先」統一（PR #328 #1 未対応残件） | 対応（職務経歴用語「顧客折衝」は維持） | `public_demo_story_event.dart`, `public_demo_decisions.dart`, `public_demo_skill_sheet_display_projection.dart` |
| 2 | 年度末ストーリー選択肢の分かりやすい表現への統一（PR #328 #2 未対応残件） | 対応（「攻める：〜」「固める：〜」「育てる：〜」、結果文の「振り返りに残るだけ。現金や満足度は変わらない」） | `public_demo_story_event.dart`, `public_demo_decisions.dart` |
| 3 | セキュリティ認証カード見出しの統一（PR #328 #9 未対応残件） | 対応（`セキュリティ認証（Pマーク・ISMS）` に統一） | `public_demo_privacy_card.dart` |
| 4 | 「案件面談」「上位面談」→「客先面談」「上位会社面談」統一 | 対応（`event_image_mapper.dart` の画像マッピング用カテゴリキーは維持） | `public_demo_ability_rank.dart`, `public_demo_client_result_view.dart`, `public_demo_interview_game_view.dart`, `public_demo_sales_decisions.dart`, `public_demo_sales_progress.dart`, `public_demo_screen_status_cards.dart` |
| 5 | 「やる気」「モチベーション」「社員コンディション」→「満足度」残存統一 | 対応 | `public_demo_salary_offer_dialog.dart`, `public_demo_screen_status_cards.dart`, `public_demo_random_event.dart`, `public_demo_random_event_decisions.dart`, `public_demo_nurture.dart` |
| 6 | 「経歴書」の整理（応募者は「履歴書」、客先面談は「スキルシート」） | 対応（履歴書／スキルシートの区別は維持） | `home_recommended_action.dart`, `home_navigator_display.dart`, `public_demo_interview_game.dart` |
| 7 | 「現預金」「手元資金」→「現金」統一 | 対応（全18箇所の「現預金」および「手元資金」を「現金」へ統一） | `public_demo_01_placeholder_screen.dart`, `public_demo_cash_shortage_card.dart`, `public_demo_monthly_cash_flow_card.dart`, `public_demo_screen_accounting_tab.dart`, `public_demo_screen_commands.dart`, `public_demo_screen_status_cards.dart`, `public_demo_summer_bonus_dialog.dart`, `public_demo_decisions.dart` |
| 8 | 「案件に出す／客先に出ている」残存箇所→「案件に提案する／参画中」統一 | 対応（用語集・導入の噛み砕いた説明とセリフは維持） | `public_demo_nurture_board.dart`, `public_demo_sales_decisions.dart`, `public_demo_talk_decisions.dart`, `public_demo_aggregate_traits.dart`, `public_demo_home_view.dart`, `public_demo_dispatch_board.dart` |
| 9 | 「出向先／出向先ボード」→「参画先／参画先ボード」、「契約延長」→「契約更新」統一 | 対応 | `public_demo_dispatch_board.dart`, `public_demo_nurture_board.dart`, `public_demo_nurture_card.dart` |
| 10 | 開発用語・英語混在ラベルの日本語化（`Year-End`・`HOME`・`隠れステータス`・`案件マッチング`・`OK`） | 対応（`年度末`・`ホーム`・`隠れた特徴`・`案件への提案`・`閉じる`） | `public_demo_screen_accounting_tab.dart`, `public_demo_screen_employees_tab.dart`, `public_demo_nurture_card.dart`, `public_demo_screen_sales_tab.dart`, `public_demo_decision_sheet.dart` |
| 11 | 単価・月給・家賃の `/月` 明記と範囲・人件費表記の残存統一 | 対応（全角`／月`→`/月`、`18万〜40万円`→`18〜40万円`、`今月の人件費（月）`→`今月の人件費` 含む） | `public_demo_nurture_card.dart`, `public_demo_aggregate_client_book.dart`, `public_demo_aggregate_management.dart`, `public_demo_aggregate_office.dart`, `public_demo_random_event.dart`, `public_demo_random_event_decisions.dart`, `public_demo_decisions.dart`, `public_demo_glossary.dart`, `public_demo_management_panel.dart`, `public_demo_people_cards.dart` |
| 12 | 単位・記号の表記ゆれ統一（`ヶ月`→`か月`、全角`％`→`%`、全角`＋`→`+`、半角`:`→`：`） | 対応（`partner:...` 内部識別子は維持） | `public_demo_skill_sheet_edit_sheet.dart`, `public_demo_aggregate_nurture.dart`, `public_demo_welfare.dart`, `public_demo_nurture_board.dart`, `public_demo_trouble_decisions.dart`, `public_demo_nurture_card.dart`, `public_demo_decisions.dart`, `home_navigator_section.dart`, `public_demo_editor_sheet.dart`, `public_demo_01_placeholder_screen.dart`, `public_demo_matching_screen.dart`, `public_demo_mission_screen.dart`, `public_demo_project_interview_dialog.dart`, `public_demo_recruitment_interview_dialog.dart`, `public_demo_screen_commands.dart`, `public_demo_screen_employees_tab.dart` |
| 13 | 文章中の「行動1」「行動1つ」「手番」→「行動1回／行動の回数」統一 | 対応（決定シートのチップ制約は維持） | `public_demo_decisions.dart`, `public_demo_random_event_decisions.dart`, `public_demo_management_panel.dart`, `public_demo_nurture_board.dart`, `public_demo_nurture_card.dart`, `public_demo_nurture.dart`, `public_demo_glossary.dart` |
| 14 | 満足度現在値の `/100` 尺度表記の残存統一 | 対応（`public_demo_aggregate_traits.dart:398` は既に対応済みのため変更なし） | `public_demo_decisions.dart`, `public_demo_one_on_one_view.dart`, `public_demo_random_event_decisions.dart`, `public_demo_talk_decisions.dart`, `public_demo_management_panel.dart`, `public_demo_aggregate_management.dart`, `public_demo_aggregate_return_day.dart`, `public_demo_random_event.dart`, `public_demo_rate_negotiation.dart` |
| 15 | 信頼度・客先との関係・担当者との関係の主語と `/100` 尺度の残存統一＋「先方」→「客先」 | 対応（`employee_traits.dart:493` の「先方」も含め統一。会話セリフの「先方」は維持） | `public_demo_people_decision_specs.dart`, `public_demo_client_directory.dart`, `public_demo_sales_decisions.dart`, `public_demo_management_panel.dart`, `public_demo_aggregate_contacts.dart`, `public_demo_client_book.dart`, `public_demo_employee_traits.dart` |
| 16 | 「退職予兆」→「退職の予兆」、「従業員」「汎用メンバー」→「社員」統一 | 対応（「創業メンバー」等の役割語は維持） | `public_demo_hiyori_decisions.dart`, `home_navigator_display.dart`, `public_demo_monthly_report_display_data.dart`, `public_demo_screen_month_flow.dart` |
| 17 | システム説明文の「給料」→「月給」統一 | 対応（口語セリフは維持） | `public_demo_contract_talks.dart`, `public_demo_one_on_one_game.dart` |
| 18 | 「人件費」と「固定費」、営業評価結果の「月給／給与」表記統一 | 対応（`sales_review_decisions.dart` L60・72・95–96 の「給与」→「月給」含む） | `public_demo_story_event.dart`, `public_demo_decisions.dart`, `public_demo_sales_review_decisions.dart` |
| 19 | 「オファー」表記の明確化（継続オファーと合格オファーの区別） | 対応 | `public_demo_skill_sheet_display_projection.dart`, `public_demo_glossary.dart` |
| 20 | 用語集（`PublicDemoGlossary`）の基本用語拡充 | 対応（`1on1`・`帰社日`・`契約更新`・`合格オファー`・`Lv` を追加、`PublicDemoGlossaryText._defaultTerms` に前4件を追加） | `public_demo_glossary.dart` |

## テスト・検証結果
- 文言依存テストを更新し、`test/game/public_demo/public_demo_text_unification_save_compat_test.dart` の `_retired` に中優先度で廃止した9語句（`今の顧客`, `手元資金`, `行動1を使って`, `行動1つ`, `退職予兆`, `現預金`, `隠れステータス`, `出向先`, `契約延長`）を追加。
- **`flutter analyze --no-fatal-infos`**: 終了コード 0（エラー・警告 0 件）。
  - ※ VM 環境の Flutter 3.50.0 による `package:flutter/material.dart` の `deprecated_member_use` info 288 件のみ（既存インポート・`analysis_options.yaml` は変更していない。`material.dart` 以外の指摘 0 件を確認済み）。
- **`flutter test` 全件**（単一実行の10分制限を回避するため重複なし4シャードで実行）: **合計 3,459 件すべて合格**（0 失敗）
  - シャードA（`test/app`, `test/domain`, `test/game`, `test/presentation`, `test/web`, `test/widget_test.dart`）: 2,380 件合格
  - シャードB1（`test/ui/*.dart` ＋ `test/ui/public_demo` 前半62ファイル）: 539 件合格
  - シャードB2a（`test/ui/public_demo` 31ファイル）: 314 件合格
  - シャードB2b（`test/ui/public_demo` 後半31ファイル）: 226 件合格
- **セーブ互換テスト**（`flutter test test/game/public_demo/public_demo_text_unification_save_compat_test.dart`）: **25 件すべて合格**（全12フィクスチャのロード・再エンコード一致・旧用語非出現を確認）。
- **1000シード検証**（`dart run tool/simulate_public_demo_economy_redesign.dart 1000`）: `main`（`b0e239b`）の出力と**バイト単位で完全一致**（`diff -u` 差分なし / `DIFF_EXIT=0`）。合格4件維持。

## 備考
- PR #280 は取り込んでいない。
- ローカル検証時に変更された `pubspec.lock` およびテスト副産物のスクリーンショット PNG 4枚はコミットに含めていない（`git checkout` で復元済み）。
- Draft PR #329 として提出し、マージは行わない。
