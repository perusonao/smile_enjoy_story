# SES_ART-25b 生成された応募者の顔と面談シートの見出し 結果

## 概要

公開版検証で、候補者「小林 拓也」の顔が描いた丸顔のまま残っていた（候補者カード・面接のシート・採用後の社員カード・上部の小さな顔）。
あわせて、案件面談のシートの見出しが面談に出る人（佐藤 健など）の顔ではなく鞄の印だった。
表示だけの修正で、経済の数値・仕様・セーブ形式は変えていない。

## 原因

- 名前付きの候補者12名（`archetype-<型>`）は ART-25 で12枚の絵に割り当て済みで、漏れはなかった。
- 小林 拓也はその12名ではなく、求人で生成される応募者（`recruitment-<月>-<媒体>-<番号>`、名前は `name_pool.dart` から）。ART-25 では「絵のない人」として描いた顔に戻していた。
- 案件面談のシート（`public_demo_project_interview_dialog.dart`）の見出しは `Icons.badge_outlined` の丸い印だった。

## 直したこと

- 生成された応募者と、その人が入社した社員にも、候補者12枚のうち名前の性別に合う絵を id から決めて当てる（`PublicDemoPortraits.generatedPortraitFor`）。同じ人はいつも同じ絵。
  - 男性の絵: boaster・rateSeeker・veteranLead・jobHopper・freelancer・infraConvert
  - 女性の絵: craftsman・certHunter・returner・rookie・fixedHours・mentor
  - 女性の名前: `name_pool.dart` の 陽菜・結衣・美咲・花子・真由・智子・沙織・愛。ほかは男性として扱う。
- 名前は画面が今の状態（応募者・入社した人・社員）から覚える（`PublicDemoPortraits.rememberNames`、表示専用、セーブには持たない）。
- 名前付き12名・佐藤 健・鈴木 葵・早川 誠・客先4社・ひよりの絵は今までどおり。
- 案件面談のシート（上位会社面談・客先面談）の見出しを、面談に出る人の顔（`PublicDemoFace`）に替えた。

## 判断したこと（Owner確認待ち）

- **絵の重なり**: 絵は12枚しかないため、生成された応募者は名前付き12名の誰かと同じ絵になる。例: seed 17 の小林 拓也は大野 隆之（rateSeeker）と同じ絵。別の絵を足すか、重ならない割り当てにするかは Owner 判断。
- **性別は下の名前で決める**: 生成された応募者は性別の項目を持たないため、下の名前で決めた。

## 検証

- 追加テスト `test/ui/public_demo/generated_applicant_portraits_test.dart`
  - 名前付き12名の絵が今までどおりで12人とも別の絵
  - 生成された応募者は名前の性別に合う絵、同じ人は同じ絵
  - seed 17（growthWithLoan）の7月: 小林 拓也の候補者カードと面接のシートに絵の顔、360×800 の4タブでスクロールなし
  - 同じ seed の10月: 入社後の社員カードと上部の小さな顔に同じ絵、4タブでスクロールなし
  - 4月〜翌3月の4タブで、社員・候補者に描いた顔が残らない
  - 案件面談のシート（上位会社面談・客先面談）の見出しが佐藤 健の顔で、鞄の印がない
- 修正を外すと上の3つの画面テストが失敗することを確認。
- `flutter analyze` 指摘なし。全件テストの結果は PR 本文に記載。

## スクリーンショット（360×800、seed 17 growthWithLoan）

- `screenshots/art25b/m07_employees_candidate.png` 7月の社員タブ: 候補者 小林 拓也・山本 亮太、社員 伊藤 美咲（どれも生成された人）が絵の顔
- `screenshots/art25b/m07_candidate_interview_sheet.png` 小林 拓也の面接のシート
- `screenshots/art25b/m10_home.png`・`m10_employees.png`・`m10_sales.png`・`m10_accounting.png` 10月（小林 拓也の入社後）の4タブ
- `screenshots/art25b/interview_header_partner.png`・`interview_header_client.png` 上位会社面談・客先面談のシートの見出し（佐藤 健の顔）
- 撮り直しは `SES_ART25B_SCREENSHOTS=1 flutter test test/ui/public_demo/generated_applicant_portraits_test.dart`
