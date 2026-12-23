// Writes what the site shows about each game from its own data, so a new game needs no page written by hand:
// its page in webapp/d/games/, the menu, the home page's cards, and the list Fabric Creator Web opens games from.
// Run it after adding or changing a game.json: `npm run games`, then PowerShell/BuildSiteMap.ps1.
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('../webapp/', import.meta.url));
const DATA = join(ROOT, 'root_files/game-data');
const PAGES = join(ROOT, 'd/games');

/** In the order the menu shows them, with their icons and colors. */
export const CATEGORIES = [
    { name: 'Puzzle', icon: 'puzzle-piece', theme: 'primary' },
    { name: 'Word', icon: 'letter-case', theme: 'info' },
    { name: 'Arcade', icon: 'joystick', theme: 'warning' },
    { name: 'Cards', icon: 'cards', theme: 'danger' },
    { name: 'Strategy', icon: 'chess-pawn', theme: 'secondary' },
    { name: 'Memory', icon: 'lightbulb', theme: 'success' },
    { name: 'Trivia', icon: 'messages-question', theme: 'tertiary' },
    { name: 'Relax', icon: 'leaf', theme: 'success' },
];

/* `Card Games`, for the Cards category. */
const groupName = category => `${category.replace(/^Cards$/, 'Card')} Games`;

export function readGames() {
    const place = name => CATEGORIES.findIndex(category => category.name === name);
    const games = readdirSync(DATA, { withFileTypes: true })
        .filter(entry => entry.isDirectory() && existsSync(join(DATA, entry.name, 'game.json')))
        .map(entry => ({ id: entry.name, ...JSON.parse(readFileSync(join(DATA, entry.name, 'game.json'), 'utf8')) }));
    for (const game of games) {
        if (place(game.category) < 0) throw new Error(`${game.id} has the category ${game.category}, which there isn't`);
        if (!game.description || !game.how?.length) throw new Error(`${game.id} needs a description and how to play it`);
    }
    return games.sort((a, b) => place(a.category) - place(b.category) || (a.order ?? 50) - (b.order ?? 50) || a.name.localeCompare(b.name));
}

/** The page's description, from 50 to 160 characters long as every page's is. */
function summary(game) {
    const long = `Play ${game.name} free in your browser. ${game.description}`;
    return (long.length <= 160 ? long : `Play ${game.name} free. ${game.description}`).replaceAll('"', '&quot;');
}

export function gamePage(game) {
    const how = game.how.map(line => `- ${line}`);
    if (game.keys) how.push(`- On a keyboard: ${game.keys[0].toLowerCase()}${game.keys.slice(1)}`);
    const kind = ['Puzzle', 'Word'].includes(game.category) ? 'puzzle' : 'game';
    const daily = game.daily === false
        ? `Press **New Game** whenever you'd like a fresh start.`
        : `Everyone gets the same daily ${kind}, and a new one starts at midnight. Press **New ${kind[0].toUpperCase()}${kind.slice(1)}** for as many extra ones as you like.`;
    const credit = game.credit ? `\n${game.credit}\n` : '';
    return `<webui-data data-page-title="${game.name}" data-page-subtitle="" data-page-description="${summary(game)}"></webui-data>

<app-game src="/game-data/${game.id}"></app-game>
${game.leaderboard ? `<app-leaderboard game="${game.id}"></app-leaderboard>\n` : ''}
${game.description}

*${game.category.replace(/s$/, '')} game${game.keywords ? `: ${game.keywords}` : ''}*

## How to Play

${how.join('\n')}

${daily}
${credit}
Want to change how it looks or plays? [Open ${game.name} in Fabric Creator Web](/create?game=${game.id}) and make it your own.
`;
}

export function menu(games, now) {
    const kept = now.filter(item => !item.name.endsWith(' Games'));
    const groups = CATEGORIES.map(({ name, icon, theme }) => ({
        name: groupName(name),
        icon: `circle_${icon}|theme:${theme}|backing|inverted`,
        children: games.filter(game => game.category === name).map(game => ({ name: game.name, icon: game.icon || icon, url: `/games/${game.id}` })),
    })).filter(group => group.children.length);
    return [...kept.slice(0, 1), ...groups, ...kept.slice(1)];
}

const [START, END] = ['<!-- games: written by tools/games.mjs -->', '<!-- /games -->'];

export function homePage(games, now) {
    const [before, rest] = now.split(START);
    const after = rest?.split(END)[1];
    if (after === undefined) throw new Error('root.md needs the comments that mark where the games go');
    const parts = CATEGORIES.map(({ name, icon, theme }) => {
        const cards = games.filter(game => game.category === name).map(game =>
            `<webui-card name="${game.name}" avatar="${game.icon || icon}" link="/games/${game.id}" theme="${theme}">\n\n${game.description}\n\n</webui-card>`);
        return cards.length ? `## ${groupName(name)}\n\n<webui-cards card-width="300">\n${cards.join('\n')}\n</webui-cards>\n` : '';
    }).filter(part => part);
    return `${before}${START}\n\n${parts.join('\n')}\n${END}${after}`;
}

export const gameList = games => games.map(({ id, name, category, description, icon }) => ({ id, name, category, description, icon }));

/** Every file this writes, as { path: text }. */
export function files() {
    const games = readGames();
    const read = path => readFileSync(join(ROOT, path), 'utf8');
    const json = value => `${JSON.stringify(value, null, 4)}\n`;
    return {
        ...Object.fromEntries(games.map(game => [`d/games/${game.id}.md`, gamePage(game)])),
        'root_files/nav.json': json(menu(games, JSON.parse(read('root_files/nav.json')))),
        'root_files/game-data/games.json': json(gameList(games)),
        'd/root.md': homePage(games, read('d/root.md')),
    };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
    const all = files();
    mkdirSync(PAGES, { recursive: true });
    for (const file of readdirSync(PAGES)) if (!all[`d/games/${file}`]) rmSync(join(PAGES, file));
    for (const [path, text] of Object.entries(all)) writeFileSync(join(ROOT, path), text);
    console.log(`Wrote the pages of ${Object.keys(all).length - 3} games.`);
}
