import { readFile } from 'node:fs/promises';
import { test, expect, expectSignedIn, openPage, signIn } from '../support/site.mjs';

// app-game, mostly on the Loners page. It runs the engine's WebAssembly and WebGL2 in a worker, so webapp/pkg must exist (run
// PowerShell/RunLocal.ps1 or `wasm-pack build --target web --out-dir pkg` in webapp first). The rules themselves are
// tested in engine/tests.

const TODAY = '2026-12-22T12:00:00';

async function openGame(page, { start = true } = {}) {
    await page.clock.setFixedTime(new Date(TODAY));
    await openPage(page, '/games/loners');
    await expect(undo(page)).toBeDisabled();
    await expect(button(page, 'Start')).toBeEnabled();
    if (start) await begin(page);
}
const board = page => page.locator('app-game canvas');
async function begin(page, name = 'Start') {
    await button(page, name).click();
    await expect(board(page)).toBeVisible();
}
const button = (page, name) => page.locator('app-game').getByRole('button', { name, exact: true });
const timer = page => page.locator('app-game').getByRole('timer');
const undo = page => button(page, 'Undo');
const status = page => page.locator('app-game [role="status"]');
const told = page => page.locator('app-game .score');
const solutionToday = page => page.locator('app-game').evaluate(async el => (await el.puzzle()).solution);

test('the puzzle of the day is solved with the keyboard alone, and Exit goes back to the games', async ({ page }) => {
    await openGame(page);
    const solution = await solutionToday(page);
    await page.locator('app-game canvas').focus();
    let at = 0;
    for (const [row, col] of solution.entries()) {
        for (; at < col; at++) await page.keyboard.press('ArrowRight');
        for (; at > col; at--) await page.keyboard.press('ArrowLeft');
        await page.keyboard.press('Enter');
        await expect(status(page)).toHaveText(new RegExp(`^Row ${row + 1}, column ${col + 1}\\..*crossed out`));
        await page.keyboard.press('Space');
        if (row < 6) {
            await expect(status(page)).toContainText('loner');
            await page.keyboard.press('ArrowDown');
        }
    }
    await expect(status(page)).toHaveText(/^Solved! Every loner has its space\. Your time: \d+:\d\d\.$/);
    // Out of full screen and back to every game
    await button(page, 'Exit').click();
    await expect(page).toHaveURL(/\/$/);
    await expect(page.locator('app-games').first()).toBeVisible();
});

test('the puzzle of the day is solved by pressing cells, and Undo and Reset take it back', async ({ page }) => {
    await openGame(page);
    const solution = await solutionToday(page);
    const canvas = page.locator('app-game canvas');
    const { width } = await canvas.boundingBox();
    const press = (row, col) => canvas.click({ position: { x: (col + 0.5) * width / 7, y: (row + 0.5) * width / 7 } });
    for (const [row, col] of solution.entries()) {
        await press(row, col);
        await press(row, col);
    }
    await expect(status(page)).toHaveText(/^Solved! Every loner has its space\. Your time: \d+:\d\d\.$/);
    await undo(page).click();
    await expect(status(page)).toHaveText('');
    await expect(undo(page)).toBeEnabled();
    await button(page, 'Reset').click();
    await expect(undo(page)).toBeDisabled();
});

test('the board is hidden and no time counts until Start is pressed', async ({ page }) => {
    await openWithClock(page, { start: false });
    await expect(board(page)).toBeHidden();
    await page.clock.runFor(60000);
    await expect(timer(page)).toHaveText('0:00');
    await begin(page);
    await expect(button(page, 'Start')).toBeHidden();
    await expect(board(page)).toBeFocused();
    await page.clock.runFor(61000);
    await expect(timer(page)).toHaveText(/^1:\d\d$/);
    // A new puzzle waits for Start too.
    await button(page, 'New Puzzle').click();
    await expect(page.locator('app-game').getByText('Extra puzzle')).toBeVisible();
    await expect(board(page)).toBeHidden();
    await page.clock.runFor(60000);
    await expect(timer(page)).toHaveText('0:00');
});

test('a preview of the game shows behind Start, and goes once it begins', async ({ page }) => {
    await openGame(page, { start: false });
    const preview = page.locator('app-game img');
    await expect(preview).toBeVisible();
    await expect(preview).toHaveAttribute('src', '/img/games/loners/preview.webp');
    await expect.poll(() => preview.evaluate(img => img.naturalWidth)).toBeGreaterThan(0);
    await begin(page);
    await expect(preview).toBeHidden();
    // It stands in for the hidden board again while paused, marked as not the player's own.
    await expect(page.locator('app-game')).not.toHaveAttribute('resume');
    await button(page, 'Pause').click();
    await expect(preview).toBeVisible();
    await expect(page.locator('app-game')).toHaveAttribute('resume');
});

test('Pause hides the board and stops the timer, and Continue brings both back as they were', async ({ page }) => {
    await openWithClock(page, { start: false });
    await expect(button(page, 'Pause')).toBeDisabled();
    await begin(page);
    await page.keyboard.press('Enter');
    await expect(undo(page)).toBeEnabled();
    await page.clock.runFor(61000);
    await expect(timer(page)).toHaveText(/^1:\d\d$/);
    await button(page, 'Pause').click();
    await expect(board(page)).toBeHidden();
    await expect(status(page)).toHaveText('Paused');
    await expect(undo(page)).toBeDisabled();
    await expect(button(page, 'Pause')).toBeDisabled();
    const paused = await timer(page).textContent();
    await page.clock.runFor(600000);
    await expect(timer(page)).toHaveText(paused);
    await begin(page, 'Continue');
    await expect(undo(page)).toBeEnabled();
    await page.clock.runFor(60000);
    await expect(timer(page)).toHaveText(/^2:\d\d$/);
});

test('the first puzzle is the daily one, and New Puzzle gives an extra one with a way back', async ({ page }) => {
    await openGame(page);
    const game = page.locator('app-game');
    await expect(game.getByText('Daily puzzle for December 22')).toBeVisible();
    await expect(button(page, 'Daily Puzzle')).toBeHidden();
    await button(page, 'New Puzzle').click();
    await expect(game.getByText('Extra puzzle')).toBeVisible();
    await button(page, 'Daily Puzzle').click();
    await expect(game.getByText('Daily puzzle for December 22')).toBeVisible();
    await expect(button(page, 'Daily Puzzle')).toBeHidden();
});

