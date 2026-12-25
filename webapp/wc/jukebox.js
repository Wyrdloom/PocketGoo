"use strict"
{
    const tell = detail => document.dispatchEvent(new CustomEvent('jukebox', { detail }));

    /* The site's songs, by mood, to play while doing anything on the site. app-music does the playing, so a song goes on when
       this is closed or another page opens. Playing a song turns music on. */
    webui.define('app-jukebox', {
        preload: 'icon app:music',
        constructor() {
            const t = this;
            const find = selector => t.template.querySelector(selector);
            t._title = find('.title');
            t._mood = find('.mood');
            t._play = find('[name="play"]');
            t._icon = find('[name="play"] webui-icon');
            t._list = find('.songs');
            t._volume = find('input');
            t._problem = find('.problem');
            t._now = find('.now');
            t._onNow = ({ detail }) => t.show(detail);
            t._play.addEventListener('click', () => tell(t._playing ? { pause: true } : { play: 'on' }));
            find('[name="back"]').addEventListener('click', () => tell({ skip: -1 }));
            find('[name="skip"]').addEventListener('click', () => tell({ skip: 1 }));
            t._volume.addEventListener('input', () => tell({ volume: t._volume.valueAsNumber / 100 }));
            t._list.addEventListener('click', ev => {
                const song = ev.target.closest?.('button')?.value;
                if (song) tell(t._playing && song === t._song ? { pause: true } : { play: song });
            });
        },
        connected() { this.reconnected(); },
        async reconnected() {
            document.addEventListener('music-now', this._onNow);
            await customElements.whenDefined('app-music');
            if (this.isConnected) tell();
        },
        disconnected() { document.removeEventListener('music-now', this._onNow); },
        show({ songs, song, playing, volume, problem, waits }) {
            const t = this;
            const names = songs.map(({ id }) => id).join();
            if (names !== t._names) {
                t._names = names;
                t.list(songs);
            }
            const now = songs.find(({ id }) => id === song);
            [t._song, t._playing] = [song, playing];
            t._title.innerText = now ? now.title : 'Pick a song';
            t._mood.innerText = !now ? '' : waits ? 'Press play to go on' : playing ? `Playing \u00b7 ${now.mood}` : now.mood;
            t._now.toggleAttribute('playing', playing);
            t._now.toggleAttribute('waits', waits);
            t._play.setAttribute('aria-label', playing ? 'Pause' : 'Play');
            t._icon.setAttribute('icon', playing ? 'pause' : 'play');
            t._problem.innerText = problem;
            // (Not while it's being dragged, or it would fight the finger)
            if (t.shadowRoot.activeElement !== t._volume) t._volume.value = `${Math.round(volume * 100)}`;
            for (const button of t._list.querySelectorAll('button')) {
                const on = button.value === song;
                button.toggleAttribute('playing', on && playing);
                button.setAttribute('aria-pressed', `${on && playing}`);
            }
        },
        list(songs) {
            const moods = [...new Set(songs.map(({ mood }) => mood))];
            this._list.replaceChildren(...moods.map((mood, i) => {
                const group = webui.create('section', { 'aria-labelledby': `mood-${i}` });
                group.append(webui.create('h4', { id: `mood-${i}`, text: mood }), ...songs.filter(one => one.mood === mood).map(({ id, title }) => {
                    const button = webui.create('button', { type: 'button', value: id });
                    const bars = webui.create('span', { class: 'bars', 'aria-hidden': 'true' });
                    bars.append(webui.create('i'), webui.create('i'), webui.create('i'));
                    button.append(webui.create('span', { text: title }), bars);
                    return button;
                }));
                return group;
            }));
        },
        shadowTemplate: `
<div class="now">
<div role="status"><b class="title">Pick a song</b><span class="mood"></span></div>
<div class="keys">
<button name="back" type="button" aria-label="Song before"><webui-icon icon="forward" flip="x"></webui-icon></button>
<button name="play" type="button" aria-label="Play"><webui-icon icon="play"></webui-icon></button>
<button name="skip" type="button" aria-label="Next song"><webui-icon icon="forward"></webui-icon></button>
</div>
<label><webui-icon icon="volume-low"></webui-icon><input type="range" min="0" max="100" step="5" value="70" aria-label="Music volume"><webui-icon icon="volume"></webui-icon></label>
</div>
<p class="problem" role="alert"></p>
<div class="songs"></div>
<style type="text/css">
:host { display:grid; grid-template-columns:minmax(0, 1fr); gap:12px; }
/* (Icons take the color of the text they stand by, whatever the theme) */
button { font:inherit; cursor:pointer; border:0; --theme-color-offset:currentColor; }
button:focus-visible, input:focus-visible { outline:var(--focus-outline, 3px solid currentColor); outline-offset:var(--focus-offset, 2px); }
.now { display:grid; grid-template-columns:minmax(0, 1fr); gap:12px; padding:14px; border-radius:20px; color:#fff; --theme-color-offset:currentColor; background:linear-gradient(rgb(255 255 255 / 14%), transparent 45%), var(--jukebox-color, color-mix(in srgb, var(--color-tertiary, #7d0b77) 70%, #000)); box-shadow:inset 0 1px 0 rgb(255 255 255 / 30%), 0 4px 10px rgb(0 0 0 / 35%); }
[role="status"] { display:grid; justify-items:center; text-align:center; gap:2px; }
.title { font-size:1.2em; line-height:1.2; }
.mood { min-height:1.3em; font-size:0.9em; opacity:0.9; }
.keys { display:flex; align-items:center; justify-content:center; gap:14px; }
.keys button { display:grid; place-items:center; width:46px; height:46px; padding:0; border-radius:50%; font-size:1.15em; color:var(--color-button-offset, #fff); background:var(--color-button, #0b78ce) linear-gradient(rgb(255 255 255 / 24%), rgb(255 255 255 / 6%) 48%, transparent 52%); box-shadow:inset 0 1px 0 rgb(255 255 255 / 35%), 0 3px 0 color-mix(in srgb, var(--color-button, #0b78ce) 62%, #000); }
.keys [name="play"] { width:62px; height:62px; font-size:1.6em; }
.keys button:active { transform:translateY(3px); box-shadow:none; }
label { display:flex; align-items:center; gap:10px; }
input { flex:1; min-width:0; height:28px; margin:0; accent-color:#fff; cursor:pointer; }
.problem { margin:0; }
.problem:empty { display:none; }
.songs, section { display:grid; grid-template-columns:minmax(0, 1fr); gap:8px; }
/* (A long list scrolls by itself, so what's under it in the panel stays near) */
.songs { gap:14px; max-height:23em; overflow-y:auto; overscroll-behavior:auto; scrollbar-width:thin; }
h4 { margin:0; font-size:0.95em; opacity:0.85; }
section button { display:flex; align-items:center; justify-content:space-between; gap:10px; min-height:44px; padding:8px 14px; border-radius:14px; text-align:left; font-weight:bold; color:var(--color-surface-offset, #fff); background:var(--color-surface, #3d3d3d); box-shadow:inset 0 1px 0 rgb(255 255 255 / 18%); }
section button[playing] { color:var(--color-success-offset, #fff); background:var(--color-success, #19890d); }
.now[waits] [name="play"] { outline:3px solid #fff; outline-offset:3px; }
@media (hover:hover) { button:hover { filter:brightness(1.15); } }
.bars { display:none; align-items:flex-end; gap:3px; height:18px; }
[playing] .bars { display:flex; }
.bars i { width:4px; height:40%; border-radius:2px; background:currentColor; transform-origin:bottom; }
.bars i:nth-child(2) { height:100%; }
.bars i:nth-child(3) { height:65%; }
@media (prefers-reduced-motion:no-preference) {
.bars i { animation:dance 0.7s ease-in-out infinite alternate; }
.bars i:nth-child(2) { animation-duration:0.53s; }
.bars i:nth-child(3) { animation-duration:0.86s; }
}
@keyframes dance { from { transform:scaleY(1); } to { transform:scaleY(0.35); } }
</style>
`
    });
}
