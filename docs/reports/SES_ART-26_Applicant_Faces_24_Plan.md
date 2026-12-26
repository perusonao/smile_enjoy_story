# ART-26 生成応募者の顔を24枚に（割り当て表と生成指示）

Owner決定（2026-12-26）:

- キャラクターのデザインも増やす。生成応募者の顔は今12枚で重なりがある。
- 男性・女性、若手・中堅・ベテラン、外国籍も含めて合計24枚以上にする。
- 追加の12枚は既存の絵の加工ではなく、AI生成で新しく作る。
- 既存の画風（アニメ風AI生成）に合わせ、`assets/images/portraits/` に追加する。
- 割り当ては性別・年齢（・国籍）と一致させる。進行中の性別・国籍の作業と
  競合しそうなら、素材追加と割り当て表の用意までで止める。

## 状況（2026-12-26 時点）

- 追加12枚は Owner がAI生成して提供（2026-12-26）。表の鍵の名前で
  `assets/images/portraits/candidate_<鍵>.webp` に置いた。届いた時点で
  192×192 の WebP、1枚4〜7KB（既存の12枚は6〜10KB）と既存より軽いため、
  再圧縮はしていない（再圧縮すると画質だけが落ちる）。
- **割り当てへの組み込みは止めている。** 性別・国籍を入れる作業
  （Draft PR #367）が、同じ `lib/ui/public_demo/frame/public_demo_portraits.dart`
  の割り当て（`femaleGivenNames` を消して性別の記録から選ぶ形）を変えているため。
  #367 がmainに入った後、下の表をその性別の値に差し込む。
- 今のmainでは、追加12枚はまだどの画面にも出ない（素材として置いただけ）。
  `test/ui/public_demo/applicant_faces_24_assets_test.dart` が、表の24枚が揃い
  192×192 の WebP で1枚10KB以下であることを確かめる。

## 年齢の帯（仕様外の判断）

応募者・社員の `experienceMonths`（エンジニア歴）で分ける。客先の紹介文
（「経験3〜5年の中堅」）に合わせた。性別・国籍の作業で年齢そのものが
入った場合は、そちらを優先する。

| 帯 | エンジニア歴 |
| --- | --- |
| 若手 | 3年未満（0〜35か月） |
| 中堅 | 3年以上8年未満（36〜95か月） |
| ベテラン | 8年以上（96か月〜） |

## 割り当て表（24枚）

各「性別×年齢」に4枚ずつ。生成応募者には、性別・年齢（国籍が分かれば
国籍も）が合う枠の中から、今と同じく id のハッシュで1枚を選ぶ。
外国籍の人には「外国籍」の絵を優先し、枠に外国籍の絵がなければ同じ枠の
ほかの絵を使う。日本国籍の人には「日本」の絵から選ぶ。

| 性別 | 年齢 | 顔の鍵 | 見た目 | 国籍の見た目 | 状態 |
| --- | --- | --- | --- | --- | --- |
| 男性 | 若手 | `boaster` | 黒髪、パーカー | 日本 | 既存 |
| 男性 | 若手 | `jobHopper` | 茶髪、ウインク | 日本 | 既存 |
| 男性 | 若手 | `youngMaleJp` | 黒髪マッシュ、ネイビーのパーカー | 日本 | 追加 |
| 男性 | 若手 | `youngMaleSea` | 短い黒髪、白シャツ | 外国籍（東南アジア系） | 追加 |
| 男性 | 中堅 | `rateSeeker` | 黒髪、眼鏡、スーツ | 日本 | 既存 |
| 男性 | 中堅 | `infraConvert` | くせ毛、ひげ | 日本 | 既存 |
| 男性 | 中堅 | `freelancer` | 銀髪、眼鏡 | 日本 | 既存 |
| 男性 | 中堅 | `midMaleSouthAsia` | 短髪、短いひげ、ジャケット | 外国籍（南アジア系） | 追加 |
| 男性 | ベテラン | `veteranLead` | 白髪交じり、ひげ | 日本 | 既存 |
| 男性 | ベテラン | `veteranMaleJp` | 白髪交じりのオールバック、眼鏡、グレーのスーツ | 日本 | 追加 |
| 男性 | ベテラン | `veteranMaleJp2` | 短髪、生え際が上がった、カーディガン | 日本 | 追加 |
| 男性 | ベテラン | `veteranMaleWest` | 白髪交じりの金髪、短いひげ | 外国籍（欧米系） | 追加 |
| 女性 | 若手 | `rookie` | 青髪ポニーテール、ウインク | 日本 | 既存 |
| 女性 | 若手 | `certHunter` | 黒髪ボブ、眼鏡 | 日本 | 既存 |
| 女性 | 若手 | `craftsman` | 茶髪ロング | 日本 | 既存 |
| 女性 | 若手 | `youngFemaleEastAsia` | 黒髪ロング、ベージュのカーディガン | 外国籍（東アジア系） | 追加 |
| 女性 | 中堅 | `fixedHours` | 黒髪ひとつ結び | 日本 | 既存 |
| 女性 | 中堅 | `returner` | ベージュのボブ | 日本 | 既存 |
| 女性 | 中堅 | `mentor` | 赤茶のウェーブ | 日本 | 既存 |
| 女性 | 中堅 | `midFemaleJp` | ショートボブ、白ブラウス | 日本 | 追加 |
| 女性 | ベテラン | `veteranFemaleJp` | 白髪交じりのショート、眼鏡、紺のジャケット | 日本 | 追加 |
| 女性 | ベテラン | `veteranFemaleJp2` | ひとつ結び、目元の笑いじわ | 日本 | 追加 |
| 女性 | ベテラン | `veteranFemaleJp3` | グレーヘアのまとめ髪 | 日本 | 追加 |
| 女性 | ベテラン | `veteranFemaleSea` | 黒髪ウェーブのセミロング | 外国籍（東南アジア系） | 追加 |

