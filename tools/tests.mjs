// Lists every file of engine/tests in engine/tests/all.rs, which joins them into the one program that `cargo test` runs,
// and in engine/Cargo.toml, so one can still be run by itself: `cargo test --test goo_zoo`. Run it after adding, renaming,
// or removing one: `npm run tests`.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';

const engine = new URL('../engine/', import.meta.url);
const names = readdirSync(new URL('tests/', engine)).filter(name => name.endsWith('.rs') && name !== 'all.rs').map(name => name.slice(0, -3)).sort();

/** Writes a file's part from `mark` to its end again. */
function rewrite(path, mark, lines) {
    const file = new URL(path, engine), text = readFileSync(file, 'utf8');
    const at = text.indexOf(mark);
    if (at < 0) throw new Error(`${path} has no line that says ${mark}`);
    const next = `${text.slice(0, at)}${mark}\n${lines}`;
    if (next !== text) writeFileSync(file, next);
}

rewrite('tests/all.rs', '// Written by tools/tests.mjs', names.map(name => `#[path = "${name}.rs"]\nmod ${name};\n`).join(''));
rewrite('Cargo.toml', '# Written by tools/tests.mjs', names.map(name => `[[test]]\nname = "${name}"\ntest = false\n`).join('\n'));
console.log(`${names.length} test files are listed.`);