// The clock only moves when the test moves it.
async function openWithClock(page, { start = true } = {}) {
    await page.clock.install({ time: new Date(TODAY) });
    await openPage(page, '/games/loners');
    await expect(button(page, 'Start')).toBeEnabled();
    await expect(page.locator('app-game').getByText('Daily puzzle for December 22')).toBeVisible();
    if (start) await begin(page);
}
const setTime = (page, played, solved) => page.evaluate(([played, solved]) => webui.setData('session-daily-loners', { seed: 20261222, played, solved }), [played, solved]);

test('the timer counts, stops when the puzzle is solved, and starts again for a new puzzle', async ({ page }) => {
    await openWithClock(page);
    await page.clock.runFor(65000);
    await expect(timer(page)).toHaveText(/^1:\d\d$/);
    const solution = await solutionToday(page);
    await page.locator('app-game canvas').focus();
    let at = 0;
    for (const [row, col] of solution.entries()) {
        for (; at < col; at++) await page.keyboard.press('ArrowRight');
        for (; at > col; at--) await page.keyboard.press('ArrowLeft');
        await page.keyboard.press('Enter');
        await page.keyboard.press('Space');
        if (row < 6) await page.keyboard.press('ArrowDown');
    }
    await expect(status(page)).toHaveText(/Your time: 1:\d\d\.$/);
    const stopped = (await status(page).textContent()).match(/time: (\S+)\./)[1];
    await page.clock.runFor(60000);
    await expect(timer(page)).toHaveText(stopped);
    await button(page, 'New Puzzle').click();
    await expect(page.locator('app-game').getByText('Extra puzzle')).toBeVisible();
    await expect(timer(page)).toHaveText('0:00');
    // Back at the daily puzzle, its first time stands.
    await button(page, 'Daily Puzzle').click();
    await expect(status(page)).toHaveText(`You solved this one in ${stopped}. It won't be timed again.`);
    await begin(page, 'Play Again');
    await page.clock.runFor(60000);
    await expect(timer(page)).toHaveText(stopped);
});

test('the daily puzzle carries on from the time already played', async ({ page }) => {
    await openWithClock(page);
    await button(page, 'New Puzzle').click();
    await expect(page.locator('app-game').getByText('Extra puzzle')).toBeVisible();
    await setTime(page, 3725000, false);
    await button(page, 'Daily Puzzle').click();
    await expect(timer(page)).toHaveText('1:02:05');
    await begin(page, 'Continue');
    await page.clock.runFor(61000);
    await expect(timer(page)).toHaveText(/^1:03:\d\d$/);
});

test('the timer waits while the page is hidden', async ({ page }) => {
    await openWithClock(page);
    const hide = hidden => page.evaluate(hidden => {
        Object.defineProperty(document, 'hidden', { configurable: true, get: () => hidden });
        document.dispatchEvent(new Event('visibilitychange'));
    }, hidden);
    await hide(true);
    await page.clock.runFor(600000);
    await hide(false);
    await page.clock.runFor(2000);
    await expect(timer(page)).toHaveText(/^0:\d\d$/);
});

test('another size is another daily puzzle, and it is remembered', async ({ page }) => {
    await openGame(page);
    await page.locator('app-game [name="level"]').selectOption({ label: '6 by 6' });
    await expect(button(page, 'Start')).toBeEnabled();
    await expect(board(page)).toBeHidden();
    await expect.poll(async () => (await solutionToday(page)).length).toBe(6);
    await page.reload();
    await expect(button(page, 'Start')).toBeEnabled();
    await expect.poll(async () => (await solutionToday(page)).length).toBe(6);
});

test('wood painted for one game is kept for the next one, whose worker is a new one', async ({ page }) => {
    await page.addInitScript(() => {
        window.painted = [];
        window.given = [];
        const { postMessage } = Worker.prototype;
        Worker.prototype.postMessage = function (data, ...rest) {
            if (data?.act === 'canvas') {
                window.given.push(Object.keys(data.pictures));
                this.addEventListener('message', ({ data }) => { if (data.picture) window.painted.push([data.picture, data.dots.length]); });
            }
            return postMessage.call(this, data, ...rest);
        };
    });
    await openPage(page, '/games/mancala');
    await expect(button(page, 'Start')).toBeEnabled();
    const [painted, given] = await page.evaluate(() => [window.painted, window.given]);
    expect(painted).toContainEqual(['boards', 512 * 512 * 4]);
    expect(given).toEqual([[]]);
    // To another game with wood, without loading the page again
    await page.evaluate(() => webui.navigateTo('/games/backgammon'));
    await expect.poll(() => page.evaluate(() => window.given.length)).toBe(2);
    await expect(button(page, 'Start')).toBeEnabled();
    expect(await page.evaluate(() => window.given[1])).toEqual(expect.arrayContaining(painted.map(([name]) => name)));
    const names = await page.evaluate(() => window.painted.map(([name]) => name));
    expect(new Set(names).size, `painted twice: ${names}`).toBe(names.length);
});

test('a browser that can\'t draw the game is told so', async ({ page }) => {
    await page.route('**/game-worker.js', async route => {
        const script = await readFile(new URL('../../webapp/src-js/game-worker.js', import.meta.url), 'utf8');
        await route.fulfill({ contentType: 'text/javascript', body: `OffscreenCanvas.prototype.getContext = () => null;\n${script}` });
    });
    await openPage(page, '/games/loners');
    await expect(status(page)).toContainText('it has no WebGL2');
    await expect(button(page, 'Start')).toBeDisabled();
});

test.describe('on a touch screen', () => {
    test.use({ hasTouch: true, isMobile: true, viewport: { width: 390, height: 700 } });

    // Swipes up over the middle of the board, the way a finger does.
    async function swipe(page) {
        const { x, y, width, height } = await board(page).boundingBox();
        const touch = await page.context().newCDPSession(page);
        const at = { x: x + width / 2, y: y + height / 2 };
        await touch.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [at] });
        for (let step = 1; step <= 10; step++) await touch.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: at.x, y: at.y - step * 15 }] });
        await touch.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    }
    const boardTop = async page => (await board(page).boundingBox()).y;

    test('a swipe over a board that is only tapped scrolls the page', async ({ page }) => {
        await openPage(page, '/games/sudoku');
        await begin(page);
        const before = await boardTop(page);
        await swipe(page);
        await expect.poll(() => boardTop(page)).toBeLessThan(before);
    });

    test('a swipe over a board that is dragged on plays the game, and leaves the page where it is', async ({ page }) => {
        await openPage(page, '/games/loners');
        await begin(page);
        const before = await boardTop(page);
        await swipe(page);
        await expect(undo(page)).toBeEnabled();
        expect(await boardTop(page)).toBe(before);
    });
});

