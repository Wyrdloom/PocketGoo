import { readFileSync } from 'node:fs';
import { expect, test } from 'vitest';
import { files, menu, readGames } from '../../tools/games.mjs';
import { readDownload } from '../../tools/import-game.mjs';

// Every game's page, the menu, and the home page's list are written from the games' own data by tools/games.mjs.
// (Lines are compared, since a checkout can change how they end)
const lines = text => text.replaceAll('\r\n', '\n');

test('the pages, menu, and lists of games match the games\' data', () => {
    const old = Object.entries(files()).filter(([path, text]) => {
        try {
            return lines(readFileSync(new URL(`../../webapp/${path}`, import.meta.url), 'utf8')) !== lines(text);
        } catch {
            return true;
        }
    }).map(([path]) => path);
    expect(old, 'Run `npm run games` to write these again').toEqual([]);
});

test('the menu lists the games of each folder by name, after its page of them all', () => {
    const game = (id, name, order) => ({ id, name, order, category: 'Word' });
    const folder = menu([game('b', 'Beta', 1), game('c', 'Can', 2), game('a', 'alpha', 3)], [{ name: 'Home' }, { name: 'Game Guides' }]).find(item => item.name === 'Word Games');
    expect(folder.children.map(item => item.name)).toEqual(['All Word Games', 'alpha', 'Beta', 'Can']);
});

test('every game has a name of its own', () => {
    const names = readGames().map(game => game.name);
    expect(new Set(names).size).toBe(names.length);
});

test('a game downloaded from the Creator is checked before it joins the site', () => {
    const data = { name: 'Mine', description: 'A game.', how: ['Play it.'], category: 'Arcade' };
    const file = more => JSON.stringify({ kind: 'fabric-engine-web-game', data, script: 'fn draw() { }', ...more });
    expect(readDownload(file())).toEqual({ data, script: 'fn draw() { }' });
    expect(() => readDownload(file({ kind: 'other' }))).toThrow('isn\'t a game');
    expect(() => readDownload(file({ data: { ...data, how: [] } }))).toThrow('how to play');
    expect(() => readDownload(file({ data: { ...data, category: 'Odd' } }))).toThrow('category');
});