外国籍の見た目は5枚（男性3・女性2）。今の12枚は年齢の印象で振り分けた
（仕様外の判断。たとえば `freelancer` は銀髪だが顔つきが若いので中堅）。

名前付き12名の候補者（`archetype-<鍵>`）は今どおり自分の絵を使う。追加の
絵は生成応募者（`recruitment-…` など）とその人が入社した社員だけに使う。

ホームのオフィスのちびキャラ（`officeChibiByPortrait`）は追加12枚にはまだない。
ちびキャラがない人は今と同じ扱い（`officeChibiFor` が null）になる。

## 生成指示（追加12枚）

共通（全部に付ける）:

> Japanese anime-style illustration, head-and-shoulders portrait of one
> person, facing the viewer, gentle friendly expression, clean line art,
> soft cel shading, bright natural colors, plain pure white background,
> no text, no logo, square 1:1, same art style as a modern Japanese
> business anime character sheet.

一枚ずつ:

1. `youngMaleJp`: Japanese man, about 23, black mushroom-cut hair, navy hoodie, cheerful.
2. `youngMaleSea`: Southeast Asian man, about 25, short black hair, white shirt, warm smile.
3. `midMaleSouthAsia`: South Asian man, about 35, short black hair, neat short beard, navy jacket over shirt, calm smile.
4. `veteranMaleJp`: Japanese man, about 55, slicked-back salt-and-pepper hair, thin rectangular glasses, gray suit and tie, composed.
5. `veteranMaleJp2`: Japanese man, about 50, short hair with a receding hairline, light wrinkles, beige cardigan over shirt, kind smile.
6. `veteranMaleWest`: European man, about 52, blond hair turning gray, short trimmed beard, navy blazer, relaxed smile.
7. `youngFemaleEastAsia`: East Asian woman, about 24, long straight black hair, beige cardigan, bright smile.
8. `midFemaleJp`: Japanese woman, about 38, short bob, white blouse, calm confident smile.
9. `veteranFemaleJp`: Japanese woman, about 52, short salt-and-pepper hair, round glasses, navy jacket, gentle smile.
10. `veteranFemaleJp2`: Japanese woman, about 48, dark hair in a low ponytail, smile lines around the eyes, beige jacket.
11. `veteranFemaleJp3`: Japanese woman, about 58, gray hair in a neat bun, soft wrinkles, light gray cardigan, warm smile.
12. `veteranFemaleSea`: Southeast Asian woman, about 50, wavy shoulder-length black hair, floral blouse, friendly smile.

外国籍の人は、肌や顔立ちを自然な幅で描き分け、誇張した描き方はしない。

## 組み込みの手順（#367 がmainに入ったら）

1. （済）届いた絵を `assets/images/portraits/candidate_<鍵>.webp` に置く。
2. `AssetPaths.candidatePortraits` に追加し、上の表を
   `PublicDemoPortraits` の割り当て（性別・年齢・国籍）に差し込む。
   性別・国籍の作業がmainに入っていれば、その性別・国籍の値を使う。
3. 割り当てのテスト（性別・年齢の枠どおりに選ばれること、同じ id に
   いつも同じ絵）を足し、`flutter analyze` と `flutter test` 全件を確認する。