test('a game whose files are missing says it can\'t be played', async ({ page }) => {
    await page.route('**/game-data/loners/script.rhai', route => route.fulfill({ status: 404 }));
    await openPage(page, '/games/loners');
    await expect(status(page)).toContainText('can\'t be played right now');
});

test('a game that never opens says it took too long, not that it was closed', async ({ page }) => {
    await page.route('**/game-worker.js*', route => route.fulfill({ contentType: 'text/javascript', body: 'postMessage({}); onmessage = () => { };' }));
    await page.clock.install();
    const asked = page.waitForEvent('worker');
    await openPage(page, '/games/loners');
    await asked;
    await expect(page.locator('app-game')).toHaveAttribute('aria-busy', 'true');
    await expect(async () => {
        await page.clock.runFor(130000);
        await expect(page.locator('app-game [role="status"]')).toContainText('The game took too long to answer.', { timeout: 100 });
    }).toPass();
});

test('a game asks whether its saved files are still the newest', async ({ page }) => {
    await page.addInitScript(() => {
        window.asked = {};
        const real = window.fetch;
        window.fetch = (url, options) => {
            window.asked[`${url?.url || url}`.split('/').pop()] = options?.cache;
            return real(url, options);
        };
    });
    await openPage(page, '/games/goo-popper');
    await expect(button(page, 'Start')).toBeEnabled();
    expect(await page.evaluate(() => [window.asked['game.json'], window.asked['script.rhai']])).toEqual(['no-cache', 'no-cache']);
});

test('a detailed picture has no holes where its thin pieces meet', async ({ page }) => {
    await openPage(page, '/about');
    const read = name => readFile(new URL(`../../webapp/root_files/game-data/where-is-it/${name}`, import.meta.url), 'utf8');
    const game = [await read('game.json'), await read('script.rhai')];
    // (What's drawn is the engine's output here, not a look: this part of Russia is all land.)
    const colors = await page.evaluate(async ([data, script]) => {
        const { default: init, Stage } = await import('/webapp.js');
        await init();
        const canvas = new OffscreenCanvas(1200, 936);
        const stage = new Stage(canvas);
        stage.open(data, script, 0, 7, '', '');
        stage.enter(true);
        stage.draw(false);
        const paper = new OffscreenCanvas(1200, 936).getContext('2d');
        paper.drawImage(canvas, 0, 0);
        return [...new Set(new Uint32Array(paper.getImageData(727, 321, 81, 19).data.buffer))].length;
    }, game);
    expect(colors).toBe(1);
});

test('a piece keeps its shape when something drawn before it goes', async ({ page }) => {
    await openPage(page, '/about');
    const read = name => readFile(new URL(`../../webapp/root_files/game-data/brick-splat/${name}`, import.meta.url), 'utf8');
    const script = await read('script.rhai');
    const more = script.replace('fn draw() {', 'fn draw() { oval(0.1, 0.9, 0.1, 0.1, "ball");');
    expect(more).not.toBe(script);
    // (The bricks' part of the board, with and without a ball far below them)
    const [one, other] = await page.evaluate(async ([data, ...scripts]) => {
        const { default: init, Stage } = await import('/webapp.js');
        await init();
        return scripts.map(script => {
            const canvas = new OffscreenCanvas(400, 600);
            const stage = new Stage(canvas);
            stage.open(data, script, 0, 7, '', '');
            stage.enter(true);
            stage.draw(false);
            const paper = new OffscreenCanvas(400, 600).getContext('2d');
            paper.drawImage(canvas, 0, 0);
            return [...new Uint32Array(paper.getImageData(20, 40, 360, 140).data.buffer)].join();
        });
    }, [await read('game.json'), script, more]);
    expect(new Set(one.split(',')).size).toBeGreaterThan(100);
    expect(other === one).toBe(true);
});

test('wind, water, and slime keep moving while a game runs and nothing in it bursts', async ({ page }) => {
    await openPage(page, '/about');
    // (A stand-in for the engine, which tells how many seconds it was moved on by)
    await page.route('**/webapp.js*', route => route.fulfill({ contentType: 'text/javascript', body: `
        export default async () => {};
        export class Stage {
            seconds = 0;
            open() { return '{"moving":true}'; }
            status() { return '{"moving":true}'; }
            prepare() {} enter() {} draw() {} detail() {} scene_kind() { return ''; }
            is_animating() { return false; }
            frame() { return true; }
            animate(seconds) { this.seconds += seconds; }
            puzzle() { return this.seconds; }
        }` }));
    await page.evaluate(() => {
        const worker = new Worker('/game-worker.js', { type: 'module' });
        const asked = {};
        worker.onmessage = ({ data }) => asked[data.id]?.(data.answer);
        window.ask = (act, more, sent = []) => new Promise(done => {
            const id = Object.keys(asked).length + 1;
            asked[id] = done;
            worker.postMessage({ id, act, ...more }, sent);
        });
    });
    await page.evaluate(async () => {
        const canvas = new OffscreenCanvas(10, 10);
        await window.ask('canvas', { canvas }, [canvas]);
        await window.ask('open', {});
        await window.ask('play', { on: true });
    });
    // (More than the one drawing that brings the board in)
    await expect.poll(() => page.evaluate(() => window.ask('puzzle'))).toBeGreaterThan(0.5);
});

test('starting a kept game over asks first, and only then lets go of what was built up', async ({ page }) => {
    await openPage(page, '/games/goo-studio');
    await begin(page);
    await expect(told(page)).toHaveText('Pink goo wearing sprout');
    const { width } = await board(page).boundingBox();
    await board(page).click({ position: { x: width * 0.36, y: width * 1.315 } });
    await expect(told(page)).toHaveText('Pink goo wearing crown');
    const question = page.getByText('Start again with a plain goo?');
    await button(page, 'New Game').click();
    await expect(question).toBeVisible();
    await page.getByRole('button', { name: 'Cancel' }).click();
    await expect(question).toBeHidden();
    await begin(page, 'Continue');
    await expect(told(page)).toHaveText('Pink goo wearing crown');
    await button(page, 'New Game').click();
    await page.getByRole('button', { name: 'Confirm' }).click();
    await begin(page);
    await expect(told(page)).toHaveText('Pink goo wearing sprout');
});

