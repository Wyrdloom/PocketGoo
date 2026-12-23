// Puts a game downloaded from Fabric Creator Web into the site: `node tools/import-game.mjs <file> <id>`. The id is the
// game's folder and address, such as `slime-snake`. Then it writes the pages and menu, as `npm run games` does.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { CATEGORIES, files } from './games.mjs';

export function readDownload(text) {
    const { kind, data, script } = JSON.parse(text);
    if (kind !== 'fabric-engine-web-game' || !data || typeof script !== 'string') throw new Error('That file isn\'t a game downloaded from Fabric Creator Web');
    if (!data.name || !data.description || !data.how?.length) throw new Error('The game needs a name, a description, and how to play it. Set them on the Creator\'s Game tab');
    if (!CATEGORIES.some(({ name }) => name === data.category)) throw new Error('The game needs a category. Set it on the Creator\'s Game tab');
    return { data, script };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
    const [file, id] = process.argv.slice(2);
    if (!file || !/^[a-z0-9]+(-[a-z0-9]+)*$/.test(id || '')) throw new Error('Give the downloaded file, then the id in lowercase letters, numbers, and dashes');
    const { data, script } = readDownload(readFileSync(file, 'utf8'));
    const root = new URL('../webapp/', import.meta.url);
    const folder = new URL(`root_files/game-data/${id}/`, root);
    const old = existsSync(folder);
    mkdirSync(folder, { recursive: true });
    writeFileSync(new URL('game.json', folder), `${JSON.stringify(data, null, 4)}\n`);
    writeFileSync(new URL('script.rhai', folder), script);
    for (const [path, text] of Object.entries(files())) writeFileSync(new URL(path, root), text);
    console.log(`${old ? 'Changed' : 'Added'} ${data.name} at /games/${id}`);
}
