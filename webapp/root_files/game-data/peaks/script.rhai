// Peaks: play cards one higher or one lower than the one in your hand, until the whole scene is gone.
// `cards` is the scene, each [row, column, kind, card, the places of the cards on top of it], where a column is half a card wide
// and the kinds are o, i (ice: only on a run of three), k (the key), and l (locked until the key is taken). `gone` has a 1 for each
// one taken. `hand` is what was played, last on top, with -1 for a wild goo. `pile` is what's left to turn over, last on top, and `whole`
// all that was in it.
//
// deal_out() makes a deal by playing it: it picks an open card, says it's one higher or lower than the hand, and goes on until the
// scene is gone. So every deal can be won, those of made scenes too.

fn journey() { #{ pages: ["Meadow Hills", "Frosty Ridge", "Gloom Valley", "Castle Heights"], each: 8, called: "Scene", wild: "Far Peak", more: "The Far Peaks", names: content("scenes").map(|s| s.name) } }
fn theme() { #{ button: "blue", path: "#ffffffd0" } }

fn start(puzzle) {
    let game = #{ trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, cards: [], gone: [], hand: [0], pile: [], whole: [], way: [], spare: 0, streak: 0, best: 0, wilds: 0, help: 0, look: 0, name: "", phase: "play", won: 0, hint: -1, think: 0, note: "", note_time: 0.0, land_at: 0.0, wait: 0.0, shown: 0 };
    game.trek.screen = "map";
    game
}

/* ---- Setting a scene up ---- */
fn begin(n) {
    let plan = if n == 0 { make_level(content("scenes").len() + 9, today() + 1) } else { make_level(n) };
    let made = n == 0 || n > trek_last();
    this.look = if made { ["meadow", "frost", "gloom", "castle"].index_of(plan.land) } else { trek_page(n) };
    this.name = if made { "" } else { plan.name };
    this.lay(plan, if n == 0 { today() } else { n * 131 + 7 });
    if !made && n == trek_first(this.look) { this.tell("land" + this.look); }
    if n > trek_last() { this.tell("far"); }
}
fn lay(plan, seed) {
    let cards = []; let rows = plan.rows;
    for r in 0..rows.len() { for c in 0..rows[r].len() { let kind = rows[r].sub_string(c, 1); if kind != "." { cards.push([r, c, kind, 0, []]); } } }
    for i in 0..cards.len() { for j in i + 1..cards.len() { if cards[j][0] == cards[i][0] + 1 && abs(cards[j][1] - cards[i][1]) < 2 { cards[i][4].push(j); } } }
    let deal = ();
    for go_again in 0..60 { deal = deal_out(cards, seed * 61 + go_again, plan.spare, plan.turns ?? 14); if deal != () { break; } }
    this.cards = deal.cards; this.pile = deal.pile; this.hand = [deal.first]; this.whole = deal.pile; this.way = [first_at(deal), deal.steps];
    let gone = []; gone.pad(cards.len(), 0); this.gone = gone;
    this.spare = plan.spare; this.streak = 0; this.best = 0; this.wilds = 0; this.help = 0; this.phase = "play"; this.won = 0; this.hint = -1; this.think = 0; this.note = ""; this.wait = 0.0; this.shown += 1;
}
// Ranks go around, from a king to an ace. `turns` is how many times in a hundred a new card is turned over on the way
fn deal_out(cards, seed, spare, turns) {
    let numbers = []; for i in 0..600 { numbers.push(i); }
    numbers = shuffled(numbers, seed);
    let used = 0; let left = []; left.pad(13, 4);
    let gone = []; gone.pad(cards.len(), 0);
    let rank = numbers.pop() % 13; left[rank] -= 1;
    let first = rank; let steps = []; let pile = []; let streak = 0; let way = 1; let todo = cards.len();
    let suits = []; for r in 0..13 { suits.push(shuffled([0, 1, 2, 3], seed + r * 7)); }
    first = suits[rank].pop() * 13 + rank;
    while todo > 0 {
        let open = []; let iced = false;
        for i in 0..cards.len() { if can_open(cards, gone, i) { if cards[i][2] == "i" && streak < 3 { iced = true; } else { open.push(i); } } }
        if numbers.len() < 5 || pile.len() > 20 { return (); }
        // (With nothing but ice left to take, it breaks)
        if open.len() == 0 && iced { iced = false; for i in 0..cards.len() { if can_open(cards, gone, i) { open.push(i); } } }
        let next = rank;
        if open.len() > 0 && (streak == 0 || iced || numbers.pop() % 100 >= turns) {
            if numbers.pop() % 100 < 28 { way = 0 - way; }
            next = (rank + way + 13) % 13;
            if left[next] == 0 { way = 0 - way; next = (rank + way + 13) % 13; }
            if left[next] == 0 { next = rank; }
        }
        if next != rank {
            let i = open[numbers.pop() % open.len()];
            rank = next; cards[i][3] = suits[rank].pop() * 13 + rank;
            gone[i] = 1; todo -= 1; streak += 1; steps.push(i);
        } else {
            let some = []; for r in 0..13 { if left[r] > 0 && r != rank { some.push(r); } }
            if some.len() == 0 { return (); }
            rank = some[numbers.pop() % some.len()];
            pile.push(suits[rank].pop() * 13 + rank); streak = 0; steps.push(100);
        }
        left[rank] -= 1;
    }
    // The cards after those are to spare
    for i in 0..spare {
        let some = []; for r in 0..13 { if left[r] > 0 { some.push(r); } }
        if some.len() == 0 { return (); }
        rank = some[numbers.pop() % some.len()]; left[rank] -= 1;
        pile.push(suits[rank].pop() * 13 + rank);
    }
    pile.reverse();
    #{ cards: cards, pile: pile, first: first, steps: steps }
}

// A scene of its own for the Far Peaks and for each day: hills with a random outline, the same on both sides
fn make(plan) {
    let cols = plan.wide * 2 - 1; let rows = []; let under = [];
    for c in 0..plan.wide { under.push(c * 2); }
    rows.push(under);
    for r in 1..plan.high {
        let row = [];
        for c in 1..cols - 1 {
            if c > (cols - 1) / 2 || !under.contains(c - 1) || !under.contains(c + 1) { continue; }
            if random(100) < 78 { row.push(c); if cols - 1 - c != c { row.push(cols - 1 - c); } }
        }
        if row.len() == 0 { break; }
        rows.push(row); under = row;
    }
    // (Turned over now and then, so the widest row comes off last)
    if random(3) > 0 { rows.reverse(); }
    let count = 0; let words = [];
    for row in rows { count += row.len(); let line = []; line.pad(cols, "."); for c in row { line[c] = "o"; } words.push(line); }
    if count < 17 || count > 33 { return (); }
    let low = words.len() - 1;
    if plan.keys && low > 1 {
        let on = []; for c in 0..cols { if words[low][c] == "o" { on.push(c); } }
        words[low][on[random(on.len())]] = "k";
        for c in 0..cols { if words[0][c] == "o" && random(2) == 0 { words[0][c] = "l"; } }
    }
    for n in 0..plan.ice { let r = random(low); let c = random(cols); if words[r][c] == "o" { words[r][c] = "i"; if words[r][cols - 1 - c] == "o" { words[r][cols - 1 - c] = "i"; } } }
    let all = []; for line in words { let text = ""; for l in line { text += l; } all.push(text); }
    let seed = random(100000);
    let level = #{ rows: all, spare: plan.spare, turns: 14 + (plan.hard * 8.0).to_int(), land: plan.land };
    // (Some never come out, such as ice with nothing beside it)
    let cards = [];
    for r in 0..all.len() { for c in 0..cols { let kind = all[r].sub_string(c, 1); if kind != "." { cards.push([r, c, kind, 0, []]); } } }
    for i in 0..cards.len() { for j in i + 1..cards.len() { if cards[j][0] == cards[i][0] + 1 && abs(cards[j][1] - cards[i][1]) < 2 { cards[i][4].push(j); } } }
    for k in 0..4 { if deal_out(cards, seed + k, level.spare, level.turns) != () { return level; } }
    ()
}

/* ---- Rules ---- */
fn can_open(cards, gone, i) {
    if gone[i] == 1 { return false; }
    let card = cards[i];
    for on in card[4] { if gone[on] == 0 { return false; } }
    if card[2] == "l" { for j in 0..cards.len() { if cards[j][2] == "k" { return gone[j] == 1; } } }
    true
}
fn is_open(i) { can_open(this.cards, this.gone, i) }
fn goes_on(card, on) { if on < 0 { return true; } let by = abs(card % 13 - on % 13); by == 1 || by == 12 }
fn in_hand() { this.hand[this.hand.len() - 1] }
fn can_take(i) { this.is_open(i) && goes_on(this.cards[i][3], this.in_hand()) && (this.cards[i][2] != "i" || this.streak >= 3 || this.only_ice()) }
// Ice breaks on a run of three, and when there's nothing but ice to take
fn only_ice() { for i in 0..this.cards.len() { if this.cards[i][2] != "i" && this.is_open(i) { return false; } } true }
fn left_over() { let n = this.gone.len(); for g in this.gone { n -= g; } n }
fn any_goes() { for i in 0..this.cards.len() { if this.can_take(i) { return true; } } false }
fn is_out() { this.phase == "play" && this.pile.len() == 0 && this.wilds == 0 && !this.any_goes() }

fn take(i) {
    let at = this.place(i);
    this.gone[i] = 1; this.hand.push(this.cards[i][3]); this.streak += 1; this.best = max(this.best, this.streak);
    this.hint = -1; this.think = 0;
    burst(at.x + at.w / 2.0, at.y + at.h / 2.0, if this.cards[i][2] == "i" { "ice" } else { "glow" }, if this.cards[i][2] == "o" { 7 } else { 18 });
    sound(["step1", "step2", "step3", "step4", "step5", "step6"][min(this.streak, 6) - 1]);
    if this.streak > 2 { rise("x" + this.streak, at.x + at.w / 2.0, at.y, 0.05 + min(this.streak, 10) * 0.003, "gold"); }
    if this.streak == 3 && this.cards.some(|c| c[2] == "i") { this.say_so("On a roll! Ice breaks now"); }
    if this.cards[i][2] == "k" { sound("key"); this.say_so("The locks are open!"); }
    if this.streak % 6 == 0 && this.wilds < 3 { this.wilds += 1; sound("wild"); this.say_so("Six in a row! A wild goo joins " + (if demo() { "Blue" } else { "you" })); }
    if this.left_over() == 0 { this.win(); }
}
fn win() {
    this.phase = "won"; this.wait = 1.1; this.note = "";
    this.won = if this.help > 0 { 1 } else if this.pile.len() >= this.spare { 3 } else if this.pile.len() * 2 >= this.spare { 2 } else { 1 };
    this.trek_won(this.won);
    sound("won"); fireworks(["gold", "blue", "flag"], 0.45);
}
fn turn_over() { this.hand.push(this.pile.pop()); this.streak = 0; this.hint = -1; this.think = 0; sound("deal"); }
// Never stuck: five more cards, the first of which fits, for one star at most
fn more_cards() {
    this.help += 1; this.hint = -1; this.think = 0;
    let some = []; for r in 0..4 { some.push(random(52)); }
    let open = []; for i in 0..this.cards.len() { if this.is_open(i) { open.push(this.cards[i][3]); } }
    // (Ice needs three in a row, which a wild goo starts)
    let near = pick(open) % 13; some.push(random(4) * 13 + (near + pick([1, 12])) % 13);
    this.pile = some; this.whole = some; this.wilds = min(this.wilds + 1, 3);
    sound("wild"); this.say_so("Five more cards, and a wild goo");
}

/* ---- A hint that knows ---- */
// It plays on from here, in its head, until the scene is gone. A position is what's gone, the hand, the pile, the run, and the
// wild goos left. It looks at some each frame
fn first_at(deal) { [0, deal.first % 13, deal.pile.len(), 0, 0] }
fn think_on() {
    let mind = "peaks " + this.shown + " " + this.trek.level + " " + this.help;
    // (The way the deal was made is one, so there's always one from the start, and seldom far from where a player is)
    if this.think == 1 { this.think = 2; if this.help == 0 { this.search_learn(mind, "steps_from", this.way[0], this.way[1]); } }
    let bits = 0; for i in 0..this.gone.len() { if this.gone[i] == 1 { bits += 1 << i; } }
    let hand = this.in_hand();
    let found = this.search_deep(mind, "steps_from", [bits, if hand < 0 { 13 } else { hand % 13 }, this.pile.len(), min(this.streak, 3), this.wilds], 45);
    if !found.done && found.known < 5000 { return; }
    this.think = 0;
    if found.done && found.left > 0 { this.hint = found.steps[0][0]; this.say_so(if this.hint == 100 { "Turn over a card" } else if this.hint == 101 { "Use a wild goo now" } else { "This one leads to the top" }); }
    else {
        this.hint = 100;
        for i in 0..this.cards.len() { if this.can_take(i) { this.hint = i; } }
        if this.hint == 100 && this.pile.len() == 0 { this.hint = if this.wilds > 0 { 101 } else { -1 }; }
        this.say_so(if found.done { "No way to the top from here. Try Undo" } else { "I'm not sure from here. This may help" });
    }
}
fn steps_from(at) {
    let bits = at[0]; let n = this.cards.len();
    if bits == (1 << n) - 1 { return true; }
    let all = []; let rank = at[1]; let streak = at[3]; let key = true;
    for c in 0..n { if this.cards[c][2] == "k" { key = (bits >> c) % 2 == 1; } }
    let i = 0; let ice = []; let other = false;
    for card in this.cards {
        if (bits >> i) % 2 == 0 && (card[2] != "l" || key) {
            let open = true;
            for on in card[4] { if (bits >> on) % 2 == 0 { open = false; break; } }
            if open {
                if card[2] != "i" { other = true; }
                let by = abs(card[3] % 13 - rank);
                if rank == 13 || by == 1 || by == 12 {
                    let step = [i, [bits + (1 << i), card[3] % 13, at[2], min(streak + 1, 3), at[4]]];
                    if card[2] == "i" && streak < 3 { ice.push(step); } else { all.push(step); }
                }
            }
        }
        i += 1;
    }
    if !other { all += ice; }
    if all.len() > 1 { all.reverse(); }
    if at[2] > 0 { all.push([100, [bits, this.whole[at[2] - 1] % 13, at[2] - 1, 0, at[4]]]); }
    if at[4] > 0 && rank != 13 { all.push([101, [bits, 13, at[2], streak, at[4] - 1]]); }
    all
}

/* ---- Places ---- */
fn size() { let wide = 0; for c in this.cards { wide = max(wide, c[1] + 2); } let high = 0; for c in this.cards { high = max(high, c[0] + 1); } [wide, high] }
fn place(i) {
    let all = this.size(); let step = min(0.965 / all[0], 0.068);
    let w = step * 1.93; let h = w * 1.4;
    let down = min(h * 0.62, (0.79 - h) / max(all[1] - 1, 1));
    let top = 0.15 + (0.79 - h - down * (all[1] - 1)) / 2.0;
    #{ x: 0.5 - all[0] * step / 2.0 + this.cards[i][1] * step + step * 0.035, y: top + this.cards[i][0] * down, w: w, h: h }
}
fn pile_box() { #{ x: 0.075, y: 1.235, w: 0.16, h: 0.224 } }
fn hand_box() { #{ x: 0.33, y: 1.235, w: 0.16, h: 0.224 } }

/* ---- What can be pressed ---- */
// On a phone held sideways: the cards, and beside them the name, the climb (part 2, where only the scene shows), and the tray
fn sideways() {
    if this.phase != "play" || this.on_map() || this.talking() { return (); }
    [[0.01, 0.138, 0.98, 0.817], [0.02, 0.02, 0.96, 0.11], [0.01, 9.0, 0.98, 0.6], [0.02, 1.108, 0.96, 0.387]]
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "won" { return if this.wait > 0.0 { [] } else { this.trek_end_spots() }; }
    let all = [#{ id: "map", x: 0.03, y: 0.025, w: 0.1, h: 0.1, label: "Map of the scenes", key: "m" }];
    for i in 0..this.cards.len() {
        if !this.is_open(i) { continue; }
        let b = this.place(i); let kind = this.cards[i][2];
        all.push(#{ id: "p" + i, x: b.x, y: b.y, w: b.w, h: b.h, label: card_name(this.cards[i][3]) + if kind == "i" { ", in ice" } else if kind == "k" { ", with the key" } else { "" } });
    }
    let b = pile_box();
    if this.pile.len() > 0 { all.push(#{ id: "pile", x: b.x - 0.02, y: b.y - 0.01, w: b.w + 0.05, h: b.h + 0.02, label: "Turn over a card, " + this.pile.len() + " left", key: "d" }); }
    else if this.is_out() { all.push(#{ id: "more", x: 0.03, y: 1.27, w: 0.26, h: 0.13, label: "Five more cards", key: "d" }); }
    if this.wilds > 0 { all.push(#{ id: "wild", x: 0.54, y: 1.245, w: 0.19, h: 0.24, label: "Use a wild goo, " + this.wilds + " left", key: "w" }); }
    all.push(#{ id: "hint", x: 0.765, y: 1.3, w: 0.205, h: 0.11, label: "Hint", key: "h" });
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.on_map() || this.phase == "won" { return this.trek_spot(id); }
    this.note = "";
    switch id {
        "map" => { return this.trek_spot("map"); }
        "pile" => { if this.pile.len() == 0 { return false; } this.turn_over(); return true; }
        "more" => { this.more_cards(); return true; }
        "wild" => { if this.wilds == 0 || this.in_hand() < 0 { return false; } this.wilds -= 1; this.hand.push(-1); this.hint = -1; this.think = 0; sound("wild"); return true; }
        "hint" => { sound("tap"); this.think = 1; return "keep"; }
        _ => {}
    }
    if !id.starts_with("p") { return false; }
    let i = parse_int(id.sub_string(1));
    if !this.is_open(i) { return false; }
    if !this.can_take(i) {
        sound("no");
        let near = goes_on(this.cards[i][3], this.in_hand());
        this.say_so(if near { "Ice breaks when you play three in a row" } else { "Needs to be one higher or lower" });
        return "keep";
    }
    this.take(i);
    true
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.on_map() || this.phase == "won" { return false; }
    let id = switch key { "d" | " " => if this.pile.len() > 0 { "pile" } else if this.is_out() { "more" } else { "" }, "w" => "wild", "h" => "hint", "m" => "map", _ => "" };
    if id == "" { false } else { this.on_spot(id) }
}
fn on_frame(seconds) {
    if !demo() { return this.play_frame(seconds); }
    // (From the beginning, whatever was on when Demo was pressed)
    if this.auto == () { this.demo_begin(); return true; }
    this.play_frame(seconds);
    this.demo_turn(seconds);
    true
}
fn play_frame(seconds) {
    if this.talk_frame(seconds) { return true; }
    if this.on_map() { return false; }
    if this.wait > 0.0 { this.wait -= seconds; if this.wait <= 0.0 && this.trek.level == 32 { this.tell("end"); } }
    this.note_frame(seconds);
    if this.think > 0 { this.think_on(); }
    this.think > 0 || this.wait > 0.0 || this.note != ""
}

/* ---- Telling ---- */
fn finished() { false }
fn status() {
    if this.talking() { return ""; }
    if this.on_map() { return ""; }
    if this.phase == "won" { return "The scene is clear!"; }
    if this.is_out() { return "No card fits. Undo, or take five more cards."; }
    let hand = this.in_hand();
    (if demo() { "In Blue's hand: " } else { "In your hand: " }) + (if hand < 0 { "a wild goo" } else { card_name(hand) }) + ". Cards left: " + this.left_over() + ". Pile: " + this.pile.len()
}
fn share() { if this.trek_total() == 0 { "" } else { counted(this.trek_total(), "star") + " in Peaks!" } }

/* ---- Drawing: a mountain that our goo climbs as the cards go ---- */
fn skies() { [["#4f9fe8", "#d8efff"], ["#5f86c8", "#e6f0ff"], ["#1d1440", "#5a3f8c"], ["#c96a5a", "#ffe0b0"]][this.look] }
fn far_kinds() { [[["#7fbf6a", "#8a8f8a"], ["#e8f0fa", "#7f93b4"], ["#4a3a78", "#33285c"], ["#a8785c", "#8a5a50"]][this.look], ["grass", "", "", ""][this.look]] }
fn ground() {
    let v = this.look + 1;
    if !new_land("peaks", v) { return; }
    let look = [
        #{ kinds: [#{ name: "top", color: "#5fae48", cliff: "#8a7a66", look: "grass" }, #{ name: "far", color: "#7dbb74", cliff: "#8f9a9a", look: "plain" }, #{ name: "path", color: "#d8b67e", cliff: "#a98a62", look: "sand" }], tall: 8.0 },
        #{ kinds: [#{ name: "top", color: "#f2f7ff", cliff: "#7c8fae", look: "sand" }, #{ name: "far", color: "#e9f1fc", cliff: "#8ea2c2", look: "plain" }, #{ name: "path", color: "#b9cbe2", cliff: "#7c8fae", look: "sand" }], tall: 12.0 },
        #{ kinds: [#{ name: "top", color: "#5a4690", cliff: "#3a2c66", look: "rock" }, #{ name: "far", color: "#46377a", cliff: "#30245a", look: "rock" }, #{ name: "path", color: "#8f78c8", cliff: "#3a2c66", look: "sand" }], tall: 10.0 },
        #{ kinds: [#{ name: "top", color: "#8aa04c", cliff: "#8f6a58", look: "grass" }, #{ name: "far", color: "#b98264", cliff: "#9a6656", look: "plain" }, #{ name: "path", color: "#e2c08c", cliff: "#a98a62", look: "sand" }], tall: 9.0 }
    ][this.look];
    let parts = [];
    // Mountains far behind, and then the hill to climb
    for i in 0..8 { let t = look.tall * (0.8 + luck(i + this.look * 11) * 0.7); parts.push(#{ x: 3.5 + i * 5.6, z: 7.0 + luck(i + 40) * 5.0, w: 9.0 + luck(i + 9) * 3.5, d: 9.0, h: t, soft: 1.0, kind: "far" }); }
    parts.push(#{ x: 24.4, z: 27.0, w: 17.0, d: 9.0, h: 3.5, soft: 0.9, kind: "top" });
    parts.push(#{ x: 24.8, z: 27.0, w: 6.0, d: 5.0, h: 4.1, soft: 0.75, kind: "top" });
    parts.push(#{ way: way_up(), w: 1.5, kind: "path" });
    land("peaks", v, #{ wide: 46, deep: 44, step: 0.5, base: 0.9, rough: 0.14, seed: 5 + this.look, ragged: 0.25, kinds: look.kinds, parts: parts });
}
fn way_up() { [[16.3, 28.7, 1.6], [18.0, 28.9, 1.9], [19.8, 28.2, 2.4], [21.4, 28.5, 2.9], [23.0, 27.7, 3.6], [24.6, 27.1, 4.2]] }
// The place part of the way up, from 0 to 1
fn at_part(part) {
    let all = way_up(); let at = limit(part, 0.0, 0.999) * (all.len() - 1); let i = at.to_int(); let t = at - i;
    let x = all[i][0] + (all[i + 1][0] - all[i][0]) * t; let z = all[i][1] + (all[i + 1][1] - all[i][1]) * t;
    [x, land_high("peaks", x, z), z]
}
fn draw_scene() {
    let s = this.skies();
    this.ground();
    // (The hill stands in its own part when they're side by side)
    let part = shown_part(2); let x = 20.6; let down = 0.0;
    if part != () { x -= (part[0] + part[2] / 2.0 - 0.5) * 11.5; down = (1.05 - part[1] - part[3] / 2.0) * 8.9; }
    camera(x, 8.6, 46.0, x, 6.2 - down, 26.0, 37);
    sky(s[0], s[1]); haze(s[1], 24.0, if this.look == 2 { 62.0 } else { 78.0 });
    sunlight(-0.5, 0.75, 0.55, [1.0, 0.95, 0.45, 0.9][this.look]);
    solid_land("peaks");
    if model("peaks things " + this.look) {
        for i in 0..15 {
            let x = 13.0 + luck(i * 3 + 1) * 17.0; let z = if i < 8 { 21.0 + luck(i * 5 + 2) * 4.0 } else { 31.0 + luck(i * 7) * 4.0 };
            if z > 30.0 && x > 15.5 && x < 25.6 { continue; }
            let y = land_high("peaks", x, z) - 0.08; let g = 0.75 + luck(i + 60) * 0.7;
            switch this.look {
                0 => solid_tree(#{ x: x, y: y, z: z, w: 1.5 * g, h: 2.3 * g, color: if i % 5 == 0 { "#8cc84a" } else { "#4f9f3f" }, trunk: "#8a5f3c", seed: i + 1 }),
                1 => solid_tree(#{ x: x, y: y, z: z, w: 1.4 * g, h: 2.6 * g, color: if i % 3 == 0 { "#dfeefb" } else { "#4f8f86" }, trunk: "#6f5646", seed: i + 1, kind: "pine" }),
                2 => { for k in 0..3 { solid_can(#{ x: x + (k - 1) * 0.35, y: y + 0.5 * g, z: z + k * 0.1, w: 0.42 * g, h: (1.0 + k % 2) * g, top: 0.05, sides: 6, roll: (1 - k) * 16, color: ["#7fe8ff", "#ff8ff0", "#a98cff"][i % 3], look: "glow" }); } }
                _ => solid_tree(#{ x: x, y: y, z: z, w: 1.4 * g, h: 2.2 * g, color: ["#d9803a", "#c2512f", "#e0a53a"][i % 3], trunk: "#6f4a34", seed: i + 1 })
            }
        }
        if this.look == 3 {
            // The King's castle, far up behind
            for t in [[28.4, 6.4, 1.7, 6.0], [31.2, 8.0, 1.5, 7.6], [25.4, 5.8, 1.3, 5.0]] {
                let y = land_high("peaks", t[0], 14.0);
                solid_can(#{ x: t[0], y: y + t[3] / 2.0 - 0.6, z: 14.0, w: t[2], h: t[3], color: "#e6cdb8", look: "stone" });
                solid_can(#{ x: t[0], y: y + t[3] + 0.2, z: 14.0, w: t[2] * 1.4, h: 1.9, top: 0.0, color: "#9a4fc0" });
            }
        }
        end_model();
    }
    solid_model("peaks things " + this.look, #{ x: 0, y: 0, z: 0 });
}
fn draw_climb() {
    let done = this.gone.len() - this.left_over(); let part = if this.gone.len() == 0 { 0.0 } else { done * 1.0 / this.gone.len() };
    let top = at_part(1.0);
    solid_can(#{ x: top[0] + 0.55, y: top[1] + 0.95, z: top[2], w: 0.09, h: 1.9, color: "#f4efe6" });
    solid_block(#{ x: top[0] + 1.0, y: top[1] + 1.55, z: top[2], w: 0.9, h: 0.56, d: 0.06, round: 0.03, color: "flag", turn: wave(1.6, 0) * 10 });
    let p = this.climb_at(part); let at = at_part(p);
    let won = this.phase == "won";
    solid_goo(#{ name: "climber", x: at[0], y: at[1] + if won { abs(wave(7.0, 0)) * 0.5 } else { 0.0 }, z: at[2] + 0.1, size: 1.15, color: "hero", turn: if won { 0 } else { 28 }, mood: if won || this.streak > 2 { "joy" } else if this.is_out() { "worried" } else { "happy" }, wears: ["backpack"] });
    // The guide waits at the top
    solid_goo(#{ name: "guide", x: top[0] - 1.0, y: top[1] - 0.1, z: top[2] - 0.75, size: 0.95, color: "guide", mood: if won { "joy" } else { "happy" }, wears: ["horns", "scarf"], turn: -14 });
}
fn climb_at(part) { glide("climb " + this.shown, part * 0.9) }

/* ---- Drawing: the cards ---- */
fn draw_kind(kind, b, streak) {
    let s = b.w * 0.5;
    if kind == "i" {
        rect(b.x, b.y, b.w, b.h, b.w * 0.1, fade("ice", if streak >= 3 { 0.3 } else { 0.55 }));
        for k in 0..3 { line(b.x + b.w * [0.12, 0.62, 0.3][k], b.y + b.h * [0.5, 0.42, 0.95][k], b.x + b.w * [0.46, 0.93, 0.66][k], b.y + b.h * [0.72, 0.7, 0.8][k], b.w * 0.025, fade("#ffffff", 0.9)); }
        frame(b.x, b.y, b.w, b.h, b.w * 0.1, b.w * 0.045, "ice");
    }
    if kind == "k" { draw_key(b.x + b.w * 0.5, b.y + b.h * 0.42, b.w * 0.42); }
    if kind == "l" { rect(b.x, b.y, b.w, b.h, b.w * 0.1, fade("lock", 0.45)); draw_lock(b.x + b.w * 0.5, b.y + b.h * 0.42, s); }
}
fn draw_key(x, y, s) {
    plain_oval(x - s * 0.62, y - s * 0.62, s * 1.24, s * 1.24, fade("lock", 0.92));
    ring(x - s * 0.42, y - s * 0.24, s * 0.44, s * 0.44, s * 0.13, "gold");
    line(x, y, x + s * 0.42, y, s * 0.13, "gold"); line(x + s * 0.36, y, x + s * 0.36, y + s * 0.2, s * 0.12, "gold"); line(x + s * 0.18, y, x + s * 0.18, y + s * 0.15, s * 0.12, "gold");
}
fn draw_lock(x, y, s) {
    frame(x - s * 0.24, y - s * 0.52, s * 0.48, s * 0.6, s * 0.22, s * 0.12, "#e8ecf6");
    rect(x - s * 0.42, y - s * 0.12, s * 0.84, s * 0.62, s * 0.12, "gold");
    plain_oval(x - s * 0.09, y + s * 0.05, s * 0.18, s * 0.18, "lock"); line(x, y + s * 0.16, x, y + s * 0.3, s * 0.1, "lock");
}
fn draw() {
    if this.gone.len() == 0 || this.on_map() { this.draw_way(); this.draw_talk(); return; }
    this.draw_scene();
    this.draw_climb();
    let key = true; for i in 0..this.cards.len() { if this.cards[i][2] == "k" { key = this.gone[i] == 1; } }
    for i in 0..this.cards.len() {
        if this.gone[i] == 1 { continue; }
        let b = this.place(i); let card = this.cards[i]; let covered = false;
        for on in card[4] { if this.gone[on] == 0 { covered = true; break; } }
        // (In the valley, a card shows its face once nothing is on it)
        if covered && this.look == 2 { card_back(b.x, b.y, b.w, b.h); }
        else {
            playing_card(card[3], b.x, b.y, b.w, b.h);
            if covered { plain_rect(b.x, b.y, b.w, b.h, b.w * 0.1, "covered"); }
        }
        if card[2] != "o" && !(card[2] == "l" && key) { draw_kind(card[2], b, this.streak); }
        if this.hint == i { frame(b.x - 0.005, b.y - 0.005, b.w + 0.01, b.h + 0.01, b.w * 0.12, 0.009 + abs(wave(3.0, 0)) * 0.005, "gold"); }
    }
    if this.phase == "won" && this.wait <= 0.0 && !this.talking() {
        this.draw_trek_end(#{ title: ["", "Scene clear!", "Well climbed!", "What a climb!"][this.won], good: true, stars: this.won, goo: "hero", says: if this.won == 3 { "Longest run: " + this.best } else if this.help > 0 { "Three stars: no extra cards" } else { "Three stars: " + counted(this.spare, "card") + " left in the pile" } });
        return;
    }
    // The pile, the hand, and the wild goos
    rect(0.02, 1.2, 0.96, 0.29, 0.05, "tray");
    let b = pile_box(); let n = this.pile.len();
    if n == 0 {
        if this.is_out() { draw_button(#{ x: 0.03, y: 1.27, w: 0.26, h: 0.13 }, "5 more", "good", true); } else { dent(b.x, b.y, b.w, b.h, 0.016, "slot"); }
    } else {
        let back = min(n, 5);
        for k in 0..back { card_back(b.x - 0.026 + (4 - back + 1 + k) * 0.009, b.y, b.w, b.h); }
        rect(b.x + 0.055, b.y + 0.165, 0.085, 0.056, 0.026, "shade"); text(n, b.x + 0.0975, b.y + 0.194, 0.043, "light");
        if this.hint == 100 { frame(b.x + 0.005, b.y - 0.005, b.w + 0.01, b.h + 0.01, 0.018, 0.012, "gold"); }
    }
    let h = hand_box(); let top = this.in_hand();
    if this.hand.len() > 1 { let under = this.hand[this.hand.len() - 2]; if under >= 0 { playing_card(under, h.x, h.y, h.w, h.h); } }
    if top < 0 { draw_wild(h.x, h.y, h.w, h.h, true); }
    else { let from = this.came_from(); move_card(top, h.x, h.y, h.w, h.h, from[0], from[1]); }
    // (Six in a row bring a wild goo, so how many there are now always shows)
    for k in 0..6 { plain_oval(0.547 + k * 0.032, 1.217, 0.025, 0.025, if k < this.streak % 6 { "gold" } else { fade("#ffffff", 0.28) }); }
    if this.wilds > 0 {
        for k in 0..this.wilds { draw_wild(0.575 + (k * 2 - this.wilds + 1) * 0.013, 1.258, 0.118, 0.158, k + 1 == this.wilds); }
        if this.hint == 101 { frame(0.569 + (this.wilds - 1) * 0.013, 1.252, 0.13, 0.17, 0.016, 0.012, "gold"); }
        rect(0.555, 1.422, 0.158, 0.052, 0.026, "wild"); text("Wild", 0.634, 1.449, 0.042, "light");
    } else {
        frame(0.575, 1.258, 0.118, 0.158, 0.016, 0.006, fade("#ffffff", 0.4)); plain_sign("star", 0.604, 1.307, 0.06, 0.06, fade("#ffffff", 0.4));
        text("6 in a row", 0.634, 1.449, 0.034, "light");
    }
    draw_button(#{ x: 0.765, y: 1.3, w: 0.205, h: 0.11 }, if this.think > 0 { "..." } else { "Hint" });
    draw_map_button(#{ x: 0.03, y: 0.025, w: 0.1, h: 0.1 });
    let words = if this.name == "" { this.trek_name() } else { this.name };
    rect(0.16, 0.032, 0.52, 0.085, 0.042, "shade"); text(words, 0.42, 0.076, fits(words, 0.48, 0.05), "light");
    badge(this.left_over() + " left", 0.71, 0.032, 0.26);
    if this.is_out() { lines_in_pill("No card fits. Undo, or take five more", 1.155); } else if this.note != "" { this.draw_note(1.115); }
    this.draw_talk();
}
// Where the card now in the hand came from: its place in the scene, or the pile
fn came_from() {
    if this.streak > 0 { let top = this.in_hand(); for i in 0..this.cards.len() { if this.cards[i][3] == top && this.gone[i] == 1 { let b = this.place(i); return [b.x, b.y]; } } }
    [pile_box().x, pile_box().y]
}
// A wild goo's card: a goo in every suit
fn draw_wild(x, y, w, h, awake) {
    rect(x, y, w, h, w * 0.1, "#fffdf7"); rect(x + w * 0.06, y + w * 0.06, w * 0.88, h - w * 0.12, w * 0.07, "wild");
    for k in 0..4 { plain_sign(["spade", "heart", "club", "diamond"][k], x + w * [0.1, 0.66, 0.66, 0.1][k], y + [w * 0.12, w * 0.12, h - w * 0.36, h - w * 0.36][k], w * 0.24, w * 0.24, fade("#ffffff", 0.85)); }
    goo(#{ name: "wild goo " + (x * 1000).to_int(), x: x + w * 0.16, y: y + h / 2.0 - w * 0.34, size: w * 0.68, color: "gold", mood: if awake { "joy" } else { "happy" }, clear: 0.3 });
}
fn draw_way() {
    this.look = min(this.trek.page, 3);
    this.draw_scene();
    this.draw_trek();
}

/* ---- A demo: it follows the way the deal was made, through every land, but never today's scene or the next one ---- */
fn demo_begin() {
    // (The scene the player would open next is passed over, as today's always is, so as not to give either away)
    let skip = this.trek.reached;
    let game = start(());
    game.auto = #{ t: 0.0, count: 0, at: 0, stage: 0, hinted: false, wilded: false, skip: skip };
    this = game;
}
// The scene to play after so many: one of each land, another of the second, and a Far Peak, and then the next of each
fn demo_scene(count) {
    let k = count % 6; let round = (count / 6) % 8;
    let n = [1, 9, 13, 17, 25, 33][k] + round;
    if n == this.auto.skip { n + 1 } else { n }
}

fn demo_turn(seconds) {
    this.auto.t += seconds;
    if this.talking() {
        if this.auto.t > 2.0 { this.auto.t = 0.0; this.go_on(); }
        return;
    }
    if this.on_map() {
        if this.auto.t < 1.6 { return; }
        let n = this.demo_scene(this.auto.count);
        this.auto.t = 0.0; this.auto.stage = 0; this.auto.at = 0; this.auto.hinted = false; this.auto.wilded = false;
        sound("tap");
        this.trek_play(n);
        return;
    }
    if this.phase == "won" {
        if this.wait > 0.0 { this.auto.t = 0.0; return; }
        if this.auto.t < 4.0 { return; }
        this.auto.t = 0.0; this.auto.count += 1;
        // The map, at the next scene, with the ones before it done
        let n = this.demo_scene(this.auto.count);
        this.on_spot("map");
        this.trek.reached = n; this.trek.stars = []; this.trek.stars.pad(n - 1, 3);
        this.trek.page = trek_page(n);
        return;
    }
    if this.think > 0 { this.auto.t = 0.0; return; }
    if this.auto.at >= this.way[1].len() { return; }
    let step = this.way[1][this.auto.at];
    switch this.auto.stage {
        0 => {
            if this.auto.t < 0.35 { return; }
            this.auto.t = 0.0;
            // It asks for a hint once a scene
            if !this.auto.hinted && this.auto.at >= 3 { this.auto.hinted = true; this.on_spot("hint"); this.auto.stage = 2; return; }
            // A wild goo goes on before the next card, which goes on it
            if this.wilds > 0 && !this.auto.wilded && step < 100 { this.auto.wilded = true; this.on_spot("wild"); this.auto.stage = 3; return; }
            this.hint = step; this.auto.stage = 1;
        }
        1 => {
            if this.auto.t < 0.6 { return; }
            this.auto.t = 0.0; this.auto.stage = 0; this.auto.at += 1; this.note = "";
            this.on_spot(if step == 100 { "pile" } else { "p" + step });
        }
        2 => {
            // (What the hint found is shown, as the way the demo goes on)
            this.hint = step; this.auto.t = 0.0; this.auto.stage = 4;
        }
        3 => { if this.auto.t > 0.8 { this.auto.t = 0.0; this.auto.stage = 0; } }
        _ => { if this.auto.t > 1.0 { this.auto.t = 0.0; this.auto.stage = 1; } }
    }
}
