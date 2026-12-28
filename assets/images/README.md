# UI image assets

Character/event/location crops taken from a user-provided S.E.S. UI
material design composite image (17 assets total: 8 characters, 5
events, 4 locations). Text labels, buttons, badges, gauges and icon sets
were intentionally not cropped — these are portrait/scene art only.

Reference these via `lib/ui/asset_paths.dart`'s `AssetPaths` constants,
not by writing the path strings out at call sites.

As of this import, nothing in the app renders these images yet — no
event modal, no character/location wiring into `Applicant`/`Engineer`,
no `portraitId` persistence. That wiring is planned for later PRs; this
import only makes the files loadable Flutter assets.

## office/ (ホームのオフィスのちびキャラ)

Owner decision 2026-12-17: on the home office picture only, staff are drawn
as 2-head-tall chibi characters sitting at desks. 15 sprites were cut out of
the Owner-provided mock sheets (founders 佐藤・鈴木・ひより, 12 candidate
archetypes). `chibi_hayakawa_makoto.webp` (sales rep 早川) has no source art
and was made by recoloring the 佐藤 sprite (brown hair, navy jacket, sales
chart on the monitor). Each file is ≤24KB WebP, height 288px, transparent
background. Face portraits stay in `portraits/` for small displays.

## File format (画像の描画を速く 2026-12-19)

The JPEG crops (characters/events/locations) were re-encoded as WebP at the
same pixel size by `tool/image_assets/optimize_image_assets.py convert-jpg`
(lowest quality whose result is indistinguishable from the old JPEG:
luma SSIM ≥ 0.985 and PSNR ≥ 38 dB). The WebP files
that were already WebP were not re-encoded. `python3
tool/image_assets/optimize_image_assets.py report` lists every image with
its size.

## events/first_assignment.webp (Owner instruction 2026-12-19)

The old `events/first_assignment.jpg` was a truncated JPEG that never
decoded, so the 「入社・初参画！」 notice showed its fallback icon. It was
replaced by a 199×177 WebP put together from two crops of the same UI
material sheet: `characters/engineer_midlevel.webp` (white background
removed) in front of `locations/office_day.webp`. No new art was drawn.
`python3 tool/image_assets/make_first_assignment_event.py` rebuilds it.

## portraits/candidate_* の追加12枚（ART-26, Owner決定 2026-12-26）

生成応募者の顔を24枚（男性・女性 × 若手・中堅・ベテラン 各4枚、外国籍の
見た目5枚）にするため、Owner がAI生成した12枚を追加した（youngMaleJp,
youngMaleSea, midMaleSouthAsia, veteranMaleJp, veteranMaleJp2,
veteranMaleWest, youngFemaleEastAsia, midFemaleJp, veteranFemaleJp,
veteranFemaleJp2, veteranFemaleJp3, veteranFemaleSea）。届いたままの
192×192 WebP（4〜7KB）で、再圧縮していない。割り当て表は
`docs/reports/SES_ART-26_Applicant_Faces_24_Plan.md`。
コードでは `AssetPaths.addedApplicantPortraits`（ちびキャラと社員エディットの
選択肢はまだない）。
