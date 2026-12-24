"use strict"
/* Every game in a list, as app-game-tile items: two to a row on a phone, and as many as fit on a wider screen. */
webui.define('app-games', {
    connected() {
        if (!this.hasAttribute('role')) this.setAttribute('role', 'list');
        this.setAttribute('data-subscribe', 'session-user-role:setRole');
    },
    /* Signing in shows which are the player's favorites. */
    setRole() { document.dispatchEvent(new CustomEvent('favorites-load')); },
    shadowTemplate: `
<slot></slot>
<style type="text/css">
:host { display:grid; grid-template-columns:repeat(auto-fill, minmax(min(210px, 44%), 1fr)); gap:14px; margin:14px 0 24px; }
@media (max-width:600px) { :host { gap:10px; } }
</style>
`
});
