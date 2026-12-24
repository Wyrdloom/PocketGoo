"use strict"
/* One game in an app-games list: its picture, then its icon and name, and what it's about where there's room. Its link is its
   own content, `<a slot="name" href="/games/gloop">Gloop</a>`, so search engines read it, and covers the whole tile. */
webui.define('app-game-tile', {
    preload: 'app:favorite',
    attr: ['game', 'image', 'icon', 'theme'],
    constructor() {
        const t = this;
        t._image = t.template.querySelector('img');
        t._favorite = t.template.querySelector('app-favorite');
        [t._alone, t._icon] = t.template.querySelectorAll('webui-icon');
        t._image.addEventListener('error', () => { t._image.hidden = true; });
    },
    connected() {
        if (!this.hasAttribute('role')) this.setAttribute('role', 'listitem');
        this.show();
    },
    attrChanged() { this.show(); },
    show() {
        const t = this;
        const game = t.getAttribute('game') || '';
        if (t._favorite.getAttribute('game') !== game) t._favorite.setAttribute('game', game);
        const [image, icon] = [t.getAttribute('image') || '', t.getAttribute('icon') || ''];
        if (t._image.getAttribute('src') !== image) {
            t._image.hidden = !image;
            t._image.setAttribute('src', image);
        }
        if (icon && t._icon.getAttribute('icon') !== icon) for (const at of [t._icon, t._alone]) at.setAttribute('icon', icon);
        t._icon.hidden = t._alone.hidden = !icon;
    },
    shadowTemplate: `
<div class="picture"><webui-icon class="alone" aria-hidden="true"></webui-icon><img alt="" loading="lazy" hidden></div>
<app-favorite></app-favorite>
<div class="name"><webui-icon hidden></webui-icon><slot name="name"></slot></div>
<div class="about"><slot></slot></div>
<style type="text/css">
:host { position:relative; display:flex; flex-direction:column; min-width:0; overflow:hidden; border-radius:18px; color:var(--color-surface-offset, #fff); background:var(--color-surface, #3d3d3d); box-shadow:0 4px 0 color-mix(in srgb, var(--theme-color, #888) 70%, #000), 0 6px 14px rgb(0 0 0 / 35%); transition:transform 0.18s ease-out, box-shadow 0.18s ease-out; }
[hidden] { display:none !important; }
.picture { position:relative; aspect-ratio:1; overflow:hidden; background:var(--color-shade, rgba(125, 125, 125, 0.2)); }
/* (Shows only where there's no picture) */
.alone { position:absolute; left:50%; top:50%; transform:translate(-50%, -50%); font-size:5em; opacity:0.35; }
img { position:relative; display:block; width:100%; height:100%; object-fit:cover; transition:transform 0.35s ease-out; }
.name { display:flex; align-items:center; gap:8px; min-height:44px; padding:4px 12px; font-size:1.1em; font-weight:bold; line-height:1.15; color:var(--theme-color-offset, #fff); background:var(--theme-color, #555); }
webui-icon { flex:none; }
/* (Over the link, which covers the tile) */
app-favorite { position:absolute; top:6px; right:6px; z-index:1; min-height:44px; border-radius:22px; color:#fff; background:rgb(0 0 0 / 62%); }
/* (Over the page's own link styles: the name is on a bar, and the whole tile is the link) */
::slotted(a) { min-width:0; color:inherit !important; text-decoration:none !important; outline:none; }
::slotted(a)::after { content:""; position:absolute; inset:0; }
.about { flex:1; padding:10px 12px 14px; font-size:0.92em; line-height:1.35; }
.about ::slotted(p) { margin:0; }
:host(:focus-within) { outline:var(--focus-outline, 3px solid currentColor); outline-offset:var(--focus-offset, 2px); }
:host(:active) { transform:translateY(3px); box-shadow:0 1px 0 color-mix(in srgb, var(--theme-color, #888) 70%, #000), 0 2px 6px rgb(0 0 0 / 35%); }
@media (hover:hover) {
:host(:hover) { transform:translateY(-4px); box-shadow:0 8px 0 color-mix(in srgb, var(--theme-color, #888) 70%, #000), 0 14px 22px rgb(0 0 0 / 40%); }
:host(:hover) img { transform:scale(1.06); }
}
/* (The picture and name say enough on a phone, where twice as many fit without the words) */
@media (max-width:600px) { .about { display:none; } .name { padding:4px 9px; gap:6px; font-size:1em; } }
@media (prefers-reduced-motion:reduce) { :host, img { transition:none; } :host(:hover), :host(:hover) img { transform:none; } }
</style>
`
});
