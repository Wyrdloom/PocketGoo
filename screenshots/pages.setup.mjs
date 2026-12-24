// Pocket Goo's setup for screenshots/pages.shots.mjs: sample requests for the Feature Requests page, whose board comes
// from api.myfi.ws, and a signed-in player's sample favorites for My Favorites.
import { expect } from '@playwright/test';
import { signIn, expectSignedIn } from '../tests/support/site.mjs';
const REQUESTS = [
    ['A fishing game', 'planned', 24, 'Catch goo fish of different sizes, with a new pond every day.'],
    ['Bigger digits in Sudoku', 'in_progress', 15, 'They are hard to read on a small phone.'],
    ['Leaderboards for more puzzles', 'open', 11, 'I would like to see how my Gloop times compare.'],
    ['Play a friend from two phones', 'open', 6, 'Checkers and Flip would be fun to play with someone far away.'],
].map(([title, status, votes, body], index) => ({
    number: index + 1, title, status, votes, comments: 0, mine: false, voted: false, linksApproved: true, hidden: false,
    edited: false, created: `2026-12-${10 + index}T12:00:00Z`, body, excerpt: body,
}));

const FAVORITES = {
    counts: { 'goo-valley': 214, sudoku: 187, klondike: 163, 'goo-golf': 98, gloop: 76, 'goo-tower': 52 },
    mine: ['goo-valley', 'gloop', 'klondike', 'goo-golf', 'sudoku', 'goo-tower'],
};
const PLAYER = 1;

// Answers part of the API with sample data, answer(url) for each request.
async function sampleApi(page, path, answer) {
    await page.route(`https://api.myfi.ws/${path}`, route => {
        const request = route.request();
        const headers = { 'access-control-allow-origin': request.headers().origin || '*', 'access-control-allow-credentials': 'true' };
        if (request.method() === 'OPTIONS') return route.fulfill({ status: 204, headers: { ...headers, 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' } });
        return route.fulfill({ headers, contentType: 'application/json', body: JSON.stringify(answer(new URL(request.url()))) });
    });
}

export async function setup(page, route) {
    if (route === '/favorites') {
        await signIn(page, PLAYER);
        await sampleApi(page, 'pocketgoo/favorites', () => FAVORITES);
    }
    if (route === '/feature-requests') {
        await sampleApi(page, 'featurerequests/**', url => url.pathname.endsWith('/board')
            ? { name: 'Feature Requests', description: 'Suggest games and features for Pocket Goo, and vote for the ideas you want most.', open: true, signedIn: false, banned: false }
            : { page: 1, pageCount: 1, perPage: 20, total: REQUESTS.length, items: REQUESTS });
    }
}

// A game is ready once it can be started, which takes a while when several pages are pictured at once.
export async function prepare(page, route) {
    if (route === '/favorites') {
        await expectSignedIn(page, PLAYER);
        await expect(page.locator('app-favorites app-game-tile')).toHaveCount(FAVORITES.mine.length);
    }
    if (route.startsWith('/games/')) await expect(page.locator('app-game').getByRole('button', { name: 'Start', exact: true })).toBeEnabled();
}
