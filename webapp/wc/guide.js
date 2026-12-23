"use strict"
/* A guide in pictures: app-guide-step items side by side, two to a row on a phone. */
webui.define('app-guide', {
    connected() {
        if (!this.hasAttribute('role')) this.setAttribute('role', 'list');
    },
    shadowTemplate: `
<slot></slot>
<style type="text/css">
:host { display:grid; grid-template-columns:repeat(auto-fill, minmax(clamp(140px, 30%, 300px), 1fr)); gap:var(--padding, 12px); margin:var(--padding, 12px) 0; }
</style>
`
});
