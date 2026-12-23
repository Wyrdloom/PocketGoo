"use strict"
{
    const SMALLEST = 0.02;
    const round = value => Math.round(value * 1000) / 1000;

    /* A drawing board for Fabric Creator Web: boxes to drag around and resize. `show(items, options)` takes objects with
       x, y, w, and h from 0 to 1 across, and changes them as they're moved. */
    webui.define("app-creator-arrange", {
        constructor() {
            const t = this;
            t._area = t.template.querySelector('.area');
            t._items = [];
            t._chosen = -1;
        },
        connected() {
            const t = this;
            t._area.addEventListener('pointerdown', ev => {
                const box = ev.target.closest('.item');
                if (!box) { t.choose(-1); return; }
                const index = Number(box.dataset.index);
                t.choose(index);
                const item = t._items[index].item;
                const { width } = t._area.getBoundingClientRect();
                t._move = { item, box, width, sizing: ev.target.classList.contains('size'), x: ev.clientX, y: ev.clientY, was: { ...item } };
                t._area.setPointerCapture(ev.pointerId);
            });
            t._area.addEventListener('pointermove', ev => {
                const move = t._move;
                if (!move) return;
                const [dx, dy] = [(ev.clientX - move.x) / move.width, (ev.clientY - move.y) / move.width];
                t.change(move.item, move.was, dx, dy, move.sizing);
            });
            const drop = () => {
                if (!t._move) return;
                const { item, was } = t._move;
                t._move = null;
                if (['x', 'y', 'w', 'h'].some(side => item[side] !== was[side])) t.tell('change');
            };
            t._area.addEventListener('pointerup', drop);
            t._area.addEventListener('pointercancel', drop);
            t._area.addEventListener('focusin', ev => {
                const box = ev.target.closest('.item');
                if (box) t.choose(Number(box.dataset.index));
            });
            t._area.addEventListener('keydown', ev => {
                const ways = { ArrowLeft: [-0.01, 0], ArrowRight: [0.01, 0], ArrowUp: [0, -0.01], ArrowDown: [0, 0.01] };
                const way = ways[ev.key];
                const item = t._items[t._chosen]?.item;
                if (!way || !item) return;
                ev.preventDefault();
                // Shift with an arrow key changes the size.
                t.change(item, { ...item }, ...way, ev.shiftKey);
                t.tell('change');
            });
        },
        /* `items` has { item, name, look } for each box, and `height` is the board's, which is 1 across. */
        show(items, { height = 1, background = '', chosen = -1 } = {}) {
            const t = this;
            t._items = items;
            t._height = height;
            t._area.style.aspectRatio = `1 / ${height}`;
            t._area.style.background = background;
            t._area.replaceChildren(...items.map(({ name, look }, index) => {
                const box = webui.create('div', { class: 'item', tabindex: '0', role: 'button', 'aria-label': name, title: name });
                box.dataset.index = index;
                const inner = webui.create('div', { class: 'look' });
                if (look.text) inner.textContent = look.text;
                Object.assign(inner.style, look.style || {});
                box.append(inner, webui.create('div', { class: 'size' }));
                return box;
            }));
            t._chosen = -1;
            t.place();
            t.choose(chosen, true);
        },
        place() {
            const t = this;
            [...t._area.children].forEach((box, index) => {
                const { x = 0, y = 0, w = 0.1, h = 0.1 } = t._items[index].item;
                Object.assign(box.style, { left: `${x * 100}%`, top: `${y / t._height * 100}%`, width: `${w * 100}%`, height: `${h / t._height * 100}%` });
            });
        },
        change(item, was, dx, dy, sizing) {
            const t = this;
            if (sizing) {
                item.w = round(Math.max(was.w + dx, SMALLEST));
                item.h = round(Math.max(was.h + dy, SMALLEST));
            } else {
                item.x = round(was.x + dx);
                item.y = round(was.y + dy);
            }
            t.place();
            t.tell('moving');
        },
        choose(index, quiet) {
            const t = this;
            if (index === t._chosen) return;
            t._chosen = index;
            [...t._area.children].forEach((box, i) => { box.classList.toggle('chosen', i === index); });
            if (!quiet) t.tell('choose');
        },
        tell(name) { this.dispatchEvent(new CustomEvent(name, { detail: this._chosen })); },
        shadowTemplate: `
<div class="area"></div>
<style type="text/css">
:host { display:block; }
.area { position:relative; width:100%; overflow:hidden; border-radius:var(--corners, 8px); touch-action:none; outline:1px solid var(--color-shade, #8888); container-type:size; }
.item { position:absolute; cursor:move; outline:1px dashed #0008; box-shadow:0 0 0 1px #fff8; }
.look { width:100%; height:100%; display:grid; place-items:center; overflow:hidden; pointer-events:none; font-weight:bold; font-size:4cqw; line-height:1; text-align:center; }
.size { position:absolute; right:-6px; bottom:-6px; width:22px; height:22px; cursor:nwse-resize; display:none; border-radius:50%; background:#1546c0; border:3px solid #fff; box-sizing:border-box; }
.chosen { outline:3px solid #1546c0; z-index:1; }
.chosen .size { display:block; }
.item:focus-visible { outline:var(--focus-outline, 3px solid #1546c0); }
</style>
`
    });
}
