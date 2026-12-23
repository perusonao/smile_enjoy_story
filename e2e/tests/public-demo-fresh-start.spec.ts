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

    // 序盤の強制イベント（Owner決定 2026-12-19）: 最初の提案は、選ぶまで閉じられない
    // 判断として出る。ただし開始直後には自動で開かない（Owner承認 2026-12-23）:
    // ホームを見せたうえで、ミッションの「案件に提案する」ボタンから開く.
    const forcedTitle = page.getByText('佐藤健をどちらの案件へ提案しますか？', { exact: true });
    const missionButton = page.getByRole('button', { name: '案件に提案する' });
    await expect(missionButton.first(), 'home shows the mission button first').toBeVisible({ timeout: 45_000 });
    await expect(forcedTitle, 'first proposal does not open by itself').toHaveCount(0);
    await missionButton.first().click();
    await expect(forcedTitle, 'first proposal is a forced event').toBeVisible({ timeout: 15_000 });
    const projects = page.getByRole('button', { name: /提案は無料/ });
    await expect(projects, 'two projects to choose from').toHaveCount(2);
    await expect(page.getByRole('button', { name: /見送る/ }), 'no way to pass').toHaveCount(0);

    // 外を押す・Esc では閉じられない.
    await page.getByRole('button', { name: 'Dismiss', exact: true }).click({ timeout: 3_000 }).catch(() => {});
    await page.keyboard.press('Escape');
    await waitForRenderedFrames(page);
    await expect(forcedTitle, 'forced proposal cannot be dismissed').toBeVisible();

    // 案件を選ぶと、盛るかの確認は挟まず、そのまま面談の判断へ進む.
    await projects.first().click();
    const attend = page.getByRole('button', { name: /同席して面談に臨む/ });
    const alone = page.getByRole('button', { name: /同席せず本人だけで受ける/ });
    await expect(attend, 'attend sheet follows the proposal').toBeVisible({ timeout: 15_000 });
    await expect(alone).toBeVisible();
    await expect(page.getByRole('button', { name: /そのまま出す/ })).toHaveCount(0);
    await expect(page.getByRole('button', { name: /提案を取り下げる/ })).toHaveCount(0);
    await page.getByRole('button', { name: 'Dismiss', exact: true }).click({ timeout: 3_000 }).catch(() => {});
    await page.keyboard.press('Escape');
    await waitForRenderedFrames(page);
    await expect(attend, 'forced interview cannot be dismissed').toBeVisible();

    // 本人だけで受ける: 面談ミニゲームを最後まで進めて閉じる.
    await alone.click();
    const advance = page.getByRole('button', { name: /答えを聞く|次の質問へ|結果を見る/ });
    const closeInterview = page.getByRole('button', { name: '閉じる', exact: true });
    // 上位面談に合格すると合格の演出が出て、「客先面談の結果を受ける」を押すまで
    // 進まない（Owner決定 2026-12-19）。不合格なら「閉じる」の結果画面.
    const receiveResult = page.getByRole('button', { name: /客先面談の結果を受ける/ });
    await expect(async () => {
      if ((await closeInterview.count()) === 0 && (await receiveResult.count()) === 0) {
        await advance.first().click({ timeout: 3_000 });
      }
      expect(
        (await closeInterview.count()) + (await receiveResult.count()),
        'interview result reached',
      ).toBeGreaterThan(0);
    }).toPass({ timeout: 45_000 });
    if ((await receiveResult.count()) > 0) {
      await receiveResult.first().click();
    } else {
      await closeInterview.first().click();
    }

    // 合否のあと: 佐藤 健が合格して参画が決まると、2人目（鈴木葵）の提案・面談も
    // 強制で続く（落ちたときはホームに戻る）。結果や単価の2択を片づけながら
    // 強制の流れを最後まで進めると、ホームに戻って4月が続いている.
    await expect(async () => {
      const raw = await page.locator('body').ariaSnapshot();
      if (raw.includes('S.E.S. Public Demo 0.1')) return;
      const step = projects
        .first()
        .or(alone)
        .or(receiveResult)
        .or(page.getByRole('button', { name: /^参画先を決める/ }))
        .or(page.getByRole('button', { name: /参画\s*する/ }))
        .or(page.getByRole('button', { name: /提示単価のまま受ける/ }))
        .or(page.getByRole('button', { name: 'OK', exact: true }))
        .or(advance)
        .or(closeInterview);
      if ((await step.count()) > 0) await step.first().click({ timeout: 3_000 });
      const after = await page.locator('body').ariaSnapshot();
      expect(after, 'Public Demo identity').toContain('S.E.S. Public Demo 0.1');
    }).toPass({ timeout: 120_000 });

    const home = await page.locator('body').ariaSnapshot();
    expect(home, 'fresh-start month').toContain('4月');
    expect(home, 'initial employee').toContain('佐藤 健');
    expect(home, 'fresh start must not already be terminal').not.toContain('このプレイスルーは終了しました。');
    expect(home, 'fresh start must not already be bankrupt').not.toContain('倒産');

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
