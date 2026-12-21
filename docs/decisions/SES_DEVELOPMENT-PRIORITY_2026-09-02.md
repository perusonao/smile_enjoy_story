# SES Development Priority (2026-09-02)

Status: **Accepted — current governing decision / living source of truth**

This document is the current single source of truth for **how development is prioritized and run** on S.E.S. It is a living plan: when task status, priority, estimate, product direction, or persistent execution policy changes, update this document rather than leaving the change only in chat or a result report.

`docs/DEVELOPMENT_PLAN.md` remains the source of truth for detailed phase/feature design. Read this document first for current priority, then `DEVELOPMENT_PLAN.md` for phase detail.

---

## Primary Goal — First Fun Year

現在の最優先目標は100人テストではない。

まず開発者本人がPublic Demoを **4月 → 翌年3月** まで1年度通して実際にプレイし、

- 「面白かった」
- 「もう1年遊びたい」
- 「別の経営戦略を試したい」

と思える状態 = **First Fun Year** を作る。

機能追加・UX改善・バランス調整・テスト改善の優先順位は、この目標への寄与で判断する。

### First Fun Year completion criteria

1. 4月から翌3月まで通常プレイで完走できる。
2. 進行不能、月送り不能、セーブ破壊、重大な二重処理がない。
3. 毎月、判断・変化・結果のいずれかを感じられる。
4. 9月〜2月が単なる週送り期間にならない。
5. 会社が成長している実感がある。
6. 月次結果から「なぜ良くなった／悪くなったか」を理解できる。
7. 年度末に一年間の成果を振り返れる。
8. 終了時に別の戦略でもう1年遊びたいと思える。

---

## Owner決定（2026-12-20）— 月末の資金ショート（緊急融資かゲームオーバー）

Owner決定（2026-12-20）。月末の締めで現金がマイナスになったときの扱いを、「次の月も続けられるが、そのまた次の月も赤字なら倒産」の猶予方式から、**強制イベント（緊急融資を受ける／受けずにゲームオーバー）** に変える。実施はDraft PR（ブランチ `claude/keen-cerf-30f3bg`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_CASH-SHORTAGE-RESCUE_Result.md`。

1. **強制イベント**：月末の締めで現金がマイナスなら、月を進める前に「緊急融資を受ける」か「受けずにゲームオーバー」かを必ず選ぶ（閉じて先送りはできない。選ぶまで締めは進まない）。3月末も同じ（受けなければ「3月の資金不足」で終了、受ければ年度完了）。
2. **追加融資は1プレイ1回だけ**：金額は不足額＋直近の固定支出2か月分（150万〜800万円、10万円単位）。月利2%・元本4か月均等返済（8月の締め以降に利息と一緒に引く）。創業融資（300万円・5月・利息なし・11月から月10万円）とは別枠で、残高も別に持つ。
3. **融資後にもう一度マイナスになったら即ゲームオーバー**（猶予なし）。
4. **常にお得にならない**：利息・短い返済期間で資金繰りが重くなり、借入残は企業価値の純資金から引かれ、さらに資金ショート歴として企業価値−150万円。1000シード経済検証の合格4件を維持（成長＋融資の完走率80.3%）。
5. **ゲームオーバー画面**と**融資を選んだときの演出**（銀行から入金され、現金がマイナスからプラスへ戻る）を用意する。

検証条件（Owner指定）: flutter test 全件、Draft PR、マージしない、1000シード合格4件維持。仕様外で決めた点（融資の数値・1回の範囲・3月の扱い・旧セーブの扱いなど）はPR本文と結果レポートに明記する。

---

## Owner決定（2026-12-19）— 強制判断（どちらかを必ず選ぶイベント）

Owner決定（2026-12-19）。どちらかを必ず選ぶイベント（例：5月の創業融資300万円を借りる／借りない）は、月を進める前に選ばせる強制イベントにする。判断待ちに残して見送れるのは、後回し自体が選択になるものだけ。実施はDraft PR（ブランチ `claude/zealous-curie-97eaju`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_FORCED-DECISIONS_Result.md`。

1. **強制化**：対象の判断が残っているあいだ、「月を進める」は月を進めず、その判断シートを開く。選ばずに閉じても月は進まない。選んだら次の押下で進む。ホームの警告は「○○を決めてから月を進めます」に変わる。
2. **対象の基準**：一度きり・今月限りの選択で、月を進めると何も選ばないまま片方に確定し、選択肢に「保留」「様子見」「本人に任せる」のような後回しそのものが無いもの。
3. **対象**：5月の創業融資（借りる／借りない）、ランダムイベントの追加融資（借りる／何もしない）、3月の来期の方針（攻める／固める／育てる）。7月の夏季賞与は従来どおり必須。
4. **対象外**（後回し自体が選択）：6月の採用面接、10月のチーム案件、1月の引き抜き・創業メンバーの岐路（「本人に任せる」「保留」がある）、契約更新（決めなければ同条件で更新、と明示済み）、そのほかのランダムイベント（「何もしない」とその結果が明示済み）、社員の相談・トラブル・物語・福利厚生・オフィス移転・BP。
5. **経済は変えない**：止めるのは画面の月末ボタンだけ。ドメインの月末処理・ボット・セーブ形式は変えない（1000シードの数値と既存セーブはそのまま）。

検証条件（Owner指定）: CI成功、flutter test、analyze指摘なし、1000シード経済検証で合格4件維持、既存セーブが読めること、360×800。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。Flutter導入はOwner許可済み。

---

## Owner決定（2026-12-19）— 取引先拡大と採用活動は初回だけ強制イベント

Owner決定（2026-12-19）。取引先拡大と採用活動は、初回だけ強制イベントにする。実施はDraft PR（ブランチ `claude/inspiring-sagan-a4t4l3`、未マージ、PR #280は取り込まない）。強制判断（前項）の仕組みに載せる。結果は `docs/reports/SES_FIRST-ASKS_Result.md`。

1. **取引先拡大（新規開拓）**：最初の参画が決まったら、『取引先を増やしますか？』を強制イベントで出す。「増やす」を選ぶと続けてタイプ（通りやすい／高単価／人数）を選んで進める。2社目以降は任意（従来の「新しい取引先を開拓するか」）。
2. **採用活動（求人）**：2人参画したら、『募集を始めますか？』を強制イベントで出す。始める（有料／無料）／まだしない、を選ぶ。2回目以降は任意（従来の「求人を出すか」）。
3. **どちらも「しない」を選べる**：強制なのは選ぶことだけ。「しない／まだしない」を選んでも行動・お金は変わらず、詰まらない。
4. **セーブ**：答えた問いを任意項目 `firstAsks` に残す（空なら書かない）。既存セーブはそのまま読め、再保存でバイト一致する。この決定より前に新規開拓を始めた・求人を出したセーブは、答え済みとして扱い、あとから強制で聞かない。
5. **経済は変えない**：止めるのは画面の月末ボタンだけ。ドメインの月末処理・ボットは変えない（1000シードの数値はそのまま）。

検証条件（Owner指定）: CI成功、flutter test、analyze指摘なし、1000シード経済検証で合格4件維持、既存セーブが読めること、360×800。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。Flutter導入はOwner許可済み。

---

## Owner決定（2026-12-18）— パワプロ・ファイプロ風 第1弾（出向先ボードと能力ランク表示）

Owner決定（2026-12-18）。パワプロ・ファイプロ風の見せ方を3分割で入れる。第1弾は出向先ボードと能力ランク表示。実施はDraft PR（ブランチ `claude/friendly-noether-btugce`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_DISPATCH-BOARD-ABILITY-RANK_Result.md`。第2弾・第3弾の中身は未決（この決定には含めない）。

1. **出向先ボード**：ホームのオフィスの壁にホワイトボードを描き、参画中の人の札と人数が見える。押すとモーダルが開き、参画決定・参画中の人の顔・名前・客先名・単価・開始月・契約の残り月数が分かる。
2. **オフィスの座席**：オフィスには待機中の人と総務・営業だけが座る（客先に出ている参画中・参画決定の人は座らない）。帰社日は参画中の人も集まって座る。参画決定の直後にモーダルを自動で開く形も可（今回は入れない）。
3. **能力ランク表示**：ランクと特徴名でその人の売りを一言で示す。パラメータはランクとバーで一目で分かり、色で効果（良い・ふつう・悪い・不明）を示す。ランクと特徴名は常時表示、パラメータはタイルで並べて押すと詳細。メッセージは色分け。1画面でスクロールなし、ボタンは大きく。
4. **表示専用**：ゲームの数値・セーブは変えない（既存セーブはそのまま読める）。分かっていないパラメータの値は表示に出さない（2026-12-16の決定どおり）。

検証条件（Owner指定）: CI成功、flutter test、analyze指摘なし、1000シード経済検証で合格4件維持、既存セーブが読めること、360×800。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。Flutter導入はOwner許可済み。

---

## Owner決定（2026-12-18）— パワプロ・ファイプロ風 第2弾（育成とエピソード＋参考要素）

Owner決定（2026-12-18）。パワプロ・ファイプロ風の3分割の第2弾。実施はDraft PR（ブランチ `claude/friendly-euler-mx078k`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_NURTURE-EPISODES_Result.md`。第3弾の中身は未決（この決定には含めない）。

1. **育成とエピソード**：能力が伸びる過程が見える（社員詳細の「育成」欄のゲージ）。特訓・出来事で伸びる。社員の物語と選択（判断待ちの「社員の物語」）。相性。
2. **参考要素**：Software Inc.の契約品質・専門適性・待遇要求。Football Managerの契約延長時期・給与構造・BP試用・スカウティング。ゲーム発展国++の隠れステータス・職種変更・教育。
3. **経済は変えない**：新しい仕組みはすべてプレイヤーの選択でだけ動く（選ばない・見送ると何も起きない）。戦略ボットは使わないため、1000シードの数値は第1弾と同じ。
4. **セーブ**：任意項目 `nurture` を足すだけ（空なら書かない）。既存セーブはそのまま読め、再保存でバイト一致する。

検証条件（Owner指定）: CI成功、flutter test、analyze指摘なし、1000シード経済検証で合格4件維持、既存セーブが読めること、360×800。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。Flutter導入はOwner許可済み。

---

## Owner決定（2026-12-18）— パワプロ・ファイプロ風 第3弾（社員エディットと観戦モード）

Owner決定（2026-12-18）。パワプロ・ファイプロ風の3分割の第3弾（最終）。実施はDraft PR（ブランチ `claude/trusting-johnson-jaa7vf`、起点は `main`＝第1弾 #305・第2弾 #306 マージ済み、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_EDITOR-WATCH_Result.md`。

1. **社員エディット**：名前・顔・性格・能力を自分で決められる。入口は社員タブ見出し右のアイコン。名前・顔・性格は無料で何度でも、能力は1人1回、8つの能力に8点を配る（平均的な社員と同じ合計）。
2. **観戦モード**：ドット絵のオフィスで社員が動く。面談の提案中の人は面談室へ、参画中の人は客先で納品し、売上の数字が1か月ぶん積み上がる。注目の人の札・記録・一時停止・速さ（×1/×2/×4）。表示専用でゲームの状態は変えない。
3. **経済は変えない**：エディットは選ばなければ何も起きない。戦略ボットは使わないため、1000シードの数値は第2弾と同じ。
4. **セーブ**：任意項目 `editor` を足すだけ（空なら書かない）。名前の変更は社員・応募者・契約の名前を書き換える。既存セーブはそのまま読め、再保存でバイト一致する。

検証条件（Owner指定）: CI成功、flutter test、analyze指摘なし、1000シード経済検証で合格4件維持、既存セーブが読めること、360×800。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。Flutter導入はOwner許可済み。

---

## Owner決定（2026-12-18）— トラブルイベント

Owner決定（2026-12-18）。社員のトラブルを月次の判断待ちに出す。実施はDraft PR（ブランチ `claude/blissful-cray-g7acva`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_TROUBLE-EVENTS_Result.md`。

1. **種類**：セキュリティインシデント（情報漏洩・端末紛失）、酒のトラブル（失言・遅刻欠勤）、金銭トラブル（前借り相談・借金差し押さえ・客先貸し借り）、勤怠不良、客先トラブル、副業バレ、SNS炎上。
2. **対応**：選択肢で対応を決める。セキュリティは対応に行動とお金を使い、信頼度と評判の低下を抑える。酒は「注意する／飲み会を控える／放置する」。金銭は「立て替えか本人任せか」。
3. **発生率**：素行・勤怠が低い人ほど起きやすいが、全体の頻度は低め。セキュリティ研修で発生率と被害が下がる。
4. **信頼度**：対応を誤ると取引先の信頼度が底まで落ち、その取引先の参画メンバー全員が契約終了になりうる。ただし対応すれば防げる形にする。

検証条件（Owner指定）: CI成功、flutter test、analyze指摘なし、1000シード経済検証で合格4件維持、既存セーブが読めること、360×800。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。Flutter導入はOwner許可済み。

---

## Owner決定（2026-12-18）— 採用面談のミニゲーム化

Owner決定（2026-12-18）。履歴書を見て面接を始めると応募者の顔と質問が出て、聞き方を選ぶたびに手応えゲージと応募者の表情・一言が変わる。実施はDraft PR（ブランチ `claude/eloquent-curie-8qbij3`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_HIRING-INTERVIEW-GAME_Result.md`。

1. **質問は3問**：①技術の確認 ②人柄や働き方 ③給与の希望。それぞれ3つの聞き方から選ぶ。営業の応募者も同じ形（①は営業経験）。
2. **聞き方の効果**：選んだ聞き方が応募者に合うかで、社交性・向上心などのパラメータと給与交渉の余地が少し分かる。合わないと本音を聞き出せず、情報が少ないまま提示になる。
3. **採用の提示**：最後に提示へ進み、提示額ごとに成功率（高／中／低）と理由が出る。本音を聞けていない提示は「見立て」と明示する。
4. **面接は行動1のまま**：行動を使うのは最初の1問に答えたときの1回だけ。途中で閉じても続きから再開できる。

検証条件（Owner指定）: CI成功、flutter test、analyze指摘なし、1000シード経済検証で合格4件維持、既存セーブが読めること、360×800。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。Flutter導入はOwner許可済み。

---

## Owner決定（2026-12-18）— 撤退・契約終了・相談イベント

Owner決定（2026-12-18）。参画中の社員の契約を自分で終わらせる手段と、満足度が下がった社員からの相談を判断待ちに出す。実施はDraft PR（ブランチ `claude/withdrawal-consultation`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_WITHDRAWAL-CONSULTATION_Result.md`。

1. **契約を延長しない**：参画中の社員カードから選べ、契約満了で終了し待機に戻る。
2. **途中撤退**：取引先との関係・会社の評判が下がる。
3. **相談**：満足度が低い人や案件が合わない人から「現場を抜けたい」「会社を辞めたい」相談が判断待ちに出る。
4. **対応**：「話を聞く（行動1）」で理由が分かり、現場変更・研修・昇給で引き留める。「そのまま続けるよう伝える」は満足度低下・退職予兆、「退職を受け入れる」は退職。相談の放置・無理な継続は退職予兆へつながる。
5. **即日退職・退職代行（追加設計）**：相談の放置や満足度の極端な低下で発生し、参画中なら取引先の信頼度が大きく下がる。代替要員の確保（行動を使って待機社員やBPを当てる）で低下を抑えられ、当てられないと契約終了。信頼度が底まで落ちるとその取引先の参画メンバー全員が契約終了。頻度は低く、相談の段階で防げる形にし、防げない理不尽な即日退職にはしない。

検証条件（Owner指定）: CI成功、flutter test全件、analyze指摘なし、1000シード経済検証で合格4件維持、既存セーブが読めること、360×800。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。

---

## Owner決定（2026-12-17）— ホームのオフィスのちびキャラ

Owner決定（2026-12-17）。社員は顔アイコンではなくデフォルメしたキャラクター（2頭身ちびキャラ、机に座る全身）にする。実施はDraft PR #287（ブランチ `claude/office-chibi`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_OFFICE-CHIBI_Result.md`。

1. ホームのオフィス絵で社員をちびキャラの絵で机に座らせる。総務（ひより）・営業担当も顔のある絵にする。
2. 人数が増えたら小さくして並べ、名札は姓だけ、状態は縁取りの色、吹き出しと「！」は判断待ちの人だけ。
3. オフィス段階で部屋の広さと机の数が変わる現行表示を維持し、空白が大きくならない構図にする。
4. 顔アイコンは社員カード・ミッション・履歴書など小さい表示では従来どおり。ホームのオフィスだけちびキャラにする。
5. 素材が足りない分（営業担当等）は同じ画風で補う。

検証条件（Owner指定）: flutter test全件、analyze指摘なし、1000シード経済検証で合格4件維持、360×800スクロールなし（3人・6人・10人の盤面）、CI成功。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。

---

## Owner決定（2026-12-16）— 社員パラメータと配置転換

Owner決定（2026-12-16）。社員ごとの違いと向き不向きを、少しずつ分かるパラメータと配置転換で出す。実施はDraft PR #286（ブランチ `claude/employee-params`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_EMPLOYEE-PARAMS_Result.md`。

1. **パラメータ11種**：技術力（開発／インフラ／運用・保守）、交渉力、社交性、忍耐力、健康、勤怠、素行、提案力、向上心。
2. **最初は「？」**：採用面接で技術力の一部と社交性がうっすら、面談同席で社交性・提案力、参画1か月でその案件種類の技術力、1on1で忍耐力・向上心・本音（エンジニアが嫌かどうか）、健康・勤怠・素行は問題が起きた時に分かる。全部が見えることはない。
3. **見せ方**：判明した値は数字でなく高／中／低の帯＋一言。「力」の数値は出さない。提案可否と不足は経験年数・技術と案件条件の差で示す現行表示を維持する。
4. **案件面談**：案件種類の技術力と求める値の差が主因。社交性が高いと差を一部埋め、提案力はリード／チーム案件で効く。同席で社交性の不足を補え、営業担当がいると交渉力が効く。満足度30未満・勤怠問題で下がる。結果で「何が効いたか」を1行開示する。
5. **配置転換（エンジニア→営業のみ）**：本人がエンジニアを嫌がっている（1on1で判明）か、技術力が伸び悩み社交性・交渉力が高い場合。給与はそのまま、営業担当として行動+2の対象、単価交渉・面談同席の効きは交渉力で変わる。望まない転換は満足度が大きく下がり退職予兆、望んでいる場合は満足度が上がる。
6. **画面**：履歴書にはパラメータ11種を出さない。社員カードは360×800でスクロールなしを維持し、未判明を並べて文字だらけにしない。

検証条件（Owner指定）: flutter test全件、analyze指摘なし、1000シード経済検証で合格4件維持、360×800スクロールなし、CI成功、既存セーブが読めること。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。

---

## Owner決定（2026-12-16）— オフィス4段階

Owner決定（2026-12-16）。会社が育つ実感をオフィスの広さ・人数・家賃・移転で出す。実施はDraft PR #285（ブランチ `claude/office-stages`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_OFFICE-STAGES_Result.md`。

1. **段階1 ワンルーム**：最大5人、家賃8万円、開始時。
2. **段階2 小さなオフィス**：最大8人、家賃18万円、移転費用64万円（敷金36万＋礼金18万＋引っ越し10万）。
3. **段階3 駅前オフィス**：最大12人、家賃32万円、移転費用111万円（敷金64万＋礼金32万＋引っ越し15万）。
4. **段階4 ビル1フロア**：最大20人、家賃55万円、移転費用190万円（敷金110万＋礼金55万＋引っ越し25万）。
5. 敷金は年度末評価で資産として数える。家賃は現行の固定費の置き換えで二重計上しない。
6. 人数が最大を超える採用はできない。移転は任意のタイミングで山場カード＋判断シートから選び、移転した月は行動を1回使う。
7. グレード効果：応募増、満足度の下限上昇、客先信頼の上昇で上位帯に入りやすくなる。
8. ホームのオフィスの絵は段階と人数で広がり・机の数が変わる。人数が増えたら顔を小さく、名札は姓だけ、状態は顔の色の縁取り、吹き出しと「！」は判断待ちの人だけ。

検証条件（Owner指定）: flutter test全件、analyze指摘なし、1000シード経済検証で合格4件維持（移転の山を含めて）、360×800スクロールなし、CI成功。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。

---

## Owner決定（2026-12-20）— 人・物語・節目（私生活エピソード・客先担当者・節目演出）と営業の複数採用

Owner決定（2026-12-20）。面白さのための「人・物語・節目」3件と、追加決定の営業の複数採用・能力幅。実施はDraft PR #318（ブランチ `claude/serene-goldberg-2oowh5`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_PEOPLE-STORY-MILESTONES_Result.md`。

1. **社員の私生活エピソード**：結婚・出産・資格取得・マイホーム（良い話）、実家へ帰る・親の介護・趣味の副業・配偶者の転勤（困る話）。対応（お祝い金／休みを認める／何もしない）で満足度と退職予兆が変わる。同じ人は6か月あけ、1か月最大1件。
2. **客先担当者との関係**：取引先ごとに担当者（名前・顔は既存素材）。関係値（接待＝行動1＋費用、帰社日）が上がると面談の見込み・単価交渉が有利。担当が異動すると関係は振り出しに戻る。
3. **節目演出**：通算100人月・創業1年・社員10人・企業価値の節目で小演出（ひよりの言葉＋社員の顔＋数字）。年末の忘年会は社員の本音が1人1行。数字（お金・満足度）は動かさない。
4. **営業の複数採用（追加決定）**：求人で職種（エンジニア／営業）を選ぶ。営業の応募者は月給18万〜40万円と能力（交渉力・社交性・提案力）に幅があり、履歴書で月給・経歴、面接で能力が分かる。能力が高いほど月の行動・開拓速度・単価交渉・担当者との関係に効く。営業は全体（採用＋配置転換）で3人まで、2人目以降は効きが逓減。月給22万円・行動+2は「標準的な営業」の目安として残す。

検証条件（Owner指定）: flutter analyze・flutter test全件、1000シード経済検証で合格4件維持（エピソード・接待・採用の仕方が常に最適にならない）、セーブ互換、360×800でスクロールなし。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。

---

## Owner決定（2026-12-20）— 外国籍エンジニアの仕組み

Owner決定（2026-12-20）。応募者の国籍が経営判断に効くようにする。実施はDraft PR #327（ブランチ `claude/hopeful-cray-z4whdd`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_FOREIGN-ENGINEERS_Result.md`。

