// Runs one game for app-game: its rules, its script, and its drawing are all Rust (webapp/src/stage.rs), away from the
// page, so a slow game never holds the page up. This only passes messages and asks for frames.
import wasmInit, { Stage } from '/webapp.js';

const ready = wasmInit();
let stage = null;
// Why there's no stage, when it couldn't be made, so nothing after it hides the real reason.
let broken = null;
let playing = false;
// Always in full detail, for taking pictures of a game.
let fine = false;
let focused = false;
let moving = false;
// Something is moving only for show, such as a piece gliding to its new place.
let animating = false;
// The board has been opened and not seen yet.
let unseen = false;
let dirty = false;
// The last drawing has to be drawn once more: WebKit (Safari and Task Proxy) shows a worker's canvas one drawing behind,
// so a game that had stopped moving looked as if the last press did nothing until the next one.
let again = false;
let asked = false;
let last = 0;
// The wait until what never stops, such as wind, water, and a goo's breath, is drawn again. It's drawn less often than what
// the player does, and less often still on a device that's slow to draw, to go easy on its battery.
let living = 0;
const LIFE = 1000 / 30;
let lived = 0;
let slow = 0;

// How long frames take while something moves. When they take too long, grass is drawn in fewer layers. If that didn't help,
// it wasn't the grass (a phone saving its battery shows 30 frames a second whatever is drawn), so it's put back for good.
const PACE = { frames: 40, slow: 1 / 42, better: 0.88 };
let paced = 0;
let spent = 0;
let before = 0;
let settled = false;

function pace(seconds) {
    // (A long wait is a pause, not a slow frame)
    if (settled || seconds > 0.25) return;
    spent += seconds;
    if (++paced < PACE.frames) return;
    const each = spent / paced;
    paced = spent = 0;
    if (before && each > before * PACE.better) {
        stage.ease(true);
        settled = true;
        return;
    }
    before = 0;
    if (each > PACE.slow) {
        if (stage.ease(false)) before = each;
        else settled = true;
    }
}

const nextFrame = self.requestAnimationFrame ? call => self.requestAnimationFrame(call) : call => setTimeout(() => call(performance.now()), 16);

function tell(status) {
    const now = JSON.parse(status);
    moving = now.moving;
    postMessage({ status: now });
}

function show() {
    dirty = true;
    wake();
}

function wake() {
    if (asked || !playing || !(dirty || again || moving || animating)) return;
    asked = true;
    nextFrame(frame);
}

function frame(now) {
    asked = false;
    if (!playing || !stage) return;
    attempt(() => {
        const seconds = last ? (now - last) / 1000 : 0.016;
        if (last && !fine) pace(seconds);
        last = now;
        if (moving && stage.frame(seconds)) {
            dirty = true;
            tell(stage.status());
        }
        if (animating) {
            stage.animate(seconds);
            dirty = true;
        }
        if (dirty || again) {
            again = dirty;
            dirty = false;
            stage.draw(focused);
            // (Drawing is what sets pieces gliding)
            animating = stage.is_animating();
        }
    });
    if (!moving && !animating && !again) {
        last = 0;
        live();
    }
    wake();
}

function live() {
    clearTimeout(living);
    if (!playing || !stage || !attempt(() => stage.lives())) return;
    living = setTimeout(() => nextFrame(now => {
        if (!playing || moving || animating || asked) return;
        const began = performance.now();
        attempt(() => {
            stage.live(lived ? Math.min((now - lived) / 1000, 0.1) : LIFE / 1000, focused);
            // (A goo that starts to hop is drawn as often as anything else)
            animating = stage.is_animating();
        });
        lived = now;
        slow = Math.max(performance.now() - began, slow * 0.8);
        if (animating) {
            lived = 0;
            wake();
        } else {
            live();
        }
    }), Math.max(LIFE - 8, slow * 3));
}

function attempt(action) {
    try {
        return action();
    } catch (error) {
        playing = false;
        postMessage({ error: `${error?.message || error}` });
    }
}

const actions = {
    // The site's own round letters. Until they come, or if they never do, games use the device's.
    async font({ css }) {
        if (!self.FontFace || !self.fonts) return;
        try {
            const faces = (await (await fetch(css)).text()).split('@font-face');
            const face = faces.find(text => /U\+0000-/i.test(text) && /font-weight:\s*800/.test(text) && !/italic/.test(text));
            const file = new URL(face.match(/url\(["']?([^"')]+)/)[1], css);
            self.fonts.add(await new FontFace('Nunito', `url(${file}) format('woff2')`, { weight: '800' }).load());
        } catch { return; }
        if (!stage) return;
        stage.forget_letters();
        show();
    },
    canvas({ canvas }) {
        settled = false;
        try {
            stage = new Stage(canvas);
        } catch (error) {
            broken = error;
            throw error;
        }
        canvas.addEventListener('contextlost', ev => ev.preventDefault());
        canvas.addEventListener('webglcontextlost', ev => ev.preventDefault());
        canvas.addEventListener('webglcontextrestored', () => attempt(() => { stage.restore_graphics(); show(); }));
    },
    open({ data, script, level, seed, words, saved }) {
        playing = false;
        const status = stage.open(data, script, level, seed, words || '', saved || '');
        tell(status);
        stage.prepare();
        dirty = true;
        unseen = true;
        return true;
    },
    // Playing is when the board can be seen: after Start, and not paused.
    play({ on, calm, fine: full }) {
        fine = !!full;
        playing = on;
        last = 0;
        clearTimeout(living);
        lived = 0;
        if (!on) stage.let_go();
        else if (unseen) {
            unseen = false;
            stage.enter(!!calm);
            animating = true;
        }
        show();
    },
    size({ width, height }) {
        stage.resize(width, height);
        show();
    },
    focus({ on }) {
        focused = on;
        // (Not of a finger or the mouse: the press that gives the board its focus comes before this does)
        if (!on) stage.let_go_keys();
        show();
    },
    pointer({ finger, phase, x, y }) {
        if (!playing) return;
        focused = false;
        if (stage.pointer(finger || 0, phase, x, y)) show();
        tell(stage.status());
    },
    key({ key }) {
        if (!playing || !stage.key(key)) return;
        focused = true;
        show();
        tell(stage.status());
        postMessage({ say: stage.describe() });
    },
    keyUp({ key }) { stage.key_up(key); },
    undo() {
        stage.undo();
        show();
        tell(stage.status());
    },
    reset() {
        stage.reset();
        show();
        tell(stage.status());
    },
    save() { return stage.save(); },
    puzzle() { return stage.puzzle(); },
};

self.onmessage = async ({ data }) => {
    const { id, act } = data;
    try {
        await ready;
        if (broken) throw broken;
        const answer = actions[act](data);
        if (id) postMessage({ id, answer });
    } catch (error) {
        const text = `${error?.message || error}`;
        postMessage(id ? { id, failed: text } : { error: text });
    }
};
