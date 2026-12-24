import { test, expect, openPage, mount } from './support/site.mjs';

// app-game plays a game's notes by the clock sounds go by, so music stays on the beat however late a frame's message comes.
// jsdom makes no sounds, so this is a stand-in that writes down when each tone starts.

async function hear(page, moments) {
    await openPage(page, '/about');
    await mount(page, '<app-game></app-game>');
    return page.evaluate(async moments => {
        await customElements.whenDefined('app-game');
        const heard = [];
        const clock = { currentTime: 0 };
        const value = () => ({ value: 0, setValueAtTime(v) { this.value = v; }, linearRampToValueAtTime() { }, exponentialRampToValueAtTime() { } });
        const node = more => ({ connect: to => to, ...more });
        window.AudioContext = class {
            state = 'running';
            destination = {};
            get currentTime() { return clock.currentTime; }
            createGain() { return node({ gain: value() }); }
            createDynamicsCompressor() { return node({ threshold: value(), ratio: value() }); }
            createBiquadFilter() { return node({ frequency: value(), Q: value() }); }
            createOscillator() { const tone = node({ frequency: value(), detune: value(), start: at => heard.push([at, Math.round(tone.frequency.value)]), stop() { } }); return tone; }
        };
        const el = document.querySelector('app-game');
        for (const [at, now, notes] of moments) {
            clock.currentTime = at;
            el.playNotes({ now, notes: notes.map(n => ({ sound: 'bass', up: 0, time: null, loud: 1, ...n })) }, { bass: { from: 100 } });
        }
        return heard;
    }, moments);
}

test('notes are evenly apart when the messages that bring them are not', async ({ page }) => {
    const moments = [0, 0.05, 0.004, 0.03, 0.06, 0.01, 0.045, 0.02].map((late, i) => [10 + i * 0.25 + late, i * 0.25, [{ at: (i + 1) * 0.25 }]]);
    const heard = (await hear(page, moments)).map(([at]) => at);
    expect(heard).toHaveLength(8);
    for (let i = 1; i < 8; i++) expect(Math.abs(heard[i] - heard[i - 1] - 0.25)).toBeLessThan(0.003);
});

test('an octave up is twice as high', async ({ page }) => {
    expect((await hear(page, [[1, 0, [{ at: 0.2 }, { at: 0.2, up: 12 }, { at: 0.2, up: -12 }]]])).map(([, pitch]) => pitch)).toEqual([100, 200, 50]);
});

test('after a pause the music goes on from where it was, and what is long over is never heard', async ({ page }) => {
    const heard = await hear(page, [[1, 0, [{ at: 0.25 }]], [60, 0.25, [{ at: 0.5 }, { at: 0.01 }]]]);
    expect(heard.map(([at]) => at)).toEqual([1.25, 60.25]);
});