1. 応募者の約22%が外国籍。日本語レベル（N5〜N1相当）が履歴書に出る。同じ経験なら希望給与がやや低い（×0.92）。能力は国籍では決まらない。
2. 案件に日本語の要件（客先常駐・官公庁・金融は高く、開発中心・リモートは低い）。足りないと面談が不利になり、理由が1行で分かる。英語が得意な人はグローバル案件で有利。
3. 日本語研修（費用＋行動1、数か月）でレベルが上がり、求める日本語が高い案件に出せる。
4. 在留資格の更新が数年おきに強制イベントで出る（手続き費用＋行動1）。忘れると期限の月の締めで参画が止まり、再申請（費用が重い）するまで案件に出せない。
5. 帰国・母国での転職の予兆。満足度が高いと起きにくく、1on1で察知できる（放置すると退職の予兆→帰国）。
6. 「いつも外国籍を採る」「いつも採らない」のどちらも最適にならないことを1000シード経済検証（合格4件維持）で確認する。

---

## Owner決定（2026-12-20）— 組織編成

- 社員6人から組織編成が開く。グループは職種で分ける（開発部／営業部／総務部）。リーダーは同じ職種から選び、1グループ1人。
- 称号は人数で開く（課＝主任・課長、部＝部長、本部＝本部長）。小さい職種は課のまま、またはリーダーなしでよい。全職種に部を強制しない。
- リーダー適性はパラメータから決まり、面談・1on1・参画で段階的に見える。適性が高いと満足度・定着・面談通過・分野経験共有（開発）、営業成績・開拓（営業）、制度・帰社日・満足度の下支え（総務）が効く。低適性・過大人数は満足度低下・負荷・休職・退職予兆。
- リーダー手当は額を選べる。昇進・降格・解散は意思決定。降格は大きく下がり、1on1で理由を説明すると軽減。
- 組織図は1画面（360×800・スクロールなし）。
- 「作る」「作らない」のどちらかが常に最適にならないことを1000シードで確認する。経済シミュ1段目の合格4件は維持。
- 実装結果: `docs/reports/SES_ORGANIZATION_Result.md`

## Owner決定（2026-12-20）— 業界ニュース

Owner決定（2026-12-20）。月の始まりに業界ニュースを1件出し、単価・案件数・応募者数・分野の需要に数か月影響する。実施はDraft PR #323（ブランチ `claude/serene-mayer-nas65k`、main起点、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_INDUSTRY-NEWS_Result.md`。

1. 5月から毎月1件（4月は出さない）。見出し＋一言のみ。景気の波・技術ブーム・法改正・大手の採用強化など12種（良い6・悪い6）。2か月ごとに良い1・悪い1を並べ、1年で5対5。
2. 影響は2〜4か月続き、ホームに「あとNか月」を出す。単価・案件数・応募者数・客先の通りやすさ（面談・契約更新・単価交渉）が、全体または分野の取引先だけで動く。
3. 悪いニュースは「対応する」（5万円・その月の締めで払う・行動は使わない）で、案件数の減りを防ぎ、面談・更新の通りにくさと応募の落ち込みを半分にできる。単価の動きは市況なので防げない。
4. ホームに今のニュースと影響を1行で常駐表示（360×800スクロールなし）。押すと続いているニュースの一覧と対応。
5. 常に同じ分野・同じ戦略が最適にならないことを、1000シード経済検証（合格4件維持）で確認する。

---

## Owner決定（2026-12-21）— 受託案件

Owner決定（2026-12-21）。自社開発（別セッション）とは別物の、取引先から受ける一括請負の開発案件を追加する。納品できれば一括で大きな利益と信頼度、遅延・炎上すれば違約金と評判低下。実施はDraft PR #340（ブランチ `claude/zealous-rubin-m7o8bj`、未マージ、Draft解除なし、PR #280は取り込まない）、結果は `docs/reports/SES_CONTRACT-WORK_Result.md`。

1. 解放: エンジニア5名以上、または信頼度が「信頼」になった取引先がある。オファーは信頼度40以上の取引先から時々届き、金額・納期・必要人数が見える。同時に1件まで。
2. 担当を割り当てて数か月開発する（担当はそのあいだSESの案件に出せない）。進捗が遅れたら残業・増員・納期交渉を判断する（答えなければ「このまま進める」）。
3. 納品: 報酬を納期の翌月の締めで入金、取引先の信頼度と評判が上がる。失敗: 違約金、信頼度と評判が下がる。
4. 判断は急がない（オファーはその月かぎり）。入口はホームの判断待ちと設定のカード。お金は専用の台帳で締めに精算し、お金の内訳に項目「受託」を追加。
5. 受ける／断るのどちらも常には最適にならないことを1000シード経済検証（合格4件維持）で確認する。

---

## Owner決定（2026-12-20）— Pマーク／ISMS取得

Owner決定（2026-12-20）。取引先の信頼・直契約・情報漏洩に効く任意の投資として「Pマーク（プライバシーマーク）」と、2年目以降の上位版「ISMS（ISO27001）」を追加する。実施はDraft PR #315（ブランチ `claude/peaceful-sagan-92enja`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_PRIVACY-CERT_Result.md`。

1. Pマーク: 申請50万円・審査3か月（審査中は毎月の行動-1）・取得後は年15万円。ISMS: 150万円・審査6か月・年40万円、2年目以降でPマーク取得済みが前提。
2. 効果: 客先の信頼、上位の単価帯・直契約に入りやすい、情報漏洩系トラブルの発生率と被害の低下、応募者の増加。
3. ホームの壁に額縁（取得済み／審査中）、会計タブに取得状況を表示。
4. 導線: エンジニア3名以上または7月以降に判断イベントとして1回提示。以後は営業タブ・設定・壁の額縁からいつでも申請できる。費用・期間・効果は選ぶ前に明記する。
5. 取る／取らないのどちらも成立し、常に取るのが最適にならないことを1000シード経済検証（合格4件維持）で確認する。

---

## Owner決定（2026-12-17）— お金の見込み統一

Owner決定（2026-12-17）。初見テストプレイ（4〜9月）で最大の指摘「お金の見込みと結果が合わない」への対応。実施はDraft PR #284（ブランチ `claude/money-outlook-unify`、未マージ、PR #280は取り込まない）、結果は `docs/reports/SES_MONEY-OUTLOOK_Result.md`。

1. 見込み計算を1か所に統一し、ホーム・内訳シート・会計タブで同じ数字と内訳（入金・人件費・家賃・その他）を出す。
2. 入金は翌月のまま、「今月入るお金」と「来月入るお金」を分け、誰の分がいくらか分かる形にする。
3. ホーム上部の現金ピルを押すと内訳シートが開く。
4. 会計タブは同じ内訳をグラフと大きな数字で表示する。
5. 月末の経営結果は見込み／実績／差の内訳と、ずれた理由1行を示す。
6. 「黒字／赤字」の表示は現金の増減と矛盾しない形にする。
7. 数字は大きく・ラベルは小さく・説明文は原則1行まで。360×800でスクロールなし。

検証条件（Owner指定）: flutter test全件、analyze指摘なし、1000シード経済検証で合格4件維持、360×800確認、CI成功。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。

---

## Owner決定（2026-12-16）— 序盤の選択肢を絞る

Owner決定（2026-12-16、すべて確定）。序盤（4月〜）に出す選択肢を絞り、1つずつ開いていく形にする。実施はDraft PR（ブランチ `claude/early-choices-narrow`、未マージ）、結果は `docs/reports/SES_EARLY-CHOICES_Result.md`。

1. **4月は取引先1社・案件2件**（高単価だが厳しい／低めだが通りやすい）。提案できるのは佐藤健だけ。落ちたら理由1行＋同月にもう1件へ提案し直せる。佐藤参画で鈴木葵の提案と新規開拓が開く。研修・募集は4月に出さない。
2. **初期社員は2人とも提案可能。** 佐藤は安定して通りやすく、鈴木は給与が安いぶん通りにくいが伸びしろあり。
3. **取引先の信頼度は3段階**（初取引→顔なじみ→信頼）。参画で顔なじみ（案件+1件）、契約更新で信頼（高単価案件）。新規開拓はタイプ選択（通りやすいが低単価／高単価だが厳しい／人数で大きな案件）＋進捗がたまると完了。営業担当で早く進む。
4. **募集は2人とも参画したら開く。** 応募者0〜3人で来ない月もある。履歴書は顔・名前・エンジニア歴・技術と経験年数・希望給与・人柄1行。面談（行動1）で人柄と給与交渉の余地が分かる。面接しない応募者は翌月まで残り、その後は他社へ。採用決定者は翌月入社。
5. **「力／技術力」の数値は出さない。** 経験・技術と案件条件の差で示す。研修は効果を具体化（対象技術の経験不足を1年分埋める、満足度少し上昇）し、面談で落ちた時や待機が続いた時に開く。
6. **ホームはオフィスの絵が主役。** 今月のミッション1件、説明カードなし。360×800スクロールなし。

検証条件（Owner指定）: flutter test全件、1000シード経済検証で合格4件維持、360×800確認、CI成功。Draft PRで作成しマージしない。仕様外で決めた点はPR本文に明記する。

---

## Owner決定（2026-12-15）— Public Demo本編宣言と経済構造の再設計

Owner決定（2026-12-15、すべて確定）。この節が以降の再設計作業の正本であり、ピザ屋さん（別ライン）と並行して進める。

1. **年度末評価は企業価値に変える。** 企業価値＝純資金＋参画粗利×6×定着係数−待機コスト。称号はS 1500万円以上／A 1200万円以上／B 900万円以上／C 600万円以上／D それ未満。定着係数は平均満足度70以上＝1.0、50〜69＝0.85、50未満＝0.7。
2. **5月に創業融資300万円を1回だけ選べる。** 11月から月10万円返済、利息なし。
3. **1ターン＝1か月を維持する。週単位への改修案は取り下げる。Public Demoを本編と宣言する。** 以後、Public Demo（4月→翌3月の1年度）を「デモ」ではなく本編として扱い、週単位ターンへの作り替えは行わない。
4. **創業メンバーも退職しうる。**（第2段階で実装）
5. **絵は約25枚新規。**（第3段階で実装）

### 段階

| 段階 | 範囲 | 状態 |
|---|---|---|
| 第1段階「経済構造の判定」 | 案件単価帯（入門45〜55万／標準60〜75万 Lv2以上／上位75〜90万 Lv3以上かつ同客先稼働者ありorエンジニア5名以上／リード80〜90万×2名 Lv4＋1名・9月〜／チーム85〜95万×3名 Lv4含む3名・10月公募）、人件費＝給与×1.15、創業融資と返済、企業価値・称号・定着係数と会計の評価見込み、戦略別シード検証。リード・チームは定義と判定まで | 完了 — PR #270（2026-12-15 mainへマージ、merge commit `1fcb9fb`） |
| 第2段階「判断の密度」 | 契約期限（3か月標準・6か月安定案件）と更新（同条件／+5万円交渉／終了、成否は客先関係と満足度）、満足度→退職予兆→退職（予兆から2か月猶予・1on1で引き止め・創業メンバー含む・1年目最大1名）、9月リード案件・10月チーム案件の受注導線（入場条件必須）、手番の正本（月3回＋営業担当で+2、繰り越しなし、営業提案／面談同席／採用面接／1on1／単価交渉で消費）と営業担当（1名）、採用通年化と季節変動、候補者アーキタイプ6名。常駐フレームUI・山場演出・絵は第3段階 | Draft PR #271（本エントリ、未マージ） |
| 第3段階 | 絵 約25枚 | 未着手 |

第1段階の合格条件（Owner指定）: 平均企業価値が 成長＋融資＞標準＞慎重、成長＋融資の完走率60〜85%、慎重策がSを取れない、判断ミス多めの戦略が最下位。満たさない場合に限り、単価帯・給与・称号閾値を上記レンジ内で調整してよい。構造（上記5件）は変えない。結果は `docs/reports/SES_ECONOMY-REDESIGN_Stage1_Result.md`。

---

## Current execution order

**HOME Freeze → #167 Late Game Phase 1 → Year-End Phase 1 → Active Project Visibility Phase 1 → Employee UI Phase 1 → Sales UI Phase 1 → Accounting UI Phase 1 → NON-HOME Visual Fresh Audit → Employee Visual Complete → Sales Visual Complete → Accounting Visual Complete → Menu Visual Complete → 5-tab Visual Review → April→March human replay → 後半強化 → 成長実感 → 月次結果 → 戦略性 → バランス → Public Demo仕上げ**

**Employee UI Phase 1 / Sales UI Phase 1は「information architecture complete」（4段階の情報階層への再設計が完了した状態）であり、「Visual Complete」（配色・カード形状・アイコン・タイポグラフィ等が
`docs/design/SES_NON-HOME-UI_VISUAL-SSOT.md`のCanonical Visual Referenceに整合した状態）ではない。** Visual Complete化は下記Employee Visual Complete / Sales Visual Completeで別途行う。

Issue番号順に機械的に実装しない。実プレイ結果を根拠に、First Fun Yearを最も改善するものを選ぶ。

### HOME Freeze（2026-09-06）

**HOME One-Screen Final Fit が PR #184のマージ・main CI・実機確認まで完了し、HOMEをFreezeする。** HOMEの追加レイアウト変更は禁止。HOME完成を前提としていたP0「進行中HOME UI改修を完成」系列のタスクは、HOME自体の変更としては完全終了。Employee UI Phase 1（Active Project Visibility Phase 1を前提コンポーネントとして統合済み）、Sales UI Phase 1、Accounting UI Phase 1は、HOMEへの先取りを禁止したまま、それぞれ社員タブ・営業タブ・会計タブ側の独立実装として引き続き有効（下記の次順序を参照）。

### Prioritized backlog and AI processing-time budget

処理時間は調査・実装・関連テスト・結果報告作成を含む概算。CI待ち時間は含めない。

次順序（2026-09-07時点、詳細はUpdate history）:

1. ~~**#167 Late Game Phase 1**~~ — 完了。8月〜2月の「創業エンジニアのフォロー判断」実装。
2. ~~**Year-End Phase 1**~~ — 完了。年度末の振り返り演出。
3. ~~**Active Project Visibility Phase 1**~~ — 完了。参画中社員の案件状態を社員タブから可視化。
4. ~~**Employee UI Phase 1**~~ — 完了（information architecture complete、Visual Completeではない）。社員タブを「社員一覧・現在状態 → 今やるべき社員アクション → 参画中案件（Active Project Visibility Phase 1を統合） → 成長・SkillSheet・研修」の4段階へ再設計。stale「翌月参画予定」の社員タブ側の残差も解消（会計側の「空の○月開始結果」はPOST-HOME-FREEZE Small-UX-Fixで既に解消済み）。
5. ~~**Sales UI Phase 1**~~ — 完了（information architecture complete、Visual Completeではない）。営業タブを「現在の営業・採用状況 → 今やるべき営業アクション → 採用・候補者進捗 → 案件・参画/継続状況」の4段階へ再設計。
6. ~~**Accounting UI Phase 1**~~ — 完了。会計タブを「現在の資金状態 → 今月の収支 → 将来の資金予測・リスク → 今月必要な経営判断 → 月次結果/Year-End」の5段階へ再設計。支出サマリー見出しの真実性修正（Fresh Audit相当）も実施。
7. **NON-HOME Visual Fresh Audit** — `docs/design/SES_NON-HOME-UI_VISUAL-SSOT.md`のCanonical Visual Reference（7枚）を基準に、Employee/Sales/Accounting/Menuの現行実装とのギャップを棚卸しする監査。
8. **Employee Visual Complete** — Employee UI Phase 1のIAを維持したまま、Visual SSOTに配色・カード形状・アイコン・タイポグラフィを整合させる。
9. **Sales Visual Complete** — Sales UI Phase 1のIAを維持したまま、Visual SSOTに整合させる。
10. **Accounting Visual Complete** — Accounting UI Phase 1のIAを維持したまま、Visual SSOTに整合させる。
11. **Menu Visual Complete** — メニュータブをVisual SSOTに整合させる。
12. **5-tab Visual Review** — HOME Freezeを維持したまま、5タブ全体で視覚的一貫性を最終確認する。
13. **April→March human replay** — 上記反映後の年間通しプレイ監査。

**#148の追加production実装は次P0として扱わない。** #183（CI高速化）はdev-efficiency用の別ラインとして記録し、gameplayより前へ出さない。

| Priority | Task | Claude Code / Codex目安 | Outcome |
|---|---|---:|---|
| P0 | ~~進行中HOME UI改修を完成~~ — **完了・HOME Freeze**（HOME Final Density + Final Polish + One-Screen Final Fit, PR #180/#184。詳細はUpdate history） | 実績: 完了 | HOMEで会社状況・推奨行動・KPI・次の行動を理解できる — 達成済み。HOMEへの追加レイアウト変更は禁止 |
| P0 | #167 Late Game Phase 1 | 実績: 完了 | 8月〜2月の「創業エンジニアのフォロー判断」— 詳細はUpdate history |
| P0 | Year-End Phase 1 | 実績: 完了（本エントリ） | 年度末の振り返り演出（会計タブ「第1期終了」強化） — 詳細はUpdate history |
| P0 | ~~Active Project Visibility Phase 1~~ | 実績: 完了 | 参画中社員の案件状態（engineerName/projectName/deliveryPressure/budgetHealth）を社員タブから可視化 — 詳細はUpdate history |
| P0 | ~~Employee UI Phase 1~~ | 実績: 完了 | 社員タブを4段階の情報階層へ再設計、stale「翌月参画予定」の社員タブ側を解消 — **information architecture complete、Visual Completeではない**。詳細はUpdate history |
| P0 | ~~Sales UI Phase 1~~ | 実績: 完了 | 営業タブを「現在の営業・採用状況 → 今やるべき営業アクション → 採用・候補者進捗 → 案件・参画/継続状況」の4段階へ再設計 — **information architecture complete、Visual Completeではない**。詳細はUpdate history |
| P0 | ~~Accounting UI Phase 1~~ | 実績: 完了 | 会計タブを「現在の資金状態 → 今月の収支 → 将来の資金予測・リスク → 今月必要な経営判断 → 月次結果/Year-End」の5段階へ再設計、支出サマリー見出しの真実性修正 — 詳細はUpdate history |
| P0 | NON-HOME Visual Fresh Audit | 1〜2h | `docs/design/SES_NON-HOME-UI_VISUAL-SSOT.md`のCanonical Visual Reference（7枚）と現行実装のギャップを棚卸し |
| P0 | Employee Visual Complete | 目安未確定 / 分割検討 | Employee UI Phase 1のIAを維持しVisual SSOTへ整合（HOMEへの先取り禁止） |
| P0 | Sales Visual Complete | 目安未確定 / 分割検討 | Sales UI Phase 1のIAを維持しVisual SSOTへ整合（HOMEへの先取り禁止） |
| P0 | Accounting Visual Complete | 目安未確定 / 分割検討 | Accounting UI Phase 1のIAを維持しVisual SSOTへ整合（HOMEへの先取り禁止） |
| P0 | Menu Visual Complete | 目安未確定 / 分割検討 | メニュータブをVisual SSOTへ整合 |
| P0 | 5-tab Visual Review | 1〜2h | HOME Freezeを維持したまま5タブ全体の視覚的一貫性を最終確認 |
| P0 | 4月→翌3月 First Fun Year通しプレイ（human replay） | 1〜2h | 上記反映後、年間完走可否・退屈な期間・重大問題を実プレイで再特定 |
| P0 | 年間進行Blocker修正 | 1件0.5〜3h | 月送り不能、二重処理、セーブ破壊等を除去 |
| P1 | 9月〜2月コンテンツ強化（#167 Phase 1以降の追加分） | 4〜8h / 分割必須 | 年度後半にも判断・イベント・変化がさらに発生 |
| P1 | 会社の成長実感強化 | 3〜6h | 社員・売上・資金・オフィス等から成長を実感 |
| P1 | 月次結果・経営フィードバック改善 | 2〜4h | 前月比・収支理由・危険要因が次の判断につながる |
| P1 | 年度末結果・年間評価強化 | 2〜4h | 一年間の成果を振り返り、年度完走に意味が生まれる |
| P2 | 経営判断のリスク/リターン強化 | 5〜10h / 分割必須 | 安全策・成長策など経営方針によるプレイ差が生まれる |
| P2 | 採用・社員マネジメント強化 | 5〜10h / 分割必須 | 採用・給与・昇給・定着が一連の経営判断になる |
| P2 | 営業・案件選択の戦略性強化 | 4〜8h | 適性・成功率・Trust等を考えて案件を選べる |
| P2 | 資金繰り表示改善 | 2〜4h | 将来入金・支出・資金ショートを予測しやすくなる |
| P2 | ナビゲーター支援強化 | 2〜5h | 状況別の危険・チャンス・推奨行動を案内 |
| P3 | 年間バランス調整 | 4〜10h / 反復 | 難易度と戦略ごとの生存・成長バランスを改善 |
| P3 | 重要イベント演出強化 | 2〜5h | 初契約・黒字化・社員増加等に達成感が生まれる |
| P3 | Public Demo UX仕上げ | 3〜6h | 初見でも基本ループを理解できる |
| P3 | 重大経路E2E整備 | 3〜8h | First Fun Yearを壊す重大Regressionを自動検出 |
| P4 | リファラル採用 | 4〜8h | 社員紹介という採用ルートを追加 |
| P4 | 雇用形態拡張 | 8〜16h | 正社員・契約社員・個人事業主等を使い分ける |
| P4 | 部署・役職システム | 8〜16h | 成長に応じて組織・役職を構築 |
| P4 | 労務・制度コンテンツ | 10〜20h+ | 社保・36協定・休職・退職代行・士業等を経営要素化 |
| P4 | SNS/HP/ISMS/Pマーク等 | 5〜10h | ブランド・認証投資を営業・採用へ接続 |

P4の拡張仕様はFirst Fun Yearの基本ループが成立するまで原則着手しない。

---

## AI task sizing / usage-window policy

5時間制限で実装途中のまま停止することを避けるため、AI作業量そのものを計画単位として扱う。

- **〜2h:** 1タスクで実行可能。
- **2〜3h:** 推奨サイズ。Claude Code / Codexの標準実装単位。
- **3〜5h:** 原則2タスクへ分割を検討。
- **5h超:** 必ずPhase分割する。設計・Domain・UI・テスト等に分ける。
- **10h超:** 独立Issue/PR単位まで分割する。

利用枠が少ない時は新規大型実装を開始せず、監査・設計・レビュー・タスク分割を優先する。

---

## Development AI

当面のメイン実装AIは **Claude Code** とする。

ChatGPTは主に開発優先順位判断、Claude Code用プロンプト作成、Issue/PR整理、独立レビュー、実装結果評価に使用する。

