"use strict"
{
    // A controller's buttons a game can choose keys for, with the keys app-game uses when it doesn't.
    const PAD = { a: 'Enter', b: 'Backspace', x: '', y: '', rb: 'Jump', lt: '', rt: '' };
    const BACKDROPS = [['', 'None'], ['meadow', 'Meadow'], ['table', 'Wooden table'], ['felt', 'Felt'], ['glow', 'Soft lights'], ['goo', 'Drifting goo']];
    const CATEGORIES = ['Puzzle', 'Word', 'Arcade', 'Cards', 'Strategy', 'Memory', 'Trivia', 'Relax'];
    const TABS = ['Game', 'Pieces', 'Colors', 'Pictures', 'Levels', 'Settings', 'Content', 'Sounds', 'Script'];
    // The outlines of the engine's signs, for showing where they are in a picture. The game draws the real ones.
    const SIGNS = {
        drop: 'M50 1C57 26 86 42 86 64A36 35 0 0 1 14 64C14 42 43 26 50 1z',
        heart: 'M50 97C20 70 2 52 2 31A25 25 0 0 1 50 20A25 25 0 0 1 98 31C98 52 80 70 50 97z',
        star: 'M50 7 64 35 95 39 72 61 78 92 50 77 22 92 28 61 5 39 36 35z',
        spade: 'M50 2C62 24 96 40 96 62A23 23 0 0 1 58 72L70 97H30L42 72A23 23 0 0 1 4 62C4 40 38 24 50 2z',
        club: 'M27 25a23 23 0 1 0 46 0a23 23 0 1 0 -46 0zM2 60a23 23 0 1 0 46 0a23 23 0 1 0 -46 0zM52 60a23 23 0 1 0 46 0a23 23 0 1 0 -46 0zM42 40H58L70 97H30z',
        diamond: 'M50 2L88 50L50 98L12 50z',
        moon: 'M60 5A46 46 0 1 0 96 64A38 38 0 0 1 60 5z',
        leaf: 'M50 1C88 26 88 74 50 99C12 74 12 26 50 1z',
        bolt: 'M60 2L15 58H44L36 98L85 36H56z',
        crown: 'M4 28L28 54L50 12L72 54L96 28L86 88H14z',
        gem: 'M23 11H77L97 40L50 97L3 40z',
        cloud: 'M20 78A18 18 0 0 1 18 44A27 27 0 0 1 66 32A22 22 0 0 1 82 78z',
        flower: 'M32 50a18 18 0 1 0 36 0a18 18 0 1 0 -36 0zM30 21a20 20 0 1 0 40 0a20 20 0 1 0 -40 0zM58 41a20 20 0 1 0 40 0a20 20 0 1 0 -40 0zM47 73a20 20 0 1 0 40 0a20 20 0 1 0 -40 0zM13 73a20 20 0 1 0 40 0a20 20 0 1 0 -40 0zM2 41a20 20 0 1 0 40 0a20 20 0 1 0 -40 0z',
        shield: 'M50 4L91 14C93 55 80 82 50 98C20 82 7 55 9 14z',
        check: 'M5 54L17 42L38 62L80 14L95 26L40 90z',
        cross: 'M18 6L50 38L82 6L94 18L62 50L94 82L82 94L50 62L18 94L6 82L38 50L6 18z',
        arrow: 'M18 6L96 50L18 94z',
        petal: 'M50 98C40 70 20 52 20 32A30 30 0 0 1 80 32C80 52 60 70 50 98z',
        sun: 'M23 50a27 27 0 1 0 54 0a27 27 0 1 0 -54 0zM50 1 57 18 43 18zM85 15 78 32 68 22zM99 50 82 57 82 43zM85 85 68 78 78 68zM50 99 43 82 57 82zM15 85 22 68 32 78zM1 50 18 43 18 57zM15 15 32 22 22 32z',
    };
    const FILE_KIND = 'fabric-engine-web-game';
    const MOST_STEPS = 100;

    /* What scripts can use, shown beside the script. Clicking one puts it in. */
    const GUIDE = [
        ['Your functions', [
            ['fn start(puzzle) { #{ } }', 'Gives the game\'s first state, which is `this` everywhere else. `puzzle` comes from the puzzle maker.'],
            ['fn draw() { }', 'Draws the game. The view is 1 wide, from the top left.'],
            ['fn make(plan) { #{ rows: plan.rows } }', 'Makes one level for the level maker, from what it plans: `plan` has the numbers, choices, and extras set in the Levels tab, and `hard`, from 0 to 1. Give #{ } with whatever the game needs, or () when it came out badly, to be tried again with other random numbers.'],
            ['fn art() { }', 'Paints a picture once, in a square 1 wide, for art_piece to show parts of, such as a jigsaw\'s.'],
            ['fn finished() { false }', 'True when it\'s won, words when it\'s lost, or #{ won: true, text: "..." }.'],
            ['fn on_tap(row, col) { true }', 'A grid cell was pressed. Answer true when it changed something to undo, "keep" to remember a change that isn\'t a step, "fresh" to also forget every step before it, as for a new level, or false.'],
            ['fn on_focus(row, col) { "keep" }', 'The arrow keys or a controller moved to a cell.'],
            ['fn on_long(row, col) { true }', 'A cell was held, or pressed with the right mouse button or F.'],
            ['fn on_drag(row, col, first) { true }', 'A press moved onto a cell. `first` is true for the one it began on.'],
            ['fn on_drag_end() { true }', 'A drag over cells ended.'],
            ['fn on_button(id) { true }', 'A button piece was pressed.'],
            ['fn spots() { [] }', 'Other things to press: a list of #{ id, x, y, w, h, label, drag }.'],
            ['fn on_spot(id) { true }', 'A spot was pressed.'],
            ['fn on_drop(id, over) { true }', 'A spot with drag was dropped on another, or on "".'],
            ['fn on_frame(seconds) { true }', 'Moves things along. Answer false when nothing moves any more.'],
            ['fn on_press(x, y) { true }', 'A press that hit nothing else. Also on_move and on_release.'],
            ['fn on_key(key) { false }', 'A key was pressed. Answer true when it was used.'],
            ['fn status() { "" }', 'Words shown above the board.'],
            ['fn score() { 0 }', 'A score shown above the board. The best is kept.'],
            ['fn describe(row, col) { "" }', 'A cell in words, for people who can\'t see it.'],
            ['fn lit(id) { false }', 'Whether a button is shown as on.'],
            ['fn shows(id) { true }', 'Whether a button is there.'],
        ]],
        ['Drawing', [
            ['rect(x, y, w, h, round, "ink");', 'A box, with light and shade. Degrees at the end turn it.'],
            ['sign("star", x, y, w, h, "ink");', 'A smooth, glossy shape in a box: drop, heart, star, spade, club, diamond, moon, leaf, bolt, crown, gem, cloud, flower, shield, check, cross, arrow, petal, or sun. Degrees at the end turn it, and plain_sign leaves out the light and shade.'],
            ['art_piece(x, y, w, h, [0, 0, 0.25, 0.25], [0, 1, -1, 0]);', 'A piece of what fn art() painted. First its box, then the part of the painting it shows (left, top, width, and height), then its sides from the top clockwise: 0 is straight, 1 has a tab, and -1 has a hollow for one. Four straight sides and the whole painting show it all.'],
            ['tube([[x1, y1], [x2, y2], [x3, y3]], wide, "ink");', 'A round tube of goo through some points, which turns smoothly at square corners. A second color is the one it changes to along the way, and a number after that is how far from each corner its turn begins.'],
            ['pool(x, y, w, h, round, "ink");', 'A pool of goo, thick at its edge, with bubbles in it.'],
            ['oval(x, y, w, h, "ink");', 'An oval filling a box.'],
            ['triangle(x, y, w, h, "ink");', 'A triangle with its point up.'],
            ['plain_rect(x, y, w, h, "ink");', 'A box without light or shade, for lines and detail. Also plain_oval and plain_triangle.'],
            ['frame(x, y, w, h, round, wide, "ink");', 'A box\'s outline.'],
            ['ring(x, y, w, h, wide, "ink");', 'An oval\'s outline.'],
            ['line(x1, y1, x2, y2, wide, "ink");', 'A line with round ends.'],
            ['text("Hello", x, y, size, "ink");', 'Words around a point. Also text_left and text_right.'],
            ['text_box("Hello", x, y, w, h, size, "ink");', 'Words that wrap and shrink to fit a box.'],
            ['picture("name", x, y, w, h, "ink", degrees);', 'One of the game\'s pictures. The color is its tint.'],
            ['grid_lines();', 'The grid\'s lines again, over what\'s drawn.'],
            ['mix("ink", "#ffffff", 0.5)', 'A color between two.'],
            ['fade("ink", 0.5)', 'A see-through color.'],
            ['tray(x, y, w, h, "floor", "frame");', 'A board to put things on, with a raised frame around it: the colors of its floor and its frame, which are glass when they\'re see-through, such as #6a48b8a6. Leave 0.03 around it for the frame.'],
            ['dent(x, y, w, h, round, "ink");', 'A hollow in the board, such as an empty slot. dent_oval takes the same.'],
            ['glow(x, y, w, h, soft, "ink");', 'A soft patch of light or shadow. A larger soft fades out further.'],
            ['lift(0.02);', 'Everything drawn after this stands that far above the board, with a longer shadow. lift(0) puts it back.'],
        ]],
        ['Movement for show', [
            ['glide("name", x)', 'A number on its way to x: use it as a place, and the piece slides there whenever x changes. Each thing needs its own name.'],
            ['glide_from("name", x)', 'Puts that number at x at once, such as while it\'s dragged, so it slides on from there.'],
            ['grow("name")', 'From 0 to 1, a little past it and back, from when the name is first drawn. Multiply a size by it to make a piece pop in.'],
            ['changed("name", value)', '1 when the value has just changed, falling to 0.'],
            ['wave(1.5, 0)', 'A number that swings between -1 and 1 by itself, for things that sway and bob. The first is its speed, and the second where it starts, so two things don\'t move as one. It stays 0 when the player\'s device asks for less motion.'],
            ['burst(x, y, "ink", 12);', 'Drops that fly out from a point.'],
            ['rise("+10", x, y, size, "ink");', 'Words that float up and fade.'],
            ['shake(0.5);', 'Shakes the view, from 0 to 1.'],
        ]],
        ['Goo characters', [
            ['let places = map_places(10, 0.18, 0.4, 0.64, 0.9);', 'Places for that many levels on a path winding up through a box. Use them for spots too.'],
            ['level_map(#{ places: places, first: 1, stars: [3, 2], open: 3, now: 2 });', 'A map of levels: the path, a stop for each with its number and stars, and a padlock on those not open yet. Also size, path, paint, closed, star, and ink (colors).'],
            ['speech(#{ who: "Sprig", says: "Hello!", y: 1.1, h: 0.3, color: "good" });', 'Someone talking, for a story: a goo looking over a box with its name and words. Also mood, eyes, hat (a sign\'s name, such as "crown"), hat_color, right (which side it\'s on), size, more (the mark that asks for a tap), box, and ink. Go to the next line in on_press and on_key.'],
            ['goo(#{ name: "hero", x: 0.4, y: 0.4, size: 0.2, color: "ink", mood: "happy" });', 'A goo with a face, in a box as a picture is (w and h in place of size). With a name, which each needs of its own, it blinks, and it stretches, leans, and wobbles with however you move it.'],
            ['solid_goo(#{ name: "hero", x: 0, y: 0, z: 0, size: 1, color: "ink", mood: "happy" });', 'The same for 2.5D and 3D, standing with its foot at y. turn is which way it faces, in degrees.'],
            ['mood: "joy"', 'happy, joy, sad, worried, surprised, angry, sleepy, asleep, dizzy, or none for no face. Without a mood it\'s happy, and full of joy when the game is won.'],
            ['look_x: 1, look_y: 0', 'Where it looks, from -1 to 1. Without these it looks where it\'s going.'],
            ['body: false, loose: 0', 'Only its face, to put on something else, such as a block. turn turns it.'],
            ['eyes: "one"', 'round, one, or slits, so two sides differ by more than color.'],
            ['foot: 0', 'A round goo, such as one that flies or hangs. 1 is one that stands.'],
            ['face: 0.6', 'A smaller face at the top, which leaves room below it for a number.'],
            ['clear: 0.7', 'How see-through its body is: 0 for not at all, up to 1.'],
            ['loose: 0.5', 'How much its body moves: 0 for not at all, up to 2.'],
            ['wears: ["crown", "cape"]', 'What a solid_goo wears, which moves with it. On its head: party_hat, top_hat, crown, straw_hat, wizard_hat, beanie, chef_hat, bow, flowers, halo, horns, headphones, sprout, or helmet. On its face: glasses, sunglasses, monocle, or moustache. Around its neck: scarf or bow_tie. On its back: wings, bat_wings, cape, or backpack. In its hand: sword, wand, shield, balloon, flower, or pickaxe.'],
            ['wears: #{ scarf: "ink", bow: "" }', 'The same with a color for each. An empty one keeps its own color.'],
        ]],
        ['2.5D and 3D', [
            ['camera(x, y, z, to_x, to_y, to_z, 45);', 'Where the player looks from, what at, and how wide in degrees. X goes right, Y up, and Z towards the player. Set it before anything solid.'],
            ['camera_flat(x, y, z, to_x, to_y, to_z, 6);', 'The same for 2.5D, where far things look as big as near ones. The last number is how much fits across.'],
            ['solid_block(#{ x: 0, y: 0, z: 0, w: 1, h: 1, d: 1, round: 0.1, color: "ink" });', 'A box around a point. All solid things also take turn, tilt, and roll, in degrees.'],
            ['fan: 5, rise: 0.2', 'On a solid_block, for pieces of a road or a hill. fan is how many degrees its far end turns to the right of its near end, and rise is how much higher its far end is. Pieces that share these meet with no gap.'],
            ['solid_ball(#{ x: 0, y: 0, z: 0, size: 1, color: "ink" });', 'A ball, or an egg with w, h, and d.'],
            ['solid_can(#{ x: 0, y: 0, z: 0, w: 1, h: 1, top: 1, round: 0.1, color: "ink" });', 'A coin or a post. top is how wide its top is beside its bottom, so 0 makes a cone.'],
            ['solid_star(#{ x: 0, y: 0, z: 0, w: 1, h: 1, d: 0.4, color: "ink" });', 'A star with five points, facing the player.'],
            ['solid_tree(#{ x: 0, y: 0, z: 0, w: 1.4, h: 2.2, color: "leaves", trunk: "wood", seed: 1 });', 'A tree with roots, branches, and leaves in clumps that stir in the wind. y is where it stands, w how wide its leaves are, and h how tall it is. Trees with different seeds have different shapes, so give each its own number, one that never changes. It can also take roll, to lean, and kind: "pine".'],
            ['look: "wood"', 'What a solid thing is made of: plain, wood, stone, grass, water, jelly, road, rock, or glow. Water runs as its flow goes up, such as flow: this.time. With a see-through color, such as fade("water", 0.4), a block of water shows what lies in it.'],
            ['fade("ink", 0.5)', 'As a color, this makes a solid thing see-through. Its edges and shine stay, as on a bubble.'],
            ['sky("top", "low");', 'A sky with soft clouds behind the scene, from its color overhead to its color where it meets the ground.'],
            ['haze("low", 20, 60);', 'Far things fade into a color, from the first distance to the second. Nothing past the second is drawn, which keeps a long scene quick.'],
            ['bend(0.002, -0.001);', 'Curves far things to the right and up, or left and down with numbers below 0, for a winding road.'],
            ['on_screen(x, y, z)', 'Where a point of the scene is seen: #{ x, y, far }, for words and spots.'],
            ['on_ground(x, y, 0)', 'The point of the scene at a press, that high up: #{ x, z }, or () for the sky.'],
        ]],
        ['Helpers', [
            ['cell(row, col)', 'A grid cell\'s box, with x, y, w, and h.'],
            ['table(rows, cols, 0)', 'Rows of the same value.'],
            ['random(6)', 'A whole number from 0 to 5. random() gives one from 0 to 1.'],
            ['shuffled(list)', 'A list in a random order.'],
            ['limit(value, low, high)', 'A number kept between two others.'],
            ['distance(x1, y1, x2, y2)', 'How far apart two points are.'],
            ['atan(x, y)', 'The angle toward a point, in radians: 0 is straight down the board. Times 57.3 it\'s degrees, for a goo\'s turn.'],
            ['overlap(a, b)', 'Whether two boxes touch.'],
            ['held("ArrowLeft")', 'Whether a key is down.'],
            ['pressing("shield")', 'Whether a finger is on a button or a spot now, such as to steer or to hold up a shield. It works for a second finger while the first does something else. Give a spot hold: true so a finger resting on it never scrolls the page.'],
            ['clock()', 'The time of day as a number of seconds, which goes on while the game is closed. Keep when something began, and take that from now. It\'s 0 in start().'],
            ['physics(things, 12, seconds)', 'Moves a list of boxes and balls on by a moment: they fall, bump, tip over, and stack. Each is #{ x, y, w, h } from its middle, and can have ball, angle, vx, vy, spin, fixed, bounce, grip, and weight. It gives the list back with touches, the places in the list of what each one touches. The second number is how hard they fall, toward higher y, and there can be 120 things.'],
            ['physics(things, 12, seconds, rows, 0.05)', 'The same on a map: rows of letters or numbers, with the size of a square. A dot, a space, or 0 is open, and the rest is solid ground, so digging is changing a square to 0.'],
            ['drag()', 'What\'s being dragged: #{ id, dx, dy }, or ().'],
            ['sound("name");', 'Plays one of the game\'s sounds.'],
            ['level()', 'The level being played.'],
            ['setting("name")', 'One of the game\'s settings.'],
            ['content("name")', 'One of the game\'s lists.'],
            ['make_level(number)', 'That level, counting from 1: one made by hand while there are any, and then what make gives. Always the same one for the same number.'],
            ['make_level(1, puzzle.seed)', 'One of the many levels there can be, another in each new game.'],
            ['first_level()', 'The level a new game starts at: 1, or the one being tried in the Creator.'],
            ['route(rows, [0, 0], [5, 3])', 'The shortest way from one square to another, as a list of [row, column], around what isn\'t 0 or ".". Empty when there\'s none.'],
            ['is_word("word")', 'Whether it\'s in the word list. Turn the word list on under Game.'],
        ]],
        ['Cards', [
            ['deck()', 'All 52 cards, shuffled. Each is a number: 13 spades, hearts, clubs, then diamonds, ace to king.'],
            ['playing_card(card, x, y, w, h);', 'A card\'s face.'],
            ['card_back(x, y, w, h);', 'A card face down.'],
            ['move_card(card, x, y, w, h);', 'A card\'s face that glides to its place when that changes. Two more numbers say where a new card comes from.'],
            ['hold_card(card, x, y, w, h);', 'A card being dragged, over the rest.'],
            ['card_name(card)', 'A card in words, such as "Queen of hearts".'],
        ]],
        ['Board games', [
            ['moves("line", board, player)', 'Every move there is. The rules are line, flip, checkers, or spread.'],
            ['play_move("line", board, move, player)', 'The board after a move.'],
            ['best_move("line", board, player, ahead)', 'The computer\'s move, looking 1 to 8 turns ahead.'],
            ['winning_line(board, 4)', 'The cells of the first line of four, or an empty list.'],
        ]],
    ];

    const TEMPLATES = {
        board: {
            name: 'A board to tap', about: 'A grid of cells that change color when they\'re pressed.',
            data: {
                name: 'My Board Game', category: 'Puzzle', description: '', how: ['Turn every cell on.'], background: 'paper', height: 1, solved: 'All lit!', daily: false,
                colors: { paper: '#eaf5ff', ink: '#3a2d3f', off: '#c5ccd6', on: '#ffd97a' },
                levels: [{ name: 'Small', rows: 3, cols: 3 }, { name: 'Large', rows: 5, cols: 5 }],
                settings: {}, content: {}, pictures: {}, sounds: { tap: { wave: 'triangle', from: 400, to: 600, time: 0.1, volume: 0.3 } },
                pieces: [{ type: 'grid', x: 0.02, y: 0.02, w: 0.96, h: 0.96, rows: 3, cols: 3, line: 'ink' }],
            },
            script: `// Pressing a cell changes it and the ones beside it.

fn start(puzzle) {
    let size = level().rows;
    #{ size: size, cells: table(size, size, false), presses: 0 }
}

fn flip(row, col) {
    if row >= 0 && col >= 0 && row < this.size && col < this.size {
        this.cells[row][col] = !this.cells[row][col];
    }
}

fn on_tap(row, col) {
    sound("tap");
    this.presses += 1;
    this.flip(row, col);
    this.flip(row - 1, col);
    this.flip(row + 1, col);
    this.flip(row, col - 1);
    this.flip(row, col + 1);
    true
}

fn finished() {
    for row in this.cells {
        for on in row {
            if !on { return false; }
        }
    }
    true
}

fn status() { "Presses: " + this.presses }

fn describe(row, col) { if this.cells[row][col] { "On" } else { "Off" } }

fn draw() {
    for row in 0..this.size {
        for col in 0..this.size {
            let c = cell(row, col);
            rect(c.x, c.y, c.w, c.h, if this.cells[row][col] { "on" } else { "off" });
        }
    }
    grid_lines();
}
`,
        },
        moving: {
            name: 'Something that moves', about: 'A ball that falls and bounces when it\'s tapped.',
            data: {
                name: 'My Bouncing Game', category: 'Arcade', description: '', how: ['Tap to bounce. Don\'t let the ball touch the ground.'], background: 'sky', height: 1.3, undo: false, daily: false, timer: false,
                colors: { sky: '#cfeaf7', ink: '#3a2d3f', ground: '#8bbf6a', ball: '#e2574c' },
                levels: [], settings: { gravity: 1.6, bounce: 0.75 }, content: {}, pictures: {}, sounds: { bounce: { wave: 'sine', from: 300, to: 600, time: 0.12, volume: 0.3 } },
                pieces: [{ type: 'text', text: '{score}', x: 0.5, y: 0.12, size: 0.12, color: 'ink' }],
            },
            script: `// Tap to push the ball up.

fn start(puzzle) {
    #{ y: 0.4, speed: 0.0, score: 0, down: false }
}

fn on_press(x, y) {
    this.speed = -setting("bounce");
    this.score += 1;
    sound("bounce");
    true
}

fn on_key(key) {
    if key != " " && key != "ArrowUp" { return false; }
    this.on_press(0.5, 0.5)
}

fn on_frame(seconds) {
    this.speed += setting("gravity") * seconds;
    this.y = max(this.y + this.speed * seconds, 0.06);
    if this.y > 1.1 { this.down = true; }
    !this.down
}

fn finished() { if this.down { "It touched the ground." } else { false } }

fn score() { this.score }

fn draw() {
    rect(-0.02, 1.16, 1.04, 0.2, "ground");
    goo(#{ name: "ball", x: 0.42, y: this.y - 0.1, size: 0.16, color: "ball", mood: if this.down { "dizzy" } else if this.speed > 0.7 { "worried" } else { "" } });
}
`,
        },
        solid: {
            name: 'A 3D board', about: 'A goo that slides to the tile you press.',
            data: {
                name: 'My 3D Game', category: 'Arcade', description: '', how: ['Press a tile to slide there. Collect all the berries.'], background: 'sky', height: 1.2, undo: false, daily: false, solved: 'All collected!',
                colors: { sky: '#cfeaf7', ink: '#3a2d3f', light: '#e3f4ff', dark: '#a9d3f0', goo: '#e2574c', berry: '#7a4fc9' },
                levels: [{ name: 'Small', size: 5 }, { name: 'Large', size: 7 }], settings: { speed: 4 }, content: {}, pictures: {}, sounds: { eat: { wave: 'sine', from: 400, to: 800, time: 0.12, volume: 0.3 } },
                pieces: [],
            },
            script: `// Press a tile, and the goo slides there. X goes right, Y up, and Z towards you.

fn start(puzzle) {
    let berries = [];
    for i in shuffled([0, 1, 3, 4, 5, 9, 15, 19, 20, 21, 23, 24]).extract(0, 5) { berries.push([i / 5, i % 5]); }
    #{ x: 0.0, z: 0.0, to_x: 0.0, to_z: 0.0, berries: berries }
}

fn half() { (level().size - 1) / 2 }

fn look() { let far = level().size * 1.0; camera(0, far * 1.15, far * 1.05, 0, 0, 0.2, 45); }

fn on_press(x, y) {
    look();
    let at = on_ground(x, y, 0);
    if at == () { return false; }
    this.to_x = limit(at.x, -half(), half()).round();
    this.to_z = limit(at.z, -half(), half()).round();
    true
}

fn on_key(key) {
    let way = switch key { "ArrowLeft" => [-1, 0], "ArrowRight" => [1, 0], "ArrowUp" => [0, -1], "ArrowDown" => [0, 1], _ => return false };
    this.to_x = limit(this.to_x + way[0], -half(), half());
    this.to_z = limit(this.to_z + way[1], -half(), half());
    true
}

fn on_frame(seconds) {
    let far = distance(this.x, this.z, this.to_x, this.to_z);
    if far == 0.0 { return false; }
    let step = min(setting("speed") * seconds, far);
    let dx = (this.to_x - this.x) / far;
    let dz = (this.to_z - this.z) / far;
    this.x += dx * step;
    this.z += dz * step;
    for i in 0..this.berries.len() {
        let b = this.berries[i];
        if distance(this.x, this.z, b[1] - 2, b[0] - 2) < 0.5 {
            this.berries.remove(i);
            look();
            let at = on_screen(b[1] - 2, 0.4, b[0] - 2);
            burst(at.x, at.y, "berry", 14);
            sound("eat");
            break;
        }
    }
    true
}

fn status() { if this.berries.len() == 1 { "1 berry left" } else { "" + this.berries.len() + " berries left" } }

fn finished() { this.berries.len() == 0 }

fn draw() {
    look();
    let size = level().size;
    for row in 0..size {
        for col in 0..size {
            solid_block(#{ x: col - half(), y: -0.15, z: row - half(), w: 0.96, h: 0.3, d: 0.96, round: 0.06, color: if (row + col) % 2 == 0 { "light" } else { "dark" } });
        }
    }
    for b in this.berries { solid_ball(#{ x: b[1] - 2, y: 0.22, z: b[0] - 2, size: 0.4, color: "berry" }); }
    // Its body leans and wobbles by itself as it goes.
    solid_goo(#{ name: "goo", x: this.x, y: 0, z: this.z, size: 0.76, color: "goo" });
}
`,
        },
    };

    /* Games being made are kept in this browser. */
    const store = {
        open() {
            return this.db ??= new Promise((done, failed) => {
                const request = indexedDB.open('pocketgoo-creator', 1);
                request.onupgradeneeded = () => request.result.createObjectStore('games', { keyPath: 'id' });
                request.onsuccess = () => done(request.result);
                request.onerror = () => failed(request.error);
            });
        },
        async run(mode, action) {
            const db = await this.open();
            return new Promise((done, failed) => {
                const change = db.transaction('games', mode);
                const request = action(change.objectStore('games'));
                change.oncomplete = () => done(request.result);
                change.onerror = () => failed(change.error);
                change.onabort = () => failed(change.error);
            });
        },
        all() { return this.run('readonly', games => games.getAll()); },
        get(id) { return this.run('readonly', games => games.get(id)); },
        put(game) { return this.run('readwrite', games => games.put(game)); },
        remove(id) { return this.run('readwrite', games => games.delete(id)); },
    };

    const el = (tag, options = {}, ...children) => {
        const made = webui.create(tag, options);
        made.append(...children.filter(child => child !== null && child !== undefined));
        return made;
    };
    const title = name => name.replaceAll('_', ' ').replace(/^./, letter => letter.toUpperCase());
    const freeName = (object, name) => {
        let free = name;
        for (let i = 2; free in object; i++) free = `${name}${i}`;
        return free;
    };

    webui.define("app-creator", {
        preload: 'toggle-icon split-panes',
        constructor() {
            const t = this;
            const find = selector => t.template.querySelector(selector);
            t._panel = find('.panel');
            t._tabs = find('[role="tablist"]');
            t._name = find('.name');
            t._saved = find('.saved');
            t._problem = find('.problem');
            t._home = find('.home');
            t._editor = find('.editor');
            t._preview = find('app-game');
            t._panes = find('webui-split-panes');
            t._undo = find('[name="undo"]');
            t._redo = find('[name="redo"]');
            t._file = find('input[type="file"]');
            t._on = name => find(`[name="${name}"]`);
            t._tab = 'Game';
            t._chosen = {};
        },
        connected() {
            const t = this;
            t._tabs.append(...TABS.map(name => {
                const button = el('button', { type: 'button', role: 'tab', text: name, 'aria-selected': `${name === t._tab}`, id: `tab-${name}`, 'aria-controls': 'panel' });
                button.addEventListener('click', () => t.showTab(name));
                return button;
            }));
            const press = (name, action) => t.shadowRoot.querySelector(`[name="${name}"]`).addEventListener('click', action);
            press('home', () => t.showHome());
            press('undo', () => t.goBack(t._past, t._future));
            press('redo', () => t.goBack(t._future, t._past));
            press('play', () => { t.play(); t._panes.show = 'end'; t._panes.setAttribute('show', 'end'); });
            press('download', () => t.download());
            press('copy', () => t.copy());
            press('delete', () => t.remove());
            press('import', () => t._file.click());
            t._file.addEventListener('change', async () => {
                const [file] = t._file.files;
                t._file.value = '';
                if (file) t.read(await file.text());
            });
            t._preview.addEventListener('problem', ev => t.showProblem(ev.detail));
            t.addEventListener('keydown', ev => {
                if (!(ev.ctrlKey || ev.metaKey) || ev.key.toLowerCase() !== 's' || !t._game) return;
                ev.preventDefault();
                t.save();
                t.play();
            });
            const wanted = new URLSearchParams(location.search).get('game');
            if (wanted && /^[a-z0-9-]+$/.test(wanted)) t.openOurs(wanted);
            else t.showHome();
        },
        disconnected() {
            const t = this;
            clearTimeout(t._playSoon);
            if (t._unsaved) t.save();
        },

        /* ---- The list of games to open ---- */
        async showHome() {
            const t = this;
            if (t._unsaved) await t.save();
            t._game = null;
            t._home.hidden = false;
            t._editor.hidden = true;
            t._preview.stop?.();
            // (`of` is the game of ours whose picture it shows)
            const card = (name, about, action, of) => {
                const picture = of && el('img', { src: `/img/games/${of}/preview.webp`, alt: '', loading: 'lazy' });
                picture?.addEventListener('error', () => picture.remove());
                const button = el('button', { type: 'button', class: 'card' }, ...(picture ? [picture] : []), el('b', { text: name }), el('span', { text: about }));
                button.addEventListener('click', action);
                return button;
            };
            const list = (heading, cards) => [el('h3', { text: heading }), el('div', { class: 'cards' }, ...cards)];
            const [mine, ours] = await Promise.all([
                store.all().catch(() => []),
                fetch('/game-data/games.json', { cache: 'no-cache' }).then(response => response.ok ? response.json() : []).catch(() => []),
            ]);
            mine.sort((a, b) => b.updated - a.updated);
            const parts = [];
            if (mine.length) parts.push(...list('Your Games', mine.map(game => card(game.data.name || 'No name yet', `Changed ${new Date(game.updated).toLocaleString()}`, () => t.openGame(game), game.from))));
            parts.push(...list('Start Fresh', Object.values(TEMPLATES).map(({ name, about, data, script }) => card(name, about, () => t.openNew(data, script)))));
            parts.push(...list('Open One of Ours', ours.map(game => card(game.name, game.description, () => t.openOurs(game.id), game.id))));
            t.shadowRoot.querySelector('.lists').replaceChildren(...parts);
        },
        async openOurs(id) {
            const t = this;
            try {
                const [data, script] = await Promise.all(['game.json', 'script.rhai'].map(async name => {
                    const response = await fetch(`/game-data/${id}/${name}`, { cache: 'no-cache' });
                    if (!response.ok) throw new Error(`There is no game named ${id}`);
                    return response.text();
                }));
                // Opened again, one of ours goes on from the copy already begun.
                const begun = (await store.all().catch(() => [])).filter(game => game.from === id).sort((a, b) => b.updated - a.updated)[0];
                if (begun) t.openGame(begun);
                else t.openGame({ id: webui.uuid(), from: id, data: JSON.parse(data), script }, false, id);
            } catch (error) {
                await t.showHome();
                webui.alert(webui.escapeHtml(error.message), 'warning');
            }
        },
        openNew(data, script, from = '') { this.openGame({ id: webui.uuid(), from, data: structuredClone(data), script }, true); },
        /* `like` is the game of ours it's still the same as, whose picture shows until Start. */
        openGame(game, unsaved, like = '') {
            const t = this;
            t._like = like;
            t._from = 0;
            t._game = { id: game.id, from: game.from, data: structuredClone(game.data), script: game.script };
            t._home.hidden = true;
            t._editor.hidden = false;
            t._past = [];
            t._future = [];
            t._last = t.snapshot();
            t._chosen = {};
            t._saved.innerText = unsaved ? 'Not saved yet' : '';
            t._unsaved = false;
            t.showTab(t._tab);
            t.showSteps();
            t.play();
        },

        /* ---- Changing, undoing, and saving ---- */
        snapshot() { return JSON.stringify([this._game.data, this._game.script]); },
        /* Called after anything changes the game. Typing makes one step to undo, not one for each letter. */
        changed(rebuild) {
            const t = this;
            t._unsaved = true;
            t._saved.innerText = 'Saving...';
            t._name.innerText = t._game.data.name || 'No name yet';
            clearTimeout(t._playSoon);
            t._playSoon = setTimeout(() => {
                t.keepStep();
                t.save();
                t.play();
            }, 700);
            if (rebuild) t.showTab(t._tab);
        },
        keepStep() {
            const t = this;
            const now = t.snapshot();
            if (now === t._last) return;
            t._past.push(t._last);
            if (t._past.length > MOST_STEPS) t._past.shift();
            t._future.length = 0;
            t._last = now;
            t.showSteps();
        },
        goBack(from, to) {
            const t = this;
            t.keepStep();
            if (!from.length) return;
            to.push(t._last);
            t._last = from.pop();
            [t._game.data, t._game.script] = JSON.parse(t._last);
            t.showSteps();
            t.showTab(t._tab);
            t._name.innerText = t._game.data.name;
            t.save();
            t.play();
        },
        showSteps() {
            this._undo.disabled = !this._past.length;
            this._redo.disabled = !this._future.length;
        },
        async save() {
            const t = this;
            if (!t._game) return;
            t._unsaved = false;
            t._like = '';
            try {
                await store.put({ ...structuredClone(t._game), updated: Date.now() });
                t._saved.innerText = 'Saved in this browser';
            } catch (error) {
                t._saved.innerText = `Not saved: ${error?.message || 'this browser won\'t keep it'}`;
            }
        },
        async copy() {
            const t = this;
            t.keepStep();
            await t.save();
            const { data, script, from } = t._game;
            t.openGame({ id: webui.uuid(), from, data: { ...data, name: `${data.name} Copy` }, script });
            await t.save();
        },
        async remove() {
            const t = this;
            if (!window.confirm(`Delete ${t._game.data.name || 'this game'} from this browser? This can't be undone.`)) return;
            clearTimeout(t._playSoon);
            t._unsaved = false;
            await store.remove(t._game.id);
            t.showHome();
        },
        download() {
            const t = this;
            const { data, script, from } = t._game;
            const file = new Blob([JSON.stringify({ kind: FILE_KIND, version: 1, from, data, script }, null, 4)], { type: 'application/json' });
            const link = document.createElement('a');
            link.href = URL.createObjectURL(file);
            link.download = `${(data.name || 'game').toLowerCase().replace(/[^a-z0-9]+/g, '-')}.game.json`;
            link.click();
            setTimeout(() => URL.revokeObjectURL(link.href), 10000);
        },
        read(text) {
            const t = this;
            try {
                const game = JSON.parse(text);
                if (game.kind !== FILE_KIND || typeof game.script !== 'string' || typeof game.data !== 'object') throw new Error();
                t.openNew(game.data, game.script, game.from || '');
                t.save();
            } catch {
                webui.alert('That file isn\'t a game saved from Fabric Creator Web.', 'warning');
            }
        },

        /* ---- Playing it ---- */
        async play() {
            const t = this;
            if (!t._game) return;
            const [data, script] = [JSON.stringify(t._game.data), t._game.script];
            const turn = t._turn = (t._turn || 0) + 1;
            let problem = '';
            try {
                const words = t._game.data.words ? await fetch('/game-data/words.txt', { cache: 'no-cache' }).then(response => response.text()) : '';
                problem = await webui.worker.check_game(data, script, words);
            } catch (error) {
                problem = `${error?.message || error}`;
            }
            if (turn !== t._turn || !t._game) return;
            t.showProblem(problem);
            if (problem) return;
            await customElements.whenDefined('app-game');
            // (Trying a later level changes only this copy)
            const played = t._from > 1 && t._game.data.recipe ? JSON.stringify({ ...t._game.data, recipe: { ...t._game.data.recipe, start: t._from } }) : data;
            t._preview.playGame({ data: played, script, like: t._like });
        },
        showProblem(text) {
            const t = this;
            t._problem.hidden = !text;
            t._problem.innerText = text;
            const line = Number(/line (\d+)/.exec(text || '')?.[1]) || 0;
            t._wrongLine = line;
            t.markLine();
        },

        /* ---- Panels ---- */
        showTab(name) {
            const t = this;
            t._tab = name;
            t._name.innerText = t._game.data.name || 'No name yet';
            for (const button of t._tabs.children) {
                const on = button.innerText === name;
                button.setAttribute('aria-selected', `${on}`);
                if (!on) continue;
                t._panel.setAttribute('aria-labelledby', button.id);
                t._tabs.scrollTo?.({ left: button.offsetLeft - t._tabs.offsetLeft - 60 });
            }
            const scroll = t._panel.scrollTop;
            t._panel.replaceChildren(...t[`show${name}`](t._game.data).filter(part => part));
            t._panel.scrollTop = scroll;
        },
        field(label, input, help) {
            return el('label', { class: 'field' }, el('span', { text: label }), input, help ? el('small', { text: help }) : null);
        },
        /* An input for one value of an object. */
        input(object, name, { type = 'text', options, min, max, step, placeholder, rebuild, empty = '' } = {}) {
            const t = this;
            const now = object[name] ?? empty;
            let input;
            if (options) {
                input = el('select', {}, ...options.map(option => {
                    const [value, text] = Array.isArray(option) ? option : [option, option || 'None'];
                    return el('option', { value, text });
                }));
                input.value = now;
            } else if (type === 'lines') {
                input = el('textarea', { rows: Math.min(Math.max((now || []).length + 1, 3), 14) });
                input.value = (now || []).join('\n');
            } else if (type === 'long') {
                input = el('textarea', { rows: 3 });
                input.value = now;
            } else {
                input = el('input', { type, ...(min !== undefined && { min }), ...(max !== undefined && { max }), ...(step && { step }), ...(placeholder && { placeholder }) });
                input.value = now;
            }
            input.addEventListener(options ? 'change' : 'input', () => {
                if (type === 'number') {
                    if (input.value === '' || Number.isNaN(Number(input.value))) return;
                    object[name] = Number(input.value);
                } else if (type === 'lines') object[name] = input.value.split('\n').filter(line => line.trim());
                else object[name] = input.value;
                t.changed(rebuild);
            });
            return input;
        },
        /* The key a controller's button presses. Left empty, it's the usual one. */
        padInput(data, button, usual) {
            const t = this;
            const names = { ' ': 'Space', '': 'Nothing' };
            const input = el('input', { type: 'text', placeholder: names[usual] ?? usual });
            const now = data.pad?.[button];
            input.value = now === undefined ? '' : names[now] ?? now;
            input.addEventListener('input', () => {
                const { [button]: _, ...others } = data.pad || {};
                const key = input.value.trim();
                const pad = key ? { ...others, [button]: { space: ' ', nothing: '' }[key.toLowerCase()] ?? key } : others;
                if (Object.keys(pad).length) data.pad = pad;
                else delete data.pad;
                t.changed();
            });
            return input;
        },
        toggle(object, name, label, or) {
            const t = this;
            const toggle = el('webui-toggle-icon', { label, 'icon-on': 'toggle-on|fill', 'icon-off': 'toggle-off', title: label });
            if (object[name] ?? or) toggle.setAttribute('enabled', 'true');
            // (It also reports the value it starts with)
            let was = !!(object[name] ?? or);
            toggle.addEventListener('change', () => {
                if (toggle.value === was) return;
                was = toggle.value;
                object[name] = was;
                t.changed();
            });
            return toggle;
        },
        button(text, action, about) {
            const button = el('button', { type: 'button', text, ...(about && { 'aria-label': about, title: about }) });
            button.addEventListener('click', action);
            return button;
        },
        colorOptions(more = []) { return [...more, ...Object.keys(this._game.data.colors || {})]; },
        /* A color picked from the game's own, or any kept from before that isn't one of them. */
        colorInput(object, name, more = ['']) {
            const options = this.colorOptions(more);
            if (object[name] && !options.includes(object[name])) options.push(object[name]);
            return this.input(object, name, { options });
        },
        /* The rename, copy, and delete row every named list has. */
        namedList(object, { what, make, body, order }) {
            const t = this;
            const names = Object.keys(object);
            const add = t.button(`Add ${what}`, () => {
                const name = freeName(object, what.replace(/^an? /, '').replaceAll(' ', '_'));
                object[name] = make();
                t._chosen[t._tab] = name;
                t.changed(true);
            });
            const rows = names.map(name => {
                const input = el('input', { type: 'text', 'aria-label': `Name of ${name}` });
                input.value = name;
                input.addEventListener('change', () => {
                    const to = input.value.trim();
                    if (!to || (to !== name && to in object)) { input.value = name; return; }
                    // (Rebuilt, so it keeps its place in the list)
                    const entries = Object.entries(object).map(([key, value]) => [key === name ? to : key, value]);
                    for (const key of Object.keys(object)) delete object[key];
                    Object.assign(object, Object.fromEntries(entries));
                    t.changed(true);
                });
                return el('div', { class: 'row' }, input, ...body(name, object[name]), t.button('✕', () => { delete object[name]; t.changed(true); }, `Delete ${name}`));
            });
            return [order, ...rows, add];
        },

        showGame(data) {
            const t = this;
            const makers = el('select', {}, el('option', { value: '', text: 'None: the script sets it up' }));
            const about = el('small');
            webui.worker?.puzzle_makers().then(list => {
                const all = JSON.parse(list);
                makers.append(...all.map(({ name }) => el('option', { value: name, text: name })));
                makers.value = data.maker || '';
                const tell = () => { about.innerText = all.find(({ name }) => name === makers.value)?.about || ''; };
                tell();
                makers.addEventListener('change', () => { data.maker = makers.value; tell(); t.changed(); });
            }).catch(() => { });
            return [
                t.field('Name', t.input(data, 'name')),
                t.field('What it is, in a sentence', t.input(data, 'description', { type: 'long' })),
                t.field('Words to find it by', t.input(data, 'keywords', { placeholder: 'solitaire, playing cards' }), 'What people might search for, with commas between.'),
                t.field('How to play, one point on each line', t.input(data, 'how', { type: 'lines' })),
                t.field('Tips for playing well, one on each line', t.input(data, 'tips', { type: 'lines' })),
                t.field('Playing with a keyboard', t.input(data, 'keys', { type: 'long' })),
                t.field('Playing with a controller', t.input(data, 'pad_how', { type: 'long', placeholder: 'Move with the stick or D-pad and press A to choose.' })),
                el('div', { class: 'pair' }, ...Object.entries(PAD).map(([button, usual]) => t.field(`${button.toUpperCase()} presses`, t.padInput(data, button, usual)))),
                el('div', { class: 'pair' },
                    t.field('Category', t.input(data, 'category', { options: CATEGORIES })),
                    t.field('Icon', t.input(data, 'icon'))),
                el('div', { class: 'pair' },
                    t.field('Background', t.colorInput(data, 'background', [])),
                    t.field('Painted backdrop, in the background\'s color', t.input(data, 'backdrop', { options: BACKDROPS }))),
                el('div', { class: 'pair' },
                    t.field('Height, for a width of 1', t.input(data, 'height', { type: 'number', min: 0.25, max: 3, step: 0.01, empty: 1 })),
                    t.field('Said when it\'s won', t.input(data, 'solved'))),
                el('label', { class: 'field' }, el('span', { text: 'Puzzle maker' }), makers, about),
                el('div', { class: 'toggles' },
                    t.toggle(data, 'daily', 'Daily puzzle', true),
                    t.toggle(data, 'timer', 'Timer', true),
                    t.toggle(data, 'undo', 'Undo and Reset', true),
                    t.toggle(data, 'keep', 'Go on where it was left', false),
                    t.toggle(data, 'words', 'Word list', false)),
                t.field('Asked before a kept game starts over (leave empty not to ask)', t.input(data, 'start_over')),
            ];
        },

        showPieces(data) {
            const t = this;
            data.pieces ??= [];
            const color = name => data.colors?.[name] || name || '#0b78ce';
            const look = piece => {
                if (piece.type === 'grid') return { text: `${piece.rows} × ${piece.cols}`, style: { background: 'repeating-conic-gradient(#0002 0 25%, #fff6 0 50%) 0 0 / 24px 24px', color: '#000' } };
                if (piece.type === 'button') return { text: piece.text || piece.picture, style: { background: color(piece.fill), color: color(piece.color || '#ffffff'), borderRadius: '6px' } };
                return { text: piece.text || piece.picture, style: { color: color(piece.color || '#000000'), background: '#fff4' } };
            };
            const label = piece => piece.type === 'grid' ? 'Grid' : `${title(piece.type)} ${piece.text || piece.id || piece.picture || ''}`;
            const board = el('app-creator-arrange');
            // Words have a middle and a size rather than a box, so they're moved through one made for them.
            const boxes = data.pieces.map(piece => {
                if (piece.type !== 'text') return piece;
                const wide = Math.max(piece.size * 0.55 * piece.text.length, 0.08);
                const left = { left: 0, right: 1 }[piece.align] ?? 0.5;
                return {
                    get x() { return piece.x - wide * left; }, set x(v) { piece.x = Math.round((v + wide * left) * 1000) / 1000; },
                    get y() { return piece.y - piece.size / 2; }, set y(v) { piece.y = Math.round((v + piece.size / 2) * 1000) / 1000; },
                    get w() { return wide; }, set w(_) { },
                    get h() { return piece.size; }, set h(v) { piece.size = v; },
                };
            });
            const form = el('div', { class: 'form' });
            const choose = index => {
                t._chosen.Pieces = index;
                const piece = data.pieces[index];
                form.replaceChildren(...(piece ? t.pieceForm(piece, label(piece), index) : [el('p', { text: 'Choose a piece to change it. Drag it to move it, and drag its corner to resize it.' })]));
            };
            customElements.whenDefined('app-creator-arrange').then(() => {
                const chosen = Math.min(t._chosen.Pieces ?? -1, data.pieces.length - 1);
                board.show(data.pieces.map((piece, i) => ({ item: boxes[i], name: label(piece), look: look(piece) })), { height: data.height || 1, background: color(data.background), chosen });
                choose(chosen);
                board.addEventListener('choose', ev => choose(ev.detail));
                board.addEventListener('change', () => { choose(t._chosen.Pieces); t.changed(); });
            });
            const add = (type, piece) => t.button(`Add ${type}`, () => {
                data.pieces.push({ type: type.split(' ').pop(), ...piece });
                t._chosen.Pieces = data.pieces.length - 1;
                t.changed(true);
            });
            const pictures = Object.keys(data.pictures || {});
            return [
                el('div', { class: 'actions' },
                    data.pieces.some(piece => piece.type === 'grid') ? null : add('grid', { x: 0.02, y: 0.02, w: 0.96, h: 0.96, rows: 5, cols: 5, line: t.colorOptions()[0] || '#000000' }),
                    add('button', { id: `button${data.pieces.length + 1}`, text: 'Button', x: 0.35, y: 0.4, w: 0.3, h: 0.12 }),
                    add('text', { text: 'Text', x: 0.5, y: 0.5, size: 0.08 }),
                    pictures.length ? add('picture', { picture: pictures[0], x: 0.4, y: 0.4, w: 0.2, h: 0.2 }) : null),
                board, form,
            ];
        },
        pieceForm(piece, label, index) {
            const t = this;
            const { data } = t._game;
            const number = (name, step = 0.01) => t.field({ x: 'Left', y: 'Top', w: 'Width', h: 'Height' }[name] || title(name), t.input(piece, name, { type: 'number', step }));
            const pictures = ['', ...Object.keys(data.pictures || {})];
            const own = {
                grid: () => [
                    el('div', { class: 'pair' }, number('rows', 1), number('cols', 1)),
                    el('div', { class: 'pair' }, t.field('Cells', t.colorInput(piece, 'fill')), t.field('Every other cell', t.colorInput(piece, 'fill2')), t.field('Lines', t.colorInput(piece, 'line'))),
                    el('div', { class: 'pair' }, t.field('Frame around it', t.colorInput(piece, 'frame')), t.field('Under the cells', t.colorInput(piece, 'floor'))),
                    el('div', { class: 'pair' }, t.field('Thick line after rows', t.input(piece, 'thick_rows', { type: 'number', min: 0, empty: 0 })), t.field('Thick line after columns', t.input(piece, 'thick_cols', { type: 'number', min: 0, empty: 0 }))),
                    el('small', { text: 'A level\'s rows and cols, or the puzzle maker\'s, are used in place of these.' }),
                ],
                button: () => [
                    el('div', { class: 'pair' }, t.field('Id, for the script', t.input(piece, 'id')), t.field('Text', t.input(piece, 'text')), t.field('Picture, before the text', t.input(piece, 'picture', { options: [...pictures, ...Object.keys(SIGNS).filter(name => !pictures.includes(name))] }))),
                    el('div', { class: 'pair' }, t.field('Color', t.colorInput(piece, 'fill')), t.field('Text color', t.colorInput(piece, 'color')), t.field('Key', t.input(piece, 'key'))),
                    t.field('Said by screen readers, if not its text', t.input(piece, 'label')),
                ],
                text: () => [
                    t.field('Text', t.input(piece, 'text'), 'Put a part of the game\'s state in braces to show it, such as {score}.'),
                    el('div', { class: 'pair' }, t.field('Color', t.colorInput(piece, 'color')), t.field('Side', t.input(piece, 'align', { options: [['', 'Center'], 'left', 'right'] })), number('size')),
                ],
                picture: () => [t.field('Picture', t.input(piece, 'picture', { options: pictures }))],
            }[piece.type]();
            const move = by => {
                const to = index + by;
                if (to < 0 || to >= data.pieces.length) return;
                data.pieces.splice(to, 0, ...data.pieces.splice(index, 1));
                t._chosen.Pieces = to;
                t.changed(true);
            };
            return [
                el('h4', { text: label }),
                el('div', { class: 'pair' }, number('x'), number('y'), ...(piece.type === 'text' ? [] : [number('w'), number('h')])),
                ...own,
                el('div', { class: 'actions' },
                    t.button('Move back', () => move(-1)), t.button('Move forward', () => move(1)),
                    piece.type === 'grid' ? null : t.button('Copy', () => { data.pieces.push({ ...piece, x: piece.x + 0.03, y: piece.y + 0.03 }); t._chosen.Pieces = data.pieces.length - 1; t.changed(true); }),
                    t.button('Delete', () => { data.pieces.splice(index, 1); t._chosen.Pieces = -1; t.changed(true); })),
            ];
        },

        showColors(data) {
            const t = this;
            data.colors ??= {};
            return [
                el('p', { text: 'The game\'s colors, by the names its pieces, pictures, and script use.' }),
                ...t.namedList(data.colors, {
                    what: 'a color', make: () => '#dc1c1c',
                    body: (name, value) => {
                        const pick = el('input', { type: 'color', 'aria-label': `Color of ${name}` });
                        pick.value = value.slice(0, 7);
                        const solid = el('input', { type: 'range', min: 0, max: 255, 'aria-label': `How solid ${name} is`, title: 'How solid it is' });
                        solid.value = value.length > 7 ? parseInt(value.slice(7), 16) : 255;
                        const set = () => {
                            const alpha = Number(solid.value);
                            data.colors[name] = pick.value + (alpha < 255 ? alpha.toString(16).padStart(2, '0') : '');
                            t.changed();
                        };
                        pick.addEventListener('input', set);
                        solid.addEventListener('input', set);
                        return [pick, solid];
                    },
                }),
            ];
        },

        showPictures(data) {
            const t = this;
            data.pictures ??= {};
            const names = Object.keys(data.pictures);
            const name = names.includes(t._chosen.Pictures) ? t._chosen.Pictures : names[0];
            const list = t.namedList(data.pictures, {
                what: 'a picture', make: () => [{ kind: 'oval', x: 0.1, y: 0.1, w: 0.8, h: 0.8, color: 'tint' }],
                body: other => [t.button(other === name ? 'Open' : 'Edit', () => { t._chosen.Pictures = other; t._chosen.part = -1; t.showTab('Pictures'); }, `Edit ${other}`)],
            });
            if (!name) return [el('p', { text: 'Pictures are drawn from shapes, so they stay sharp at any size.' }), ...list];
            const parts = data.pictures[name];
            const color = value => value === 'tint' ? '#d9534f' : data.colors?.[value] || value;
            const look = part => {
                const style = { background: color(part.color), transform: `rotate(${part.angle || 0}deg)` };
                if (part.kind === 'oval') style.borderRadius = '50%';
                if (part.kind === 'rect') style.borderRadius = `${(part.round || 0) * 100}cqw`;
                if (part.kind === 'triangle') style.clipPath = 'polygon(50% 0, 100% 100%, 0 100%)';
                if (SIGNS[part.kind]) style.mask = `url("data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" preserveAspectRatio="none"><path d="${SIGNS[part.kind]}"/></svg>`)}") 0 0 / 100% 100% no-repeat`;
                else if (part.line) Object.assign(style, { background: 'none', border: `${part.line * 100}cqw solid ${color(part.color)}`, boxSizing: 'border-box' });
                if (part.kind === 'polygon') style.clipPath = `polygon(${part.points.map(([x, y]) => `${x * 100}% ${y * 100}%`).join(',')})`;
                return { style };
            };
            const board = el('app-creator-arrange');
            const form = el('div', { class: 'form' });
            const choose = index => {
                t._chosen.part = index;
                const part = parts[index];
                form.replaceChildren(...(part ? t.partForm(parts, part, index) : [el('p', { text: 'Choose a shape to change it.' })]));
            };
            // A polygon's corners are its place, so its box is the whole picture.
            const whole = { get x() { return 0; }, set x(_) { }, get y() { return 0; }, set y(_) { }, get w() { return 1; }, set w(_) { }, get h() { return 1; }, set h(_) { } };
            customElements.whenDefined('app-creator-arrange').then(() => {
                const chosen = Math.min(t._chosen.part ?? -1, parts.length - 1);
                board.show(parts.map(part => ({ item: part.kind === 'polygon' ? whole : part, name: title(part.kind), look: look(part) })), { background: color(data.background), chosen });
                choose(chosen);
                board.addEventListener('choose', ev => choose(ev.detail));
                board.addEventListener('change', () => { choose(t._chosen.part); t.changed(); });
            });
            const add = (kind, more = {}) => t.button(`Add ${kind}`, () => {
                parts.push({ kind, x: 0.3, y: 0.3, w: 0.4, h: 0.4, color: 'tint', ...more });
                t._chosen.part = parts.length - 1;
                t.changed(true);
            });
            return [...list, el('h4', { text: name }), el('div', { class: 'actions' }, add('rect'), add('oval'), add('triangle'), add('polygon', { points: [[0.5, 0.1], [0.9, 0.9], [0.1, 0.9]] }), add('star')), el('div', { class: 'small' }, board), form];
        },
        partForm(parts, part, index) {
            const t = this;
            const number = (name, label, step = 0.01) => t.field(label, t.input(part, name, { type: 'number', step, empty: 0, rebuild: false }));
            const move = by => {
                const to = index + by;
                if (to < 0 || to >= parts.length) return;
                parts.splice(to, 0, ...parts.splice(index, 1));
                t._chosen.part = to;
                t.changed(true);
            };
            const points = el('textarea', { rows: 5 });
            points.value = (part.points || []).map(point => point.join(', ')).join('\n');
            points.addEventListener('change', () => {
                const read = points.value.split('\n').map(line => line.split(',').map(Number)).filter(point => point.length === 2 && point.every(v => !Number.isNaN(v)));
                if (read.length > 2) { part.points = read; t.changed(true); }
            });
            return [
                ...(SIGNS[part.kind] ? [t.field('Shape', t.input(part, 'kind', { options: Object.keys(SIGNS), rebuild: true }))] : []),
                part.kind === 'polygon' ? t.field('Corners, one on each line as across, down', points)
                    : el('div', { class: 'pair' }, number('x', 'Left'), number('y', 'Top'), number('w', 'Width'), number('h', 'Height')),
                el('div', { class: 'pair' },
                    t.field('Color', t.input(part, 'color', { options: [...new Set(['tint', ...t.colorOptions(), part.color])], rebuild: true })),
                    part.kind === 'polygon' ? null : number('angle', 'Turned, in degrees', 1),
                    part.kind === 'rect' ? number('round', 'Round corners') : null,
                    part.kind === 'polygon' ? null : number('line', 'Outline width, or 0 to fill')),
                el('div', { class: 'toggles' }, t.toggle(part, 'plain', 'Without light or shade', false)),
                el('div', { class: 'actions' }, t.button('Move back', () => move(-1)), t.button('Move forward', () => move(1)),
                    t.button('Copy', () => { parts.push(structuredClone(part)); t._chosen.part = parts.length - 1; t.changed(true); }),
                    t.button('Delete', () => { parts.splice(index, 1); t._chosen.part = -1; t.changed(true); })),
            ];
        },

        /* Values by name, each a number, words, or a switch. */
        values(object, fixed = []) {
            const t = this;
            const rows = Object.entries(object).filter(([name]) => !fixed.includes(name)).map(([name, value]) => {
                const input = typeof value === 'boolean' ? t.toggle(object, name, title(name)) : t.input(object, name, { type: typeof value === 'number' ? 'number' : 'text', step: 'any' });
                return el('div', { class: 'row' }, typeof value === 'boolean' ? input : t.field(title(name), input), t.button('✕', () => { delete object[name]; t.changed(true); }, `Delete ${name}`));
            });
            const name = el('input', { type: 'text', placeholder: 'name', 'aria-label': 'Name of the new value' });
            const kind = el('select', { 'aria-label': 'Kind of value' }, ...['Number', 'Words', 'Switch'].map(text => el('option', { value: text, text })));
            const add = t.button('Add', () => {
                const key = name.value.trim().replaceAll(' ', '_');
                if (!key || key in object) return;
                object[key] = { Number: 1, Words: '', Switch: true }[kind.value];
                t.changed(true);
            });
            return [...rows, el('div', { class: 'row' }, name, kind, add)];
        },
        showSettings(data) {
            data.settings ??= {};
            return [el('p', { text: 'Numbers, words, and switches the script reads with setting("name"), so they can be changed here without touching it.' }), ...this.values(data.settings)];
        },
        showLevels(data) {
            const t = this;
            data.levels ??= [];
            const parts = data.levels.map((level, i) => {
                const move = by => {
                    const to = i + by;
                    if (to < 0 || to >= data.levels.length) return;
                    data.levels.splice(to, 0, ...data.levels.splice(i, 1));
                    t.changed(true);
                };
                return el('fieldset', {}, el('legend', { text: level.name || `Level ${i + 1}` }),
                    t.field('Name', t.input(level, 'name')), ...t.values(level, ['name']),
                    el('div', { class: 'actions' }, t.button('Move up', () => move(-1)), t.button('Move down', () => move(1)),
                        t.button('Copy', () => { data.levels.splice(i + 1, 0, { ...level, name: `${level.name} copy` }); t.changed(true); }),
                        t.button('Delete', () => { data.levels.splice(i, 1); t.changed(true); })));
            });
            return [el('p', { text: 'What each level gives the puzzle maker and the script, which reads it with level(). rows and cols set the size of the grid.' }), ...parts,
                t.button('Add a level', () => { data.levels.push({ name: `Level ${data.levels.length + 1}` }); t.changed(true); }),
                ...t.levelMaker(data)];
        },
        /* Levels without end: how they grow and what they mix, for the script's make(plan) to build. */
        levelMaker(data) {
            const t = this;
            const about = el('p', { text: 'Makes levels without end. Set here how they grow and what they mix. The script\'s make(plan) builds one, and make_level(number) gives it, the same one for everybody.' });
            if (!data.recipe) {
                return [el('h3', { text: 'Level Maker' }), about, t.button('Turn on the level maker', () => {
                    data.recipe = { hardest: 20, tries: 20, numbers: [{ name: 'size', from: 4, to: 8, vary: 1 }] };
                    if (!/^fn make\(/m.test(t._game.script)) t._game.script = `${t._game.script.trimEnd()}\n\n// A level from the level maker's plan. Give () to have it try again.\nfn make(plan) {\n    #{ size: plan.size }\n}\n`;
                    t.changed(true);
                })];
            }
            const recipe = data.recipe;
            const number = (object, name, label, options, help) => t.field(label, t.input(object, name, { type: 'number', ...options }), help);
            // Each kind of part: its heading, what it does, a new one, and what can be set for it
            const kinds = [
                ['numbers', 'Number', 'Goes from one number at the first made level to another at the hardest, and a little up or down by chance.', { name: 'number', from: 1, to: 5, vary: 0 },
                    part => [number(part, 'from', 'At first', { step: 'any' }), number(part, 'to', 'At the hardest', { step: 'any' }), number(part, 'vary', 'Up or down by', { step: 'any', min: 0, empty: 0 })]],
                ['choices', 'Choice', 'One of a few, and never the same one twice in a row.', { name: 'choice', of: ['one', 'two'] },
                    part => [t.field('One of, one on each line', t.input(part, 'of', { type: 'lines' }))]],
                ['extras', 'Extra', 'Something new to meet: always in the first level that can have it, and by chance after that.', { name: 'extra', after: 3, chance: 0.4 },
                    part => [number(part, 'after', 'From made level', { min: 0, step: 1, empty: 0 }), number(part, 'chance', 'Chance after that, from 0 to 1', { min: 0, max: 1, step: 0.05, empty: 0 })]],
            ];
            const parts = kinds.flatMap(([key, name, help, fresh, inputs]) => [
                ...(recipe[key] || []).map((part, i) => el('fieldset', {}, el('legend', { text: `${name}: ${part.name}` }),
                    t.field('Name', t.input(part, 'name')), el('div', { class: 'pair' }, ...inputs(part)),
                    el('div', { class: 'actions' }, t.button('Delete', () => { recipe[key].splice(i, 1); t.changed(true); }, `Delete ${part.name}`)))),
                el('div', { class: 'row' }, t.button(`Add ${name === 'Extra' ? 'an' : 'a'} ${name.toLowerCase()}`, () => { (recipe[key] ??= []).push(structuredClone(fresh)); t.changed(true); }), el('small', { text: help })),
            ]);
            const lists = Object.keys(data.content || {}).filter(name => Array.isArray(data.content[name]));
            const from = el('input', { type: 'number', min: 1, step: 1 });
            from.value = t._from || (data.content?.[recipe.first]?.length || 0) + 1;
            const coming = el('div', { class: 'coming', role: 'list', 'aria-label': 'Levels to come' });
            const show = async () => {
                const start = Math.max(Math.floor(Number(from.value)) || 1, 1);
                const words = data.words ? await fetch('/game-data/words.txt').then(response => response.text()) : '';
                const levels = JSON.parse(await webui.worker.made_levels(JSON.stringify(data), t._game.script, words, start, 8));
                coming.replaceChildren(...levels.map(({ number, plan, problem }) => {
                    const has = plan ? kinds.flatMap(([key]) => recipe[key] || []).map(({ name }) => [name, plan[name]]).filter(([, value]) => value !== false) : [];
                    const says = problem ? problem : plan ? [...has.map(([name, value]) => value === true ? title(name) : `${title(name)} ${value}`), `${Math.round(plan.hard * 100)}% hard`].join(', ') : 'Made by hand';
                    return el('div', { class: 'row', role: 'listitem' }, t.button(`Play ${number}`, () => { t._from = number; t.play(); }, `Play level ${number}`), el('span', { text: says, ...(problem && { class: 'problem' }) }));
                }));
                if (!levels.length) coming.innerText = 'These show once the script works.';
            };
            from.addEventListener('change', show);
            show().catch(() => { });
            return [el('h3', { text: 'Level Maker' }), about,
                el('div', { class: 'pair' },
                    t.field('Levels made by hand, played first', t.input(recipe, 'first', { options: ['', ...lists] }), 'A list from the Content tab.'),
                    number(recipe, 'hardest', 'Hardest at made level', { min: 1, step: 1, empty: 20 })),
                el('div', { class: 'pair' },
                    number(recipe, 'tries', 'Tries for one level', { min: 1, max: 1000, step: 1, empty: 20 }, 'How often make can give () before it\'s a mistake.'),
                    number(recipe, 'seed', 'Which levels', { min: 0, step: 1, empty: 0 }, 'Another number gives all other levels.')),
                ...parts,
                el('h4', { text: 'What\'s Coming' }),
                t.field('From level', from, 'Play one to try it. Players still start at the first.'),
                coming,
                t.button('Turn off the level maker', () => { delete data.recipe; t._from = 0; t.changed(true); })];
        },

        showContent(data) {
            const t = this;
            data.content ??= {};
            const names = Object.keys(data.content);
            const name = names.includes(t._chosen.Content) ? t._chosen.Content : names[0];
            const pick = el('select', { 'aria-label': 'List' }, ...names.map(value => el('option', { value, text: title(value) })));
            pick.value = name || '';
            pick.addEventListener('change', () => { t._chosen.Content = pick.value; t._chosen.item = 0; t.showTab('Content'); });
            const fresh = el('input', { type: 'text', placeholder: 'name of a new list', 'aria-label': 'Name of a new list' });
            const add = (text, items) => t.button(text, () => {
                const key = fresh.value.trim().replaceAll(' ', '_');
                if (!key || key in data.content) return;
                data.content[key] = items;
                t._chosen.Content = key;
                t.changed(true);
            });
            const parts = [
                el('p', { text: 'Lists the puzzle maker and script use, such as words, questions, and drawings. The script reads one with content("name").' }),
                names.length ? el('div', { class: 'row' }, pick, t.button('Delete list', () => { delete data.content[name]; t.changed(true); })) : null,
                ...(name ? t.contentList(data.content, name) : []),
                el('div', { class: 'row' }, fresh, add('Add words', ['word']), add('Add items', [{ name: 'Item' }]), add('Add drawings', [{ name: 'Drawing', color: '#3a2d3f', rows: ['.....', '.....', '.....', '.....', '.....'] }])),
            ];
            return parts;
        },
        contentList(content, name) {
            const t = this;
            const list = content[name];
            if (!Array.isArray(list)) return [t.jsonField(content, name)];
            if (list.every(item => typeof item === 'string')) return [t.field(`${title(name)}, one on each line`, t.input(content, name, { type: 'lines' }))];
            const at = Math.min(t._chosen.item || 0, list.length - 1);
            const item = list[at];
            const called = (entry, i) => `${i + 1}. ${entry?.name || entry?.text || entry?.question || ''}`.slice(0, 60);
            const pick = el('select', { 'aria-label': 'Item' }, ...list.map((entry, i) => el('option', { value: `${i}`, text: called(entry, i) })));
            pick.value = `${at}`;
            pick.addEventListener('change', () => { t._chosen.item = Number(pick.value); t.showTab('Content'); });
            const parts = Object.entries(item || {}).map(([key, value]) => {
                if (key === 'rows' && Array.isArray(value) && value.every(row => typeof row === 'string')) return t.drawing(item);
                if (Array.isArray(value) && value.every(entry => typeof entry === 'string')) return t.field(`${title(key)}, one on each line`, t.input(item, key, { type: 'lines' }));
                if (typeof value === 'object') return t.jsonField(item, key);
                if (key === 'color') return t.field('Color', t.input(item, key, { type: 'color', rebuild: false }));
                return t.field(title(key), t.input(item, key, { type: typeof value === 'number' ? 'number' : value.length > 40 ? 'long' : 'text', step: 'any' }));
            });
            return [
                el('div', { class: 'row' }, pick,
                    t.button('Add', () => { list.splice(at + 1, 0, structuredClone(item || { name: 'Item' })); t._chosen.item = at + 1; t.changed(true); }, 'Add an item like this one'),
                    list.length > 1 ? t.button('Delete', () => { list.splice(at, 1); t._chosen.item = Math.max(at - 1, 0); t.changed(true); }, 'Delete this item') : null),
                ...parts,
            ];
        },
        /* Anything with no better way to change it. */
        jsonField(object, key) {
            const t = this;
            const input = el('textarea', { rows: 8, class: 'code', spellcheck: 'false' });
            input.value = JSON.stringify(object[key], null, 1);
            input.addEventListener('change', () => {
                try {
                    object[key] = JSON.parse(input.value);
                    input.setCustomValidity('');
                    t.changed();
                } catch (error) {
                    input.setCustomValidity(error.message);
                    input.reportValidity();
                }
            });
            return t.field(title(key), input);
        },
        drawing(item) {
            const t = this;
            const board = el('app-creator-pixels');
            const colors = { ...(item.colors || { '#': item.color || '#3a2d3f' }) };
            customElements.whenDefined('app-creator-pixels').then(() => {
                board.show(item.rows, colors);
                board.addEventListener('change', ev => { if (Array.isArray(ev.detail)) { item.rows = ev.detail; t.changed(); } });
            });
            return el('div', { class: 'field' }, el('span', { text: 'Drawing' }), board);
        },

        showSounds(data) {
            const t = this;
            data.sounds ??= {};
            const number = (sound, name, label, more) => t.field(label, t.input(sound, name, { type: 'number', ...more }));
            return [
                el('p', { text: 'Short tones the script plays with sound("name").' }),
                ...t.namedList(data.sounds, {
                    what: 'a sound', make: () => ({ wave: 'sine', from: 440, to: 660, time: 0.12, volume: 0.3 }),
                    body: (_, sound) => [
                        t.field('Tone', t.input(sound, 'wave', { options: ['sine', 'triangle', 'square', 'sawtooth'] })),
                        number(sound, 'from', 'From', { min: 20, max: 8000 }), number(sound, 'to', 'To', { min: 20, max: 8000 }),
                        number(sound, 'time', 'Seconds', { min: 0.02, max: 2, step: 0.01 }), number(sound, 'volume', 'Volume', { min: 0, max: 1, step: 0.05 }),
                        t.button('Play', () => t._preview.playSound(sound)),
                    ],
                }),
            ];
        },

        showScript() {
            const t = this;
            const lines = el('div', { class: 'lines', 'aria-hidden': 'true' });
            const script = el('textarea', { class: 'code', spellcheck: 'false', autocapitalize: 'off', autocomplete: 'off', wrap: 'off', 'aria-label': 'Script' });
            script.value = t._game.script;
            t._script = script;
            t._lines = lines;
            const number = () => {
                const count = script.value.split('\n').length;
                if (lines.childElementCount === count) return;
                lines.replaceChildren(...Array.from({ length: count }, (_, i) => el('i', { text: `${i + 1}` })));
                t.markLine();
            };
            number();
            script.addEventListener('input', () => { t._game.script = script.value; number(); t.changed(); });
            script.addEventListener('scroll', () => { lines.scrollTop = script.scrollTop; });
            script.addEventListener('keydown', ev => {
                // Escape, then Tab, leaves the script for people who move around with the keyboard.
                if (ev.key === 'Escape') { t._leave = true; return; }
                if (ev.key === 'Tab' && !ev.shiftKey && !t._leave) { ev.preventDefault(); t.insert('    '); }
                if (ev.key === 'Enter') {
                    const before = script.value.slice(0, script.selectionStart);
                    const line = before.slice(before.lastIndexOf('\n') + 1);
                    ev.preventDefault();
                    t.insert(`\n${/^\s*/.exec(line)[0]}${/\{\s*$/.test(line) ? '    ' : ''}`);
                }
                t._leave = false;
            });
            const guide = GUIDE.map(([name, entries]) => el('details', {}, el('summary', { text: name }), ...entries.map(([code, about]) => {
                const button = el('button', { type: 'button', class: 'use' }, el('code', { text: code }), el('span', { text: about }));
                button.addEventListener('click', () => t.insert(code));
                return button;
            })));
            return [
                el('p', {}, 'Scripts are written in ', el('a', { href: 'https://rhai.rs/book/', target: '_blank', rel: 'noopener', text: 'Rhai' }), ', a small language much like JavaScript. Press Escape and then Tab to leave the box.'),
                el('div', { class: 'script' }, lines, script), ...guide,
            ];
        },
        insert(text) {
            const { _script: script } = this;
            script.focus();
            script.setRangeText(text, script.selectionStart, script.selectionEnd, 'end');
            script.dispatchEvent(new Event('input'));
        },
        markLine() {
            const t = this;
            if (t._tab !== 'Script' || !t._lines) return;
            [...t._lines.children].forEach((line, i) => { line.classList.toggle('wrong', i + 1 === t._wrongLine); });
        },
        shadowTemplate: `
<section class="home" hidden>
<p>This is where Pocket Goo's games are made, and where you can make your own. Start fresh below, or open one of our games and change your copy of it. New here? Press <b>Help</b> for a guide to your first game.</p>
<div class="actions"><button name="import" type="button">Open a file</button><input type="file" accept=".json,application/json" hidden></div>
<div class="lists"></div>
</section>
<section class="editor" hidden>
<div class="top">
<button name="home" type="button">All Games</button>
<b class="name"></b> <span class="saved" role="status"></span>
<span class="actions">
<button name="undo" type="button" disabled>Undo</button>
<button name="redo" type="button" disabled>Redo</button>
<button name="copy" type="button">Copy</button>
<button name="download" type="button">Download</button>
<button name="delete" type="button">Delete</button>
<button name="play" type="button">Play</button>
</span>
</div>
<p class="problem" role="alert" hidden></p>
<webui-split-panes ratio="0.55" min="340" show="start" start-label="Edit" end-label="Play">
<div slot="start" class="side">
<div role="tablist" aria-label="Parts of the game"></div>
<div class="panel" role="tabpanel" id="panel"></div>
</div>
<div slot="end" class="side"><app-game></app-game></div>
</webui-split-panes>
</section>
<style type="text/css">
:host { display:block; }
[hidden] { display:none !important; }
webui-split-panes { height:max(480px, calc(100vh - 230px)); }
.side { padding:8px; box-sizing:border-box; }
.top, .actions, .row, .toggles, [role="tablist"] { display:flex; flex-wrap:wrap; gap:8px; align-items:center; }
.top { margin-bottom:8px; }
.top .actions { margin-left:auto; }
.name { font-size:1.3em; }
.saved { opacity:0.8; }
.coming { display:flex; flex-direction:column; gap:6px; margin:8px 0; }
.coming .row { align-items:center; flex-wrap:nowrap; }
.coming button { white-space:nowrap; }
.coming span.problem { margin:0; }
.problem { background:var(--color-danger, #b70505); color:var(--color-danger-offset, #fff); padding:8px 12px; margin:0 0 8px; border-radius:var(--corners, 8px); }
button { font:inherit; min-height:40px; padding:0 12px; border:0; border-radius:var(--corners, 8px); background:var(--color-button, #0b78ce); color:var(--color-button-offset, #fff); cursor:pointer; }
button:disabled { opacity:0.5; cursor:default; }
[role="tab"] { background:none; color:inherit; border-radius:0; border-bottom:3px solid transparent; }
[role="tab"][aria-selected="true"] { border-bottom-color:currentColor; font-weight:bold; }
[role="tablist"] { gap:0; }
[role="tab"] { padding:0 9px; }
.panel { display:flex; flex-direction:column; gap:12px; padding:12px 0; }
.panel p { margin:0; }
.form { display:flex; flex-direction:column; gap:12px; }
.small { max-width:320px; }
.field { display:flex; flex-direction:column; gap:4px; flex:1 1 90px; min-width:0; }
.field small { opacity:0.85; }
.pair { display:flex; flex-wrap:wrap; gap:8px; }
.row { align-items:end; border-bottom:1px solid #8884; padding-bottom:8px; }
.row > input[type="text"] { flex:1 1 90px; min-width:0; }
input, select, textarea { font:inherit; box-sizing:border-box; width:100%; min-height:40px; padding:6px 10px; border:1px solid #8888; border-radius:6px; background:#fff; color:#111; }
.row > select { width:auto; flex:1 1 120px; }
input[type="color"] { width:56px; padding:2px; }
input[type="range"] { width:90px; padding:0; }
select { appearance:none; -webkit-appearance:none; cursor:pointer; background-image:linear-gradient(45deg, transparent 50%, currentColor 50%), linear-gradient(135deg, currentColor 50%, transparent 50%); background-position:right calc(0.6em + 5px) center, right 0.6em center; background-size:5px 5px; background-repeat:no-repeat; padding-right:calc(1.2em + 10px); }
select option { color:#000; background-color:#fff; }
textarea { resize:vertical; }
fieldset { display:flex; flex-direction:column; gap:8px; border:1px solid #8888; border-radius:6px; min-width:0; }
.code { font-family:var(--font-family-mono, monospace); font-size:14px; line-height:20px; }
.script { display:flex; height:420px; border:1px solid #8888; border-radius:6px; overflow:hidden; background:#fff; }
.script textarea { border:0; border-radius:0; resize:none; height:100%; padding:6px; white-space:pre; overflow:auto; }
.lines { width:46px; flex:none; overflow:hidden; padding:6px 0; box-sizing:border-box; background:#e8e8ee; color:#333; font:14px/20px var(--font-family-mono, monospace); text-align:right; }
.lines i { display:block; font-style:normal; padding-right:6px; }
.lines .wrong { background:#b70505; color:#fff; }
.use { display:flex; flex-direction:column; align-items:start; gap:2px; width:100%; padding:6px 8px; background:none; color:inherit; text-align:left; }
.use code { font-family:var(--font-family-mono, monospace); overflow-wrap:anywhere; font-weight:bold; }
summary { cursor:pointer; font-weight:bold; min-height:32px; }
h3 { margin:20px 0 8px; }
h4 { margin:0; }
.cards { display:grid; grid-template-columns:repeat(auto-fill, minmax(230px, 1fr)); gap:10px; }
.card { display:flex; flex-direction:column; justify-content:start; gap:4px; padding:12px; overflow:hidden; text-align:left; border-radius:14px; background:var(--color-shade, #8883); color:inherit; }
.card img { display:block; width:calc(100% + 24px); aspect-ratio:3 / 2; object-fit:cover; margin:-12px -12px 6px; transition:transform 0.3s ease-out; }
@media (hover:hover) { .card:hover { background:var(--color-surface, #4443); } .card:hover img { transform:scale(1.05); } }
@media (prefers-reduced-motion:reduce) { .card img { transition:none; } .card:hover img { transform:none; } }
.card b { font-size:1.1em; }
a { color:inherit; }
/* On a phone the buttons and the tabs keep to one line each, which scrolls sideways */
@media (max-width:600px) {
.cards { grid-template-columns:repeat(auto-fill, minmax(140px, 1fr)); }
.top .actions, [role="tablist"] { flex-wrap:nowrap; overflow-x:auto; scrollbar-width:none; max-width:100%; }
.top .actions::-webkit-scrollbar, [role="tablist"]::-webkit-scrollbar { display:none; }
.top .actions button, [role="tab"] { flex:none; }
[role="tablist"] { gap:2px; border-bottom:1px solid #8884; -webkit-mask-image:linear-gradient(90deg, #000 88%, transparent); mask-image:linear-gradient(90deg, #000 88%, transparent); padding-right:28px; }
}
button:focus-visible, input:focus-visible, select:focus-visible, textarea:focus-visible, summary:focus-visible, a:focus-visible { outline:var(--focus-outline, 3px solid currentColor); outline-offset:var(--focus-offset, 2px); }
</style>
`
    });
}
