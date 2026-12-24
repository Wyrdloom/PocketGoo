"use strict"
{
    /* The signed-in player's favorite games, as tiles, newest first. One taken off here stays until the page is opened again, so
       a wrong press can be put right. */
    webui.define('app-favorites', {
        preload: 'app:favorite app:games app:game-tile button',
        constructor() {
            const t = this;
            t._said = t.template.querySelector('p');
            t._more = t.template.querySelector('div');
            t._onFavorites = ev => t.show(ev.detail);
        },
        connected() {
            this.setAttribute('data-subscribe', 'session-user-role:setRole');
            this.reconnected();
        },
        reconnected() {
            document.addEventListener('favorites', this._onFavorites);
            this.setRole();
        },
        disconnected() { document.removeEventListener('favorites', this._onFavorites); },
        setRole() {
            const t = this;
            if (t._signedIn !== webui.isSignedIn) {
                t._signedIn = webui.isSignedIn;
                t._shown = false;
                t.replaceChildren();
            }
            t.say(t._signedIn ? 'Loading your favorites...' : 'Sign in to keep your favorite games here, on every device.', !t._signedIn);
            document.dispatchEvent(new CustomEvent('favorites-load'));
        },
        say(text, signIn) {
            this._said.innerText = text;
            const back = encodeURIComponent(location.pathname);
            this._more.replaceChildren(...(signIn ? [webui.create('webui-button', { theme: 'primary', href: `https://www.stoicdreams.com/signin?domain=${encodeURIComponent(location.hostname)}&return=${back}`, text: 'Sign In' })] : []));
        },
        async show(state) {
            const t = this;
            if (!t._signedIn) return;
            if (t._shown) { t.say(''); return; }
            const turn = t._turn = {};
            const games = state && await (t._games ??= fetch('/game-data/games.json', { cache: 'no-cache' }).then(response => response.ok ? response.json() : null).catch(() => null));
            if (turn !== t._turn || !t._signedIn) return;
            if (!games) {
                t._games = undefined;
                t.say('Your favorites couldn\'t be loaded. Please try again later.');
                return;
            }
            const mine = state.mine.map(id => games.find(game => game.id === id)).filter(game => game);
            t._shown = mine.length > 0;
            t.say(mine.length ? '' : 'You have no favorites yet. Press the heart on any game to add it here.');
            const list = webui.create('app-games', {});
            list.append(...mine.map(({ id, name, description, icon, theme }) => {
                const tile = webui.create('app-game-tile', { game: id, icon, image: `/img/games/${id}/preview.webp`, theme });
                tile.append(webui.create('a', { slot: 'name', href: `/games/${id}`, text: name }), webui.create('p', { text: description }));
                return tile;
            }));
            t.replaceChildren(...(mine.length ? [list] : []));
        },
        shadowTemplate: `
<p role="status"></p><div></div>
<slot></slot>
<style type="text/css">
:host { display:block; }
p { margin:12px 0; }
p:empty { display:none; }
</style>
`
    });
}
