"use strict"
{
    /* Draws a small picture one square at a time, for Fabric Creator Web. A picture is rows of letters, each a color, and
       `.` for none. `show(rows, colors)` takes the colors by letter, and `change` fires with the new rows in `detail`. */
    webui.define("app-creator-pixels", {
        constructor() {
            const t = this;
            t._board = t.template.querySelector('.board');
            t._colors = t.template.querySelector('.colors');
            t._wide = t.template.querySelector('[name="cols"]');
            t._high = t.template.querySelector('[name="rows"]');
        },
        connected() {
            const t = this;
            const paint = ev => {
                const cell = t.shadowRoot.elementFromPoint(ev.clientX, ev.clientY)?.closest('[data-at]');
                if (!cell) return;
                const [row, col] = cell.dataset.at.split(',').map(Number);
                if (ev.type === 'pointerdown') t._paint = t._rows[row][col] === t._letter ? '.' : t._letter;
                t.set(row, col, t._paint);
            };
            t._board.addEventListener('pointerdown', ev => { ev.preventDefault(); t._painting = true; paint(ev); });
            t._board.addEventListener('pointermove', ev => { if (t._painting) paint(ev); });
            const stop = () => {
                if (!t._painting) return;
                t._painting = false;
                t.tell();
            };
            t._board.addEventListener('pointerup', stop);
            t._board.addEventListener('pointercancel', stop);
            t._board.addEventListener('pointerleave', stop);
            const resize = () => {
                const [rows, cols] = [t._high, t._wide].map(input => Math.min(Math.max(Math.round(input.value) || 1, 1), 120));
                t._rows = Array.from({ length: rows }, (_, r) => (t._rows[r] || '').padEnd(cols, '.').slice(0, cols));
                t.draw();
                t.tell();
            };
            t._high.addEventListener('change', resize);
            t._wide.addEventListener('change', resize);
        },
        show(rows, colors) {
            const t = this;
            t._rows = [...rows];
            t._palette = colors;
            t._letter = Object.keys(colors)[0];
            t._colors.replaceChildren(...Object.entries(colors).map(([letter, color]) => {
                const button = webui.create('button', { type: 'button', 'aria-label': `Color ${letter}`, 'aria-pressed': `${letter === t._letter}`, text: letter });
                button.style.background = color;
                button.addEventListener('click', () => {
                    t._letter = letter;
                    for (const other of t._colors.children) other.setAttribute('aria-pressed', `${other === button}`);
                });
                return button;
            }));
            t.draw();
        },
        draw() {
            const t = this;
            const cols = t._rows[0]?.length || 1;
            t._wide.value = cols;
            t._high.value = t._rows.length;
            t._board.style.gridTemplateColumns = `repeat(${cols}, 1fr)`;
            t._board.replaceChildren(...t._rows.flatMap((row, r) => [...row].map((letter, c) => {
                const cell = document.createElement('i');
                cell.dataset.at = `${r},${c}`;
                cell.style.background = t._palette[letter] || '';
                return cell;
            })));
        },
        set(row, col, letter) {
            const t = this;
            const line = t._rows[row];
            if (line[col] === letter) return;
            t._rows[row] = line.slice(0, col) + letter + line.slice(col + 1);
            t._board.children[row * line.length + col].style.background = t._palette[letter] || '';
        },
        tell() { this.dispatchEvent(new CustomEvent('change', { detail: [...this._rows] })); },
        shadowTemplate: `
<div class="colors" role="group" aria-label="Colors"></div>
<div class="board"></div>
<p><label>Columns <input name="cols" type="number" min="1" max="120"></label> <label>Rows <input name="rows" type="number" min="1" max="120"></label></p>
<style type="text/css">
:host { display:block; max-width:360px; }
.board { display:grid; gap:1px; touch-action:none; background:#8888; border:1px solid #8888; cursor:crosshair; }
i { aspect-ratio:1; background:#fff; }
.colors { display:flex; flex-wrap:wrap; gap:4px; margin-bottom:6px; }
.colors button { width:36px; height:36px; border:2px solid #fff; border-radius:6px; cursor:pointer; color:#fff; text-shadow:0 0 3px #000, 0 0 3px #000; font-weight:bold; }
.colors button[aria-pressed="true"] { outline:3px solid #1546c0; }
.colors button:focus-visible, input:focus-visible { outline:var(--focus-outline, 3px solid #1546c0); outline-offset:var(--focus-offset, 2px); }
input { font:inherit; width:4.5em; padding:6px; border-radius:6px; border:1px solid #8888; }
</style>
`
    });
}
