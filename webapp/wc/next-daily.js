"use strict"
{
    // Which of today's challenges the player has finished, in this browser: { seed: 20261224, games: ['loners'] }
    const DONE = 'session-dailies-done';
    const today = () => {
        const day = new Date();
        return day.getFullYear() * 10000 + (day.getMonth() + 1) * 100 + day.getDate();
    };
    const doneToday = () => {
        const kept = webui.getData(DONE);
        return kept?.seed === today() ? [...kept.games] : [];
    };
    let list;
    const allGames = () => list ??= fetch('/game-data/games.json', { cache: 'no-cache' }).then(response => {
        if (!response.ok) throw new Error(`The list of games answered ${response.status}`);
        return response.json();
    }).catch(error => {
        list = undefined;
        throw error;
    });
    // What app-favorite loaded: { counts, mine }, or null when it couldn't
    let favorites = null;
    document.addEventListener('favorites', ev => { favorites = ev.detail; });
    // app-game tells about every game that ends, and about a game's own challenge of the day
    document.addEventListener('daily-done', ({ detail }) => {
        const games = doneToday();
        if (!games.includes(detail.id)) webui.setData(DONE, { seed: today(), games: [...games, detail.id] });
        document.dispatchEvent(new CustomEvent('dailies'));
    });

    /* A button that opens a daily challenge the player hasn't finished today and starts it: a favorite of theirs first, then
       the one most players have as a favorite. It says so when none is left. */
    webui.define('app-next-daily', {
        preload: 'icon app:favorite',
        flags: ['hidden'],
        constructor() {
            const t = this;
            t._button = t.template.querySelector('button');
            t._said = t.template.querySelector('p');
            t._onDailies = () => t.show();
            t._button.addEventListener('click', () => t.go());
        },
        connected() { this.reconnected(); },
        reconnected() {
            document.addEventListener('dailies', this._onDailies);
            this.show();
        },
        disconnected() { document.removeEventListener('dailies', this._onDailies); },
        attrChanged() { this.show(); },
        /* Nothing is loaded for a button that isn't shown. */
        async show() {
            const t = this;
            if (t.hidden || !t.isConnected) return;
            document.dispatchEvent(new CustomEvent('favorites-load'));
            try {
                const { total, left } = await t.counts();
                t._button.hidden = !left;
                t._said.innerText = left ? '' : 'You\'ve finished every daily challenge for today!';
                t.dispatchEvent(new CustomEvent('counted', { detail: { total, done: total - left } }));
            } catch { /* the button tries again */ }
        },
        async counts() {
            const dailies = (await allGames()).filter(game => game.daily);
            const done = doneToday();
            return { total: dailies.length, left: dailies.filter(game => !done.includes(game.id)).length };
        },
        /* The game to play next, or nothing when every one is finished. Those that come out even are taken by chance, so it
           isn't the same one for everybody. */
        pick(games, done, { counts = {}, mine = [] } = {}, here = '') {
            const left = games.filter(game => game.daily && !done.includes(game.id));
            const others = left.filter(game => game.id !== here);
            const rank = game => [mine.includes(game.id) ? 1 : 0, counts[game.id] || 0, Math.random()];
            return (others.length ? others : left).map(game => [rank(game), game.id])
                .sort(([a], [b]) => b[0] - a[0] || b[1] - a[1] || b[2] - a[2])[0]?.[1];
        },
        async go() {
            const t = this;
            t._button.disabled = true;
            try {
                const here = location.pathname.match(/^\/games\/([\w-]+)$/)?.[1];
                const id = t.pick(await allGames(), doneToday(), favorites || {}, here);
                if (!id) return t.show();
                const game = t.getRootNode().host;
                // (app-game takes this up when it opens)
                webui.setData('app-start-daily', { id, full: !!game?.hasAttribute('full') });
                t.dispatchEvent(new CustomEvent('leave', { bubbles: true, composed: true }));
                if (id === here) document.dispatchEvent(new CustomEvent('daily-again'));
                else webui.navigateTo(`/games/${id}`);
            } catch {
                t._said.innerText = 'The next one couldn\'t be opened. Please try again.';
            } finally {
                t._button.disabled = false;
            }
        },
        shadowTemplate: `
<button type="button"><webui-icon icon="calendar"></webui-icon><span>Next Daily Challenge</span></button>
<p aria-live="polite"></p>
<style type="text/css">
:host { display:block; }
:host([hidden]), [hidden] { display:none !important; }
button { display:inline-flex; align-items:center; justify-content:center; gap:8px; box-sizing:border-box; width:100%; min-height:44px; padding:0 14px; border:0; border-radius:14px; font:inherit; font-weight:bold; cursor:pointer; color:var(--color-success-offset, #fff); --theme-color-offset:currentColor; background:var(--color-success, #1a8a0f) linear-gradient(rgb(255 255 255 / 24%), rgb(255 255 255 / 6%) 48%, transparent 52%); box-shadow:inset 0 1px 0 rgb(255 255 255 / 35%), 0 3px 0 color-mix(in srgb, var(--color-success, #1a8a0f) 62%, #000); text-shadow:0 1px 1px rgb(0 0 0 / 35%); }
button:active:not(:disabled) { transform:translateY(3px); box-shadow:none; }
@media (hover:hover) { button:hover:not(:disabled) { filter:brightness(1.12); } }
button:focus-visible { outline:var(--focus-outline, 3px solid currentColor); outline-offset:var(--focus-offset, 2px); }
p { margin:0; font-weight:bold; }
p:empty { display:none; }
</style>
`
    });
}
