// Makes the notes of songs for app-music (webapp/wc/music.js), away from the page and from the game's own worker. The music
// itself is Rust (music/, a small WebAssembly file of its own); this only passes messages.
import wasmInit, { Music } from '/band/music.js';

const ready = wasmInit();
// How far past what was asked for notes are made ahead (seconds), and how much of that in one go, so a question is never
// kept waiting for long.
const AHEAD = 8;
const PIECE = 0.5;

let band = null;
// The song that's playing, so nothing that was for the last one reaches it.
let deck = 0;
let asked = 0;
let made = 0;
let waiting = 0;

// New notes go to the page as they are, not copied.
function hand(more = {}) {
    const notes = [...band.fresh()].map(number => [number, band.samples(number)]);
    const dropped = [...band.dropped()];
    if (notes.length || dropped.length || more.cues) postMessage({ deck, notes, dropped, ...more }, notes.map(([, samples]) => samples.buffer));
}

function goAhead() {
    clearTimeout(waiting);
    if (!band || made >= asked + AHEAD) return;
    waiting = setTimeout(() => {
        made = Math.max(made, asked) + PIECE;
        band.ready(made);
        hand();
        goAhead();
    });
}

const actions = {
    async song({ src, moment }) {
        const mine = deck;
        const answer = await fetch(src, { cache: 'no-cache' });
        if (!answer.ok) throw new Error(`${src} answered ${answer.status}`);
        const text = await answer.text();
        await ready;
        if (mine !== deck) return;
        band = new Music(text);
        for (const [name, value] of Object.entries(moment)) band.set(name, value);
        postMessage({ deck, open: true });
    },
    set({ moment }) {
        if (!band) return;
        for (const [name, value] of Object.entries(moment)) band.set(name, value);
    },
    // The notes up to a moment of the song, and the sounds they're played from.
    play({ until }) {
        if (!band) return;
        asked = until;
        const cues = band.play(until);
        hand({ cues, until, echo: [...band.echo()] });
        goAhead();
    },
    stop() { },
};

self.onmessage = async ({ data }) => {
    if (data.deck !== deck) {
        clearTimeout(waiting);
        band?.free();
        band = null;
        deck = data.deck;
        asked = made = 0;
    }
    const mine = deck;
    try {
        await actions[data.act](data);
    } catch (error) {
        postMessage({ deck: mine, failed: `${error?.message || error}` });
    }
};
