// Writes what the site shows about each game from its own data, so a new game needs no page written by hand:
// its page in webapp/d/games/, the menu, the tiles on the home page and the lists of games, and the list Fabric Creator
// Web opens games from. It also puts the Creator's help together as a page of its own.
// Run it after adding or changing a game.json: `npm run games`, then PowerShell/BuildSiteMap.ps1.
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('../webapp/', import.meta.url));
const DATA = join(ROOT, 'root_files/game-data');
const PAGES = join(ROOT, 'd/games');

/** In the order the menu shows them, with their icons and colors. */
export const CATEGORIES = [
    { name: 'Puzzle', page: 'puzzle-games', icon: 'puzzle-piece', theme: 'primary' },
    { name: 'Word', page: 'word-games', icon: 'letter-case', theme: 'info' },
    { name: 'Arcade', page: 'arcade-games', icon: 'joystick', theme: 'warning' },
    { name: 'Cards', page: 'card-games', icon: 'cards', theme: 'danger' },
    { name: 'Strategy', page: 'strategy-games', icon: 'chess-pawn', theme: 'secondary' },
    { name: 'Memory', page: 'memory-games', icon: 'lightbulb', theme: 'success' },
    { name: 'Trivia', page: 'trivia-games', icon: 'messages-question', theme: 'tertiary' },
    { name: 'Relax', page: 'relaxing-games', icon: 'leaf', theme: 'success' },
];

const some = (...ids) => game => ids.includes(game.id);
const REASONING = ['pattern-grid', 'what-comes-next', 'turned-around', 'block-count', 'fold-and-punch'];

/** Pages about one sort of game, whatever its category, for people who look for just that. Its games link back to it. */
const SORTS = {
    'iq-test-games': ['reasoning', some(...REASONING), 'IQ-style puzzles'],
    'logic-puzzles': ['logic', some('sudoku', 'pocket-sudoku', 'picture-grid', 'loners', 'goo-mines', 'puddles', 'slime-trail', 'pipe-goo', 'sinking-stones', 'gloop', 'goo-traffic', 'codebreaker'), 'logic puzzles'],
    'brain-games': ['brain', some('pairs', 'echo', 'odd-one-out', 'quick-tap', 'unscramble', 'codebreaker', ...REASONING), 'brain games'],
    'number-games': ['numbers', some('gloop', 'sudoku', 'pocket-sudoku', 'what-comes-next', 'block-count', 'quick-tap', 'goo-mines', 'picture-grid', 'pyramid', 'goo-multiplier', 'goo-knight'), 'number games'],
    '3d-games': ['3d', game => /\b3d\b/i.test(game.keywords || '') && !REASONING.includes(game.id), '3D games'],
};

/** Pages that list some of the games, between their own words. Every category has one too. */
const LISTS = {
    'daily-puzzles': ['daily', game => game.daily !== false],
    'two-player-games': ['two-player', game => (game.levels || []).some(level => level.name === 'Two players')],
    ...Object.fromEntries(CATEGORIES.map(({ name, page }) => [page, [name, game => game.category === name]])),
    ...SORTS,
};

/** Longer guides, by the games they're about. */
const GUIDES = {
    '/guides/sudoku': ['How to solve Sudoku', ['sudoku', 'pocket-sudoku']],
    '/guides/picture-grid': ['How to solve nonograms', ['picture-grid']],
    '/guides/goo-mines': ['How to clear a minefield without guessing', ['goo-mines']],
    '/guides/solitaire': ['Which solitaire should you play?', ['klondike', 'freecell', 'pyramid']],
};

/** The parts of the Creator's help, which its Help bubble shows as tabs. */
const HELP = { start: 'Finding Your Way', 'first-game': 'Your First Game', script: 'How a Script Works', help: 'Fixing Problems' };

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

const lower = text => `${text[0].toLowerCase()}${text.slice(1)}`;

