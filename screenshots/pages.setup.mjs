// Pocket Goo's setup for screenshots/pages.shots.mjs: sample requests for the Feature Requests page, whose board comes
// from api.myfi.ws.
import { expect } from '@playwright/test';
const REQUESTS = [
    ['A fishing game', 'planned', 24, 'Catch goo fish of different sizes, with a new pond every day.'],
    ['Bigger digits in Sudoku', 'in_progress', 15, 'They are hard to read on a small phone.'],
    ['Leaderboards for more puzzles', 'open', 11, 'I would like to see how my Gloop times compare.'],
    ['Play a friend from two phones', 'open', 6, 'Checkers and Flip would be fun to play with someone far away.'],
].map(([title, status, votes, body], index) => ({
    number: index + 1, title, status, votes, comments: 0, mine: false, voted: false, linksApproved: true, hidden: false,
    edited: false, created: `2026-12-${10 + index}T12:00:00Z`, body, excerpt: body,
}));

export async function setup(page, route) {
    if (route !== '/feature-requests') return;
    await page.route('https://api.myfi.ws/featurerequests/**', route => {
        const request = route.request();
        const headers = { 'access-control-allow-origin': request.headers().origin || '*', 'access-control-allow-credentials': 'true' };
        if (request.method() === 'OPTIONS') return route.fulfill({ status: 204, headers: { ...headers, 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' } });
        const answer = new URL(request.url()).pathname.endsWith('/board')
            ? { name: 'Feature Requests', description: 'Suggest games and features for Pocket Goo, and vote for the ideas you want most.', open: true, signedIn: false, banned: false }
            : { page: 1, pageCount: 1, perPage: 20, total: REQUESTS.length, items: REQUESTS };
        return route.fulfill({ headers, contentType: 'application/json', body: JSON.stringify(answer) });
    });
}

// A game is ready once it can be started, which takes a while when several pages are pictured at once.
export async function prepare(page, route) {
    if (route.startsWith('/games/')) await expect(page.locator('app-game').getByRole('button', { name: 'Start', exact: true })).toBeEnabled();
}
