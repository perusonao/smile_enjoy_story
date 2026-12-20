# Issue #324 中優先度20件 文言統一 結果報告（作業中）

方針: 文言・表示のみ変更。数値・判定・経済バランス・RNG・セーブ形式（JSON キー/スキーマ）は不変。
「統一すべきでない区別」（面談／面接、辞退／見送り／断る、内定／合格／参画決定、満足度／信頼度、決める／確定、閉じる／戻る／やめる／あとで、履歴書／スキルシート）は維持する。

## 前提・対象選定について
- Issue #324 本文には高優先度18件のみが記載されており、原本 `text-expression-audit-2026-12-20.md` はリポジトリ外資料のため参照できなかった。
- ユーザー指示に基づき、現行 `main`（`b0e239b`、PR #328 マージ後）の Public Demo 系および共有 `lib/presentation/`（245 ファイル・5,242 日本語文字列）を走査し、PR #328 の未対応残件を含む中優先度相当の20件を洗い出して修正対象とした。
- 起点: `main`（`b0e239b`）。PR #280 は取り込んでいない。
- Draft PR として作成し、マージは行わない。

## 旧系画面の到達可能性の判断
PR #328 と同様の判断を維持する。
- ルートURL・`/public-demo/`・`#/public-demo-01` はすべて Public Demo に入る（`web/index.html` のリダイレクト）。
- 旧 engine／prologue 系は `?dev=1` の QA 専用入口でのみ到達でき、通常の導線からは到達不能。
- 旧系だけの文言は後回しとし、Public Demo と共有する `lib/presentation/home/*` は修正対象に含める。

