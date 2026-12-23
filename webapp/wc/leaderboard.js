"use strict"
{
    const NOT_LOADED = 'The leaderboard couldn\'t be loaded. Please try again later.';
    const NOT_SAVED = 'That couldn\'t be saved. Please try again later.';
    // The version of the puzzle makers, so times for a changed puzzle can be told apart.
    const GENERATOR = 1;
    const two = number => `${number}`.padStart(2, '0');
    const today = () => {
        const day = new Date();
        return `${day.getFullYear()}-${two(day.getMonth() + 1)}-${two(day.getDate())}`;
    };
    // Fastest times are close, so these show tenths of a second.
    const timeText = ms => {
        const tenths = Math.floor(ms / 100);
        const seconds = Math.floor(tenths / 10);
        const [h, m] = [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60];
        return `${h ? `${h}:${two(m)}` : m}:${two(seconds % 60)}.${tenths % 10}`;
    };

    /* The fastest times for today's daily puzzle, beside the app-game that plays it. It tells the API when a signed-in
       player starts and finishes, and lets them choose the name others see, if any. Names are always shown as text. */
    webui.define('app-leaderboard', {
        preload: 'button toggle-icon',
        attr: ['game'],
        constructor() {
            const t = this;
            const find = selector => t.template.querySelector(selector);
            t._list = find('ol');
            t._message = find('.message');
            t._mine = find('.mine');
            t._guest = find('.guest');
            t._player = find('form');
            t._name = find('input');
            t._shown = find('webui-toggle-icon');
            t._save = find('[name="save"]');
            t._remove = find('[name="remove"]');
            t._said = find('[role="status"]');
            t._onBegin = ev => t.began(ev);
            t._onFinish = ev => t.finished(ev);
        },
        connected() {
            const t = this;
            t._player.addEventListener('submit', ev => { ev.preventDefault(); t.savePlayer(); });
            t._save.addEventListener('click', () => t.savePlayer());
            t._remove.addEventListener('click', () => t.confirmRemove());
            t.reconnected();
            t._signedIn = webui.isSignedIn;
            t.setAttribute('data-subscribe', 'session-user-role:setRole');
            t.refresh();
        },
        reconnected() {
            document.addEventListener('begin', this._onBegin);
            document.addEventListener('finish', this._onFinish);
        },
        disconnected() {
            document.removeEventListener('begin', this._onBegin);
            document.removeEventListener('finish', this._onFinish);
        },
        setRole() {
            const t = this;
            if (t._signedIn === webui.isSignedIn) return;
            t._signedIn = webui.isSignedIn;
            t.refresh();
        },
        refresh() {
            const t = this;
            t._guest.hidden = t._signedIn;
            t._player.hidden = !t._signedIn;
            t.loadTimes();
            if (t._signedIn) t.loadPlayer();
        },
        /* Only the daily puzzle at its first level has a leaderboard. */
        counts(ev) {
            const { daily, level, id } = ev.detail || {};
            return daily && level === 0 && id === this.getAttribute('game');
        },
        async began(ev) {
            const t = this;
            if (!t.counts(ev) || !webui.isSignedIn || ev.detail.solved) return;
            const { id: game, date } = ev.detail;
            t._starting = webui.fetchApi('pocketgoo/daily/start', { game, date }).catch(() => { });
        },
        async finished(ev) {
            const t = this;
            if (!t.counts(ev) || !ev.detail.won || !ev.detail.timed) return;
            if (!webui.isSignedIn) { t.say('Sign in before you start the next one to have your time saved.'); return; }
            const { id: game, date, played } = ev.detail;
            t.say('Saving your time...');
            // (The start has to be there first)
            await t._starting;
            const answer = await t.call('pocketgoo/daily/finish', { game, date, played, generator: GENERATOR }, 'POST', 'Your time couldn\'t be saved.');
            if (answer.ok) {
                const { rank, players } = answer.body;
                t.say(t._shown.value ? `Your time is saved. You're number ${rank} of ${players}.` : 'Your time is saved. Only you can see it.');
            } else {
                t.say(answer.message);
            }
            t.loadTimes();
        },
        /* Calls the API, and gives { ok, status, body, message }, with words to show for anything that fails. */
        async call(url, data, method, failed) {
            try {
                const response = await webui.fetchApi(url, data, method);
                const text = await response.text();
                if (response.ok) return { ok: true, status: response.status, body: text ? JSON.parse(text) : null };
                const message = response.status === 401 ? 'Please sign in again.' : response.status < 500 && text ? text : failed;
                return { ok: false, status: response.status, message };
            } catch {
                return { ok: false, status: 0, message: failed };
            }
        },
        async loadTimes() {
            const t = this;
            const load = t._load = {};
            const game = t.getAttribute('game');
            const answer = await t.call(`pocketgoo/daily/leaderboard?game=${encodeURIComponent(game)}&date=${today()}`, null, 'GET', NOT_LOADED);
            if (load !== t._load) return;
            const { top = [], me = null } = answer.ok ? answer.body : {};
            t._list.replaceChildren(...top.map(row => {
                const item = webui.create('li', row.me ? { class: 'me', 'aria-current': 'true' } : {});
                item.append(...[['rank', `${row.rank}`], ['name', row.name], ['time', timeText(row.played)]].map(([kind, text]) => webui.create('span', { class: kind, text })));
                return item;
            }));
            t._list.hidden = !top.length;
            t._message.innerText = !answer.ok ? NOT_LOADED : top.length ? '' : 'No times yet today. Yours could be the first.';
            t._mine.innerText = me ? `Your time today: ${timeText(me.played)}${me.rank ? `, number ${me.rank}` : ''}` : '';
        },
        async loadPlayer() {
            const t = this;
            const answer = await t.call('pocketgoo/player', null, 'GET', 'Your player name couldn\'t be loaded.');
            if (answer.ok) t.showPlayer(answer.body);
            else t.say(answer.message);
        },
        showPlayer({ name, shown }) {
            this._name.value = name || '';
            this._shown.value = !!shown;
        },
        async savePlayer() {
            const t = this;
            const name = t._name.value.trim();
            const shown = !!t._shown.value;
            if (shown && name.length < 2) { t.say('Choose a name of 2 to 20 characters to be shown on leaderboards.'); return; }
            const answer = await t.call('pocketgoo/player', { name, shown }, 'PUT', NOT_SAVED);
            if (!answer.ok) { t.say(answer.message); return; }
            t.showPlayer(answer.body);
            t.say(shown ? 'Saved. Your times are shown under this name.' : 'Saved. Only you can see your times.');
            t.loadTimes();
        },
        confirmRemove() {
            const t = this;
            webui.dialog.confirm('<p>Delete all of your times and your player name?</p><p>This can\'t be undone.</p>', async () => {
                const answer = await t.call('pocketgoo/daily/results', null, 'DELETE', 'Your times couldn\'t be deleted. Please try again later.');
                if (answer.ok) t.showPlayer({ name: '', shown: false });
                t.say(answer.ok ? 'Your times and player name are deleted.' : answer.message);
                t.loadTimes();
                return true;
            }).catch(() => { /* cancelled, so nothing is deleted */ });
        },
        say(text) { this._said.innerText = text; },
        shadowTemplate: `
<h2>Today's Fastest Times</h2>
<p class="message">Loading...</p>
<ol hidden></ol>
<p class="mine"></p>
<p class="guest" hidden>Sign in before you press Start to have your daily times saved.</p>
<form hidden>
<label>Name on leaderboards <input name="name" type="text" maxlength="20" autocomplete="off"></label>
<webui-toggle-icon label="Show my times to others" title-on="Hide my times from others" title-off="Show my times to others"></webui-toggle-icon>
<p class="note">Your times are saved for you either way. Others see them, under this name, only when this is on.</p>
<div><webui-button name="save" theme="primary">Save</webui-button>
<webui-button name="remove" theme="danger">Delete My Times</webui-button></div>
</form>
<p role="status"></p>
<style type="text/css">
:host { display:block; width:100%; max-width:600px; margin:24px auto 0; }
[hidden] { display:none !important; }
h2 { font-size:1.4em; margin:0 0 8px; }
p { margin:8px 0; }
p:empty { display:none; }
ol { list-style:none; margin:0; padding:0; }
li { display:flex; gap:12px; padding:8px 12px; border-radius:var(--corners, 8px); }
li:nth-child(odd) { background:var(--color-shade, rgba(125, 125, 125, 0.2)); }
li.me { font-weight:bold; outline:2px solid currentColor; outline-offset:-2px; }
.rank { min-width:2.5em; text-align:right; }
.name { flex:1; min-width:0; overflow-wrap:anywhere; }
.time { font-variant-numeric:tabular-nums; }
form { display:flex; flex-direction:column; gap:8px; margin-top:16px; }
form div { display:flex; flex-wrap:wrap; gap:8px; }
label { display:flex; flex-wrap:wrap; align-items:center; gap:8px; }
input { font:inherit; min-height:44px; padding:0 12px; box-sizing:border-box; flex:1; min-width:160px; border:1px solid currentColor; border-radius:var(--corners, 8px); color:#000; background-color:#fff; }
input:focus-visible { outline:var(--focus-outline, 3px solid currentColor); outline-offset:var(--focus-offset, 2px); }
.note { opacity:0.85; font-size:0.9em; }
</style>
`
    });
}
