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
            ['fn on_tap(row, col) { true }', 'A grid cell was pressed. Answer true when it changed something to undo, "keep" to remember a change that isn\'t a step, "fresh" to also forget every step before it and have Reset go back to here, as for a new level, or false.'],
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
            ['fn on_hold(x, y) { true }', 'Such a press was held in place for a moment, or made with the right mouse button (with no on_press before it).'],
            ['fn on_key(key) { false }', 'A key was pressed. Answer true when it was used.'],
            ['fn status() { "" }', 'Words shown above the board.'],
            ['fn score() { 0 }', 'A score shown above the board. The best is kept.'],
            ['fn share() { "" }', 'What the Share buttons say about how it went, such as a pattern of stars. "" leaves it to the page. The first line also goes on the picture to share.'],
            ['fn today_over() { false }', 'For a game with "one_a_day": true, whose challenge of the day is its own: whether today\'s is finished and its end still shows, when the page offers another. Games on the shared map or with shared topics have it already, and to_today() too, which opens today\'s: it gives the spot to press for it, or "".'],
            ['fn link() { "" }', 'What the player made, such as a track, as letters, digits, - and _ (2,000 at most). While it isn\'t empty, the Share buttons send it in the game\'s address. Put nothing about the player in it.'],
            ['fn open_link(code) { "fresh" }', 'Somebody opened an address with such a code: show what it stands for, and leave what the player has of their own as it is. Anyone can write such a code, so check every part of it, and never show any of it as words.'],
            ['fn describe(row, col) { "" }', 'A cell in words, for people who can\'t see it.'],
            ['fn lit(id) { false }', 'Whether a button is shown as on.'],
            ['fn shows(id) { true }', 'Whether a button is there. It can give another place for it too, as #{ x, y, w, h }.'],
            ['fn has_grid() { true }', 'Whether the grid is there now. Without it, the arrow keys go between spots, such as on a map of levels.'],
        ]],
        ['Ready-made parts', [
            ['this.tell("start")', 'Begins a part of the story, once: `tale` in the game\'s content has its lines, as [["you", "Hello."]], and `people` how each one looks, as for speech, or with wears, such as ["top_hat", "scarf"]. this.say_lines(lines) tells some without keeping count.'],
            ['if this.talk_frame(seconds) { return true; }', 'First in on_frame, so everything keeps still while somebody talks. talking() is true then.'],
            ['if this.talking() { return talk_spots(); }', 'In spots, with `if this.talk_spot(id) { return "keep"; }` in on_spot, `if this.talk_key(key) { return true; }` in on_key, and this.draw_talk() last in draw. Write your own hush() for more to happen when a part ends.'],
            ['this.stick_down(x, y); true', 'In on_press, with this.stick_move(x, y) in on_move, this.stick_up() in on_release, and this.draw_stick() in draw: a stick wherever a finger comes down. this.steer() gives [right, down] from it or the arrow keys, and is_steering(key) is for on_key.'],
            ['draw_card(#{ title: "Well done!", good: true, stars: 2, goo: "hero" }, [["on", "Next"], ["again", "Again"]]);', 'The end of a level, with up to three buttons, the main one first. Also says, mood, and wears, a list of what the goo has on. card_spots(buttons) gives their spots.'],
            ['draw_shop(items, this.coins, 1.1, 0.3);', 'Things to buy, side by side, at a height. Each is #{ id, name, sign, price } and may have color, level, and most. Leave out the price when there\'s nothing more to buy. shop_spots(items, 1.1, 0.3) gives their spots.'],
            ['price_at(20, 1.5, this.level)', 'What the next level of something costs, when each costs that many times more than the last. price_by_steps(40, this.level) goes up by larger steps instead: 40, 120, 240. short(12500) gives "12.5K".'],
            ['draw_map_of(#{ title: "The Way", places: places, names: names, stars: this.stars, reached: 3, now: 2 });', 'A whole map of levels over the background you drew, with a Back button, and one to the levels past the last when it has `far`, its words. map_spots(map) gives the spots, and map_choice(map, id) the level one stands for. draw_map_button(b) draws the button that opens it.'],
            ['badge("star", "gold", "12", 0.6, 0.03, 0.3);', 'Words in a dark pill, with a sign before them or without: badge("Level 3", 0.03, 0.03, 0.3).'],
            ['star_badge(this.earned, 0.71, 0.03, 0.26);', 'Three stars in a dark pill, that many of them bright. coin_badge("120", 0.03, 0.03, 0.3) has a coin before its words.'],
            ['hint("Slide to walk", 1.2);', 'A few words in the middle at a height, such as what to do first. draw_stick_hint(0.5, 1.38) shows where a thumb would go.'],
            ['bar(this.fuel, 0.3, 0.04, 0.4, 0.05, "good");', 'How full something is, from 0 to 1.'],
            ['fireworks(["star", "hero"], 0.5);', 'Bursts across the view at a height, for when something is won.'],
            ['rise_at("+5", x, y, z, 0.06, "gold");', 'Words that rise from a place in the scene and stay in view. Set the camera first.'],
            ['minutes(65)', 'Seconds as "1:05". pick(list) gives one of a list by chance, and luck(7) a number from 0 to 1 that\'s always the same for the same whole number, for scenery.'],
            ['let g = quiz_start();', 'Ten questions with answers to choose from. Write ask(hard, at), which gives #{ options, answer, why, key }, and quiz_boxes(), quiz_name(option, i), quiz_says(q), and host(x, y, size, mood). Then this.quiz_spots(), this.quiz_spot(id), this.quiz_key(key), this.quiz_frame(seconds), this.quiz_end(), and this.quiz_status() do the rest, and quiz_top, quiz_cards, quiz_host, and at the end quiz_outs draw it, as in What Comes Next. A question can also have a kind, which never comes twice in a row, a nudge for when an answer is ruled out, and how many seconds its answer takes to show, while this.quiz_shown() counts them.'],
            ['this.computer_plays("checkers", seconds)', 'In on_frame, takes the computer\'s turn once it has thought. The state has board, turn, over, and wait, the level says how far to look `ahead` (0 for two people), and your play(step) makes a move. whose_turn() says whose turn it is, as in Checkers and Flip.'],
            ['this.draw_rivals(0.02, "Your turn", [this.points[0], this.points[1]]);', 'Two sides with faces across the view, 0.24 high, with some words over them and a mark for each. A level\'s rival is a place in the game\'s `rivals` content, each #{ who, color, eyes, hat, hat_color, lines }, where hat is a sign\'s name and lines has a list of things to say for each event, or none for two people at one screen. this.rival_says("good") says one of a list, with this.rival_frame(seconds) in on_frame. side_look(2) is how a side looks, side_goo(look, name, x, y, size, #{ }) draws it, and this.rivals_turn() is true when the computer should play. The state has turn (1 or 2), over, won, quip: "", and quip_left: 0.0.'],
            ['side_piece(this.board[row][col], #{ x: b.x, y: b.y, w: b.w, h: b.h, mood: "happy" });', 'A goo of a side on its square of a board, in a box as for goo(). A rival\'s goos keep their hats on, so no side is known by its color alone. Write side_name(side) for what each side is called, as in Checkers.'],
            ['draw_pass(side_look(this.turn));', 'The card between two people\'s turns at one screen, so nobody sees what the other chose: "Pass the phone to", with who is next and a button for them. Its spot is pass_spot(look), whose id is ready, and your on_spot goes on from there. A look is side_look(2) or this.vs_look(2). Draw nothing secret while it shows.'],
            ['if this.vs_away() { return this.vs_spots(); }', 'In spots, for a match between two sides: a cup against goos with names, one match against any of them, or two people at one screen, with the menu, the choice of a place and a goo, the cup\'s map, a pause, and the end card all made. The state needs vs: new_versus(), talk: [], said: 0, and told: []. Content has arenas (#{ name, says, sign, color }), foes (#{ who, says, color, eyes, wears }, the first three to pick from), and cup, a list of [foe, arena, something to wear], with people and tale (c1, c2, and end) for its story. Write versus(), such as #{ title: "Goo Hop", cup: "The Hop Cup", cup_says: "Eight ponds", solo_says: "Any pond", two_says: "Side by side", two_tips: "One thumb each", pick: "Choose a pond" }, and match_begins(), which sets a match up.'],
            ['this.match_over(1, 3, "4 to 2");', 'Ends such a match: who won (0 for a draw), 1 to 3 stars, and how it went. Also begin on_frame with if this.vs_frame(seconds) { return true; }, on_spot with if this.vs_spot(id) { return true; }, and on_key with if this.vs_key(key) { return true; }, and end draw with this.draw_vs(). A spot of yours with the id hold stops the match for a moment, and draw_hold(spot) draws it. vs_look(2) is how a side looks, vs_two() whether two people play, vs_arena() and vs_foe() the place and the goo, vs_does(1, "win", "wins") words with a name, and draw_vs_sides(0.03, marks, turn) both sides across the top.'],
            ['fn start(puzzle) { digits_start(puzzle) }', 'A game of digits in rows, columns, and boxes, as in Sudoku: digits_tap, digits_button, digits_status, digits_describe, and digits_draw do the rest.'],
            ['this.go_home(id)', 'For solitaire, takes a card to its suit\'s pile when it\'s next. finish_cards(seconds, spots) does it one after another, and draw_home(suit, have) draws a pile, as in FreeCell.'],
            ['draw_button(b, "Go", "hero", true);', 'A spot drawn as a button. The last is false for one that can\'t be pressed now. fits(words, wide, most) is how large words can be in a width.'],
            ['this.time_away(86400)', 'Seconds since it was last asked, up to that many, for things that go on while nobody plays. A clock that was set back counts as none.'],
            ['if this.spend(20) { }', 'Pays from this.coins, or says how many more it takes and answers false. this.say_so("Saved!") shows a few words for a moment, with this.note_frame(seconds) in on_frame and this.draw_note(0.2) in draw. The state needs coins, note: "", and note_time: 0.0. coins_text(120, x, y, size, "ink") draws a coin and how many.'],
            ['draw_goal_card(#{ says: "Plant five trees", n: 5 }, 3, this.goal, 0.122, "star");', 'What to do next, on a card across the view, with how much of it is done, which goal it is, so a new one pops, how far down, and a sign. One more number after the sign moves it so far right, or left below 0, as beside a view with spare() room. n: 0 is for words alone. draw_rank(2, 5, x, y, 0.056) draws stars in a row, 2 of 5 bright, and hour_words(6.5) is 06:30.'],
            ['this.welcome_back();', 'First in on_frame, for a game that earns while nobody plays, up to a day: from this.avg, its coins a day lately, and the setting away_hours_a_day, how many of its days an hour is worth. While this.away isn\'t (), draw this.draw_welcome("hero") and give card_spots([["take", "Collect"]]), which calls this.take_away(). Write came_back() for more to happen then. The state needs avg: 0.0, away: (), and last_seen: ().'],
            ['let row = riddle_row([["undo", 1, "Undo", "Take back a move", this.moves == 0], ["hint", 1, "Hint", "Show a good move"]]);', 'For a puzzle that\'s done in moves: a row of buttons along the bottom, for spots, each with its id, how wide it is beside the others, its words, words for a screen reader, and whether it can\'t be used now. draw_riddle_row(row, #{ hint: "good" }, "undo") draws them, with a color for some and the id of one that glows. The ids undo, again, hint, wait, rewind, left, right, and flip have signs.'],
            ['draw_riddle_top(map_button, "4. After You", "Moves 3", riddle_stars(3, this.least));', 'The top of such a puzzle: the button for the map, a name, how many moves, and the stars they give. riddle_stars(moves, least) is 1 to 3, riddle_most(3, least) the most moves that still give that many, and riddle_tells(moves, "move", hints, least) says at the end how it went.'],
            ['this.logic_begin(n);', 'For boards solved by thinking, on a map with one a day: new_logic() is the state, and logic_board, logic_begin, logic_frame, logic_spots, logic_spot, and logic_key do the levels, clock, undo, hints, and stars. Your script writes set_up, is_done, find_step, do_step, take_back, words_now, host_joy, board_key, more_spots, and other_spot. Call this.logic_after() after each step, this.logic_say("...") for a few words, and draw_logic_top("hero") and draw_logic_bottom() in draw.'],
            ['if has_hushed(words) { }', 'Whether letters spell one of the words in content("hushed"), where every letter is written as the one after it, so nobody reads them there.'],
            ['draw_nudge(this.words());', 'For a puzzle on a grid with a Hint button at the bottom left, as in Slime Trail: words beside the button. ring_cells([[0, 1], [2, 2]], "hint") rings cells in a color that breathes, and "Solved!" + with_hints(this.hints) says how many hints it took, if any. In a hint, puzzle().solution is the puzzle\'s own answer when its maker gives one.'],
            ['let way = key_way(key);', 'Which way an arrow key goes: 0 up, 1 right, 2 down, 3 left, or -1. In on_frame, this.held_way(seconds, 0.15) gives a way for each more step while such a key is held, with held: 0.0 in the state. draw_way(x, y, z, way, "gold") draws an arrow in the scene, beside a place.'],
            ['fn theme() { #{ button: "hero", panel: "light" } }', 'The colors these use: shade, panel, ink, light, star, gold, good, bad, button, button_ink, off, closed, and path. One you leave out is your game\'s own color of that name, when it has one.'],
            ['view_height()', 'How tall the view is.'],
            ['let room = spare();', 'How much shows past each side of the view, and above and below it, such as [0.5, 0] in full screen on a phone held sideways. What you draw and press can go there: x from -0.5 to 1.5.'],
            ['fn sideways() { [[0, 0, 1, 1], [0, 1, 1, 0.3]] }', 'The parts of the view, as [x, y, w, h], to set side by side in full screen on a phone held sideways: the board first, which is made as large as it can be, then what goes beside it, from the top down. You draw and are pressed as ever, all in your own view. Leave the gaps between parts empty, and give () for a screen that stays whole, such as a menu. is_sideways() says whether they stand so now. What\'s drawn between carried(true) and carried(false) is what the finger drags, so it stays with the finger from one part to another; hold_card does that by itself.'],
            ['let at = shown_part(1);', 'Where one of the parts of sideways shows, counted from 0, as [x, y, w, h], or () when they aren\'t side by side. A 3D scene stays where the camera has it, so to show it beside the board, give it a part past the view\'s end, such as [0, 9, 1, 0.6], and move the camera to bring the scene there.'],
            ['camera_in(0, 0.2, [0, 9, 8], [0, 0, 0], 34);', 'The same as camera, for a scene that sideways gives a part of its own, here part 0, which starts 0.2 down the view: held sideways, the scene shows in that part, as much larger. The eye and what it looks at are lists here.'],
        ]],
        ['Drawing', [
            ['rect(x, y, w, h, round, "ink");', 'A box, with light and shade. Degrees at the end turn it.'],
            ['sign("star", x, y, w, h, "ink");', 'A smooth, glossy shape in a box: drop, heart, star, spade, club, diamond, moon, leaf, bolt, crown, gem, cloud, flower, shield, check, cross, arrow, petal, or sun. Degrees at the end turn it, and plain_sign leaves out the light and shade.'],
            ['art_piece(x, y, w, h, [0, 0, 0.25, 0.25], [0, 1, -1, 0]);', 'A piece of what fn art() painted. First its box, then the part of the painting it shows (left, top, width, and height), then its sides from the top clockwise: 0 is straight, 1 has a tab, and -1 has a hollow for one. Four straight sides and the whole painting show it all.'],
            ['tube([[x1, y1], [x2, y2], [x3, y3]], wide, "ink");', 'A round tube of goo through some points, which turns smoothly at square corners. A second color is the one it changes to along the way, and a number after that is how far from each corner its turn begins.'],
            ['pool(x, y, w, h, round, "ink");', 'A pool of goo, thick at its edge, with bubbles in it.'],
            ['this.map.earth(#{ x: 0, y: 0.1, size: 0.02, soil: "ink", top: "good" });', 'Ground seen from the side, from rows of numbers, each a small square: 0 is air, 1 soil, 2 stone, 3 goo, and -1 a cave that was dug out. It\'s drawn as one smooth piece, so digging is only changing numbers. Also stone, goo, and wall (the back of a cave) for colors, and grows: grass, snow, moss, or none.'],
            ['lamps: [[0.3, 0.5, 0.4]], dark: 0.7', 'For earth: lamps that light its caves, each with its place and how far it shines, and how dark it is without them, from 0 to 1, or up to 1.5 for no light at all. light is their color. part: "back" draws only the caves, and part: "front" only the ground, so things can go between the two.'],
            ['layers: [[40, "clay", "cave", "moss"]]', 'For earth: up to four layers of other colors on the way down. Each has the row of squares it begins at, from the top layer to the lowest, then the colors of its soil, of the back of its caves, and of what grows there.'],
            ['oval(x, y, w, h, "ink");', 'An oval filling a box.'],
            ['triangle(x, y, w, h, "ink");', 'A triangle with its point up.'],
            ['plain_rect(x, y, w, h, "ink");', 'A box without light or shade, for lines and detail. Also plain_oval and plain_triangle.'],
            ['frame(x, y, w, h, round, wide, "ink");', 'A box\'s outline.'],
            ['ring(x, y, w, h, wide, "ink");', 'An oval\'s outline.'],
            ['line(x1, y1, x2, y2, wide, "ink");', 'A line with round ends.'],
            ['text("Hello", x, y, size, "ink");', 'Words around a point. Also text_left and text_right. Degrees at the end turn them around that point, such as 180 for a player at the other end of the phone.'],
            ['text_box("Hello", x, y, w, h, size, "ink");', 'Words that wrap and shrink to fit a box.'],
            ['picture("name", x, y, w, h, "ink", degrees);', 'One of the game\'s pictures. The color is its tint.'],
            ['picture_within("map", [x, y, w, h], "ink", [0, 0.2, 1, 0.6]);', 'The part of a picture that is inside the second box, for one bigger than its place, such as a map that can be zoomed.'],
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
            ['speech(#{ who: "Sprig", says: "Hello!", y: 1.1, h: 0.3, color: "good" });', 'Someone talking, for a story: a goo looking over a box with its name and words. Also goo: false to draw one of your own there, mood, eyes, hat (a sign\'s name, such as "crown"), hat_color, right (which side it\'s on), size, more (the mark that asks for a tap), box, and ink. Go to the next line in on_press and on_key.'],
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
            ['wears: ["crown", "cape"]', 'What a solid_goo wears, which moves with it. On its head: party_hat, top_hat, crown, straw_hat, wizard_hat, beanie, chef_hat, bow, flowers, halo, horns, headphones, sprout, or helmet. Ears and more: bunny_ears, cat_ears, bear_ears, floppy_ears, fox_ears, antennae, antlers, or unicorn_horn. On its face: glasses, sunglasses, monocle, or moustache. Around its neck: scarf or bow_tie. On its back: wings, bat_wings, butterfly_wings, spikes, shell, cape, or backpack. A tail: puff_tail, lizard_tail, fox_tail, curly_tail, or fish_tail. In its hand: sword, wand, shield, balloon, flower, or pickaxe.'],
            ['marks: "spots", mark: "light"', 'What\'s on a solid_goo\'s skin, and its color: spots, stripes, belly, freckles, dipped, swirl, or patches. glow: 1 makes it shine by itself, or less with a smaller number.'],
            ['goo_wearing(#{ name: "ann", x: 0.4, y: 0.4, size: 0.2, color: "ink" }, ["crown", "scarf"]);', 'A flat goo, as goo() draws it, with small pictures of what it wears.'],
            ['worn_picture("party_hat", x, y, 0.12, "");', 'A small flat picture of something a goo can wear, for choosing it, in a box that wide. The last is its color, or "" for its own. worn_name("party_hat") gives "Party hat", as words for it.'],
            ['wears: #{ scarf: "ink", bow: "" }', 'The same with a color for each. An empty one keeps its own color.'],
        ]],
        ['2.5D and 3D', [
            ['camera(x, y, z, to_x, to_y, to_z, 45);', 'Where the player looks from, what at, and how wide in degrees. X goes right, Y up, and Z towards the player. Set it before anything solid.'],
            ['camera_flat(x, y, z, to_x, to_y, to_z, 6);', 'The same for 2.5D, where far things look as big as near ones. The last number is how much fits across.'],
            ['solid_block(#{ x: 0, y: 0, z: 0, w: 1, h: 1, d: 1, round: 0.1, color: "ink" });', 'A box around a point. All solid things also take turn, tilt, and roll, in degrees.'],
            ['fan: 5, rise: 0.2', 'On a solid_block, for pieces of a road or a hill. fan is how many degrees its far end turns to the right of its near end, and rise is how much higher its far end is. Pieces that share these meet with no gap.'],
            ['solid_ball(#{ x: 0, y: 0, z: 0, size: 1, color: "ink" });', 'A ball, or an egg with w, h, and d.'],
            ['solid_can(#{ x: 0, y: 0, z: 0, w: 1, h: 1, top: 1, round: 0.1, color: "ink" });', 'A coin or a post. top is how wide its top is beside its bottom, so 0 makes a cone. sides: 6 makes it a hexagon, w from corner to corner, with a corner toward the player.'],
            ['solid_star(#{ x: 0, y: 0, z: 0, w: 1, h: 1, d: 0.4, color: "ink" });', 'A star with five points, facing the player.'],
            ['solid_tree(#{ x: 0, y: 0, z: 0, w: 1.4, h: 2.2, color: "leaves", trunk: "wood", seed: 1 });', 'A tree with roots, branches, and leaves in clumps that stir in the wind. y is where it stands, w how wide its leaves are, and h how tall it is. Trees with different seeds have different shapes, so give each its own number, one that never changes. It can also take roll, to lean, and kind: "pine".'],
            ['put_box(x, y, z, 1, 0.5, 1, "ink");', 'Solid things in one line, for scenery made of many: a place, how wide, high, and deep, and a color. A last number rounds the edges. put_wood and put_rock are the same with that look, put_rock with a turn at the end, put_can(x, y, z, w, h, color) can have how wide its top is at the end, 0 for a point, and there are put_ball(x, y, z, size, color), put_lamp, which glows, put_egg(x, y, z, w, h, color), put_bush, and put_rod(x, y, z, w, long, color, tilt, roll).'],
            ['stand_box(x, y, z, 1, 0.5, 1, "ink", "wood");', 'The same for things that stand on y, with edges as round as they\'re small, for furniture. The look can be left out, and turn, tilt, and roll can come after it. stand_egg takes the same, and stand_can(x, y, z, w, h, top, color, "stone") has how wide its top is before the color.'],
            ['grow_palm(x, y, z, 1, 3, 0.4);', 'A palm of a size, so high, whose top leans that far right. There are also grow_toadstool(x, y, z, size, color), grow_cactus(x, y, z, size, high, color, seed), grow_crystals(x, y, z, size, color, "jelly") for ice, or "glow" for light, and grow_glowcap(x, y, z, size, high, lean, stem, color, "glow"), a tall mushroom. put_key(x, y, z, size, color) is a shining key.'],
            ['for b in big_boxes(rows, "#") { }', 'The squares of a map with one of those letters, in as few boxes as it takes, each as [column, row, how many wide, how many deep]. A wall drawn as one long block is faster than one for each square.'],
            ['if model("cart") { solid_block(#{ w: 1, h: 0.4, d: 2, color: "ink" }); end_model(); }', 'Makes one thing out of many solid ones, around 0, 0, 0, without drawing it. It\'s only made once, so give what looks different a name of its own. Leave out goos that move or blink.'],
            ['solid_model("cart", #{ x: 0, y: 0, z: 0, turn: 30 });', 'Draws a model somewhere, as one thing. It takes turn, tilt, roll, and size (1 is as it was made). It\'s much quicker than drawing its pieces, so it suits cars, houses, and scenery that keeps still.'],
            ['if model("town", this.version) { solid_model("cart", #{ x: 1 }); end_model(); }', 'The same for something that changes now and then: it\'s made again whenever that number does. Models can be part of one, when they\'re made before it, so a whole street costs no more to draw than a cart.'],
            ['if new_shape("jar", 1) { shape("jar", 1, #{ parts: [#{ form: "can", y: 0.4, w: 0.6, h: 0.8, color: "ink" }, #{ y: 0.9, w: 0.5, color: "good", soft: 0.2 }] }); }', 'Makes a soft shape, once, and again when its version changes: parts that melt into one smooth skin, around 0, 0, 0 with y: 0 for its foot. A form is ball (when none is given), can, block, ring, or line, with x, y, z, w, h, d, turn, tilt, roll, and color. soft is how far it melts into those before it, top how wide its end is beside its start, and round how round its edges are. cut: true takes the part away instead, and around: 5 puts five in a circle. A line goes to: [x, y, z]. fine is how many squares go across it, 30 unless you say.'],
            ['face: #{ y: 0.5, z: 0.3, size: 0.4 }', 'Where a soft shape has a face, which then blinks and has moods as a goo\'s does: its middle, on the skin, and how large it is. turn and tilt are the way it looks. shape_size("jar") gives how large a shape is, as #{ w, h, d }.'],
            ['solid_shape("jar", #{ name: "hero", x: 0, y: 0, z: 0, size: 1, mood: "happy" });', 'Draws a soft shape, standing at y, which stretches, leans, and hops as a goo does when it has a name of its own. It also takes turn, tilt, roll, color (over its own colors), eyes, look_x, look_y, loose, clear, marks, mark, and glow.'],
            ['shape("me", 1, #{ drawing: this.lines, colors: ["ink", "good"], face: #{ x: 0.5, y: 0.4, size: 0.3 } });', 'A soft shape puffed up from a drawing, thick where the drawing is wide, with the drawing on it. What a line goes around is filled in, in a pale color. Its face is at a place in the drawing. A whole drawing is 1 across, and thick: 0.6 makes it flatter. Legs and arms or wings are found by themselves: they step as it moves, and in solid_shape steps says how much, wave steps on the spot, and flap beats the wings, each from 0 to 1.'],
            ['this.lines += " " + stroke("line", 0, 3, points);', 'A stroke of a drawing as a few letters, to keep it small: line, fill (a loop, filled in), erase, goo (thick and wet), glow, or beads, then which color of the list, how wide from 0 to 9, and its points, each [x, y] from 0 to 1. A drawing is strokes with spaces between them. With its first letter made a capital, a stroke has its mirror image beside it.'],
            ['drawing(this.lines, x, y, size, ["ink", "good"], "light");', 'Shows a drawing flat, in a square, on paper of that last color.'],
            ['drawing(this.lines, x, y, size, ["ink", "good"], "light", #{ copies: [[0.5, 0.5, 1, 90, true]] });', 'The same as many times as there are copies, each with its middle in the square, its size, how many degrees it\'s turned, and whether it\'s mirrored, such as for a pattern. part, from 0 to 1, shows only as much of it as a hand has drawn by then, bright is how strongly its glowing strokes shine, and most is how many things it may take at most, so a small picture leaves details out. drawing_many(lines) is how many it takes once, of the 8,000 there can be, and is_drawing(code) whether some letters are a drawing, such as from a link.'],
            ['let look = drawing_look(this.lines, ["ink", "good"]);', 'What a drawing seems to be, or () when there\'s too little of it: x, y, w, and h, full (how much of the square it fills), legs and wings (how many), leg and wing (how long), color (the one used most), and face_x, face_y, and room, a good place for a face.'],
            ['camera_up(0.3, 1, 0);', 'After camera(...), tips it over so that way is up, such as for a ride that leans and goes upside down.'],
            ['if track("coaster") { track_point(0, 1, 0); track_point(0, 2, -3); track_point(2, 1, -5); end_track(); }', 'Lays a smooth way through some points of the scene, such as rails, a road, or a bird\'s path. It\'s only laid once, so give one that changes another name. After its place, a point can take which way is up there, such as track_point(x, y, z, 0, -1, 0) at the top of a loop.'],
            ['let at = track_at("coaster", this.far);', 'The place that far along it: x, y, and z, the ways ahead, up, and right as [x, y, z], and the turn, tilt, and roll of a model or goo that looks along it. track_long("coaster") is how long it is, and track_close("coaster", x, y, z, 0, 10) how near that part of it comes to a point.'],
            ['solid_track("coaster", #{ wide: 0.5, rail: 0.09, color: "ink", floor: "light", ties: 0.6, legs: 2 });', 'Draws a track. floor is the color of a bed between the rails, with a look, and walls makes that a slide with sides so high. ties are bars across it, so far apart, and legs hold it up from ground, so far apart. tie and leg are their colors, and from and to draw only a part. Put it in a model, so it\'s made once.'],
            ['look: "wood"', 'What a solid thing is made of: plain, wood, stone, grass, water, jelly, road, rock, sand, or glow. Water runs as its flow goes up, such as flow: this.time. With a see-through color, such as fade("water", 0.4), a block of water shows what lies in it. Wood, stone, and rock take their pattern from where they are, so give a thing that moves a seed of its own, such as seed: 3, and the pattern moves with it.'],
            ['solid_fall(#{ x: 0, y: 0, z: 0, w: 2, h: 3, d: 1, out: 0.8, color: "water", flow: this.time });', 'A waterfall: a smooth sheet of water w wide that runs d toward an edge at its place, bends over it, falls h down to y, and lands in foam, out in front of the edge. It runs as flow goes up.'],
            ['solid_stalk(#{ x: 0, y: 0, z: 0, w: 0.15, h: 1, top: 0.3, lean_x: 0.2, color: "ink" });', 'A round stem that stands at y: a weed, a feeler, or a branch of coral. top is how wide its tip is beside its foot, lean_x and lean_z how far its tip hangs over to the right and the front, and flow makes it wavy. A smaller d makes it flat, as a leaf.'],
            ['solid_fish(#{ x: 0, y: 1, z: 0, size: 0.6, color: "ink", mark: "#ffffff", pattern: "stripes", turn: 90 });', 'A fish, as long as its size, which looks toward the player until it\'s turned. The patterns are plain, stripes, spots, half, and line, in the color mark. swim is how far its tail has swung: raise it to make it swim.'],
            ['school("reds", #{ x: 0, y: 1, z: 0, count: 14, wide: 1.5, high: 0.5, size: 0.3, pace: 0.8, color: "ink", pattern: "half" });', 'A school of small fish that swims by itself around a place, and follows when that moves. shy is a list of who they keep away from, each [x, z, how far]. They\'re only for show, so they\'re never part of what\'s saved. 60 to a school, and 260 in all.'],
            ['dark(#{ color: "#2a2850", much: 0.9, wet: 0.6, rows: this.rows, lamps: [[3, 2, 5, "#ffb060"]] });', 'Puts the scene in the dark but for its lamps, each with its x and z, how far it reaches, and its color. color is what\'s left where none do, much how dark it gets, and wet makes stone and rock shine. rows is a map as for walk, whose walls keep the light in. Without it, x and z are the middle of the ground it covers, and wide and deep its size. Up to 120 lamps, and quickest when they keep still.'],
            ['numbers: [3, 5, 2], groups: [1, 2, 1]', 'On a solid_block: a number from 0 to 9 on its sides that face X, Y, and Z, or () for none, turned so it can be read. Under a number are two bars when it\'s in 2 groups, and three when it\'s in 3 or more. faint: [true, false, false] fades the ones that are done with, and cracked: true cracks the block.'],
            ['let c = cube_at(this.cubes, #{ wide: 5, high: 5, deep: 5, turn: 30, tilt: 10, size: 0.8 }, x, y);', 'Which cube of a block of small ones is under a press, or (). The list has a whole number for each, 0 where there\'s none, first along X, then Y, then Z. x, y, z, turn, tilt, and roll are how the whole stands around its middle, as for a model, and size is how wide each cube is. It gives at (the place in the list), x, y, z, side (0 for a side that faces X, 1 for Y, 2 for Z), and out (1, or -1 for the side that faces the other way).'],
            ['let clues = cube_clues(this.cubes, #{ wide: 5, high: 5, deep: 5 });', 'For a statue in a block of cubes, or a picture in a grid with deep: 1: the number of every row, which is how many of its cubes are kept, times 4, and how many groups they\'re in, with 3 for three or more. The rows along X come first, by y + high * z, then those along Y, by x + wide * z, then those along Z, by x + wide * y. A side is 10 cubes at most.'],
            ['clues = cube_fewer(clues, how, 0.2, 7);', 'Takes away the numbers that aren\'t needed, which become -1. The third is the part of those to keep anyway, and the last a seed.'],
            ['cube_reason([1, 1, 1], clues, how)', 'How far the numbers lead without a guess. A cube is 0 when it\'s gone, 1 while nobody knows, and 2 when it\'s surely kept, so a list without a 1 is the whole answer.'],
            ['let step = cube_next(this.cubes, clues, how);', 'The easiest thing the numbers tell now, or (): #{ row, side, cubes, keep, gone, why }, with the cubes of that row, those to keep and to take away, and why: none (nothing is kept), done (all of it was found), all (all that\'s left is kept), middle (a long group always covers those), far (a group can\'t reach those), or groups.'],
            ['let at = place_on(how, 0.5, 1, 0);', 'Where in the scene a point of something is, as [x, y, z], once it\'s set down with that x, y, z, turn, tilt, roll, and size, as a model is.'],
            ['shade("now", [#{ model: "junk", y: 1, z: 2, turn: this.turn }], #{ wide: 4 });', 'Works out the shadow that some models throw on a wall behind them, and keeps it by a name, to show it with beam and to measure it with alike. The shade is a square, so wide, around 0, 0, 0, or around its own x, y, and z. turn: 90 is a wall on the left, which faces right. right and up are how far the lamp stands to that side, for each unit in front of the wall, and blur is how much softer a shadow gets with each of those. 24 kept at a time.'],
            ['beam(#{ shade: "now", x: 0, y: 3, z: 0, reach: 1.8, color: "#ffe2b0", soft: 0.05 });', 'Shines a lamp on a wall, with a shade in its light, wherever a solid wall stands at that place. It lights what stands in front of the wall too. wide shows the shade larger or smaller, turn is as for shade, reach how far the light goes from the middle, bright how strong it is, ink a color to fill the shadow with, and outline another shade, whose edge is drawn in the color line, so thick. Two to a scene.'],
            ['alike("now", "goal", 0.05)', 'How alike two shades are, from 0 to 1, with one moved over the other by that part of their width at most. Without the last number, neither is moved.'],
            ['this.at = turn_by(this.at, 10, 5, 0);', 'Turns something held as [turn, tilt, roll] by some degrees as the player sees it: to the right, its top toward the player, and clockwise. It goes the same way however it already stands, so a finger can turn things freely.'],
            ['this.at = turn_toward(this.at, [0, 0, 0], 3);', 'Turns it the shortest way toward another [turn, tilt, roll], by that many degrees at most. turn_apart(a, b) is how many degrees there are between two.'],
            ['if new_land("isle", 1) { land("isle", 1, #{ wide: 60, deep: 60, step: 0.6, base: -2, kinds: kinds, parts: parts }); }', 'Makes ground with hills and beaches, once, and again when its version changes. Its left far corner is at 0, 0, and it has a point every step, up to 260 each way. kinds are what it\'s made of, the first one everywhere until a part says another: #{ name, color, cliff, look }, where cliff is the color of its steep sides and look is plain, sand, grass, rock, or glow. shore: #{ kind: "sand", over: "grass", to: 0.7 } turns low ground into another kind. rough adds bumps, ragged how uneven edges are, and solid lists what nobody can walk through, as [x, z, how wide from its middle]. pits, listed the same way, are round holes left open in the ground and in water over it, 8 at most, so draw what\'s inside them.'],
            ['parts: [#{ x: 30, z: 30, w: 40, d: 30, h: 2, soft: 0.3, kind: "grass" }]', 'What a land is made of, one after another: a hill or a hollow, whose middle is h high and which slopes at its edge, soft from 0 for a cliff to 1 for a dome. It can also have turn, and square: true. Or a way: #{ way: [[30, 50, 0], [32, 40, 2]], w: 2, kind: "path" } makes a ramp or a stream bed through points of [x, z, height]. Without heights it only changes what the ground is made of. flat: true cuts its ends straight across, in place of round.'],
            ['land_block("isle", [[4, 9, 0.6]]);', 'Changes what nobody can walk through on a land that\'s already made, in place of its solid list, as [x, z, how wide from the middle]. It\'s much quicker than making the land again.'],
            ['solid_land("isle");', 'Draws a land. Water with a see-through color over it shows its bed, and runs up its beaches.'],
            ['land_high("isle", x, z)', 'How high the ground is there. land_slope("isle", x, z) is how much it rises to the right and to the front, land_kind("isle", x, z) what it\'s made of, and land_seen("isle", x, y) the place #{ x, y, z } on it at a press, or ().'],
            ['let at = land_walk("isle", this.x, this.z, dx, dz, #{ size: 0.4, climb: 1, least: -0.5 });', 'Moves somebody over a land, sliding along what\'s in the way, and gives [x, z, height]. climb is the steepest they go up, least the lowest ground they stand on, such as how deep they wade, floats: 0 how high the water is for somebody who goes over it, and avoid more round things in the way, as [x, z, how wide].'],
            ['land_way("isle", [x, z], [to_x, to_z], how)', 'The best way there for somebody who walks like that, as a list of [x, z], or an empty one when there is none. how can also have near, how close is close enough, and links, ways through that aren\'t walked, each [x, z, to_x, to_z]: a place with a third number is where that link begins.'],
            ['if new_course("hole", 1) { course("hole", 1, #{ land: "isle", pull: 20, solids: walls, holes: [[4, 9, 0.6, 1]] }); }', 'What balls roll over and bump into, made once, and again when its version changes: a land, and solids, each as for solid_block with a form (block, can, or ball) and a kind. kinds says how ground and solids treat a ball: #{ ice: #{ slow: 0.4 }, spring: #{ bounce: 1.3 }, tar: #{ sticky: true } }, where slow is the speed it loses each second, bounce how much of a bump it gives back, and kick the least speed any bump sends a ball off with. holes are [x, z, how wide from the middle, how deep], winds are boxes that push, #{ x, y, z, w, h, d, push: [0, 0, -9] }, and water is how high water is, with skip, how fast a ball skips over it.'],
            ['slide: [4, 0, 0], every: 5', 'For a solid of a course: it goes that far and back, in so many seconds. start is how far through it begins, from 0 to 1. spin turns it so many degrees a second, whirl rolls it, as a mill\'s sails, and swing: 40 with hang: 3 swings it from a point that far above it. Balls ride on what moves. course_now("hole", this.time) gives where each of those is now, as #{ thing, x, y, z, turn, tilt, roll }, with thing its place in the list.'],
            ['roll(this.balls, "table", this.time, seconds, true, #{ left: [was, now], door: 1.0 })', 'The same while your script moves some of the course, such as flippers, doors, and lifts: give those solids by: "left", and slide: [0, 2, 0], or twist: 50 with pivot: [x, y, z], the point they turn about. The map says how far of its way each goes, from 0 to 1, or from and to in this moment, so it bats a ball it meets. course_now and roll_ahead take such a map at the end too.'],
            ['this.balls = roll(this.balls, "hole", this.time, seconds);', 'Rolls balls on by a moment. Each is #{ x, y, z, vx, vy, vz, size }, from its middle. It gives them back with on (whether it\'s on the ground), rest, wet, hole (which one it\'s in, or -1), touch (the kind it bumped), hit (how hard), thing, skips, and nx, ny, nz, the way out of what it touched. light: 0.3 makes one float, sticky: true makes it hold on to what it touches next, and held = () lets go. curve: 4 is a spin that bends its way to the right, by that much speed a second, or to the left below 0. true at the end makes balls bump each other.'],
            ['this.pins = tumble(this.pins, #{ floor: 0, solids: walls }, seconds);', 'Moves solid things that stand, tip over, and knock each other down, in 3D: skittles, dominoes, towers, and what\'s thrown at them. Each is #{ form, x, y, z, w, h, d }, from its middle, with form block, can, ball, or pin, and may have turn, tilt, roll, vx, vy, vz, weight, bounce, grip, and sticky: true, which holds on to what it touches. It gives them back with up (1 when it stands, 0 when it lies), asleep (it has come to rest), hit, and touch, the place in the list of what it bumped. solids stay where they are, pull is how hard things fall, and push_x, push_y, and push_z are a wind. 120 things, and 80 solids, at most.'],
            ['roll_ahead(ball, "hole", this.time, 2, 0.05).points', 'Where a ball will go in so many seconds, as [x, y, z] each so often, until it rests or falls in a hole, such as for a dotted line to aim by. It also has what roll gives about the ball at the end, and took, the seconds until then.'],
            ['push_crate(this.rows, this.crates, [3, 2], 1)', 'What one push does to crates on a map of squares, or () when it can\'t be done. The way is 0 up, 1 right, 2 down, 3 left. The rows are text: # a wall, ^ a corner that splits, x a mark, ~ ice, o a hole, and . floor. Each crate is [row, column, kind], and may have more after that: plain, slick (slides until it\'s stopped), sticky (moves with every sticky one it touches), twin (splits in two on a corner), or half. It gives crates and rows as they are then, and for showing it, moves (which crate, and each square it came to), fell, and split.'],
            ['crates_home(this.rows, this.crates)', 'Whether there\'s a crate on every mark.'],
            ['crates_way(this.rows, this.crates, this.you, 100)', 'The pushes that bring every crate home, each [row, column, way], for hints and to tell a player who can\'t finish anymore. It looks at so many ways things can stand and answers "looking" until it knows, so ask again in the next frame. It can also be "never" or "unsure".'],
            ['hard_marks(rows, crates, you, 20, 4000)', 'For a level maker: puts marks where they take the most pushes to get to, up to so many, looking at so many ways things can stand. It gives marks and pushes, or ().'],
            ['sway: 0.1', 'On any solid thing, or on a solid_model to swing all of it from where it stands: how far it moves in the wind or the water, for each unit up.'],
            ['sea(#{ color: "water", top: 3, deep: 0.1, light: 1, specks: 1 });', 'Puts the scene under water: light ripples over everything, beams come down from above, and specks drift by. top is how high the water goes, deep how much light is lost on the way down, and light how strong it is. tank: [x, z, wide, deep] keeps the water to a box of that size around a place, for a tank or a pool in a dry room.'],
            ['let part = color_in([[x, z, 2.5]], #{ x: 0, z: 0, wide: 20, gray: "#8f9aa6" });', 'Leaves the scene gray but for circles of color, each with its middle and how far it reaches, over a square so wide around x and z. Goos, fish, and what glows keep their colors. It gives how much of the square has color, from 0 to 1.'],
            ['fade("ink", 0.5)', 'As a color, this makes a solid thing see-through. Its edges and shine stay, as on a bubble.'],
            ['sky("top", "low");', 'A sky with soft clouds behind the scene, from its color overhead to its color where it meets the ground.'],
            ['space("top", "low");', 'Space in place of a sky, all around: its dark color, the color of the dust in it, stars, and the sun.'],
            ['sunlight(-0.4, 0.8, 0.4, 1);', 'The way to the sun from the scene, and how bright it is, from 0 for night to 1. Without it, the sun is high on the left. Move it a little at a time, for a day that goes by.'],
            ['solid_planet(#{ x: 0, y: -60, z: 0, size: 110, sea: "sea", land: "land", air: "light", clouds: 0.5, lights: true, turn: this.time, seed: 3 });', 'A world seen from space, with ice, clouds that drift, and a night side, which has the lights of towns with lights. air is the glow around it, bands: true makes one of gas, in stripes of its two colors, fine: 4 makes its land and clouds that many times smaller, for one seen from near, and each seed has its own land.'],
            ['no_shadows();', 'Nothing solid drawn after this casts a shadow, for things held up right before the camera.'],
            ['draw_flames(x, y, z, 0.6);', 'A fire that sways, standing at y, about that wide and a bit taller. true at the end makes it a cold blue one. Draw it every step, not in a kept model, or it stands still.'],
            ['draw_jar(x, y, z, 1.2, 2);', 'A jar of clear glass that wide and high, standing at y. Draw what it holds first.'],
            ['draw_chest(x, y, z, 1, 0.8, "rose", "gold");', 'A treasure chest that wide, standing at y and facing the front, with how far open its lid is, from 0 to 1, its color, and the color of its bands. It is hollow, so put what it holds at y + 0.3 or higher.'],
            ['draw_crate(x, y, z, 1, "rose");', 'A wooden crate that wide, standing at y, of boards in a frame with a slat across each side. There are also draw_barrel(x, y, z, w, h, "rose", "ink"), with its color and that of its hoops, and draw_basket(x, y, z, w, h, "rose"), woven and open, so put what it holds at y + h. Make each in a model, which can be turned and drawn many times.'],
            ['draw_potion("rose");', 'A flask with a cork, about 1 high around its own middle, so draw it inside a model. There are also draw_heart(color), draw_key(color), draw_coin(color), draw_gem(color), and draw_sword(tier), from 1, plain steel, to 3, which shines. When the camera looks down, tilt the model about -48 so it faces the player.'],
            ['draw_hoard(x, y, z, 0.8);', 'Treasure for a chest, that wide and standing at y: coins in a heap, gems, and pearls. draw_lock(x, y, z, size) is the lock on its front.'],
            ['haze("low", 20, 60);', 'Far things fade into a color, from the first distance to the second. Nothing past the second is drawn, which keeps a long scene quick.'],
            ['bend(0.002, -0.001);', 'Curves far things to the right and up, or left and down with numbers below 0, for a winding road.'],
            ['on_screen(x, y, z)', 'Where a point of the scene is seen: #{ x, y, far }, for words and spots.'],
            ['on_ground(x, y, 0)', 'The point of the scene at a press, that high up: #{ x, z }, or () for the sky.'],
        ]],
        ['Helpers', [
            ['cell(row, col)', 'A grid cell\'s box, with x, y, w, and h.'],
            ['table(rows, cols, 0)', 'Rows of the same value.'],
            ['random(6)', 'A whole number from 0 to 5. random() gives one from 0 to 1.'],
            ['this.dice(6)', 'A whole number from 0 to 5 that comes out the same again for the same start, so a level or a day is alike for everybody. The state needs luck, a whole number above 0, such as this.luck = today() * 7919 + 11; when a level begins.'],
            ['for p in pip_places(5) { }', 'Where the dots of a number up to 6 are on a die or a domino, as [x, y] from its middle, each -1, 0, or 1.'],
            ['shuffled(list)', 'A list in a random order. shuffled(list, 12) gives an order that\'s always the same for the same number, such as for a deal of cards you know can be won.'],
            ['limit(value, low, high)', 'A number kept between two others.'],
            ['distance(x1, y1, x2, y2)', 'How far apart two points are.'],
            ['atan(x, y)', 'The angle toward a point, in radians: 0 is straight down the board. Times 57.3 it\'s degrees, for a goo\'s turn.'],
            ['overlap(a, b)', 'Whether two boxes touch.'],
            ['held("ArrowLeft")', 'Whether a key is down.'],
            ['held("2:ArrowLeft")', 'The same for a second controller, when Two controllers is on under Game: it presses the same keys as the first with 2: in front, in on_key too.'],
            ['pressing("shield")', 'Whether a finger is on a button or a spot now, such as to steer or to hold up a shield. It works for a second finger while the first does something else. Give a spot hold: true so a finger resting on it never scrolls the page.'],
            ['aim: true', 'On a spot, for small ones close together: a finger takes the nearest, can slide to another one, and presses it on letting go. In game.json, "aim": true on the grid does the same for its cells. Show where it is with aimed().'],
            ['let at = aimed();', 'What a finger aims at now: #{ id } for a spot, #{ row, col } for a cell, or () for nothing. Draw a pale piece there, so a player sees what letting go will do.'],
            ['demo()', 'True while the game plays itself for somebody to watch, when game.json has "demo": true. Then your script makes every move, such as in on_frame, and presses and keys do not reach it.'],
            ['start(demo_level(2))', 'For a demo only: goes to that level, counting from 0, and gives a puzzle nobody else gets, to start it with. this.demo_open(n) does all of it for the levels in your demo_tour().'],
            ['demo_hold(list), demo_held()', 'For a demo of a game with only so many puzzles: watch_key() is first asked about the player\'s own game, so note there what they have open with demo_hold, and leave demo_held() out.'],
            ['lined_up(from, to, swing, t), built_up(from, to, t)', 'For a demo or a computer player that takes aim: as t goes from 0 to 1, an aim swings past `to` by `swing`, comes back a little short, and settles, and a strength builds a little past what\'s wanted and back. At 1 each is exactly `to`, so the shot is the one planned.'],
            ['this.demo_slips(0.2), this.demo_ponder(1.0), this.demo_off(0.05)', 'A demo plays like an ordinary person, so a viewer can do better. demo_slips(chance) says whether this choice is to be a weaker one (never two close together), demo_ponder(seconds) gives a moment to think, about that long or longer, and demo_off(much) how far off to aim. Outside a demo they give false, the seconds as they are, and 0.'],
            ['for f in fingers() { }', 'Every finger on the board now, but for those on buttons, spots, and grid cells: #{ id, x, y, from_x, from_y }, with where it is and where it came down. on_press, on_move, and on_release only follow the first, so use this in on_frame for two people at one screen. id stays the same until that finger is lifted.'],
            ['clock()', 'The time as a number of seconds, the same in every time zone, which goes on while the game is closed. Keep when something began, and take that from now. It\'s 0 in start().'],
            ['today()', 'The day it is where the player is, as a number one higher each day, for something new every day. date_of(today()) gives its year, month, day, weekday, and name, such as "December 24". It\'s not known yet in start().'],
            ['this.keep_day(today(), 2)', 'Writes down that today was played, for a streak that forgives one missed day: 2 for a day that went well, and 1 for one that was only played. The state needs diary: new_diary(). this.streak_now() and this.streak_words() give the streak, this.day_went(day) how a day went, and this.draw_week(x, y, w, "ink") draws the last seven days as goos. this.draw_streak(y, "ink") puts all that on a card, and draw_today(spot, "Today\'s Puzzle", false) is the button for today\'s, whose last value says whether it\'s done.'],
            ['this.trek_play(1)', 'A way through a game: pages of levels on a map, levels without end after them, and one a day. The state needs trek: new_trek() and diary: new_diary(). Write journey(), such as #{ pages: ["The Meadow", "The Pier"], each: 10, wild: "Encore" }, and begin(n), which sets level n up: numbers past the last page\'s are the ones without end, and 0 is today\'s, such as make_level(12, today()). this.trek_won(stars) keeps how it went, and this.trek_name() is what the level is called.'],
            ['if this.on_map() { return this.trek_spots(); }', 'In spots, for the map of such a way, with this.trek_spot(id) in on_spot, which gives "fresh", "keep", or false, and this.draw_trek() in draw, over a background of yours. In on_key, if this.trek.screen != "play" { return this.trek_key(key); } gives the map and the end card their keys: Space or Enter for the main button, the arrows for the pages, T for today\'s, R for again, and M for the map. At a level\'s end, this.trek_end_spots() and this.draw_trek_end(#{ title: "Well done!", good: true, stars: 2, goo: "hero" }) give its card, with the streak under today\'s. A button of yours with the id map opens the map.'],
            ['this.topic_play(-1)', 'Questions by topic, with today\'s round and a streak. Content has topics, each [key, name, color, something to wear], and a list of questions under each key. The state needs tops: new_topics() and diary: new_diary(). Write topic_round(), how many a round has, topic_ask(question), which gets one from question_of(question), and topic_done(), its stars from 1 to 3. This begins a round: a topic\'s place, -1 for all, or -2 for today\'s. this.topic_learn(question, true) notes one as known, or false to have it come back, and this.topic_on() goes to the next.'],
            ['this.sketch_down([px, py]);', 'A paper to draw on, with brushes, colors, undo, and a pen for keys and controllers. The state needs art: new_sketch(), and content needs inks, twelve colors. Your game says where its paper is, by giving places on it from 0 to 1: this one in on_press, this.sketch_move(at) in on_move, this.sketch_up() in on_release, this.sketch_frame(seconds) in on_frame, and this.sketch_key(key) in on_key. drawing(this.sketch_all(), x, y, size, content("inks"), "light") shows it, and this.draw_sketch_pen(x, y, size) the pen.'],
            ['for s in sketch_spots(1.07) { all.push(s); }', 'Its colors, brushes, and widths, 0.285 high in all, in spots, with if this.sketch_spot(id) { return "keep"; } in on_spot and this.draw_sketch_tools(1.07) in draw. this.sketch_undo() and this.sketch_clean() are for buttons of yours, this.sketch_set(lines) puts a drawing on the paper, and sketch_sizes(), sketch_room(), sketch_keep(at), sketch_way(at), and sketch_brushes() can be written anew. sketch_link("A", lines) makes a link of a drawing, or "" when it\'s too long, and sketch_read(code, 1) reads one after so many letters, or gives ().'],
            ['this.gallery_hang(#{ day: 3, lines: this.art.all });', 'A gallery of twelve pictures: it hangs one up, or says why it can\'t. The state needs pictures: [] and gone: (), and your game writes see(one, i), gallery_label(one), and gallery_show(one, x, y, size). Then come this.gallery_spots() in spots, this.gallery_spot(id) in on_spot, this.draw_gallery() in draw, and this.gallery_down(i), after which the last one can be hung up again.'],
            ['if this.topics_home() { return this.topic_spots(); }', 'In spots, for the first screen of such a game, with this.draw_topics("Today\'s ten", "Done for today", "hero") in draw under this.draw_topics_title("My Quiz", "hero", "top_hat"). draw_topics_button() draws a way back to it, for a spot of yours that calls this.topic_spot("home"). this.tops.screen is home, play, or end. At the end, this.topic_end_spots() and this.draw_day_card(card, this.topic_end_buttons(), this.tops.topic == -2) give the card, and this.topic_spot(id) does what the buttons of both say.'],
            ['#{ pages: ["The Meadow", "The Pier"], each: [5, 4], called: "Hole", wild: "Wild Green", more: "The Wild Greens", daily: false, back: "Back", low: 0.15 }', 'All that journey() can say: each is a list when pages have different numbers of levels, called is the word for a level, more is on the button after the last one, daily: false leaves out the one a day, so the state needs no diary, back adds a button that closes the map, and low leaves room for something of yours above the buttons. names is a list of every level\'s name, or the name of the content\'s list of levels, such as "levels", when each has a name; trek_names(page), a function of yours, can give a page\'s names in place of it. this.trek_title(name) is "4. The Long Way" for a level with a name of its own, and trek_name() for the others. this.trek_total() is every star won so far.'],
            ['physics(things, 12, seconds)', 'Moves a list of boxes and balls on by a moment: they fall, bump, tip over, and stack. Each is #{ x, y, w, h } from its middle, and can have ball, angle, vx, vy, spin, fixed, bounce, grip, and weight. It gives the list back with touches, the places in the list of what each one touches, and hit, how fast it and what bumped into it came together. The second number is how hard they fall, toward higher y, and there can be 120 things.'],
            ['physics(things, 12, seconds, rows, 0.05)', 'The same on a map: rows of letters or numbers, with the size of a square. A dot, a space, or 0 is open, and the rest is solid ground, so digging is changing a square to 0.'],
            ['drag()', 'What\'s being dragged: #{ id, dx, dy, over }, or (). `over` is the spot it would be dropped on now, or "", so light that one up.'],
            ['sound("name");', 'Plays one of the game\'s sounds.'],
            ['play_notes(this.time, [#{ sound: "bass", at: 4.5, up: 7 }]);', 'Plays sounds exactly on time, for music. The first is the game\'s own time now, in seconds, which goes up with each on_frame, and each note has at, the moment it\'s played in that time. up is how many half-steps higher it is than the sound itself, 12 for an octave, or lower with a number below 0. It can also have time, how long it lasts, and loud, 1 for as loud as the sound is. Hand each note over once, 0.2 to 0.4 seconds before its moment, so an uneven frame never holds the beat up.'],
            ['music("intensity", 0.7);', 'Tells the game\'s song what the moment is like, from 0 for calm to 1, so it grows with a chase and settles after it. Call it whenever you like: it only counts when it changes. The song is named under Game, or as music in game.json, such as "music": "goo-realms", and what it follows is in the song: intensity and boss in that one. quiet turns any song down, which is done for you while somebody talks. Players hear music once they turn it on. Leave it out of a game that\'s played by ear, or name "none" to keep the jukebox still in it.'],
            ['level()', 'The level being played.'],
            ['setting("name")', 'One of the game\'s settings.'],
            ['content("name")', 'One of the game\'s lists. content("goods", "milk") and content("crew", 0) give one part of a big one without copying the rest, which is far quicker when you ask often.'],
            ['make_level(number)', 'That level, counting from 1: one made by hand while there are any, and then what make gives. Always the same one for the same number.'],
            ['make_level(1, puzzle.seed)', 'One of the many levels there can be, another in each new game.'],
            ['first_level()', 'The level a new game starts at: 1, or the one being tried in the Creator.'],
            ['draw_stretches(stretches(rows, 1, 1), 0, 0.2, 0.05, 0.3, 0.8, "dirt");', 'Caves and rock with round ends, from rows of numbers. stretches gives the strips of squares from the first number to the second. Then come where the map\'s corner is, the size of a square, and, in squares, how much each strip grows and how round it is.'],
            ['route(rows, [0, 0], [5, 3])', 'The shortest way from one square to another, as a list of [row, column], around what isn\'t 0 or ".". Empty when there\'s none.'],
            ['let found = this.rules.search("room 3", "steps_from", this.at, 8);', 'Looks for a way to the end of any puzzle, for a hint or to say that there\'s none any more. A position is a text or a list of whole numbers. Your steps_from(at) gives true for the end, or a list of [step, position] with all that can be done from there, and has the map before .search as this. The last number is how many positions to ask about now, so call it again, such as in on_frame, until found.done. Then found.left is how many steps are left, or -1 when there\'s no way, and found.steps the best ones. What it finds out is remembered under the name, until the game is closed.'],
            ['this.rules.search_deep("room 3", "steps_from", this.at, 60)', 'The same, for games with far too many positions to look at them all: it follows the first step of each list as far as that leads before it tries another, so give the most promising ones first. It finds a way quickly, though seldom the shortest. When found.known grows large, stop asking.'],
            ['this.rules.search_learn("room 3", "steps_from", first, ["0r", "0r", "1l"])', 'Tells a search a way that was worked out beforehand, so it only has to find back to it. true when it leads to the end.'],
            ['is_word("word")', 'Whether it\'s in the word list. Turn the word list on under Game.'],
            ['vessel_fills(#{ outline: points, walls: [[x1, y1, x2, y2, 0.03]], mouth: 0.5, fine: 60 })', 'How something hollow fills when goo is poured in at the top, such as a jar or a mold: level strips in the order they fill, each [x, y, wide, high]. It finds the lowest place, spills over walls, and rises on both sides of one it can go under. outline is a loop of [x, y], mouth where the goo comes in, and fine how many strips high it\'s cut, up to 120. Work it out once.'],
            ['find_words(this.letters, 8, 3, 7)', 'Every word of the word list that can be linked on a board of letters, the longest first, as #{ word, cells: [[row, col]] }. Letters touch on 4 sides, or 8 with corners, and then come the fewest and the most letters. A cell can hold two letters, such as "QU", and one with "" is never in a word. Ask once when the letters change, not in every frame.'],
            ['spell_word(this.letters, 8, "word")', 'One way to spell something on such a board, as a list of [row, col], or an empty list, such as for somebody who types.'],
            ['next_sum(#{ digits: this.digits, across: this.across, down: this.down, tray: this.tray })', 'The easiest step on a board from the sums puzzle maker, for a hint: row, col, number, and why: last (the last empty square of its line), line (all its line leaves), both (all its row and column leave), only (the last square for that number), or fit (its line adds up one way, given what the others leave). It also has down (whether the line is a column), rest (what that still needs), empty, numbers, across_leaves, and down_leaves. () when nothing follows, such as after a mistake.'],
            ['known = narrowed(known, links);', 'For puzzles about who has which place, all of them different. Each number in known is the set of places one of them may still have, where places 0 and 2 are 5. Each link is [[to, from], who, whom]: to has the places for whom that go with each place of who, as sets, and from the other way round. It takes away every place that can\'t be, until nothing more follows.'],
            ['let step = car_to_slide(this.cars, 6);', 'The next slide on the shortest way to open the way out for the first car in a parking lot, for a hint, as [car, where to along its line], or nothing when the way is open already. Each car has row, col, len, and down.'],
        ]],
        ['Crowds and maps', [
            ['this.goos.walk(this.rows, seconds);', 'Moves many things at once on a map of squares, around what\'s solid and each other. The map is rows of text, where a dot is open. Each thing is #{ x, z, to: [x, z], pace, size }, with X to the right and Z down the rows, and pace in squares a second. to becomes () once it\'s there, and turn is the way it faces. It can also have near (how close is close enough), thin: true (others walk through it), and firm: true (it never gives way). 250 things at most.'],
            ['this.goos.find_foes();', 'Gives each thing a foe: the id of the closest one with another side, within its reach, or (). Things with no hp left aren\'t noticed, and one with shy: 3 seems 3 squares further off, so others are chosen first. A few times a second is enough.'],
            ['this.goos.place_of("id", 7)', 'Where the first thing with that value is in a list, or -1.'],
            ['this.goos.near(x, z, "you")', 'Who of that side is around a place, the closest first, as [place in the list, how far]. "" is for everybody. Things with out: true are left out.'],
            ['this.goos.in_way(x, z, to_x, to_z, 0.8, "foe")', 'Who of that side stands within so far of the straight way from one place to another, such as of a pass or a shot, as [place in the list, how far along from 0 to 1, how far off], in the order they\'re passed.'],
            ['places_near(this.rows, x, z, 12, 0.8)', 'That many open places around one on such a map, so far apart, as [x, z], for a crowd to go to together.'],
            ['closest_square(this.rows, "tc", x, z)', 'The closest square of a map with one of those letters in it, as [row, column], or (). One in the middle of a patch of the same letter doesn\'t count, since nothing can stand beside it.'],
            ['this.seen = uncover(this.seen, this.goos, "you");', 'What\'s been seen of a map: rows of text with 0 for never, 1 for before, and 2 for now. It gives new rows, from how far each thing of that side sees (sees).'],
            ['veil(this.seen, 1, "#140c26");', 'Covers what was never seen with dark, and dims what isn\'t seen now, on the ground of a 2.5D scene whose squares are that large. Use it after the solid things and before words and buttons.'],
            ['let t = trips(this.roads, homes, shops, #{ reach: 2, far: 40 });', 'Sends everyone along the open squares of a map to the closest place with room: roads, pipes, power lines, or deliveries. Homes are [row, column, how many], and shops [row, column, how much room]. A place can stand reach squares from a road. It gives got (how many of each home arrived), to (which shop, or -1), far (how long the way was, or -1), used (how full each shop is), and busy (rows of how many went over each square). whole: true makes each take all it needs from one place or nothing, as for power, and slow, rows of numbers, makes squares take longer.'],
            ['around(rows, cols, [[4, 7, 3, 12]])', 'Rows of how much reaches each square of a map from what\'s around it: each is [row, column, how far it reaches, how much], and gives less further off, or takes away with a number below 0. For parks, smoke, or light.'],
            ['let now = this.floor.run_belts(seconds, #{ belts: 1.5 });', 'Moves goods along belts on a floor of squares, hundreds at once. Each thing is #{ r, c, does, to }: its row, its column, what it does, and the way it hands goods on (0 up, 1 right, 2 down, 3 left). now.took lists what was taken, as [which thing, the good, whether it was wanted], now.made what was made, and now.stuck which things have been held up for over 3 seconds. makes: 2 and gives: 2 make those twice as quick.'],
            ['does: "belt"', 'What a thing on the floor does. A belt carries one good, has, and from is the way it comes in. A cross has a second belt over it, to2. One that gives has a good and every, in seconds. One that makes also has needs, such as #{ blue: 1, pink: 2 }. One that splits shares between the belts that begin beside it, one that keeps holds up to most goods and gives out only those in its list called only, and one that takes has any: true or wants: #{ star: 5 }.'],
            ['if thing.held > 3.0 { }', 'How many seconds a thing on the floor has been held up, and lacks says why: a good it needs, "room", "refused" when what\'s next never takes this, or "end" when nothing\'s next.'],
            ['this.floor.show_belts(#{ y: 0.1, moved: this.moved, time: this.time });', 'Draws the belts in view and what\'s on them with your own models: belt, belt right, and belt left (going up, and turning from there), belt cross, belt mark (which slides along, by moved), and "good " with each good\'s name. Square 0, 0 goes from 0 to 1 across and toward the player.'],
            ['hex_place(c, 16)', 'Maps of hexagons are one list with a value for each, row after row, here 16 to a row, and every other row half a hexagon to the right. This gives where one is in the scene, [x, z], when each is 1 across. hex_at(x, z, 16, 14) is the one at a place, or -1, on a map with 14 rows.'],
            ['hex_around(c, 2, 16, 14)', 'Every hexagon within 2 steps of one, the closest first, with itself at the start. hex_apart(a, b, 16) is how many steps there are between two.'],
            ['hex_reach(costs, 16, c, 3)', 'What it takes to get from one, or from a list of them, to each of the others, or -1 when it\'s too far. costs has what it takes to go onto each, and 0 where nobody can. Whoever goes may take one more step as long as less than 3 has been used.'],
            ['hex_route(costs, 16, from, to)', 'The easiest way from one hexagon to another, or to the closest of a list, without the first. Empty when there\'s none. Those it goes to may be closed, such as a town.'],
            ['hex_best(values, 16, 2, 6)', 'For each hexagon, what the 6 best within 2 steps of it add up to, such as to find a good place for a town.'],
            ['hex_borders(owners, 16)', 'Every side between a hexagon that somebody owns, a number from 0, and one that isn\'t theirs, as [hexagon, owner, x, z, turn], for a block that runs along Z. -1 is nobody\'s.'],
            ['in_loop(points, x, y)', 'Whether a place is inside a loop drawn through some points, such as with a finger.'],
        ]],
        ['Cards', [
            ['deck()', 'All 52 cards, shuffled. Each is a number: 13 spades, hearts, clubs, then diamonds, ace to king. For games with more decks, 52 to 103 are the same cards of a second one, and so on up to eight.'],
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
            ['this.thought = weigh_moves("line", board, player, ahead, this.thought);', 'The same, one move each time it\'s called, so no frame waits for all of them. Start with (), call it once a frame until this.thought.done is true, and this.thought.best is then the move, or () when there is none.'],
            ['line_places(board, 5, player, 10)', 'For a game of making lines of any length, the 10 best empty cells for a player, each [row, col, makes, stops]: what playing there makes, and what it stops the other side from making. 1000 finishes a line, 500 leaves two ways to finish one, 100 leaves one way, and 60 or more leads to two ways next. line_worth(board, 5, player) is how good the board is for the one who just moved.'],
            ['let found = this.look_ahead("think", "steps_from", at, #{ ahead: 4, now: 8, most: 400 });', 'A computer player for a game with rules of your own. A position is a whole number, a text, or a list of those, in lists if you like. Your steps_from(at) gives all that the side whose turn it is can do, each as [step, position, worth], where worth is how good that position is for the one who took the step. Add "again" when the same side goes on, or "over" when the game ends there. It plays both sides\' best, ahead turns of them, and asks about now positions each time, so call it in on_frame until found.done. most is how many it asks about in all.'],
            ['found.steps[0][0]', 'What look_ahead found: the best steps first, each [step, worth]. With near: 2, all those within 2 of the best are there, to pick one by chance.'],
            ['winning_line(board, 4)', 'The cells of the first line of four, or an empty list.'],
            ['this.now = chess("", "e2e4 e7e5");', 'A game of chess after some moves, each from square to square, with a letter at the end for what a pawn becomes (e7e8q). The first is the board it began from, in the usual notation (FEN), or "" for a new game. It gives men (each [id, letter, column, row], with a capital letter for the side that goes first), lost, moves (every one that can be played), turn (1 or 2), check, end ("mate", "stalemate", "three", "fifty", "few", or "" while it goes on), last, name (the last move as it\'s written down), takes, played, and at (the board as FEN). An id stays with its piece, so it can glide.'],
            ['let found = chess_think("foe", "", this.moves, #{ most: 50000, deep: 6, loose: 40, slips: 5 }, 3000);', 'In on_frame, has a computer think about a game, so many positions each time, so the picture never stops. It gives () until it has chosen, and then its move and worth, in hundredths of a pawn. most is how many positions it looks at in all, deep how many moves ahead, loose how much worse a move it may choose, and slips how often in a hundred it misses something. attack, pawns, and safety, 100 each, are what it likes. With 0 in place of 3000 it answers with the best so far.'],
            ['chess_judge("", this.moves, 3000)', 'The same for a finished game: for each move played, how much it gave away, the best move there, and what the board was worth before it, as [gave, best, worth].'],
            ['chess_wins("", this.moves, 2)', 'The moves that win in 1 or 2 moves whatever the other side does, for puzzles. chess_name("", this.moves, "g1f3") gives a move as it\'s written down, such as "Nf3".'],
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

    // The browser checks that a copy it saved is still the newest. A page that says there's no such file is never its text.
    const fetchText = async (url, missing) => {
        const response = await fetch(url, { cache: 'no-cache' });
        if (!response.ok) throw new Error(missing);
        return response.text();
    };
    const fetchWords = () => fetchText('/game-data/words.txt', 'The word list couldn\'t be loaded. Please try again.');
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
                const [data, script] = await Promise.all(['game.json', 'script.rhai'].map(name => fetchText(`/game-data/${id}/${name}`, `There is no game named ${id}`)));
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
                const words = t._game.data.words ? await fetchWords() : '';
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
            // (A game without one leaves the jukebox playing, and one played by ear can hush it)
            const songs = el('select', {}, el('option', { value: '', text: 'None of its own' }), el('option', { value: 'none', text: 'No music at all: it\'s played by ear' }));
            if (data.music && data.music !== 'none') songs.append(el('option', { value: data.music, text: data.music }));
            songs.value = data.music || '';
            fetch('/music/songs.json').then(answer => answer.json()).then(list => {
                const known = list.filter(({ id }) => id !== data.music);
                songs.append(...known.map(({ id, title, mood }) => el('option', { value: id, text: `${title} (${mood})` })));
                const now = list.find(({ id }) => id === data.music);
                if (now) songs.querySelector(`[value="${CSS.escape(now.id)}"]`).innerText = `${now.title} (${now.mood})`;
            }).catch(() => { /* the two choices above are still there */ });
            songs.addEventListener('change', () => {
                if (songs.value) data.music = songs.value; else delete data.music;
                t.changed();
            });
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
                t.field('Song', songs, 'Played while the game is, for players who turn music on.'),
                el('label', { class: 'field' }, el('span', { text: 'Puzzle maker' }), makers, about),
                el('div', { class: 'toggles' },
                    t.toggle(data, 'daily', 'Daily puzzle', true),
                    t.toggle(data, 'timer', 'Timer', true),
                    t.toggle(data, 'undo', 'Undo and Reset', true),
                    t.toggle(data, 'two_pads', 'Two controllers', false),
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
                    el('div', { class: 'pair' }, t.field('Thick line after rows', t.input(piece, 'thick_rows', { type: 'number', min: 0, empty: 0 })), t.field('Thick line after columns', t.input(piece, 'thick_cols', { type: 'number', min: 0, empty: 0 })), t.field('How near a drag comes', t.input(piece, 'near', { type: 'number', min: 0, max: 1, step: 0.05, empty: 0 }))),
                    el('small', { text: 'A level\'s rows and cols, or the puzzle maker\'s, are used in place of these. With 0.7, a drag only counts near the middle of a cell, so it can go between corners.' }),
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
                const words = data.words ? await fetchWords() : '';
                const levels = JSON.parse(await webui.worker.made_levels(JSON.stringify(data), t._game.script, words, start, 8));
                coming.replaceChildren(...levels.map(({ number, plan, problem }) => {
                    const has = plan ? kinds.flatMap(([key]) => recipe[key] || []).map(({ name }) => [name, plan[name]]).filter(([, value]) => value !== false) : [];
                    const says = problem ? problem : plan ? [...has.map(([name, value]) => value === true ? title(name) : `${title(name)} ${value}`), `${Math.round(plan.hard * 100)}% hard`].join(', ') : 'Made by hand';
                    return el('div', { class: 'row', role: 'listitem' }, t.button(`Play ${number}`, () => { t._from = number; t.play(); }, `Play level ${number}`), el('span', { text: says, ...(problem && { class: 'problem' }) }));
                }));
                if (!levels.length) coming.innerText = 'These show once the script works.';
            };
            const showOrSay = () => show().catch(error => { coming.innerText = `${error?.message || error}`; });
            from.addEventListener('change', showOrSay);
            showOrSay();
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
                el('p', { text: 'Short tones the script plays with sound("name"), or as music with play_notes. Noise makes drums and wind: From and To are how high it hisses.' }),
                ...t.namedList(data.sounds, {
                    what: 'a sound', make: () => ({ wave: 'sine', from: 440, to: 660, time: 0.12, volume: 0.3 }),
                    body: (_, sound) => [
                        t.field('Tone', t.input(sound, 'wave', { options: ['sine', 'triangle', 'square', 'sawtooth', 'noise'] })),
                        number(sound, 'from', 'From', { min: 20, max: 8000 }), number(sound, 'to', 'To', { min: 20, max: 8000 }),
                        number(sound, 'time', 'Seconds', { min: 0.02, max: 2, step: 0.01 }), number(sound, 'volume', 'Volume', { min: 0, max: 1, step: 0.05 }),
                        number(sound, 'rise', 'Seconds to grow loud', { min: 0, max: 1, step: 0.01 }), number(sound, 'hold', 'Part of it held before it fades', { min: 0, max: 0.95, step: 0.05 }),
                        number(sound, 'muffle', 'Muffled above (0 for not at all)', { min: 0, max: 12000, step: 100 }), number(sound, 'thick', 'Thicker, by a second voice', { min: 0, max: 40 }),
                        number(sound, 'wobble', 'Wobble, in half-steps', { min: 0, max: 2, step: 0.05 }), number(sound, 'echo', 'Echo', { min: 0, max: 1, step: 0.05 }),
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
