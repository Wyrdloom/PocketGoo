"use strict"
{
    const MOST = 4;
    let favorites = null;
    document.addEventListener('favorites', ev => { favorites = ev.detail; });

    /* What a player finds in the Player Panel, signed in or not: how far they are with today's challenges, the games they played last,
       and their favorites. */
    webui.define('app-my-panel', {
        preload: 'icon app:next-daily app:favorite app:jukebox app:sound-volume',
        constructor() {
            const t = this;
            const find = selector => t.template.querySelector(selector);
            t._next = find('app-next-daily');
            t._count = find('.count');
            t._bar = find('progress');
            t._recent = find('.recent');
            t._mine = find('.mine');
            t._none = find('.none');
            t._onFavorites = () => t.showFavorites();
            t._next.addEventListener('counted', ({ detail: { done, total } }) => {
                t._count.innerText = `${done} of ${total} finished today`;
                t._bar.max = total;
                t._bar.value = done;
            });
            // (A click in the panel stays in it, so a page opened from here closes it, unless it's docked beside the page)
            t.addEventListener('leave', () => t.shut());
            t.addEventListener('click', ev => { if (ev.composedPath().some(el => el.localName === 'a')) t.shut(); });
        },
        connected() { this.reconnected(); },
        reconnected() {
            document.addEventListener('favorites', this._onFavorites);
            document.dispatchEvent(new CustomEvent('favorites-load'));
            this.show();
        },
        disconnected() { document.removeEventListener('favorites', this._onFavorites); },
        shut() {
            const drawer = this.closest('webui-drawer');
            if (!drawer?.hasAttribute('docked')) drawer?.classList.remove('open');
        },
        async show() {
            const t = this;
            t._games ??= await fetch('/game-data/games.json', { cache: 'no-cache' }).then(response => response.ok ? response.json() : null).catch(() => null) ?? undefined;
            if (!t._games) return;
            t.fill(t._recent, [...webui.getData('session-recent-games') || []]);
            t.showFavorites();
        },
        showFavorites() {
            const t = this;
            if (!t._games) return;
            const mine = [...favorites?.mine || []];
            t.fill(t._mine, mine);
            t._none.hidden = !favorites || mine.length > 0;
        },
        /* The first few of a list of games, as pictures with their names. */
        fill(section, ids) {
            const games = ids.map(id => this._games.find(game => game.id === id)).filter(game => game).slice(0, MOST);
            section.hidden = !games.length;
            section.querySelector('.games').replaceChildren(...games.map(({ id, name }) => {
                const link = webui.create('a', { href: `/games/${id}` });
                link.append(webui.create('img', { src: `/img/games/${id}/preview.webp`, alt: '' }), webui.create('span', { text: name }));
                return link;
            }));
        },
        shadowTemplate: `
<section>
<h3><webui-icon icon="calendar"></webui-icon> Daily Challenges</h3>
<p class="count"></p>
<progress value="0" max="1" aria-label="Daily challenges finished today"></progress>
<app-next-daily></app-next-daily>
</section>
<section>
<h3><webui-icon icon="music"></webui-icon> Music</h3>
<app-jukebox></app-jukebox>
</section>
<section>
<h3><webui-icon icon="volume"></webui-icon> Sound Effects</h3>
<app-sound-volume></app-sound-volume>
</section>
<section class="recent" hidden>
<h3><webui-icon icon="gamepad"></webui-icon> Played Lately</h3>
<div class="games"></div>
</section>
<section class="mine" hidden>
<h3><webui-icon icon="heart"></webui-icon> My Favorites</h3>
<div class="games"></div>
<p><a href="/favorites">See all my favorites</a></p>
</section>
<p class="none" hidden>Press the heart on any game to keep it here.</p>
<style type="text/css">
:host { display:grid; grid-template-columns:minmax(0, 1fr); gap:18px; padding:4px 0 12px; }
[hidden] { display:none !important; }
section { display:grid; grid-template-columns:minmax(0, 1fr); gap:8px; }
h3 { display:flex; align-items:center; gap:8px; margin:0; font-size:1.1em; }
p { margin:0; }
progress { width:100%; height:12px; accent-color:var(--color-success, #1a8a0f); }
.games { display:grid; grid-template-columns:repeat(2, minmax(0, 1fr)); gap:8px; }
a { color:inherit; border-radius:12px; }
a:focus-visible { outline:var(--focus-outline, 3px solid currentColor); outline-offset:var(--focus-offset, 2px); }
.games a { display:grid; overflow:hidden; text-decoration:none; font-weight:bold; color:var(--color-surface-offset, #fff); background:var(--color-surface, #3d3d3d); }
.games img { display:block; width:100%; aspect-ratio:3 / 2; object-fit:cover; }
.games span { padding:8px 10px; line-height:1.2; }
</style>
`
    });
}
