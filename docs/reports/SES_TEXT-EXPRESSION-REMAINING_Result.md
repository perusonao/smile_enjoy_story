# Issue #324 テキスト表現 残り分の修正 結果報告

方針: 文言・表示のみ変更。数値・経済バランス・セーブ形式（JSONキー/スキーマ）・RNGは変えない。
「統一すべきでない区別」（面談／面接、辞退／見送り／断る、内定／合格／参画決定、満足度／信頼度、決める／確定、閉じる／戻る／やめる／あとで、履歴書／スキルシート）は維持する。

## 前提
- 原本 `text-expression-audit-2026-12-20.md`（Muse側）はこのリポジトリ・セッションから参照できない。項目21・22・26〜36等の原文は不明。
- そのため `main`（`1030105`、PR #336 マージ後）のPublic Demo系UI／ゲーム文言（約5,800文字列）を走査し、PR #328・#329で未対応の表記ゆれを洗い出して対象とした。原本の番号との対応は取れない（原本の該当項目と重なる分は結果的に解消されるが、番号では照合できない）。
- 起点は `main`。PR #280 は取り込まない。Draft のままマージしない。

## 旧系画面の到達可能性
通常導線（ルートURL・`/public-demo/`・`#/public-demo-01`）はすべてPublic Demoに入る。旧engine／prologue系（`lib/ui/engineers|projects|recruitment|prologue|others|result`・`lib/game/engine`）は `?dev=1` のQA専用入口でのみ到達でき、通常導線からは到達不能。旧系だけの文言は後回し。

## 対象一覧と状況
### 高優先度の残り
| ID | 内容 | 状況 |
|---|---|---|
| H1 | 顧客→取引先の統一 | Public Demo側は PR #329 で対応済みをmainで確認。旧系（`lib/ui/engineers/*`・`sales_overview_screen.dart`）の「顧客」は到達不能のため後回し |
| H2 | 年度末ストーリー選択肢の再命名 | PR #329 で対応済みをmainで確認（変更なし） |
| H3 | privacy_cardのPマーク・ISMS表記 | PR #329 で対応済みをmainで確認（`セキュリティ認証（Pマーク・ISMS）`） |
| H4 | 項目12の残り：決定シートの費用チップ「行動1」「なし」の意味 | 一部対応。ホーム一覧は従来どおり「行動1回使う」「行動・費用なし」。判断シートのチップは360×800で1文字伸びても説明が折り返す（`contract_talks_flow_test`等が検知）ため文字は変えず、長押し・読み上げ（Tooltip）に同じ言い換えを出す。用語集の説明は維持 |

### 走査で見つけた未対応（中・低優先度相当）
| ID | 内容 | 状況 |
|---|---|---|
| R1 | 不可理由「今は決められない」「今は対応できない」（日本語研修・在留更新・ニュース対応） | 対応（年度終了は既存文言「年度が終わっているため、もう決められません」、4月は「5月から決められます」） |
| R2 | 不足メッセージ「お金が足りない」4か所を「現金が足りません（必要○万円）」へ | 対応（`publicDemoShortCashReason`に統一） |
| R3 | 「キャンセル」→「やめる」（Public Demo 5か所・`menu_player_test`追従）。旧系・共有widgetの「キャンセル」は旧系のため後回し | 対応 |
| R4 | 英字「OK」→日本語（「途中終了可」「ここで終えても大丈夫です」「営業準備完了」）。「途中終了OK」は判断シートの1行に収めるため「途中終了可」 | 対応 |
| R5 | 「月額○円」の書式 | 確認のみ・変更なし。「月額」と明記されており月か総額かは迷わない（`/月`との併用は項目4で整理済み）。置換は文言テスト追従が広いわりに効果が小さい |
| R6 | 人数の数え方「名」／「人」の混在 | 確認のみ・変更なし（要判断）。「名」約50か所・「人」約90か所が混在するが意味の取り違えは起きない。統一するなら「人」に寄せるのが自然だが、文言テストの追従が広範なため、行う場合は別PRを推奨 |
| R7 | 全角「＋」の金額・コスト表記→「+」（20か所・UIと`annual_income`） | 対応 |
| R8 | 半角「:」見出し（組織図4か所）→「：」 | 対応 |
| R9 | 「案件には出ない／出ず」→「案件には参画しない／参画せず」 | 対応 |

## 進捗
- [x] マイルストーン0：main起点・ベースライン1000シード計測・Draft PR作成
- [x] バッチ1：H4・R1・R2
- [x] バッチ2：R3〜R9（R5・R6は確認のみ）
- [x] 最終検証（flutter analyze・flutter test全件・1000シード）

## 検証
- `flutter analyze`：No issues found
- `flutter test` 全件（3分割で実行）：A 2,500件／B1 398件／B2 711件、計3,609件すべて合格（新規 `test/ui/public_demo/text_expression_remaining_test.dart` を含む）。文言依存の既存テスト6ファイル（`menu_player_test`・`public_demo_employee_ui_phase1_test`・`public_demo_employee_roster_phase_b1_test`・`hiring_interview_flow_test`・`small_fixes_flow_test`・`public_demo_annual_income_test`）を追従
- 1000シード（`dart run tool/simulate_public_demo_economy_redesign.dart 1000`）：main（`1030105`）で取った出力と**バイト単位で完全一致**（`diff` 差分なし）。出力に「合格4件」という明示行はなく、基準出力との完全一致をもって合格数の維持とする
- セーブ互換：保存データ・JSONキーは変更なし（`public_demo_save_round_trip_playthrough_test`・`public_demo_text_unification_save_compat_test` 合格）
- 360×800のレイアウト：判断シートの「途中終了OK」を同じ長さ以下の「途中終了可」にしたのは、1文字増えるだけで折り返すため（`contract_talks_flow_test`・`nurture_flow_test`・`staff_sheet_resume_test`で検知）。費用チップの文字を変えない理由も同じ
