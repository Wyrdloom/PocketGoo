"use strict"
/* One step of an app-guide: a numbered picture, with what to do as its content. `ratio` is the picture's width for a height
   of 1, which keeps its place while it loads. The words say it all, so the picture is only for show. */
webui.define('app-guide-step', {
    attr: ['image', 'number', 'ratio'],
    constructor() {
        const t = this;
        t._image = t.template.querySelector('img');
        t._number = t.template.querySelector('b');
        t._image.addEventListener('error', () => { t._image.hidden = true; });
    },
    connected() {
        if (!this.hasAttribute('role')) this.setAttribute('role', 'listitem');
        this.show();
    },
    attrChanged() { this.show(); },
    show() {
        const t = this;
        const [image, number] = [t.getAttribute('image') || '', t.getAttribute('number') || ''];
        if (t._image.getAttribute('src') !== image) {
            t._image.hidden = !image;
            t._image.setAttribute('src', image);
        }
        t._image.style.aspectRatio = `${Number(t.getAttribute('ratio')) || 1}`;
        t._number.innerText = number;
        t._number.hidden = !number;
    },
    shadowTemplate: `
<img alt="" loading="lazy" hidden>
<div><b hidden></b><span><slot></slot></span></div>
<style type="text/css">
:host { display:block; min-width:0; }
[hidden] { display:none !important; }
img { display:block; width:100%; height:auto; object-fit:cover; border-radius:var(--corners, 8px); }
b { flex:none; min-width:1.7em; line-height:1.7em; text-align:center; border-radius:1em; background:var(--color-button, #0b78ce); color:var(--color-button-offset, #fff); }
div { display:flex; gap:8px; align-items:flex-start; margin-top:8px; }
span { min-width:0; }
</style>
`
});
