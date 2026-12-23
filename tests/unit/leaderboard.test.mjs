import { test, expect, openPage, signIn, mount } from './support/site.mjs';

// app-leaderboard, on its own page part. The API's answers are the test's own, as its spec describes them.

async function answers(page, calls, replies = {}) {
    await page.route('**/pocketgoo/**', async route => {
        const request = route.request();
        const url = new URL(request.url());
        const key = `${request.method()} ${url.pathname.replace(/^\/pocketgoo\//, '')}`;
        const data = request.postData();
        calls.push([key, data && data !== 'null' ? JSON.parse(data) : url.search]);
        const { status = 200, body = '' } = replies[key] || { status: 404 };
        await route.fulfill({ status, contentType: 'application/json', body: typeof body === 'string' ? body : JSON.stringify(body) });
    });
}
const TOP = { players: 2, top: [{ rank: 1, name: '<b>Ann</b>', played: 31950, me: false }, { rank: 2, name: 'Bo', played: 83250, me: true }], me: { rank: 2, name: 'Bo', played: 83250 } };
const board = page => page.locator('app-leaderboard');
const made = calls => calls.map(([key]) => key);
const show = page => mount(page, '<app-leaderboard game="loners"></app-leaderboard>');
const tell = (page, event, detail) => page.evaluate(([event, detail]) => {
    document.dispatchEvent(new CustomEvent(event, { detail: { id: 'loners', level: 0, daily: true, date: '2026-12-22', ...detail } }));
}, [event, detail]);

test('a guest sees today\'s times as text, and is asked to sign in', async ({ page }) => {
    const calls = [];
    await answers(page, calls, { 'GET daily/leaderboard': { body: TOP } });
    await openPage(page, '/about');
    await show(page);
    await expect(board(page).locator('li').nth(0)).toContainText('<b>Ann</b>');
    await expect(board(page).locator('li').nth(0)).toContainText('0:31.9');
    await expect(board(page).locator('li').nth(1)).toContainText('1:23.2');
    await expect(board(page).locator('.guest')).toBeVisible();
    await expect(board(page).locator('form')).toBeHidden();
    // Nothing is sent for a guest: the message that comes after shows the finish was handled.
    await tell(page, 'begin', {});
    await tell(page, 'finish', { won: true, timed: true, played: 9000 });
    await expect(board(page).locator('[role="status"]')).toContainText('Sign in');
    expect(new Set(made(calls))).toEqual(new Set(['GET daily/leaderboard']));
});

test('a signed-in player\'s start and time are sent for the daily puzzle', async ({ page }) => {
    const calls = [];
    await signIn(page, 1);
    await answers(page, calls, {
        'GET daily/leaderboard': { body: TOP },
        'GET player': { body: { name: 'Bo', shown: true } },
        'POST daily/start': { status: 204 },
        'POST daily/finish': { body: { played: 83250, rank: 2, players: 2 } },
    });
    await openPage(page, '/about');
    await show(page);
    await expect(board(page).locator('input')).toHaveValue('Bo');
    // Neither an extra puzzle nor another level has a leaderboard.
    await tell(page, 'begin', { daily: false });
    await tell(page, 'begin', { level: 1 });
    await tell(page, 'begin', {});
    await tell(page, 'finish', { won: true, timed: true, played: 83250 });
    await expect(board(page).locator('[role="status"]')).toHaveText('Your time is saved. You\'re number 2 of 2.');
    expect(calls.filter(([key]) => key.startsWith('POST'))).toEqual([
        ['POST daily/start', { game: 'loners', date: '2026-12-22' }],
        ['POST daily/finish', { game: 'loners', date: '2026-12-22', played: 83250, generator: 1 }],
    ]);
});

test('a player chooses their name and whether others see it', async ({ page }) => {
    const calls = [];
    const replies = { 'GET daily/leaderboard': { body: { players: 0, top: [], me: null } }, 'GET player': { body: { name: '', shown: false } }, 'PUT player': { status: 409, body: 'That name is taken.' } };
    await signIn(page, 1);
    await answers(page, calls, replies);
    await openPage(page, '/about');
    await show(page);
    await expect(board(page).locator('.message')).toContainText('No times yet');
    const said = board(page).locator('[role="status"]');
    const save = board(page).locator('[name="save"]');
    await board(page).locator('webui-toggle-icon').click();
    await save.click();
    await expect(said).toContainText('Choose a name');
    expect(made(calls)).not.toContain('PUT player');
    await board(page).locator('input').fill('Ann');
    await save.click();
    await expect(said).toHaveText('That name is taken.');
    replies['PUT player'] = { body: { name: 'Ann B', shown: true } };
    await save.click();
    await expect(said).toContainText('Saved. Your times are shown');
    await expect(board(page).locator('input')).toHaveValue('Ann B');
    expect(calls.findLast(([key]) => key === 'PUT player')[1]).toEqual({ name: 'Ann', shown: true });
});

test('a leaderboard that can\'t be loaded says so', async ({ page }) => {
    await answers(page, [], { 'GET daily/leaderboard': { status: 500, body: 'secret details' } });
    await openPage(page, '/about');
    await show(page);
    await expect(board(page).locator('.message')).toHaveText('The leaderboard couldn\'t be loaded. Please try again later.');
});
