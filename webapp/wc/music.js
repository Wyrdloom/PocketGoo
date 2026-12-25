"use strict"
{
    /* Plays the site's songs, which are made in code: a worker (src-js/music-worker.js) makes their notes, and this plays each
       on its moment by the clock sounds go by. Nothing is loaded until music is turned on. What's playing goes on from page to
       page, since it belongs to the document and not to any element.

       A game asks for its song with a `music` event on the document: { by, song, playing, moment }, where `by` is who asks,
       `song` is a file's name in /music/, or '' when the game goes away, and `moment` is what's going on, such as
       { intensity: 0.5 }. `quiet` in it, from 0 to 1, turns any song down.
       app-jukebox plays with `jukebox` events: { play: song }, or 'on' for the last one, { pause: true }, { skip: 1 },
       { volume: 0.5 }, or nothing to be told how things are. Each change is told with `music-now`: { songs, song, playing,
       volume, problem }. */
    const ON = 'session-music-on';
    const VOLUME = 'session-music-volume';
    const LAST = 'session-jukebox-song';
    // Whether the jukebox was playing, for the next time a page loads.
    const GOING = 'session-jukebox-playing';
    const QUIET = 0.6;
    // How far ahead notes are handed to the browser (seconds), so a busy page never holds the beat up, and how often.
    let ahead = 1.2;
    // On a phone that's slow to make them, that grows until this much is left when they come, to at most so much. (The nearer,
    // the sooner a song follows its game)
    const SPARE = 0.7;
    const MOST_AHEAD = 3;
    const EVERY = 200;
    // The jukebox goes on to another song when one has gone round for this long (seconds).
    const LONG = 150;
    // The song of a game that has to be heard by itself, such as one played by ear.
    const SILENCE = 'none';
    const isOn = () => webui.getData(ON) === true;
    const volume = () => webui.getData(VOLUME) ?? 0.7;
    // (The ear hears twice as loud where the number is far more than twice as large)
    const level = () => volume() ** 2;

    const game = { by: null, song: '', playing: false, moment: {}, begun: false };
    // `first` when the player chose a song while a game with its own was open.
    const box = { song: '', playing: false, first: false };
    // A page that just loaded can't play until it's pressed, so what was playing waits to be gone on with.
    let touched = false;
    const waits = () => !touched && isOn() && webui.getData(GOING) === true && !!listed(webui.getData(LAST)) && wanted() !== game;
    let songs = null;
    let problem = '';
    let audio = null;
    let worker = null;
    let deck = null;
    let decks = 0;
    let ticking = 0;
    let resting = 0;

    // Moves a volume smoothly, in about three times `seconds`.
    const ease = (volume, to, seconds) => {
        volume.cancelScheduledValues(audio.currentTime);
        volume.setTargetAtTime(to, audio.currentTime, seconds);
    };
    const listed = song => songs?.find(({ id }) => id === song);
    // What should be heard: the song of the game that's played, or else the jukebox's.
    const wanted = () => {
        if (game.song && game.begun && !box.first) return game;
        const { song, playing } = box;
        return { song, playing, moment: listed(song)?.moment || {} };
    };
    const shouldPlay = () => isOn() && !!wanted().song && wanted().playing && !document.hidden;

    // Browsers only let a page make a sound once it's been pressed, and phones take that back, such as after a call.
    const wake = () => {
        if (!window.AudioContext) return false;
        if (!audio) {
            // (On an iPhone, "ambient" leaves the player's own music and podcasts on, and is silent when the phone is)
            try { if (navigator.audioSession) navigator.audioSession.type = 'ambient'; } catch { /* as it was */ }
            const made = audio = new AudioContext({ latencyHint: 'playback' });
            // A phone call, an alarm, or headphones pulled out can stop the sound without the page being hidden. It may be started
            // again once that's over, or else with the next press (below). "interrupted" is while it lasts, on an iPhone.
            made.addEventListener('statechange', () => {
                if (made !== audio) return;
                if (made.state === 'suspended' && shouldPlay()) made.resume().catch(() => { });
                else if (made.state === 'closed') lose();
            });
            // (The device it played on is gone, and it can't go on with another)
            made.addEventListener('error', () => { if (made === audio) lose(); });
        }
        if (audio.state !== 'running') audio.resume().catch(() => { });
        return true;
    };

    // Lets go of a sound that broke, and starts anew.
    const lose = () => {
        const broken = audio;
        clearInterval(ticking);
        ticking = 0;
        worker?.terminate();
        audio = worker = deck = null;
        if (broken.state !== 'closed') broken.close().catch(() => { });
        follow();
    };

    const send = (act, more = {}) => worker?.postMessage({ act, deck: deck.number, ...more });

    /* A song being played. `zero` is when it began by the clock sounds go by, `asked` and `until` how far its notes were asked
       for and came. */
    const putOn = ({ song, moment }) => {
        if (!worker) {
            const made = new Worker('/music-worker.js', { type: 'module' });
            worker = made;
            made.onmessage = ({ data }) => { if (worker === made && data.deck === deck?.number) hear(data); };
            made.onerror = () => { if (worker === made) { worker = null; fail('The music didn\'t load.'); } };
        }
        const out = audio.createGain();
        const quiet = audio.createGain();
        out.gain.value = 0;
        quiet.gain.value = 1 - QUIET * (moment.quiet || 0);
        quiet.connect(out).connect(audio.destination);
        deck = { number: ++decks, song, out, quiet, into: quiet, sounds: new Map(), playing: new Set(), told: { ...moment }, zero: null, asked: 0, waiting: true, open: false };
        send('song', { src: `/music/${song}.json`, moment });
    };

    // Takes a song off, fading out if it can be heard.
    const takeOff = () => {
        if (!deck) return;
        const { out, playing } = deck;
        send('stop', { deck: ++decks });
        deck = null;
        ease(out.gain, 0, 0.3);
        setTimeout(() => {
            for (const note of playing) note.stop();
            out.disconnect();
        }, 1500);
    };

    const fail = reason => {
        console.error('app-music', reason);
        problem = 'The music couldn\'t be played. Press play to try again.';
        takeOff();
        box.playing = game.playing = false;
        follow();
    };

    // The echo a song is heard with.
    const addEcho = ([seconds, again, loud]) => {
        if (deck.echo || !(loud > 0)) return;
        const late = deck.echo = audio.createDelay(3);
        const back = audio.createGain();
        const part = audio.createGain();
        late.delayTime.value = seconds;
        back.gain.value = again;
        part.gain.value = loud;
        deck.into.connect(late);
        late.connect(back).connect(late);
        late.connect(part).connect(deck.out);
    };

    const hear = data => {
        if (data.failed) { fail(data.failed); return; }
        const { sounds, playing, into } = deck;
        if (data.open) {
            deck.open = true;
            deck.waiting = false;
            tick();
            return;
        }
        for (const [number, samples] of data.notes) {
            const sound = audio.createBuffer(1, samples.length, 32000);
            sound.copyToChannel(samples, 0);
            sounds.set(number, sound);
        }
        if (data.cues) {
            deck.waiting = false;
            addEcho(data.echo);
            const soonest = audio.currentTime + 0.05;
            if (deck.zero === null) deck.zero = soonest + 0.05;
            // (When notes came too late, the song waits for them, rather than leaving any out)
            if (data.cues.length) deck.zero = Math.max(deck.zero, soonest - data.cues[1]);
            if (deck.zero + data.until - audio.currentTime < SPARE) ahead = Math.min(ahead + 0.5, MOST_AHEAD);
            for (let i = 0; i < data.cues.length; i += 3) {
                const [number, at, loud] = data.cues.slice(i, i + 3);
                if (!sounds.has(number)) continue;
                const note = audio.createBufferSource();
                const volume = audio.createGain();
                note.buffer = sounds.get(number);
                volume.gain.value = loud;
                note.connect(volume).connect(into);
                note.onended = () => { playing.delete(note); volume.disconnect(); };
                playing.add(note);
                note.start(Math.max(deck.zero + at, audio.currentTime));
            }
        }
        for (const number of data.dropped) sounds.delete(number);
    };

    // How long the jukebox plays a song: until the end of the round it's in after a while.
    const lasts = song => {
        if (!song) return Infinity;
        let end = song.seconds;
        while (end < LONG) end += song.round;
        return end;
    };

    // Asks for the notes of the next moments.
    const tick = () => {
        if (!deck?.open || deck.waiting || audio.state !== 'running') return;
        let at = deck.zero === null ? 0 : audio.currentTime - deck.zero;
        // (After a page has been frozen, the song goes on from where it was, rather than making all it missed)
        if (at > deck.asked) {
            deck.zero += at - deck.asked;
            at = deck.asked;
        }
        if (wanted() !== game && at > lasts(listed(deck.song))) {
            skip(1);
            return;
        }
        deck.waiting = true;
        deck.asked = at + ahead;
        send('play', { until: deck.asked });
    };

    // Brings what's heard in line with what's wanted.
    const follow = () => {
        if (shouldPlay() && wake()) {
            const now = wanted();
            clearTimeout(resting);
            if (deck && deck.song !== now.song) takeOff();
            if (!deck) putOn(now);
            ease(deck.out.gain, level(), 0.25);
            ticking ||= setInterval(tick, EVERY);
            tick();
        } else if (ticking || !isOn()) {
            clearInterval(ticking);
            ticking = 0;
            if (deck) ease(deck.out.gain, 0, 0.08);
            clearTimeout(resting);
            // (After the fade. Asleep, it takes nothing of the phone's battery, and a song goes on later from the same note)
            resting = setTimeout(() => {
                if (!audio || shouldPlay()) return;
                if (isOn()) { audio.suspend().catch(() => { }); return; }
                worker?.terminate();
                audio.close().catch(() => { });
                audio = worker = deck = null;
            }, 400);
        }
        if (touched && webui.getData(GOING) !== box.playing) webui.setData(GOING, box.playing);
        tellMoment();
        tellAll();
    };

    const tellAll = () => {
        const { song, playing } = wanted();
        document.dispatchEvent(new CustomEvent('music-now', { detail: { songs: songs || [], song: song || webui.getData(LAST) || '', playing: isOn() && !!song && playing, volume: volume(), problem, waits: waits() } }));
    };

    // Tells the song about the moment, naming what's over as well.
    const tellMoment = () => {
        if (!deck) return;
        const { moment, song } = wanted();
        if (song !== deck.song) return;
        const news = Object.fromEntries([...new Set([...Object.keys(deck.told), ...Object.keys(moment)])].map(name => [name, moment[name] || 0]).filter(([name, value]) => value !== (deck.told[name] || 0)));
        if (!Object.keys(news).length) return;
        deck.told = { ...moment };
        if ('quiet' in news) ease(deck.quiet.gain, 1 - QUIET * news.quiet, 0.25);
        send('set', { moment: news });
    };

    let asking = null;
    const load = () => asking ??= fetch('/music/songs.json', { cache: 'no-cache' }).then(answer => {
        if (!answer.ok) throw new Error(`The list of songs answered ${answer.status}`);
        return answer.json();
    }).then(list => { songs = list; }).catch(error => {
        asking = null;
        console.error('app-music', error);
        problem = 'The songs couldn\'t be loaded. Press play to try again.';
    });

    const play = song => {
        problem = '';
        touched = true;
        const last = song === 'on' ? wanted().song || webui.getData(LAST) : song;
        box.first = song !== 'on' || wanted() !== game || game.song === SILENCE;
        if (box.first) {
            box.song = listed(last) ? last : songs?.[0]?.id || '';
            webui.setData(LAST, box.song);
            box.playing = true;
        } else game.playing = true;
        switchTo(true);
    };

    const skip = by => {
        if (!songs?.length) return;
        const at = songs.findIndex(({ id }) => id === (box.song || webui.getData(LAST)));
        play(songs[(at + by + songs.length) % songs.length].id);
    };

    // Turns music on or off, for every switch there is.
    const switchTo = on => {
        if (on !== isOn()) {
            webui.setData(ON, on);
            if (!on) {
                touched = true;
                box.playing = false;
            }
            document.dispatchEvent(new CustomEvent('music-switch'));
        }
        follow();
    };

    document.addEventListener('music', ({ detail: { by, song, playing, moment } }) => {
        if (!song) {
            // (A game that goes away after the next one came leaves that one's song alone)
            if (by !== game.by) return;
            Object.assign(game, { by: null, song: '', playing: false, moment: {}, begun: false });
            box.first = false;
        } else {
            if (by !== game.by || song !== game.song) {
                box.first = false;
                game.begun = false;
            }
            Object.assign(game, { by, song: /^[\w-]+$/.test(song) ? song : '', playing: playing && song !== SILENCE, moment: moment || {}, begun: game.begun || playing });
        }
        follow();
    });
    document.addEventListener('jukebox', async ({ detail }) => {
        if (!detail) {
            tellAll();
            if (!songs) { await load(); tellAll(); }
            return;
        }
        if ('volume' in detail) {
            webui.setData(VOLUME, Math.min(Math.max(detail.volume, 0), 1));
            if (deck && shouldPlay()) ease(deck.out.gain, level(), 0.05);
            tellAll();
        }
        if (detail.pause) {
            // (A game's own song only stops with all music, as with the switch beside its board)
            if (wanted() === game) { switchTo(false); return; }
            box.playing = false;
            follow();
        }
        if (detail.play || detail.skip) {
            // (Made inside the press, or Safari keeps it silent)
            if (!wake()) {
                problem = 'This browser can\'t play music.';
                tellAll();
                return;
            }
            if (!songs) await load();
            if (!songs) { tellAll(); return; }
            if (detail.play) play(detail.play); else skip(detail.skip);
        }
    });
    document.addEventListener('visibilitychange', follow);
    for (const press of ['click', 'keydown', 'touchend', 'pointerup']) {
        document.addEventListener(press, () => { if (audio && audio.state !== 'running' && shouldPlay()) wake(); }, { capture: true, passive: true });
    }

    /* The switch for music. It's off until the player turns it on, then stays as they left it. */
    webui.define('app-music', {
        preload: 'icon toggle-icon',
        constructor() {
            const t = this;
            t._switch = t.template.querySelector('webui-toggle-icon');
            t._onSwitch = () => { if (t._switch.value !== isOn()) t._switch.value = isOn(); };
            t._switch.addEventListener('change', () => {
                if (t._switch.value === isOn()) return;
                problem = '';
                switchTo(t._switch.value);
            });
        },
        connected() { this.reconnected(); },
        reconnected() {
            document.addEventListener('music-switch', this._onSwitch);
            this._onSwitch();
        },
        disconnected() { document.removeEventListener('music-switch', this._onSwitch); },
        shadowTemplate: `
<webui-toggle-icon icon-on="music" icon-off="music|ban" title-on="Turn music off" title-off="Turn music on"></webui-toggle-icon>
<style type="text/css">
:host { display:contents; }
:host([hidden]) { display:none; }
webui-toggle-icon { font-size:1.4em; }
</style>
`
    });
}
