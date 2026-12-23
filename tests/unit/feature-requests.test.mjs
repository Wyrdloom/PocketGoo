import { readFileSync } from 'node:fs';
import { test, expect, openPage } from './support/site.mjs';

// Pocket Goo's own feature request board, answered as api.myfi.ws's featurerequests functions answer.
const PAGE = readFileSync(new URL('../../webapp/d/feature-requests.md', import.meta.url), 'utf8');
const KEY = PAGE.match(/<webui-feature-requests key="([^"]*)"/)?.[1];
const IDEAS = [
    { number: 1, title: 'A fishing game', status: 'planned', votes: 5, comments: 0, mine: false, voted: false, linksApproved: true, hidden: false, edited: false, created: '2026-12-01T10:00:00Z', body: 'With <b>goo</b> fish.', excerpt: 'With <b>goo</b> fish.' },
    { number: 2, title: 'Bigger Sudoku digits', status: 'open', votes: 2, comments: 0, mine: false, voted: false, linksApproved: true, hidden: false, edited: false, created: '2026-12-02T10:00:00Z', body: 'For small phones.', excerpt: 'For small phones.' },
];

async function mockBoard(page) {
    const keys = [];
    await page.route('https://api.myfi.ws/featurerequests/**', route => {
        const request = route.request();
        const url = new URL(request.url());
        const headers = { 'access-control-allow-origin': request.headers().origin || '*', 'access-control-allow-credentials': 'true' };
        if (request.method() === 'OPTIONS') return route.fulfill({ status: 204, headers: { ...headers, 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' } });
        const body = request.postData() ? JSON.parse(request.postData()) : Object.fromEntries(url.searchParams);
        keys.push(body.key);
        const send = answer => route.fulfill({ headers, contentType: 'application/json', body: JSON.stringify(answer) });
        switch (`${request.method()} ${url.pathname}`) {
            case 'GET /featurerequests/board': return send({ name: 'Feature Requests', description: 'Suggest what to build.', open: true, signedIn: false, banned: false });
            case 'POST /featurerequests/list': return send({ page: 1, pageCount: 1, perPage: body.perPage, total: IDEAS.length, items: IDEAS });
            case 'GET /featurerequests/item': return send(IDEAS.find(i => i.number === parseInt(body.number, 10)));
            case 'POST /featurerequests/comments': return send({ page: 1, pageCount: 1, perPage: body.perPage, total: 0, items: [] });
        }
        return route.fulfill({ status: 404, headers, contentType: 'text/plain', body: 'Unknown' });
    });
    return keys;
}

test('the page has the code of Pocket Goo\'s board', () => {
    expect(KEY, 'Copy the board\'s site code from www.myfi.ws/feature-requests into webapp/d/feature-requests.md').toMatch(/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/);
});

test('the page shows the board, and opening a request keeps the page with an address to share', async ({ page }) => {
    const keys = await mockBoard(page);
    await openPage(page, '/feature-requests');
    const board = page.locator('webui-feature-requests');
    await expect(board).toHaveAttribute('view', 'list');
    await expect(board).toContainText('A fishing game');
    await expect(board).toContainText('With <b>goo</b> fish.');
    expect(keys.every(key => key === KEY)).toBe(true);
    await board.getByRole('link', { name: 'Bigger Sudoku digits' }).click();
    await expect(page).toHaveURL(/\/feature-requests\/issue-2$/);
    await expect(board).toHaveAttribute('view', 'item');
    await expect(board).toContainText('For small phones.');
});

test('a shared request address opens the page on that request', async ({ page }) => {
    await mockBoard(page);
    await openPage(page, '/feature-requests/issue-1');
    const board = page.locator('webui-feature-requests');
    await expect(board).toHaveAttribute('view', 'item');
    await expect(board).toContainText('With <b>goo</b> fish.');
});
