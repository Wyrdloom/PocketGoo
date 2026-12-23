import { test, expect, openPage } from './support/site.mjs';

// The site's search (webui-site-search), with the index Publish builds from the pages, so games are found by what people
// call them as well as by their names.

test('games are found by name, by kind, and by what people call them', async ({ page }) => {
    await openPage(page, '/');
    const search = page.locator('webui-site-search');
    await search.getByRole('button', { name: 'Search' }).first().click();
    const found = async words => {
        await search.locator('input[type="search"]').fill(words);
        return search.locator('.results');
    };
    await expect((await found('loners')).locator('a[href="/games/loners"]').first()).toBeVisible();
    await expect((await found('solitaire')).locator('a[href="/games/klondike"]').first()).toBeVisible();
    await expect((await found('nonogram')).locator('a[href="/games/picture-grid"]').first()).toBeVisible();
    await expect((await found('arcade')).locator('a[href="/arcade-games"]').first()).toBeVisible();
    await expect((await found('snake')).locator('a[href="/games/slime-snake"]').first()).toBeVisible();
    await expect((await found('two player')).locator('a[href="/two-player-games"]').first()).toBeVisible();
    await found('zzzz');
    await expect(search.locator('[role="status"]')).toContainText('Nothing found');
});
