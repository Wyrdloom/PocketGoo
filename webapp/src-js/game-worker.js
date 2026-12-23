// Runs one game for app-game: its rules, its script, and its drawing are all Rust (webapp/src/stage.rs), away from the
// page, so a slow game never holds the page up. This only passes messages and asks for frames.
import wasmInit, { Stage } from '/webapp.js';

const ready = wasmInit();
let stage = null;
// Why there's no stage, when it couldn't be made, so nothing after it hides the real reason.
let broken = null;
let playing = false;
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
// The wait until a goo does something by itself, such as blink. Nothing is drawn while it waits.
let resting = 0;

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
        rest();
    }
    wake();
}

function rest() {
    clearTimeout(resting);
    const wait = playing && stage ? attempt(() => stage.rest()) : -1;
    if (!(wait >= 0)) return;
    resting = setTimeout(() => {
        if (!playing || moving || animating) return;
        attempt(() => stage.stir());
        animating = true;
        show();
    }, wait * 1000);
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
    open({ data, script, level, seed, words, saved, style }) {
        playing = false;
        const status = stage.open(data, script, level, seed, words || '', saved || '');
        if (style) stage.set_style(style);
        tell(status);
        stage.prepare();
        dirty = true;
        unseen = true;
        return true;
    },
    // Playing is when the board can be seen: after Start, and not paused.
    play({ on, calm }) {
        playing = on;
        last = 0;
        clearTimeout(resting);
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
    style({ name }) {
        stage.set_style(name);
        show();
    },
    focus({ on }) {
        focused = on;
        if (!on) stage.let_go();
        show();
    },
    pointer({ phase, x, y }) {
        if (!playing) return;
        focused = false;
        if (stage.pointer(phase, x, y)) show();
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
