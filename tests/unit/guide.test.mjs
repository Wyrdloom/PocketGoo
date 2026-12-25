import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { test, expect, openPage, mount } from './support/site.mjs';
import { readGames } from '../../tools/games.mjs';

// app-guide and app-guide-step, which show how to play a game, and the pictures they and app-game's Start screen need.

const DATA = new URL('../../webapp/root_files/game-data/', import.meta.url);
const PICTURES = new URL('../../webapp/root_files/img/games/', import.meta.url);
const read = (id, name) => JSON.parse(readFileSync(new URL(`${id}/${name}`, DATA), 'utf8'));
const games = readGames().map(game => game.id);

test('every game has a guide with a step for each line of how to play it, and all its pictures', () => {
    const wrong = [];
    for (const id of games) {
        const { how } = read(id, 'game.json');
        if (!existsSync(new URL(`${id}/guide.json`, DATA))) { wrong.push(`${id} has no guide.json`); continue; }
        const { steps, topics = {} } = read(id, 'guide.json');
        if (steps.length !== how.length) wrong.push(`${id} has ${how.length} lines and ${steps.length} steps`);
        const wanted = ['preview.webp', 'share.jpg', ...how.map((_, i) => `${i + 1}.webp`), ...Object.keys(topics).map(name => `${name}.webp`)].sort();
        const there = existsSync(new URL(id, PICTURES)) ? readdirSync(new URL(id, PICTURES)).sort() : [];
        if (`${there}` !== `${wanted}`) wrong.push(`${id} has the pictures ${there}, and needs ${wanted}`);
    }
    expect(wrong, 'Write the guide.json, then run `npm run screenshots`').toEqual([]);
});

test('every longer guide shows pictures of its games, and they are all there', () => {
    const guides = new URL('../../webapp/d/guides/', import.meta.url);
    const wrong = [];
    for (const name of readdirSync(guides)) {
        const pictures = [...readFileSync(new URL(name, guides), 'utf8').matchAll(/image="\/img\/games\/([^"]+)"/g)].map(([, picture]) => picture);
        if (pictures.length < 3) wrong.push(`${name} shows ${pictures.length} pictures`);
        for (const picture of pictures) if (!existsSync(new URL(picture, PICTURES))) wrong.push(`${name} shows ${picture}, which isn't there`);
    }
    expect(wrong).toEqual([]);
});

test('every game\'s help is in its Help bubble, in tabs, with its longer guide where there is one', () => {
    const wrong = [];
    for (const id of games) {
        const page = readFileSync(new URL(`../../webapp/d/games/${id}.md`, import.meta.url), 'utf8');
        const [before, rest = ''] = page.split('<webui-page-help ');
        const [help, after = ''] = rest.split('</webui-page-help>');
        const tabs = [...help.matchAll(/<webui-button slot="tabs"[^>]*>([^<]+)</g)].map(([, name]) => name);
        const wanted = ['How to Play', 'Controls', ...(read(id, 'game.json').tips?.length ? ['Tips'] : [])];
        if (`${tabs.slice(0, wanted.length)}` !== `${wanted}`) wrong.push(`${id} has the tabs ${tabs}`);
        if (help.split('slot="content"').length - 1 !== tabs.length) wrong.push(`${id} has a tab without content`);
        if (/app-guide|^## /m.test(before + after)) wrong.push(`${id} has help outside its bubble`);
        for (const [, src] of help.matchAll(/src="(\/d\/[^"?]+)/g)) if (!existsSync(new URL(`../../webapp${src}`, import.meta.url))) wrong.push(`${id} shows ${src}, which isn't there`);
    }
    expect(wrong, 'Run `npm run games`').toEqual([]);
    const guided = id => /content\/guides\/([\w-]+)\.md/.exec(readFileSync(new URL(`../../webapp/d/games/${id}.md`, import.meta.url), 'utf8'))?.[1];
    expect(['sudoku', 'pocket-sudoku', 'picture-grid', 'goo-mines', 'klondike', 'gloop'].map(guided)).toEqual(['sudoku', 'sudoku', 'picture-grid', 'goo-mines', 'solitaire', undefined]);
});

test('a game\'s help shows a numbered picture with each line of how to play it', async ({ page }) => {
    await openPage(page, '/games/gloop');
    const steps = page.locator('webui-page-help app-guide app-guide-step');
    const { how } = read('gloop', 'game.json');
    await expect(steps).toHaveCount(how.length);
    for (const [i, line] of how.entries()) {
        const step = steps.nth(i);
        // (Words in bold are written in ** and shown without them)
        await expect(step).toContainText(line.replaceAll('**', ''));
        await expect(step).toHaveAttribute('role', 'listitem');
        await expect(step.locator('img')).toHaveAttribute('src', `/img/games/gloop/${i + 1}.webp`);
        await expect(step.locator('b')).toHaveText(`${i + 1}`);
    }
    await expect(page.locator('app-guide')).toHaveAttribute('role', 'list');
});

test('a step whose picture is missing still shows its words', async ({ page }) => {
    await openPage(page, '/about');
    await mount(page, '<app-guide><app-guide-step image="/img/none.webp" number="1">Tap it</app-guide-step></app-guide>');
    const step = page.locator('app-guide-step');
    await expect(step.locator('b')).toHaveText('1');
    await step.evaluate(el => el.shadowRoot.querySelector('img').dispatchEvent(new Event('error')));
    await expect(step.locator('img')).toHaveAttribute('hidden', '');
    await expect(step).toContainText('Tap it');
});
