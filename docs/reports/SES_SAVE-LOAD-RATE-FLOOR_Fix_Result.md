# セーブ読み込み不具合（予算削減で単価が帯の下限割れ）修正 結果

- ブランチ: `claude/fix-save-load-unit-price-floor`（Draft PR #278、マージ禁止・Owner 判断待ち）
- 土台: main `babb597`（PR #276 マージ後）
- 作業アカウント: Claude はテナガサルオのアカウント、GitHub は perusonao（依頼文どおり）。
- 推奨モデル: 小さな検査の修正なので中位モデルで足りる（今回は Claude Opus 5.5 で実施）。
- 発端: PR #277（表示修正9項目）の CI `validate` で
  `test/game/public_demo/public_demo_founder_follow_up_test.dart` の
  「save/reload preserves the guard through PublicDemoSaveCodec」が失敗。
  このテストは `PublicDemoAggregate.initial()` の開始シードが時刻で決まるため、約7%の確率で落ちる。

## 1. 原因

`PublicDemoAssignment.fromJson` は単価（`monthlyRate`）に「帯の下限 ≤ 単価 ≤ 帯の上限＋15万円」を求め、
外れると `FormatException` を投げる。`PublicDemoSaveCodec.decode` はそれを受けてセーブ全体を `null`（読めない）にする。

第4段階のランダムイベントは契約中の単価を下げる（`applyContractChanges` の `rateDeltas`）。
予算削減を受け入れる（選ばない場合も同じ）か交渉が不調だと −3万円、歩み寄りでも −1万円。
発生条件は単価50万円以上なので、帯の下限から3万円未満の契約（標準帯なら60〜62万円、上位帯なら75〜77万円）は下限を割る。
ゲーム自身が作る状態を、読み込みの検査が「壊れたセーブ」と判定していた。

## 2. 修正

- 下限を「帯の下限 − `PublicDemoAssignment.maxEventRateCutTotal`（5万円）」にした。
- 5万円は1年度にイベントで下がりうる最大額: 予算削減 −3万円（歩み寄りは −1万円）＋
  案件の早期終了の値引き更新 −2万円。どちらも年1回まで（`PublicDemoRandomEvent.draw` が同じ種類を年1回に制限）で、同じ契約に両方起こりうる。
- 上限側の `maxNegotiatedRaiseTotal` と同じく、1年度の中で起こりうる範囲だけを許す。
- 単価そのもの・表示・売上計算・保存形式・保存処理は変えていない（読み込みの検査だけ）。

## 3. 検証

| 項目 | 修正前（main `babb597`） | 修正後 |
|---|---|---|
| founder follow-up テストと同じ流れ、シード0〜2999で保存→読み込み | 207件失敗（全件 `Invalid assignment monthlyRate`） | 0件失敗。下限割れの207件すべてが読み込み後に同じ内容へ戻る |
| main で書いた下限割れセーブ207件（既存セーブ）を読み込み | 0件 | 207件。読み込んで書き直しても1文字も変わらない |
| 戦略ボット6方針×1000シード、毎月の月初で保存→読み込み（61,062件） | 単価の検査で457件失敗 | 単価の検査での失敗0件 |
| `flutter test`（全件） | — | 2,637件合格（追加3件を含む） |
| `flutter analyze` | — | 問題なし |
| `dart run tool/simulate_public_demo_economy_redesign.dart 1000 0 stage4` | 成長＋融資 1,044万（完走81.8%）／標準 952万／慎重 757万（S 0%）／判断ミス多め 19万 | 出力が main と1文字も変わらない。合格4件を維持 |

追加テスト `test/game/public_demo/public_demo_rate_cut_save_test.dart`:
1. 予算削減で下限を割った単価のセーブが、単価を保ったまま往復する（シード0〜299で見つかった状態すべて）。
2. 許す範囲の境目: 下限の5万円下は読め、1円でも下なら不正。
3. イベントの値下げ額（予算削減 3万円、早期終了の値引き更新 2万円）の合計が `maxEventRateCutTotal` に収まる。イベントの金額を変えたらこのテストが知らせる。

## 4. 今回扱わなかったこと（別件として報告）

- **面談記録のない受注扱いで読めないセーブ**: 上のボット検証で、単価とは別の原因で読めない月初セーブが
  12,859件（21%）あった（修正前13,219件のうち単価が原因の457件が消え、そのうち97件はこの別原因でも読めないまま）。
  見た例（成長＋融資、シード0、8月）では、面談記録のないまま「受注」になっている人がいて、`PublicDemoSaveCodec` の
  面談記録の検査（受注済みなら記録が要る）で弾かれていた。コード上 `PublicDemoWorkflowState.startTeamContract`
  （第4段階の「増員の要請」と第2段階のリード/チーム契約が使う）が記録を作らずに受注にするので、これが原因とみている（未確認）。
  ほかに `Invalid assignment projection` が109件。原因の全件確認と修正はしていない。
- **上限側**: 資格合格の +2万円は `maxNegotiatedRaiseTotal`（15万円）に入っていない。帯の上限から3回の更新交渉で+15万円の契約に
  資格合格が重なると上限を超えて読めなくなる計算になる。ボット6方針×1000シードでは0件で、起きた例は見ていない。

## 5. 再現手順

founder follow-up テストの `assignedAggregateAtMonth(9)` と同じ流れを `PublicDemoAggregate.initial(runSeed: シード)` で作り、
`investSupport` を選んでから `PublicDemoSaveCodec().decode(codec.encode(aggregate))` が `null` かを数える。
修正前に失敗するシードの例: 8, 43, 86, 166, 204。
