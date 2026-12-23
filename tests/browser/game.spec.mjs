import { readFile } from 'node:fs/promises';
import { test, expect, openPage } from '../support/site.mjs';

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
const solutionToday = page => page.locator('app-game').evaluate(async el => (await el.puzzle()).solution);

test('the puzzle of the day is solved with the keyboard alone', async ({ page }) => {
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

// The drawing is the engine's output, so this checks that each style draws, and draws differently.
test('every art style draws the board in its own way', async ({ page }) => {
    await openGame(page);
    const drawn = new Set();
    for (const style of ['glossy', 'cartoon', 'watercolor', 'pencil', 'flat']) {
        await page.locator('app-game [name="style"]').selectOption(style);
        await expect.poll(async () => {
            const image = (await board(page).screenshot()).toString('base64');
            return image.length > 2000 && !drawn.has(image) && drawn.add(image) && true;
        }).toBe(true);
    }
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
        return [...new Set(new Uint32Array(paper.getImageData(735, 308, 90, 23).data.buffer))].length;
    }, game);
    expect(colors).toBe(1);
});
