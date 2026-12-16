# SES_ART-25 アニメ風の絵25枚の組み込み 結果

## 概要

Owner決定（アニメ風AI生成）の素材画像8枚を切り抜き、公開版の顔・ひより・客先・山場の仮置きの絵を差し替えた。
経済数値・仕様・セーブ形式は変更していない（絵は人物IDから引くだけで、ドメインモデルにもセーブにも持たない）。

素材の入手: 指定の muse.ai のzipは作業環境の通信設定で接続を拒否されたため、Ownerから同じ8枚（hiyori・sato・suzuki・hayakawa・candidates12・clients4・hiyori-expressions・scenes5）を直接受け取って使った。

## 割り当て

| 素材 | 切り抜き | 使う場所 |
|---|---|---|
| sato | `portraits/sato_ken.webp` 192px | 社員 佐藤 健（eng-01） |
| suzuki | `portraits/suzuki_aoi.webp` 192px | 社員 鈴木 葵（eng-02） |
| hayakawa | `portraits/hayakawa_makoto.webp` 192px | 営業 早川 誠（sales-rep） |
| candidates12（4×3） | `portraits/candidate_<型>.webp` 192px ×12 | 候補者12型（下表） |
| clients4（2×2） | `portraits/client_<型>.webp` 192px ×4 | 客先4社の担当者（下表） |
| hiyori | `navigator/navigator_normal.webp`・`navigator_home_compact.webp` 256px | ひより（ふだん） |
| hiyori-expressions | `navigator_joy`（喜び）・`navigator_caution`（困り）・`navigator_serious`（真剣） 256px | 判断待ちがない月＝喜び、注意＝困り、判断シートの意見＝真剣 |
| scenes5 | `scenes/scene_<山場>.webp` 480×320（月の見出しは切り落とし） | 山場の行・次にやることの丸・判断シートの帯 |

候補者グリッド（行・列 → 型）

| | 1列 | 2列 | 3列 | 4列 |
|---|---|---|---|---|
| 1行 | boaster | craftsman | rateSeeker | returner |
| 2行 | veteranLead | rookie | freelancer | mentor |
| 3行 | infraConvert | certHunter | jobHopper | fixedHours |

客先グリッド: 左上=窓口（杉浦）、右上=SIer PM（藤原）、左下=大手SIer課長（大槻）、右下=スタートアップCTO（新井）。

## 判断したこと（Owner確認待ち）

- **候補者の性別の食い違い**: グリッドは男女6人ずつだが、候補者の名前は男性寄り（7名）。そのため craftsman（森下 誠）に茶色の長髪の人、rookie（小西 陽向）に青いポニーテールの人を当てた。差し替えは `AssetPaths.candidatePortraits` の対応を入れ替えるだけでできる。
- **山場は6種、場面の絵は5枚**: 場面のない「佐藤 健の独立（founderBranch）」は、山場の行と次にやることの丸に佐藤 健の顔を使う。判断シートの横長の帯は、顔を横に切ると目元だけになるため出さない。
- **絵のない人**: 生成された応募者（12型以外）は今までの描いた顔のまま。
- **気分の表し方**: 絵では口の形が変わらないため、満足度の帯を出していた場所は帯をそのまま残し、帯のない小さな顔では、笑顔以外のときだけ右下に気分の色の点を付けた。

## 容量

顔19枚・場面5枚・ひより5枚（ふだん2・喜び・困り・真剣）の合計は約294KB。顔は6〜9.6KB、ひよりは11〜12.8KB、場面は15〜22KB。差し替え前のひより3枚（55KB・38KB・214KB）より軽い。画像は `cacheWidth` で表示の大きさにあわせて読み込む。

## 検証

- 360×800 で4月〜翌3月の12か月 × 4タブ（ホーム・社員・営業・会計）の48画面すべて、上の帯54・帯56・中央580・ひより48・タブ62で枠が崩れず、スクロールなし（`docs/reports/screenshots/art25/metrics.txt`）。
- 山場5種の判断シートを開き、場面の帯と真剣な表情のひよりが出ることを確認。
- 22px・30px・40px の顔の一覧で全員を見分けられることを目で確認（`faces_small.png`）。
- 追加テスト: `test/ui/public_demo/art25_portraits_test.dart`（割り当て、容量上限、絵と描いた顔の切り替え、360×800、山場、小さな顔）。`SES_ART25_SCREENSHOTS=1` のときだけ撮影する。
- `flutter analyze` 指摘なし。全件テストの結果はPR本文に記載。

## スクリーンショット

- `screenshots/art25/tabs_m10.png` 10月の4タブ
- `screenshots/art25/tabs_mixed.png` 4月ホーム・6月社員・12月営業・翌3月ホーム
- `screenshots/art25/story_sheets.png` 山場の判断シート5種
- `screenshots/art25/faces_small.png` 小さな顔の一覧
