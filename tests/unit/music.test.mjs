import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { test, expect, openPage, mount } from './support/site.mjs';
import { listSongs } from '../../tools/songs.mjs';

// app-music, which plays the site's songs, and app-jukebox, which chooses them. jsdom makes no sounds and has no workers, so
// stand-ins write down what's asked of them. tests/browser/music.spec.mjs plays with the real ones, and music/tests has the
// songs themselves.

const LIST = [
    { id: 'hop', title: 'Hop', mood: 'Cheerful', seconds: 80, round: 70, moment: {} },
    { id: 'lands', title: 'Lands', mood: 'Adventure', seconds: 60, round: 50, moment: { intensity: 0.6 } },
    { id: 'lights', title: 'Lights', mood: 'Night', seconds: 200, round: 200, moment: {} },
];

async function openJukebox(page, html = '<app-jukebox></app-jukebox>', saved = {}) {
    await page.route('**/music/songs.json', route => route.fulfill({ contentType: 'application/json', body: JSON.stringify(LIST) }));
    await openPage(page, '/about');
    await page.evaluate(saved => { for (const [key, value] of Object.entries(saved)) webui.setData(key, value); }, saved);
    await page.evaluate(() => {
        const clock = { currentTime: 1 };
        window.clock = clock;
        const value = () => ({ value: 0, cancelScheduledValues() { }, setTargetAtTime(v) { this.value = v; } });
        const node = more => ({ connect: to => to, disconnect() { }, ...more });
        window.contexts = [];
        window.notes = [];
        window.AudioContext = class extends EventTarget {
            state = 'running';
            destination = {};
            constructor() { super(); window.contexts.push(this); }
            /* What the device does to it, rather than the page. */
            becomes(state) { this.state = state; this.dispatchEvent(new Event('statechange')); }
            get currentTime() { return clock.currentTime; }
            resume() { this.state = 'running'; return Promise.resolve(); }
            suspend() { this.state = 'suspended'; return Promise.resolve(); }
            close() { this.state = 'closed'; return Promise.resolve(); }
            createGain() { return node({ gain: value() }); }
            createBuffer() { return { copyToChannel() { } }; }
            createBufferSource() { return node({ start(at) { window.notes.push(at); }, stop() { } }); }
        };
        // What the worker is told. It opens every song at once, and `answer` gives the next notes.
        window.told = [];
        window.Worker = class {
            constructor(src) { window.told.push(['worker', src]); window.answer = data => this.onmessage({ data: { deck: this.deck, notes: [], dropped: [], echo: [0, 0, 0], ...data } }); }
            terminate() { window.told.push(['terminated']); }
            postMessage({ act, deck, src, moment, until }) {
                if (act === 'play') window.asked = until;
                this.deck = deck;
                if (act === 'song') { window.told.push([act, src, moment]); this.onmessage({ data: { deck, open: true } }); }
                if (act === 'set') window.told.push([act, moment]);
            }
        };
    });
    await mount(page, html);
    if (html.includes('jukebox')) await expect(song(page, 'Hop')).toBeVisible();
}
const button = (page, name) => page.locator('app-jukebox').getByRole('button', { name, exact: true });
const song = button;
const status = page => page.locator('app-jukebox [role="status"]');
const songs = page => page.evaluate(() => window.told.filter(([act]) => act === 'song').map(([, src]) => src));
const game = (page, detail) => page.evaluate(detail => document.dispatchEvent(new CustomEvent('music', { detail: { by: 'game', ...detail } })), detail);

test('the jukebox lists the songs there are, by mood, and loads nothing else until one is played', async ({ page }) => {
    await openJukebox(page);
    expect(await page.locator('app-jukebox section').allTextContents()).toEqual(['CheerfulHop', 'AdventureLands', 'NightLights']);
    expect(await page.evaluate(() => [window.told, window.contexts.length])).toEqual([[], 0]);
    await song(page, 'Lands').click();
    await expect(status(page)).toContainText('Playing');
    await expect(song(page, 'Lands')).toHaveAttribute('aria-pressed', 'true');
    expect(await page.evaluate(() => window.told)).toEqual([['worker', '/music-worker.js'], ['song', '/music/lands.json', { intensity: 0.6 }]]);
});

test('play, pause, and skip go through the songs, and the last one is there on the next visit', async ({ page }) => {
    await openJukebox(page);
    await button(page, 'Play').click();
    await expect(status(page)).toContainText('Hop');
    await button(page, 'Next song').click();
    await button(page, 'Next song').click();
    await expect(status(page)).toContainText('Lights');
    await button(page, 'Pause').click();
    await expect(button(page, 'Play')).toBeVisible();
    await expect.poll(() => page.evaluate(() => window.contexts[0].state)).toBe('suspended');
    // (Paused, it goes on with the same song, not from its start)
    await button(page, 'Play').click();
    expect(await songs(page)).toEqual(['/music/hop.json', '/music/lands.json', '/music/lights.json']);
    await button(page, 'Song before').click();
    await expect(status(page)).toContainText('Lands');
    expect(await page.evaluate(() => webui.getData('session-jukebox-song'))).toBe('lands');
});