Codexは独立監査、難しい原因調査、重要設計判断、必要に応じた実装に使う。同じproductionファイルをClaude CodeとCodexで同時変更しない。

## Model Selection

Claude Code / Codexへ作業を依頼するときは、その作業を安全に完遂できる**必要最低限のモデル**を選ぶ。高性能モデルを常用しない。

## Result Report

実装・調査・設計を依頼する際は、原則として結果報告Markdownを `docs/reports/` に出力する。

最低限記録するもの:

- STATUS
- BASE / HEAD
- 実施内容
- 変更ファイル
- テスト結果
- 未解決事項 / Known Issues
- commit SHA（commitした場合）
- PR / Merge Readiness（該当する場合）

---

## E2E Policy

E2E完全Greenを、すべてのゲーム開発を開始する条件にはしない。

### Blocking — 開発を止めて優先修正

- アプリが起動できない
- 通常操作で進行不能になる
- セーブデータを破壊する
- 4月→翌3月の年度完走を妨げる
- 主要ゲームフローそのものが成立しない
- productionの重大なregression

### Non-blocking — 記録してFirst Fun Year開発を継続

- 特定viewportだけのE2E不安定
- browser / CI環境固有の問題
- accessibility tree等、テスト環境由来と根拠を持って判断できる問題
- 特殊条件だけのテスト失敗で通常プレイを阻害しないもの
- flaky test

テスト削除・skip・retry増加・timeout増加だけでGreenへ見せかけない。

---


### Routine delivery gate

通常のPRからPagesデプロイまでを待たせないため、Fast CIは次の独立した必須ゲートを並列実行する。

- `flutter-validate`: `flutter analyze`、全Flutter test、Pagesと同一条件のWeb build
- `replay-unit`: lockfileを使うReplay ViewerのNode unit test
- `smoke-e2e`: 上記2ゲート後のChromium主要導線確認

Node依存はlockfileを維持したままnpmキャッシュ優先で取得する。失敗をskip/retry/timeout延長で隠さず、各ゲートは引き続きPages deployを止める。WebKit・年間通し・Recovery・多viewportはHeavy E2Eに分離する。

## Plan maintenance rule

この文書は会話時点のメモではなく、継続更新する正本である。

以下が起きたら更新する:

- タスク完了・中止・Block
- 優先順位変更
- AI処理時間見積りが大きく変化
- 新しいBlockerや実プレイ上の問題を発見
- First Fun Yearの完成条件・方向性を変更
- AI使い分け、モデル選択、E2E方針などの永続ルールを変更

Result Reportは履歴・証拠であり、この文書の代わりにはしない。変更後に複数の「current」文書を作らず、この正本を更新するか、明示的にsupersedeする。

---

## Relationship to existing documents

- `AGENTS.md` — この文書と `docs/DEVELOPMENT_PLAN.md` を作業前必読として直接参照する。
- `docs/DEVELOPMENT_PLAN.md` — phase/feature詳細の正本。この文書の優先方針で実行順を判断する。
- `docs/ai-knowledge/INDEX.md` — 技術的incident/pattern/decisionの索引。現在の開発優先順位の正本ではない。
- `docs/design/SES_NON-HOME-UI_VISUAL-SSOT.md` — Employee/Sales/Accounting/MenuのVisual（layout/情報階層/visual treatment/navigation target）正本。Canonical Visual Reference（7枚のPNG）の所在と、Reference/authoritative game stateの優先順位を定義する。HOMEはこのSSOTの対象外（Freeze維持）。
- `docs/reports/` — 実施結果と証拠。計画変更が必要なら結果報告だけで終わらせず、この文書も更新する。
- `docs/reports/SES_CORE-GAMEPLAY_Phase*_Result.md` — First Fun Year本体（HOME/Visual/April→March replay）とは別建てで並行進行するCORE-GAMEPLAY（Seeded RNG→Random Recruitment→Recruitment Interview→Random Projects…）施策系列の実施結果と証拠。この系列は各Phase自身のresult reportチェーンのみで追跡され、本文書の「Current execution order」「Prioritized backlog」には含めない（2026-09-08 Update history参照）。
- `docs/reports/SES_FIRST-FUN-QUARTER_*_Result.md` — 4月〜7月のPublic Demo core loop（HOME/採用/面談/営業）に対するAI Replay Audit系列（AI Replay Audit #1〜#3、PR #260〜#264）の実施結果と証拠。CORE-GAMEPLAYと同様、この系列も各Auditのresult reportチェーンで追跡し、本文書の「Current execution order」「Prioritized backlog」には含めない。2026-09-13 Update historyのエントリまで、この系列の完了はいずれも本文書へ同期されていなかった（Codex Broad Review, PR #264指摘）——同エントリ以降は各Audit完了時にここへも記録する。
- `docs/reports/SES_ECONOMY-REDESIGN_Stage1_Result.md` — Owner決定（2026-12-15）による経済構造の再設計・第1段階の実施結果とシード検証の証拠。段階の正本は本文書の「Owner決定（2026-12-15）」節。
- `docs/reports/SES_YEAR1-GUIDE_START-SCREEN_Result.md` — Owner決定（2026-12-17）「1年目のガイド（吹き出し＋光るボタン）と開始画面」の実施結果、360×800の盤面、仕様外で決めた点。
- `docs/reports/SES_HIRING-INTERVIEW-GAME_Result.md` — Owner決定（2026-12-18）「採用面談のミニゲーム化」の実施結果、1000シード検証、360×800の実測、仕様外で決めた点。
- `docs/reports/SES_WITHDRAWAL-CONSULTATION_Result.md` — Owner決定（2026-12-18）「撤退・契約終了・相談イベント」の実施結果、1000シード検証、360×800の判断シート、仕様外で決めた点。
- `docs/reports/SES_RANDOM-EVENTS-8_Result.md` — Owner決定（2026-12-17）「ランダムイベント残り8件」の実施結果、1000シード検証、360×800の実測、仕様外で決めた点。
- `docs/reports/SES_SKILL-SHEET-PADDING_Result.md` — Owner決定（2026-12-17）「スキルシートの『盛り』判断と小さい修正6点」の実施結果、1000シード検証、360×800の実測、仕様外で決めた点。
- `docs/reports/SES_OFFICE-CHIBI_Result.md` — Owner決定（2026-12-17）「ホームのオフィスのちびキャラ」の実施結果、360×800の盤面、仕様外で決めた点。
- `docs/reports/SES_EMPLOYEE-PARAMS_Result.md` — Owner決定（2026-12-16）「社員パラメータと配置転換」の実施結果、1000シード検証、仕様外で決めた点。
- `docs/reports/SES_EARLY-CHOICES_Result.md` — Owner決定（2026-12-16）「序盤の選択肢を絞る」の実施結果、1000シード検証、360×800の実測、仕様外で決めた点。
- `docs/reports/SES_ECONOMY-REDESIGN_Stage2_Result.md` — 同・第2段階「判断の密度」の実施結果、シード検証（営業担当あり／なし）、営業担当の調整数値と根拠、面談成功率の実測。
- `docs/reports/SES_FIRST-FUN-QUARTER_MISSION-ONBOARDING_Fresh-Audit.md` / `docs/design/SES_FIRST-FUN-QUARTER_MISSION-ONBOARDING_Implementation-Plan.md` / `docs/reports/SES_FIRST-FUN-QUARTER_MISSION-PHASE1_Result.md` — Public Demo Mission System（初心者オンボーディング）系列の監査・設計・各Phaseの実施結果。上記AI Replay Audit系列と同様、本文書の「Current execution order」「Prioritized backlog」には含めず、各Phase完了時にUpdate historyへ記録する。

## Update history

### 2026-12-21（Owner決定 — 帰社日と面談の形骸化対策 / governing plan sync）

1. **帰社日は前回設定を自動で継続**：決め方（強制・任意・オンライン併用・廃止）は最初の1回だけ判断として出し、以降は毎月自動で続く（強制の毎月判断は廃止）。やることも前回のものが続き、新入社員・退職者のいる月だけ選び直しが出る。変えたい時はホームの帰社日の札からシートを開く。
2. **効果差を緩める**：強制のリモート −4→−3、強制の連続上限3→2か月、分かる見込み 強制100→75・オンライン50→40・任意0→25、新人紹介 +3→+2、社内会議 +1→+2。
3. **面談の同席判断に意味を持たせる**：上位会社の担当にタイプ（話好き・本人重視・体制重視・技術重視・標準）、案件に厳しさ（易しい・標準・厳しい）を持たせ、同席／本人だけの効き方を変える。同席は必ず有利にならない。同席シートで向き不向きと理由を、面談中に合格ライン（60）と相手・案件の傾向を、結果で効いたことと客先判定の理由を開示する。
4. 経済は維持（1000シード：成長＋融資の完走率80.3%）。詳細: `docs/reports/SES_RETURN-DAY-INTERVIEW-ANTI-FORMALISM_Result.md`。

### 2026-12-20（Owner決定 — 月末の資金ショートは緊急融資かゲームオーバー / governing plan sync）

- 月末にマイナスなら、緊急融資（1プレイ1回・利息月2%・4か月返済・企業価値−150万円）かゲームオーバーを強制で選ぶ。融資後の次のマイナスは即ゲームオーバー。ゲームオーバー画面と融資の演出を追加。創業融資とは別枠。
- 1000シード経済検証（0〜2999）で合格4件を維持。詳細: `docs/reports/SES_CASH-SHORTAGE-RESCUE_Result.md`。

### 2026-12-20（Owner決定 — 判断は1件ずつイベントカードで処理 / テストプレイ改修 / governing plan sync）

- 判断が増えたときのホームは、一覧スクロールではなく「判断がN件あります」から1件ずつ（n/N件目）イベントカードで処理する。月末ボタンは常に固定。強制・月末までに必要な判断は月を進める前に1件ずつ処理（月末ではあとで不可）。
- 期限のある契約更新は判断キューの先頭。月末警告は「同条件で更新を申し込みます」、月末結果に更新の成否、まとめて同条件更新ボタン。
- 3月の経営結果の後は年度結果シート（1年の推移・企業価値・方針の振り返り）。月末結果の見込み列は自分の決定後の値、予想外のずれだけ赤、「その他」は名前で分ける。
- 開発メニューは公開版で隠す（debug または `--dart-define=SES_DEV_MENU=true` のみ）。設定にヘルプ・新しく始める・セーブ削除（確認つき）。
- 経済・バランス・セーブ形式は変更なし。詳細: `docs/reports/SES_UI-PLAYTEST-1220_Result.md`。

### 2026-12-19（Owner決定 — 序盤の提案と面談を強制イベントにする / governing plan sync）

- Owner決定（2026-12-19）: 最初の案件への提案と面談も強制イベントにする。4月の開始直後に「佐藤健をどちらの案件へ提案しますか？」を、選ぶまで閉じられない判断で出す。案件を選ぶとそのまま面談の判断（同席するか本人だけで受けるかだけ）へ進み、合否まで続く。2人目の提案・面談も初回扱いで強制、3人目以降は任意。序盤は「選ぶ→進む」の繰り返しにする。
- 実装: `lib/ui/public_demo/frame/public_demo_forced_sales.dart`。新しいセーブ項目は持たず、既存の記録（段階・最後の面談の点・案件の提案・稼働の履歴）から「提案されたことがあるか」を導く。ドメイン・経済は変えない（1000シード経済検証の出力は main と完全一致）。結果報告: `docs/reports/SES_FORCED-EARLY-SALES_Result.md`。

### 2026-12-18（Owner決定 — 撤退・契約終了・相談イベント / governing plan sync）

- Owner決定（2026-12-18）「契約を延長しない・途中撤退・社員からの相談（話を聞く／続けさせる／退職を受け入れる）」と追加設計「即日退職・退職代行と代替要員、信頼度の底割れ」を、main `4a6c259`（PR #295 マージ後）からDraft PRで実装（未マージ、PR #280は取り込まない）。
- 1000シード検証で合格4件維持（0〜2999の3群）。flutter test全件合格。main `4a6c259` のセーブがそのまま読める。仕様外で決めた点（相談が出る線と確率、引き留めの効き、即日退職の条件、信頼度の下げ幅など）は `docs/reports/SES_WITHDRAWAL-CONSULTATION_Result.md`。
- PR #295（単価交渉）は結果報告を残していないため、その内容はこの文書に記録していない。

### 2026-12-18（PR #291 の競合解消 — 帰社日・勤務形態のマージ後 / governing plan sync）

- PR #290（帰社日・案件の勤務形態・面談形式）が main にマージされた（`6b69a9b`）ため、Draft PR #291（ランダムイベント残り8件）に最新 main を取り込み、競合（戦略ボットのシード別固定値）を解消した。PR #280 は取り込まない。
- 夏の暑さの出社判定を、帰社日と同じ案件の勤務形態（`PublicDemoWorkStyle`）の「出社」につなぎ替えた（ハイブリッド・リモートは数えない）。1000シード検証をやり直し、合格4件維持（0〜2999の3群）。詳細は `docs/reports/SES_RANDOM-EVENTS-8_Result.md`。

### 2026-12-17（Owner決定 — ランダムイベント残り8件 / governing plan sync）

- Owner決定（2026-12-17）「季節ものと変数の多い8件を月1件のランダムイベントへ追加。良い／悪いを半々、悪いものは行動か金額で回避・軽減、季節を守る、損得を言葉で見せる」を、main `1d732be`（PR #289 マージ後）からDraft PRで実装（未マージ、PR #290・#280は取り込まない）。
- 1000シード検証で合格4件維持（0〜2999の3群）。flutter test全件合格。仕様外で決めた点（季節の月、出やすさの重み、倒産の確率と計上月、営業担当テストの基準変更など）は `docs/reports/SES_RANDOM-EVENTS-8_Result.md`。

### 2026-12-17（Owner決定 — スキルシートの「盛り」判断と小さい修正6点 / governing plan sync）

- Owner決定（2026-12-17）「提案シートに『そのまま出す／少し盛る（経験+1年）』の2択。リスクは単価の上振れより重くする」と小さい修正6点（オフィスの灰色帯、提案ボタンの発光、案内2/8、見送りの説明、営業担当の採用を応募者の面接・採用の提示に、提案〜合否の一本道）を、main `51e0fb8`（PR #288 マージ後）からDraft PR #289で実装（未マージ、PR #280は取り込まない）。
- 1000シード検証で合格4件維持、盛る方針はどれも盛らない方針より平均企業価値が低い。flutter test全件合格。仕様外で決めた点は `docs/reports/SES_SKILL-SHEET-PADDING_Result.md`。
- 追加指示（2026-12-17）: 面談ミニゲーム（3問・相手担当の顔つき吹き出し・営業の振る舞いの選択・社員のセリフ・手応えゲージと合否ライン）、同席のメリット・デメリット表示と選択ミスの減点（補足しすぎ、期待値の下げすぎで単価−5万、本人だけが向いている社員）、面談画面を絵と顔中心の大きなボタンに。同じDraft PR #289。1000シードで合格4件維持、「いつも同席」は最適にならない（成長＋融資は同席しない方が高い）。
- 追加指示の確認（2026-12-17）: 「本人だけで受ける」の一律−18ポイントを廃止し、詰まる質問1問ごとに−5（本人向きの社員は+4）に置き換え。客先面談は同席の有無で変わらないことを確認。同じDraft PR #289。

### 2026-12-17（Owner決定 — 1年目のガイドと開始画面 / governing plan sync）

- Owner決定（2026-12-17）「ガイドは吹き出し＋光るボタン」を、main `a059d1b`（PR #287 マージ後）からDraft PR #288で実装（未マージ、PR #280は取り込まない）。レイアウトレビューの優先度高5点・中4点も同じPRで反映。
- ガイドの進み具合はゲーム状態から読むだけでセーブ形式は不変。1000シード検証はmainと同じ値（合格4件維持）。flutter test全件合格。仕様外で決めた点は `docs/reports/SES_YEAR1-GUIDE_START-SCREEN_Result.md`。

### 2026-12-17（Owner決定 — ホームのオフィスのちびキャラ / governing plan sync）

- Owner決定（2026-12-17）5項目を本文書の「Owner決定（2026-12-17）— ホームのオフィスのちびキャラ」節に記録した。main `e21a7e9`（PR #286 マージ後）からDraft PR #287で実装（未マージ、PR #280は取り込まない）。
- ちびキャラ16枚（営業担当の早川は佐藤の色替えで補った）とホームのオフィス絵の席配置を追加。表示だけの変更で、1000シード検証はmainと同じ値（合格4件維持）。flutter test全件合格。仕様外で決めた点は `docs/reports/SES_OFFICE-CHIBI_Result.md`。

### 2026-12-17（Owner決定 — 社員パラメータと配置転換 / governing plan sync）

- Owner決定（2026-12-16）6項目を本文書の「Owner決定（2026-12-16）— 社員パラメータと配置転換」節に記録した。main `8bbf72b`（PR #285 マージ後）からDraft PR #286で実装（未マージ、PR #280は取り込まない）。
- パラメータ11種（値は (runSeed, 社員id) から決まり、セーブには分かったことだけを残す）、判明のきっかけ、案件面談の判定と「何が効いたか」1行、エンジニア→営業の配置転換を追加。既存セーブはそのまま読める。数値と仕様外で決めた点は `docs/reports/SES_EMPLOYEE-PARAMS_Result.md`。
- 1000シード検証は合格4件を維持（成長＋融資721万＞標準711万＞慎重582万、成長＋融資の完走率72.3%、慎重S 0%、判断ミス多め最下位94万）。シード315（成長＋融資が完走して企業価値マイナス、判断ミス多めは破綻）は、Owner決定（2026-12-17）によりシードごとの比較で破綻を完走したどの結果よりも悪いと数える形に設計目標テストを改めた（合計の比較は従来どおり破綻を0）。flutter test全件合格。

### 2026-12-17（Owner決定 — オフィス4段階 / governing plan sync）

- Owner決定（2026-12-16）8項目を本文書の「Owner決定（2026-12-16）— オフィス4段階」節に記録した。main `6b1b9ac`（PR #284 マージ後）からDraft PR #285で実装（未マージ、PR #280は取り込まない）。
- オフィス4段階（人数の上限・家賃・移転費用・敷金）、満員の月の山場カードと判断シート、グレード効果、段階と人数で変わるホームのオフィスの絵を追加。固定費5万円は家賃8万円に置き換えた（二重計上なし）。
- 1000シード検証は合格条件4件を維持（成長＋融資723万＞標準710万＞慎重581万、成長＋融資の完走率71.5%、慎重S 0%、判断ミス多め最下位93万）。家賃の上昇で全方針の企業価値が下がった。数値と仕様外で決めた点は `docs/reports/SES_OFFICE-STAGES_Result.md`。

### 2026-12-17（Owner決定 — お金の見込み統一 / governing plan sync）

- Owner決定7項目を本文書の「Owner決定（2026-12-17）」節に記録した。main `7baa734`（PR #283 マージ後）からDraft PR #284で実装（未マージ、PR #280は取り込まない）。
- 見込みは月末の締めを試しに回して作る方式に一本化し、ホーム上部の現金ピル→内訳シート、会計タブ、月末結果（見込み／実績／差・ずれた理由1行）が同じ数字を出す。黒字／赤字は借入れを除いた現金の増減どおり。
- ゲームのお金の動きは変えていない（1000シード検証はmainの出力と完全一致、合格4件維持）。仕様外で決めた点は `docs/reports/SES_MONEY-OUTLOOK_Result.md`。

### 2026-12-16（Owner決定 — 序盤の選択肢を絞る / governing plan sync）

- Owner決定6項目を本文書の「Owner決定（2026-12-16）」節に記録した。main `b96d609`（PR #282 マージ後）からDraft PRで実装（未マージ、PR #280は取り込まない）。
- 取引先の帳簿（初取引→顔なじみ→信頼、新規開拓3タイプ）、4月の2案件と佐藤だけの提案、落ちた月の提案し直し、実力の足切りの廃止、研修・募集の開く条件、応募0〜3人と履歴書・面談、ホームのオフィスの絵中心化を追加。
- 1000シード検証は合格条件4件を維持（成長＋融資1003万＞標準757万＞慎重619万、成長＋融資の完走率81.0%、慎重S 0%、判断ミス多め最下位）。数値と仕様外で決めた点は `docs/reports/SES_EARLY-CHOICES_Result.md`。

### 2026-12-15（経済構造の再設計 第2段階「判断の密度」/ governing plan sync）

- 第1段階（PR #270）は同日mainへマージされた（merge commit `1fcb9fb`）。第2段階はその上でDraft PR #271として実装（未マージ）。
- 契約期限と更新（年度末まで固定を廃止）、満足度→退職予兆→退職（士気・信頼の飾り状態を解消）、9月リード案件・10月チーム案件の受注導線、営業担当、採用通年化と季節変動、候補者アーキタイプ6名を追加。営業タブに最小限の「経営判断」パネルを追加。常駐フレームUI・山場演出・絵は第3段階のまま。
- 手番の正本（Owner補足 2026-12-15）：手番は月3回、営業担当採用で+2回（計5回）、繰り越しなし。手番を使うのは営業提案／面談同席／採用面接／1on1／単価交渉の5種。契約更新の継続・終了、融資の選択、研修は手番を使わない（金額コストは別）。旧営業枠（salesCapacity 月4回）はこの形へ変換し、旧セーブは読み込み時に上限3（営業担当在籍中は5）へ置き換える。
- シード検証（各戦略1000シード、手番の正本で実施）は合格条件4件をすべて維持（成長＋融資1035万＞標準891万＞慎重744万、成長＋融資の完走率76.8%、慎重S 0%、判断ミス多め最下位）。営業担当は成長＋融資で平均企業価値+34〜91万円・完走率67.6〜70.4%。月給を28万→22万円に下げ、採用を4月から可能にし、新規契約と更新交渉で直接収益を足した。数値・根拠・面談成功率の実測は `docs/reports/SES_ECONOMY-REDESIGN_Stage2_Result.md`。

### 2026-12-15（Owner決定 — Public Demo本編宣言・週単位改修の取り下げ・経済構造の再設計 第1段階 / governing plan sync）

- Owner決定5件（企業価値評価、創業融資、1ターン＝1か月維持とPublic Demo本編宣言、創業メンバー退職、絵約25枚）を本文書の「Owner決定（2026-12-15）」節に記録した。**週単位ターンへの改修案は取り下げ、1ターン＝1か月を維持する。Public Demoを本編とする。**
- 第1段階「経済構造の判定」をDraft PR #270で実装（未マージ）。売上は一律60万円から案件単価の合計へ、人件費は給与×1.15へ、年度末は企業価値と称号へ。5月の創業融資300万円（11月から月10万円返済）を追加。リード・チーム案件は定義と入場判定まで（受注導線は第2段階）。
- シード検証（各戦略1000シード）は合格条件4件をすべて満たした。数値・採用したS閾値（1500万円）と根拠は `docs/reports/SES_ECONOMY-REDESIGN_Stage1_Result.md`。
- 既存の固定シード記録（Issue #217/#223の戦略ボット・残高回帰）は新しい経済で取り直した。Issue #223の設計目標（Balancedが7シード中6完走）は再設計の合格条件に置き換えた。

