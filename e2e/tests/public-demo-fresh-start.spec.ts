// PUBLIC-DEMO-E2E-1A — the smallest real-browser check that the separately
// routed Public Demo is reachable as a playable fresh start. This does not
// drive month progression or inject state: it only follows the first action
// a player can take on the actual Public Demo surface (第3.5段階: ホームの次にやること).
import { test, expect } from '@playwright/test';
import { watchForErrors } from '../helpers/artifacts';

async function waitForRenderedFrames(page: import('@playwright/test').Page): Promise<void> {
  await page.evaluate(
    () =>
      new Promise<void>((resolve) =>
        requestAnimationFrame(() => requestAnimationFrame(() => resolve())),
      ),
  );
}

test.describe('Public Demo fresh start', () => {
  test('Public Demo route opens in April with a reachable initial employee action', async ({ page }) => {
    const errors = watchForErrors(page);

    // The hash route is the static-host-safe public entry point. `e2e=1`
    // only enables Flutter Web semantics; it does not seed or alter gameplay.
    await page.goto('/?e2e=1#/public-demo-01');
    await page.locator('flt-semantics').first().waitFor({ state: 'attached', timeout: 45_000 });

    // Smoke-test the stable gameplay contract rather than presentation copy.
    // HOME labels/status wording may change during UI polish without changing
    // whether a fresh Public Demo is playable.
    await expect(async () => {
      const raw = await page.locator('body').ariaSnapshot();
      expect(raw, 'Public Demo identity').toContain('S.E.S. Public Demo 0.1');
      expect(raw, 'fresh-start month').toContain('4月');
      expect(raw, 'initial employee').toContain('佐藤 健');
      expect(raw, 'fresh start must not already be terminal').not.toContain('このプレイスルーは終了しました。');
      expect(raw, 'fresh start must not already be bankrupt').not.toContain('倒産');
    }).toPass({ timeout: 15_000 });

    // 第3.5段階: ホーム最上部の「次にやること」が最初の実際の行動。
    // どのシードでも4月は「待機中の佐藤 健を案件に入れる」になり、ボタンで
    // 営業タブの該当案件（おすすめの案件）へ移る。案件カードは判断シートを
    // 開くだけで、選ぶまで提案は進まないことを確かめる。
    await expect(page.getByText('待機中の佐藤 健を案件に入れる', { exact: true }), 'initial next action').toBeVisible({
      timeout: 15_000,
    });
    await page.getByRole('button', { name: '案件に提案する', exact: true }).click();
    await waitForRenderedFrames(page);
    const recommendedProject = page.getByRole('button', { name: /^おすすめの案件/ });
    // 提案後の次の行動。営業タブの橙のバーは全体が1つの押せる要素なので、
    // 見出しの文字はボタン名・ラベル・本文のどれにでも入りうる（どれでも拾う）.
    const nextAttendText = /次：上位会社面談に同席する/;
    const nextAttend = page
      .getByRole('button', { name: nextAttendText })
      .or(page.getByLabel(nextAttendText))
      .or(page.getByText(nextAttendText));
    await expect(recommendedProject, 'next action leads to the recommended project').toBeVisible({ timeout: 15_000 });
    await expect(nextAttend).toHaveCount(0);

    // 判断シートを開いて閉じるだけでは何も進まない.
    await recommendedProject.click();
    const proposeSato = page.getByRole('button', { name: /佐藤 健を出す/ });
    await expect(proposeSato, 'decision sheet offers Sato').toBeVisible({ timeout: 15_000 });
    // ひよりの助言が出ている。公開版4〜9月検証の修正で、名札は顔の下ではなく
    // 吹き出しの1行目（「ひより　本文」の1つの文）に入った.
    await expect(page.getByText(/^ひより　/)).toBeVisible();
    // シートの外（Dismiss）で閉じる。閉じなければ Esc でも閉じられる.
    await page.getByRole('button', { name: 'Dismiss', exact: true }).click({ timeout: 5_000 }).catch(() => {});
    try {
      await expect(proposeSato).toHaveCount(0, { timeout: 3_000 });
    } catch {
      await page.keyboard.press('Escape');
    }
    await expect(proposeSato).toHaveCount(0);
    await expect(recommendedProject).toBeVisible();
    await expect(nextAttend).toHaveCount(0);

    // 選んだときだけ提案が進む（2026-12-17: 一本道）。続けてスキルシートの
    // 出し方（そのまま出す／少し盛る）、同席の判断のシートが開く。同席の
    // シートを閉じると提案中のまま、次の行動「上位会社面談に同席する」が出る.
    await recommendedProject.click();
    await expect(proposeSato).toBeVisible({ timeout: 15_000 });
    await proposeSato.click();
    const honest = page.getByRole('button', { name: /そのまま出す/ });
    await expect(honest, 'skill sheet offers the honest option').toBeVisible({ timeout: 15_000 });
    await expect(page.getByRole('button', { name: /少し盛る（経験\+1年）/ })).toBeVisible();
    await honest.click();
    const attend = page.getByRole('button', { name: /同席して面談に臨む/ });
    await expect(attend, 'attend sheet follows the proposal').toBeVisible({ timeout: 15_000 });
    await expect(page.getByRole('button', { name: /提案を取り下げる/ })).toBeVisible();
    await page.getByRole('button', { name: 'Dismiss', exact: true }).click({ timeout: 5_000 }).catch(() => {});
    try {
      await expect(attend).toHaveCount(0, { timeout: 3_000 });
    } catch {
      await page.keyboard.press('Escape');
    }
    await expect(attend).toHaveCount(0);
    await expect(nextAttend.first()).toBeVisible({ timeout: 15_000 });

    const afterProposal = await page.locator('body').ariaSnapshot();
    expect(afterProposal, 'playthrough must remain non-terminal after the first proposal').not.toContain(
      'このプレイスルーは終了しました。',
    );

    expect(errors.pageErrors, 'uncaught page errors on Public Demo fresh start').toEqual([]);
    expect(errors.crashed, 'Public Demo page crashed').toBe(false);
    expect(errors.consoleErrors, 'unallowlisted console.error on Public Demo fresh start').toEqual([]);
  });

  // Owner decision (2026-12-15): Public Demo is the main game, so a bare
  // root visit must land on the Public Demo route (web/index.html rewrites
  // the hash before Flutter boots). Any query string keeps the old entry,
  // so `/?dev=1` (and every `/?e2e=1...` spec) still reaches Development.
  // Checked at DOMContentLoaded: the inline script has run by then, and
  // Flutter, which later rewrites the hash itself, has not booted yet.
  test('a bare root visit opens the Public Demo route; a query keeps Development', async ({ page }) => {
    await page.goto('/', { waitUntil: 'domcontentloaded' });
    expect(await page.evaluate(() => window.location.hash), 'bare root → Public Demo').toBe('#/public-demo-01');

    // A query string makes this a new document (not a same-page hash
    // change), so the inline script runs again for each of these.
    await page.goto('/?dev=1', { waitUntil: 'domcontentloaded' });
    expect(await page.evaluate(() => window.location.hash), '?dev=1 keeps Development').toBe('');

    await page.goto('/#/', { waitUntil: 'domcontentloaded' });
    expect(await page.evaluate(() => window.location.hash), 'Flutter-rewritten #/ → Public Demo').toBe(
      '#/public-demo-01',
    );
  });
});
