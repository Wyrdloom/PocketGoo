import { test, expect, openPage, mount } from './support/site.mjs';

// app-game with controllers: which keys each one presses. What the browser says is pressed is the test's own, and the keys
// are read as they're sent to the game, since jsdom has no worker to play one in.

const LEFT = 14, A = 0, START = 9;

// Plays with some controllers, each a list of the buttons held, and gives what the game was sent.
async function plays(page, game, ...moments) {
    await openPage(page, '/about');
    await mount(page, '<app-game></app-game>');
    return page.evaluate(async ([game, moments]) => {
        const el = document.querySelector('app-game');
        await customElements.whenDefined('app-game');
        const sent = [];
        let pads = [];
        navigator.getGamepads = () => pads;
        el.send = (act, more) => sent.push([act, more?.key]);
        el.pause = () => sent.push(['paused']);
        Object.defineProperty(el._board, 'clientWidth', { value: 400 });
        el._game = game;
        el._ready = true;
        const seen = () => new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done)));
        for (const moment of moments) {
            pads = moment.map(held => held && { connected: true, axes: [0, 0], buttons: Array.from({ length: 16 }, (_, i) => ({ pressed: held.includes(i), value: 0 })) });
            el.watchPad();
            await seen();
        }
        return sent;
    }, [game, moments]);
}

test('one controller presses the same keys in a game for two as in any other', async ({ page }) => {
    const moments = [[[LEFT, A]], [[]]];
    const wanted = [['key', ' '], ['key', 'ArrowLeft'], ['keyUp', ' '], ['keyUp', 'ArrowLeft']];
    expect((await plays(page, { pad: { a: ' ' } }, ...moments)).sort()).toEqual(wanted.sort());
    expect((await plays(page, { pad: { a: ' ' }, two_pads: true }, ...moments)).sort()).toEqual(wanted.sort());
});

test('a second controller has keys of its own in a game for two, and lets go of only those', async ({ page }) => {
    // (Places in the list can be empty, as browsers leave them)
    const sent = await plays(page, { pad: { a: ' ' }, two_pads: true }, [null, [LEFT], [LEFT, A]], [null, [LEFT], []]);
    expect(sent.slice(0, 3).sort()).toEqual([['key', '2: '], ['key', '2:ArrowLeft'], ['key', 'ArrowLeft']]);
    expect(sent.slice(3).sort()).toEqual([['keyUp', '2: '], ['keyUp', '2:ArrowLeft']]);
});

test('both controllers press the same keys in a game for one', async ({ page }) => {
    expect(await plays(page, {}, [[], [LEFT]], [[], []])).toEqual([['key', 'ArrowLeft'], ['keyUp', 'ArrowLeft']]);
});

test('either player can pause', async ({ page }) => {
    expect(await plays(page, { two_pads: true }, [[], [START]])).toEqual([['paused']]);
});

test('a letter is the same key with Shift or Caps Lock on', async ({ page }) => {
    await openPage(page, '/about');
    await mount(page, '<app-game></app-game>');
    const sent = await page.evaluate(async () => {
        const el = document.querySelector('app-game');
        await customElements.whenDefined('app-game');
        const sent = [];
        el.send = (act, more) => sent.push([act, more?.key]);
        const canvas = document.createElement('canvas');
        el.listen(canvas);
        for (const [type, key] of [['keydown', 'a'], ['keyup', 'A'], ['keydown', 'ArrowLeft']]) canvas.dispatchEvent(new KeyboardEvent(type, { key, bubbles: true }));
        return sent.filter(([act]) => act.startsWith('key'));
    });
    expect(sent).toEqual([['key', 'a'], ['keyUp', 'a'], ['key', 'ArrowLeft']]);
});