### 2026-09-14（Mission System Phase 4 — Recruitment Missions + Document Screening 実装完了 / governing plan sync）

- **First Fun Quarter Mission System Phase 4が完了した。** 設計資料
  `docs/design/SES_FIRST-FUN-QUARTER_MISSION-ONBOARDING_Implementation-Plan.md`
  §7の範囲を実装。開始時`git fetch origin main`で`origin/main`が
  task指定のSHA `7c5b663d`（PR #267マージコミット、Mission System Phase 3）
  と完全一致していることを確認（drift無し）。main Fast CI #705（このマージ
  コミット自身のCI run）はFresh Audit開始時点でin_progressだったため、task
  指示通りFresh Auditのみを先に進め、success確認後に実装へ着手した。作業
  branchは`origin/main`から新規作成。
- **実装前にFresh Auditを実施し、20項目（応募者state machine、reject/hire/
  offer/join authority、Mission resolver、legacy save 等）を実コードと照合
  した** — 詳細は`docs/reports/SES_FIRST-FUN-QUARTER_MISSION-PHASE4_Result.md`
  のFresh Audit節を参照。特に「面接前のreject」が既存domain modelだけで
  安全に表現できるかを検証し、2箇所の追加ガードのみで（新state/新field無し
  で）実現可能と判断した。
- **実装内容**:
  1. **Document Screening（Required Feature A）**: `PublicDemoWorkflowState
     .rejectApplicant`の precondition を`{interviewed}`から`{resumeReviewed,
     interviewed}`へ拡張し、書類選考段階（面接前）での「見送る」を可能にした
     — 既存`PublicDemoApplicantStage.rejected`をそのまま再利用（新state無
     し）。実装時Fresh Auditで発見した実ギャップとして、`PublicDemoAggregate
     .completeInterview`が`hasBeenInterviewed`のみを見ており`stage`を見て
     いなかったため、書類選考で見送られた応募者がそのままcompleteInterview
     を通過して面接段階へ「復活」できてしまう経路があった。sales slot消費前
     に`stage == rejected`ガードを追加して閉じた（`PublicDemoApplicant
     .completeInterview`側にもdefense-in-depthで同ガードを追加）。
     採用不可（`PublicDemoOfferAcceptance.accept`の既存`rejected`ガード）・
     二重reject不可（既存`_transitionApplicantStage`のidempotency）・
     recruitment cost無返金（既存domainに返金機構が無い）・month transition
     での復活無し（既存`joinAcceptedForFiscalClose`がstageを一切resetしな
     い）は、いずれも既存authorityで既に成立していることを確認した（新guard
     不要）。UI側は`resumeReviewed`段階の応募者カードへ「見送る」
     `OutlinedButton`を追加（既存「採用面談」の下）。
  2. **Recruitment Mission（Required Feature B）**: 新しい独立したMission
     chain `publicDemoRecruitmentMissionChain`（`postRecruitmentMedium` →
     `viewApplicantSkillSheet` → `screenApplicantResume` →
     `conductHiringInterview` → `decideHiring` → `applicantJoined`）を
     既存`public_demo_mission_resolver.dart`へ追加。Aprilの既存8 Mission
     chain（`publicDemoAprilMissionChain`）自体は無変更・無拡張。
     「書類選考する」は面接へ進める・見送るのどちらでも達成扱い
     （`_hasScreened`ヘルパー、exhaustive switch）、「面接する」
     「採用を決める」は実際にそのルートを選んだ場合のみ達成
     （`hasBeenInterviewed`/`hasBindingOffer`の unforgeable record を直接
     読む）— 新規persisted field無し。Mission画面（`PublicDemoMissionScreen`）
     に「採用の目標」section を追加、`state.month >= 5`（Sales tabの求人媒体
     カードと同じ閾値）から表示。
- **Save/persistence**: schemaVersionは1のまま無変更。新規fieldも無し —
  今回のMission chainはいずれも既存applicant authority（stage/
  hasBeenInterviewed/hasBindingOffer/hasJoined）から都度導出するのみ。
- **Tests**: `flutter analyze`（全体）issue無し。新規/更新テスト:
  `public_demo_aggregate_test.dart`（reject pre-interview/二重reject/
  reject後面接不可/reject後採用不可/recruitment cost無返金/save-reload/
  A-B独立/month boundary）、`public_demo_mission_resolver_test.dart`
  （Recruitment chain各missionの完了条件、見送りルートでのfalse-positive
  無し）、`public_demo_mission_screen_test.dart`（Recruitment section表示・
  360×800/390×844×TextScaler 1.0/1.3のoverflow無し）、新規
  `public_demo_document_screening_reject_test.dart`（見送るボタンの実UI
  動線・360×800/390×844×TextScaler 1.0/1.3）。
  `flutter test test/game/public_demo` `flutter test test/ui/public_demo`
  フルスイートPASS。`git diff --check`クリーン。詳細は
  `docs/reports/SES_FIRST-FUN-QUARTER_MISSION-PHASE4_Result.md`。
- **Self-hardening**: 実装後にClaude自身でBroad Self Reviewを1回実施 —
  詳細はResult Report参照。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成を
  変更しない** — Phase 1/2/3と同様、Mission Systemも独立した結果報告チェー
  ンで追跡する（「Relationship to existing documents」参照）。
- 詳細・Fresh Audit結論・persistence戦略・自己レビュー結果・未解決事項は
  `docs/reports/SES_FIRST-FUN-QUARTER_MISSION-PHASE4_Result.md`を参照。

### 2026-09-14（Mission System Phase 3 — SkillSheet Understanding / Editing 実装完了 / governing plan sync）

- **First Fun Quarter Mission System Phase 3が完了した。** 設計資料
  `docs/design/SES_FIRST-FUN-QUARTER_MISSION-ONBOARDING_Implementation-Plan.md`
  §6のPhase 3範囲を実装。開始時`git fetch origin main`で`origin/main`が
  task指定のSHA `4efb478`（PR #266マージコミット、Mission System Phase 2）
  と完全一致していることを確認（drift無し）。作業branch
  `claude/skillsheet-editing-phase3-4jxr6a`は`origin/main`から新規作成。
  main Fast CI #703（このマージコミット自身のCI run）はFresh Audit開始時点
  でin_progressだったため、task指示通りFresh Auditを先に進め、production
  実装着手前に再確認して完了・成功を確認した。
- **実装前にFresh Auditを実施し、既存Implementation Plan §6の前提を実コードと
  照合した** — 2箇所で計画と実装を意図的に乖離させた（詳細は
  `docs/design/SES_FIRST-FUN-QUARTER_MISSION-ONBOARDING_Implementation-Plan.md`
  §6の「Superseded at implementation time」を参照）:
  1. §6.1は共有`techDomainLabels`（`lib/ui/widgets/labels.dart`）も
     日本語化する計画だったが、実装時監査でMain Game側4画面
     （project/engineer/applicant detail, engineer list）とPublic Demo自身の
     Matching画面Fit理由行（`fitDetailLabel`経由）がこの共有mapを読んでいる
     ことを確認した。Main Gameの文言変更は本task範囲外のため、Public Demo
     SkillSheet自身が持つ`_techSkillDomainLabels`（private、
     `public_demo_skill_sheet_display_projection.dart`）のみ日本語化し、
     共有helperは無変更とした。
  2. §6.2は言語別の編集API案だったが、Public DemoのSkillSheetは実際には
     「confirmed languageは常に1件（primaryLanguage）」という既存ルール
     （`PublicDemoSkillSheetDisplayFactory`自身のdoc）のため、
     `primaryLanguage`のみを編集対象とした。clamp上限はMain Gameの既存
     `SkillSheet.maxExperienceInflationMonths`（36か月）を
     `PublicDemoEngineerRuntime.maxDisplayedExperienceInflationMonths`として
     そのまま再利用し、Public Demo専用の新しいバランス定数は作らなかった。
- **実装内容**:
  1. **表示経験の編集**: `PublicDemoState.updateDisplayedExperience`（新規）
     が対象engineerの`languageSkills[primaryLanguage].displayedExperienceMonths`
     のみを`[0, actualExperienceMonths + 36]`にclampして書き換える —
     `actualExperienceMonths`/`actualSkill`/`techSkills`/
     `totalItExperienceMonths`/Fit計算（`PublicDemoEngineerProjectFit`が読む
     値）はいずれも触れない。`PublicDemoAggregate.confirmSkillSheetEdit`
     （新規）がこの状態更新と、後述のMission authority記録をatomicに実行する
     唯一の本番エントリーポイント。
  2. **UI**: 新規`PublicDemoSkillSheetEditSheet`
     （`public_demo_skill_sheet_edit_sheet.dart`）。Main Gameの既存
     `_editSkillSheet`（`engineer_detail_screen.dart`）と同じ「実際 X / 記載 Y」
     の年単位stepper UIを踏襲。「営業用プロフィールを編集」の見出しと
     「実際の実務経験や実力が変わるわけではありません」という明示的な非推奨
     copyを採用し、経歴詐称を無条件に推奨する表現は使っていない。社員タブの
     roster cardへ「スキルシートを編集」ボタンを追加（`stage != waiting`の
     間、常時表示 — 営業開始のcapability gateとは独立）。Main GameのSkillSheet
     編集ダイアログ（trust/risk system付き）とは異なり、今回は表示編集機能
     のみで、Company Trust低下・面談失敗率・経歴詐称リスク等の新ペナルティは
     一切追加していない（将来Phase候補として明記）。
  3. **Mission**: `PublicDemoMissionId.editSkillSheet`（新規）を
     `viewSkillSheet`と`beginSelling`の間に挿入（8ステップ化）。完了条件は
     新規`PublicDemoEngineerSales.salesProfileEditConfirmed`（additive bool,
     デフォルトfalse） — 「編集画面を保存した」というdomain factそのもの。
     同じ値で保存してもtrueになる（差分比較ではなく「保存という行為が
     起きたか」を記録する設計判断 — 理由はResult Report参照）。Mission
     resolver自身の既存哲学（`locked`はUI表示のみで実際のドメイン操作を
     ブロックしない）は変更していないため、Mission #2が未完了でも
     「営業開始」ボタン自体は引き続き押せる。
  4. **ラベル日本語化**: SkillSheetの技術スキルchip
     （`_techSkillDomainLabels`）をFrontend→フロントエンド、
     Backend→バックエンド、Leader→リーダー、Manager→マネージャー、
     Network→ネットワーク、Infra→インフラへ変更（`DB`は既存のまま維持）。
- **Save/persistence**: schemaVersionは1のまま無変更。
  `displayedExperienceMonths`は既にPhase 2以前から`LanguageSkill`/
  `PublicDemoEngineerRuntime`のsave codecへ含まれていたfieldを再利用した
  （新規field不要）。`salesProfileEditConfirmed`のみ新規additive
  bool（欠落時`false`にfallback、legacy save/schema bump不要）。
- **Tests**: 新規`test/game/public_demo/public_demo_skill_sheet_edit_test.dart`
  （save authority/クランプ/A-B独立/save-reload/legacy欠落field/malformed値）、
  新規`test/ui/public_demo/public_demo_skill_sheet_edit_sheet_test.dart`
  （increment/decrement clamp、save/cancel、390×844・360×800×TextScaler
  1.0/1.3のoverflow行列）、`public_demo_mission_resolver_test.dart`へ
  editSkillSheet関連4件を追加し既存1件を新chain順に更新、
  `public_demo_01_skill_sheet_flow_test.dart`へ統合3件、
  `public_demo_skill_sheet_display_projection_test.dart`へラベル回帰1件、
  `public_demo_mission_screen_test.dart`/`public_demo_mission_appbar_entry
  _test.dart`の進捗表示を7→8ステップへ更新。`flutter analyze`（全体）
  issue無し。`flutter test test/game/public_demo`
  `flutter test test/ui/public_demo`フルスイート、Main Game回帰
  （`test/ui/fit_reason_widget_test.dart`/`test/game/matching_test.dart`/
  `test/presentation`/`test/domain`）すべてPASS。`git diff --check`クリーン。
  詳細は`docs/reports/SES_FIRST-FUN-QUARTER_MISSION-PHASE3_Result.md`。
- **Self-hardening**: 実装後にClaude自身でBroad Self Reviewを1回実施 —
  詳細はResult Report参照。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成を
  変更しない** — Phase 1/2と同様、Mission Systemも独立した結果報告チェーン
  で追跡する（「Relationship to existing documents」参照）。
- 詳細・Fresh Audit結論・persistence戦略・自己レビュー結果・未解決事項は
  `docs/reports/SES_FIRST-FUN-QUARTER_MISSION-PHASE3_Result.md`を参照。

### 2026-09-14（Mission System Phase 2 — Progressive Onboarding 実装完了 / governing plan sync）

- **First Fun Quarter Mission System Phase 2が完了した。** 設計資料
  `docs/design/SES_FIRST-FUN-QUARTER_MISSION-ONBOARDING_Implementation-Plan.md`
  §5で指定されたPhase 2範囲（Opening Contextのpaged化 + event-driven
  explanation）を実装。開始時`git fetch origin main`で`origin/main`が
  task指定の「Phase 1 merge SHA」`34a8e4d`（PR #265マージコミット）と
  完全一致していることを確認（drift無し）。作業branchは`f4ca78f`
  （Phase 0A/0B）を指したまま`origin/main`から大きく遅れていたstale
  branchで、branch自体に未マージの作業は無かったため
  `origin/main`から作り直した。
- **実装前にFresh Auditを実施し、task本文の前提を実コードと照合した**:
  (1) 「経営開始前にSkillSheet確認が必須」という前提は現行コードには
  無かった——Phase 1マージ時点のOpening Contextは既に
  「まずSkillSheetで2人を確認する」/「4月の経営を始める」の2択を持ち、
  どちらを選んでも経営（HOME/社員タブ）へ進めていた。実際の課題は
  ドメイン側のgateではなく、2択という**見せ方**がSkillSheet優先を暗示
  していた点——今回は単一CTA「経営を始める」へ統合し、SkillSheet確認は
  April Mission #1としてのみ導線化することで、task指示の"Before/After"
  が意図する結果を実現した。
  (2) task本文のJust-in-time explanation A–E は、Phase 1のMission画面が
  各Missionタイル（目的/次の操作/ひよりコメント）で**既に**ほぼ同内容を
  説明済みと判明した——task自身の「既存UIで十分説明している場合は
  二重dialogを作らない」指示に従い、A–E用に5個の新規one-time dialogは
  追加していない。
- **実装内容**:
  1. `public_demo_opening_context_screen.dart` を単一スクロールリストから
     5ページの「次へ」flowへ再設計（会社設立→社員紹介→4月の目標→資金→
     MISSION案内+CTA）。金額・社員人数は引き続きcallerから渡される実データ
     （`startingCash`/`monthlyFixedCost`/`founders.length`）のみを表示——
     hard-code無し。4月の目標の文言はMission画面自身の見出し定数
     `publicDemoAprilHeadlineGoal`（新規、`public_demo_mission_screen.dart`
     に1箇所だけ定義）を共有し、二重管理によるdriftを構造的に防止した。
  2. 「まずSkillSheetで2人を確認する」の第2CTAを削除し、単一CTA
     「経営を始める」のみに統合（`public_demo_01_placeholder_screen.dart`
     の`_acknowledgeOpeningContext`から`openEmployeesTabFirst`分岐を削除）。
     Opening完了後は常にHOMEへ入る——Mission画面を強制で開く実装は採用せず、
     task本文が示した2案のうち「Opening最終ページで4月目標を明示し、その
     ままHOMEへ入る」方を採用。
  3. SkillSheetシートの既存subtitle（`public_demo_skill_sheet_sections
     .dart`）に「なぜ確認するか」の一文を追加（Fresh Audit §6.3が既に
     指摘していた唯一の実copy gap）——新規dialogではなく既存文言の拡張。
  4. Mission可視性のための小さなbadge（新規、
     `public-demo-app-bar-mission-badge`）をAppBarの既存Missionアイコンへ
     追加。Mission chainの「現在の先頭」（新規・pure・top-levelの
     `publicDemoMissionFrontIndex`で導出）が、プレイヤーが最後にMission
     画面を開いた時点から進んでいれば表示——modalではなく小さなdotのみで、
     「操作のたびにdialogを出さない」というtask自身のUX ruleに従う。
- **Save/persistence**: 新規save fieldは0件、`PublicDemoSaveCodec`の形状も
  無変更。Opening完了flagは既存の`PublicDemoOpeningMarker`
  （SharedPreferences、save schema外）をそのまま再利用。Openingのページ
  位置はStateのみ（Fresh Audit §10.4の既存precedent通り、save/
  SharedPreferencesどちらにも置かない）。Mission可視性badgeの
  acknowledge状態もsession-scopedのState変数のみで、意図的に非永続化——
  reload毎に一度だけ再表示されるのは仕様（「確認済みか」を思い出させる
  ための挙動であり、bugではない）。「新しいpersisted fieldが本当に必要か」
  を監査した結果、いずれの機構も既存tierの再利用または非永続Stateで
  十分と判断し、新規fieldは追加していない。
- **Tests**: `test/ui/public_demo/public_demo_01_opening_context_test.dart`
  を新しいpaged flowに合わせて全面改訂（18件——gating/paged-flow content
  per page/戻る navigation/dismissal（SkillSheet未確認で開始可能・HOMEへ
  直接着地）/reload/restart/5ページ全部のoverflow matrix
  360×800/390×844×TextScaler 1.0/1.3）、
  `test/ui/public_demo/public_demo_mission_appbar_entry_test.dart`へ
  badge機構3件+mid-game restored save 2件を追加、
  `test/ui/public_demo/public_demo_01_skill_sheet_flow_test.dart`へ新copy
  の存在確認を1件追加。`flutter analyze`（全体）issue無し。
  `flutter test test/game/public_demo`（1042件、Phase 1から無変更——本
  Phaseはgame層に一切触れていない）、`flutter test test/ui/public_demo`
  （フルスイート実行、全件PASS）すべてPASS。`git diff --check`クリーン。
  詳細は`docs/reports/SES_FIRST-FUN-QUARTER_MISSION-PHASE2_Result.md`。
- **Self-hardening**: 実装後にClaude自身でBroad Self Reviewを1回実施 —
  詳細はResult Report参照。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成を
  変更しない** — Phase 1と同様、Mission Systemも独立した結果報告チェーン
  で追跡する（「Relationship to existing documents」参照）。
  `docs/DEVELOPMENT_PLAN.md`にはPublic Demo Missionに関する記述が存在
  しないため、本タスクでも同文書への同期は不要と判断し変更していない。
- 詳細・Fresh Audit結論・persistence戦略・Phase 3推奨は
  `docs/reports/SES_FIRST-FUN-QUARTER_MISSION-PHASE2_Result.md`を参照。

### 2026-09-14（Mission System Phase 1 — April Main Mission 実装完了 / governing plan sync）

- **First Fun Quarter Mission System Phase 1が完了した。** 設計資料
  `docs/reports/SES_FIRST-FUN-QUARTER_MISSION-ONBOARDING_Fresh-Audit.md`
  （READ-ONLY audit、`origin/main` SHA `dfb2726`基準）と
  `docs/design/SES_FIRST-FUN-QUARTER_MISSION-ONBOARDING_Implementation-Plan.md`
  §3で指定されたPhase 1範囲を実装 — 両ドキュメントとも本PRで正式に
  リポジトリへ追加した。
- **実装内容**: 新規`lib/game/public_demo/public_demo_mission_resolver.dart`
  （`PublicDemoEmployeeStatusResolver`と同じ「pure function、既存authorityを
  再解釈しない」規律に従うMission resolver。7 Mission — SkillSheet確認/
  営業開始/案件提案/上位会社面談通過/客先面談通過/受注/参画 —
  をFresh Audit §3のauthority citation通りに導出。stageのenum.indexは
  一切比較せず、`PublicDemoSalesStage`の全9値を明示的exhaustive switchで
  扱う。客先面談通過のみ`hasGenuineInterviewRecord`（unforgeable record）を
  読み、他はFresh Audit自身がCategory A（bare stage / `assignedEngineerIds`
  membership）と分類した箇所のみbare stageを信頼する）と、新規
  `lib/ui/public_demo/public_demo_mission_screen.dart`（4月目標ヘッダー→
  7ステップ進捗リスト→MISSION COMPLETE演出、360x800/390x844 ×
  TextScaler 1.0/1.3でoverflow無しを確認済み）。
  `public_demo_01_placeholder_screen.dart`への変更はAppBar
  entry point（既存🔔通知ボタン隣にkey
  `public-demo-app-bar-mission`のIconButtonを追加、Navigator.pushで
  Mission画面を開く）と、その画面が読む1個の新規private method
  （`_openMissionScreen`）のみ — Fresh Audit §9 Option Eの通りAppBarは
  Scaffold-level chromeでありHOME本文ではないため、HOME Freezeの対象外
  として実装した。HOME本文・Bottom Navigation（5タブ）はdiff無し
  （widget testで直接確認）。
- **売上因果関係の説明統合**: task本文の指示通りMission 22
  （売上が発生する）は独立Missionにせず、参画Mission（Mission 8）自身の
  完了演出内で説明する — 「参画すると売上が発生します。ただし、売上と
  入金は同じタイミングではありません。」。既存の月次決算ダイアログ
  （`_maybeShowMonthlyReport`）へは一切触れておらず、この説明はプレイヤーが
  能動的に開くMission画面内にのみ表示されるため、既存演出との二重dialogは
  発生しない。
- **Save compatibility**: 新規save fieldは一切追加していない
  （`schemaVersion`も無変更）。Mission進捗は完全にderived-only —
  `PublicDemoSaveCodec`を実際に経由したencode/decodeラウンドトリップで、
  Mission System導入前のsave相当（既に受注・参画済みのengineerを含む）を
  読み込んだ直後に全7Missionが正しくcompleted表示になることをテストで
  確認済み。