test('a song goes on when the jukebox is closed, and the one that opens next shows it', async ({ page }) => {
    await openJukebox(page);
    await song(page, 'Lights').click();
    await page.evaluate(() => {
        const old = document.querySelector('app-jukebox');
        old.replaceWith(document.createElement('app-jukebox'));
    });
    await expect(song(page, 'Lights')).toHaveAttribute('aria-pressed', 'true');
    expect(await page.evaluate(() => window.contexts.map(({ state }) => state))).toEqual(['running']);
});

test('a song that played when the page went away waits for one press on the next', async ({ page }) => {
    await openJukebox(page, undefined, { 'session-music-on': true, 'session-jukebox-playing': true, 'session-jukebox-song': 'lights' });
    await expect(status(page)).toContainText('LightsPress play to go on');
    expect(await songs(page)).toEqual([]);
    await button(page, 'Play').click();
    await expect(status(page)).toContainText('LightsPlaying');
    expect(await songs(page)).toEqual(['/music/lights.json']);
    await button(page, 'Pause').click();
    expect(await page.evaluate(() => webui.getData('session-jukebox-playing'))).toBe(false);
});

test('another song comes once one has gone round for a while', async ({ page }) => {
    await openJukebox(page);
    await song(page, 'Hop').click();
    await page.evaluate(() => window.answer({ cues: [] }));
    // (Twice round is 150 seconds. Hearing that the page is seen has it look at the clock without a wait)
    const play = seconds => page.evaluate(seconds => {
        for (let i = 0; i < seconds; i++) {
            window.clock.currentTime++;
            window.answer({ cues: [] });
            document.dispatchEvent(new Event('visibilitychange'));
        }
    }, seconds);
    await play(149);
    await expect(status(page)).toContainText('Hop');
    await play(3);
    await expect(status(page)).toContainText('Lands');
});

test('music goes on by itself after a phone call or an alarm, or else with the next press', async ({ page }) => {
    await openJukebox(page);
    await song(page, 'Hop').click();
    const state = () => page.evaluate(() => window.contexts.at(-1).state);
    await page.evaluate(() => window.contexts[0].becomes('interrupted'));
    expect(await state()).toBe('interrupted');
    await page.evaluate(() => window.contexts[0].becomes('suspended'));
    expect(await state()).toBe('running');
    // (Safari may only allow it with a press)
    await page.evaluate(() => { window.contexts[0].state = 'interrupted'; document.body.click(); });
    expect(await state()).toBe('running');
    await button(page, 'Pause').click();
    await page.evaluate(() => window.contexts[0].becomes('suspended'));
    expect(await state()).toBe('suspended');
});

test('music starts anew when what it played on is gone', async ({ page }) => {
    await openJukebox(page);
    await song(page, 'Hop').click();
    await page.evaluate(() => window.contexts[0].dispatchEvent(new Event('error')));
    expect(await page.evaluate(() => window.contexts.map(({ state }) => state))).toEqual(['closed', 'running']);
    expect(await songs(page)).toEqual(['/music/hop.json', '/music/hop.json']);
    await expect(status(page)).toContainText('Playing');
});

test('a song goes on from where it was after the page has been frozen, without making all it missed', async ({ page }) => {
    await openJukebox(page);
    await song(page, 'Hop').click();
    const asked = await page.evaluate(() => {
        window.answer({ cues: [] });
        document.dispatchEvent(new Event('visibilitychange'));
        const before = window.asked;
        window.answer({ cues: [] });
        window.clock.currentTime += 600;
        document.dispatchEvent(new Event('visibilitychange'));
        return [before, window.asked];
    });
    expect(asked[1]).toBeGreaterThan(asked[0]);
    expect(asked[1]).toBeLessThan(asked[0] + 2);
});

test('notes are asked for further ahead on a phone that is slow to make them', async ({ page }) => {
    await openJukebox(page);
    await song(page, 'Hop').click();
    const ahead = await page.evaluate(() => {
        // How far ahead the next notes are asked for, when an answer takes so long
        const next = slow => {
            const [until, asked] = [window.asked, window.clock.currentTime];
            window.clock.currentTime = asked + slow;
            window.answer({ cues: [], until });
            document.dispatchEvent(new Event('visibilitychange'));
            return window.asked - (window.clock.currentTime - 1.1);
        };
        return [0, 0.1, 0.1, 1, 1, 1, 1, 1, 1, 1].map(next);
    });
    expect(ahead.slice(0, 3).every(seconds => seconds < 1.3)).toBe(true);
    expect(ahead.at(-1)).toBeGreaterThan(1.6);
    expect(Math.max(...ahead)).toBeLessThan(3.1);
});

