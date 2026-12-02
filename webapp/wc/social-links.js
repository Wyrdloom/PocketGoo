"use strict"
webui.define('app-social-links', {
    connected() {
        const t = this;
        t.style.display = 'flex';
        if (!t.innerHTML) {
            t.innerHTML = webui.trimLinePreTabs(`
            <webui-paper class="mx-a">
                <a class="pa-1" title="Sponsor us to help support development" href="https://github.com/sponsors/Wyrdloom">
                <webui-icon icon="badge_dollar|bordered"></webui-icon>
                </a>
                <a class="pa-1" title="Join us on Discord" href="https://discord.gg/YBMgQgYvtb">
                <webui-icon icon="discord"></webui-icon>
                </a>
                <a class="pa-1" title="Link to Wyrdloom Studios on Instagram" href="https://www.instagram.com/wyrdloomstudios">
                <webui-icon icon="instagram"></webui-icon>
                </a>
            </webui-paper>
            `);
        }
    }
});
