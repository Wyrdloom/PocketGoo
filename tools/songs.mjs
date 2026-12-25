// Writes webapp/root_files/music/songs.json, the list the jukebox shows, from the songs beside it: `npm run songs` after adding
// or changing one. tests/unit/music.test.mjs fails when it's out of step.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const FOLDER = fileURLToPath(new URL('../webapp/root_files/music/', import.meta.url));
const LIST = 'songs.json';
// The moods in the order they're shown.
const MOODS = ['Cheerful', 'Silly', 'Lively', 'Adventure', 'Cozy', 'Focus', 'Night'];

/** What the jukebox needs to know of each song. `seconds` is its first time through, and `round` each one after that. */
export function listSongs() {
    return readdirSync(FOLDER).filter(name => name.endsWith('.json') && name !== LIST).map(name => {
        const song = JSON.parse(readFileSync(FOLDER + name, 'utf8'));
        const id = name.slice(0, -5);
        for (const needed of ['title', 'mood']) if (!song[needed]) throw new Error(`${name} needs a ${needed}`);
        if (!MOODS.includes(song.mood)) throw new Error(`${name}: ${song.mood} isn't one of the moods: ${MOODS.join(', ')}`);
        // (`jukebox` is the moment it's played for there, in a song that follows a game)
        const moment = song.jukebox || {};
        const { tempo } = song;
        const pace = typeof tempo === 'number' ? tempo : tempo.from + (tempo.to - tempo.from) * (moment[tempo.input] || 0);
        const lasts = sections => Math.round(sections.reduce((bars, { bars: more }) => bars + more, 0) * song.beats_per_bar * 600 / pace) / 10;
        return { id, title: song.title, mood: song.mood, seconds: lasts(song.sections), round: lasts(song.sections.slice(song.loop_from)), moment };
    }).sort((a, b) => MOODS.indexOf(a.mood) - MOODS.indexOf(b.mood) || a.title.localeCompare(b.title));
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
    const songs = listSongs();
    writeFileSync(FOLDER + LIST, `${JSON.stringify(songs, null, 4)}\n`);
    console.log(`${songs.length} songs`);
}
