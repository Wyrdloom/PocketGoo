"use strict"
{
    const texts = new Map();
    // Each file is asked for once. A failure isn't kept, so trying again can work. The browser checks that a copy it saved
    // is still the newest, so a changed game is never played with its old script.
    const fetchText = url => {
        if (!texts.has(url)) {
            texts.set(url, fetch(url, { cache: 'no-cache' }).then(response => {
                if (!response.ok) throw new Error(`${url} answered ${response.status}`);
                return response.text();
            }).catch(error => {
                texts.delete(url);
                throw error;
            }));
        }
        return texts.get(url);
    };
    const todaysSeed = () => {
        const day = new Date();
        return day.getFullYear() * 10000 + (day.getMonth() + 1) * 100 + day.getDate();
    };
    const randomSeed = () => 100000000 + Math.floor(Math.random() * 2 ** 48);

    const kindOf = game => ['Puzzle', 'Word'].includes(game.category) ? 'puzzle' : 'game';

    const timeText = ms => {
        const seconds = Math.floor(ms / 1000);
        const two = number => `${number}`.padStart(2, '0');
        const [h, m] = [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60];
        return h ? `${h}:${two(m)}:${two(seconds % 60)}` : `${m}:${two(seconds % 60)}`;
    };

    /* Plays a game's sounds, which are only a few numbers each. */
    let audio;
    const playSound = sound => {
        if (!sound || !window.AudioContext) return;
        audio ??= new AudioContext();
        if (audio.state === 'suspended') audio.resume().catch(() => { });
        const { wave = 'sine', from = 440, to = from, time = 0.12, volume = 0.3 } = sound;
        const [start, end] = [audio.currentTime, audio.currentTime + Math.min(Math.max(time, 0.02), 2)];
        const tone = audio.createOscillator();
        const loud = audio.createGain();
        tone.type = ['sine', 'square', 'sawtooth', 'triangle'].includes(wave) ? wave : 'sine';
        tone.frequency.setValueAtTime(Math.max(from, 20), start);
        tone.frequency.exponentialRampToValueAtTime(Math.max(to, 20), end);
        loud.gain.setValueAtTime(Math.min(volume, 1) * 0.5, start);
        loud.gain.exponentialRampToValueAtTime(0.001, end);
        tone.connect(loud).connect(audio.destination);
        tone.start(start);
        tone.stop(end);
    };

    // Longer than any puzzle takes to make on a slow phone.
    const LONGEST_WAIT = 30000;
    const HOLD = 450;

    /* Plays a game made for Fabric Engine Web. `src` is the folder with its game.json and script.rhai, or call
       `playGame({ data, script })`. The game runs in a worker of its own, and this shows what's around it. */
    webui.define("app-game", {
        preload: 'toggle-icon',
        attr: ['src'],
        constructor() {
            const t = this;
            const find = selector => t.template.querySelector(selector);
            t._board = find('.board');
            t._status = find('[role="status"]');
            t._undo = find('[name="undo"]');
            t._reset = find('[name="reset"]');
            t._new = find('[name="new"]');
            t._today = find('[name="today"]');
            t._start = find('[name="start"]');
            t._preview = find('.board img');
            t._pause = find('[name="pause"]');
            t._which = find('.which span');
            t._score = find('.score');
            t._timer = find('[role="timer"]');
            t._levels = find('[name="level"]');
            t._style = find('[name="style"]');
            t._sound = find('webui-toggle-icon');
            t._onVisibility = () => { t.runTimer(); if (document.hidden) t.keep(); };
            // Time played is only counted while the board can be seen: `_played` up to `_since`, when it's running.
            t._played = 0;
            t._load = 0;
            t._waiting = new Map();
        },
        attrChanged(property) {
            const t = this;
            if (property === 'src' && t._connected) t.open(true);
        },
        connected() {
            const t = this;
            t._connected = true;
            t._preview.addEventListener('error', () => { t._preview.hidden = true; });
            t._start.addEventListener('click', () => t._again ? t.open(false, true) : t.begin());
            t._pause.addEventListener('click', () => t.pause());
            t._undo.addEventListener('click', () => t.send('undo'));
            t._reset.addEventListener('click', () => t.send('reset'));
            t._new.addEventListener('click', () => t.open(false));
            t._today.addEventListener('click', () => t.open(true));
            t._style.addEventListener('change', () => t.send('style', { name: t._style.value }));
            t._levels.addEventListener('change', () => {
                if (t._id) webui.setData(`session-level-${t._id}`, t._levels.selectedIndex);
                t.open(t._daily);
            });
            t._sound.value = !webui.getData('session-game-quiet');
            t._sound.addEventListener('change', () => webui.setData('session-game-quiet', !t._sound.value));
            document.addEventListener('visibilitychange', t._onVisibility);
            t._sizes = new ResizeObserver(() => t.resize());
            t._sizes.observe(t._board);
            t.open(true);
        },
        disconnected() {
            const t = this;
            t._sizes?.disconnect();
            document.removeEventListener('visibilitychange', t._onVisibility);
            t.keep();
            t.runTimer();
            // (Moving the element disconnects it for a moment too, so only stop the game if it stays away)
            t._leaving = setTimeout(() => t.stop(), 1000);
        },
        reconnected() {
            const t = this;
            clearTimeout(t._leaving);
            t._sizes?.observe(t._board);
            document.addEventListener('visibilitychange', t._onVisibility);
            if (!t._worker && t._game) t.open(t._daily);
            t.runTimer();
        },
        /* Plays a game that isn't in a folder, such as one being made. */
        playGame(game) {
            this._given = game;
            return this.open(true);
        },
        playSound(sound) { playSound(sound); },
        /* Ends the game's worker, and everything the game was doing with it. */
        stop() {
            const t = this;
            t._worker?.terminate();
            t._worker = null;
            t._ready = false;
            for (const { failed } of t._waiting.values()) failed(new Error('The game was closed'));
            t._waiting.clear();
        },
        /* A worker with a new canvas, since a canvas can only be handed over once. */
        wake() {
            const t = this;
            if (t._worker) return;
            t._canvas?.remove();
            const canvas = webui.create('canvas', { tabindex: '0', role: 'application', 'aria-label': 'Game board' });
            t._canvas = canvas;
            t._board.prepend(canvas);
            t.listen(canvas);
            if (!canvas.transferControlToOffscreen) throw new Error('This browser is too old to draw games. A newer version can.');
            const worker = new Worker('/game-worker.js', { type: 'module' });
            t._worker = worker;
            worker.onmessage = ({ data }) => { if (t._worker === worker) t.hear(data); };
            worker.onerror = () => { if (t._worker === worker) { t.stop(); t.fail('The game engine didn\'t load.'); } };
            const offscreen = canvas.transferControlToOffscreen();
            worker.postMessage({ act: 'canvas', canvas: offscreen }, [offscreen]);
            t.send('font', { css: `${webui.cdnRoot}fonts/nunito.min.css` });
            t.resize(true);
        },
        listen(canvas) {
            const t = this;
            const point = (phase, ev) => {
                const box = canvas.getBoundingClientRect();
                t.send('pointer', { phase, x: (ev.clientX - box.left) / box.width, y: (ev.clientY - box.top) / box.height });
            };
            const letGo = () => clearTimeout(t._holding);
            // A swipe scrolls the page, except where the game needs it for dragging something.
            canvas.addEventListener('touchstart', ev => {
                if (!ev.cancelable || ev.touches.length > 1 || !t._ready) return;
                const box = canvas.getBoundingClientRect();
                const [x, y] = [(ev.touches[0].clientX - box.left) / box.width, (ev.touches[0].clientY - box.top) / box.width];
                if (t._last?.grabs?.some(([left, top, w, h]) => x >= left && x < left + w && y >= top && y < top + h)) ev.preventDefault();
            }, { passive: false });
            canvas.addEventListener('pointerdown', ev => {
                if (!ev.isPrimary || ev.button !== 0) return;
                canvas.setPointerCapture(ev.pointerId);
                t._keys = false;
                t._downAt = [ev.clientX, ev.clientY];
                point('down', ev);
                letGo();
                t._holding = setTimeout(() => point('long', ev), HOLD);
            });
            canvas.addEventListener('pointermove', ev => {
                if (!ev.isPrimary || !ev.buttons || !t._downAt) return;
                if (Math.hypot(ev.clientX - t._downAt[0], ev.clientY - t._downAt[1]) > 10) letGo();
                point('move', ev);
            });
            canvas.addEventListener('pointerup', ev => { letGo(); if (ev.isPrimary && ev.button === 0) point('up', ev); });
            canvas.addEventListener('pointercancel', ev => { letGo(); if (ev.isPrimary) point('cancel', ev); });
            canvas.addEventListener('contextmenu', ev => {
                ev.preventDefault();
                // (A held touch opens this too, and has been told of already)
                if (ev.button === 2 && ev.pointerType !== 'touch') point('long', ev);
            });
            canvas.addEventListener('keydown', ev => {
                if (ev.altKey) return;
                if (ev.ctrlKey || ev.metaKey) {
                    if (ev.key.toLowerCase() !== 'z' || ev.shiftKey) return;
                    ev.preventDefault();
                    t.send('undo');
                    return;
                }
                if (ev.key === 'Tab' || ev.key === 'Shift' || ev.key === 'Escape') return;
                // Whether the game uses a key is known too late to stop the page scrolling, so stop it for keys that would.
                if (ev.key.startsWith('Arrow') || ev.key === ' ' || ev.key === 'Backspace' || ev.key === '\'' || ev.key === '/') ev.preventDefault();
                t._keys = true;
                t.send('key', { key: ev.key });
            });
            canvas.addEventListener('keyup', ev => t.send('keyUp', { key: ev.key }));
            canvas.addEventListener('focus', () => t.send('focus', { on: canvas.matches(':focus-visible') }));
            canvas.addEventListener('blur', () => t.send('focus', { on: false }));
        },
        send(act, more = {}) {
            this._worker?.postMessage({ act, ...more });
        },
        /* Sends something, and gives the answer to it. */
        ask(act, more = {}) {
            const t = this;
            return new Promise((done, failed) => {
                const id = t._lastId = (t._lastId || 0) + 1;
                // Only opening a game can take long, since it makes the puzzle. A game in play is never closed for a slow
                // answer, such as to a save sent just before a phone went to sleep.
                const late = act !== 'open' ? 0 : setTimeout(() => {
                    t.stop();
                    failed(new Error('The game took too long to answer.'));
                }, LONGEST_WAIT);
                t._waiting.set(id, {
                    done: value => { clearTimeout(late); done(value); },
                    failed: error => { clearTimeout(late); failed(error); },
                });
                t._worker.postMessage({ id, act, ...more });
            });
        },
        hear(data) {
            const t = this;
            if (data.id) {
                const waiting = t._waiting.get(data.id);
                t._waiting.delete(data.id);
                if ('failed' in data) waiting?.failed(new Error(data.failed));
                else waiting?.done(data.answer);
            } else if (data.error) {
                t._ready = false;
                t.runTimer();
                t.fail(data.error);
            } else if ('say' in data) {
                if (!t.hasAttribute('finished')) t.say(data.say);
            } else if (data.status) {
                t.show(data.status);
            }
        },
        /* Gets a game ready behind its Start button. Nothing of it shows, and no time counts, until Start is pressed.
           `daily` is the one everyone gets today, for games that have one. */
        async open(daily, begin) {
            const t = this;
            const src = t.getAttribute('src');
            if (!src && !t._given) return;
            const load = ++t._load;
            t.keep();
            t.showPreview(t._given ? '' : src.split('/').pop());
            t._ready = false;
            t.runTimer();
            t._paused = t._again = false;
            for (const flag of ['started', 'finished', 'over']) t.removeAttribute(flag);
            t._start.disabled = true;
            t.setAttribute('aria-busy', 'true');
            t.say('Getting the game ready...');
            try {
                const [data, script] = t._given ? [t._given.data, t._given.script] : await Promise.all([fetchText(`${src}/game.json`), fetchText(`${src}/script.rhai`)]);
                const game = JSON.parse(data);
                const words = game.words ? await fetchText('/game-data/words.txt') : '';
                if (load !== t._load) return;
                t._id = t._given ? '' : src.split('/').pop();
                t.setUp(game);
                const level = Math.max(t._levels.selectedIndex, 0);
                t._daily = game.daily !== false && daily;
                // The daily puzzle keeps its board and time across visits, so opening the page again is no fresh start.
                // So does a game that asks to be kept, until New Game is pressed.
                const name = level ? `${t._id}-${level + 1}` : t._id;
                const keeps = game.daily === false && game.keep === true;
                t._saveAs = !t._id ? '' : t._daily ? `session-daily-${name}` : keeps ? `session-keep-${name}` : '';
                t._bestAs = t._id ? `session-best-${name}` : '';
                const saved = t._saveAs ? webui.getData(t._saveAs) : null;
                const goOn = keeps && daily && saved?.board && !saved.solved;
                const seed = t._daily ? todaysSeed() : goOn ? saved.seed : randomSeed();
                const kept = saved?.seed === seed ? saved : null;
                t.wake();
                await t.ask('open', { data, script, level, seed, words, saved: kept?.solved ? '' : kept?.board, style: t._styled ? t._style.value : '' });
                if (load !== t._load) return;
                t._which.innerText = game.daily === false ? '' : t._daily
                    ? `Daily ${kindOf(game)} for ${new Date().toLocaleDateString(undefined, { month: 'long', day: 'numeric' })}`
                    : `Extra ${kindOf(game)}`;
                t._today.hidden = game.daily === false || t._daily;
                t._seed = seed;
                t._played = kept?.played || 0;
                t._solvedBefore = !!kept?.solved;
                t.offer(t._solvedBefore ? 'Play Again' : t._played ? 'Continue' : 'Start');
                t._start.disabled = false;
                t.removeAttribute('aria-busy');
                t.say(!t._solvedBefore ? '' : game.timer === false ? 'You\'ve already finished this one. You can play it again.' : `You solved this one in ${timeText(t._played)}. It won't be timed again.`);
                t.showTime();
                t.dispatchEvent(new CustomEvent('ready'));
                if (begin) t.begin();
            } catch (error) {
                if (load !== t._load) return;
                t.removeAttribute('aria-busy');
                t.fail(error);
            }
        },
        /* What the game looks like in play, behind its Start button. screenshots/guides.shots.mjs takes these pictures. */
        showPreview(id) {
            const t = this;
            const picture = id ? `/img/games/${id}/preview.webp` : '';
            if (t._preview.getAttribute('src') === picture) return;
            t._preview.hidden = !picture;
            t._preview.setAttribute('src', picture);
        },
        /* Names the button over the hidden board. The preview is blurred behind Continue, or it would look like the board
           the player left. */
        offer(name) {
            this._start.innerText = name;
            this.toggleAttribute('resume', name === 'Continue');
        },
        /* What's around the board follows from the game's own data. */
        setUp(game) {
            const t = this;
            const key = JSON.stringify([t._id, game.levels?.map(level => level.name), game.name]);
            t._game = game;
            t.style.setProperty('--ratio', `${1 / (game.height || 1)}`);
            t.style.setProperty('--tall', `${game.height || 1}`);
            t._undo.hidden = t._reset.hidden = game.undo === false;
            t._timer.hidden = game.timer === false;
            t._new.innerText = `New ${kindOf(game) === 'puzzle' ? 'Puzzle' : 'Game'}`;
            t._today.innerText = `Daily ${kindOf(game) === 'puzzle' ? 'Puzzle' : 'Game'}`;
            t._sound.hidden = !Object.keys(game.sounds || {}).length;
            if (key !== t._setUpFor) {
                t._setUpFor = key;
                const levels = game.levels || [];
                t._levels.replaceChildren(...levels.map((level, i) => webui.create('option', { value: `${i}`, text: level.name || `Level ${i + 1}` })));
                t._levels.parentElement.hidden = levels.length < 2;
                const chosen = t._id ? webui.getData(`session-level-${t._id}`) || 0 : 0;
                t._levels.selectedIndex = Math.min(chosen, levels.length - 1);
                t._styled = false;
            }
            if (!t._styled) t._style.value = game.style;
            t._styled = true;
        },
        /* Shows how the game stands, after anything that changes it. */
        show(status) {
            const t = this;
            const game = t._game;
            const started = t.hasAttribute('started');
            t._last = status;
            if (!status.finished) t.toggleAttribute('drags', status.grabs.some(([, , w, h]) => w > 0.8 && h > 0.5));
            if (!t._sound.hidden && t._sound.value) for (const name of status.sounds) playSound(game.sounds[name]);
            t._undo.disabled = t._reset.disabled = !status.undo || !started;
            t._pause.disabled = !t._ready;
            t._pause.hidden = t.hasAttribute('over');
            const best = t._bestAs ? webui.getData(t._bestAs) || 0 : 0;
            const score = status.score ?? null;
            t._score.innerText = [status.status, score === null ? '' : `Score ${score}`, score !== null && best ? `Best ${best}` : ''].filter(part => part).join(' · ');
            t.toggleAttribute('finished', status.finished && started);
            if (!started) return;
            if (!status.finished) {
                if (!t._keys) t.say('');
                t.keepSoon();
                return;
            }
            if (!t._ready) return;
            t._ready = false;
            t.runTimer();
            const timed = game.timer !== false && !t._solvedBefore;
            if (status.won) t.saveTime(true);
            else if (t._saveAs) webui.setData(t._saveAs, { seed: t._seed, played: 0, solved: false });
            let result = status.result || (status.won ? game.solved || 'Solved!' : 'Game over.');
            if (status.won && timed) result += ` Your time: ${timeText(t._played)}.`;
            if (score !== null && score > best) {
                webui.setData(t._bestAs || 'app-best', score);
                if (best) result += ' That\'s your best yet!';
            }
            t._pause.disabled = true;
            // A game with no daily puzzle offers another go right on its board.
            if (game.daily === false || !status.won) {
                t._again = true;
                t.offer('Play Again');
                t.setAttribute('over', '');
            }
            t.say(result);
            t.tell('finish', { won: status.won, played: Math.round(t._played), score, timed });
        },
        /* Shows the game and starts the timer. A daily puzzle already solved keeps its first time. */
        begin() {
            const t = this;
            if (!t._worker || t._start.disabled) return;
            t.setAttribute('started', '');
            t._paused = false;
            t._ready = true;
            t.send('play', { on: true, calm: !!window.matchMedia?.('(prefers-reduced-motion: reduce)').matches });
            t.say('');
            t.show(t._last);
            t.runTimer();
            t._canvas.focus({ preventScroll: true });
            t.tell('begin', { solved: t._solvedBefore });
        },
        /* Tells the page, such as a leaderboard, about the puzzle being played. */
        tell(event, more) {
            const t = this;
            const day = `${t._seed}`.replace(/^(\d{4})(\d\d)(\d\d)$/, '$1-$2-$3');
            const detail = { id: t._id, level: Math.max(t._levels.selectedIndex, 0), daily: t._daily, date: t._daily ? day : '', ...more };
            t.dispatchEvent(new CustomEvent(event, { bubbles: true, detail }));
        },
        /* Hides the game and stops the timer until Continue is pressed. */
        pause() {
            const t = this;
            if (!t._ready) return;
            t.keep();
            t._ready = false;
            t._paused = true;
            t.runTimer();
            t.removeAttribute('started');
            t.send('play', { on: false });
            t.offer('Continue');
            t.show(t._last);
            t.say('Paused');
            t._start.focus({ preventScroll: true });
        },
        /* Runs the timer while there's a game to play and it can be seen, and stops it otherwise. A game that moves by
           itself pauses when it can't be seen. */
        runTimer() {
            const t = this;
            if (t._ready && document.hidden && t._last?.moving) {
                t.pause();
                return;
            }
            const run = !!t._ready && !t._solvedBefore && t.isConnected && !document.hidden;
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
        /* Keeps the daily puzzle's time and board. The first time it's solved is the one that stays. */
        saveTime(solved, board) {
            const t = this;
            if (!t._saveAs || t._solvedBefore || t._seed === undefined) return;
            const kept = webui.getData(t._saveAs);
            const now = { seed: t._seed, played: Math.round(t._played), solved };
            if (!solved) now.board = board ?? (kept?.seed === t._seed ? kept.board : undefined) ?? '';
            webui.setData(t._saveAs, now);
            t._solvedBefore = solved;
        },
        keepSoon() {
            const t = this;
            if (!t._saveAs || t._keeping) return;
            t._keeping = setTimeout(() => t.keep(), 1500);
        },
        /* Saves the board of a daily puzzle, or of a game that's kept, while it's in play. */
        async keep() {
            const t = this;
            clearTimeout(t._keeping);
            t._keeping = 0;
            if (!t._ready || !t._saveAs || t._solvedBefore || !t._worker) return;
            const [load, saveAs] = [t._load, t._saveAs];
            try {
                const board = await t.ask('save');
                if (load === t._load && saveAs === t._saveAs && !t.hasAttribute('finished')) t.saveTime(false, board);
            } catch { /* the game closed first */ }
        },
        /* The puzzle and its solution, for tests. */
        async puzzle() { return JSON.parse(await this.ask('puzzle')); },
        say(text) {
            if (this._said === text) return;
            this._said = text;
            this._status.innerText = text;
        },
        fail(error) {
            console.error('app-game', error);
            const text = `${error?.message || error}`;
            this.say(`This game can't be played right now. ${text}`);
            this.dispatchEvent(new CustomEvent('problem', { detail: text }));
        },
        /* Tells the game how many pixels it has to draw with. */
        resize(always) {
            const t = this;
            const { clientWidth, clientHeight } = t._board;
            // Sharper than two pixels a point can't be seen, and costs a phone its battery.
            const sharp = Math.min(devicePixelRatio || 1, 2);
            const [width, height] = [Math.round(clientWidth * sharp), Math.round(clientHeight * sharp)];
            if (!width || !height || (!always && width === t._width && height === t._height)) return;
            [t._width, t._height] = [width, height];
            t.send('size', { width, height });
        },
        shadowTemplate: `
<div class="bar">
<button name="undo" type="button" disabled>Undo</button>
<button name="reset" type="button" disabled>Reset</button>
<button name="pause" type="button" disabled>Pause</button>
<button name="new" type="button">New Puzzle</button>
<button name="today" type="button" hidden>Daily Puzzle</button>
</div>
<div class="bar choices">
<label hidden><span>Level</span><select name="level"></select></label>
<label><span>Style</span><select name="style">
<option value="glossy">Glossy</option>
<option value="cartoon">Cartoon</option>
<option value="watercolor">Watercolor</option>
<option value="pencil">Colored pencil</option>
<option value="flat">Flat</option>
</select></label>
<webui-toggle-icon hidden icon-on="volume" icon-off="volume-xmark" title-on="Turn sound off" title-off="Turn sound on"></webui-toggle-icon>
</div>
<p class="which"><span></span> <b role="timer" aria-label="Time played">0:00</b></p>
<p class="score"></p>
<div class="board">
<img alt="" hidden>
<button name="start" type="button" disabled>Start</button>
</div>
<p role="status"></p>
<style type="text/css">
:host { display:block; width:100%; max-width:clamp(260px, calc((100vh - 300px) * var(--ratio, 1)), 600px); margin:0 auto; }
.choices label { display:flex; align-items:center; gap:6px; flex:1 1 0; min-width:0; }
.choices select { flex:1; min-width:0; text-overflow:ellipsis; }
.bar { display:flex; flex-wrap:wrap; gap:8px; align-items:center; margin-bottom:8px; }
.choices { flex-wrap:nowrap; }
button, select { font:inherit; min-height:44px; padding:0 14px; border:0; border-radius:var(--corners, 8px); background:var(--color-button, #0b78ce); color:var(--color-button-offset, #fff); cursor:pointer; }
select { appearance:none; -webkit-appearance:none; cursor:pointer; background-image:linear-gradient(45deg, transparent 50%, currentColor 50%), linear-gradient(135deg, currentColor 50%, transparent 50%); background-position:right calc(0.6em + 5px) center, right 0.6em center; background-size:5px 5px; background-repeat:no-repeat; padding-right:calc(1.2em + 10px); }
select option { color:#000; background-color:#fff; }
[hidden] { display:none !important; }
button:disabled { opacity:0.5; cursor:default; }
webui-toggle-icon { font-size:1.4em; }
.board { position:relative; display:grid; place-items:center; aspect-ratio:var(--ratio, 1); border-radius:var(--corners, 8px); background:var(--color-shade, rgba(125, 125, 125, 0.2)); }
.board > * { grid-area:1 / 1; }
/* Room beside a board that's dragged on, so a thumb always has somewhere to scroll the page from. */
@media (pointer:coarse) { :host([drags]) .board { margin-inline:28px; } }
[name="start"] { z-index:1; min-width:160px; min-height:60px; font-size:1.4em; box-shadow:0 2px 12px rgba(0, 0, 0, 0.4); }
.board img { position:absolute; inset:0; width:100%; height:100%; object-fit:cover; clip-path:inset(0 round var(--corners, 8px)); }
:host([resume]) .board img { filter:blur(10px); }
:host([started]) .board img, :host([started]:not([over])) [name="start"], :host(:not([started])) canvas { visibility:hidden; }
canvas { position:absolute; inset:0; display:block; width:100%; height:100%; border-radius:var(--corners, 8px); touch-action:pan-y pinch-zoom; user-select:none; -webkit-user-select:none; -webkit-touch-callout:none; }
button:focus-visible, select:focus-visible, canvas:focus-visible { outline:var(--focus-outline, 3px solid currentColor); outline-offset:var(--focus-offset, 2px); }
p { min-height:1.5em; margin:8px 0; text-align:center; }
p.score:empty { display:none; }
:host([finished]) [role="status"] { font-weight:bold; font-size:1.2em; }
</style>
`
    });
}