- **Tests**: resolver unit test 14件（新規
  `test/game/public_demo/public_demo_mission_resolver_test.dart`
  — 各Missionのlocked/available/completed境界、ordered+assigned同時
  completed回帰、company-level reduction、月境界での非stale読み取り、
  legacy save互換、malformed/forged stageがMission達成を偽装できないこと、
  partner面談失敗→retry→成功、再解決の冪等性）、UI test 24件（新規
  `test/ui/public_demo/public_demo_mission_screen_test.dart` 15件 —
  fresh/partial/complete表示、MISSION COMPLETE演出、360x800/390x844 ×
  TextScaler 1.0/1.3 overflow無し、および新規
  `test/ui/public_demo/public_demo_mission_appbar_entry_test.dart` 9件 —
  AppBar entry pointが5タブ全てで到達可能、既存アグリゲートへの
  再解決、MISSION COMPLETE演出の重複無し、HOME Freeze regression）。
  `flutter analyze`（全体）issue無し。`flutter test test/game/public_demo`
  1042件（既存1028件+新規14件）、`flutter test test/ui/public_demo`
  800件（既存776件+新規24件）すべてPASS。`git diff --check`クリーン。
- **Self-hardening**: 実装後にClaude自身でBroad Self Reviewを1回実施し、
  P1を1件発見・同一セッションで修正済み — MISSION COMPLETEバナーの
  「MISSION COMPLETE」見出しRowがExpanded無しで、360px幅×TextScaler 1.3で
  RenderFlex overflowを起こしていた（widget testが実際に検知）。
  `Expanded`でラップして解消し、再テストでoverflow無しを確認。それ以外の
  観点（authority/stage forgery/stale month/duplicate completion/retry/
  month transition/既存notificationとの二重演出）はいずれも上記テストで
  問題なしを確認済み。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成を
  変更しない** — `docs/reports/SES_FIRST-FUN-QUARTER_*_Result.md`系列と
  同様、Mission Systemも独立した結果報告チェーンで追跡する
  （「Relationship to existing documents」参照）。`docs/DEVELOPMENT_PLAN.md`
  にはPublic Demo Missionに関する記述が存在しないため、本タスクでは
  同文書への同期は不要と判断し変更していない。
- 詳細・authority mapping・Phase 2推奨は
  `docs/reports/SES_FIRST-FUN-QUARTER_MISSION-PHASE1_Result.md`を参照。

### 2026-09-13（AI Replay Audit #3 P1 — Recruitment Interview Agency 修正完了、PR #264 Codex Broad Review P1 2件対応込み / governing plan sync）

- **AI Replay Audit #3が発見した唯一のP1（Recruitment Interview Agency）を修正した。** 採用面談のinteractive Q&Aが開始される前から候補者カードに「評価」が表示され、実際のQ&Aでの回答が採用面談の合否・給与提示可否に一切影響していなかった問題——`PublicDemoApplicant.interviewScore`（候補者生成時に固定、面談開始前の値）のみが合否判定・給与提示ボタンの`>=60`ゲートを決めており、interactive Q&A（`RecruitmentInterviewEngine`が生成する実際の回答credibility）はcompanyImpression/candidateKnowledgeという表示専用メーターにしか反映されず、合否判定（プレイヤーの2択ボタン）はどちらの値も一切参照していなかった。
- **修正**: 既存authority（`PublicDemoApplicant.interviewScore`/`RecruitmentInterviewSession`）へ安全に統合する形で、新規`PublicDemoRecruitmentInterview.finalEvaluationScore`（純粋関数、面談セッション完了まで`null`）が実際に回答されたQ&Aのcredibilityをbaselineへ加減算し、カードの「評価」表示・給与提示ボタンの合否ゲート・HOME推奨アクションの3箇所すべてをこれへ差し替えた。「評価」表示自体も、面談が実際に完了し「採用候補として進める」が選択されるまで一切表示しないよう変更——面談前の結果先取り表示も同時に解消。同一candidateで質問セット次第で合否が実際に反転することをwidget testで直接証明済み。新規save schemaフィールド・新規RNGは追加していない。
- **PR #264のCodex Broad Review（Review ID 5191465045）がP1 2件を指摘し、両方本エントリで対応済み**:
  - **P1-1（Preserve eligibility for in-flight saved interviews）**: 上記修正をPR #264以前のsaveへ retroactiveに適用すると、旧authority（`interviewScore`単独、例: 61）では既に給与提示可能だった「面談完了・採用候補として進める選択済み・給与提示前」のcandidateが、新authority（実際のQ&A回答から導出、同じ例で54）では不合格に転落し、HOME/Sales両方から給与提示アクションが消え、面談は既に完了済みのため再実行もできないdead endになることが判明した。Fresh Auditの結論: 完了済みセッションのpersisted data（`applicantAnswers`/`completed`/`outcome`）はpre-fix/post-fixのどちらの版で決定されたかに関わらずbyte-identicalであり、既存データのみからは判別不能——純粋なdata-onlyでのgrandfather化は不可能と確認した。最小限の明示的migration/versioningとして、新規`PublicDemoApplicant.qaEvaluationApplies`（デフォルト`false`——本フィールドが存在しない旧saveも含む）を追加し、`PublicDemoAggregate.concludeInterviewSession`が「採用候補として進める」を確定させたその瞬間にのみ`true`をセットするようにした。`finalEvaluationScore`は`false`（旧saveの既決定）を元の`interviewScore`へgrandfather、`true`（このビルドが下した決定）は常に実際のQ&A評価を使う——単一authority内でのバージョン分岐であり、二重authorityではない。既存candidateの削除・面談リセット・ランダム再判定はいずれも行っていない。
  - **P1-2（Sync the completed task into the governing plan）**: 本エントリ自体がその対応——AI Replay Audit #3 / Recruitment Interview Agency P1 / PR #264 / backward compatibility fixを本文書へ記録した。上記「Relationship to existing documents」に`SES_FIRST-FUN-QUARTER_*_Result.md`系列の位置づけも新規追加。
- `flutter analyze`（全体）issue無し、`git diff --check`クリーン。P1-1専用focused test 8件（game層6件: pre-update save相当のeligibility維持・save/reload後の維持・新規interviewでのQ&A pass/fail反転・grandfather誤爆防止・duplicate retry・month boundary、UI層2件: HOME guided route・Sales direct routeでの給与提示可能維持）追加。`flutter test test/game/public_demo`（1028件）・`test/ui/public_demo`（フルスイート実行、結果は本エントリのResult Report参照）すべてPASS。Claude self-hardening review 1回実施。Codex Broad Reviewは本エントリでは再実行していない（指示通り）。
- 詳細・fresh audit・authority設計・backward compatibility戦略・テスト証跡は`docs/reports/SES_FIRST-FUN-QUARTER_Recruitment-Interview-Agency_P1_Result.md`を参照。PR: https://github.com/perusonao/smile_enjoy_story/pull/264 。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない**（直上の新規`Relationship to existing documents`の1行を除く）。HOME/Finance/Payroll/Matching式/salesCapacity semantics/save schemaの既存フィールドはいずれも無変更（`qaEvaluationApplies`は新規additive fieldのみ）。
- **First Fun Quarter（AI Replay Audit系列）はまだPASS判定ではない。** 残Gate: PR #264のmerge → Focused Human-like Replay（実プレイでのagency確認） → PASS判定、の順で未完了。次にこの系列へ着手する場合は、PR #264のmerge状態とReplay結果をまず確認すること。

### 2026-09-12（Issue #245 Finding #4 — FIRST-FUN-YEAR Parallel Sales Phase 1C「候補案件比較・受注選択UI」実装完了 / governing plan sync）

- **Phase 1a（PR #254）/Phase 1b（Issue #257）が積み上げた`offerCandidates`authorityの上に、プレイヤーが実際に触れる「候補案件を比較→受注案件を選択」UIを実装した。** 開始時`git fetch origin`で`origin/main`の`refs/heads/main`が指定base SHA（PR #258マージコミット）と完全一致していることを確認（drift無し）。
- **UI**: 社員タブの技術者アクションカード（`ec(i)`）に、候補案件が2件以上ある技術者には「候補案件を比較」、1件以下でも既に営業中（waiting/skillSheet以外・未受注）の技術者には軽量な「他の案件も提案する」CTAを追加。新しいフルスクリーン`PublicDemoOfferComparisonScreen`（縦カード形式、360/390px対応）で、候補ごとに案件名・種別・単価・取引先・パートナー/客先面談結果・candidate状態（提案中/パートナー面談 通過・不通過/客先面談 通過・不通過/受注/見送り、内部enum名は非表示）を表示し、「この案件を受注」（確認ダイアログ付き）・面談実施ボタン・「別の案件も提案する」ピッカーを提供。既存の単一案件受注導線（`ec(i)`の既存ボタン、`recordOrder`）は無変更。
- **Domain（必要最小限の拡張）**: `PublicDemoAggregate.recordOfferCandidateOrder`（新規、安全なcandidate-aware受注エントリポイント）は既存の`PublicDemoWorkflowState.recordOfferCandidateOrder`（Phase 1a由来のbuilding block）を拡張し、候補の受注+同一engineerの他のliveな候補のdeclineに加えて、`PublicDemoEngineerSales.syncOrderedFromCandidate`（新規）でengineer側coarse `stage`/`interviewRecord`を同期——これがないと`assignOrderedForMay`/`recoverLateYearAssignment`の既存`stage==ordered`判定を満たせず月次assignmentが作られない。`_freshOrderedAssignment`/`recoverLateYearAssignment`は、engineer自身の`genuineInterviewProjectId`が無い場合に`offerCandidates`側の受注済みcandidateから正しいprojectIdへフォールバックするよう拡張（既存の単一経路では両者が常に一致するため、既存挙動は無変更）。`proposeAdditionalOfferCandidate`/`canProposeAdditionalOfferCandidate`（新規）は、既に営業パイプライン中の技術者だけに2件目以降の提案を許可するUI向けゲート——`proposeMatch`/`withMatchingProposal`/`availableEngineersForMatching`は一切無変更（1件目の提案導線に触れない）。2件目以降の面談は既存のsafe building block（`evaluatePartnerInterviewForCandidate`/`evaluateClientInterviewForCandidate`、Phase 1aで実装済み・未配線だったもの）を使用——新しい面談エンジンは作っていない。
- **Self-hardeningで発見・修正したP0級の既存バグ2件**（いずれもPhase 1B自身が導入し、実save codecを通した回帰テストが一度も無かったため見過ごされていたもの）: (1) `PublicDemoSaveCodec._hasConsistentAuthorityFacts`のoffer candidate score floorが`clientScore>=60`固定だったが、Phase 1Bが接続した対話式Project Interview Gameplayの確率的合格（`ProjectInterviewEngine.roll`、`rate`が60未満でも合格し得る）はこの下限を満たさず、**通常プレイのみで到達可能な低スコア合格が実在するsaveを丸ごとreject**していた——`>=5`（実エンジンの実際のクランプ下限）へ修正。(2) 同チェックが`declined`状態のcandidateに残る正当な`interviewRecord`（受注時に他候補をdeclineする既存仕様が必然的に残す）を`clientInterviewPassed`/`ordered`以外だからと誤ってrejectしていた——本Findingの中心シナリオ（2候補が合格→1件受注→もう1件は自動見送り）そのものがこのバグを踏む。両方とも`>=5`かつ`declined`許容へ修正し、専用回帰テスト追加。
- `flutter analyze`（全体）issue無し、`flutter test test/game/public_demo`（1015件）・`test/ui/public_demo`（フルスイート実行・全件PASS）・Phase 1C専用focused tests（domain 19件+UI 6件）すべてPASS、`git diff --check`クリーン。詳細は`docs/reports/SES_FIRST-FUN-YEAR_Parallel-Sales_Phase1C_Result.md`。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない。** HOME/Finance/Payroll/Matching式/Interview outcome式/salesCapacity semantics/`ordered != assigned`はいずれも無変更。Parallel Sales / Offer Selection（Issue #245 Finding #4）はPhase 1a→1b→1cを通じて実装完了。次のFirst Fun Year優先タスクは`docs/decisions/SES_FIRST-FUN-YEAR_NEXT-PRIORITIES_2026-09-10.md`のexecution order（Aug–Feb Late-game FUN等）を参照。

### 2026-09-12（Issue #257 — FIRST-FUN-YEAR Parallel Sales Phase 1B「Production Cutover / Dual Authority Reconciliation」実装完了 / governing plan sync）

- **Issue #257を実装完了。** Phase 1a（直下のエントリ、PR #254）が additive のまま残していた `offerCandidates` を、実際のPublic Demo営業/面談/受注フローへ接続した。開始時`git fetch origin`で`origin/main`が指定base SHA `3dffd5c78b5c956dfc4f0804eb12887d17042eb1`（PR #254マージコミット）と完全一致していることを確認（drift無し）。
- **PR #254 Codex reviewが指摘した「key present ≠ fully migrated」問題を実際に解消した。** Phase 1aの一時的synthesis（`offerCandidates`キーが完全に不在の場合のみ発火する一回限りの移行）を、`PublicDemoWorkflowState._reconcileOfferCandidates`（キーの有無に関わらず`fromJson`で毎回実行される、真の・繰り返し可能なreconciliation）へ置き換えた。既存candidateがlegacy authorityより進んでいる場合は不用意に巻き戻さず、legacy authorityが進んでいる場合のみ安全にupgradeする（`declined`は例外——legacy authorityがどれだけ進んでも復活させない）。
- **既存本番呼び出し元をcandidate authorityへ接続した**: `proposeMatch`→`withMatchingProposal`（提案時にcandidateを同時作成/同期）、Partner Interview（`startPartnerInterview`/`concludePartnerInterview`、既存sales slot消費を維持）、Client Interview（`startProjectInterview`/`concludeProjectInterview`、0-slot維持）、`recordOrder`（受注対象candidateのみorderし、同一engineerの他のliveな候補candidateをatomicにdecline）。既存Interview engine/sessionは一切forkせず、同一の計算済み結果をcandidate側へも反映するだけ——二重評価・二重RNG消費なし。`PublicDemoEngineerSales.stage`は互換層として維持し、既存の`assignOrderedForMay`/`recoverLateYearAssignment`/`availableEngineersForMatching`は無変更。`ordered != assigned`は`recordOrder`のcandidate-aware化後も維持（`assignments`へは一切書き込まない）。
- **セルフレビューで2件の問題を発見・修正/棄却済み**: (1) 新規candidate作成が常に`proposed`から始まる実装は、legacy genericパスで既にpartner合格/不合格していたengineerに対して一時的な巻き戻れ状態（次回reloadまで）を作っていた——`withMatchingProposal`がengineerの現在のlegacy stageから直接candidateを生成するよう修正（reconciliationと同じ導出ロジックを共有）。(2) save codecの`_hasConsistentAuthorityFacts`に追加検討した「ordered candidateのprojectIdは現在のmatchingProposal/assignmentと一致必須」という厳格チェックは、`endAssignment`→再営業→別案件で再受注という正当な複数サイクル履歴（`offerCandidates`は履歴を削除しない）を誤って拒否するリスクがあったため実装前に発見し、「ordered candidateのengineer自身もgenuinely orderedであること」のみを要求する緩い版へ修正した——過剰な検証で正当なsaveを壊すリスクを避けた。
- `flutter analyze`（プロジェクト全体）No issues、`flutter test test/game/public_demo`（980件）・`flutter test test/ui/public_demo`（741件、UI無変更のため既存件数のままgreen）・`git diff --check`いずれもgreen。詳細・authority before/after・reconciliation戦略・production caller cutover map・legacy save matrixは`docs/reports/SES_FIRST-FUN-YEAR_Parallel-Sales_Phase1B_Result.md`を参照。
- **PR #258レビューfollow-up（同日中に対応、mainへの初回マージ前）**: Codex Broad Reviewはusage limit到達により実質未実施だったため、別セッションのClaude Independent Broad Reviewを本タスクの「一回だけのBroad Review」の代替として位置づけた（詳細は`docs/reports/SES_PR-258_Parallel-Sales-Phase1B_Claude-Broad-Review.md`）。このレビューが1件のP1（`withMatchingProposal`が、engineerの2件目以降のcandidate作成時に無関係な別projectの既に獲得済みinterview stage/scoreを誤って継承し、2件目のproject自身のPartner Interviewを実質スキップさせてしまうbug——通常のproposeMatch→面談→proposeMatch(2件目)という普通のプレイで再現する、fake saveではない実バグ）を発見・修正済み（commit `e7996e2`）。加えて、Issue #257本文がこのセッションの初回調査後に編集され「PR #256 Review Carry-over」節（`projectInterviewSessions`の`(employeeId, projectId)`複合キー化を必須と明記）が追加されていたことが判明したため、レビューがP2として指摘したこの項目を本セッションで実装まで完了させた（単なる既知の制限としての記録に留めなかった）——`startProjectInterviewSession`のreplace範囲を同一`(employeeId, projectId)`ペアのみに限定し、`projectInterviewSessionFor`を複合キー化。既存の`PublicDemoAggregate.projectInterviewSessionFor(engineerId)`の公開シグネチャは無変更のため、UI/既存テストの呼び出し箇所は一切変更不要だった。全修正後、`flutter test test/game/public_demo`（980件）・`test/ui/public_demo`（741件）・`flutter analyze`・`git diff --check`いずれも再green確認済み。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない。** Phase 1c（候補案件比較UI）は本セッションでは未着手のまま——次にParallel Sales/Offer Selectionへ着手する場合は、このエントリが指すResult Reportの「Known limitations / unresolved Phase 1C」から開始する。HOME/Finance/Payroll/Matching式/Interview outcome式/salesCapacity semanticsはいずれも無変更。

### 2026-09-12（Issue #245 Finding #4 — Parallel Sales / Offer Selection Phase 1a「Domain Foundation」実装完了 / governing plan sync）

- **前回セッションのFresh Audit（直下のエントリ）で設計されたPhase 1aを実装した。** 開始時`git fetch origin`で`origin/main`が指定base SHA `e6717b8c0f237d1c6ae86f2deebdb823bcbfb728`（前回Fresh Audit + Phase B設計docのマージコミット）と完全一致していることを確認（drift無し）。
- 新規`PublicDemoOfferCandidate`/`PublicDemoOfferCandidateStage`（`lib/game/public_demo/public_demo_offer_candidate.dart`）と`PublicDemoWorkflowState.offerCandidates`を追加。`(engineerId, projectId)`単位でimmutable identity・lifecycle・serialization・legacy migration・lookup/upsert helper・validationを実装。**既存の`PublicDemoEngineerSales.stage`/`matchingProposals`/`projectInterviewSessions`/`recordOrder`/`assignOrderedForMay`はすべて無変更**——新domainはどの既存callerからも参照されない、純粋additive実装。
- **セルフレビューで重大な既存save破壊リスクを発見・修正**: 本番のsave/load gateである`PublicDemoSaveCodec`は厳密なround-trip比較を行い、additive fieldごとに専用migration spliceが必要な構造になっている——`offerCandidates`用のspliceを追加しなければ、このPhase 1aがmergeされた瞬間に**既存の全save**が読み込み不可能になっていた。`_withMigratedOfferCandidates`を追加し、専用テストで検証済み。
- schemaVersionは既存の全additive field（`matchingProposals`等）と同じ前例に従いbumpしていない（`schemaVersion`は"whole-envelope compatibility"のgateであり、per-field追加はsplice機構で扱う既存方針を踏襲）。
- `flutter analyze`（全体）issue無し、`flutter test test/game/public_demo`（944件）・`test/ui/public_demo`（741件）すべてPASS、`git diff --check`クリーン。詳細・security self-hardening findings・known limitations・Phase 1bへのhandoffは`docs/reports/SES_FIRST-FUN-YEAR_Parallel-Sales_Phase1a_Result.md`。
- PR #254（`claude/ses-parallel-sales-phase-1a-vo0idf` → `main`）。Phase 1b（既存callerのcutover）/Phase 1c（比較UI）は本セッションでは未着手——次セッションの引き継ぎ事項として上記Result Reportに明記。

### 2026-09-12（Issue #245 Finding #4 — Parallel Sales / Offer Selection Fresh Audit完了、Phase B「設計のみ」判断 / governing plan sync）

- **Issue #245 Finding #4（並行営業/複数案件面談結果からの受注・辞退判断）についてFresh Auditを実施し、Phase B（詳細設計のみ、schema/domain実装なし）と判断した。** 開始時`git fetch origin`で`origin/main`が指定base SHA `afd34333c0e6a4f3db104e8159317bbdc068b544`と完全一致していることを確認（drift無し）。
- Fresh Auditの結論: 現行Public Demoの営業pipelineは`PublicDemoEngineerSales.stage`という**エンジニア1人につき1個のscalar**が、面談進行カーソルと受注/アサイン適格性の証明を兼務しており、`matchingProposals`/`projectInterviewSessions`もいずれも1エンジニアにつき1件のみ保持（新規が既存を置換）。`availableEngineersForMatching`は`clientInterviewPassed`/`ordered`のエンジニアをMatching対象から除外するため、1案件に合格すると別案件を並行して面談すること自体が構造的に不可能——これがFinding #4の症状の直接原因であることを、実コード（`public_demo_sales.dart`/`public_demo_workflow_state.dart`/`public_demo_aggregate.dart`）から確認した。
- 本家Main Game側には`ProjectProposal`+`Offer`（engineerId単位で複数保持、受注時に同一engineerの他offerを自動`declined`にする`game_engine.dart:372-380`）という、まさに同じ要件を満たす実装が既に存在することを確認したが、Issue #245自身の非ゴール（「Main Game側との全面統合はしない」）に従い、統合はせずパターン参照のみとした。
- 受注適格性の証明をエンジニア単位からエンジニア×案件単位（新設`PublicDemoOfferCandidate`）へ移す設計を提案。これは`assignOrderedForMay`/`recoverLateYearAssignment`/`_validateForPersistence`が依拠する既存のunforgeable-record防御機構（WORKFLOW-STATE-1AB FIX1〜FIX7、PR #214/#215/#216のCodex P1/P2 fix群）に影響する真のschema変更であり、独立設計レビューなしに1セッションで実装することは「無理な実装」のリスク（二重受注・sales slot二重消費・save破損）を伴うと判断した。この判断はIssue #245自身が既に想定していたもの（「大きなstate/schema redesignが必要ならこのIssueで即実装せず、設計Phaseへ分離する」）であり、同日merge済みのPR #247も同じ結論（Finding #4は「未実装（指示通り）」）に達している。
- Phase 1a（domain-only、`offerCandidates`+migration）/Phase 1b（既存caller切替）/Phase 1c（比較UI）への分割、legacy save migration計画、必須テストmatrix（18シナリオ）まで詳細設計として作成した。production/test codeは無変更（docs-onlyコミット）。
- 詳細: `docs/reports/SES_FIRST-FUN-YEAR_Parallel-Sales_Result.md`。
- 本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない。次にParallel Sales/Offer Selectionへ着手する場合は、このエントリが指すResult Reportの「Phase 1a」から開始する。Finance/Payroll/Matching outcome formula・HOME・5-tab構造はいずれも無変更。

