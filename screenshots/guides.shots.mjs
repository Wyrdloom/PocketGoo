import { mkdirSync, readFileSync, readdirSync, existsSync, rmSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { expect, test, openPage } from '../tests/support/site.mjs';
import config from '../playwright.config.mjs';

// Takes the picture behind each game's Start button (preview.webp), the one its link shows on social media (share.jpg), and those of its How to Play steps (1.webp, 2.webp...),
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
    // Where moves are made. A wait or a key has no place.
    const places = moves => moves.map(move => JSON.parse(stage.mark(JSON.stringify(move)))).filter(mark => mark?.at);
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
    /* What a link to the game shows on social media: the game's own colors, its picture, and its name. */
    const shareCard = async () => {
        const { name } = JSON.parse(data);
        const [w, h] = [1200, 630];
        const paper = new OffscreenCanvas(w, h);
        const pen = paper.getContext('2d');
        const cover = Math.max(w / canvas.width, h / canvas.height) * 1.1;
        pen.filter = 'blur(26px) brightness(0.62) saturate(1.25)';
        pen.drawImage(canvas, (w - canvas.width * cover) / 2, (h - canvas.height * cover) / 2, canvas.width * cover, canvas.height * cover);
        pen.filter = 'none';
        const high = Math.min(550, 520 * canvas.height / canvas.width);
        const across = high * canvas.width / canvas.height;
        const [left, top] = [w - across - 40, (h - high) / 2];
        pen.save();
        pen.shadowColor = 'rgb(0 0 0 / 55%)';
        pen.shadowBlur = 34;
        pen.shadowOffsetY = 10;
        pen.fillStyle = '#ffffff';
        pen.beginPath();
        pen.roundRect(left - 8, top - 8, across + 16, high + 16, 30);
        pen.fill();
        pen.restore();
        pen.save();
        pen.beginPath();
        pen.roundRect(left, top, across, high, 24);
        pen.clip();
        pen.drawImage(canvas, left, top, across, high);
        pen.restore();
        const logo = new Image();
        logo.src = '/Logo.svg';
        await logo.decode();
        pen.drawImage(logo, 50, 60, 150, 150);
        pen.fillStyle = '#ffffff';
        pen.shadowColor = 'rgb(0 0 0 / 60%)';
        pen.shadowBlur = 12;
        const room = left - 90;
        const lines = size => {
            pen.font = `800 ${size}px Nunito`;
            const made = [''];
            for (const word of name.split(' ')) {
                const longer = `${made.at(-1)} ${word}`.trim();
                if (!made.at(-1) || pen.measureText(longer).width <= room) made[made.length - 1] = longer;
                else made.push(word);
            }
            return made;
        };
        let size = 104;
        while (size > 50 && (lines(size).length > 2 || lines(size).some(line => pen.measureText(line).width > room))) size -= 4;
        const made = lines(size);
        for (const [i, line] of made.entries()) pen.fillText(line, 50, 300 + size * 0.5 + i * size * 1.05);
        pen.font = '800 38px Nunito';
        pen.fillText('Play free at pocketgoo.com', 50, 570, room);
        const bytes = new Uint8Array(await (await paper.convertToBlob({ type: 'image/jpeg', quality: 0.86 })).arrayBuffer());
        let text = '';
        for (const byte of bytes) text += String.fromCharCode(byte);
        return btoa(text);
    };
    const pictures = {};
    open();
    for (const action of guide.preview) act(action);
    pictures.preview = await picture([]);
    pictures.share = await shareCard();
    open();
    for (const [i, { fresh, do: before = [], show = [] }] of guide.steps.entries()) {
        if (fresh) open();
        for (const action of before) act(action);
        const marks = places(show);
        pictures[i + 1] = await picture(marks);
        for (const action of show) act(action);
    }
    for (const [name, topic] of Object.entries(guide.topics ?? {})) {
        open(topic);
        for (const action of topic.do ?? []) act(action);
        pictures[name] = await picture(places(topic.show ?? []));
    }
    stage.free();
    return pictures;
}

// On the graphics card where Linux has one. Headless Chromium otherwise draws in software, and a detailed 3D game took it minutes
const card = process.platform === 'linux' && existsSync('/dev/dri/renderD128') && !process.env.GITHUB_ACTIONS
    ? ['--use-angle=vulkan', '--enable-features=Vulkan', '--ignore-gpu-blocklist'] : [];
test.use({ launchOptions: { ...config.use.launchOptions, args: [...config.use.launchOptions.args ?? [], ...card] } });

test.describe.configure({ mode: 'parallel' });

// (A few games to a test, so one slow game or a busy computer never runs all of them out of time)
const AT_ONCE = 6;
const groups = Array.from({ length: Math.ceil(chosen.length / AT_ONCE) }, (_, i) => chosen.slice(i * AT_ONCE, (i + 1) * AT_ONCE));
for (const group of groups) test(`pictures of ${group.join(', ')}`, async ({ page }) => {
    await openPage(page, '/about');
    const words = readFileSync(`${DATA}words.txt`, 'utf8');
    for (const id of group) {
        const read = name => readFileSync(`${DATA}${id}/${name}`, 'utf8');
        const [data, script, guide] = [read('game.json'), read('script.rhai'), JSON.parse(read('guide.json'))];
        const pictures = await test.step(id, () => page.evaluate(takePictures, { data, script, words: JSON.parse(data).words ? words : '', guide, wide: 640 }));
        const folder = `${PICTURES}${id}/`;
        mkdirSync(folder, { recursive: true });
        for (const old of readdirSync(folder)) if (!(old.replace(/\.\w+$/, '') in pictures)) rmSync(folder + old);
        for (const [name, bytes] of Object.entries(pictures)) writeFileSync(`${folder}${name}.${name === 'share' ? 'jpg' : 'webp'}`, Buffer.from(bytes, 'base64'));
        expect(Object.keys(pictures)).toHaveLength(guide.steps.length + 2 + Object.keys(guide.topics ?? {}).length);
    }
});