export function gamePage(game) {
    // A picture for each line, which screenshots/guides.shots.mjs takes by playing the moves in the game's guide.json.
    const steps = game.how.map((line, i) => `<app-guide-step number="${i + 1}" image="/img/games/${game.id}/${i + 1}.webp" ratio="${Number((1 / (game.height || 1)).toFixed(3))}">\n\n${line}\n\n</app-guide-step>`);
    const keys = game.keys ? `\nOn a keyboard: ${lower(game.keys)}\n` : '';
    const pad = `\nWith a controller, on a phone or a computer: ${lower(game.pad_how || 'Move with the stick or D-pad and press A to choose.')} Start pauses${game.undo === false ? '' : ', and LB takes back a step'}.\n`;
    const kind = ['Puzzle', 'Word'].includes(game.category) ? 'puzzle' : 'game';
    const daily = game.daily === false
        ? `Press **New Game** whenever you'd like a fresh start.`
        : `Everyone gets the same daily ${kind}, and a new one starts at midnight. Press **New ${kind[0].toUpperCase()}${kind.slice(1)}** for as many extra ones as you like.`;
    const tips = game.tips?.length ? `\n## Tips\n\n${game.tips.map(tip => `- ${tip}`).join('\n')}\n` : '';
    const guide = Object.entries(GUIDES).find(([, [, ids]]) => ids.includes(game.id));
    const more = guide ? `\nRead more: [${guide[1][0]}](${guide[0]})\n` : '';
    const { page } = CATEGORIES.find(({ name }) => name === game.category);
    const sorts = Object.entries(SORTS).filter(([, [, wanted]]) => wanted(game)).map(([page, [, , name]]) => `[${name}](/${page}), `).join('');
    const credit = game.credit ? `\n${game.credit}\n` : '';
    return `<webui-data data-page-title="${game.name}" data-page-subtitle="" data-page-description="${summary(game)}" data-page-image="/img/games/${game.id}/share.jpg" data-page-image-alt="${game.name}, a game on Pocket Goo"></webui-data>

<app-game src="/game-data/${game.id}"></app-game>
${game.leaderboard ? `<app-leaderboard game="${game.id}"></app-leaderboard>\n` : ''}
${game.description}

*${game.category.replace(/s$/, '')} game${game.keywords ? `: ${game.keywords}` : ''}*

## How to Play

<app-guide>
${steps.join('\n')}
</app-guide>
${keys}${pad}
${daily}
${tips}${more}${credit}
Want to change how it looks or plays? [Open ${game.name} in Fabric Creator Web](/create?game=${game.id}) and make it your own.

More to play: ${sorts}[${groupName(game.category).toLowerCase()}](/${page}), [daily puzzles](/daily-puzzles), or [every game](/).
`;
}

export function menu(games, now) {
    const names = CATEGORIES.map(({ name }) => groupName(name));
    const kept = now.filter(item => !names.includes(item.name));
    // (The groups go before the first item that isn't about playing)
    const at = Math.max(kept.findIndex(item => item.name === 'Game Guides'), 1);
    const groups = CATEGORIES.map(({ name, page, icon, theme }) => ({
        name: groupName(name),
        icon: `circle_${icon}|theme:${theme}|backing|inverted`,
        children: [{ name: `All ${groupName(name)}`, icon: 'grid', url: `/${page}` },
            ...games.filter(game => game.category === name).map(game => ({ name: game.name, icon: game.icon || icon, url: `/games/${game.id}` }))],
    }));
    return [...kept.slice(0, at), ...groups, ...kept.slice(at)];
}

const tile = game => {
    const { icon, theme } = CATEGORIES.find(({ name }) => name === game.category);
    return `<app-game-tile icon="${game.icon || icon}" image="/img/games/${game.id}/preview.webp" theme="${theme}">\n<a slot="name" href="/games/${game.id}">${game.name}</a>\n\n${game.description}\n\n</app-game-tile>`;
};
const cards = games => `<app-games>\n${games.map(tile).join('\n')}\n</app-games>\n`;

const [START, END] = ['<!-- games: written by tools/games.mjs -->', '<!-- /games -->'];

export function homePage(games, now) {
    const [before, rest] = now.split(START);
    const after = rest?.split(END)[1];
    if (after === undefined) throw new Error('root.md needs the comments that mark where the games go');
    const parts = CATEGORIES.map(({ name, page }) => {
        const list = games.filter(game => game.category === name);
        return list.length ? `## [${groupName(name)}](/${page})\n\n${cards(list)}` : '';
    }).filter(part => part);
    return `${before}${START}\n\n${parts.join('\n')}\n${END}${after}`;
}

/** A page's words with its games put in where its comment says. */
export function listPage(games, page, now) {
    const [name, wanted] = LISTS[page];
    const start = `<!-- games: ${name} -->`;
    const [before, rest] = now.split(start);
    const after = rest?.split(END)[1];
    if (after === undefined) throw new Error(`${page}.md needs the comments that mark where the games go`);
    return `${before}${start}\n\n${cards(games.filter(wanted))}\n${END}${after}`;
}

/* The Creator's help, on one page that search engines and people who aren't signed in can read. */
export const creatorGuide = read => `<webui-data data-page-title="Creator Guide" data-page-subtitle="" data-page-description="How to make a game in your browser with Fabric Creator Web: finding your way around, a first game step by step, scripts, and fixing problems."></webui-data>

This guide is for [Fabric Creator Web](/create), the game editor on Pocket Goo. The same help opens from the **Help** bubble while you work there.

${Object.entries(HELP).map(([file, heading]) => `## ${heading}\n\n${read(`d/content/creator/${file}.md`)}`).join('\n')}`;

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
        ...Object.fromEntries(Object.keys(LISTS).map(page => [`d/${page}.md`, listPage(games, page, read(`d/${page}.md`))])),
        'd/creator-guide.md': creatorGuide(read),
        'd/root.md': homePage(games, read('d/root.md')),
    };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
    const all = files();
    mkdirSync(PAGES, { recursive: true });
    for (const file of readdirSync(PAGES)) if (!all[`d/games/${file}`]) rmSync(join(PAGES, file));
    for (const [path, text] of Object.entries(all)) writeFileSync(join(ROOT, path), text);
    console.log(`Wrote the pages of ${readGames().length} games.`);
}