### 2026-09-12（Issue #248完了 — Applicant→Engineer Data Preservation / SkillSheet Expansion、Codex P1修正込み / governing plan sync）

- **Issue #248（PR #249）を実装完了。** First Fun Yearの採用判断を「評価値で選ぶ」から「候補者の経験・技術・給与を比較して採用し、その人物固有の能力が入社後の社員/SkillSheet/案件適性へ継続する」ループへ改善する施策。Fresh Audit（実コードベース。issueが参照した`docs/reports/SES_DATA-ASSET_FULL-INVENTORY_2026-09-12.md`はリポジトリ内に存在しないため、現在のコードを直接追跡）が、`PublicDemoEngineerRuntime.fromApplicant`が経験者採用者全員の`primaryLanguage`を無条件に`ProgrammingLanguage.java`へ、`techSkills`を`TechSkillLevels.zero()`へ固定していたことを確認した——社員タブの実力バー・SkillSheetの主言語チップ/実経験比較/技術スキルチップ・Matchingの言語/技術領域fit次元のいずれも、この既存authorityが常に空/ゼロだったため実際には機能しておらず、採用した人物の技術情報が「Java・スキルなし」という汎用値へ事実上置き換わっていた（本Issueが問題視する「同一汎用社員データへの置き換わり」そのもの）。
  - **Applicant→Engineer continuity（Phase 1）**: `fromApplicant`に、既存の`PublicDemoSeededRecruitmentGenerator.regenerateDomainApplicant`（Recruitment Interview工程が既に使用している、`(runSeed, applicantId)`のみから再導出する既存機構、新規save data不要）で復元した実際の生成元`Applicant`を渡せるようにし、実際の`mainLanguage`/`languageSkills`/`techSkills`を通すよう修正した。`app-01`/`app-02`/`free-template-*`の旧hand-authoredプールは`regenerateDomainApplicant`が`null`を返すため、既存のフォールバック（Java固定・ゼロ技能）を完全に維持——legacy save/挙動は無変更。**save schema変更なし**（`PublicDemoEngineerRuntime`のJSON形状はテストで検証済みのまま無変更）。この1点の修正だけで、社員タブ・SkillSheet・Matchingの既存表示ロジック自体は無変更のまま、実データを表示するようになった。
  - **Recruitment比較UX（Phase 2）**: 応募者カードに「経験｜希望/確定給与」行を初回表示（`applied`段階）から追加した——いずれも面談前から既に非隠匿・résumé-level事実（先行Phase 2レポートに明記済み）であり、従来は面談実施後（`interviewed`段階）まで表示されていなかった表示上のギャップを解消。面談でのみ判明する`interviewScore`/`acceptanceScore`/`salesSkillFit`は引き続き非表示のまま。
  - **PRレビューP1修正（Codex broad review、本エントリと同一PR内で対応）**: 「recruitment-<month>-<medium>-<slot>形式のIDのみでは生成元の証明にならない」という指摘——Phase 2（Random Recruitment）導入前の旧固定/循環テンプレートプール（`PublicDemoRecruitmentCalculation`の旧デフォルト）も同じID形式を使っていたため、その頃の旧saveに残る未入社applicantを、IDだけを根拠に`regenerateDomainApplicant`で無関係な人物のプロファイルへ置き換えてしまう経路が存在した。`PublicDemoSeededRecruitmentGenerator`に`regenerateProjectedApplicant`（`generate()`と同じ per-slot projectionを`(runSeed, id)`のみから再構成）と`verifiedSourceApplicantFor`（再構成結果が実際に保存されているapplicantの résumé-visible fields — name/resumeSummary/experienceMonths/salesSkillFit/interviewScore/acceptanceScore/requestedMonthlySalary — と完全一致する場合のみ`sourceApplicant`として採用し、一致しなければ`null`＝既存フォールバックへ）を追加し、両materialization call siteをこれ経由に変更した。新しいschema/provenance fieldは追加していない。
  - `flutter analyze`（プロジェクト全体）No issues、`test/game/public_demo`全体（872件）・`test/ui/public_demo`全体・`git diff --check`いずれもgreen。新規focused test（`public_demo_issue248_applicant_engineer_continuity_test.dart`: language/techSkills/confirmedLanguages continuity、legacy-fixture no-op、inexperienced-hire no-fabrication、toJson key-set/round-trip、SkillSheet/Matching反映確認、実際のproduction join pipelineでのend-to-end確認、およびCodex P1修正の旧テンプレIDなりすまし拒否・legacy fallback確認・duplicate/retry確認の計11件、`public_demo_issue248_recruitment_comparison_display_test.dart`: 360x800/390x844×TextScaler 1.0/1.3の比較行表示・重複なし確認の計5件）。
  - 詳細・authority map・schema影響・legacy save挙動・テスト証跡は`docs/reports/SES_FIRST-FUN-YEAR_Applicant-Engineer-Data-Preservation_Result.md`を参照。PR: https://github.com/perusonao/smile_enjoy_story/pull/249 。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない。** 本Issueは#235/#231と同じくPrioritized backlog表のP2「採用・社員マネジメント強化」（「採用・給与・昇給・定着が一連の経営判断になる」）に近い、Applicant→Engineer continuity改修として扱う——First Fun Yearを最優先とする既存方針、Visual Complete系列やApril→March human replayの実行順自体は本エントリ以前と同じ。Finance/Payroll/Matching outcome formula・HOME・5-tab構造はいずれも無変更。

### 2026-09-11（Employee Status Unified Display完了 — 社員Player-facing status一本化 / governing plan sync）

- **Employee Status Unified Display（Fresh Audit → 実装）を完了。** READ-ONLY Fresh Audit（`docs/reports/SES_FIRST-FUN-YEAR_Employee-Status-Unified-Display_Fresh-Audit.md`）が確認した「社員のPlayer-facing status判定が社員タブ/HOME/SkillSheetの3〜4箇所で独立に重複実装されている」問題のうち、社員タブとSkillSheetを対象に統合を実装した。新規`PublicDemoEmployeeStatusResolver.resolve(...)`（純粋関数、`lib/ui/public_demo/public_demo_employee_status_resolver.dart`）が唯一のplayer-facing status（label+tone）判定箇所となり、旧`_currentEmployeeStatusLabel`/`_employeeStatusTone`（社員タブ）と、SkillSheetの2箇所（`_openSkillSheetReview`/`_viewEmployeeSkillSheet`、いずれも従来raw `engineerStatus(engineer)`を直接渡していた）を置き換えた。
  - **Fresh Auditが確認した2件の不整合を修正**: (1) `ordered`かつ`assignedEngineerIds`済みの社員のSkillSheetが、社員タブ/HOMEが既に「参画中」と表示している同一社員に対して、stale「翌月参画予定」を表示し続けていた — 解消。(2) field-sales-ready（または営業中等）な社員が今月分の社内研修も選択している場合、ラベルは正しい値のままバッジ色だけが研修（training）色になっていた — `trainingSelections`はresolverの入力から完全に除外し、labelとtoneを常に同一のresolve呼び出しから生成することで構造的に解消。
  - **実装中に追加で発見した関連P2も同時修正**: 旧`_employeeStatusTone`は参画中判定を`_currentlyAssignedEngineerIds`のみで行い、旧`_currentEmployeeStatusLabel`の`stage == ordered`要件を伴っていなかった。`PublicDemoWorkflowState.endAssignment`が7月未満で「行を残したままstageをwaitingへ戻す」ケース（当月分の売上はendAssignment後も引き続きカウントされる、ドキュメント済みの挙動）でこの2つが乖離し得た——resolverは両方を1つの条件（`stage == ordered && isCurrentlyAssigned`）に統合し、この乖離も解消した。
  - **domain authority・save schema・経済バランスは無変更**: `PublicDemoSalesStage`/`PublicDemoWorkflowState.assignedEngineerIds`/`PublicDemoEngineerRuntime.isReadyForFieldSales`/`fieldSalesCapabilityRequirement`/`PublicDemoState.trainingSelections`はいずれも無変更。resolverは既存の`engineerStatus`（生ステージlabelの唯一のSSOT）を再実装せず、呼び出し元が計算済みの値を渡す設計。`schemaVersion`は`1`のまま。
  - **HOME Freeze**: HOME自身の`_officeStageStatusFor`は今回のPRでは統合していない（#231/#235/#236と同じ既存の判断を踏襲——HOME所有コードへは挙動保存的な変更であっても触れない）。HOMEは引き続き同じ既存事実（`stage == ordered && assignedEngineerIds`）を独立に読んでいるため、事実として食い違うことはない。HOME Freeze解除または「挙動保存的な内部リファクタは許容」という明示的な合意が得られ次第、追随可能な状態にしてある。
  - 社員カードへ新しいCTA行は追加していない。既存の4段階情報階層（社員一覧・現在状態 → 今やるべき社員アクション → 参画中案件 → 成長・SkillSheet・研修）とモバイル密度は維持。
  - `flutter analyze`（プロジェクト全体）No issues。新規focused test 2ファイル（`public_demo_employee_status_resolver_test.dart`: resolverの全status・priority・training非干渉のpure unit test、`public_demo_employee_status_unified_display_test.dart`: SkillSheet参画中修正・training選択済み時のlabel/tone一致・360x800/390x844×TextScaler 1.0/1.3の実画面widget test）。既存`test/ui/public_demo/`全体・`test/game/public_demo/`全体、いずれもgreen（件数・詳細はResult Report参照）。#233（`public_demo_issue231_employee_skillsheet_clarity_test.dart`）・#236（`public_demo_employee_roster_phase_b1_test.dart`）・#237（`public_demo_01_monthly_report_test.dart`/`public_demo_monthly_report_display_data_test.dart`）はいずれも無変更のまま green。
  - 詳細・authority trace・テスト証跡は`docs/reports/SES_FIRST-FUN-YEAR_Employee-Status-Unified-Display_Result.md`を参照。
- **PR #238レビューP1 follow-up（同日中に対応、mainへの初回マージ前）**: PR公開後のレビュー（Codex自動レビューP2 + owner P1）が、初回実装のresolverが依然として`skillSheet`/`selling`/`introduced`/各面談通過・不合格の6サブステージと、`ordered`未参画時に、Fresh Audit §4が明示する統一6値タクソノミー（研修が必要/営業可能/**営業中**/**参画予定**/参画中/待機）ではなく、呼び出し元から渡された生の`engineerStatus`ラベル（営業準備/案件紹介済/各面談通過・不合格/翌月参画予定）へfallbackし続けていた点を指摘した。`PublicDemoEmployeeStatusResolver.resolve`を`rawStageLabel`引数なしの`PublicDemoSalesStage`網羅的`switch`へ書き換え、6サブステージすべてを**営業中**、`ordered`未参画を**参画予定**（`ordered`+参画済みの**参画中**とは別ラベル）へ明示的に集約した——`switch`が網羅的になったため、将来`PublicDemoSalesStage`に新しい値が追加された場合はこのファイルがコンパイルエラーになる（サイレントに生ラベルへ逃げない）。既存の生ステージ`engineerStatus`switch自体（`PublicDemoSalesProgress`のstepper・営業タブが引き続き参照する詳細表示）とHOME（`_officeStageStatusFor`、依然resolver未統合）は無変更。この修正により、HOMEと社員タブ/SkillSheetの間の文言差は「待機 vs 研修が必要/営業可能」に加えて「翌月参画予定 vs 参画予定」「営業準備等の生サブステージ vs 営業中」にも広がった——これは新たな不整合ではなく、HOME Freezeにより意図的に未統合のまま残る既知の差分であり、コード内コメント（`_employeeStatusDisplayFor`）とResult Reportに明記した。新規/既存test更新: `public_demo_employee_status_resolver_test.dart`を7サブステージ全て**営業中**へ集約されることを固定するよう更新、`public_demo_employee_status_unified_display_test.dart`に実画面でのpipeline集約（`selling`ステージ→社員タブ・SkillSheet双方で営業中）と`ordered`未参画→参画予定のwidget testを追加、既存`public_demo_employee_ui_phase1_test.dart`の「ordered未参画は翌月参画予定を表示する」テストを新ラベル「参画予定」へ更新（意図的な文言変更に伴う既存assertion更新——#231等の過去の同種修正と同じ扱い）。`flutter analyze`（プロジェクト全体）No issues、focused tests・`test/ui/public_demo`全体・`test/game/public_demo`全体・`git diff --check`いずれもgreen（件数・詳細はResult Report参照）。同一PR #238・同一branchへcommit/pushのみ（新PR・新規Broad Reviewは実施していない）。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない。** 本タスクは`docs/decisions/SES_FIRST-FUN-YEAR_NEXT-PRIORITIES_2026-09-10.md`の実行順4「Employee lifecycle status clarity」（P1、2〜3h見積り）が指す作業そのものであり、#231/#235と同じくPrioritized backlog表のP3「Public Demo UX仕上げ」/「採用・社員マネジメント強化」に近いEmployee Status/Roster clarity改修として扱う——Visual Complete系列やApril→March human replayの実行順自体は本エントリ以前と同じ。

### 2026-09-10（Issue #232 Phase B完了 — Monthly Management Report Dialog/UI統合 / governing plan sync）

- **Issue #232のPhase B（Dialog/UI統合）を実装完了。** Phase A（`PublicDemoMonthlyReportSnapshot.fromAggregate`、read-only authority adapter）をそのままauthorityとして使用し、新規`PublicDemoMonthlyReportDisplayData`（pure presenter、`lib/ui/public_demo/public_demo_monthly_report_display_data.dart`）と新規`PublicDemoMonthlyReportDialog`（`StatelessWidget`+`AlertDialog`、`lib/ui/public_demo/public_demo_monthly_report_dialog.dart`）を追加し、5つの月末close handler（`april()`/`may()`/`june()`/`july()`/`closeOrdinaryMonth()`、`lib/ui/public_demo/public_demo_01_placeholder_screen.dart`）すべてに「既存Month Guard → 既存event → 既存closeX() → `_commitAggregate` → NEW Monthly Management Report → dismiss → `_resetMonthScroll()` → 既存HOME」の順で統合した。
  - close前に`final closedMonth = s.month;`で対象月をcaptureし、close後は新規`_maybeShowMonthlyReport(closedMonth)`が`PublicDemoMonthlyReportSnapshot.fromAggregate(_game, closedMonth: closedMonth)`を読むだけ（closeXを再実行しない）。`snapshot.isReady`のときだけReportを表示し、`notYetRecorded`/`staleClosedMonth`では表示しない。
  - 表示項目: 対象月、現金（月初→月末・増減）、売上・入金・売掛金、支出（合計・給与・固定費・賞与・研修費・採用費）、`netIncome`（純利益相当）、社員（参画人数/待機人数）、翌月入社予定（`confirmedNextMonthJoinApplicantIds`の氏名、既存`workflow.applicants`からの読み取りのみ）。ひよりコメントは新規`publicDemoMonthlyReportHiyoriComment`（pure function、AI生成なし）が`cashDelta`の符号と`waitingCount`/`assignedCount`のみで分岐する、安全な既存authorityのみを使う1〜2文。
  - **表示しない項目（Issue #232 Fresh Auditの既存GAPどおり）**: 今月の採用人数・受注人数・新規参画人数、参画人数の前月比。`joinedApplicantIds`の累積値を「今月の採用人数」として使っていない。新しい経済的しきい値も追加していない。
  - Bankruptcy/Year-Endの既存terminal UI（`_bankruptcyTerminalCard`/`PublicDemoYearEndResultCard`）はstate-driven（`s.isFinanciallyTerminal`/`s.fiscalYearCompleted`をbuild()内で読むだけ）のため無変更。Reportのdismiss後、既存のbuild()が同じ条件で再描画されるだけで、skip/duplicateは発生しない（widget testで確認）。
  - **save-schema変更なし**（`schemaVersion`は`1`のまま）。`PublicDemoMonthlyReportSnapshot`/`PublicDemoMonthlyReportDisplayData`/`PublicDemoMonthlyReportDialog`はいずれも`toJson`/`fromJson`を持たない非永続の表示専用クラス。Finance/Payroll/Recruitment/Assignment/Sales/月次決算/Month Guard/HOMEのロジックはいずれも無変更（closeXの呼び出し箇所・引数も無変更、追加したのはclose直後の読み取り専用Dialog表示のみ）。
  - **Known limitation**: Report表示中にreloadするとReport自体は消える（Phase B既知の制約として許容、Issue #232指示どおり）。domain state/save結果自体は正しく維持される（widget testで確認）。
  - `flutter analyze`（プロジェクト全体）No issues。新規focused test 2ファイル（`public_demo_monthly_report_display_data_test.dart`: presenter mapping + Hiyori分岐、`public_demo_01_monthly_report_test.dart`: 5 close handlers全部・dismiss後1回だけ月が進む・blocked/no-op closeでReportなし・Bankruptcy/Year-End既存UIとの共存・save/reload・360x800/390x844×TextScaler 1.0/1.3でoverflowなし）。既存Month Guard/single-month advance/Bankruptcy/Year-End/Employee clarity・roster関連suiteを含む`test/ui/public_demo/`全体・`test/game/public_demo/`全体、いずれもgreen（件数はResult Report参照）。新しいDialogを既存の月末closeフローへ挿入したことで、既存suiteのうち月末closeをUI経由（実際のCTAタップ）で駆動していたファイル（`public_demo_tab_test_helpers.dart`の共有ヘルパー`switchPublicDemoTab`/`dismissMonthGuardIfPresent`と、複数ファイルのローカルなclose用ヘルパー）へ、新規Reportの自動dismiss呼び出しを追加する形で回帰修正した（production authority/挙動は無変更、テストヘルパーのみの変更）。
  - 詳細・authority trace・設計・テスト証跡は`docs/reports/SES_FIRST-FUN-YEAR_Monthly-Management-Report_PhaseB_Result.md`を参照。PR: https://github.com/perusonao/smile_enjoy_story/pull/237 。
- **Prioritized backlog表のP1「月次結果・経営フィードバック改善」（2〜4h、「前月比・収支理由・危険要因が次の判断につながる」）は、本エントリで一部消化——収支理由（売上・支出内訳・純利益相当）とHiyoriコメントによる簡易な注意喚起（資金減少時の注意喚起、待機社員がいる場合の示唆）は実装したが、「前月比」（month-over-month比較）と、forward-lookingな資金危険（`PublicDemoCashStatusPresentation`の予測ベース危険）は本Phase Bでは統合していない（新しいauthority/しきい値を追加しないという制約の中で、既存の`PublicDemoMonthlyReportSnapshot`は単月のスナップショットのみを提供するため）。よって本行は依然「完了」に変更しない——事実のみを記録する。** Current execution order・Prioritized backlog tableの構成自体は変更しない。First Fun Yearの実行順（Visual Complete系列 → April→March human replay）自体は本エントリ以前と同じ。

### 2026-09-10（Issue #235 Phase A + Phase B-1完了、Codex P2修正・#233統合込み — Employee Roster Management Data / governing plan sync）

- **Issue #235のPhase A（READ-ONLY Fresh Audit）とPhase B-1（実装）を完了。** 社員一覧を「社員を経営資源として比較できる一覧」へ改善する施策。対象は`publicDemoOl`経験の社員タブ（`_employeeRosterSection`/`_employeeRosterCard`、`lib/ui/public_demo/public_demo_01_placeholder_screen.dart`）。
  - **Phase A（Fresh Audit）**: 氏名・年齢・性別・月給・スキル・経験年数・参画状況・単金の8項目についてauthorityを追跡した。氏名・月給・スキル・経験年数・参画状況の5項目は既存authorityがそのまま安全に参照可能（save-schema変更不要）。年齢・性別は**リポジトリ内のどこにも既存authorityが存在しない**（`prologue_engine.dart`のドキュメントコメントが示す通り、意図的にgender-blindな設計）。詳細は`docs/reports/SES_FIRST-FUN-YEAR_Employee-Roster-Management-Data_Fresh-Audit.md`（本エントリで`origin/main`へ取り込み。Phase A自体は別セッション/別ブランチ（コミット`a2d62ad`）で2026-09-10 14:03Zに実施済みのREAD-ONLY監査で、PRは作成されずmainに未反映だったため、Phase B-1の一部として本docsを本ブランチへ持ち越した）。
  - **Phase B-1（実装）**: Fresh Auditが「既存authorityでGO」と判定した5項目（氏名・月給・スキル・経験年数・参画状況）を`_employeeRosterCard`へ接続した。追加した主な表示は「経験年数・月給・単金」の1行（例: `経験 3 年 ｜ 月給 30万円 ｜ 単金 60万円`、未参画時は`単金 —`）——氏名・スキル（能力バー）・参画状況バッジは既存表示のまま無変更。
    - 経験年数: `PublicDemoEngineerRuntime.totalItExperienceMonths`（既存の`formatExperience()`を再利用、新規フォーマッタなし）。
    - 月給: `PublicDemoSalary.currentMonthlySalaryFor(employeeId, applicants:, month:)`（既存のPayroll authorityをそのまま呼び出し、UIローカル給与テーブルは追加していない）。
    - 年齢・性別は本Phaseで実装していない（Issue指示どおり）。UIローカルの仮値も追加していない。
  - **単金（PR #236へのCodex Broad Review P2「Use project-backed rates instead of always showing a dash」を受けた修正、reconcile時に実装）**: 当初のPhase B-1実装では「単金authorityはどこにも存在しない」と断定し全社員一律`—`表示にしていたが、Codexレビューにより**現行最新main（`d45e375`）でも、`PublicDemoAssignment.projectId`が実在する場合は`PublicDemoSeededProjectGenerator.regenerate(runSeed:, projectId:)`（`PublicDemoAggregate._industryByEngineerId`/`endAssignment`が同一案件解決に既に使っている既存authority）経由で`PublicDemoProjectCandidate.monthlyRate`を安全に取得できる**ことをFresh Authority Traceで確認し、修正した。新規`_currentUnitPriceDisplayFor(engineerId)`ヘルパーが、(a) `_currentlyAssignedEngineerIds`で真に参画中であること、(b) 対応する`PublicDemoAssignment.projectId`がnullでないこと、(c) `regenerate`が実在の候補を返すこと、の3条件を満たす場合のみ実案件単金（`candidate.monthlyRate`）を表示し、いずれか欠ける場合（待機社員・`projectId`がnullのlegacy/generic assignment・解決不能なid）は引き続き`単金 —`を表示する。**`PublicDemoRevenue.ratePerAssignedEngineer`（全社一律¥600,000）を個別契約単金として表示することは行っていない**——新しいAssignment/Finance domain変更・新しい単金データモデル・save schema変更はいずれも行っていない（既存authorityの新規接続のみ）。
  - **save-schema変更なし**（`schemaVersion`は`1`のまま）。Assignment生成・Finance計算・Revenue計算・Sales/Recruitmentロジック・Monthly Management Report・HOMEはいずれも無変更（`lib/ui/public_demo/public_demo_01_placeholder_screen.dart`の`_employeeRosterCard`と新規`_currentUnitPriceDisplayFor`ヘルパーのみ変更）。
  - **Package B（Issue #231 / PR #233、社員一覧の「営業可能」「研修が必要」理由caption）は2026-09-10 23:23 JSTにmainへマージ済み**（Merge commit `2abbef8`、直後のUpdate historyエントリ参照）。PR #236の本文・Result Reportに残っていた「PR #233はまだmainへマージされていない」という記述はreconcile時に修正した。最新`origin/main`への`git merge`によりPackage Bの`_currentEmployeeStatusLabel`の「営業可能」/「研修が必要」ステータスバッジおよび研修理由caption（`_employeeRosterCard`内、waiting かつ `!readyForFieldSales`の場合のみ表示）と、本Phase B-1の経験年数/月給/単金行は同一カード内で共存し、いずれの既存key・文言・`readyForFieldSales`等の既存authorityも変更していない。360x800/390x844×TextScaler 1.0/1.3で氏名・参画状況・営業可能/研修が必要理由caption・スキル・経験年数・月給・単金が同一カードに共存してもoverflowしないことを新規/既存テストで確認済み。
  - `flutter analyze`（プロジェクト全体）No issues、新規focused test（`test/ui/public_demo/public_demo_employee_roster_phase_b1_test.dart`）、既存roster関連suite（`public_demo_employee_ui_phase1_test.dart`、`public_demo_employee_visual_complete_test.dart`）、`test/ui/public_demo/`全体、`test/game/public_demo/`全体、いずれもgreen（件数・詳細はResult Report参照）。
  - 詳細・authority trace・テスト証跡は`docs/reports/SES_FIRST-FUN-YEAR_Employee-Roster-Management-Data_PhaseB1_Result.md`を参照。PR: https://github.com/perusonao/smile_enjoy_story/pull/236 。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない。** Issue #235はPackage Bと同じくPrioritized backlog表のP3「Public Demo UX仕上げ」／「採用・社員マネジメント強化」に近い、Employee Status/Roster clarity改修として扱う——Visual Complete系列（Employee Visual Complete → Sales Visual Complete → …）やApril→March human replayの実行順自体は本エントリ以前と同じ。年齢・性別のPhase B-2（追加的なsave-schema拡張、product decision前提）は、引き続き未着手のまま記録する。

