import { mkdirSync, readFileSync, readdirSync, existsSync, rmSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { expect, test, openPage } from '../tests/support/site.mjs';

// Takes the picture behind each game's Start button (preview.webp) and those of its How to Play steps (1.webp, 2.webp...),
// and of its `topics`, for the longer guides in webapp/d/guides,
// by playing the moves in the game's guide.json with the real engine. Its moves are listed in engine/src/guide.rs.
// To try only some games: GAMES="gloop flip" npx playwright test --config playwright.screenshots.config.mjs guides
const DATA = fileURLToPath(new URL('../webapp/root_files/game-data/', import.meta.url));
const PICTURES = fileURLToPath(new URL('../webapp/root_files/img/games/', import.meta.url));
const games = readdirSync(DATA).filter(id => existsSync(`${DATA}${id}/guide.json`));
const chosen = process.env.GAMES?.split(' ') ?? games;

if (existsSync(PICTURES)) for (const id of readdirSync(PICTURES)) if (!games.includes(id)) rmSync(`${PICTURES}${id}`, { recursive: true, force: true });

/* Runs in the page: plays a guide, and gives its pictures. */
async function takePictures({ data, script, words, guide, wide }) {
    const { default: init, Stage } = await import('/webapp.js');
    await init();
    if (!globalThis.gameFont) {
        const css = `${webui.cdnRoot}fonts/nunito.min.css`;
        const face = (await (await fetch(css)).text()).split('@font-face').find(text => /U\+0000-/i.test(text) && /font-weight:\s*800/.test(text) && !/italic/.test(text));
        const file = new URL(face.match(/url\(["']?([^"')]+)/)[1], css);
        document.fonts.add(await new FontFace('Nunito', `url(${file}) format('woff2')`, { weight: '800' }).load());
        globalThis.gameFont = true;
    }
    const canvas = new OffscreenCanvas(wide, Math.round(wide * (JSON.parse(data).height || 1)));
    const stage = new Stage(canvas);
    const open = ({ level = 0, seed = 1 } = guide) => {
        stage.open(data, script, level, seed, words, '');
        // Still, so pieces are drawn where they're going and not on the way.
        stage.enter(true);
        stage.draw(false);
    };
    const act = action => {
        try {
            stage.act(JSON.stringify(action));
        } catch (error) {
            throw new Error(`${JSON.stringify(action)}: ${error?.message || error}`);
        }
    };
    const picture = async marks => {
        stage.draw(false);
        const paper = new OffscreenCanvas(canvas.width, canvas.height);
        const pen = paper.getContext('2d');
        pen.drawImage(canvas, 0, 0);
        const size = wide * 0.042;
        const twice = (line, width, ink = '#1463b0') => {
            for (const [color, more] of [['#ffffff', wide * 0.012], [ink, 0]]) {
                pen.strokeStyle = color;
                pen.lineWidth = width + more;
                line();
                pen.stroke();
            }
        };
        const taps = marks.filter(mark => mark.kind === 'tap').length;
        const badges = [];
        pen.lineCap = pen.lineJoin = 'round';
        for (const { kind, at, box } of marks) {
            const points = at.map(([x, y]) => [x * wide, y * wide]);
            const [x, y] = points[0];
            if (kind === 'drag') {
                const [end, before] = [points.at(-1), points.at(-2) ?? points[0]];
                const turn = Math.atan2(end[1] - before[1], end[0] - before[0]);
                twice(() => {
                    pen.beginPath();
                    for (const [i, [px, py]] of points.entries()) { if (i) pen.lineTo(px, py); else pen.moveTo(px, py); }
                    for (const side of [2.5, -2.5]) {
                        pen.moveTo(...end);
                        pen.lineTo(end[0] + Math.cos(turn + side) * size, end[1] + Math.sin(turn + side) * size);
                    }
                }, wide * 0.014);
            }
            // A tap is a line around what's tapped, or a ring where there's nothing to go around. A hold has two.
            const around = more => twice(() => {
                pen.beginPath();
                if (box) {
                    const [left, top, w, h] = box.map(v => v * wide);
                    pen.roundRect(left - more, top - more, w + more * 2, h + more * 2, Math.min(w * 0.18, h * 0.18, wide * 0.02) + more);
                } else pen.arc(x, y, size * (kind === 'drag' ? 0.45 : 0.9) + more, 0, Math.PI * 2);
            }, wide * 0.009, kind === 'area' ? '#c2410c' : undefined);
            around(0);
            if (kind === 'hold') around(wide * 0.026);
            if (kind === 'tap' && taps > 1) badges.push(box ? [(box[0] + box[2]) * wide, box[1] * wide] : [x + size * 0.95, y - size * 0.95]);
        }
        // Several taps are numbered in order, over every outline.
        for (const [i, [bx, by]] of badges.entries()) {
            const [nx, ny] = [Math.min(bx, wide - size * 0.7), Math.max(by, size * 0.7)];
            pen.beginPath();
            pen.arc(nx, ny, size * 0.62, 0, Math.PI * 2);
            pen.fillStyle = '#1463b0';
            pen.fill();
            pen.strokeStyle = '#ffffff';
            pen.lineWidth = wide * 0.005;
            pen.stroke();
            pen.fillStyle = '#ffffff';
            pen.font = `800 ${size * 0.95}px Nunito`;
            pen.textAlign = 'center';
            pen.textBaseline = 'middle';
            pen.fillText(`${i + 1}`, nx, ny + size * 0.05);
        }
        const bytes = new Uint8Array(await (await paper.convertToBlob({ type: 'image/webp', quality: 0.82 })).arrayBuffer());
        let text = '';
        for (const byte of bytes) text += String.fromCharCode(byte);
        return btoa(text);
    };
    const pictures = {};
    open();
    for (const action of guide.preview) act(action);
    pictures.preview = await picture([]);
    open();
    for (const [i, { fresh, do: before = [], show = [] }] of guide.steps.entries()) {
        if (fresh) open();
        for (const action of before) act(action);
        const marks = show.map(action => JSON.parse(stage.mark(JSON.stringify(action)))).filter(mark => mark);
        pictures[i + 1] = await picture(marks);
        for (const action of show) act(action);
    }
    for (const [name, topic] of Object.entries(guide.topics ?? {})) {
        open(topic);
        for (const action of topic.do ?? []) act(action);
        pictures[name] = await picture((topic.show ?? []).map(action => JSON.parse(stage.mark(JSON.stringify(action)))));
    }
    stage.free();
    return pictures;
}

test.describe.configure({ mode: 'parallel' });

const AT_ONCE = 4;
for (let part = 0; part < AT_ONCE; part++) test(`pictures of games, part ${part + 1} of ${AT_ONCE}`, async ({ page }) => {
    await openPage(page, '/about');
    const words = readFileSync(`${DATA}words.txt`, 'utf8');
    for (const id of chosen.filter((_, i) => i % AT_ONCE === part)) {
        const read = name => readFileSync(`${DATA}${id}/${name}`, 'utf8');
        const [data, script, guide] = [read('game.json'), read('script.rhai'), JSON.parse(read('guide.json'))];
        const pictures = await test.step(id, () => page.evaluate(takePictures, { data, script, words: JSON.parse(data).words ? words : '', guide, wide: 640 }));
        const folder = `${PICTURES}${id}/`;
        mkdirSync(folder, { recursive: true });
        for (const old of readdirSync(folder)) if (!(old.replace('.webp', '') in pictures)) rmSync(folder + old);
        for (const [name, bytes] of Object.entries(pictures)) writeFileSync(`${folder}${name}.webp`, Buffer.from(bytes, 'base64'));
        expect(Object.keys(pictures)).toHaveLength(guide.steps.length + 1 + Object.keys(guide.topics ?? {}).length);
    }
});