## 中優先度20件 対象一覧と進捗
| # | 内容 | 対象範囲 | ステータス |
|---|---|---|---|
| 1 | 「顧客」→「取引先／客先」統一（PR #328 #1 未対応残件） | `public_demo_story_event.dart`, `public_demo_decisions.dart`, `public_demo_skill_sheet_display_projection.dart`（「顧客折衝」は維持） | 未着手 |
| 2 | 年度末ストーリー選択肢の分かりやすい表現への統一（PR #328 #2 未対応残件） | `public_demo_story_event.dart`, `public_demo_decisions.dart` | 未着手 |
| 3 | セキュリティ認証カード見出しの統一（PR #328 #9 未対応残件） | `public_demo_privacy_card.dart` | 未着手 |
| 4 | 「案件面談」「上位面談」→「客先面談」「上位会社面談」統一 | `public_demo_ability_rank.dart`, `public_demo_client_result_view.dart`, `public_demo_interview_game_view.dart`, `public_demo_sales_decisions.dart`, `public_demo_sales_progress.dart`, `public_demo_screen_status_cards.dart`（`event_image_mapper.dart` のカテゴリキーは維持） | 未着手 |
| 5 | 「やる気」「モチベーション」「社員コンディション」→「満足度」残存統一 | `public_demo_salary_offer_dialog.dart`, `public_demo_screen_status_cards.dart`, `public_demo_random_event.dart`, `public_demo_random_event_decisions.dart`, `public_demo_nurture.dart` | 未着手 |
| 6 | 「経歴書」の整理（応募者は「履歴書」、客先面談は「スキルシート」） | `home_recommended_action.dart`, `home_navigator_display.dart`, `public_demo_interview_game.dart` | 未着手 |
| 7 | 「現預金」「手元資金」→「現金」統一 | `public_demo_01_placeholder_screen.dart`, `public_demo_cash_shortage_card.dart`, `public_demo_monthly_cash_flow_card.dart`, `public_demo_screen_accounting_tab.dart`, `public_demo_screen_commands.dart`, `public_demo_screen_status_cards.dart`, `public_demo_summer_bonus_dialog.dart`, `public_demo_decisions.dart` | 未着手 |
| 8 | 「案件に出す／客先に出ている」残存箇所→「案件に提案する／参画中」統一 | `public_demo_nurture_board.dart`, `public_demo_sales_decisions.dart`, `public_demo_talk_decisions.dart`, `public_demo_aggregate_traits.dart`, `public_demo_home_view.dart`, `public_demo_dispatch_board.dart`（用語集・導入の噛み砕いた説明とセリフは維持） | 未着手 |
| 9 | 「出向先／出向先ボード」→「参画先／参画先ボード」、「契約延長」→「契約更新」統一 | `public_demo_dispatch_board.dart`, `public_demo_nurture_board.dart`, `public_demo_nurture_card.dart` | 未着手 |
| 10 | 開発用語・英語混在ラベルの日本語化（`Year-End`・`HOME`・`隠れステータス`・`案件マッチング`・`OK`） | `public_demo_screen_accounting_tab.dart`, `public_demo_screen_employees_tab.dart`, `public_demo_nurture_card.dart`, `public_demo_screen_sales_tab.dart`, `public_demo_decision_sheet.dart` | 未着手 |
| 11 | 単価・月給・家賃の `/月` 明記と範囲・人件費表記の残存統一 | `public_demo_nurture_card.dart`, `public_demo_aggregate_client_book.dart`, `public_demo_aggregate_management.dart`, `public_demo_aggregate_office.dart`, `public_demo_random_event.dart`, `public_demo_random_event_decisions.dart`, `public_demo_decisions.dart`, `public_demo_glossary.dart`, `public_demo_management_panel.dart`, `public_demo_people_cards.dart` | 未着手 |
| 12 | 単位・記号の表記ゆれ統一（`ヶ月`→`か月`、全角`％`→`%`、全角`＋`→`+`、半角`:`→`：`） | `public_demo_skill_sheet_edit_sheet.dart`, `public_demo_aggregate_nurture.dart`, `public_demo_welfare.dart`, `public_demo_nurture_board.dart`, `public_demo_trouble_decisions.dart`, `public_demo_nurture_card.dart`, `public_demo_decisions.dart`, `home_navigator_section.dart`, `public_demo_editor_sheet.dart`, `public_demo_01_placeholder_screen.dart`, `public_demo_matching_screen.dart`, `public_demo_mission_screen.dart`, `public_demo_project_interview_dialog.dart`, `public_demo_recruitment_interview_dialog.dart`, `public_demo_screen_commands.dart`, `public_demo_screen_employees_tab.dart`（`partner:...` 識別子は維持） | 未着手 |
| 13 | 文章中の「行動1」「行動1つ」「手番」→「行動1回／行動の回数」統一 | `public_demo_decisions.dart`, `public_demo_random_event_decisions.dart`, `public_demo_management_panel.dart`, `public_demo_nurture_board.dart`, `public_demo_nurture_card.dart`, `public_demo_nurture.dart`, `public_demo_glossary.dart`（決定シートのチップ制約は維持） | 未着手 |
| 14 | 満足度現在値の `/100` 尺度表記の残存統一 | `public_demo_decisions.dart`, `public_demo_one_on_one_view.dart`, `public_demo_random_event_decisions.dart`, `public_demo_talk_decisions.dart`, `public_demo_management_panel.dart`, `public_demo_aggregate_management.dart`, `public_demo_aggregate_traits.dart`, `public_demo_aggregate_return_day.dart`, `public_demo_random_event.dart`, `public_demo_rate_negotiation.dart` | 未着手 |
| 15 | 信頼度・客先との関係・担当者との関係の主語と `/100` 尺度の残存統一＋「先方」→「客先」 | `public_demo_people_decision_specs.dart`, `public_demo_client_directory.dart`, `public_demo_sales_decisions.dart`, `public_demo_management_panel.dart`, `public_demo_aggregate_contacts.dart`, `public_demo_client_book.dart`, `public_demo_employee_traits.dart`（会話セリフの「先方」は維持） | 未着手 |
| 16 | 「退職予兆」→「退職の予兆」、「従業員」「汎用メンバー」→「社員」統一 | `public_demo_hiyori_decisions.dart`, `home_navigator_display.dart`, `public_demo_monthly_report_display_data.dart`, `public_demo_screen_month_flow.dart`（創業メンバー等の役割語は維持） | 未着手 |
| 17 | システム説明文の「給料」→「月給」統一 | `public_demo_contract_talks.dart`, `public_demo_one_on_one_game.dart`（口語セリフは維持） | 未着手 |
| 18 | 「人件費」と「固定費」、営業評価結果の「月給／給与」表記統一 | `public_demo_story_event.dart`, `public_demo_decisions.dart`, `public_demo_sales_review_decisions.dart` | 未着手 |
| 19 | 「オファー」表記の明確化（継続オファーと合格オファーの区別） | `public_demo_skill_sheet_display_projection.dart`, `public_demo_glossary.dart` | 未着手 |
| 20 | 用語集（`PublicDemoGlossary`）の基本用語拡充（`1on1`・`帰社日`・`契約更新`・`合格オファー`・`Lv`） | `public_demo_glossary.dart` | 未着手 |

## テスト結果
- 未実施（対象一覧作成・ベースライン計測段階）

## 備考
- PR #280 は取り込んでいない。Draft PR でありマージしない。