/* Nothing is drawn, for what's about more than the picture: a machine without a graphics card takes seconds over every picture of a 3D game. */
const undrawn = async page => {
    await page.route('**/game-worker.js', async route => {
        const script = await readFile(new URL('../../webapp/src-js/game-worker.js', import.meta.url), 'utf8');
        await route.fulfill({ contentType: 'text/javascript', body: `${script}
            for (const name of ['drawArrays', 'drawArraysInstanced', 'drawElements', 'drawElementsInstanced']) WebGL2RenderingContext.prototype[name] = () => { };` });
    });
};

/* Goo Garden and Goo Realms once ended when everything was done, and only that they'd been finished was kept. They go on now, so
   whoever finished one gets it back, and keeps it from then on. */
for (const [id, whole] of [
    ['goo-garden', state => state.found.length === 42 && state.hearts >= 43],
    ['goo-realms', state => state.reached === 3 && state.stars.every(stars => stars > 0) && state.level > 1],
]) test(`${id} is given back to whoever had finished it, and stays`, async ({ page }) => {
    const kept = () => page.evaluate(id => webui.getData(`session-keep-${id}`), id);
    const isWhole = async () => { const now = await kept(); return !now.solved && whole(JSON.parse(now.board).state); };
    await undrawn(page);
    await openPage(page, '/games/loners');
    await page.evaluate(id => webui.setData(`session-keep-${id}`, { seed: 77, played: 61000, solved: true }), id);
    for (let visit = 0; visit < 2; visit++) {
        await openPage(page, `/games/${id}`);
        await begin(page, 'Continue');
        // (As it's kept when the page closes)
        await page.locator('app-game').evaluate(el => el.keep());
        expect(await isWhole()).toBe(true);
    }
    // A new one is still theirs to begin, once they've been asked
    await button(page, 'New Game').click();
    await page.getByRole('button', { name: 'Confirm' }).click();
    await begin(page);
    await page.locator('app-game').evaluate(el => el.keep());
    expect(await isWhole()).toBe(false);
});

test('a game that can\'t be given back opens as a new one, and is given back on a later visit', async ({ page }) => {
    await undrawn(page);
    const id = 'goo-garden';
    const record = { seed: 77, played: 61000, solved: true };
    const kept = () => page.evaluate(id => webui.getData(`session-keep-${id}`), id);
    // The worker's answer to one thing fails, as many times as `failing` says
    const fail = (act, failing) => page.evaluate(([act, failing]) => {
        const send = Worker.prototype.postMessage;
        Worker.prototype.postMessage = function (message, ...more) {
            if (message.act === act && failing-- > 0) this.onmessage({ data: { id: message.id, failed: 'broken for a test' } });
            else send.call(this, message, ...more);
        };
    }, [act, failing]);
    await openPage(page, '/games/loners');
    await page.evaluate(([id, record]) => webui.setData(`session-keep-${id}`, record), [id, record]);
    for (const act of ['open', 'save']) {
        await openPage(page, '/games/loners');
        await expect(button(page, 'Start')).toBeEnabled();
        await fail(act, 1);
        await page.evaluate(id => webui.navigateTo(`/games/${id}`), id);
        await expect(page.locator('app-game[src$="goo-garden"]:not([aria-busy])')).toBeVisible();
        await expect(button(page, 'Start')).toBeEnabled();
        // Leaving without playing keeps the record
        await page.locator('app-game').evaluate(el => el.keep());
        expect(await kept()).toEqual(record);
    }
    await openPage(page, `/games/${id}`);
    await expect(button(page, 'Continue')).toBeEnabled();
    expect(JSON.parse((await kept()).board).state.found).toHaveLength(42);
});

/* What the browser keeps of the player's: boards, times, and best results. (Coins are part of a kept board.) */
const keptOf = (page, id) => page.evaluate(id => Object.fromEntries([`session-daily-${id}`, `session-keep-${id}`, `session-best-${id}`].map(key => [key, JSON.stringify(webui.getData(key) ?? null)])), id);
async function watchDemo(page) {
    const before = await told(page).innerText();
    const own = JSON.stringify(await page.locator('app-game').evaluate(el => el.puzzle()));
    await button(page, 'Demo').click();
    await expect(page.locator('app-game .which span')).toHaveText('Demo');
    // (Until it has opened a game of its own. That a demo then never tells the page of an end is in engine/tests/watched.rs)
    await expect.poll(async () => await told(page).innerText() !== before || JSON.stringify(await page.locator('app-game').evaluate(el => el.puzzle())) !== own).toBe(true);
    // What saves the player's board as they go, and when the page closes
    await page.locator('app-game').evaluate(el => el.keep());
    await button(page, 'Stop Demo').click();
    await expect(button(page, 'Demo')).toBeEnabled();
}

test('a demo leaves the kept board, its coins, the best result, and the favorites as they were', async ({ page }) => {
    // (Favorites and saves are kept by the API, so what a demo mustn't change there is anything it would send)
    const sent = [];
    await signIn(page, 1);
    await page.route('**/pocketgoo/**', route => {
        const request = route.request();
        if (request.method() !== 'GET') sent.push(`${request.method()} ${request.url()}`);
        return route.fulfill({ contentType: 'application/json', body: JSON.stringify(request.method() === 'GET' ? { counts: { 'goo-merge': 12 }, mine: ['goo-merge'] } : {}) });
    });
    await openPage(page, '/games/goo-merge');
    await expectSignedIn(page, 1);
    await begin(page);
    const { width, height } = await board(page).boundingBox();
    await board(page).click({ position: { x: width * 0.3, y: height * 0.3 } });
    const heart = page.locator('app-favorite[game="goo-merge"][ready]');
    await expect(heart.getByRole('button')).toHaveAttribute('aria-label', 'Remove from favorites');
    await button(page, 'Pause').click();
    await page.evaluate(() => webui.setData('session-best-goo-merge', 7));
    await expect.poll(async () => JSON.parse((await keptOf(page, 'goo-merge'))['session-keep-goo-merge'])?.board?.length ?? 0).toBeGreaterThan(20);
    const [kept, says] = [await keptOf(page, 'goo-merge'), await told(page).innerText()];
    sent.length = 0;
    await watchDemo(page);
    expect(sent).toEqual([]);
    await expect(heart.locator('.said')).toHaveText('12 favorites');
    await expect(heart.getByRole('button')).toHaveAttribute('aria-label', 'Remove from favorites');
    expect(await keptOf(page, 'goo-merge')).toEqual(kept);
    // The player's own board is there to go on with
    await expect(button(page, 'Continue')).toBeEnabled();
    await expect(told(page)).toHaveText(says);
});

