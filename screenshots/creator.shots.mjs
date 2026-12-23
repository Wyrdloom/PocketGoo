import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { expect, test, openPage, signIn, ROOT_FILES } from '../tests/support/site.mjs';

// Takes the picture of Fabric Creator Web that its page shows to guests: a game being changed, beside it being played.
// Run it with PowerShell/screenshots.ps1, or npm run screenshots.
test('Fabric Creator Web with a game open', async ({ page }) => {
    await page.setViewportSize({ width: 1300, height: 860 });
    await signIn(page, 1);
    await openPage(page, '/create?game=goo-hopper');
    const creator = page.locator('app-creator');
    await creator.getByRole('tab', { name: 'Colors', exact: true }).click();
    const preview = creator.locator('app-game .board img');
    await expect(preview).toBeVisible();
    await expect(creator.getByRole('button', { name: 'Start', exact: true })).toBeEnabled();
    await expect.poll(() => preview.evaluate(img => img.complete && img.naturalWidth)).toBeGreaterThan(0);
    const shot = (await creator.screenshot()).toString('base64');
    const picture = await page.evaluate(async data => {
        const image = await createImageBitmap(await (await fetch(`data:image/png;base64,${data}`)).blob());
        const paper = new OffscreenCanvas(image.width, image.height);
        paper.getContext('2d').drawImage(image, 0, 0);
        const bytes = new Uint8Array(await (await paper.convertToBlob({ type: 'image/webp', quality: 0.86 })).arrayBuffer());
        let text = '';
        for (const byte of bytes) text += String.fromCharCode(byte);
        return btoa(text);
    }, shot);
    mkdirSync(join(ROOT_FILES, 'img/creator'), { recursive: true });
    writeFileSync(join(ROOT_FILES, 'img/creator/editor.webp'), Buffer.from(picture, 'base64'));
});
