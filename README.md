# smile_enjoy_story

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Public Demo 0.1 (external playtesters)

Share this stable URL with external testers:

> https://perusonao.github.io/smile_enjoy_story/public-demo/

It's a static redirect (`web/public-demo/index.html`) into the existing
`#/public-demo-01` route — it doesn't add a route or change what the app
does.

Public Demo is the main game (Owner decision, 2026-12-15), so the site root
(`https://perusonao.github.io/smile_enjoy_story/`) opens it too: a bare root
visit with no query and no route is sent to `#/public-demo-01` by a small
script in `web/index.html`. The older week-based development experience is
still reachable for QA at `https://perusonao.github.io/smile_enjoy_story/?dev=1`
(any query string skips the redirect, which also keeps every `/?e2e=1...`
Playwright entry unchanged).

Every merge to `main` deploys to GitHub Pages through the `deploy` job of
`.github/workflows/e2e.yml` ("Playwright E2E (S.E.S.)"). The old
`deploy.yml` was folded into that workflow on 2026-08-15.

## Playwright E2E (QA / UX audit)

`/e2e` drives the real, built Web app on mobile device profiles from a
brand-new game through the Founding Prologue to the first案件参画, the same
way a first-time player would — independent from the Dart headless
simulations under `/tool`. See [`e2e/README.md`](e2e/README.md) for setup,
local runs, and how to read a failure's video/screenshots/action trace.
