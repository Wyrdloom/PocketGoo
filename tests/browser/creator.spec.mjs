import { readFile } from 'node:fs/promises';
import { test, expect, openPage, signIn } from '../support/site.mjs';

// app-creator, with its app-creator-arrange and app-creator-pixels. It runs the engine's WebAssembly, so webapp/pkg must
// exist, as for game.spec.mjs.

const creator = page => page.locator('app-creator');
const button = (page, name) => creator(page).locator('.actions, .top').getByRole('button', { name, exact: true }).first();
const tab = (page, name) => creator(page).getByRole('tab', { name, exact: true });
const saved = page => creator(page).locator('.saved');

async function openCreator(page, route = '/create?game=loners') {
    await signIn(page, 1);
    await openPage(page, route);
    if (route.includes('game=')) await expect(tab(page, 'Script')).toBeVisible();
}

test('a guest is asked to sign in', async ({ page }) => {
    await openPage(page, '/create');
    await expect(page.getByText('Sign in at the top of the page to begin.')).toBeVisible();
    await expect(creator(page)).toHaveCount(0);
});

test('a game of the site opens, is changed, and is still there after a reload', async ({ page }) => {
    await openCreator(page);
    await expect(creator(page).locator('.name')).toHaveText('Loners');
    const name = creator(page).getByLabel('Name', { exact: true });
    await name.fill('My Loners');
    await name.press('Tab');
    await expect(creator(page).locator('.name')).toHaveText('My Loners');
    await expect(saved(page)).toHaveText('Saved in this browser');
    await page.goto('/create');
    await expect(creator(page).getByText('My Loners')).toBeVisible();
});

test('a script with a mistake is explained, and Undo brings back the one that works', async ({ page }) => {
    await openCreator(page);
    await tab(page, 'Script').click();
    const script = creator(page).locator('textarea.code');
    await script.fill('fn start(puzzle) { #{ } }\nfn draw() { nonsense }\nfn finished() { false }');
    await script.press('Tab');
    await expect(creator(page).getByRole('alert')).toContainText('nonsense');
    await button(page, 'Undo').click();
    await expect(creator(page).getByRole('alert')).toBeHidden();
});

test('a 3D board to start from works, and its ball rolls to where the keys send it', async ({ page }) => {
    await openCreator(page, '/create');
    await creator(page).getByRole('button', { name: /A 3D board/ }).click();
    await expect(creator(page).getByRole('alert')).toBeHidden();
    const game = creator(page).locator('app-game');
    await game.getByRole('button', { name: 'Start', exact: true }).click();
    await expect(game).toContainText('5 berries left');
    await game.locator('canvas').focus();
    await page.keyboard.press('ArrowLeft');
    await expect.poll(async () => JSON.parse(await game.evaluate(el => el.ask('save'))).state.x).toBe(-1);
});

test('a downloaded game opens again from its file', async ({ page }) => {
    await openCreator(page);
    const [download] = await Promise.all([page.waitForEvent('download'), button(page, 'Download').click()]);
    const file = JSON.parse(await readFile(await download.path(), 'utf8'));
    expect(file.data.name).toBe('Loners');
    file.data.name = 'From a file';
    await button(page, 'All Games').click();
    await creator(page).locator('input[type="file"]').setInputFiles({ name: 'game.json', mimeType: 'application/json', buffer: Buffer.from(JSON.stringify(file)) });
    await expect(creator(page).locator('.name')).toHaveText('From a file');
});

test('pieces are moved on the arranging board with the arrow keys and by dragging', async ({ page }) => {
    await openCreator(page, '/create?game=sudoku');
    await tab(page, 'Pieces').click();
    const arrange = creator(page).locator('app-creator-arrange');
    const item = arrange.locator('.item').last();
    const place = () => arrange.evaluate(el => { const { x, y } = el._items.at(-1).item; return { x, y }; });
    const before = await place();
    await item.focus();
    await page.keyboard.press('ArrowUp');
    await expect.poll(async () => (await place()).y).toBeCloseTo(before.y - 0.01, 3);
    const { x, y, width, height } = await item.boundingBox();
    await page.mouse.move(x + width / 2, y + height / 2);
    await page.mouse.down();
    await page.mouse.move(x + width / 2, y + height / 2 - 60, { steps: 4 });
    await page.mouse.up();
    await expect.poll(async () => (await place()).y).toBeLessThan(before.y - 0.05);
});

test('a drawing is painted square by square, and can be as big as the map', async ({ page }) => {
    await openCreator(page, '/create');
    await page.evaluate(() => {
        const el = document.createElement('app-creator-pixels');
        document.querySelector('app-creator').after(el);
    });
    const pixels = page.locator('app-creator-pixels');
    await expect.poll(() => pixels.evaluate(el => typeof el.show)).toBe('function');
    await pixels.evaluate(el => {
        el.addEventListener('change', ev => { window.drawn = ev.detail; });
        el.show(['..', '..'], { a: '#ff0000' });
    });
    await pixels.locator('[data-at="0,1"]').click();
    await expect.poll(() => page.evaluate(() => window.drawn)).toEqual(['.a', '..']);
    await pixels.locator('[name="cols"]').fill('120');
    await pixels.locator('[name="cols"]').press('Tab');
    await expect.poll(() => page.evaluate(() => window.drawn[0].length)).toBe(120);
});
