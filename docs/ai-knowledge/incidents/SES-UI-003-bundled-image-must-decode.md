---
id: SES-UI-003
title: A bundled image must be checked by decoding it, not by its bytes
scope: project
category: flutter-ui
status: candidate-pattern
confidence: medium
observations: 2
last_verified: 2026-12-19
---

## Problem / Context

Two event pictures were truncated JPEGs that never decoded:
`events/order_decision.jpg` (found in FIRST-FUN-QUARTER-VISUAL-POLISH) and
`events/first_assignment.jpg` (found in the image speed-up of 2026-12-19,
replaced on Owner instruction the same day). In both cases `Image.asset`'s
`errorBuilder` quietly showed a fallback icon, so the screen looked "fine"
and `test/ui/asset_paths_test.dart` passed, because it only checks that the
bundled bytes are not empty.

## Evidence

Pillow and ImageMagick both fail on the files; a partial decode of
`first_assignment.jpg` is all black. `flutter test
test/ui/public_demo/first_assignment_notice_image_test.dart` fails with the
old JPEG ("Codec failed to produce an image") and passes with the new WebP.

## Decision / Pattern

Every path in `AssetPaths.all` is decoded in
`test/ui/public_demo/public_demo_images_test.dart` ("every registered image
decodes") with no exceptions. When a screen has an `errorBuilder` fallback,
a test that cares about the picture checks the `RawImage` under the image's
key has an image and that the fallback icon is absent.

## When to use

Adding, converting or replacing any bundled image; screens whose picture has
a silent fallback.

## When NOT to use

Images loaded from the network or user files, where a fallback is the
intended behaviour for bad input.

## Related files

`lib/ui/asset_paths.dart`, `lib/ui/public_demo/public_demo_event_dialog.dart`,
`tool/image_assets/make_first_assignment_event.py`.

## Related PR/commit

PR #302 (decode test added, broken file reported), first-assignment image fix.

## Regression protection

`public_demo_images_test.dart` decode test and
`first_assignment_notice_image_test.dart`.
