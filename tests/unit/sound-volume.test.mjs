import { test, expect, openPage, mount } from './support/site.mjs';

// app-sound-volume, the slider for how loud games' sounds are, and app-game, which plays them that loud.

const slide = (page, to) => page.evaluate(to => {
    const slider = document.querySelector('app-sound-volume').shadowRoot.querySelector('input');
    slider.value = `${to}`;
    slider.dispatchEvent(new Event('input', { bubbles: true }));
}, to);
const kept = page => page.evaluate(() => [webui.getData('session-sound-volume'), webui.getData('session-game-quiet')]);

test('the slider keeps the volume, and at nothing it turns sounds off', async ({ page }) => {
    await openPage(page, '/about');
    await mount(page, '<app-sound-volume></app-sound-volume><app-game></app-game>');
    await page.evaluate(() => Promise.all(['app-sound-volume', 'app-game'].map(name => customElements.whenDefined(name))));
    const on = () => page.evaluate(() => document.querySelector('app-game').shadowRoot.querySelector('.sound').value);
    await slide(page, 40);
    expect(await kept(page)).toEqual([0.4, false]);
    await expect.poll(on).toBe(true);
    await slide(page, 0);
    expect(await kept(page)).toEqual([0, true]);
    await expect.poll(on).toBe(false);
});
test('turning sounds back on in a game brings the volume back up', async ({ page }) => {
    await openPage(page, '/about');
    await mount(page, '<app-sound-volume></app-sound-volume><app-game></app-game>');
    await page.evaluate(() => Promise.all(['app-sound-volume', 'app-game'].map(name => customElements.whenDefined(name))));
    await slide(page, 0);
    await page.evaluate(() => { document.querySelector('app-game').shadowRoot.querySelector('.sound').value = true; });
    await expect.poll(() => kept(page)).toEqual([1, false]);
    await expect.poll(() => page.evaluate(() => document.querySelector('app-sound-volume').shadowRoot.querySelector('input').value)).toBe('100');
});
