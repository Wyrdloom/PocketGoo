import { test, expect, openPage, signIn, mount } from './support/site.mjs';

// app-favorite, the heart on a game and on its app-game-tile, and app-favorites, the page of them. The API's answers are the
// test's own.

async function answers(page, calls, { counts = { loners: 1200, 'goo-golf': 1 }, mine = ['goo-golf', 'loners'], put = {}, get = {} } = {}) {
    await page.route('**/pocketgoo/**', async route => {
        const request = route.request();
        const isPut = request.method() === 'PUT';
        const data = isPut ? JSON.parse(request.postData()) : null;
        calls.push(isPut ? [data.game, data.favorite] : request.method());
        const { status = 200, body } = isPut ? put : get;
        await route.fulfill({ status, contentType: 'application/json', body: body ?? JSON.stringify(isPut ? { game: data.game, favorite: data.favorite === 'true', count: 1300 } : { counts, mine }) });
    });
}
const heart = (page, game) => page.locator(`app-favorite[game="${game}"]`);
const press = (page, game) => heart(page, game).locator('button').click();
const show = page => mount(page, '<app-favorite game="loners"></app-favorite><app-favorite game="gloop"></app-favorite><app-favorite game="goo-golf"></app-favorite>');

test('a guest sees how many favorites each game has, and is asked to sign in to add one', async ({ page }) => {
    const calls = [];
    await answers(page, calls, { mine: [] });
    await openPage(page, '/about');
    await show(page);
    await expect(heart(page, 'loners').locator('.count')).toHaveText('1.2K');
    await expect(heart(page, 'loners').locator('.said')).toHaveText('1200 favorites');
    await expect(heart(page, 'goo-golf').locator('.said')).toHaveText('1 favorite');
    await expect(heart(page, 'gloop').locator('.said')).toHaveText('No favorites');
    await press(page, 'loners');
    await expect(page.locator('dialog[open], webui-dialogs')).toContainText('Sign in to keep your favorite games');
    await expect(heart(page, 'loners').locator('button')).toHaveAttribute('aria-label', 'Add to favorites');
    // Loaded once for all three, and nothing was sent.
    expect(calls).toEqual(['GET']);
});

test('a player adds a favorite and takes it off, and every heart of that game changes', async ({ page }) => {
    const calls = [];
    await signIn(page, 1);
    await answers(page, calls, { mine: ['goo-golf'] });
    await openPage(page, '/about');
    await mount(page, '<app-favorite game="loners"></app-favorite><app-game-tile game="loners"><a slot="name" href="/games/loners">Loners</a></app-game-tile><app-favorite game="goo-golf"></app-favorite>');
    await expect(heart(page, 'goo-golf').locator('button')).toHaveAttribute('aria-label', 'Remove from favorites');
    await press(page, 'loners');
    for (const at of [0, 1]) {
        await expect(heart(page, 'loners').nth(at).locator('button')).toHaveAttribute('aria-label', 'Remove from favorites');
        // The server's count, with what others did since
        await expect(heart(page, 'loners').nth(at).locator('.count')).toHaveText('1.3K');
    }
    await press(page, 'goo-golf');
    await expect(heart(page, 'goo-golf').locator('button')).toHaveAttribute('aria-label', 'Add to favorites');
    await expect.poll(() => calls.filter(Array.isArray)).toEqual([['loners', 'true'], ['goo-golf', 'false']]);
});

test('a favorite that can\'t be saved goes back, and says why', async ({ page }) => {
    await signIn(page, 1);
    await answers(page, [], { mine: [], put: { status: 429, body: 'Too many changes. Please try again in a minute.' } });
    await openPage(page, '/about');
    await show(page);
    await expect(heart(page, 'loners').locator('.count')).toHaveText('1.2K');
    await press(page, 'loners');
    await expect(page.locator('body')).toContainText('Too many changes.');
    await expect(heart(page, 'loners').locator('button')).toHaveAttribute('aria-label', 'Add to favorites');
    await expect(heart(page, 'loners').locator('.said')).toHaveText('1200 favorites');
});

test('without the counts there are no hearts', async ({ page }) => {
    const calls = [];
    await answers(page, calls, { get: { status: 404, body: '' } });
    await openPage(page, '/about');
    await show(page);
    await expect.poll(() => calls.length).toBe(1);
    await expect(page.locator('app-favorite[ready]')).toHaveCount(0);
});

test('a copy of the site the API doesn\'t answer keeps favorites in its browser, so they can be tried', async ({ page }) => {
    const calls = [];
    await signIn(page, 1);
    await answers(page, calls, { get: { status: 403, body: 'This endpoint is only available from www.pocketgoo.com.' } });
    await openPage(page, '/about');
    await show(page);
    await expect(heart(page, 'loners').locator('.said')).toHaveText('No favorites');
    await press(page, 'loners');
    await expect(heart(page, 'loners').locator('.said')).toHaveText('1 favorite');
    await openPage(page, '/favorites');
    await expect(page.locator('app-favorites app-game-tile a')).toHaveText('Loners');
    expect(calls.filter(Array.isArray)).toEqual([]);
});

test('My Favorites lists the player\'s games, newest first, and keeps one that was just taken off', async ({ page }) => {
    await signIn(page, 1);
    await answers(page, [], { mine: ['goo-golf', 'gone-game', 'loners'] });
    await openPage(page, '/favorites');
    const tiles = page.locator('app-favorites app-game-tile');
    await expect(tiles).toHaveCount(2);
    await expect(tiles.nth(0).locator('a[href="/games/goo-golf"]')).toHaveText('Goo Golf');
    await expect(tiles.nth(1).locator('a[href="/games/loners"]')).toHaveText('Loners');
    await press(page, 'goo-golf');
    await expect(heart(page, 'goo-golf').locator('button')).toHaveAttribute('aria-label', 'Add to favorites');
    await expect(tiles).toHaveCount(2);
});

test('My Favorites says what to do when there are none, and to a guest', async ({ page }) => {
    await answers(page, [], { mine: [] });
    await openPage(page, '/favorites');
    await expect(page.locator('app-favorites [role="status"]')).toContainText('Sign in to keep your favorite games');
    await expect(page.locator('app-favorites webui-button')).toHaveAttribute('href', /stoicdreams\.com\/signin\?domain=.*&return=%2Ffavorites/);
    await signIn(page, 1);
    await openPage(page, '/favorites');
    await expect(page.locator('app-favorites [role="status"]')).toContainText('no favorites yet');
    await expect(page.locator('app-favorites webui-button')).toHaveCount(0);
});

test('My Favorites says when it can\'t load them', async ({ page }) => {
    await signIn(page, 1);
    await answers(page, [], { get: { status: 500, body: '' } });
    await openPage(page, '/favorites');
    await expect(page.locator('app-favorites [role="status"]')).toContainText('couldn\'t be loaded');
});
