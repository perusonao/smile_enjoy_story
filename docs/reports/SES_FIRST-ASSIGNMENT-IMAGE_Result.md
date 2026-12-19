# 「入社・初参画！」のお知らせの絵を直す（Owner指示 2026-12-19）結果報告

推奨モデル: Claude Opus 以上（画像の作り直しと見た目の確認が要るため）

## 何が起きていたか

- `assets/images/events/first_assignment.jpg`（480×270、14,928バイト）は途中で
  切れた JPEG（終わりの印がなく、途中のデータも壊れている）。Pillow でも
  ImageMagick でも読めず、読める所まで読んでも真っ黒だった。
- この絵を使うのは `AssetPaths.eventFirstAssignment` の1か所だけで、表示は
  公開版の5月の締め（`public_demo_screen_month_flow.dart` の `may()`）で出る
  「入社・初参画！」のお知らせ（`PublicDemoEventDialog`、56×56の小さな絵）。
- 絵が読めないとき、お知らせは代わりのアイコン（拡声器）を出すので、画面は
  壊れて見えず、バイト数しか見ない既存のテストも通っていた。

## やったこと

1. 壊れた JPEG を消し、199×177 の WebP（品質80、5,420バイト）に差し替えた。
   ほかの出来事の絵と同じ素材シートの切り抜き2枚、スーツの若手エンジニア
   （`characters/engineer_midlevel.webp`、白い背景を抜いた）と昼のオフィス
   （`locations/office_day.webp`）を重ねた「新しい仲間の初出社」の絵。新しく
   描いた絵ではない。作り方は `tool/image_assets/make_first_assignment_event.py`
   （同じ入力から同じ絵を作れる）。
2. `AssetPaths.eventFirstAssignment` を新しい WebP に向けた。
3. テスト:
   - 新規 `test/ui/public_demo/first_assignment_notice_image_test.dart`:
     絵の寸法（高さ177・幅164〜221、ほかの出来事の絵と同じ範囲）とデコード、
     360×800 でお知らせを開いたときに絵が描かれて代わりのアイコンが出ない
     こと。古い JPEG に戻すと2件とも落ちることを確かめた。
   - `public_demo_images_test.dart` の「登録した画像がすべてデコードできる」
     から、壊れた1枚を除く例外を外した。
4. `assets/images/README.md` と AIナレッジ（SES-UI-003）に記録した。

## 画面（360×800、倍率2）

| 前 | 後 |
|---|---|
| ![前](screenshots/first-assignment-image/before-360x800.png) | ![後](screenshots/first-assignment-image/after-360x800.png) |

## 仕様外で決めたこと

- 新しい絵は描かず、既存の素材2枚の組み合わせにした（ほかの出来事の絵と
  同じ素材シートなので画風がそろう）。人物は「入社する人」を特定しない
  一般的な若手エンジニアで、どの候補者が入社しても同じ絵が出る。
- 寸法は 199×177（`events/client_interview.webp` と同じ）。前の JPEG は
  480×270 だったが、ほかの出来事の絵（高さ177）にそろえた。表示は56×56
  なので、倍率3でも足りる。
- 背景はほんの少しぼかした（小さな表示で人物を目立たせるため）。ほかの
  出来事の絵の角に残っている白い縁（素材シートの切り抜き跡）は付けていない
  （表示では角を丸く切るので見えない）。

## 検証

- `flutter analyze`: 指摘なし
- `flutter test`: 全件 3000 件合格（main は 2998 件。増えた2件は新しいテスト）
- 1000シード（`dart run tool/simulate_public_demo_economy_redesign.dart 1000 0`）:
  main と出力が同じ。合格4件を維持（成長＋融資714万＞標準706万＞慎重584万、
  成長＋融資の完走率71.1%、慎重のS 0%、判断ミス多めが最下位94万）
- 既存セーブ: 画像の場所はセーブに入っていない（`lib/game` に画像のパスなし）。
  セーブ読み込みのテストは全件合格
- 360×800: 上の新しいテストと画面で確認。公開版の通しプレイのテスト
  （`public_demo_01_success_playthrough_test.dart`）でもお知らせが出ること
  は合格
- `flutter build web --release`: 成功（`first_assignment.webp` が入る）
