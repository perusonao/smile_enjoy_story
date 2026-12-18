# SES_APP-ICON-B Result — アプリアイコンを刷新案Bに差し替え

Owner決定 2026-12-18。推奨モデル: 画像処理のみのため最小構成で可（Claude Sonnet 相当以上）。

## 1. 何を変えたか

- `assets/branding/app_icon_master.png`（1024×1024・RGB）を刷新案Bに差し替え。
  今の紺と金・S.E.S.・3人・アーチ・ビルを残し、ひより中心。
  S の下に mile、E の下に njoy、S の下に tory。
- 角丸の外側の白い余白を切り取り、背景が端まで届く正方形にした。
- そのマスターから全プラットフォームのアイコンを再生成した。

| プラットフォーム | ファイル | サイズ |
| --- | --- | --- |
| iOS | `ios/Runner/Assets.xcassets/AppIcon.appiconset/` | 20〜1024px の19枚（Contents.json の指定どおり） |
| Android | `android/app/src/main/res/mipmap-*/ic_launcher.png` | 48/72/96/144/192px |
| Android 8.0+ | `mipmap-anydpi-v26/ic_launcher.xml` + `mipmap-*/ic_launcher_foreground.png` + `values/ic_launcher_background.xml` | 108dp×5密度（新規） |
| Web/PWA | `web/favicon.png`、`web/icons/Icon-192/512.png`、`Icon-maskable-192/512.png` | 32/192/512px |
| macOS | `macos/Runner/Assets.xcassets/AppIcon.appiconset/` | 16〜1024px の7枚 |
| Windows | `windows/runner/resources/app_icon.ico` | 16/20/24/32/40/48/64/128/256px |

Linux は Flutter の既定どおりアイコンファイルを持たないため対象外。

## 2. 再生成の手順

```
python3 tool/app_icon/generate_app_icons.py master assets/branding/source/app_icon_redesign_B_2026-12-18.webp
python3 tool/app_icon/generate_app_icons.py small
python3 tool/app_icon/generate_app_icons.py platforms
```

Pillow と numpy が必要。元画像（Owner 提供の webp）は
`assets/branding/source/` に置いた。pubspec の assets には入れていないので
アプリには同梱されない。

## 3. 仕様外で決めたこと

1. **金の外枠は外した。** 白い余白だけでなく、角丸の金枠ごと切り取り、枠の内側の紺のパネルを正方形にした。
   iOS・Android・PWA は OS 側が角を丸めるため、枠を残すと OS の角丸と枠の角丸がずれて二重に見えるから。
   金は文字・アーチ・ビルに残っている。
2. **四隅は紺で塗り足した。** 紺のパネル自体も角が丸いので、正方形にすると四隅に枠の一部が残る。
   隅に近い紺の色合いから補って塗り、境目が出ないようにした（隅は元のパネルより明るくならないよう制限）。
3. **Android 8.0 以上向けにアダプティブアイコンを追加した。** 従来の正方形アイコンだけだと、
   最近の Android ランチャーは白い下地の上に縮めて表示するため、「背景が端まで届く」を満たせない。
   前景は 108dp のうち安全領域 66dp に作品全体を置き、まわりは紺（`#03163E`）。
   丸いマスクでも mile と tory が欠けない。
4. **PWA の maskable は作品を 75% に縮め、まわりを同じ紺にした。** 最小の安全領域（中央80%の円）でも文字が欠けない。
5. **macOS と Windows も正方形のまま。** 指示どおり全プラットフォームで端まで届く正方形にした。
   macOS は他アプリのような角丸にはならず四角く見える。角丸にしたい場合は別途。
6. **64px 以下は軽くシャープをかけた。** 目と S.E.S. の輪郭を残すため。絵柄は変えていない。
7. **再生成スクリプトを `tool/app_icon/` に追加した。**

## 4. 小さいサイズの読みやすさ

プレビュー: `docs/reports/screenshots/SES_APP-ICON-B_preview.jpg`

- 60px 以上: 3人の顔、S.E.S.、mile/njoy/tory まで読める。
- 32〜48px: ひよりの顔と S.E.S. は読める。左右の2人は小さい。mile/njoy/tory は読めない。
- 24〜29px: S.E.S. は読める。ひよりの顔は髪色と輪郭が分かる程度。
- 16〜20px: S.E.S. も顔もほぼ読めない。使われる場所は macOS の Finder 一覧、Windows のタイトルバー、
  iPad の古い通知アイコンなど。読ませたい場合は、小さいサイズ専用の簡略版（例: ひよりの顔＋S.E.S.だけ）が別に必要。

## 5. 検証

- `flutter analyze`: 指摘なし
- `flutter test`: 結果は PR 本文に記載
- 既存セーブ: アイコン変更はセーブ処理・Dart コードに触れていない。セーブ互換テストは `flutter test` に含まれる
- 360×800: アプリ内でアイコンは表示されない（lib からの参照なし）。360×800 の画面テストは `flutter test` に含まれる
- CI: PR の CI 結果を参照

## 6. 追補: 16px・20px 用の簡略版（Owner決定 2026-12-18、PR #298 のあと）

16px と 20px では元の絵が読めないため、ひよりの顔と S.E.S. に絞った簡略版を作った。

- `assets/branding/app_icon_small_master.png`（512×512）を新規追加。
  マスターからひよりの顔（髪のまわりまで）と S.E.S. の文字を切り出し、
  上に顔、下に横幅いっぱいの S.E.S. を並べた。背景は同じ紺 `#03163E`。
  3人のうち左右の2人、mile/njoy/tory、アーチ、ビルは省いた。
- 簡略版を使うファイル: macOS `app_icon_16.png`、iOS `Icon-App-20x20@1x.png`、
  Windows `app_icon.ico` の 16px と 20px。ほかのサイズは変えていない（再生成してもバイト単位で同じ）。
- プレビュー: `docs/reports/screenshots/SES_APP-ICON-B_small_preview.jpg`

### 仕様外で決めたこと

1. **顔は上、S.E.S. は下に並べ直した。** 元の配置のまま切り抜くと S.E.S. の端が欠けるか、文字が小さすぎて読めないため。
2. **簡略版を使うのは 16px と 20px だけ。** Owner の指示どおり。24px 以上は元の絵のまま。
   macOS の 16pt@2x（32px）と Web の favicon（32px）も元の絵のまま。
3. **顔の上端は髪の一部が切れる。** 顔を大きく見せることを優先した。

### 読みやすさ

- 20px: ひよりの顔（目と口）と S.E.S. の文字が読める。
- 16px: 顔は目と口まで分かる。S.E.S. は文字の形がかろうじて分かる程度。
- 24px（元の絵）: S.E.S. は読めるが、顔は輪郭が分かる程度。
