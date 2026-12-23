"use strict"
{
    // The engine is one WebAssembly file, loaded once however many games a page has.
    let engine;
    const loadEngine = () => engine ??= import('/webapp.js').then(async module => {
        await module.default();
        return module;
    }).catch(error => {
        engine = undefined;
        throw error;
    });
    // main.js sets webui.worker before the page's load event.
    const workerReady = () => webui.worker ? Promise.resolve() : new Promise(resolve => addEventListener('load', resolve, { once: true }));
    const fetchText = async url => {
        const response = await fetch(url);
        if (!response.ok) throw new Error(`${url} answered ${response.status}`);
        return response.text();
    };
    const todaysSeed = () => {
        const day = new Date();
        return day.getFullYear() * 10000 + (day.getMonth() + 1) * 100 + day.getDate();
    };

    const timeText = ms => {
        const seconds = Math.floor(ms / 1000);
        const two = number => `${number}`.padStart(2, '0');
        const [h, m] = [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60];
        return h ? `${h}:${two(m)}:${two(seconds % 60)}` : `${m}:${two(seconds % 60)}`;
    };

    /* Plays a game made for Fabric Engine Web. `src` is the folder with its game.json and script.rhai. */
    webui.define("app-game", {
        attr: ['src'],
        constructor() {
            const t = this;
            const find = selector => t.template.querySelector(selector);
            t._canvas = find('canvas');
            t._status = find('[role="status"]');
            t._undo = find('[name="undo"]');
            t._reset = find('[name="reset"]');
            t._new = find('[name="new"]');
            t._today = find('[name="today"]');
            t._start = find('[name="start"]');
            t._pause = find('[name="pause"]');
            t._which = find('.which span');
            t._timer = find('[role="timer"]');
            t._onVisibility = () => t.runTimer();
            // Time played is only counted while the board can be seen: `_played` up to `_since`, when it's running.
            t._played = 0;
            t._style = find('select');
            t._load = 0;
        },
        attrChanged(property) {
            const t = this;
            if (property === 'src' && t._connected) t.open(todaysSeed());
        },
        connected() {
            const t = this;
            t._connected = true;
            const canvas = t._canvas;
            t._start.addEventListener('click', () => t.begin());
            t._pause.addEventListener('click', () => t.pause());
            t._undo.addEventListener('click', () => t.act(view => view.undo()));
            t._reset.addEventListener('click', () => t.act(view => view.reset()));
            t._new.addEventListener('click', () => t.open(Math.floor(Math.random() * 2 ** 48)));
            t._today.addEventListener('click', () => t.open(todaysSeed()));
            t._style.addEventListener('change', () => t.act(view => view.set_style(t._style.value)));
            canvas.addEventListener('pointerdown', ev => {
                if (!ev.isPrimary || ev.button !== 0) return;
                canvas.setPointerCapture(ev.pointerId);
                t._keys = false;
                t.point('down', ev);
            });
            canvas.addEventListener('pointermove', ev => {
                if (ev.isPrimary && ev.buttons) t.point('move', ev);
            });
            canvas.addEventListener('pointerup', ev => { if (ev.isPrimary) t.point('up', ev); });
            canvas.addEventListener('pointercancel', ev => { if (ev.isPrimary) t.point('cancel', ev); });
            canvas.addEventListener('keydown', ev => {
                if (ev.altKey) return;
                if (ev.ctrlKey || ev.metaKey) {
                    if (ev.key.toLowerCase() !== 'z' || ev.shiftKey) return;
                    ev.preventDefault();
                    t.act(view => view.undo());
                    return;
                }
                t.act(view => {
                    if (!view.key(ev.key)) return;
                    ev.preventDefault();
                    t._keys = true;
                    t._say = view.describe();
                });
            });
            canvas.addEventListener('focus', () => { t._keys = canvas.matches(':focus-visible'); t.draw(); });
            canvas.addEventListener('blur', () => { t._keys = false; t.draw(); });
            canvas.addEventListener('webglcontextlost', ev => { ev.preventDefault(); t._lost = true; });
            canvas.addEventListener('webglcontextrestored', () => {
                t._lost = false;
                t.act(view => view.restore(canvas));
            });
            document.addEventListener('visibilitychange', t._onVisibility);
            t._sizes = new ResizeObserver(() => t.draw());
            t._sizes.observe(canvas);
            t.open(todaysSeed());
        },
        disconnected() {
            const t = this;
            t._sizes?.disconnect();
            document.removeEventListener('visibilitychange', t._onVisibility);
            t.runTimer();
        },
        reconnected() {
            const t = this;
            t._sizes?.observe(t._canvas);
            document.addEventListener('visibilitychange', t._onVisibility);
            t.runTimer();
        },
        /* Gets a puzzle ready behind its Start button. Nothing of it shows, and no time counts, until Start is pressed. */
        async open(seed) {
            const t = this;
            const src = t.getAttribute('src');
            if (!src) return;
            const load = ++t._load;
            t._ready = false;
            t.runTimer();
            t._paused = false;
            t.removeAttribute('started');
            t.removeAttribute('finished');
            t._start.disabled = true;
            t.setAttribute('aria-busy', 'true');
            t.say('Making a puzzle...');
            try {
                const [module, data, script] = await Promise.all([loadEngine(), fetchText(`${src}/game.json`), fetchText(`${src}/script.rhai`), workerReady()]);
                const game = JSON.parse(data);
                const puzzle = await webui.worker.make_puzzle(game.maker, game.grid.size, seed);
                if (load !== t._load) return;
                const view = new module.GameView(t._canvas, data, script, puzzle);
                t._view?.free();
                t._view = view;
                t._solved = t._finish = game.solved || 'Solved!';
                const daily = seed === todaysSeed();
                t._which.innerText = daily
                    ? `Daily puzzle for ${new Date().toLocaleDateString(undefined, { month: 'long', day: 'numeric' })}`
                    : 'Extra puzzle';
                t._today.hidden = daily;
                // The daily puzzle keeps its time across visits, so opening the page again is no fresh start.
                t._saveAs = daily ? `session-daily-${src.split('/').pop()}` : '';
                const saved = daily ? webui.getData(t._saveAs) : null;
                const kept = saved?.seed === seed ? saved : null;
                t._seed = seed;
                t._played = kept?.played || 0;
                t._solvedBefore = !!kept?.solved;
                t._start.innerText = t._solvedBefore ? 'Play Again' : t._played ? 'Continue' : 'Start';
                t._start.disabled = false;
                t._canvas.setAttribute('aria-label', `${game.name} board. Arrow keys move, Enter or Space marks a cell.`);
                if (t._styled) view.set_style(t._style.value);
                else t._style.value = game.style;
                t._styled = true;
                t.removeAttribute('aria-busy');
                t.act(() => { });
                if (t._solvedBefore) t.say(`You solved this one in ${timeText(t._played)}. It won't be timed again.`);
                t.showTime();
            } catch (error) {
                if (load !== t._load) return;
                t.removeAttribute('aria-busy');
                t.fail(error);
            }
        },
        point(phase, ev) {
            const t = this;
            const box = t._canvas.getBoundingClientRect();
            t.act(view => view.pointer(phase, (ev.clientX - box.left) / box.width, (ev.clientY - box.top) / box.height));
        },
        /* Does one thing with the game, then shows what came of it. */
        act(change) {
            const t = this;
            const view = t._view;
            if (!view) return;
            t._say = t._paused ? 'Paused' : '';
            try {
                change(view);
                const finished = view.is_finished();
                t.toggleAttribute('finished', finished);
                t._undo.disabled = t._reset.disabled = !view.can_undo() || !t.hasAttribute('started');
                t._pause.disabled = !t._ready;
                if (finished && t._ready) {
                    t._ready = false;
                    t.runTimer();
                    t.saveTime(true);
                    t._finish = `${t._solved} Your time: ${timeText(t._played)}.`;
                }
                t.say(finished ? t._finish : t._say);
                t.draw();
            } catch (error) {
                t.fail(error);
            }
        },
        /* Shows the puzzle and starts the timer. A puzzle already solved keeps its first time. */
        begin() {
            const t = this;
            if (!t._view || t._start.disabled) return;
            t.setAttribute('started', '');
            t._paused = false;
            t._ready = !t._solvedBefore;
            t.act(() => { });
            t.runTimer();
            t._canvas.focus({ preventScroll: true });
        },
        /* Hides the puzzle and stops the timer until Continue is pressed. */
        pause() {
            const t = this;
            if (!t._ready) return;
            t._ready = false;
            t._paused = true;
            t.runTimer();
            t.removeAttribute('started');
            t._start.innerText = 'Continue';
            t.act(() => { });
            t._start.focus({ preventScroll: true });
        },
        /* Runs the timer while there's a puzzle to solve and it can be seen, and stops it otherwise. */
        runTimer() {
            const t = this;
            const run = !!t._ready && t.isConnected && !document.hidden;
            if (run === !!t._ticks) return;
            if (run) {
                t._since = performance.now();
                t._ticks = setInterval(() => {
                    t.countTime();
                    // (Saved as it goes, since a phone can close the page without a word)
                    if (Math.floor(t._played / 1000) % 5 === 0) t.saveTime(false);
                }, 1000);
                return;
            }
            clearInterval(t._ticks);
            t._ticks = 0;
            t.countTime();
            t.saveTime(false);
        },
        countTime() {
            const t = this;
            const now = performance.now();
            t._played += now - t._since;
            t._since = now;
            t.showTime();
        },
        showTime() {
            const t = this;
            const text = timeText(t._played);
            if (t._timer.innerText !== text) t._timer.innerText = text;
        },
        /* Keeps the daily puzzle's time. The first time it's solved is the one that stays. */
        saveTime(solved) {
            const t = this;
            if (!t._saveAs || t._solvedBefore) return;
            webui.setData(t._saveAs, { seed: t._seed, played: Math.round(t._played), solved });
            t._solvedBefore = solved;
        },
        say(text) {
            if (this._said === text) return;
            this._said = text;
            this._status.innerText = text;
        },
        fail(error) {
            console.error('app-game', error);
            this.say(`This game can't be played right now. ${error?.message || error}`);
        },
        /* Draws in the next frame, once however often it's asked, and only when something changed. */
        draw() {
            const t = this;
            if (t._drawing || !t._view || !t.hasAttribute('started')) return;
            t._drawing = requestAnimationFrame(() => {
                t._drawing = 0;
                if (t._lost || !t._view) return;
                const canvas = t._canvas;
                // Sharper than two pixels a point can't be seen, and costs a phone its battery.
                const size = Math.round(canvas.clientWidth * Math.min(devicePixelRatio || 1, 2));
                if (!size) return;
                if (canvas.width !== size) canvas.width = canvas.height = size;
                try {
                    t._view.draw(!!t._keys);
                } catch (error) {
                    t.fail(error);
                }
            });
        },
        shadowTemplate: `
<div class="bar">
<button name="undo" type="button" disabled>Undo</button>
<button name="reset" type="button" disabled>Reset</button>
<button name="pause" type="button" disabled>Pause</button>
<button name="new" type="button">New Puzzle</button>
<button name="today" type="button" hidden>Daily Puzzle</button>
<label>Style <select>
<option value="cartoon">Cartoon</option>
<option value="watercolor">Watercolor</option>
<option value="pencil">Colored pencil</option>
<option value="flat">Flat</option>
</select></label>
</div>
<p class="which"><span></span> <b role="timer" aria-label="Time played">0:00</b></p>
<div class="board">
<canvas tabindex="0" role="application" aria-label="Game board"></canvas>
<button name="start" type="button" disabled>Start</button>
</div>
<p role="status"></p>
<style type="text/css">
:host { display:block; width:100%; max-width:clamp(280px, 100vh - 280px, 560px); margin:0 auto; }
.bar { display:flex; flex-wrap:wrap; gap:8px; align-items:center; margin-bottom:8px; }
button, select { font:inherit; min-height:44px; padding:0 14px; border:0; border-radius:var(--corners, 8px); background:var(--color-button, #0b78ce); color:var(--color-button-offset, #fff); cursor:pointer; }
select { appearance:none; -webkit-appearance:none; cursor:pointer; background-image:linear-gradient(45deg, transparent 50%, currentColor 50%), linear-gradient(135deg, currentColor 50%, transparent 50%); background-position:right calc(0.6em + 5px) center, right 0.6em center; background-size:5px 5px; background-repeat:no-repeat; padding-right:calc(1.2em + 10px); }
select option { color:#000; background-color:#fff; }
[hidden] { display:none; }
button:disabled { opacity:0.5; cursor:default; }
label { margin-left:auto; }
.board { display:grid; place-items:center; aspect-ratio:1; border-radius:var(--corners, 8px); background:var(--color-shade, rgba(125, 125, 125, 0.2)); }
.board > * { grid-area:1 / 1; }
[name="start"] { min-width:160px; min-height:60px; font-size:1.4em; }
:host([started]) [name="start"], :host(:not([started])) canvas { visibility:hidden; }
canvas { display:block; width:100%; aspect-ratio:1; border-radius:var(--corners, 8px); touch-action:none; user-select:none; -webkit-user-select:none; -webkit-touch-callout:none; }
button:focus-visible, select:focus-visible, canvas:focus-visible { outline:var(--focus-outline, 3px solid currentColor); outline-offset:var(--focus-offset, 2px); }
p { min-height:1.5em; margin:8px 0; text-align:center; }
:host([finished]) [role="status"] { font-weight:bold; font-size:1.2em; }
</style>
`
    });
}