test('a demo leaves the solved puzzle of the day and its time as they were', async ({ page }) => {
    await openGame(page);
    const { width } = await board(page).boundingBox();
    for (const [row, col] of (await solutionToday(page)).entries()) await board(page).click({ clickCount: 2, delay: 20, position: { x: (col + 0.5) * width / 7, y: (row + 0.5) * width / 7 } });
    await expect(status(page)).toHaveText(/^Solved!/);
    const kept = await keptOf(page, 'loners');
    expect(JSON.parse(kept['session-daily-loners']).solved).toBe(true);
    // (Once it's solved, a demo is offered the next time the page is opened)
    await page.reload();
    await expect(button(page, 'Demo')).toBeEnabled();
    await watchDemo(page);
    expect(await keptOf(page, 'loners')).toEqual(kept);
});

test('full screen shows only the game and one bar of its buttons, and Escape leaves it', async ({ page }) => {
    await openGame(page);
    const isFull = () => page.locator('app-game').evaluate(el => el.matches(':fullscreen'));
    await button(page, 'Play in full screen').click();
    await expect.poll(isFull).toBe(true);
    for (const name of ['Pause', 'Undo', 'Reset', 'New Puzzle', 'Leave full screen']) await expect(button(page, name)).toBeInViewport({ ratio: 1 });
    await expect(board(page)).toBeInViewport({ ratio: 1 });
    await button(page, 'Pause').click();
    await expect(board(page)).toBeHidden();
    await begin(page, 'Continue');
    await button(page, 'Leave full screen').click();
    await expect.poll(isFull).toBe(false);
    await expect(button(page, 'Play in full screen')).toBeVisible();
});

test('on a phone on its side, no switch lies under the board in full screen, and it can be left', async ({ page }) => {
    await page.setViewportSize({ width: 785, height: 400 });
    await openPage(page, '/games/sudoku');
    await begin(page);
    await button(page, 'Play in full screen').click();
    await expect.poll(() => page.locator('app-game').evaluate(el => el.matches(':fullscreen'))).toBe(true);
    // (Until the bar stands beside the board)
    await expect.poll(() => page.locator('app-game').evaluate(el => {
        const at = part => el.shadowRoot.querySelector(part).getBoundingClientRect();
        const board = at('.place');
        const switches = [...el.shadowRoot.querySelectorAll('.choices > *')].map(one => one.getBoundingClientRect()).filter(one => one.width);
        return switches.length > 2 && switches.every(one => one.right <= board.left && one.bottom <= innerHeight);
    })).toBe(true);
    await button(page, 'Leave full screen').click();
    await expect.poll(() => page.locator('app-game').evaluate(el => el.matches(':fullscreen'))).toBe(false);
});

test('in full screen the board is in the middle of a wide canvas, and presses land on its cells', async ({ page }) => {
    await openGame(page);
    const solution = await solutionToday(page);
    await button(page, 'Play in full screen').click();
    await expect.poll(() => page.locator('app-game').evaluate(el => el.matches(':fullscreen'))).toBe(true);
    const { width, height } = await board(page).boundingBox();
    expect(width).toBeGreaterThan(height * 1.2);
    // (A little of the backdrop shows around the board, which is as tall as fits)
    const side = height / 1.08;
    const press = (row, col) => board(page).click({ position: { x: width / 2 + ((col + 0.5) / 7 - 0.5) * side, y: height / 2 + ((row + 0.5) / 7 - 0.5) * side } });
    for (const [row, col] of solution.entries()) {
        await press(row, col);
        await press(row, col);
    }
    await expect(status(page)).toHaveText(/^Solved!/);
});

test('where the browser has no full screen, the game fills the window, and New Game can still ask first', async ({ page }) => {
    await page.addInitScript(() => Object.defineProperty(Document.prototype, 'fullscreenEnabled', { get: () => false }));
    await openPage(page, '/games/goo-studio');
    await begin(page);
    await button(page, 'Play in full screen').click();
    await expect(page.locator('app-game')).toHaveAttribute('full', '');
    await expect(board(page)).toBeInViewport({ ratio: 1 });
    // What's at the page's corners is the game now, not the menu or the header.
    const covered = () => page.evaluate(() => [[2, 2], [innerWidth - 3, 2], [2, innerHeight - 3]].every(([x, y]) => document.elementFromPoint(x, y)?.localName === 'app-game'));
    await expect.poll(covered).toBe(true);
    await button(page, 'New Game').click();
    await page.getByRole('button', { name: 'Cancel' }).click();
    await expect(page.getByText('Start again with a plain goo?')).toBeHidden();
    await expect(page.locator('app-game')).toHaveAttribute('full', '');
    await page.keyboard.press('Escape');
    await expect(page.locator('app-game')).not.toHaveAttribute('full');
    await expect.poll(covered).toBe(false);
});