### 2026-09-10（Issue #232 Phase A完了 — Monthly Management Report Result Snapshot / authority adapter / governing plan sync）

- **Issue #232のPhase Aのみを実装完了。** Fresh Audit（`docs/reports/SES_FIRST-FUN-YEAR_Monthly-Management-Report_Fresh-Audit.md`）のGO判定（Phase A/Phase Bの2分割推奨）に従い、月末の月次結果を安全に取得するための**read-only Result Snapshot / authority adapterのみ**を実装した。`PublicDemoMonthlyCashFlow.netIncome`（`revenue - totalOutflow`、1行の非永続derived getter）と、`PublicDemoMonthlyReportSnapshot.fromAggregate`（`PublicDemoState.latestMonthlyCashFlow`/`PublicDemoWorkflowState.assignedEngineerIds`を読むだけの新規クラス、close/commandを一切呼ばず、stale month mismatchを型レベルでガード）を追加した。
  - **Phase B（月末Management Report Dialog/UI、`public_demo_01_placeholder_screen.dart`への統合）は本エントリの対象外・未実装のまま。** 「月次結果・経営フィードバック改善」（Prioritized backlog表P1、「前月比・収支理由・危険要因が次の判断につながる」）のうち、本エントリはその**土台となるauthority adapterの消化のみ**であり、このP1項目自体は未完了のまま残る。Dialog/UIはPhase B（別Issue/別タスクとして今後着手）で扱う。
  - Finance/Payroll/Recruitment/Assignment/月次決算/HOME/save schema（`schemaVersion`）はいずれも無変更。月内delta（今月の応募数・面談数・新規受注数）はFresh Auditで確認された既存authorityのGAP（発生月を示す永続フィールドが存在しない）のため、Phase Aでは実装していない。
  - `flutter analyze`（プロジェクト全体）No issues、新規focused test 1ファイル14件（`public_demo_monthly_report_snapshot_test.dart`）+ 既存`public_demo_monthly_cash_flow_test.dart`への追加3件、プロジェクト全体`flutter test`いずれもgreen。
  - 詳細・authority trace・snapshot設計・テスト証跡は`docs/reports/SES_FIRST-FUN-YEAR_Monthly-Management-Report_PhaseA_Result.md`を参照。PR: https://github.com/perusonao/smile_enjoy_story/pull/234 。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない。** 本修正はPrioritized backlog表のP1「月次結果・経営フィードバック改善」枠（2〜4h）のうち、Phase A（authority adapterのみ）分の部分消化として記録する — この項目自体は未完了（Phase B待ち）であり、表の行は「完了」に変更していない。First Fun Yearの実行順（Visual Complete系列 → April→March human replay）自体は本エントリ以前と同じ。

### 2026-09-10（Issue #231 Package B完了 — Initial Employee / SkillSheet Gate Clarity / governing plan sync）

- **Issue #231（Package B）を実装完了。** #225 Human Replay → Package A（#229、PR #230、mainへ統合済み）に続く次P1として、初回4月に佐藤健（founding capability 78、営業可能）と鈴木葵（52、研修が必要）を社員タブの社員一覧（Section 1）だけで見分けられるようにした。Fresh Auditの結果、`_currentEmployeeStatusLabel`/`engineerStatus`が待機中の社員全員を一律「待機」と表示しており、既存authority（`PublicDemoEngineerRuntime.isReadyForFieldSales`/`fieldSalesCapabilityRequirement`=60、Section 2の既存lock bannerが既に読んでいた値と同一）が社員一覧側に一切反映されていなかったことが判明した。
  - `_currentEmployeeStatusLabel`/`_employeeStatusTone`が同じ既存authorityから「営業可能」/「研修が必要」を導出するよう変更し（新規`PublicDemoEmployeeStatusTone.readyForSales`を追加）、研修が必要な社員の社員一覧行にはSection 2のlock bannerと同一authorityを再利用した理由キャプション（例:「営業には実力60以上が必要（現在52）」）を追加した。`engineerStatus`自体・HOME側の`_officeStageStatusFor`・SkillSheet sheetの`statusLabel`は無変更（HOME Freeze維持）。
  - SkillSheet確認hard gate（`waiting→skillSheet→selling`）はFresh Auditの結果、read-onlyではあるがHOME Recommended Action設計authority（`home_recommended_action.dart`のP2帯）とCash Advisor（`PublicDemoCashAdviceSelector`）に組み込まれておりPackage Bのスコープ外であるため、**弱化/削除せず維持**（維持理由はResult Report参照）。
  - Sales/Employee/Recruitment/Finance/月次決算/HOME/save schema（`schemaVersion`=1）はいずれも無変更。
  - `flutter analyze`（プロジェクト全体）No issues、既存テスト3件（「待機中の社員全員が同じ表示」を前提としていたassertion）を更新、新規focused test 1ファイル3件を追加、`test/game/public_demo`+`test/ui/public_demo`+`test/widget_test.dart`（1389件）いずれもgreen。
  - 詳細・authority trace・gate維持理由・テスト証跡は`docs/reports/SES_FIRST-FUN-YEAR_Initial-Employee-SkillSheet-Clarity_P1_Result.md`を参照。PR: https://github.com/perusonao/smile_enjoy_story/pull/233 。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない。** 本修正はPrioritized backlog表のP3「Public Demo UX仕上げ」枠（3〜6h、「初見でも基本ループを理解できる」）のうちPackage B分の消化として記録する — First Fun Yearの実行順（Visual Complete系列 → April→March human replay）自体は本エントリ以前と同じ。production code以外のtests/workflowも本エントリの対象範囲（Employee tab presentation）に限定される。

### 2026-09-10（Issue #229完了 — Public Demo Opening Context Package A / governing plan sync）

- **Issue #229を実装完了（PR #230、Package Aのみ）。** #225 Human Replayで発見されたPublic Demo初回プレイのOpening理解ギャップ（目的・初期資金・毎月の固定支出・売上ゼロを継続した場合の倒産リスクを理解しないまま4月の通常操作に入ってしまう）のうち、Package A（Opening Context画面の追加）を実装した。`PublicDemo01PlaceholderScreen`に、ブラウザ単位で一度だけ表示するOpening Context画面（目的・初期資金・毎月の固定費・倒産リスク・最初にすること + 既存のひよりナビゲーター紹介 + 「4月の経営を始める」CTA）を追加し、表示済み状態は新規の`PublicDemoOpeningMarker`（`SharedPreferences`、既存save schemaとは完全に独立したisolated key）で管理する。画面に表示する金額（初期資金¥4,000,000・月次固定費¥800,000）はいずれもcopyへハードコードせず、既存のFinance/Payroll authority（`PublicDemoState.aprilStart().cash` / `PublicDemoSalary.baselineMonthlyExpenses`）からそのまま取得している。Finance/Sales/Employee/月次決算のauthorityおよびsave schema（`schemaVersion`）は変更していない。
  - 既存の約80件のPublic Demo widget testとPlaywright e2e suiteへの影響を避けるため、`PublicDemoOpeningMarker`の既定コンストラクタはinert（常に「表示済み」）とし、実プレイヤーの入口（`main.dart`）でのみ`.persistent()`を明示的に使用する設計とした（既存の`?e2e=1`と同じ分岐でe2e specファイルは無編集）。詳細は`docs/reports/SES_FIRST-FUN-YEAR_Opening-Context_P1_Result.md`§4を参照。
  - Package B（初期社員＋SkillSheet導線、SkillSheet hard gate変更、Employee画面再設計等）は本Issueの対象外のまま未着手。
  - `flutter analyze`（プロジェクト全体）No issues、変更ファイルを直接カバーする対象suite群（`test/game/public_demo` 842件、`test/ui/public_demo` 522件、`test/widget_test.dart` 11件、新規focused test 3ファイル23件）、プロジェクト全体`flutter test`（2170件）いずれもgreen。
  - 詳細・authority trace・persistence/replay検証マトリクス・テスト証跡は`docs/reports/SES_FIRST-FUN-YEAR_Opening-Context_P1_Result.md`を参照。PR: https://github.com/perusonao/smile_enjoy_story/pull/230 。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない。** 本修正はPrioritized backlog表のP3「Public Demo UX仕上げ」枠（3〜6h、「初見でも基本ループを理解できる」）のうちPackage A分の消化として記録する — First Fun Yearの実行順（Visual Complete系列 → April→March human replay）自体は本エントリ以前と同じ。production code/tests/workflowは本docs-only追記で変更していない。
- 本エントリはPR #230のCodex Review P1（「governing plan（本文書）が#229完了を反映しておらず、以降の優先順位判断を誤らせ得る」）への対応。

### 2026-09-10（Issue #227完了 — 受注翌月Assignment materializeのP1修正 / governing plan sync）

- **Issue #227を実装完了（PR #228）。** #225 Human Replay → #226 Focused Audit（verdict: A — REAL P0/P1 PROGRESSION DEFECT）で発見された、First Fun Year本体の進行整合性に関わるP1回帰を修正した: 4月に真正受注（`engineer.stage == ordered`かつ真正なPhase 6面談合格）したエンジニアの`PublicDemoAssignment`が、5月中は一切存在せず、5月の月次決算（`closeMay`）が実行されて初めて生成されていた — 受注の1か月後ではなく2か月後の参画になっていた。社員/オフィスタブの状態表示・研修可否・参画中案件カードはいずれも`workflow.assignments`/`assignedEngineerIds`を読むため、既に正しかった売上側の`engineersAssigned`カウンタと5月中ずっと不整合を起こしていた。
  - **修正**: `PublicDemoAggregate.closeApril()`が、`closeMay()`が既に使っていた既存のドメイン権威`PublicDemoWorkflowState.assignOrderedForMay()`をそのまま呼ぶようにした（新しい割当式は追加していない）。同メソッド自体は、1シーズンに1回だけ呼ばれる前提の「毎回全ロスターを再構築する」実装から、既存エントリ（`nextOrderStatus`/`replacementStage`/`fieldEvaluation`/`projectId`/`monthsCredited`）を保持する冪等なupsertへ変更した — 4月→5月で2回目の呼び出しが発生するようになったため、これをしないと5月中の決定が5月決算時に無言で破棄される回帰を新たに生んでいた。
  - 次順序CTA（「7月分の発注を確認」）のタイミング早期化、6月以降（6月→7月・7月以降）の受注→参画タイミング、save/reload・リトライ冪等性・真正projectId保持は、いずれも既存の月ゲート・別機構（`recoverLateYearAssignment`等）により無影響であることをコードレベルで確認済み。
  - `flutter analyze`（プロジェクト全体）No issues、変更ファイルを直接カバーする対象suite群（workflow state/aggregate/monthly close/month guard/persistence/save codec、#220・#222・#224回帰含む）、プロジェクト全体`flutter test`（2152件）いずれもgreen。
  - 詳細・root cause・before/after状態遷移表・テスト証跡は`docs/reports/SES_FIRST-FUN-YEAR_Order-Assignment_Timing-Fix_Result.md`を参照。PR: https://github.com/perusonao/smile_enjoy_story/pull/228 。
- **本エントリはCurrent execution order・Prioritized backlog tableの構成自体は変更しない。** 本修正はPrioritized backlog表のP0「年間進行Blocker修正」枠（1件0.5〜3h）の消化として記録する — First Fun Yearの実行順（Visual Complete系列 → April→March human replay）自体は本エントリ以前と同じ。production code/tests/workflowは本docs-only追記で変更していない。
- 本エントリはPR #228のCodex Review P1（「governing plan（本文書）が#227完了を反映しておらず、以降の優先順位判断を誤らせ得る」）への対応。

### 2026-09-08（CORE-GAMEPLAY Phase 4.5完了 — Recruitment/SkillSheet authority是正）

- **CORE-GAMEPLAY Phase 4.5を実施。** Phase 5（Matching）着手前の必須是正として、Phase 1-4完了時点で残っていたRecruitment/SkillSheet周りの authority 不整合を修正した（`docs/reports/SES_CORE-GAMEPLAY_Phase4.5_Recruitment-SkillSheet_Result.md`）:
  1. **新規ゲーム開始時の応募者0人化** — `PublicDemoWorkflowState.initial()`が内部的に保持していたapp-01/app-02の固定ペア（4月存在・5月UI解禁）を初期applicantsから除去し、`recruit()`（Phase 2の`PublicDemoSeededRecruitmentGenerator`）のみを通常プレイの唯一の応募者発生経路とした。app-01/app-02定数自体はlegacy save/testの互換性のためにのみ残置。
  2. **表記統一** — Employee/Sales等の利用者向け表記を「スキルシート」に統一（内部クラス識別子は無変更）。
  3. **入社前スキルシート導線の真実性** — 「スキルシート確認」系ボタンの実体表示を候補者の実データに合わせ、面談質問でのみ判明する情報（interviewScore/acceptanceScore/salesSkillFit等）は入社前スキルシートから除外。
  4. **社員スキルシートの常時参照可能化** — 社員タブの一度きりのゲーティングとは独立に、いつでも当該社員のスキルシートを開けるエントリポイントを追加し、Sales側からも同じ表示構造を再利用可能にした（Phase 5 Matchingでの再利用を想定）。
- **本エントリはFirst Fun Yearの「Current execution order」「Prioritized backlog」を変更しない。** Phase 4.5はCORE-GAMEPLAYトラックの一部であり、HOME/Employee/Sales/Accounting/Menu Visual作業やApril→March human replayの優先順位・スコープを変更していない。Finance/Month transition authorityも無変更。
- Phase 4.5のresult reportに、Phase 5（Matching）へのhandoffポイント（`PublicDemoSkillSheetSheet.show(...)`／`PublicDemoCandidateSkillSheetSheet.show(...)`の直接再利用）と既知の制約を記録済み。

### 2026-09-08（CORE-GAMEPLAY Phase 1-4完了 — governing plan初出記録）

- **CORE-GAMEPLAY Phase 1-4が完了した。** First Fun Year本体（HOME/Visual/April→March replay）とは別建てで並行進行してきた施策系列で、本文書には従来一度も記載していなかった:
  1. Phase 1 — Seeded RNG基盤（PR #201、`docs/reports/SES_CORE-GAMEPLAY_Phase1_Seeded-RNG_Result.md`）
  2. Phase 2 — Random Recruitment（PR #202、`docs/reports/SES_CORE-GAMEPLAY_Phase2_Random-Recruitment_Result.md`）
  3. Phase 3 — Recruitment Interview（PR #203、`docs/reports/SES_CORE-GAMEPLAY_Phase3_Recruitment-Interview_Result.md`）
  4. Phase 4 — Random Projects（PR #204、`docs/reports/SES_CORE-GAMEPLAY_Phase4_Random-Projects_Result.md`）
- Phase 1-3はいずれも本文書を一度も更新せず、各Phase自身のresult reportのみで追跡されていた（`git log -- docs/decisions/SES_DEVELOPMENT-PRIORITY_2026-09-02.md`で確認済み — 本エントリが本文書における"CORE-GAMEPLAY"の初出）。Phase 4のPRレビュー（Codex自動レビュー、PR #204）でこの空白を指摘され、著者確認の上、本エントリとして遡及的に記録する。
- **本エントリはFirst Fun Yearの「Current execution order」「Prioritized backlog」を変更しない。** CORE-GAMEPLAY Phase 1-4はFirst Fun Year本体の実行順とは独立した並行トラックであり、いずれのPhaseもHOME/Employee/Sales/Accounting/Menu Visual作業やApril→March human replayの優先順位・スコープを変更していない。
- Phase 4のresult reportはPhase 5（Matching）へのhandoffポイント（`PublicDemoAggregate.projectCandidatesForMonth`ほか）を記録済み。次Phaseの着手判断・優先順位付けは本文書のFirst Fun Year方針とは別に行う。

### 2026-09-07（SES TAB UI Visual Reference Canonicalization — Accounting UI Phase 1完了とのreintegration）

- PR #193（本ブランチ）に、PR #192でmainへマージされた「Accounting UI Phase 1完了」（直下のUpdate historyエントリ参照）を`git merge origin/main`で取り込んだ。取り込みは`docs/decisions/SES_DEVELOPMENT-PRIORITY_2026-09-02.md`の「Current execution order」「次順序」「Prioritized backlog table」で発生したconflictのみで、`docs/design/`配下（Visual SSOT・Canonical Reference・README）はconflictなし・無変更。
- 「Current execution order」「次順序」「Prioritized backlog table」を、Accounting UI Phase 1完了（origin/main側の記述をそのまま採用）とVisual Complete計画（本ブランチ側の記述）の両方を反映するよう再構成した: 1. Accounting UI Phase 1（完了）→ 2. NON-HOME Visual Fresh Audit → 3. Employee Visual Complete → 4. Sales Visual Complete → 5. Accounting Visual Complete → 6. Menu Visual Complete → 7. 5-tab Visual Review → 8. April→March Human Replay。
- Canonical 7 PNG（`docs/design/references/SES_TAB-UI_REFERENCE_2026-09-05/`）のpixel内容・sha256、修正済みの`02_Employee_DetailedLayout.png`/`03_FiveTabs_LayoutOverview.png`名称、`docs/design/SES_NON-HOME-UI_VISUAL-SSOT.md`の内容はこのreintegrationで一切変更していない。Accounting production code、HOME、gameplay/domain/save/finance/balance/month authorityも無変更。

### 2026-09-07（Accounting UI Phase 1完了 / governing plan sync）

- **Accounting UI Phase 1を実装。** 会計タブ（`_buildAccountingTab`、`lib/ui/public_demo/public_demo_01_placeholder_screen.dart`）を、単一`Column`にフラットに並んでいた月次収支カード・支出サマリー・（月により）夏季賞与カード/8月開始結果・（完了時）Year-Endカードから、5段階の情報階層を持つセクション構成へ再設計した: 1) 現在の資金状態（`_accountingFundStatusSection`、新規 — `PublicDemoState.cash`/`financialStatus`の常時表示スナップショット）、2) 今月の収支（`_accountingMonthlyBalanceSection` — 既存の月次収支カード＋支出サマリーをそのまま移動）、3) 将来の資金予測・リスク（`_accountingForecastSection`、新規 — 既存の`PublicDemoCashForecast`/`PublicDemoCashStatusPresentation`をHOMEの`_cashForecastAdvice`と並ぶ第二の呼び出し元として直接読み取り表示）、4) 今月必要な経営判断（`_accountingDecisionSection` — 7月の夏季賞与決定カードをそのまま移動）、5) 月次結果/Year-End（`_accountingMonthlyResultSection` — 8月開始結果ナラティブ＋`PublicDemoYearEndResultCard`をそのまま移動・統合）。
  - Section 2/4/5は既存のカード・key・月ゲート・eligibility判定を1つも変更せず、そのままセクションメソッドへ移動しただけ。Section 1/3は新規セクションだが、いずれも既存authoritativeフィールド／既存の純粋モデル（`PublicDemoCashForecast.forecast`/`PublicDemoCashStatusPresentation.fromForecast`、共にPR #153/#154由来）の読み取りのみで、新しい計算式・閾値・永続フィールドは一切追加していない。
  - **IMPORTANT FIX（タスクが参照したFresh Auditが実際にはリポジトリ内に存在せず、本タスクが実測ベースで自ら確認した問題）**: `PublicDemoFinanceSummarySection`の見出し「今月の支出予定」は、5月以降は実際には`PublicDemoState.latestMonthlyCashFlow`（直近確定月の実績）を表示しており、今月の予定ではなく先月実績を偽って表示していた。`PublicDemoFinanceSummaryModel`に`isSettled`（既定`false`）を追加し、決算前（4月）は「今月の支出予定」、決算後（5月〜）は「前回確定の支出（給与・固定費）」へ見出しのみを分岐させた。給与・固定費の金額自体は1円も変更していない。
  - 付随して、`PublicDemoMonthlyCashFlowCard`の内訳行（`_Row`）がTextScaler 2.0で横overflowする既存の潜在バグを新規テストで発見し、値表示を`Flexible`+`FittedBox(scaleDown)`化して解消した（表示のみの修正、金額・Finance計算は無変更）。
  - HOME（`lib/presentation/home/`配下）、Employee UI Phase 1、Sales UI Phase 1、Domain（`lib/game/public_demo/`配下）、Save/schema、Finance/Balance、Month transition、Year-End authorityは無変更。
  - Sales UI Phase 1（PR #191）が作業中にmainへマージされたため、実装・テスト完了後に`git fetch origin main`→`git merge origin/main`でコンフリクトなく再統合し、統合後に全focused testsおよび`test/game/public_demo`+`test/ui/public_demo`（904件）を再実行して緑を確認した。
  - 詳細・変更ファイル・テスト結果は`docs/reports/SES_NON-HOME-UI_ACCOUNTING_Phase1_Implementation_Result.md`を参照。
