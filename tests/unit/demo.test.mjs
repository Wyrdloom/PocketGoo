import { test, expect, openPage, mount } from './support/site.mjs';

// app-game while a game plays itself: nothing of the page's lies over what's watched, and it isn't shown as the player's go.

// Presses Demo on a game that's ready, then has the game report that it has something to share.
async function watching(page) {
    await openPage(page, '/about');
    await mount(page, '<app-game></app-game>');
    await page.evaluate(async () => {
        const el = document.querySelector('app-game');
        await customElements.whenDefined('app-game');
        el.send = () => { };
        el._worker = {};
        el._id = 'goo-golf';
        el._game = { name: 'Goo Golf' };
        el._last = { grabs: [], sounds: [] };
        el._showMe.hidden = el._showMe.disabled = false;
        el._which.innerText = 'Daily game for December 24';
        el.demo();
        el.show({ grabs: [], sounds: [], share: 'Hole 1 in 2', finished: false });
    });
}

test('Stop Demo is off the board, where Pause was', async ({ page }) => {
    await watching(page);
    expect(await page.evaluate(() => {
        const el = document.querySelector('app-game');
        return [el._showMe.closest('.board') === null, el._showMe.nextElementSibling === el._pause, el._pause.hidden, el._showMe.innerText];
    })).toEqual([true, true, true, 'Stop Demo']);
});

test('a demo says it is one, with no day or timer', async ({ page }) => {
    await watching(page);
    expect(await page.evaluate(() => {
        const el = document.querySelector('app-game');
        return [el._which.innerText, el._timer.hidden];
    })).toEqual(['Demo', true]);
});

test('nothing can be shared during a demo', async ({ page }) => {
    await watching(page);
    expect(await page.evaluate(() => {
        const el = document.querySelector('app-game');
        return [el.hasAttribute('tells'), el._shares.length > 0, el._shares.every(share => share.hidden)];
    })).toEqual([false, true, true]);
});

test('there is no Undo or Reset during a demo, so the bar stays one row', async ({ page }) => {
    await watching(page);
    expect(await page.evaluate(() => {
        const el = document.querySelector('app-game');
        return [el._undo.hidden, el._reset.hidden];
    })).toEqual([true, true]);
});