test('a button held with the mouse stays held when the press is what gives the board its focus', async ({ page }) => {
    await openPage(page, '/games/goo-studio');
    const data = JSON.stringify({ name: 'Hold', background: '#ffffff', colors: {}, daily: false, pieces: [{ type: 'button', id: 'shield', text: 'Shield', x: 0.4, y: 0.4, w: 0.2, h: 0.2 }] });
    const script = `
        fn start(puzzle) { #{ up: false, moments: 0 } }
        fn on_frame(seconds) { let now = pressing("shield"); if now == this.up && this.moments > 3 { return false; } this.moments = if now == this.up { this.moments + 1 } else { 0 }; this.up = now; true }
        fn on_button(id) { true }
        fn draw() { rect(0.1, 0.1, 0.2, 0.2, 0.02, "#ff0000"); }
        fn finished() { false }
        fn status() { (if this.up { "Up" } else { "Down" }) + (if this.moments > 3 { " and staying" } else { "" }) }`;
    await page.locator('app-game').evaluate((el, game) => { el.playGame(game); }, { data, script });
    await expect(button(page, 'Start')).toBeEnabled();
    await begin(page);
    await expect(told(page)).toHaveText('Down and staying');
    await button(page, 'Undo').evaluate(() => document.activeElement?.shadowRoot?.activeElement?.blur());
    const { x, y, width } = await board(page).boundingBox();
    await page.mouse.move(x + width / 2, y + width / 2);
    await page.mouse.down();
    await expect(told(page)).toHaveText('Up and staying');
    await page.mouse.up();
    await expect(told(page)).toHaveText('Down and staying');
});

test('a controller starts, plays, takes back, pauses, and fills the screen', async ({ page }) => {
    await page.addInitScript(() => {
        const pad = { connected: true, mapping: 'standard', axes: [0, 0, 0, 0], buttons: Array.from({ length: 17 }, () => ({ pressed: false, value: 0 })) };
        window.pad = pad;
        window.pads = [];
        // A flick of the stick lasts until the game has seen it once. Held any longer, it moves on again and again.
        navigator.getGamepads = () => {
            if (window.flicked && document.querySelector('app-game')?._pads?.size) {
                window.flicked = false;
                pad.axes = [0, 0, 0, 0];
            }
            return window.pads;
        };
        window.press = (i, on) => { pad.buttons[i] = { pressed: on, value: on ? 1 : 0 }; };
    });
    await openGame(page, { start: false });
    const press = i => page.evaluate(n => window.press(n, true), i);
    const letGo = i => page.evaluate(n => window.press(n, false), i);
    // Each press is held until what it does shows, and let go for as long as the game takes to see that.
    const settled = () => page.waitForFunction(() => !document.querySelector('app-game')._pads.size);
    const tap = async (i, check) => { await press(i); await check(); await letGo(i); await settled(); };
    await press(0);
    await page.evaluate(() => { window.pads = [window.pad]; window.dispatchEvent(new Event('gamepadconnected')); });
    await expect(board(page)).toBeVisible();
    await letGo(0);
    await settled();
    await page.evaluate(() => { window.pad.axes = [0.9, 0.2, 0, 0]; window.flicked = true; });
    await expect(status(page)).toContainText('Row 1, column 2');
    await settled();
    await tap(0, () => expect(status(page)).toContainText('crossed out'));
    await expect(undo(page)).toBeEnabled();
    await tap(4, () => expect(undo(page)).toBeDisabled());
    await tap(9, () => expect(button(page, 'Continue')).toBeVisible());
    await tap(9, () => expect(board(page)).toBeVisible());
    await tap(8, () => expect(page.locator('app-game')).toHaveAttribute('full', ''));
    await tap(8, () => expect(page.locator('app-game')).not.toHaveAttribute('full'));
});

test.describe('with two fingers', () => {
    test.use({ hasTouch: true, isMobile: true, viewport: { width: 390, height: 700 } });

    test('one steers while the other presses a button', async ({ page }) => {
        await openPage(page, '/games/goo-studio');
        const data = JSON.stringify({ name: 'Two', background: '#ffffff', colors: {}, daily: false, pieces: [{ type: 'button', id: 'jump', text: 'Jump', x: 0.7, y: 0.7, w: 0.2, h: 0.2 }] });
        const script = `
            fn start(puzzle) { #{ at: "nowhere", jumps: 0 } }
            fn on_press(x, y) { this.at = if x < 0.4 { "left" } else { "right" }; true }
            fn on_move(x, y) { this.on_press(x, y) }
            fn on_release(x, y) { this.at = "nowhere"; true }
            fn on_button(id) { this.jumps += 1; true }
            fn draw() { rect(0.1, 0.1, 0.2, 0.2, 0.02, "#ff0000"); }
            fn finished() { false }
            fn status() { "Steers " + this.at + ", jumped " + this.jumps }`;
        await page.locator('app-game').evaluate((el, game) => { el.playGame(game); }, { data, script });
        await expect(button(page, 'Start')).toBeEnabled();
        await begin(page);
        await expect(told(page)).toHaveText('Steers nowhere, jumped 0');
        const { x, y, width } = await board(page).boundingBox();
        const touch = await page.context().newCDPSession(page);
        const at = (px, py, id) => ({ x: x + width * px, y: y + width * py, id });
        const send = (type, ...touchPoints) => touch.send('Input.dispatchTouchEvent', { type, touchPoints });
        await send('touchStart', at(0.2, 0.5, 1));
        await expect(told(page)).toHaveText('Steers left, jumped 0');
        await send('touchStart', at(0.2, 0.5, 1), at(0.8, 0.8, 2));
        // (Lifts only the finger it names)
        await send('touchEnd', at(0.8, 0.8, 2));
        await expect(told(page)).toHaveText('Steers left, jumped 1');
        await send('touchMove', at(0.5, 0.5, 1));
        await expect(told(page)).toHaveText('Steers right, jumped 1');
        await send('touchEnd');
        await expect(told(page)).toHaveText('Steers nowhere, jumped 1');
    });
});

test('a game tile in app-games opens its game from anywhere on it, and the keyboard reaches it by name', async ({ page }) => {
    await openPage(page, '/puzzle-games');
    const tile = page.locator('app-games > app-game-tile').filter({ hasText: 'Loners' });
    await expect(tile).toHaveRole('listitem');
    await tile.getByRole('link', { name: 'Loners', exact: true }).focus();
    await expect(tile.getByRole('link')).toBeFocused();
    // (On its picture, well away from the link's own words)
    await tile.click({ position: { x: 40, y: 40 } });
    await expect(page).toHaveURL(/\/games\/loners$/);
    await expect(page.locator('app-game')).toBeVisible();
});

test('an address with no page shows app-lost, with ways back to the games', async ({ page }) => {
    await openPage(page, '/nothing-is-here');
    const lost = page.locator('app-lost');
    await expect(lost.getByRole('heading', { name: 'This page slipped out of our pocket' })).toBeVisible();
    await lost.getByText('All the Games').click();
    await expect(page).toHaveURL(/\/$/);
    await expect(page.locator('app-game-tile').first()).toBeVisible();
});

