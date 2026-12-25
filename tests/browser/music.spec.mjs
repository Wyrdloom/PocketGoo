import { test, expect, openPage } from '../support/site.mjs';

// app-music with the real thing: its worker, the music's WebAssembly (webapp/pkg/band, from
// `wasm-pack build ../music --target web --out-dir ../webapp/pkg/band --out-name music` in webapp), and Web Audio. The songs
// are tested in music/tests, and when a song is wanted in tests/unit/music.test.mjs.

// Listens to all that's played, and gives the loudest of the last moment.
async function listen(page) {
    await page.addInitScript(() => {
        const Real = window.AudioContext;
        window.heard = () => Math.max(0, ...window.ears.map(ear => {
            if (ear.context.state !== 'running') return 0;
            const all = new Float32Array(ear.fftSize);
            ear.getFloatTimeDomainData(all);
            return Math.max(...all.map(Math.abs));
        }));
        window.ears = [];
        window.AudioContext = class extends Real {
            constructor(options) {
                super(options);
                this.ear = this.createAnalyser();
                this.ear.fftSize = 32768;
                this.ear.connect(super.destination);
                window.ears.push(this.ear);
            }
            get destination() { return this.ear || super.destination; }
        };
    });
}

async function openGame(page) {
    const asked = [];
    page.on('request', request => { if (/\/(band|music)\/|music-worker/.test(request.url())) asked.push(new URL(request.url()).pathname); });
    await listen(page);
    await openPage(page, '/games/goo-studio');
    await page.locator('app-game').evaluate((el, game) => { el.playGame(game); }, {
        data: JSON.stringify({ name: 'Quiet', background: '#335577', height: 1, daily: false, music: 'puddle-hop', pieces: [] }),
        script: 'fn start(p) { #{} } fn draw() { rect(0.1, 0.1, 0.2, 0.2, 0.02, "#ff0000"); } fn finished() { false }',
    });
    await expect(button(page, 'Start')).toBeEnabled();
    return asked;
}
const button = (page, name) => page.locator('app-game').getByRole('button', { name, exact: true });
const heard = page => expect.poll(() => page.evaluate(() => window.heard()));

test('music is off until it is turned on, waits while the game does, and stops with it', async ({ page }) => {
    const asked = await openGame(page);
    await button(page, 'Start').click();
    await expect(button(page, 'Pause')).toBeEnabled();
    await expect(button(page, 'Turn music on')).toBeVisible();
    expect(asked, 'nothing of the music is loaded before then').toEqual([]);
    await button(page, 'Turn music on').click();
    await heard(page).toBeGreaterThan(0.01);
    expect(asked.sort()).toEqual(['/band/music.js', '/band/music_bg.wasm', '/music-worker.js', '/music/puddle-hop.json']);
    await button(page, 'Pause').click();
    await heard(page).toBe(0);
    await button(page, 'Continue').click();
    await heard(page).toBeGreaterThan(0.01);
    await button(page, 'Turn music off').click();
    await heard(page).toBe(0);
    await button(page, 'Turn music on').click();
    await heard(page).toBeGreaterThan(0.01);
    await page.evaluate(() => document.querySelector('app-game').remove());
    await heard(page).toBe(0);
    expect(page.errors).toEqual([]);
});

test('the jukebox plays every song there is, from page to page', async ({ page }) => {
    await listen(page);
    await openPage(page, '/about');
    await page.evaluate(() => { 
        const place = document.createElement('div');
        place.style.cssText = 'position:fixed; inset:0 auto 0 0; width:300px; z-index:99999; overflow:auto; background:#222; color:#fff;';
        place.append(document.createElement('app-jukebox'));
        document.body.append(place);
     });
    const jukebox = page.locator('body > div > app-jukebox');
    const songs = jukebox.locator('section button');
    await expect(songs.first()).toBeVisible();
    for (const song of await songs.all()) {
        await song.click();
        await expect(song).toHaveAttribute('aria-pressed', 'true');
        await heard(page).toBeGreaterThan(0.01);
    }
    await page.evaluate(() => webui.navigateTo('/contact'));
    await expect(page).toHaveURL(/contact$/);
    await heard(page).toBeGreaterThan(0.01);
    await jukebox.getByRole('button', { name: 'Pause', exact: true }).click();
    await heard(page).toBe(0);
    expect(page.errors).toEqual([]);
});

test('a game that waits has a way to the jukebox, whose song goes on in the game, even from full screen', async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 740 });
    await openGame(page);
    const songs = page.locator('app-game').getByRole('button', { name: 'Jukebox', exact: true });
    await button(page, 'Start').click();
    await expect(button(page, 'Pause')).toBeEnabled();
    await expect(songs).toBeHidden();
    await button(page, 'Play in full screen').click();
    await button(page, 'Pause').click();
    await songs.click();
    const jukebox = page.locator('app-jukebox').filter({ visible: true });
    await jukebox.getByRole('button', { name: 'Night Lights', exact: true }).click();
    await heard(page).toBeGreaterThan(0.01);
    await page.evaluate(() => webui.closeSharedDrawer());
    await button(page, 'Continue').click();
    await expect(button(page, 'Pause')).toBeEnabled();
    await heard(page).toBeGreaterThan(0.01);
    expect(page.errors).toEqual([]);
});
