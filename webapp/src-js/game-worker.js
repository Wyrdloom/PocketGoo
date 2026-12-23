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
let dirty = false;
let asked = false;
let last = 0;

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
    if (asked || !playing || !(dirty || moving)) return;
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
        if (dirty) {
            dirty = false;
            stage.draw(focused);
        }
    });
    if (!moving) last = 0;
    wake();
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
        dirty = true;
        return true;
    },
    // Playing is when the board can be seen: after Start, and not paused.
    play({ on }) {
        playing = on;
        last = 0;
        if (!on) stage.let_go();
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
