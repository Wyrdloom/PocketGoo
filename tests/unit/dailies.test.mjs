import { test, expect, openPage, signIn, mount } from './support/site.mjs';

// app-next-daily, the button to the next daily challenge, and app-my-panel, the Player Panel's part about the player.

const GAMES = ['loners', 'gloop', 'sudoku', 'pairs'].map(id => ({ id, name: `The ${id}`, daily: true })).concat({ id: 'goo-golf', name: 'Goo Golf' });
async function answers(page, { counts = {}, mine = [] } = {}) {
    await page.route('**/game-data/games.json', route => route.fulfill({ contentType: 'application/json', body: JSON.stringify(GAMES) }));
    await page.route('**/pocketgoo/**', route => route.fulfill({ contentType: 'application/json', body: JSON.stringify({ counts, mine }) }));
}
const pick = (page, done, favorites, here) => page.evaluate(([games, done, favorites, here]) => document.querySelector('app-next-daily').pick(games, done, favorites, here), [GAMES, done, favorites, here]);
const finish = (page, ...ids) => page.evaluate(ids => { for (const id of ids) document.dispatchEvent(new CustomEvent('daily-done', { detail: { id } })); }, ids);

test('the next daily is one not finished today: a favorite first, then the one most players like', async ({ page }) => {
    await answers(page);
    await openPage(page, '/about');
    await mount(page, '<app-next-daily></app-next-daily>');
    await expect(page.locator('app-next-daily button')).toBeVisible();
    const favorites = { counts: { gloop: 90, pairs: 5, sudoku: 40, 'goo-golf': 999 }, mine: ['pairs', 'goo-golf'] };
    expect(await pick(page, [], favorites)).toBe('pairs');
    expect(await pick(page, ['pairs'], favorites)).toBe('gloop');
    expect(await pick(page, ['pairs', 'gloop'], favorites)).toBe('sudoku');
    // Not the game being looked at, unless it's the only one left
    expect(await pick(page, ['pairs'], favorites, 'gloop')).toBe('sudoku');
    expect(await pick(page, ['pairs', 'sudoku', 'loners'], favorites, 'gloop')).toBe('gloop');
    expect(await pick(page, ['pairs', 'sudoku', 'loners', 'gloop'], favorites)).toBeUndefined();
    // Without favorites or their counts there's still one to play
    expect(['loners', 'sudoku']).toContain(await pick(page, ['pairs', 'gloop'], {}));
});

test('the button gives way to a word of praise once every daily is finished, and yesterday\'s don\'t count', async ({ page }) => {
    await answers(page);
    await openPage(page, '/about');
    await page.evaluate(() => webui.setData('session-dailies-done', { seed: 20200101, games: ['loners', 'gloop', 'sudoku', 'pairs'] }));
    await mount(page, '<app-next-daily></app-next-daily>');
    await expect(page.locator('app-next-daily button')).toBeVisible();
    await finish(page, 'loners', 'gloop', 'sudoku', 'loners', 'pairs');
    await expect(page.locator('app-next-daily p')).toContainText('every daily challenge');
    await expect(page.locator('app-next-daily button')).toBeHidden();
});

test('put away, the button stays put away until it\'s asked for, as beside a game that isn\'t over', async ({ page }) => {
    await answers(page);
    await openPage(page, '/about');
    await mount(page, '<app-next-daily hidden></app-next-daily><app-next-daily></app-next-daily>');
    // (Once the second one shows, the first has had its turn too)
    await expect(page.locator('app-next-daily:nth-of-type(2) button')).toBeVisible();
    const away = () => page.evaluate(() => document.querySelector('app-next-daily').hasAttribute('hidden'));
    expect(await away()).toBe(true);
    await page.evaluate(() => { document.querySelector('app-next-daily').hidden = false; });
    expect(await away()).toBe(false);
    await page.evaluate(() => { document.querySelector('app-next-daily').hidden = true; });
    expect(await away()).toBe(true);
});

test('the Player Panel shows today\'s challenges, the games played last, and favorites', async ({ page }) => {
    await signIn(page, 1);
    await answers(page, { mine: ['goo-golf', 'gone-game'] });
    await openPage(page, '/about');
    await page.evaluate(() => webui.setData('session-recent-games', ['sudoku', 'loners']));
    await mount(page, '<app-my-panel></app-my-panel>');
    const panel = page.locator('app-my-panel');
    await expect(panel.locator('.count')).toHaveText('0 of 4 finished today');
    await finish(page, 'loners');
    await expect(panel.locator('.count')).toHaveText('1 of 4 finished today');
    await expect(panel.locator('.recent a')).toHaveText(['The sudoku', 'The loners']);
    await expect(panel.locator('.mine .games a')).toHaveText(['Goo Golf']);
    await expect(panel.locator('.mine .games a')).toHaveAttribute('href', '/games/goo-golf');
    await expect(panel.locator('.none')).toBeHidden();
    await finish(page, 'gloop');
    await expect(panel.locator('.count')).toHaveText('2 of 4 finished today');
});

test('a player with nothing yet is told how to keep a favorite, and sees no empty lists', async ({ page }) => {
    await signIn(page, 1);
    await answers(page);
    await openPage(page, '/about');
    await mount(page, '<app-my-panel></app-my-panel>');
    await expect(page.locator('app-my-panel .none')).toBeVisible();
    await expect(page.locator('app-my-panel .recent')).toBeHidden();
    await expect(page.locator('app-my-panel .mine')).toBeHidden();
});
