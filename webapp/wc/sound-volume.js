"use strict"
{
    const VOLUME = 'session-sound-volume';
    const QUIET = 'session-game-quiet';
    let audio;
    /* How loud games' own sounds are, from 0 to 1, apart from the music. app-game plays them, and is told of a change with a
       `sound-volume` event on the document. Turning it up also turns sounds on, when they were off. */
    webui.define('app-sound-volume', {
        preload: 'icon',
        constructor() {
            const t = this;
            t._slider = t.template.querySelector('input');
            t._onChange = () => t.show();
            t._slider.addEventListener('input', () => {
                const volume = t._slider.valueAsNumber / 100;
                webui.setData(VOLUME, volume);
                webui.setData(QUIET, volume === 0);
                document.dispatchEvent(new CustomEvent('sound-volume'));
            });
            // (Let go of, it plays a blip as loud as games now are)
            t._slider.addEventListener('change', () => t.blip(t._slider.valueAsNumber / 100));
        },
        connected() { this.reconnected(); },
        reconnected() {
            document.addEventListener('sound-volume', this._onChange);
            this.show();
        },
        disconnected() { document.removeEventListener('sound-volume', this._onChange); },
        show() {
            // (Not while it's being dragged, or it would fight the finger)
            if (this.shadowRoot?.activeElement === this._slider) return;
            this._slider.value = webui.getData(QUIET) ? '0' : `${Math.round((webui.getData(VOLUME) ?? 1) * 100)}`;
        },
        blip(volume) {
            if (!window.AudioContext || !volume) return;
            audio ??= new AudioContext();
            audio.resume().catch(() => { });
            const tone = audio.createOscillator();
            const level = audio.createGain();
            const now = audio.currentTime;
            tone.frequency.setValueAtTime(420, now);
            tone.frequency.exponentialRampToValueAtTime(760, now + 0.12);
            level.gain.setValueAtTime(0.15 * volume ** 2, now);
            level.gain.exponentialRampToValueAtTime(0.0001, now + 0.16);
            tone.connect(level).connect(audio.destination);
            tone.start(now);
            tone.stop(now + 0.18);
        },
        shadowTemplate: `
<label><webui-icon icon="volume-low"></webui-icon><input type="range" min="0" max="100" step="5" value="100" aria-label="Sound effects volume"><webui-icon icon="volume"></webui-icon></label>
<style type="text/css">
:host { display:block; }
label { display:flex; align-items:center; gap:10px; }
input { flex:1; min-width:0; height:28px; margin:0; accent-color:var(--color-button, #0b78ce); cursor:pointer; }
input:focus-visible { outline:var(--focus-outline, 3px solid currentColor); outline-offset:var(--focus-offset, 2px); }
</style>
`
    });
}
