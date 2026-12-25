"use strict"
{
    // Favorites change little, so what was loaded is good for a while on every page.
    const FRESH = 5 * 60 * 1000;
    const RETRY = 60 * 1000;
    const failure = async response => response.status === 401 ? 'Please sign in again.' : response.status < 500 && await response.text() || 'That couldn\'t be saved. Please try again later.';

    /* The API only answers the published site. A copy running on localhost or a home network keeps favorites in its own browser
       instead, so hearts can be tried there. */
    const LOCAL = 'session-local-favorites';
    const localState = () => {
        const mine = [...webui.getData(LOCAL) || []];
        return { counts: Object.fromEntries(mine.map(game => [game, 1])), mine: webui.isSignedIn ? mine : [] };
    };
    const saveLocal = (game, on) => {
        const others = [...webui.getData(LOCAL) || []].filter(other => other !== game);
        webui.setData(LOCAL, on ? [game, ...others] : others);
        return { count: on ? 1 : 0 };
    };

    /* Every game's count and the player's own favorites, loaded once for all the hearts on a page. A `favorites` event on the
       document tells whoever shows them, with { counts, mine } or null when they couldn't be loaded. Whoever needs them sends
       `favorites-load`, also when somebody signs in or out. */
    const store = {
        state: null,
        at: 0,
        wanted: new Map(),
        busy: new Set(),
        tell() { document.dispatchEvent(new CustomEvent('favorites', { detail: this.state })); },
        async load() {
            const s = this;
            const signedIn = webui.isSignedIn;
            const same = signedIn === s.signedIn;
            if (same && (s.loading || Date.now() - s.at < (s.state ? FRESH : RETRY))) return;
            const load = s.loading = {};
            s.signedIn = signedIn;
            let state = null;
            try {
                const response = await webui.fetchApi('pocketgoo/favorites', null, 'GET');
                s.local = response.status === 403 && webui.isLocalhost;
                const answer = response.ok ? await response.json() : s.local ? localState() : null;
                if (answer?.counts && Array.isArray(answer.mine)) state = { counts: answer.counts, mine: answer.mine };
            } catch { /* shows no hearts */ }
            if (load !== s.loading) return;
            s.loading = null;
            s.at = Date.now();
            // (What is on its way to being saved is newer than this answer)
            if (!s.busy.size) s.state = state || (same ? s.state : null);
            s.tell();
        },
        put(game, on, count) {
            const { counts, mine } = this.state;
            const was = mine.includes(game);
            counts[game] = count ?? Math.max((counts[game] || 0) + on - was, 0);
            if (on !== was) this.state.mine = on ? [game, ...mine] : mine.filter(other => other !== game);
            this.tell();
        },
        /* The heart changes at once, and goes back if it can't be saved. Presses while one is being saved go after it. */
        async set(game, on) {
            const s = this;
            s.wanted.set(game, on);
            let kept = s.state.mine.includes(game);
            s.put(game, on);
            if (s.busy.has(game)) return;
            s.busy.add(game);
            try {
                while (s.wanted.get(game) !== kept) {
                    const sent = s.wanted.get(game);
                    let problem = 'That couldn\'t be saved. Please try again later.';
                    let answer = null;
                    try {
                        if (s.local) answer = saveLocal(game, sent);
                        else {
                            const response = await webui.fetchApi('pocketgoo/favorite', { game, favorite: `${sent}` }, 'PUT');
                            if (response.ok) answer = await response.json();
                            else problem = await failure(response);
                        }
                    } catch { /* says it couldn't be saved */ }
                    if (!answer) {
                        s.put(game, kept);
                        webui.alert(webui.escapeHtml(problem), 'warning');
                        return;
                    }
                    kept = sent;
                    if (s.wanted.get(game) === sent) s.put(game, sent, answer.count);
                }
            } finally {
                s.busy.delete(game);
            }
        },
    };
    document.addEventListener('favorites-load', () => { if (store.state) store.tell(); store.load(); });

    const short = new Intl.NumberFormat(undefined, { notation: 'compact', maximumFractionDigits: 1 });

    /* A heart that makes a game a favorite of the player's, with how many players have it as theirs. It stays hidden until the
       counts are loaded. `game` is the game's folder. */
    webui.define('app-favorite', {
        preload: 'toggle-icon',
        attr: ['game'],
        constructor() {
            const t = this;
            t._heart = t.template.querySelector('webui-toggle-icon');
            [t._count, t._said] = t.template.querySelectorAll('span');
            t._onFavorites = () => t.show();
            // (Heard here rather than on the heart, which has changed itself by then. The number beside it can be pressed too)
            t.addEventListener('click', ev => {
                if (!ev.composedPath().includes(t._heart)) t._heart.value = !t._heart.value;
                t.press();
            });
        },
        connected() {
            this.reconnected();
            store.load();
        },
        reconnected() {
            document.addEventListener('favorites', this._onFavorites);
            this.show();
        },
        disconnected() { document.removeEventListener('favorites', this._onFavorites); },
        attrChanged() { this.show(); },
        show() {
            const t = this;
            const game = t.getAttribute('game');
            t.toggleAttribute('ready', !!(game && store.state));
            if (!game || !store.state) return;
            const count = store.state.counts[game] || 0;
            const mine = store.state.mine.includes(game);
            if (t._heart.value !== mine) t._heart.value = mine;
            t._count.innerText = count ? short.format(count) : '';
            t._said.innerText = count === 1 ? '1 favorite' : `${count || 'No'} favorites`;
        },
        press() {
            const t = this;
            const on = !!t._heart.value;
            if (webui.isSignedIn) { store.set(t.getAttribute('game'), on); return; }
            t._heart.value = false;
            const back = encodeURIComponent(location.pathname + location.search);
            webui.dialog({
                title: 'Add to Favorites',
                content: '<p>Sign in to keep your favorite games in one place, on every device.</p>',
                cancel: 'Not Now',
                confirm: 'Sign In',
                onconfirm: () => {
                    location.href = `https://www.stoicdreams.com/signin?domain=${encodeURIComponent(location.hostname)}&return=${back}`;
                    return true;
                },
            }).catch(() => { /* not now */ });
        },
        shadowTemplate: `
<webui-toggle-icon icon-on="heart|fill" icon-off="heart" title-on="Remove from favorites" title-off="Add to favorites"></webui-toggle-icon><span class="count" aria-hidden="true"></span><span class="said"></span>
<style type="text/css">
:host { display:none; align-items:center; position:relative; }
:host([ready]) { display:inline-flex; }
/* (Not in the colors of the tile it's on) */
webui-toggle-icon { --toggle-icon-padding:var(--favorite-padding, 10px); --theme-color:transparent; --theme-color-offset:currentColor; font-size:1.4em; }
webui-toggle-icon[enabled] { --theme-color-offset:#ff6b86; }
.count { cursor:pointer; margin-left:-6px; padding-right:10px; font-weight:bold; font-variant-numeric:tabular-nums; }
.count:empty { display:none; }
.said { position:absolute; width:1px; height:1px; overflow:hidden; clip-path:inset(50%); white-space:nowrap; }
</style>
`
    });
}