test('sharing sends the game, then how it went, and saves a picture with neither the board nor its answer, and another game is a press away', async ({ page }) => {
    // (So short that what comes under the board starts out of sight. Set before the board is there, which shrinks to fit it)
    await page.setViewportSize({ width: 360, height: 560 });
    await openGame(page);
    const share = page.locator('app-game .share');
    await expect(share).toHaveAttribute('text', 'Play Loners free in your browser');
    await expect(share).toHaveAttribute('url', '/games/loners');
    const result = page.locator('app-game .tell webui-share');
    await expect(result).toBeHidden();
    const solution = await solutionToday(page);
    const canvas = board(page);
    const { width } = await canvas.boundingBox();
    for (const [row, col] of solution.entries()) for (let i = 0; i < 2; i++) await canvas.click({ position: { x: (col + 0.5) * width / 7, y: (row + 0.5) * width / 7 } });
    await expect(result).toHaveAttribute('text', /^I finished today's Loners in \d+:\d\d\. Can you beat it\?$/);
    await expect(result).toBeVisible();
    const picture = await result.evaluate(async el => {
        const file = await el.getPicture();
        const { width, height } = await createImageBitmap(file);
        return { name: file.name, type: file.type, width, height };
    });
    expect(picture).toEqual({ name: 'pocket-goo-loners.jpg', type: 'image/jpeg', width: 1080, height: 1080 });
    // A daily game that's over has its next one beside Share, which begins with that one press, and comes into sight by itself
    await expect(button(page, 'Next Daily Challenge')).toBeInViewport({ ratio: 1 });
    // All of it stays on the screen of a phone on its side, in full screen
    const before = page.viewportSize();
    await page.setViewportSize({ width: 740, height: 360 });
    await button(page, 'Play in full screen').click();
    for (const name of ['Next Daily Challenge', 'Play Another', 'Exit', 'Leave full screen']) await expect(button(page, name)).toBeInViewport({ ratio: 1 });
    await expect(result).toBeInViewport({ ratio: 1 });
    await expect(canvas).toBeInViewport({ ratio: 1 });
    await button(page, 'Leave full screen').click();
    await page.setViewportSize(before);
    await button(page, 'Play Another').click();
    await expect(page.locator('app-game').getByText('Extra puzzle')).toBeVisible();
    await expect(button(page, 'Pause')).toBeEnabled();
    await expect(button(page, 'Play Another')).toBeHidden();
    await expect(button(page, 'Next Daily Challenge')).toBeHidden();
});

test('what somebody made in a game is sent in its address, and opens from there once', async ({ page }) => {
    // Loners, whose first square is what's made: 1 crosses it out
    await page.route('**/game-data/loners/script.rhai', async route => {
        // (Read from its file: route.fetch would ask a real server on this port, and only a developer's machine has one)
        const script = await readFile(new URL('../../webapp/root_files/game-data/loners/script.rhai', import.meta.url), 'utf8');
        await route.fulfill({ contentType: 'text/plain', body: `${script}
            fn link() { "mark-" + this.marks[0][0] }
            fn open_link(code) { if code != "mark-1" { return false; } this.marks[0][0] = 1; "fresh" }` });
    });
    const share = page.locator('app-game .share');
    await page.clock.setFixedTime(new Date(TODAY));
    await openPage(page, '/games/loners#made=mark-1');
    await begin(page, 'Watch');
    await expect(share).toHaveAttribute('url', '/games/loners#made=mark-1');
    // Another address on the same page opens too, and one the game can't read, or that isn't plain letters, is let be
    for (const made of ['mark-7', '%3Cb%3E']) {
        await page.evaluate(made => { location.hash = `made=${made}`; }, made);
        await expect(button(page, 'Watch')).toBeHidden();
        await expect(share).toHaveAttribute('url', /^\/games\/loners#made=mark-\d$/);
    }
    await expect(page.locator('app-game')).not.toContainText('mark-');
});

test('a game that goes on can share how it went, in words of its own that never tell the answer, and leads to the next daily challenge', async ({ page }) => {
    await page.route('**/pocketgoo/favorites', route => route.fulfill({ contentType: 'application/json', headers: { 'access-control-allow-origin': new URL(page.url()).origin, 'access-control-allow-credentials': 'true' }, body: JSON.stringify({ counts: { 'close-enough': 9, loners: 3, 'goo-golf': 50 }, mine: [] }) }));
    await openPage(page, '/games/five-letters');
    await begin(page);
    const share = page.locator('app-game .share');
    const result = page.locator('app-game .tell webui-share');
    await expect(share).toHaveAttribute('text', 'Play Five Letters free in your browser');
    await expect(result).toBeHidden();
    const canvas = board(page);
    // (The first button is the word of the day)
    await canvas.press('ArrowDown');
    await canvas.press('ArrowUp');
    await canvas.press('Enter');
    await expect(told(page)).toHaveText('Try 1 of 6');
    // The day comes from the game's worker, whose clock can't be set, so today's word is read from what it keeps
    const word = () => page.evaluate(() => {
        const kept = webui.getData('session-keep-five-letters')?.board;
        return kept ? JSON.parse(kept).state.today.word : '';
    });
    await expect.poll(word).toMatch(/^[A-Z]{5}$/);
    // (One try, since each turns over slowly where drawing is slow)
    for (const key of [...(await word()).toLowerCase(), 'Enter']) await canvas.press(key);
    await expect(told(page)).toContainText('You found it');
    await expect(result).toHaveAttribute('text', /^Five Letters, [A-Z][a-z]+ \d+: 1 of 6\n★★★★★$/);
    await expect(result).toBeVisible();
    await expect(share).toHaveAttribute('text', await result.getAttribute('text'));
    // Its word of the day is over, so the next daily challenge is a press away: the one most players like, already begun
    await button(page, 'Next Daily Challenge').click();
    await expect(page).toHaveURL(/\/games\/close-enough$/);
    await expect(board(page)).toBeVisible();
    await expect.poll(() => page.evaluate(() => {
        const kept = webui.getData('session-keep-close-enough')?.board;
        const { topic, screen } = kept ? JSON.parse(kept).state.tops : {};
        return [topic, screen];
    })).toEqual([-2, 'play']);
    await expect(button(page, 'Next Daily Challenge')).toBeHidden();
});

test('on a phone, Start and Demo scroll the page just enough for a tall board to be seen to its last button', async ({ page }) => {
    await page.setViewportSize({ width: 412, height: 860 });
    // (How much of the board is below what the page's scroller shows)
    const hidden = () => board(page).evaluate(canvas => {
        let box = canvas;
        while (box && !(box.scrollHeight > box.clientHeight && /auto|scroll/.test(getComputedStyle(box).overflowY))) box = box.assignedSlot ?? box.parentElement ?? box.getRootNode().host;
        return Math.round(canvas.getBoundingClientRect().bottom - (box?.getBoundingClientRect().bottom ?? innerHeight));
    });
    for (const name of ['Start', 'Demo']) {
        await openPage(page, '/games/tiny-quest');
        await expect(button(page, name)).toBeEnabled();
        // (With evaluate, as Playwright's own click could scroll the page itself)
        await button(page, name).evaluate(el => el.click());
        await expect(page.locator('app-game')).toHaveAttribute('started', '');
        await expect.poll(hidden).toBeLessThanOrEqual(0);
    }
});
for (const [where, width, height] of [['a phone', 390, 780], ['a computer', 1280, 900]]) test(`on ${where}, the Help bubble covers neither the game nor the header's buttons, and shows its help in tabs`, async ({ page }) => {
    await page.setViewportSize({ width, height });
    await openPage(page, '/games/goo-mines');
    const help = page.locator('webui-page-help[beside]');
    const bubble = help.locator('button.bubble');
    await expect(bubble).toBeVisible();
    // (The header can still be settling, as Sign In is drawn)
    await expect.poll(() => help.evaluate(el => {
        const box = el.shadowRoot.querySelector('button.bubble').getBoundingClientRect();
        const covers = other => {
            const at = other?.getBoundingClientRect();
            return !!at?.width && at.left < box.right - 1 && at.right > box.left + 1 && at.top < box.bottom - 1 && at.bottom > box.top + 1;
        };
        const search = document.querySelector('webui-site-search')?.shadowRoot.querySelector('webui-page-help')?.shadowRoot.querySelector('button.bubble');
        const others = { game: document.querySelector('app-game'), search, title: null, feedback: document.querySelector('header webui-feedback'), alerts: document.querySelector('header webui-alerts'), account: document.querySelector('header webui-myfi-info') };
        return Object.keys(others).filter(name => covers(others[name]));
    })).toEqual([]);
    await bubble.click();
    // (A tab that isn't shown is slid out of view, not hidden)
    const step = help.locator('app-guide-step').first();
    await expect(step).toBeInViewport();
    await help.locator('webui-button[slot="tabs"]', { hasText: 'Controls' }).click();
    await expect(help.getByText('On a keyboard:')).toBeInViewport();
    await expect(step).not.toBeInViewport();
    await help.locator('webui-button[slot="tabs"]', { hasText: 'Clearing Without Guessing' }).click();
    await expect(help.getByRole('heading', { name: '1. Count the Sleeping Goos' })).toBeAttached();
    await expect(help.getByText('as in other minesweeper-style puzzles')).toBeInViewport();
});

test('a game moved on the page before it was ready still opens, and stays open', async ({ page }) => {
    await page.clock.install({ time: new Date(TODAY) });
    // The engine is held back until the page has had time to close a game that was taken away
    let letGo;
    const held = new Promise(done => { letGo = done; });
    await page.context().route('**/*.wasm', async route => { await held; await route.fallback(); });
    const asked = page.context().waitForEvent('request', request => request.url().includes('.wasm'));
    await openPage(page, '/about');
    // (Off the page when its `connected` would have run, so that runs once it's back, in place of `reconnected`)
    await page.evaluate(async () => {
        const first = document.createElement('app-game');
        document.body.append(first);
        await customElements.whenDefined('app-game');
        first.remove();
        const game = document.createElement('app-game');
        game.setAttribute('src', '/game-data/loners');
        document.body.append(game);
        game.remove();
        await game._preloaded;
        await new Promise(done => setTimeout(done, 50));
        document.body.append(game);
    });
    await asked;
    await page.clock.runFor(3000);
    letGo();
    await expect(button(page, 'Start')).toBeEnabled();
    await begin(page);
    expect((await solutionToday(page)).length).toBe(7);
});

test('letters drawn before the site\'s font had come are drawn again in it', async ({ page }) => {
    let send;
    const held = new Promise(resolve => { send = resolve; });
    await page.route('**/fonts/nunito/*.woff2', async route => { await held; await route.fallback(); });
    // The game's worker tells how wide some words are in the font it draws each letter with
    await page.route('**/game-worker.js', async route => {
        const script = await readFile(new URL('../../webapp/src-js/game-worker.js', import.meta.url), 'utf8');
        await route.fulfill({ contentType: 'text/javascript', body: `
            const told = new BroadcastChannel('letters');
            const { fillText } = OffscreenCanvasRenderingContext2D.prototype;
            OffscreenCanvasRenderingContext2D.prototype.fillText = function (...all) {
                told.postMessage(this.measureText('Marble Run').width / parseFloat(this.font.match(/([\\d.]+)px/)[1]));
                return fillText.apply(this, all);
            };
            ${script}` });
    });
    await page.addInitScript(() => {
        new BroadcastChannel('letters').onmessage = ({ data }) => { window.lettersWidth = data; };
    });
    const width = () => page.evaluate(() => window.lettersWidth ?? 0);
    await openPage(page, '/games/five-letters');
    await begin(page);
    await expect.poll(width).toBeGreaterThan(0);
    const before = await width();
    send();
    // (The same font under another name, which nobody has asked for before)
    const nunito = await page.evaluate(async () => {
        const file = `${webui.cdnRoot}fonts/nunito/5.woff2`;
        document.fonts.add(await new FontFace('Come Late', `url(${file})`, { weight: '800' }).load());
        const context = document.createElement('canvas').getContext('2d');
        context.font = '800 100px "Come Late"';
        return context.measureText('Marble Run').width / 100;
    });
    expect(Math.abs(before - nunito)).toBeGreaterThan(0.05);
    await expect.poll(async () => Math.abs(await width() - nunito)).toBeLessThan(0.05);
});