test('notes that come late hold the song up, and none is left out', async ({ page }) => {
    await openJukebox(page);
    await song(page, 'Hop').click();
    const heard = await page.evaluate(() => {
        const sound = { notes: [[1, new Float32Array(4)]] };
        window.answer({ ...sound, cues: [1, 0, 0.5, 1, 0.5, 0.5] });
        window.clock.currentTime = 5;
        window.answer({ cues: [1, 1, 0.5, 1, 1.5, 0.5] });
        return window.notes;
    });
    expect(heard.map(at => Math.round(at * 100) / 100)).toEqual([1.1, 1.6, 5.05, 5.55]);
});

test('a game has its own song while it is played, told of the moment, and the jukebox goes on after it', async ({ page }) => {
    await openJukebox(page);
    await song(page, 'Hop').click();
    // (Not before Start is pressed)
    await game(page, { song: 'lands', playing: false });
    expect(await songs(page)).toEqual(['/music/hop.json']);
    await game(page, { song: 'lands', playing: true, moment: { intensity: 0.2 } });
    await expect(status(page)).toContainText('Lands');
    await game(page, { song: 'lands', playing: true, moment: { quiet: 1 } });
    expect((await page.evaluate(() => window.told)).slice(-2)).toEqual([['song', '/music/lands.json', { intensity: 0.2 }], ['set', { intensity: 0, quiet: 1 }]]);
    await game(page, { song: 'lands', playing: false });
    await expect(button(page, 'Play')).toBeVisible();
    await game(page, { song: '', playing: false });
    await expect(status(page)).toContainText('Hop');
    await expect(button(page, 'Pause')).toBeVisible();
});

test('a game that has to be heard by itself has no music under it', async ({ page }) => {
    await openJukebox(page);
    await song(page, 'Hop').click();
    await game(page, { song: 'none', playing: true });
    await expect.poll(() => page.evaluate(() => window.contexts[0].state)).toBe('suspended');
    expect(await songs(page)).toEqual(['/music/hop.json']);
});

test('the switch turns all music off, frees what it used, and shows the same everywhere', async ({ page }) => {
    await openJukebox(page, '<app-music></app-music><app-jukebox></app-jukebox>');
    const turn = name => page.locator('app-music').getByRole('button', { name });
    await expect(turn('Turn music on')).toBeVisible();
    await song(page, 'Hop').click();
    await turn('Turn music off').click();
    await expect(turn('Turn music on')).toBeVisible();
    await expect(button(page, 'Play')).toBeVisible();
    await expect.poll(() => page.evaluate(() => [window.contexts[0].state, window.told.at(-1)])).toEqual(['closed', ['terminated']]);
    expect(await page.evaluate(() => webui.getData('session-music-on'))).toBe(false);
});

test('music that cannot be played says so, and pressing play tries again', async ({ page }) => {
    await openJukebox(page);
    await song(page, 'Hop').click();
    await page.evaluate(() => { window.console.error = () => { }; window.answer({ failed: 'No such song' }); });
    await expect(page.locator('app-jukebox').getByRole('alert')).toContainText('Press play to try again');
    await button(page, 'Play').click();
    await expect(status(page)).toContainText('Playing');
    expect(await songs(page)).toEqual(['/music/hop.json', '/music/hop.json']);
    await expect(page.locator('app-jukebox').getByRole('alert')).not.toContainText('Press');
});

test('songs.json lists the songs as they are (npm run songs writes it)', () => {
    expect(JSON.parse(readFileSync(new URL('../../webapp/root_files/music/songs.json', import.meta.url), 'utf8'))).toEqual(listSongs());
});

test('every game that names a song names one there is, and none plays under a game that makes music itself', () => {
    const games = new URL('../../webapp/root_files/game-data/', import.meta.url);
    const read = path => existsSync(new URL(path, games)) ? readFileSync(new URL(path, games), 'utf8') : '';
    const known = new Set(['none', ...listSongs().map(({ id }) => id)]);
    const wrong = [];
    for (const { name } of readdirSync(games, { withFileTypes: true }).filter(entry => entry.isDirectory())) {
        const { music } = JSON.parse(read(`${name}/game.json`) || '{}');
        if (music && !known.has(music)) wrong.push(`${name} names ${music}`);
        if (/\bplay_notes\(/.test(read(`${name}/script.rhai`)) && music !== 'none') wrong.push(`${name} plays notes of its own, so it needs "music": "none"`);
    }
    expect(wrong).toEqual([]);
});
