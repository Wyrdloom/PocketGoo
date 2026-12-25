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
    await expect(page.getByRole('heading', { name: 'What Is Fabric Creator Web?' })).toBeVisible();
    await expect(page.locator('webui-page-help[heading="Creator Help"]')).toHaveCount(0);
});

test('Help opens the guide beside the Creator, and its first game can be made by following it', async ({ page }) => {
    await openCreator(page, '/create');
    const help = page.locator('webui-page-help[heading="Creator Help"]');
    await help.getByRole('button', { name: 'Help' }).first().click();
    await expect(help.getByRole('heading', { name: 'The Tabs' })).toBeVisible();
    await help.getByText('Your First Game', { exact: true }).click();
    await expect(help.getByText('This takes about ten minutes.')).toBeVisible();
    await help.evaluate(el => el.close());

    await creator(page).getByRole('button', { name: /A board to tap/ }).click();
    await tab(page, 'Levels').click();
    for (const [level, most] of [['Small', '9'], ['Large', '25']]) {
        const part = creator(page).getByRole('group', { name: level, exact: true });
        await part.getByLabel('Name of the new value').fill('most');
        await part.getByLabel('Kind of value').selectOption('Number');
        await part.getByRole('button', { name: 'Add', exact: true }).click();
        await part.getByLabel('Most', { exact: true }).fill(most);
        await part.getByLabel('Most', { exact: true }).press('Tab');
    }
    // Each block of code in the guide takes the place of the function it names, as its steps say.
    const guide = await readFile(new URL('../../webapp/d/content/creator/first-game.md', import.meta.url), 'utf8');
    const blocks = [...guide.matchAll(/```rhai\r?\n([\s\S]*?)```/g)].map(match => match[1].replaceAll('\r\n', '\n').trim());
    expect(blocks).toHaveLength(3);
    await tab(page, 'Script').click();
    const script = creator(page).locator('textarea.code');
    let text = await script.inputValue();
    for (const block of blocks) {
        const name = /^fn \w+\(\)/.exec(block)[0];
        const old = new RegExp(`^${name.replace(/[()]/g, '\\$&')} \\{(?:.*\\}$|[\\s\\S]*?^\\})`, 'm');
        expect(text).toMatch(old);
        text = text.replace(old, () => block);
    }
    await script.fill(text);
    const game = creator(page).locator('app-game');
    await expect(saved(page)).toHaveText('Saved in this browser');
    await expect(creator(page).getByRole('alert')).toBeHidden();
    await game.getByRole('button', { name: 'Start', exact: true }).click();
    await expect(game).toContainText('Presses left: 9');
    await game.locator('canvas').focus();
    for (let left = 8; left > 0; left--) {
        await page.keyboard.press('Enter');
        await expect(game).toContainText(`Presses left: ${left}`);
    }
    await page.keyboard.press('Enter');
    await expect(game).toContainText('Out of presses. Try again!');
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

test('a song is chosen for a game, and its switch is beside the board', async ({ page }) => {
    await openCreator(page);
    await expect(creator(page).getByRole('button', { name: 'Turn music on', exact: true })).toBeHidden();
    const song = creator(page).getByLabel('Song');
    await song.selectOption({ label: 'Puddle Hop (Cheerful)' });
    await expect(creator(page).getByRole('button', { name: 'Turn music on', exact: true })).toBeVisible();
    await expect(saved(page)).toHaveText('Saved in this browser');
    await song.selectOption({ label: 'None of its own' });
    await expect(creator(page).getByRole('button', { name: 'Turn music on', exact: true })).toBeHidden();
});

for (const id of ['goo-racing', 'goo-match', 'goo-defense', 'goo-tower', 'goo-studio', 'goo-realms', 'goo-valley', 'goo-outpost', 'goo-factory', 'turned-around']) test(`the larger game ${id} opens in every tab and can be started`, async ({ page }) => {
    await openCreator(page, `/create?game=${id}`);
    for (const each of await creator(page).getByRole('tab').all()) {
        await each.click();
        await expect(each).toHaveAttribute('aria-selected', 'true');
    }
    const game = creator(page).locator('app-game');
    await game.getByRole('button', { name: 'Start', exact: true }).click();
    await expect(game.locator('.score')).not.toBeEmpty();
    await expect(game.locator('[role="status"]')).toBeEmpty();
});

test('a script with a mistake is explained, and Undo brings back the one that works', async ({ page }) => {
    await openCreator(page);
    await tab(page, 'Script').click();
    const script = creator(page).locator('textarea.code');
    await script.fill('fn start(puzzle) { #{ } }\nfn draw() { nonsense }\nfn finished() { false }');
    // (No Tab after it: in this box that's typed, so on a slow machine it would be a second step to undo)
    await expect(creator(page).getByRole('alert')).toContainText('nonsense');
    await button(page, 'Undo').click();
    await expect(script).not.toHaveValue(/nonsense/);
    await expect(creator(page).getByRole('alert')).toBeHidden();
});

test('a word game says so when the word list can\'t be loaded', async ({ page }) => {
    await page.route('**/game-data/words.txt', route => route.fulfill({ status: 404, body: 'Not here' }));
    await openCreator(page, '/create?game=word-ladder');
    await button(page, 'Play').click();
    await expect(creator(page).getByRole('alert')).toContainText('The word list couldn\'t be loaded. Please try again.');
});

test('a 3D board to start from works, and its goo slides to where the keys send it', async ({ page }) => {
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

test('a game of ours shows its picture until Start, and not once its copy has been changed', async ({ page }) => {
    await openCreator(page, '/create?game=loners');
    const picture = creator(page).locator('app-game .board img');
    await expect(picture).toHaveAttribute('src', '/img/games/loners/preview.webp');
    await tab(page, 'Game').click();
    await creator(page).getByLabel('Name', { exact: true }).fill('Mine');
    await creator(page).getByLabel('Name', { exact: true }).press('Tab');
    await expect(saved(page)).toHaveText('Saved in this browser');
    await page.reload();
    await expect(tab(page, 'Script')).toBeVisible();
    await expect(creator(page).getByRole('button', { name: 'Start', exact: true })).toBeEnabled();
    await expect(picture).toBeHidden();
});

test('the level maker is set up in Levels, shows what is coming, and lets any level be tried', async ({ page }) => {
    await openCreator(page, '/create');
    await creator(page).getByRole('button', { name: /A board to tap/ }).click();
    await tab(page, 'Script').click();
    const script = creator(page).locator('textarea.code');
    const others = (await script.inputValue()).replace('fn status()', 'fn unused()');
    await script.fill(`${others}\nfn status() { let l = make_level(first_level()); "Level " + first_level() + " has " + l.size }\n`);
    await tab(page, 'Levels').click();
    await creator(page).getByRole('button', { name: 'Turn on the level maker' }).click();

    // It's in the script as well, and what's set shows at once in the levels to come
    const part = creator(page).getByRole('group', { name: 'Number: size' });
    for (const [label, value] of [['At first', '7'], ['At the hardest', '7'], ['Up or down by', '0']]) await part.getByLabel(label).fill(value);
    await creator(page).getByRole('button', { name: 'Add an extra' }).click();
    const extra = creator(page).getByRole('group', { name: 'Extra: extra' });
    await extra.getByLabel('From made level').fill('2');
    await extra.getByLabel('From made level').press('Tab');
    const coming = creator(page).getByRole('list', { name: 'Levels to come' }).getByRole('listitem');
    await creator(page).getByLabel('From level').fill('2');
    await creator(page).getByLabel('From level').press('Tab');
    await expect(coming.first()).toContainText('Size 7, Extra');

    const game = creator(page).locator('app-game');
    await expect(game).toContainText('Level 1 has 7');
    await coming.nth(3).getByRole('button', { name: 'Play level 5' }).click();
    await expect(game).toContainText('Level 5 has 7');
    // Trying one changes nothing for players
    await expect(saved(page)).toHaveText('Saved in this browser');
    await creator(page).getByRole('button', { name: 'Turn off the level maker' }).click();
    await expect(coming).toHaveCount(0);
    await tab(page, 'Script').click();
    await expect(script).toHaveValue(/fn make\(plan\)/);
});
