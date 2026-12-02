import { test, expect, openPage } from './support/site.mjs';

const links = page => page.locator('app-social-links a');

test('the footer links to the pages of Wyrdloom Studios, each with a name', async ({ page }) => {
    await openPage(page, '/');
    await expect(links(page)).toHaveCount(3);
    await expect.poll(() => links(page).evaluateAll(anchors => anchors.map(a => a.href))).toEqual([
        'https://github.com/sponsors/Wyrdloom',
        'https://discord.gg/YBMgQgYvtb',
        'https://www.instagram.com/wyrdloomstudios',
    ]);
    for (const link of await links(page).all()) {
        await expect(link).toHaveAttribute('title', /\w/);
        await expect(link.locator('webui-icon')).toHaveCount(1);
    }
});

test('content placed inside it is kept', async ({ page }) => {
    await openPage(page, '/');
    const text = await page.evaluate(async () => {
        const el = document.createElement('app-social-links');
        el.innerHTML = '<a href="/x">Own link</a>';
        document.body.append(el);
        await customElements.whenDefined('app-social-links');
        return el.innerText.trim();
    });
    expect(text).toBe('Own link');
});
