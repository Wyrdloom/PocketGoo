"use strict"
{
    // What games' surfaces are made from, painted by one game's worker and kept for the next one's. (There are five, and four
    // of them are a megabyte each)
    const pictures = {};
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

    /* A square picture to post, for apps that take pictures and not links, such as Instagram. It shows the game's own preview
       and not the board, since that would give a daily puzzle away. */
    const sharePicture = async (id, name, words) => {
        const wide = 1080;
        const canvas = webui.create('canvas', { width: wide, height: wide });
        const pen = canvas.getContext('2d');
        const load = async src => { const image = new Image(); image.src = src; await image.decode(); return image; };
        const [shot, logo] = await Promise.all([load(`/img/games/${id}/preview.webp`), load('/Logo.svg')]);
        const cover = Math.max(wide / shot.width, wide / shot.height);
        // (A tiny copy drawn large is as good as a blur, which Safari's canvas doesn't have)
        const small = webui.create('canvas', { width: 12, height: 12 });
        small.getContext('2d').drawImage(shot, (12 - shot.width * cover * 12 / wide) / 2, (12 - shot.height * cover * 12 / wide) / 2, shot.width * cover * 12 / wide, shot.height * cover * 12 / wide);
        pen.imageSmoothingQuality = 'high';
        pen.drawImage(small, 0, 0, wide, wide);
        pen.fillStyle = 'rgb(20 14 28 / 45%)';
        pen.fillRect(0, 0, wide, wide);
        const high = Math.min(690, 900 * shot.height / shot.width);
        const across = high * shot.width / shot.height;
        const [left, top] = [(wide - across) / 2, 170 + (690 - high) / 2];
        pen.fillStyle = '#fff';
        pen.beginPath();
        pen.roundRect(left - 10, top - 10, across + 20, high + 20, 34);
        pen.fill();
        pen.save();
        pen.beginPath();
        pen.roundRect(left, top, across, high, 26);
        pen.clip();
        pen.drawImage(shot, left, top, across, high);
        pen.restore();
        const font = getComputedStyle(document.body).fontFamily;
        const write = (text, y, size) => {
            pen.font = `800 ${size}px ${font}`;
            pen.fillText(text, wide / 2, y, wide - 100);
        };
        pen.fillStyle = '#fff';
        pen.textAlign = 'center';
        write(name, 116, 84);
        // (Only the first line, since the rest may be a pattern, which has no room)
        write(words.split('\n')[0], 946, 50);
        write('pocketgoo.com', 1022, 42);
        pen.drawImage(logo, 40, 940, 100, 100);
        const blob = await new Promise(done => canvas.toBlob(done, 'image/jpeg', 0.9));
        return new File([blob], `pocket-goo-${id}.jpg`, { type: 'image/jpeg' });
    };

    const kindOf = game => ['Puzzle', 'Word'].includes(game.category) ? 'puzzle' : 'game';

    const timeText = ms => {
        const seconds = Math.floor(ms / 1000);
        const two = number => `${number}`.padStart(2, '0');
        const [h, m] = [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60];
        return h ? `${h}:${two(m)}:${two(seconds % 60)}` : `${m}:${two(seconds % 60)}`;
    };

    /* A controller's buttons by their places in the standard layout, and the keys they press unless a game's `pad` says
       otherwise. `Jump` goes between a board and its buttons, and `undo` is the Undo button. In a game with `two_pads`, the
       second controller presses the same keys with `2:` in front, such as `2:ArrowLeft`. */
    const PAD = ['a', 'b', 'x', 'y', 'lb', 'rb', 'lt', 'rt', 'select', 'start', '', '', 'up', 'down', 'left', 'right'];
    const PAD_KEYS = { a: 'Enter', b: 'Backspace', lb: 'undo', rb: 'Jump', up: 'ArrowUp', down: 'ArrowDown', left: 'ArrowLeft', right: 'ArrowRight' };
    const WAYS = ['up', 'down', 'left', 'right'];
    const SECOND = '2:';
    // A letter is the same key with Shift or Caps Lock on, or one let go after Shift was pressed would seem held down for good
    const keyOf = ev => ev.key.length === 1 ? ev.key.toLowerCase() : ev.key;
    const padsThere = () => [...navigator.getGamepads?.() ?? []].filter(pad => pad?.connected);
    const padThere = () => padsThere().length > 0;
    const padPressed = two => {
        const pressed = new Set();
        for (const [n, pad] of padsThere().entries()) {
            const add = button => pressed.add(two && n === 1 ? SECOND + button : button);
            for (const [i, button] of pad.buttons.entries()) if (PAD[i] && (button.pressed || button.value > 0.5)) add(PAD[i]);
            const [x = 0, y = 0] = pad.axes;
            // (Both at once is a slant, so a stick that's only a little off goes straight)
            if (Math.abs(x) > 0.45 && Math.abs(x) > Math.abs(y) * 0.45) add(x < 0 ? 'left' : 'right');
            if (Math.abs(y) > 0.45 && Math.abs(y) > Math.abs(x) * 0.45) add(y < 0 ? 'up' : 'down');
        }
        return pressed;
    };

    /* Plays a game's sounds, which are only a few numbers each. */
    let audio;
    let mixed;
    let echoes;
    let hiss;
    let loudness;
    // How loud the player wants sounds (app-sound-volume). The ear hears twice as loud where the number is far more than that.
    const wantedVolume = () => (webui.getData('session-sound-volume') ?? 1) ** 2;
    const speaker = () => {
        if (!loudness) {
            loudness = audio.createGain();
            loudness.gain.value = wantedVolume();
            loudness.connect(audio.destination);
        }
        return loudness;
    };
    document.addEventListener('sound-volume', () => { if (loudness) loudness.gain.value = wantedVolume(); });
    // Browsers only let a page make a sound once it's been pressed, and Safari only from inside that press.
    const wakeAudio = () => {
        if (!window.AudioContext) return false;
        audio ??= new AudioContext();
        if (audio.state !== 'running') audio.resume().catch(() => { });
        return true;
    };
    // What many notes at once go through, so they never crackle, and the echo some of them have.
    const mixer = () => {
        if (mixed) return mixed;
        mixed = audio.createDynamicsCompressor();
        mixed.threshold.value = -14;
        mixed.ratio.value = 5;
        mixed.connect(speaker());
        return mixed;
    };
    const echo = () => {
        if (echoes) return echoes;
        echoes = audio.createDelay(1);
        echoes.delayTime.value = 0.29;
        const back = audio.createGain();
        back.gain.value = 0.36;
        echoes.connect(back).connect(echoes);
        echoes.connect(mixer());
        return echoes;
    };
    const noise = () => {
        if (!hiss) {
            hiss = audio.createBuffer(1, audio.sampleRate, audio.sampleRate);
            const all = hiss.getChannelData(0);
            for (let i = 0; i < all.length; i++) all[i] = Math.random() * 2 - 1;
        }
        const one = audio.createBufferSource();
        one.buffer = hiss;
        one.loop = true;
        return one;
    };
    // The second part is when it starts, and how it differs from the sound itself.
    const playTone = (sound, { start = audio.currentTime, up = 0, time: long, loud = 1, to: out = speaker() } = {}) => {
        const { wave = 'sine', from = 440, to = from, time = 0.12, volume = 0.3, rise = 0, hold = 0, muffle = 0, thick = 0, wobble = 0, echo: far = 0 } = sound;
        const length = Math.min(Math.max(long ?? time, 0.02), long ? 6 : 2);
        const end = start + length;
        const higher = 2 ** (up / 12);
        const level = audio.createGain();
        const full = Math.max(Math.min(volume * loud, 1) * 0.5, 0.0011);
        const risen = Math.min(rise, length * 0.8);
        if (risen > 0) {
            level.gain.setValueAtTime(0.0001, start);
            level.gain.linearRampToValueAtTime(full, start + risen);
        } else level.gain.setValueAtTime(full, start);
        if (hold > 0) level.gain.setValueAtTime(full, start + risen + (length - risen) * Math.min(hold, 0.95));
        level.gain.exponentialRampToValueAtTime(0.001, end);
        const slide = pitch => {
            pitch.setValueAtTime(Math.min(Math.max(from * higher, 20), 20000), start);
            pitch.exponentialRampToValueAtTime(Math.min(Math.max(to * higher, 20), 20000), end);
        };
        // (Muffled a little less as it goes higher, or high notes would be lost)
        let into = level;
        if (muffle > 0) {
            into = audio.createBiquadFilter();
            into.type = 'lowpass';
            into.frequency.value = Math.min(muffle * Math.max(higher, 0.5), 20000);
            into.connect(level);
        }
        const voices = [];
        if (wave === 'noise') {
            const band = audio.createBiquadFilter();
            band.type = 'bandpass';
            band.Q.value = 0.8;
            slide(band.frequency);
            const hissing = noise();
            hissing.connect(band).connect(into);
            voices.push(hissing);
        } else {
            for (const apart of thick > 0 ? [-thick / 2, thick / 2] : [0]) {
                const tone = audio.createOscillator();
                tone.type = ['sine', 'square', 'sawtooth', 'triangle'].includes(wave) ? wave : 'sine';
                slide(tone.frequency);
                if (apart) tone.detune.setValueAtTime(apart, start);
                tone.connect(into);
                voices.push(tone);
            }
            if (wobble > 0) {
                const sway = audio.createOscillator();
                const much = audio.createGain();
                sway.frequency.value = 5.5;
                much.gain.value = wobble * 100;
                sway.connect(much);
                for (const tone of voices) much.connect(tone.detune);
                voices.push(sway);
            }
        }
        level.connect(out);
        if (far > 0) {
            const part = audio.createGain();
            part.gain.value = Math.min(far, 1);
            level.connect(part).connect(echo());
        }
        for (const voice of voices) {
            voice.start(start);
            voice.stop(end);
        }
    };
    const playSound = sound => {
        if (sound && wakeAudio()) playTone(sound);
    };
    /* Plays notes on their moments. `beat.zero` is when the game's time was 0 by the clock that sounds are played by, which
       never waits for a frame as messages do. It follows slowly, and starts over when the game stood still for a while. */
    const playNotes = ({ now, notes }, sounds, beat) => {
        if (!wakeAudio() || audio.state !== 'running') return;
        const zero = audio.currentTime - now - Math.min(audio.outputLatency || 0, 0.2);
        beat.zero = Math.abs(zero - (beat.zero ?? Infinity)) > 0.12 ? zero : beat.zero + (zero - beat.zero) * 0.02;
        for (const { sound, at, up, time, loud } of notes) {
            const start = beat.zero + at;
            // (One that's far too late is left out, rather than heard out of time)
            if (sounds?.[sound] && start > audio.currentTime - 0.15) playTone(sounds[sound], { start: Math.max(start, audio.currentTime), up, time: time ?? undefined, loud, to: mixer() });
        }
    };

    // Longer than any puzzle takes to make on a slow phone.
    const LONGEST_WAIT = 120000;
    const HOLD = 450;

    /* Plays a game made for Fabric Engine Web. `src` is the folder with its game.json and script.rhai, or call
       `playGame({ data, script, like })`, where `like` is the game of ours whose picture shows until Start.
       The game runs in a worker of its own, and this shows what's around it. */
    webui.define("app-game", {
        preload: 'icon toggle-icon app:favorite app:next-daily app:music',
        attr: ['src'],
        constructor() {
            const t = this;
            const find = selector => t.template.querySelector(selector);
            t._board = find('.board');
            t._status = find('[role="status"]');
            t._undo = find('[name="undo"]');
            t._reset = find('[name="reset"]');
            t._new = find('[name="new"]');
            t._another = find('[name="another"]');
            t._next = find('app-next-daily');
            t._tell = find('.tell');
            t._exit = find('[name="exit"]');
            t._today = find('[name="today"]');
            t._start = find('[name="start"]');
            t._showMe = find('[name="demo"]');
            t._songs = find('[name="songs"]');
            // (The panel is part of the page, so a game that fills the screen lets go of it first)
            t._songs.addEventListener('click', async () => {
                await t.setFull(false);
                webui.openSharedDrawer('Jukebox', '<app-jukebox></app-jukebox>');
            });
            t._preview = find('.board img');
            t._how = find('.how');
            t._marks = find('.marks');
            t._pause = find('[name="pause"]');
            t._which = find('.which span');
            t._score = find('.score');
            t._timer = find('[role="timer"]');
            t._levels = find('[name="level"]');
            t._sound = find('.sound');
            t._music = find('app-music');
            t._full = find('.full');
            t._favorite = find('app-favorite');
            t._shares = [...t.template.querySelectorAll('webui-share')];
            t._onEscape = ev => { if (ev.key === 'Escape' && !ev.defaultPrevented && !document.querySelector('dialog[open]')) t.setFull(false); };
            t._pads = new Map();
            t._onPad = () => t.watchPad();
            t._onHash = () => { if (location.hash.startsWith('#made=') && location.hash.slice(6) !== t._seen) t.open(true); };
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
            t._showMe.addEventListener('click', () => t.demo());
            t._pause.addEventListener('click', () => t.pause());
            for (const press of ['click', 'keydown']) t.addEventListener(press, () => { if (!t._sound.hidden && t._sound.value) wakeAudio(); });
            t._undo.addEventListener('click', () => t.send('undo'));
            t._reset.addEventListener('click', () => t.send('reset'));
            t._new.addEventListener('click', () => t.startOver());
            t._another.addEventListener('click', () => t.open(false, true));
            t._exit.addEventListener('click', () => webui.navigateTo('/'));
            t._onAgain = () => { if (t.isConnected) t.open(true); };
            document.addEventListener('daily-again', t._onAgain);
            t._today.addEventListener('click', () => t.open(true));
            t._full.addEventListener('change', () => t.setFull(t._full.value));
            // (The browser can leave full screen by itself, such as with Escape or a phone's Back)
            t.addEventListener('fullscreenchange', () => { if (!t.matches(':fullscreen')) t.setFull(false); });
            t._levels.addEventListener('change', () => {
                if (t._id) webui.setData(`session-level-${t._id}`, t._levels.selectedIndex);
                t.open(t._daily);
            });
            t._onVolume = () => { if (t._sound.value === !!webui.getData('session-game-quiet')) t._sound.value = !webui.getData('session-game-quiet'); };
            t._sound.value = !webui.getData('session-game-quiet');
            document.addEventListener('sound-volume', t._onVolume);
            t._sound.addEventListener('change', () => {
                webui.setData('session-game-quiet', !t._sound.value);
                // (Turned on with the volume at nothing, it would still be silent)
                if (t._sound.value && webui.getData('session-sound-volume') === 0) webui.setData('session-sound-volume', 1);
                document.dispatchEvent(new CustomEvent('sound-volume'));
            });
            document.addEventListener('visibilitychange', t._onVisibility);
            window.addEventListener('hashchange', t._onHash);
            window.addEventListener('gamepadconnected', t._onPad);
            t.watchPad();
            t.setAttribute('data-subscribe', 'session-user-role:setRole');
            t._sizes = new ResizeObserver(() => t.resize());
            t._sizes.observe(t._board);
            // Next Daily Challenge was pressed for this one, so it starts by itself, and fills the screen if the last one did.
            const next = webui.getData('app-start-daily');
            const wanted = !!next && next.id === t.getAttribute('src')?.split('/').pop();
            if (next) webui.setData('app-start-daily', null);
            if (wanted && next.full) t.setFull(true);
            t.open(true, wanted, wanted);
        },
        /* Signing in shows whether it's a favorite of the player's. */
        setRole() { document.dispatchEvent(new CustomEvent('favorites-load')); },
        disconnected() {
            const t = this;
            t.setFull(false);
            t._sizes?.disconnect();
            document.removeEventListener('visibilitychange', t._onVisibility);
            window.removeEventListener('hashchange', t._onHash);
            window.removeEventListener('gamepadconnected', t._onPad);
            document.removeEventListener('daily-again', t._onAgain);
            document.removeEventListener('sound-volume', t._onVolume);
            t.keep();
            t.runTimer();
            t.playMusic(false);
            // (Moving the element disconnects it for a moment too, so only stop the game if it stays away)
            clearTimeout(t._leaving);
            t._leaving = setTimeout(() => {
                if (t.isConnected) return;
                t.stop();
                t.playMusic(false, '');
            }, 1000);
        },
        reconnected() {
            const t = this;
            clearTimeout(t._leaving);
            t._sizes?.observe(t._board);
            document.addEventListener('visibilitychange', t._onVisibility);
            window.addEventListener('hashchange', t._onHash);
            window.addEventListener('gamepadconnected', t._onPad);
            document.addEventListener('daily-again', t._onAgain);
            document.addEventListener('sound-volume', t._onVolume);
            t._onVolume();
            t.watchPad();
            if (!t._worker && t._game) t.open(t._daily);
            t.playMusic(t.hasAttribute('started'));
            t.runTimer();
        },
        /* Plays a game that isn't in a folder, such as one being made. */
        playGame(game) {
            this._given = game;
            return this.open(true);
        },
        playSound(sound) { playSound(sound); },
        /* The game's own song, if it has one and music is on (app-music plays it). It goes on after the end of a game, and
           waits while the game does. */
        playMusic(playing, song = this._game?.music || '') {
            document.dispatchEvent(new CustomEvent('music', { detail: { by: this, song, playing, moment: this._moment } }));
        },
        playNotes(music, sounds) { playNotes(music, sounds, this._beat ??= {}); },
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
            worker.postMessage({ act: 'canvas', canvas: offscreen, pictures }, [offscreen]);
            t.send('font', { css: `${webui.cdnRoot}fonts/nunito.min.css` });
            t.resize(true);
        },
        listen(canvas) {
            const t = this;
            const point = (phase, ev) => {
                // (Where a press lands goes by the size the game last heard of)
                t.resize();
                const box = canvas.getBoundingClientRect();
                t.send('pointer', { phase, finger: ev.isPrimary ? 0 : ev.pointerId, x: (ev.clientX - box.left) / box.width, y: (ev.clientY - box.top) / box.height });
            };
            const letGo = () => clearTimeout(t._holding);
            t._fingers = new Set();
            // A swipe scrolls the page, except where the game needs it for dragging something.
            canvas.addEventListener('touchstart', ev => {
                if (!ev.cancelable || !t._ready) return;
                const box = canvas.getBoundingClientRect();
                const [x, y] = [(ev.changedTouches[0].clientX - box.left) / box.width, (ev.changedTouches[0].clientY - box.top) / box.width];
                if (t._last?.grabs?.some(([left, top, w, h]) => x >= left && x < left + w && y >= top && y < top + h)) ev.preventDefault();
            }, { passive: false });
            canvas.addEventListener('pointerdown', ev => {
                if (ev.button !== 0) return;
                canvas.setPointerCapture(ev.pointerId);
                // More fingers press buttons while the first does something else, such as steer.
                if (!ev.isPrimary) {
                    t._fingers.add(ev.pointerId);
                    point('down', ev);
                    return;
                }
                t._keys = false;
                t._downAt = [ev.clientX, ev.clientY];
                point('down', ev);
                letGo();
                t._holding = setTimeout(() => point('long', ev), HOLD);
            });
            canvas.addEventListener('pointermove', ev => {
                if (t._fingers.has(ev.pointerId)) point('move', ev);
                if (!ev.isPrimary || !ev.buttons || !t._downAt) return;
                if (Math.hypot(ev.clientX - t._downAt[0], ev.clientY - t._downAt[1]) > 10) letGo();
                point('move', ev);
            });
            const leave = (phase, ev) => {
                if (t._fingers.delete(ev.pointerId)) point(phase, ev);
                if (!ev.isPrimary) return;
                letGo();
                if (phase === 'cancel' || ev.button === 0) point(phase, ev);
            };
            canvas.addEventListener('pointerup', ev => leave('up', ev));
            canvas.addEventListener('pointercancel', ev => leave('cancel', ev));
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
                t.send('key', { key: keyOf(ev) });
            });
            canvas.addEventListener('keyup', ev => t.send('keyUp', { key: keyOf(ev) }));
            canvas.addEventListener('focus', () => t.send('focus', { on: canvas.matches(':focus-visible') }));
            canvas.addEventListener('blur', () => t.send('focus', { on: false }));
        },
        /* Follows controllers for as long as there is one. The browser only tells what's pressed when asked. */
        watchPad() {
            const t = this;
            if (t._watching || !t.isConnected || !padThere()) return;
            t._watching = true;
            const look = now => {
                t._watching = t.isConnected && padThere();
                t.usePad(t._watching && t._board.clientWidth && !document.querySelector('dialog[open]') ? padPressed(t._game?.two_pads) : new Set(), now);
                if (t._watching) requestAnimationFrame(look);
                // (A controller that ran out of power leaves nobody steering)
                else if (t._last?.moving) t.pause();
            };
            requestAnimationFrame(look);
        },
        /* Presses and lets go of what changed since last time. `_pads` has the key each button is holding, and when it's
           next repeated. */
        usePad(pressed, now) {
            const t = this;
            for (const [button, { key }] of t._pads) {
                if (pressed.has(button)) continue;
                t._pads.delete(button);
                if (key) t.send('keyUp', { key });
            }
            for (const button of pressed) {
                const held = t._pads.get(button);
                if (!held) t._pads.set(button, { key: t.pressPad(button), next: now + 400 });
                else if (held.key && t._ready && WAYS.includes(button.replace(SECOND, '')) && now >= held.next) {
                    held.next = now + 90;
                    t.send('key', { key: held.key });
                }
            }
        },
        /* What a controller's button does. Gives the key it holds down, if it's one. */
        pressPad(pressed) {
            const t = this;
            const second = pressed.startsWith(SECOND);
            const button = second ? pressed.slice(SECOND.length) : pressed;
            if (button === 'select') {
                t.setFull(!t.hasAttribute('full'));
                return '';
            }
            if (!t._ready) {
                const way = { left: -1, right: 1 }[button];
                if (way && !t._levels.parentElement.hidden && !t.hasAttribute('started')) {
                    const to = t._levels.selectedIndex + way;
                    if (to < 0 || to >= t._levels.options.length) return '';
                    t._levels.selectedIndex = to;
                    t._levels.dispatchEvent(new Event('change'));
                } else if (['a', 'start'].includes(button)) {
                    // (A solved daily puzzle stays in sight, with its button under it)
                    if (t.hasAttribute('finished') && !t._again) t._another.click();
                    else if (t.hasAttribute('started') && !t._again) t.startOver();
                    else t._start.click();
                }
                return '';
            }
            if (button === 'start') {
                t.pause();
                return '';
            }
            const own = { ...PAD_KEYS, ...t._game?.pad }[button];
            if (own === 'undo') {
                if (!t._undo.hidden && !t._undo.disabled) t._undo.click();
                return '';
            }
            if (!own) return '';
            const key = second ? SECOND + own : own;
            t._keys = true;
            t.send('key', { key });
            return key;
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
                    failed(new Error('The game took too long to answer.'));
                    t.stop();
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
            } else if (data.picture) {
                pictures[data.picture] = data.dots;
            } else if (data.status) {
                t.show(data.status);
            }
        },
        /* Opens a new game. One that would lose what was built up over many visits asks first. */
        startOver() {
            const t = this;
            const warning = t._game?.start_over;
            const kept = warning && t._saveAs && (t.hasAttribute('started') || webui.getData(t._saveAs)?.board);
            if (!kept) return t.open(false);
            if (t._ready) t.pause();
            webui.dialog.confirm(webui.escapeHtml(warning), () => { t.open(false); }).catch(() => { });
        },
        /* Gets a game ready behind its Start button. Nothing of it shows, and no time counts, until Start is pressed.
           `daily` is the one everyone gets today, for games that have one. `today` goes straight to it in a game that keeps its
           own, past its first screen. */
        async open(daily, begin, today) {
            const t = this;
            const src = t.getAttribute('src');
            if (!src && !t._given) return;
            const load = ++t._load;
            t.keep();
            t.showPreview(t._given ? t._given.like : src.split('/').pop());
            t._ready = false;
            t.runTimer();
            t._moment = {};
            t.playMusic(false);
            t._paused = t._again = t._demo = false;
            t._showMe.disabled = true;
            t._showMe.innerText = 'Demo';
            t._start.after(t._showMe);
            t._told = t._made = '';
            for (const flag of ['started', 'finished', 'over', 'won', 'demo', 'daily-over']) t.removeAttribute(flag);
            t._next.hidden = true;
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
                // (A game being made in the Creator has nobody's favorites)
                t._favorite.setAttribute('game', t._id);
                t.offerShare(`Play ${game.name} free in your browser`);
                const level = Math.max(t._levels.selectedIndex, 0);
                t._daily = game.daily !== false && daily;
                // The daily puzzle keeps its board and time across visits, so opening the page again is no fresh start.
                // So does a game that asks to be kept, until New Game is pressed.
                const name = level ? `${t._id}-${level + 1}` : t._id;
                const keeps = game.daily === false && game.keep === true;
                t._saveAs = !t._id ? '' : t._daily ? `session-daily-${name}` : keeps ? `session-keep-${name}` : '';
                t._bestAs = t._id ? `session-best-${name}` : '';
                let saved = t._saveAs ? webui.getData(t._saveAs) : null;
                if (keeps && daily && saved?.solved && game.whole) {
                    const board = await t.giveBack({ data, script, level, seed: saved.seed, words }).catch(error => {
                        console.error('app-game', error);
                        return '';
                    });
                    if (load !== t._load) return;
                    if (board) webui.setData(t._saveAs, saved = { seed: saved.seed, played: saved.played, solved: false, board });
                    else {
                        // A new game then, in a new worker. What was kept stays until it's played, so the next visit tries again
                        t.stop();
                        saved = null;
                    }
                }
                const goOn = keeps && daily && saved?.board && !saved.solved;
                const seed = t._daily ? todaysSeed() : goOn ? saved.seed : randomSeed();
                const kept = saved?.seed === seed ? saved : null;
                t.wake();
                const shown = await t.ask('open', { data, script, level, seed, words, saved: kept?.solved ? '' : kept?.board, made: daily ? t.madeHere() : '', today: !!today });
                if (load !== t._load) return;
                t._which.innerText = game.daily === false ? '' : t._daily
                    ? `Daily ${kindOf(game)} for ${new Date().toLocaleDateString(undefined, { month: 'long', day: 'numeric' })}`
                    : `Extra ${kindOf(game)}`;
                t._today.hidden = game.daily === false || t._daily;
                t._seed = seed;
                t._played = kept?.played || 0;
                t._solvedBefore = !!kept?.solved;
                t.offer(shown ? 'Watch' : t._solvedBefore ? 'Play Again' : t._played ? 'Continue' : 'Start');
                t._start.disabled = t._showMe.disabled = false;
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
        /* Some kept games used to end once everything was done, and now go on. Only that they had been finished was kept, not
           what was in them, so whoever finished one gets it back as `whole` in its game.json says, over a new game's start. */
        async giveBack(game) {
            this.wake();
            await this.ask('open', { ...game, saved: '' });
            const board = JSON.parse(await this.ask('save'));
            Object.assign(board.state, this._game.whole);
            const whole = JSON.stringify(board);
            // (Only one that opens is given back)
            await this.ask('open', { ...game, saved: whole });
            return whole;
        },
        /* What somebody made in this game and sent in its address, such as a track. It's shown once, so New Game and coming
           back from another game are the player's own. The part after # never reaches a server. */
        madeHere() {
            const t = this;
            const made = t._id && location.hash.match(/^#made=([\w-]{1,2000})$/)?.[1] || '';
            if (!made || made === t._seen) return '';
            t._seen = made;
            return made;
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
            t._new.lastElementChild.innerText = `New ${kindOf(game) === 'puzzle' ? 'Puzzle' : 'Game'}`;
            t._today.lastElementChild.innerText = `Daily ${kindOf(game) === 'puzzle' ? 'Puzzle' : 'Game'}`;
            t._sound.hidden = !Object.keys(game.sounds || {}).length;
            t._music.hidden = !game.music || game.music === 'none';
            t._songs.hidden = game.music === 'none';
            t._showMe.hidden = !game.demo;
            if (key !== t._setUpFor) {
                t._setUpFor = key;
                const levels = game.levels || [];
                t._levels.replaceChildren(...levels.map((level, i) => webui.create('option', { value: `${i}`, text: level.name || `Level ${i + 1}` })));
                t._levels.parentElement.hidden = levels.length < 2;
                const chosen = t._id ? webui.getData(`session-level-${t._id}`) || 0 : 0;
                t._levels.selectedIndex = Math.min(chosen, levels.length - 1);
            }
        },
        /* Shows how the game stands, after anything that changes it. */
        show(status) {
            const t = this;
            const game = t._game;
            const started = t.hasAttribute('started');
            t._last = status;
            if (!status.finished) t.toggleAttribute('drags', status.grabs.some(([, , w, h]) => w > 0.8 && h > 0.5));
            if (!t._sound.hidden && t._sound.value) {
                for (const name of status.sounds) playSound(game.sounds[name]);
                if (status.music) t.playNotes(status.music, game.sounds);
            }
            if (status.moment) {
                t._moment = status.moment;
                if (started) t.playMusic(true);
            }
            t._undo.disabled = t._reset.disabled = !status.undo || !started;
            t._pause.disabled = !t._ready;
            t._pause.hidden = !!t._demo || t.hasAttribute('over');
            const best = t._bestAs ? webui.getData(t._bestAs) || 0 : 0;
            const score = status.score ?? null;
            t._score.innerText = [status.status, score === null ? '' : `Score ${score}`, score !== null && best ? `Best ${best}` : ''].filter(part => part).join(' · ');
            t.toggleAttribute('finished', status.finished && started && !t._demo);
            // A game that goes on, such as one with a word for each day, can have a result to share without coming to an end.
            t.toggleAttribute('tells', !!status.share && started && !t._demo);
            if (!t._demo && (status.share !== t._told || (status.link || '') !== t._made)) {
                t._told = status.share;
                t._made = status.link || '';
                t.offerShare(status.share || `Play ${game.name} free in your browser`);
            }
            if (!started) return;
            // (A game that keeps its own challenge of the day goes on after it, so its script says when it's over)
            t.dailyOver(!t._demo && (status.today_over || (status.finished && !!t._daily)));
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
            t._how.innerText = result;
            const marks = [];
            if (status.won && timed) marks.push(['Time', timeText(t._played)]);
            if (score !== null) marks.push(['Score', `${score}`], score > best && best ? ['New best!', '\u2605'] : ['Best', `${Math.max(score, best)}`]);
            t._marks.replaceChildren(...marks.map(([name, value]) => {
                const mark = webui.create('div');
                mark.append(webui.create('b', { text: value }), webui.create('span', { text: name }));
                return mark;
            }));
            t.toggleAttribute('won', status.won);
            if (status.won && timed) result += ` Your time: ${timeText(t._played)}.`;
            if (score !== null && score > best) {
                webui.setData(t._bestAs || 'app-best', score);
                if (best) result += ' That\'s your best yet!';
            }
            const what = t._daily ? `today's ${game.name}` : game.name;
            t.offerShare(status.share ? status.share : score !== null ? `I scored ${score} in ${what}. Can you beat it?`
                : status.won && timed ? `I finished ${what} in ${timeText(t._played)}. Can you beat it?`
                    : status.won ? `I finished ${what}. Can you?` : `${game.name} beat me this time. Can you do better?`);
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
        /* Whether today's challenge has just been finished, when there's the next one to go to, or the way out. */
        dailyOver(over) {
            const t = this;
            if (over === t.hasAttribute('daily-over')) return;
            t.toggleAttribute('daily-over', over);
            // (A game being made in the Creator has no others around it)
            t._next.hidden = !over || !t._id;
            if (over && t._id) document.dispatchEvent(new CustomEvent('daily-done', { detail: { id: t._id } }));
            // (What to do next comes under the board, which can be past the end of a phone's screen. Scrolled smoothly, it stopped partway)
            if (over && t.hasAttribute('started') && !t.hasAttribute('full')) requestAnimationFrame(() => requestAnimationFrame(() => {
                t._tell.scrollIntoView?.({ block: 'nearest' });
            }));
        },
        /* What the Share buttons send: the game, or how it went. A game being made in the Creator has no page to share. */
        offerShare(words) {
            const t = this;
            for (const share of t._shares) {
                share.hidden = !t._id;
                if (!t._id) continue;
                for (const [name, value] of [['url', `/games/${t._id}${t._made ? `#made=${t._made}` : ''}`], ['heading', t._game.name], ['text', words]]) share.setAttribute(name, value);
                share.getPicture = () => sharePicture(t._id, t._game.name, words);
            }
        },
        /* Shows the game and starts the timer. A daily puzzle already solved keeps its first time. */
        begin() {
            const t = this;
            if (!t._worker || t._start.disabled) return;
            t.setAttribute('started', '');
            t._paused = false;
            t._ready = true;
            t.send('play', { on: true, fine: !!navigator.webdriver, calm: webui.reducedMotion ?? !!window.matchMedia?.('(prefers-reduced-motion: reduce)').matches });
            t.say('');
            t.show(t._last);
            t.playMusic(true);
            t.runTimer();
            t._canvas.focus({ preventScroll: true });
            t.showAll();
            t.tell('begin', { solved: t._solvedBefore });
            if (t._id) webui.setData('session-recent-games', [t._id, ...[...webui.getData('session-recent-games') || []].filter(id => id !== t._id)].slice(0, 8));
        },
        /* Has the game play itself, for somebody to watch. It isn't the player's go: nothing is timed, saved, or sent
           anywhere. Pressed again, it gets a new game ready. */
        demo() {
            const t = this;
            // (Back to the player's own board, in a game that keeps one)
            if (t._demo) return t.open(t._daily || (t._game.daily === false && t._game.keep === true));
            if (!t._worker || t._showMe.disabled) return;
            t._demo = true;
            t.setAttribute('started', '');
            t.setAttribute('demo', '');
            // (In full screen, where the buttons are small, only its first word shows)
            t._showMe.replaceChildren('Stop ', webui.create('span', { text: 'Demo' }));
            // Off the board, which is what's being watched, and in the place of Pause, which has nothing to do then. It
            // isn't the player's game, so no day, time, or sharing of it either.
            t._pause.hidden = true;
            // (Nothing to take back either, and without them the bar stays one row)
            t._undo.hidden = t._reset.hidden = true;
            t._pause.before(t._showMe);
            t._which.innerText = 'Demo';
            t._timer.hidden = true;
            for (const share of t._shares) share.hidden = true;
            t.send('demo', { on: true });
            t.send('play', { on: true, fine: !!navigator.webdriver, calm: webui.reducedMotion ?? !!window.matchMedia?.('(prefers-reduced-motion: reduce)').matches });
            t.say('Watching a demo');
            t.show(t._last);
            t.playMusic(true);
            t.showAll();
        },
        /* Scrolls just enough for the whole board to be seen, once the buttons around it have changed: on a phone, a tall
           one's last button would be below the fold. */
        showAll() {
            requestAnimationFrame(() => this._canvas?.scrollIntoView?.({ block: 'nearest' }));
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
            t.playMusic(false);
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
        /* Fills the screen with the game and one bar of its buttons. Where the browser has no full screen for this, as on
           iPhones, it fills the window instead. */
        async setFull(on) {
            const t = this;
            if (on === t.hasAttribute('full')) return;
            t.toggleAttribute('full', on);
            if (t._full.value !== on) t._full.value = on;
            if (on) {
                if (document.fullscreenEnabled && t.requestFullscreen) {
                    try {
                        await t.requestFullscreen({ navigationUI: 'hide' });
                        if (!t.hasAttribute('full')) document.exitFullscreen().catch(() => { });
                        return;
                    } catch { /* fills the window instead */ }
                    if (!t.hasAttribute('full')) return;
                }
                t.setAttribute('popover', 'manual');
                t.showPopover?.();
                document.addEventListener('keydown', t._onEscape);
                return;
            }
            document.removeEventListener('keydown', t._onEscape);
            if (t.matches(':fullscreen')) document.exitFullscreen().catch(() => { });
            t.removeAttribute('popover');
        },
        /* Tells the game how many pixels it has to draw with. */
        resize(always) {
            const t = this;
            const { clientWidth, clientHeight } = t._board;
            // Sharper than two pixels a point can't be seen, and costs a phone its battery.
            // Neither can more than about four million pixels in all, on a large screen.
            const sharp = Math.min(devicePixelRatio || 1, 2, Math.sqrt(4e6 / (clientWidth * clientHeight || 1)));
            const [width, height] = [Math.round(clientWidth * sharp), Math.round(clientHeight * sharp)];
            if (!width || !height || (!always && width === t._width && height === t._height)) return;
            [t._width, t._height] = [width, height];
            t.send('size', { width, height });
        },
        shadowTemplate: `
<div class="bars">
<div class="bar">
<button name="pause" type="button" disabled><webui-icon icon="pause"></webui-icon><span>Pause</span></button>
<button name="undo" type="button" disabled><webui-icon icon="undo"></webui-icon><span>Undo</span></button>
<button name="reset" type="button" disabled><webui-icon icon="refresh"></webui-icon><span>Reset</span></button>
<button name="new" type="button"><webui-icon icon="plus"></webui-icon><span>New Puzzle</span></button>
<button name="today" type="button" hidden><webui-icon icon="calendar"></webui-icon><span>Daily Puzzle</span></button>
</div>
<div class="bar choices">
<label hidden><span>Level</span><select name="level"></select></label>
<webui-toggle-icon class="sound" hidden icon-on="volume" icon-off="volume-xmark" title-on="Turn sound off" title-off="Turn sound on"></webui-toggle-icon>
<app-music hidden></app-music>
<app-favorite></app-favorite>
<webui-share class="share" compact hidden></webui-share>
<webui-toggle-icon class="full" icon-on="compress" icon-off="expand" title-on="Leave full screen" title-off="Play in full screen"></webui-toggle-icon>
</div>
</div>
<div class="info">
<p class="which"><span></span> <b role="timer" aria-label="Time played">0:00</b></p>
<p class="score"></p>
</div>
<div class="place">
<div class="board">
<img alt="" hidden>
<div class="sheet">
<div class="ending" aria-hidden="true">
<svg viewBox="0 0 100 92" width="92" height="85">
<defs><linearGradient id="body" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ff7a70"/><stop offset="1" stop-color="#d3202a"/></linearGradient></defs>
<path fill="url(#body)" fill-opacity="0.9" d="M50 3C22 3 14 30 13 52c-.6 12-9 18-9 27 0 8 10 10 18 7 7-3 10 4 18 4s9-5 15-5 9 5 16 4 8-6 15-4 11 0 10-8-8-13-9-25C86 28 77 3 50 3z"/>
<path fill="#fff" fill-opacity="0.65" d="M27 27c3-9 8-13 14-15 3-1 4 3 1 4-5 3-8 6-10 12-2 4-6 3-5-1z"/>
<g class="glad"><g class="eyes"><circle cx="37" cy="40" r="10" fill="#fff"/><circle cx="63" cy="40" r="10" fill="#fff"/><circle cx="38" cy="41" r="5.6" fill="#241a26"/><circle cx="62" cy="41" r="5.6" fill="#241a26"/><circle cx="36" cy="38.5" r="2" fill="#fff"/><circle cx="60" cy="38.5" r="2" fill="#fff"/></g><path fill="#5a0f1c" d="M36 57h28c0 9-6 15-14 15s-14-6-14-15z"/><path fill="#ff8d92" d="M42 69c4-5 12-5 16 0-4 4-12 4-16 0z"/></g>
<g class="sorry" fill="none" stroke="#241a26" stroke-width="4" stroke-linecap="round"><path d="M31 35l11 10M42 35L31 45M58 35l11 10M69 35L58 45M39 65c4-6 7 3 11-1s7 4 11-1"/></g>
</svg>
<p class="how"></p>
<div class="marks"></div>
</div>
<button name="start" type="button" disabled>Start</button>
<button name="demo" type="button" hidden disabled>Demo</button>
<button name="songs" type="button"><webui-icon icon="music"></webui-icon> Jukebox</button>
</div>
</div>
</div>
<p role="status"></p>
<div class="tell"><app-next-daily hidden></app-next-daily><button name="another" type="button">Play Another</button><button name="exit" type="button">Exit</button><webui-share label="Share Your Result" hidden></webui-share></div>
<style type="text/css">
:host { display:block; width:100%; max-width:680px; margin:0 auto; }
/* (The board fits the window's height, and the buttons over it have the whole width, so they keep to one line) */
.place { max-width:clamp(260px, calc((100vh - 300px) * var(--ratio, 1)), 600px); margin:0 auto; }
@media (min-width:740px) { .place { max-width:clamp(260px, calc((100vh - 250px) * var(--ratio, 1)), 600px); } }
.choices label { display:flex; align-items:center; gap:6px; flex:1 1 0; min-width:0; }
.choices select { flex:1; min-width:0; text-overflow:ellipsis; }
.bar { display:flex; flex-wrap:wrap; gap:8px; align-items:center; margin-bottom:8px; }
.bars { display:flex; flex-wrap:wrap; gap:0 8px; justify-content:space-between; }
/* (Level gives way before anything moves to a line of its own, and never stretches across one) */
.choices { flex-wrap:nowrap; gap:2px; justify-content:flex-end; flex:1 1 400px; min-width:0; }
.choices label { margin-right:6px; }
.choices select { max-width:300px; }
.choices > :not(label) { flex:none; }
/* On a phone the switches sit closer, and the menu says by itself what it is, so it keeps room for its text. */
@media (max-width:480px) {
/* (With larger text the menu gets a row of its own, rather than being squeezed to nothing) */
.choices { --toggle-icon-padding:3px; --favorite-padding:3px; flex-wrap:wrap; }
.choices label { flex:1 1 6em; min-width:6em; max-width:300px; }
.choices label span { position:absolute; width:1px; height:1px; overflow:hidden; clip-path:inset(50%); white-space:nowrap; }
}
/* On a phone held sideways there's little height, so it all goes in one row where it fits. */
@media (max-height:500px) and (min-width:780px) {
:host(:not([full])) .bars { margin-inline:-40px; }
.choices { --toggle-icon-padding:3px; --favorite-padding:3px; flex-basis:330px; }
.choices label { min-width:6em; }
.choices label span { position:absolute; width:1px; height:1px; overflow:hidden; clip-path:inset(50%); white-space:nowrap; }
}
.choices:has(label[hidden]) { flex-basis:auto; }
.bar webui-icon { display:none; }
button, select { font:inherit; min-height:44px; padding:0 14px; border:0; border-radius:var(--corners, 8px); background:var(--color-button, #0b78ce); color:var(--color-button-offset, #fff); cursor:pointer; }
select { appearance:none; -webkit-appearance:none; cursor:pointer; background-image:linear-gradient(45deg, transparent 50%, currentColor 50%), linear-gradient(135deg, currentColor 50%, transparent 50%); background-position:right calc(0.6em + 5px) center, right 0.6em center; background-size:5px 5px; background-repeat:no-repeat; padding-right:calc(1.2em + 10px); }
select option { color:#000; background-color:#fff; }
[hidden] { display:none !important; }
button { border-radius:14px; font-weight:bold; text-shadow:0 1px 1px rgb(0 0 0 / 35%); background-image:linear-gradient(rgb(255 255 255 / 24%), rgb(255 255 255 / 6%) 48%, transparent 52%); box-shadow:inset 0 1px 0 rgb(255 255 255 / 35%), 0 3px 0 color-mix(in srgb, var(--color-button, #0b78ce) 62%, #000), 0 5px 8px rgb(0 0 0 / 25%); transition:transform 0.08s, box-shadow 0.08s, filter 0.15s; }
select { border-radius:14px; }
button:active:not(:disabled) { transform:translateY(3px); box-shadow:inset 0 1px 0 rgb(255 255 255 / 25%), 0 0 0 color-mix(in srgb, var(--color-button, #0b78ce) 62%, #000), 0 1px 3px rgb(0 0 0 / 25%); }
@media (hover:hover) { button:hover:not(:disabled) { filter:brightness(1.12); } }
button:disabled { opacity:0.5; cursor:default; }
webui-toggle-icon { font-size:1.4em; }
.tell webui-share::part(button) { border-radius:14px; }
/* (As quiet as the buttons on either side of it) */
.share::part(button) { font-size:1.4em; color:inherit; background:none; }
.tell { display:none; margin:8px 0; scroll-margin-block:16px; }
:host([finished]) .tell, :host([tells]) .tell, :host([daily-over]) .tell { display:flex; flex-wrap:wrap; gap:8px; align-items:center; justify-content:center; }
/* (A game that ended with a card has its button there) */
:host(:not([finished])) [name="another"], :host([over]) [name="another"], :host(:not([daily-over])) [name="exit"] { display:none; }
.board { position:relative; display:grid; place-items:center; aspect-ratio:var(--ratio, 1); border-radius:var(--corners, 8px); background:var(--color-shade, rgba(125, 125, 125, 0.2)); }
.board > * { grid-area:1 / 1; }
/* Room beside a board that's dragged on, so a thumb always has somewhere to scroll the page from. */
@media (pointer:coarse) { :host([drags]) .board { margin-inline:28px; } }
[name="start"] { pointer-events:auto; min-width:170px; min-height:62px; font-size:1.5em; border-radius:22px; }
/* (A ring of light goes out from it, and the button itself holds still to be pressed) */
[name="start"] { position:relative; }
.sheet [name="demo"] { pointer-events:auto; min-width:120px; min-height:44px; margin-top:14px; font-size:1.1em; }
:host([started]:not([demo])) [name="demo"] { visibility:hidden; }
/* (Only while the game waits, so it's never in the way of playing) */
.sheet [name="songs"]:not([hidden]) { display:flex; align-items:center; justify-content:center; gap:8px; pointer-events:auto; min-width:120px; min-height:44px; font-size:1.1em; }
:host(:not([resume])) .sheet [name="songs"]:not([hidden]), :host([started]) .sheet [name="songs"]:not([hidden]), :host([over]) .sheet [name="songs"]:not([hidden]) { display:none; }
:host([demo]) [name="start"] { display:none; }
[name="start"]::after { content:""; position:absolute; inset:0; border:3px solid #fff; border-radius:inherit; opacity:0; pointer-events:none; }
.board img { position:absolute; inset:0; width:100%; height:100%; object-fit:cover; clip-path:inset(0 round var(--corners, 8px)); }
:host([resume]) .board img { filter:blur(10px); }
:host([started]) .board img, :host([started]:not([over])) [name="start"], :host(:not([started])) canvas { visibility:hidden; }
canvas { position:absolute; inset:0; display:block; width:100%; height:100%; border-radius:var(--corners, 8px); touch-action:pan-y pinch-zoom; user-select:none; -webkit-user-select:none; -webkit-touch-callout:none; }
button:focus-visible, select:focus-visible, canvas:focus-visible { outline:var(--focus-outline, 3px solid currentColor); outline-offset:var(--focus-offset, 2px); }
p { min-height:1.5em; margin:8px 0; text-align:center; }
p.score:empty, .which:has(span:empty):has([hidden]) { display:none; }
/* Full screen: one bar for every button, then the board as large as fits. */
:host([full]) .tell { margin:0; }
:host([full]) { position:fixed; inset:0; z-index:99999; box-sizing:border-box; width:100%; max-width:none; height:100%; max-height:none; margin:0; border:0; overflow:hidden;
display:grid; grid-template:auto auto minmax(0, 1fr) auto auto / minmax(0, 1fr); gap:4px;
padding:max(6px, env(safe-area-inset-top)) max(6px, env(safe-area-inset-right)) max(6px, env(safe-area-inset-bottom)) max(6px, env(safe-area-inset-left));
color:var(--color-background-offset, #fff); background:var(--color-background, #333); }
:host([full])::backdrop { background:var(--color-background, #333); }
:host([full]) .bars { gap:6px; align-items:center; }
:host([full]) .choices { flex:none; }
:host([full]) .bar { flex-wrap:nowrap; gap:6px; margin:0; }
:host([full]) .bar button { display:grid; place-items:center; width:44px; padding:0; font-size:1.2em; }
:host([full]) .bar [name="demo"] { width:auto; padding:0 12px; font-size:1em; }
:host([full]) .bar button webui-icon { display:inline-block; }
:host([full]) .bar button span { position:absolute; width:1px; height:1px; overflow:hidden; clip-path:inset(50%); white-space:nowrap; }
:host([full][started]) .choices label { display:none; }
:host([full]) .info { display:flex; flex-wrap:wrap; gap:0 16px; justify-content:center; }
:host([full]) p { margin:0; }
:host([full]) .place { max-width:none; width:100%; margin:0; container-type:size; display:grid; place-items:center; min-height:0; }
:host([full]) .board { width:100%; height:100%; aspect-ratio:auto; margin-inline:0; }
:host([full]) .board img { inset:auto; width:min(100cqw, 100cqh * var(--ratio, 1)); height:auto; aspect-ratio:var(--ratio, 1); }
:host([full]) canvas { touch-action:none; }
/* On a phone on its side, the bar goes beside the board. */
@media (orientation:landscape) and (max-height:560px) {
:host([full]) { grid-template:auto auto minmax(0, 1fr) auto / 7.25rem minmax(0, 1fr); }
:host([full]) .bar { flex-wrap:wrap; }
/* (Or the last switches would lie under the board, the one that leaves full screen too) */
:host([full]) .choices { flex:0 1 auto; max-width:100%; justify-content:flex-start; }
:host([full]) .info { flex-direction:column; align-items:center; }
:host([full]) .place { grid-area:1 / 2 / -1 / 3; }
:host([full]) [role="status"] { grid-area:3 / 1; overflow:auto; }
/* (Once it's over, how it ended and what to do next stand under the board, where there's room for them) */
:host([full]:is([finished], [daily-over])) { grid-template:auto minmax(0, 1fr) auto auto / 7.25rem minmax(0, 1fr); }
:host([full]:is([finished], [daily-over])) .bars { grid-area:1 / 1 / -1 / 2; align-self:start; }
:host([full]:is([finished], [daily-over])) .info, :host([full]:is([finished], [daily-over])) .bar button:disabled { display:none; }
:host([full]:is([finished], [daily-over])) .place { grid-area:1 / 2 / 3 / 3; }
:host([full]:is([finished], [daily-over])) [role="status"] { grid-area:3 / 2; justify-self:center; padding:4px 14px; font-size:1em; }
:host([full]:is([finished], [daily-over])) .tell { grid-area:4 / 2; }
}
/* How it ended. A solved puzzle stays in sight with a banner under it, and any other end gets a card over its board. */
/* (Presses go through it to the board, except on its button) */
.sheet { pointer-events:none; z-index:1; display:grid; justify-items:center; gap:12px; box-sizing:border-box; max-width:calc(100% - 24px); }
.ending { display:none; }
:host([finished]) [role="status"] { padding:10px 16px; border-radius:var(--corners, 8px); font-weight:bold; font-size:1.2em; color:var(--color-success-offset, #fff); background:linear-gradient(rgb(255 255 255 / 18%), transparent 55%), var(--color-success, #19890d); box-shadow:0 3px 0 rgb(0 0 0 / 35%); animation:pop 0.45s cubic-bezier(0.3, 1.6, 0.5, 1) both; }
:host([over]) [role="status"] { position:absolute; width:1px; height:1px; min-height:0; margin:0; padding:0; overflow:hidden; clip-path:inset(50%); white-space:nowrap; }
:host([over]) .sheet { width:min(340px, 100% - 24px); padding:16px 18px 20px; border:2px solid rgb(255 255 255 / 45%); border-radius:26px; color:#fff; background:linear-gradient(rgb(255 255 255 / 16%), transparent 40%), rgb(38 30 48 / 88%); box-shadow:0 10px 34px rgb(0 0 0 / 45%), inset 0 -5px 0 rgb(0 0 0 / 25%); animation:pop 0.5s 0.6s cubic-bezier(0.3, 1.5, 0.5, 1) both; }
:host([over]) .ending { display:grid; justify-items:center; gap:10px; }
.ending svg { margin-top:-52px; overflow:visible; filter:drop-shadow(0 5px 5px rgb(0 0 0 / 35%)); transform-origin:50% 100%; }
.ending .how { min-height:0; margin:0; font-size:1.3em; font-weight:bold; line-height:1.25; text-wrap:balance; }
.marks { display:flex; flex-wrap:wrap; justify-content:center; gap:8px; }
.marks:empty { display:none; }
.marks div { display:grid; justify-items:center; min-width:76px; padding:6px 10px; border-radius:14px; background:rgb(255 255 255 / 14%); }
.marks b { font-size:1.5em; line-height:1.2; }
.marks span { font-size:0.85em; opacity:0.85; }
:host([won]) .sorry, :host(:not([won])) .glad { display:none; }
@keyframes pop { from { visibility:hidden; opacity:0; transform:scale(0.6) translateY(24px); } }
@keyframes hop { 0%, 40%, 100% { transform:none; } 8% { transform:scale(1.12, 0.86); } 20% { transform:translateY(-12px) scale(0.93, 1.09); } 32% { transform:scale(1.08, 0.92); } }
@keyframes breathe { from { opacity:0.8; transform:none; } to { opacity:0; transform:scale(1.14, 1.32); } }
@keyframes droop { from { transform:rotate(-4deg) scale(1.04, 0.95); } to { transform:rotate(4deg) scale(0.99, 1.01); } }
@keyframes blink { 0%, 94%, 100% { transform:none; } 97% { transform:scaleY(0.08); } }
@media (prefers-reduced-motion:no-preference) {
:host([over][won]) .ending svg { animation:hop 1.8s 1.1s infinite; }
:host([over]:not([won])) .ending svg { animation:droop 1.7s ease-in-out infinite alternate; }
[name="start"]:enabled::after { animation:breathe 1.8s ease-out infinite; }
.eyes { transform-origin:50% 40px; animation:blink 3.6s infinite; }
}
@media (prefers-reduced-motion:reduce) { :host([over]) .sheet, :host([finished]) [role="status"] { animation:none; } }
</style>
`
    });
}
