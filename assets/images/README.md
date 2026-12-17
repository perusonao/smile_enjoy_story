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