- **次のproduction priorityを以下の順に更新する**（本文書冒頭「Current execution order」および直後のPrioritized backlog tableも同時に更新済み。上記reintegrationエントリの通り、その後Visual Complete計画を挟んで更に更新済み）:
  1. April→March human replay

### 2026-09-07（Sales UI Phase 1完了 / governing plan sync）

- **Sales UI Phase 1を実装。** 営業タブ（`_buildSalesTab`、`lib/ui/public_demo/public_demo_01_placeholder_screen.dart`）を、月ゲートで中身が変わるだけの平坦なカードリスト（`_salesTabItems`）から、Employee UI Phase 1と同型の4段階の情報階層を持つセクション構成へ再設計した: 1) 現在の営業・採用状況（`_salesOverviewSection`、新規）、2) 今やるべき営業アクション（`_salesNextActionCards` — 求人媒体カード、5月）、3) 採用・候補者進捗（`_salesApplicantProgressCards` — 応募者ファネル、5月）、4) 案件・参画/継続状況（`_salesProjectStatusCards` — 案件決定カード6月＋7月結果ナラティブ）。
  - Section 2〜4は既存のカード・key・月ゲート・eligibility判定を1つも変更せず、そのまま3つのメソッドへ分割移動しただけ。新しいゲームルールは追加していない。全セクションが空の場合にのみ、既存の真実の空状態（PUBLIC-DEMO-HOME-UI-3C由来、Issue #173／PR #174 Codexレビュー分を含め無変更）を表示する条件は、旧`_salesTabItems.isEmpty`と完全に同一。
  - Section 1（新規）は、`PublicDemoState.salesRemaining`/`salesCapacity`、`workflow.applicants`（`hasJoined`でフィルタ）、`workflow.assignments`（`nextOrderStatus`でフィルタ）という既存authoritativeフィールドのみから、営業残・候補者数・案件数（うち検討中件数）を常時表示する。待機/参画中の社員頭数はHOME KPI・Employee rosterと重複するため意図的に表示していない。
  - **事前調査で発見した既存の事実**: `PublicDemoWorkflowState.initial()`は4月時点から既定の候補者プール（`publicDemoMayApplicants`、2名）を保持しているが、応募者ファネル自体（Section 3）は引き続き5月より前には描画されない。Section 1の候補者カウントをこの理由で`s.month < 5`のとき常に0を返すようガードし、画面上どこからも確認・操作できない数字を表示しないようにした（表示上の判断であり、応募者ファネルの既存月ゲートと完全に一致させただけ）。
  - **将来候補として記録（未着手）**: `canUseRecruitmentMediaInMonth`はドメイン上4〜8月の求人媒体利用を既に許可しているが、営業タブのUIは旧実装から変更せず5月のみ求人媒体カードを描画する。この既存eligibilityとUI描画月の不一致は、Sales gameplay authority/eligibility変更禁止の指示を厳守するため本Phaseでは意図的に手を付けず、Phase 2以降の候補として記録した（詳細: `docs/reports/SES_NON-HOME-UI_SALES_Phase1_Implementation_Result.md`）。
  - HOME（`lib/presentation/home/`配下）、Employee UI Phase 1（`_buildEmployeesTab`及び4つの`_employee*Section`）、Domain（`lib/game/public_demo/`配下）、Save/schema、Finance/Balance、Month transition、Sales/Employee gameplay authority、Year-Endは無変更。
  - 詳細・変更ファイル・テスト結果は`docs/reports/SES_NON-HOME-UI_SALES_Phase1_Implementation_Result.md`を参照。
- **次のproduction priorityを以下の順に更新する**（本文書冒頭「Current execution order」および直後のPrioritized backlog tableも同時に更新済み）:
  1. Accounting UI Phase 1
  2. April→March human replay

### 2026-09-06（Employee UI Phase 1完了 / governing plan sync）

- **Employee UI Phase 1を実装。** 社員タブ（`_buildEmployeesTab`、`lib/ui/public_demo/public_demo_01_placeholder_screen.dart`）を、単一`Column`内の条件分岐カード列から、4段階の情報階層を持つセクション構成へ再設計した: 1) 社員一覧・現在状態（`_employeeRosterSection`、新規）、2) 今やるべき社員アクション（`_employeeNextActionsSection`）、3) 参画中案件（`_employeeActiveProjectsSection`、Active Project Visibility Phase 1のカードをそのまま統合）、4) 成長・SkillSheet・研修（`_employeeGrowthSection`）。
  - Section 2〜4は既存のカード・key・月ゲート・eligibility判定を1つも変更せず、そのままセクションメソッドへ移動しただけ。新しいゲームルールは追加していない。
  - Section 1（新規）は、`workflow.engineers`（既存の全社員ロースター）を1行ずつ列挙し、既存authoritativeフィールド（`PublicDemoState.engineersWaiting`/`engineersAssigned`、`PublicDemoEngineerSales.stage`、`PublicDemoWorkflowState.assignedEngineerIds`）のみから現在状態バッジと集計を表示する。新規の永続フィールドや集計ロジックは追加していない。
  - **stale「翌月参画予定」の社員タブ側を解消**: HOMEのOffice Stage表示はPOST-HOME-FREEZE Small-UX-Fixで既に修正済みだったが、社員タブの`ec(i)`バッジは当時明示的にスコープ外だった。本Phaseで社員タブ専用の`_currentEmployeeStatusLabel`を新規追加（HOME側の`_officeStageStatusFor`と同一ロジックだが独立したメソッド — HOME側のコードは1行も変更していない）し、実際に参画済みの`ordered`社員には「参画中」を表示するようにした。
  - 実装過程で、既存回帰テスト（`public_demo_01_home_consolidation_test.dart`の「待機」テキスト重複防止アサーション）により、Section 1の新規バッジと`ec(i)`カード自身のバッジが重複することが判明したため、`ec(i)`のバッジは削除し、現在状態表示をSection 1に一元化した（SSOTが求める「重複情報を減らす」の実践）。
  - HOME（`lib/presentation/home/`配下）、Domain（`lib/game/public_demo/`配下）、Save/schema、Finance/Balance、Month transition、Sales/Employee gameplay authority、Year-Endは無変更。`fieldEvaluation`は引き続き非表示。
  - 詳細・変更ファイル・テスト結果は`docs/reports/SES_NON-HOME-UI_EMPLOYEE_Phase1_Implementation_Result.md`を参照。
- **次のproduction priorityを以下の順に更新する**（本文書冒頭「Current execution order」および直後のPrioritized backlog tableも同時に更新済み）:
  1. Sales UI Phase 1
  2. Accounting UI Phase 1
  3. April→March human replay

### 2026-09-06（Active Project Visibility Phase 1完了 / governing plan sync）

- **Active Project Visibilityを実装（Phase 1）。** 社員タブに、参画中社員ごとのread-only「案件ステータス」カード（`activeProjectStatusCard`、`lib/ui/public_demo/public_demo_01_placeholder_screen.dart`内の新規メソッド）を追加した。表示項目は`engineerName`/`projectName`/`deliveryPressure`/`budgetHealth`の4項目のみで、いずれも既存の`PublicDemoAssignment`（`PublicDemoWorkflowState.assignments`）が既に持つフィールドの読み取りにとどまる。新規のpersist/Finance/save-schemaフィールドは追加していない。
  - 表示対象は`PublicDemoWorkflowState.assignedEngineerIds(month:)`が返す「その月に実際に参画中」の社員のみで、月による除外を設けていない — 8月〜翌3月（internal month 8-15）を含むどの月でも、参画が続く限りカードが表示され続ける。待機（waiting）社員には表示されない。
  - `fieldEvaluation`はPhase 1では意図的に非表示とした。現状のproduction経路では`PublicDemoAssignment.fieldEvaluation`は常にコンストラクタ既定値（50）のままで、`withAssignmentUpdate`の`fieldEvaluation`引数を渡す呼び出しが存在しないため実質固定値であり、意味のある評価として提示できないため。
  - 顧客名・会社名・単価・契約金額・契約期間など、`PublicDemoAssignment`が保持していない情報は一切生成していない。
  - Issue #167 founder follow-upカード（`founderFollowUpCard`）とは同じ社員タブの同一`Column`内に共存させ、どちらの既存ロジック・キーも変更していない。HOME（`lib/presentation/home/`配下）、Year-End（`PublicDemoYearEndResultCard`等）、Save/schema、Finance計算、Balance、Month transition、workflow authorityは無変更。
  - 詳細・変更ファイル・テスト結果は`docs/reports/SES_ACTIVE-PROJECT-VISIBILITY_Phase1_Implementation_Result.md`を参照。
- **次のproduction priorityを以下の順に更新する**（本文書冒頭「Current execution order」および直後のPrioritized backlog tableも同時に更新済み）:
  1. stale「翌月参画予定」/ 空の「○月開始結果」等の小規模UX修正
  2. Employee UI Phase A 再評価
  3. April→March human replay

### 2026-09-06（Year-End Phase 1完了 / governing plan sync）

- **Year-End Phase 1を実装。** 会計タブの既存「第1期終了」領域を強化し、`PublicDemoYearEndDisplayData`/`PublicDemoYearEndResultCard`（いずれも新規、`lib/ui/public_demo/`配下）として、開始時現金→終了時現金と年間の増減、最終社員数（`engineerCount+adminCount`）、年間採用数（`joinedApplicantIds.length`）、最終参画/待機人数（`engineersAssigned`/`engineersWaiting`）、創業社員（eng-01/eng-02）の成長（`publicDemoInitialEngineerRuntimes`比較の`actualCapability`）、事実ベースのひより総括、および「4月からもう一度」CTAを表示する。
  - すべての値は既存authoritativeフィールドの読み取りまたは単純な差分計算のみで、新規persist/Finance/save-schemaフィールドは追加していない。年間売上・年間営業回数・危機回数・回復回数など、Public Demo 0.1が年間集計として保持していない値は一切表示しない（監査結果は`docs/reports/SES_YEAR-END-PHASE1_Implementation_Result.md`§2参照）。
  - 「4月からもう一度」は既存の`_confirmRestartFromApril`/`_restartGame`（開発・テストメニューおよび倒産カードの「最初からやり直す」と同一のcanonical reset/replay経路）をそのまま再利用し、新しいreset authorityは追加していない。
  - HOME（レイアウト・`lib/presentation/home/`配下）、Save/schema、Finance計算、Balance、Month transition、workflow authorityは無変更。Issue #167（founder follow-up）・PR #186（truthful HOME Office Stage / 空の会計見出し除去）の既存挙動は無変更・回帰テストで確認済み。
  - 詳細・監査結果・変更ファイル・テスト結果は `docs/reports/SES_YEAR-END-PHASE1_Implementation_Result.md` を参照。
- **次のproduction priorityを以下の順に更新する**（本文書冒頭「Current execution order」直後のPrioritized backlog tableも同時に更新済み）:
  1. Active Project Visibility
  2. stale「翌月参画予定」/ 空の「○月開始結果」等の小規模UX修正
  3. Employee UI Phase A 再評価
  4. April→March human replay

### 2026-09-06（HOME Freeze / Issue #167 Late Game Phase 1完了 / governing plan sync）

- **HOME One-Screen Final Fit がPR #184のマージ・main CI・実機確認まで完了し、HOMEをFreezeする。** HOMEの追加レイアウト変更は禁止。
- **Issue #167 FIRST-FUN-YEAR-LATE-GAME-1 Phase 1を実装。** 設計監査（Issue #167コメント、`READY WITH CONDITIONS`）が推奨した「参画中エンジニアへのフォロー投資」方向を、監査どおり**創業エンジニア（`publicDemoInitialEngineers`: eng-01/eng-02）限定**でPhase 1として実装。
  - トリガー: 対象エンジニアが8月〜2月（internal month 8-14）の間、実際に案件へ参画中（`PublicDemoWorkflowState.assignedEngineerIds`）であり、当該年度でまだこの決定を行っていないこと（1エンジニア1回、`PublicDemoEngineerSales.founderFollowUpMonth`で管理）。
  - 選択肢: 「そのまま任せる」（無料・メンタル/信頼small減）「声をかける」（無料・small増）「支援に投資する」（¥50,000・larger増）の3択で、単一の明白な正解を作らない。
  - 既存のPublicDemoEngineerSales.mental/trustフィールド（既存だが従来どこからも更新されていなかった）を再利用し、新規のrelationship/employee-stateシステムは追加していない。
  - 新規追加はnullableな`PublicDemoEngineerSales.founderFollowUpMonth`（1フィールドのみ、`fromJson`は既存save向けに`null`へ後方互換デフォルト）。Finance側は既存の`monthTrainingSpent`バケットを再利用し、新しいFinance/save-schemaカテゴリは追加していない（`PublicDemoSaveCodec`の資金整合チェックとの整合のため）。
  - HOME Recommended Actionには新規`HomeRecommendedActionKind.founderFollowUp`を追加したが、**Month Guardの「未対応の推奨アクション」警告からは明示的に除外**した — この決定は8月〜2月の間ずっと有効なままにしてよい設計（「毎月強制モーダルにする必要はない」）であり、含めると月送りのたびに警告が出る回帰を招くため。
  - 詳細・監査結果・変更ファイル・テスト結果は `docs/reports/SES_ISSUE-167_Late-Game-Phase1_Implementation_Result.md` を参照。
- **次のproduction priorityを以下の順に更新する**（本文書冒頭「Current execution order」および直後のPrioritized backlog tableも同時に更新済み）:
  1. Year-End Phase 1
  2. Active Project Visibility
  3. stale「翌月参画予定」/ 空の「○月開始結果」等の小規模UX修正
  4. Employee UI Phase A 再評価
  5. April→March human replay
- **#148の追加production実装は次P0として扱わない。** #183（CI高速化）はdev-efficiency用の別ラインとして記録し、gameplayより前へ出さない — これは新しい方針ではなく、本ユーザー指示に基づく既存優先順位の明文化。
- Domain/Save/Balance/Finance truth/Month transition/Recovery/Sales/Employee/SkillSheet domain logic/HOME layout/Year-End仕様/workflowは、上記フィールド追加とMonth Guard除外を除き無変更。

### 2026-09-05（HOME Final Polish 完了 / governing plan sync — PR #180 Codex P2対応）

- **HOME Final Polish が完了し、PR #180としてレビュー中。** 直下の
  「2026-09-05（Issue #168 完了 / HOME Final Density）」エントリが
  「SES HOME Final Densityを現在のproduction最優先とする」と記載していたのは
  この完了より前の状態であり、本エントリで**明示的にsupersede**する
  （そのエントリ自体は履歴として残し、書き換えない）。
- P0「進行中HOME UI改修を完成」は、HOME Final Density（PR #179）に続き
  HOME Final Polish（PR #180）が完了したことで**完全に完了**した。KPI/ひより
  カード/月次処理/今月の重要タスクの視認性を仕上げ、ひよりカードの
  「他の行動を確認する」二次CTAとQuick Accessセクションを削除、Bottom
  Navigationと「今月の重要タスク」を他タブへの唯一の入口へ一本化した。
  プレイヤー向け「SkillSheet」表記もHOME側の実文言に限り「スキルシート」へ
  統一。Domain/Save/Balance/Finance/Month transition/Recovery/Sales/
  Employee/SkillSheet domain logic/Active Project Visibility/Employee UI
  Phase A/Issue #167（Late Game）/Year-End仕様/workflowは無変更。詳細:
  `docs/reports/SES_PUBLIC-DEMO-HOME-FINAL-POLISH_Result.md`。
- **直前エントリが次タスクとして指示していた「360x800でクイックアクセスが
  完全なfold内表示に至っていない」残差は、Quick Accessセクション自体を
  HOME Final Polishで削除したため解消（対応不要・moot）**。Quick Access
  が担っていた遷移先（社員の様子/収支・会計/案件・営業/開発・テスト）は
  Bottom Navigationと「今月の重要タスク」、および既存のAppBarメニューから
  引き続き到達可能であることを確認済み（詳細は上記Result report）。
- **次のproduction priorityを以下の順に更新する**（Prioritized backlog
  table も同時に更新済み）:
  1. **Employee UI Phase A** — 社員個々の状態・スキル・経歴を安全に閲覧できる
     UIを整える。
  2. **Active Project Visibility** — 参画中案件の状態を社員/営業視点で可視化
     する。
  いずれもHOMEへの先取りは禁止（HOME Final Polishでも明示的に先取りしていない
  ことを確認済み）。First Fun Yearを最優先目標とする方針（本文書冒頭「Primary
  Goal — First Fun Year」節）自体は変更しない — 上記は同方針の下での
  実行順・backlogの更新であり、目標そのものの変更ではない。
- 本エントリはCodex（PR #180レビュー, P2）が指摘した「governing planが
  Final Densityを現在のpriorityとして残し、既に削除済みのQuick Access残差を
  次タスクとして指示している」という不整合の是正が目的。production/test/
  workflowコードは本対応で一切変更していない（docs-onlyの追加変更）。

### 2026-09-05（Issue #168 完了 / HOME Final Density）

- **Issue #168は完了済み。** mainはPR #177まで統合済み（`a80d6e473e344655f120cac597ff104444b48e51`）。
- HOME UI改修の残作業として、**SES HOME Final Density（HOMEをスマホ1画面で
  理解できる密度に仕上げる）を現在のproduction最優先とする**。P0「進行中
  HOME UI改修を完成」の直接の継続であり、新しい優先項目ではない。
- 実施内容: KPI / ひより(Navigator) / 月次処理 / 今月の重要タスク各カード
  のpadding/gapを詰め、今月の重要タスクのCTAをicon化（`Semantics(label:
  item.ctaLabel)`で実ラベルを保持）。クイックアクセスの`top`位置を
  390x844/360x800共通で109px前進させ、390x844では全6セクション
  （KPI/ひより/月次処理/社員概要/重要タスク/クイックアクセス）が
  unscrolled初期viewport内で開始するようになった。社員概要はこれ以上
  圧縮していない（既存の安全マージンテストに基づくfloor）。Domain/Save/
  Balance/Finance/Issue #167は無変更。詳細:
  `docs/reports/SES_PUBLIC-DEMO-HOME-UI_FINAL-DENSITY_PreImplementation_Audit.md`
  （このタスクが参照した監査文書がリポジトリ内に存在しなかったため、実測
  ベースで新規作成）と
  `docs/reports/SES_PUBLIC-DEMO-HOME-UI_FINAL-DENSITY_Result.md`。
- **360x800でクイックアクセスは完全なfold内表示に至っていない**（fold手前
  +46px、開始前の+155pxから短縮）。次にHOME密度へ戻る場合はこの残差から
  着手する。

### 2026-09-04（Issue #122）

- Issue #122 / PR #165: HOMEの総社員数が技術者数だけを表示していた問題を修正し、総務社員を含む合計人数へ統一。PR #165はmerge SHA `114147db1ebc4e8268f27311b37258a99fabcc7a` でmainへ統合され、Fast CI / Pages deploy成功を確認済み。
- デプロイ済みHOMEの実画面証拠では「社員 3名」と「社員3名・待機2名」が一貫して表示され、総務社員が総数から欠落していた元の不具合は解消を確認。添付された実画面範囲では明らかな横overflowなし。
- **Screen Verification Gateは一部未完了**: 添付画像だけではCSS viewportが360px/390pxの両方だったことを証明できないため、両viewportの可読性・overflow確認が残る。Issue #122はこの確認完了までOPENを維持する。
- 実装結果: `docs/reports/SES_ISSUE-122_Employee-Count_Result.md`。

### 2026-09-04（続報）

- Issue #163: 最新main（SHA `39d6f40e0d43561766f5cbf2c33a26ccbf9fd6f1`）を
  基準に、4月→翌3月の通しプレイ監査を実施。**年度完走PASS**（連続プレイ中
  P0ゼロ、最終現預金+¥700,000、倒産・資金ショート失敗なし）。追加の
  リロード/復帰デューデリジェンスでP0相当の問題を発見: (1)
  ブラウザリロード時に誤った画面（Public Demoと無関係な初心者/自由モード
  選択画面）へ飛ばされる問題は最小修正・検証済み。(2) より深い
  「タブを閉じて再訪問した際、実在するセーブが`SharedPreferences`経由で
  確実に読めない」問題を発見したが根本原因を特定できず未解決 —
  次タスクとして切り出した。単調だった箇所（8月〜2月の7か月間、参画中の
  社員向け判断が皆無で同一の推奨アクションが居座り続ける）、年度末演出の
  薄さも記録。詳細:
  `docs/reports/SES_FIRST-FUN-YEAR_Full-Year_Playtest_Audit.md`。

### 2026-09-04

- First Fun Year P0「資金不足の表示が誤って回復を示唆する」を解消。既存の
  `PublicDemoCashForecast`の次回決算見込みを読み取り専用で用い、マイナスの
  ときは回復を示唆せず、次回決算後も資金不足であることと根拠数値を表示する。
  詳細: `docs/reports/SES_FIRST-FUN-YEAR_P0_Cash-Shortage-Truth_Result.md`。

- Fast CIをFlutter検証・Replay unit・Chromium smokeの並列必須ゲートへ再編。検証範囲を縮めず、Node lockfileキャッシュ優先で通常PRからデプロイまでの待機を短縮。

### 2026-09-02

- First Fun Yearを最優先目標として固定。
- 100人テストより年間プレイの面白さを優先。
- E2EをBlocking / Non-blockingに分類。
- Claude Codeを主実装ラインとする方針を設定。
- 優先タスク一覧とClaude Code/Codex処理時間見積りを追加。
- 原則2〜3時間/タスク、5時間超は分割するルールを追加。
- HOME完成→年間プレイ→Blocker→面白さ改善の実行順を明文化。
- 計画変更時にこの文書を都度更新するLiving Source of Truth運用を明文化。
