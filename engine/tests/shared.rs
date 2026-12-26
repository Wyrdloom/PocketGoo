//! The functions every game's script can use without writing them (`src/shared/`).

mod common;
use fabric_engine_web::Player;
use serde_json::{Value, json};
use std::collections::{BTreeMap, BTreeSet};

const SCRIPT: &str = r##"
fn theme() { #{ button: "#aa3366" } }
fn start(puzzle) { let g = #{ coins: 20, level: 2, phase: "play", stars: [3, 1], reached: 3, went: 0.0, out: "" }; g.tell("one"); g }
fn items() { [#{ id: "drill", name: "Drill", sign: "bolt", level: this.level, most: 4, price: price_at(15, 1.6, this.level) }, #{ id: "lamp", name: "Lamp", sign: "star" }] }
fn map() { #{ title: "The Way", places: map_places(4, 0.2, 0.3, 0.6, 0.8), names: ["A", "B", "C", "D"], stars: this.stars, reached: this.reached, now: 3, far: "Farther" } }
fn buttons() { [["on", "Next level"], ["again", "Again"], ["map", "Map"]] }
fn draw() {
    if this.phase == "map" { draw_map_of(this.map()); return; }
    draw_shop(this.items(), this.coins, 1.1, 0.3);
    badge("Level 3", 0.03, 0.03, 0.3); badge("star", paint("star"), short(12500), 0.6, 0.03, 0.35);
    draw_map_button(#{ x: 0.4, y: 0.03, w: 0.12, h: 0.12 });
    if this.phase == "over" { draw_card(#{ title: "Well done!", good: true, stars: 2, goo: "#3366cc", says: "Two of three" }, buttons()); }
    this.draw_stick();
    this.draw_talk();
}
fn finished() { false }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.phase == "map" { return map_spots(this.map()); }
    if this.phase == "over" { return card_spots(buttons()); }
    shop_spots(this.items(), 1.1, 0.3)
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.phase == "map" { this.out = map_choice(this.map(), id); return "keep"; }
    if id == "drill" { this.level += 1; } else { this.out = id; }
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    switch key { "m" => this.phase = "map", "o" => this.phase = "over", "p" => this.phase = "play", "again" => this.tell("one"), "gone" => this.out = this.time_away(100), "where" => this.out = [[1, "coins", "items"].index_of("items"), ["coins"].index_of("items")], "short" => this.out = [short(999), short(9999), short(12500), short(3400000), short(250000), short(1000000)], _ => return is_steering(key) }
    true
}
fn on_press(x, y) { this.stick_down(x, y); true }
fn on_move(x, y) { this.stick_move(x, y); true }
fn on_release(x, y) { this.stick_up(); true }
fn on_frame(seconds) { if this.talk_frame(seconds) { return true; } this.way = this.steer(); true }
"##;

fn game() -> Player { game_of(SCRIPT) }

fn game_of(script: &str) -> Player {
    let data = json!({ "name": "Test", "background": "#ffffff", "height": 1.5, "content": {
        "tale": { "one": [["you", "Hello."], ["king", "Go away."]] },
        "people": { "you": { "who": "You", "color": "#3366cc" }, "king": { "who": "King", "color": "#663366" } }
    } });
    Player::new(&data.to_string(), script, 0, 3, "").unwrap()
}

fn quiet() -> Player {
    let mut game = game();
    game.key("Escape").unwrap();
    game
}

#[test]
fn a_shot_is_lined_up_past_and_back_and_ends_as_planned() {
    let script = r##"
        fn start(puzzle) {
            let aim = []; let power = [];
            for i in 0..=100 { aim.push(lined_up(0.0, 1.0, 0.2, i / 100.0)); power.push(built_up(0.25, 0.7, i / 100.0)); }
            #{ aim: aim, power: power }
        }
        fn draw() {}
        fn finished() { false }
    "##;
    let state = game_of(script).state();
    let all = |key: &str| -> Vec<f64> { state[key].as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect() };
    for (values, from, to) in [(all("aim"), 0.0, 1.0), (all("power"), 0.25, 0.7)] {
        assert_eq!((values[0], values[100]), (from, to));
        assert!(values.iter().any(|v| *v > to + 0.05), "it never went past");
        assert!(values.windows(2).all(|pair| (pair[1] - pair[0]).abs() < 0.08), "it jumps: {values:?}");
    }
    assert!(all("aim")[70..90].iter().any(|v| *v < 0.95), "it never came back short");
}

#[test]
fn only_a_demo_slips_and_never_twice_running() {
    let script = r##"
        fn start(puzzle) { #{ slips: [], long: [], off: [] } }
        fn draw() {}
        fn finished() { false }
        fn on_frame(seconds) {
            if this.slips.len() < 300 { this.slips.push(this.demo_slips(0.5)); this.long.push(this.demo_ponder(1.0)); this.off.push(this.demo_off(0.2)); }
            true
        }
    "##;
    let run = |demo: bool| {
        let mut game = game_of(script);
        game.set_demo(demo);
        for _ in 0..300 { game.frame(0.05).unwrap(); }
        game.state()
    };
    let own = run(false);
    assert!(own["slips"].as_array().unwrap().iter().all(|v| v == false), "a player's own game slipped");
    assert!(own["long"].as_array().unwrap().iter().all(|v| v == 1.0) && own["off"].as_array().unwrap().iter().all(|v| v == 0.0));
    let shown = run(true);
    let slips: Vec<bool> = shown["slips"].as_array().unwrap().iter().map(|v| v == true).collect();
    let many = slips.iter().filter(|slip| **slip).count();
    assert!((50..130).contains(&many), "{many} slips in 300");
    assert!(slips.windows(3).all(|three| three.iter().filter(|slip| **slip).count() <= 1), "slips came close together");
    assert!(shown["long"].as_array().unwrap().iter().all(|v| (0.9..3.5).contains(&v.as_f64().unwrap())));
    assert!(shown["off"].as_array().unwrap().iter().all(|v| v.as_f64().unwrap().abs() <= 0.2));
    assert_eq!(shown, run(true), "the same seed gives another demo");
}

#[test]
fn a_story_goes_on_line_by_line_and_is_told_once() {
    let mut game = game();
    game.items(true).unwrap();
    // (A press in a line's first moment is most likely meant for the game)
    game.key("Enter").unwrap();
    assert_eq!(game.state()["said"], 0);
    for _ in 0..12 { game.frame(0.1).unwrap(); }
    game.key("Enter").unwrap();
    assert_eq!(game.state()["said"], 1);
    for _ in 0..12 { game.frame(0.1).unwrap(); }
    game.act(&json!(["spot", "next"])).unwrap();
    assert_eq!(game.state()["talk"], json!([]));
    game.key("again").unwrap();
    assert_eq!(game.state()["talk"], json!([]), "it was told again");
}

/// A game that comes to rest while somebody talks still lets a tap go on, though no more frames are asked for then.
#[test]
fn a_story_goes_on_in_a_game_at_rest() {
    let script = SCRIPT.replace("if this.talk_frame(seconds) { return true; }", "if this.talk_frame(seconds) { return false; }");
    assert_ne!(script, SCRIPT);
    let mut game = game_of(&script);
    while game.is_moving() { game.frame(0.05).unwrap(); }
    let said = game.state()["said"].as_i64().unwrap();
    press_spot(&mut game, "next");
    assert_eq!(game.state()["said"], said + 1);
}

#[test]
fn a_story_can_be_skipped() {
    let mut game = game();
    game.act(&json!(["spot", "skip"])).unwrap();
    assert_eq!(game.state()["talk"], json!([]));
}

#[test]
fn a_finger_or_the_arrows_steer_never_faster_than_one() {
    let mut game = quiet();
    game.key("ArrowRight").unwrap();
    game.key("ArrowDown").unwrap();
    game.frame(0.05).unwrap();
    let way = game.state()["way"].clone();
    let (x, y) = (way[0].as_f64().unwrap(), way[1].as_f64().unwrap());
    assert!((x - y).abs() < 1e-6 && (x.hypot(y) - 1.0).abs() < 1e-6, "{way}");
    game.items(true).unwrap();
}

#[test]
fn a_game_saved_with_a_thumb_on_the_stick_opens_without_one() {
    use fabric_engine_web::PointerPhase::{Down, Move};
    let mut player = quiet();
    player.pointer(Down, 0.5, 1.0).unwrap();
    player.pointer(Move, 0.6, 1.0).unwrap();
    player.frame(0.03).unwrap();
    assert!(player.state()["way"][0].as_f64().unwrap() > 0.5);
    let mut again = game();
    assert!(again.restore(&player.save()).unwrap());
    again.frame(0.03).unwrap();
    assert_eq!(again.state()["way"], json!([0.0, 0.0]));
    assert!(again.state()["stick"].is_null());
}

#[test]
fn shops_cards_and_maps_have_a_spot_for_everything_drawn() {
    let mut game = quiet();
    let names = |game: &Player| game.spots().iter().map(|s| s.id.clone()).collect::<Vec<_>>();
    game.items(true).unwrap();
    assert_eq!(names(&game), ["drill", "lamp"]);
    game.act(&json!(["spot", "drill"])).unwrap();
    assert_eq!(game.state()["level"], 3);
    game.key("o").unwrap();
    game.items(true).unwrap();
    assert_eq!(names(&game), ["on", "again", "map"]);
    let spots = game.spots();
    for (i, a) in spots.iter().enumerate() {
        for b in &spots[i + 1..] {
            assert!(a.x + a.w <= b.x + 1e-4 || b.x + b.w <= a.x + 1e-4, "{} covers {}", a.id, b.id);
        }
    }
    game.key("m").unwrap();
    game.items(true).unwrap();
    assert_eq!(names(&game), ["stop1", "stop2", "stop3", "close"], "only what's been reached");
    game.act(&json!(["spot", "stop2"])).unwrap();
    assert_eq!(game.state()["out"], 2);
}

#[test]
fn time_away_is_capped_and_a_clock_set_back_costs_nothing() {
    let mut game = quiet();
    let mut gone = |at: i64| -> Value { game.set_clock(at); game.key("gone").unwrap(); game.state()["out"].clone() };
    assert_eq!(gone(1000).as_f64(), Some(0.0), "the first time");
    assert_eq!(gone(1030).as_f64(), Some(30.0));
    assert_eq!(gone(90_000).as_f64(), Some(100.0));
    assert_eq!(gone(50).as_f64(), Some(0.0), "set back");
    assert_eq!(gone(60).as_f64(), Some(10.0), "and on from there");
}

#[test]
fn words_are_found_in_a_list_though_a_function_has_the_same_name() {
    let mut game = quiet();
    game.key("where").unwrap();
    assert_eq!(game.state()["out"], json!([2, -1]));
}

#[test]
fn large_numbers_are_short() {
    let mut game = quiet();
    game.key("short").unwrap();
    assert_eq!(game.state()["out"], json!(["999", "9999", "12.5K", "3.4M", "250K", "1M"]));
}

const MORE: &str = r##"
fn start(puzzle) { #{ out: (), phase: "map" } }
fn map() { #{ each: "Stage", first: 11, places: map_places(3, 0.2, 0.3, 0.6, 0.8), names: ["A", "B", "C"], stars: [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 2], reached: 15, now: 12, far: "On", far_says: "Stage 15", back_says: "Back to stage 12" } }
fn draw() { draw_map_path(this.map()); draw_map_stars(this.map(), 0.3, 0.1); hint("Slide to walk", 0.5); star_badge(2, 0.7, 0.03, 0.26); coin_badge("12", 0.03, 0.03, 0.3); bar(0.5, 0.1, 0.9, 0.5, 0.03, paint("bad")); }
fn finished() { false }
fn spots() { map_spots(this.map()) + [again_button("Start again")] + card_spots([["on", "Next", "Next level"]]) }
fn on_spot(id) { this.out = map_choice(this.map(), id); true }
fn on_key(key) {
    this.out = switch key {
        "time" => [minutes(65), minutes(5.9), minutes(600), minutes(-3)],
        "paint" => [paint("shade"), paint("good"), paint("bad")],
        "luck" => { let ok = true; for n in -50..50 { let l = luck(n); ok = ok && l >= 0.0 && l < 1.0 && l == luck(n); } ok && [4, 5, 6].contains(pick([4, 5, 6])) },
        _ => ()
    };
    true
}
"##;

fn more() -> Player {
    Player::new(&json!({ "name": "Test", "background": "#ffffff", "height": 1.5, "colors": { "good": "#123456" } }).to_string(), MORE, 0, 3, "").unwrap()
}

#[test]
fn a_maps_later_page_has_its_own_numbers_and_stars() {
    let mut game = more();
    game.items(true).unwrap();
    let said = |id: &str| game.spots().iter().find(|s| s.id == id).map(|s| s.label.clone());
    assert_eq!(said("stop11").as_deref(), Some("Stage 11, A, 2 of 3 stars"));
    assert_eq!(said("stop12").as_deref(), Some("Stage 12, B"));
    assert_eq!(said("stop1"), None);
    assert_eq!(said("close").as_deref(), Some("Back to stage 12"));
    assert_eq!(said("far").as_deref(), Some("Stage 15"));
    assert_eq!(said("on").as_deref(), Some("Next level"), "what a screen reader says of a short button");
    for (id, level) in [("stop13", 13), ("far", 15), ("close", 0)] {
        game.act(&json!(["spot", id])).unwrap();
        assert_eq!(game.state()["out"], level, "{id}");
    }
}

#[test]
fn a_games_own_colors_come_before_the_usual_ones() {
    let mut game = more();
    game.key("paint").unwrap();
    assert_eq!(game.state()["out"], json!(["#1d1538c8", "good", "#d23c4e"]));
}

#[test]
fn time_is_told_in_minutes_and_luck_stays_the_same() {
    let mut game = more();
    game.key("time").unwrap();
    assert_eq!(game.state()["out"], json!(["1:05", "0:05", "10:00", "0:00"]));
    game.key("luck").unwrap();
    assert_eq!(game.state()["out"], true);
}

const QUIZ: &str = r##"
fn start(puzzle) { quiz_start() }
fn ask(hard, at) { let n = random(12); #{ options: [n, n + 1, n + 2], answer: 1, why: "It's one more.", key: "" + n } }
fn quiz_boxes() { [[0.1, 0.5, 0.2, 0.2], [0.4, 0.5, 0.2, 0.2], [0.7, 0.5, 0.2, 0.2]] }
fn quiz_name(option, i) { "" + option }
fn quiz_says(q) { "One more than " + q.options[0] + "." }
fn host(x, y, size, mood) { goo(#{ x: x, y: y, size: size, color: "#3366cc", mood: if mood == "" { "happy" } else { mood } }); }
fn draw() { if this.quiz_top() { return; } this.quiz_cards(); this.quiz_host("Which is one more?"); this.quiz_outs(); }
fn finished() { this.quiz_end() }
fn status() { this.quiz_status() }
fn spots() { this.quiz_spots() }
fn on_spot(id) { this.quiz_spot(id) }
fn on_key(key) { this.quiz_key(key) }
fn on_frame(seconds) { this.quiz_frame(seconds) }
"##;

fn quiz(seed: u64) -> Player {
    let data = json!({ "name": "Test", "background": "#ffffff", "height": 1.5, "levels": [{ "name": "One", "hard": 1 }] });
    Player::new(&data.to_string(), QUIZ, 0, seed, "").unwrap()
}

fn spot_ids(game: &mut Player) -> Vec<String> {
    game.items(true).unwrap();
    game.spots().iter().map(|s| s.id.clone()).collect()
}

/// A right answer goes on by itself, a wrong one gives a second look and then waits, no question comes twice, and the tenth
/// ends it.
#[test]
fn a_quiz_asks_ten_different_questions() {
    let mut game = quiz(3);
    for at in 0..10 {
        assert_eq!((game.state()["at"].as_i64(), spot_ids(&mut game).len()), (Some(at), 4));
        // The third is right on the second look, and the eighth isn't at all.
        if at % 5 == 2 {
            game.key("1").unwrap();
            assert_eq!(spot_ids(&mut game), ["1", "2"]);
            game.key("1").unwrap();
            assert_eq!(game.state()["picked"], -1, "what's out can't be chosen");
        }
        let wrong = at == 7;
        game.key(if wrong { "3" } else { "2" }).unwrap();
        assert_eq!(spot_ids(&mut game), if wrong { vec!["next"] } else { vec![] });
        for _ in 0..40 { game.frame(0.05).unwrap(); }
        assert_eq!(game.state()["at"].as_i64(), Some(if wrong { at } else { at + 1 }));
        if wrong { game.key("n").unwrap(); }
    }
    let seen = game.state()["seen"].as_array().unwrap().iter().map(Value::to_string).collect::<std::collections::BTreeSet<_>>();
    assert_eq!((seen.len(), game.state()["right"].as_i64(), game.state()["second"].as_i64()), (10, Some(8), Some(1)));
    let status = game.status().unwrap();
    assert!(status.finished && status.won, "{status:?}");
}

/// Ruling one out takes a wrong answer away, three times in a round, and never the last wrong one.
#[test]
fn a_quiz_rules_out_only_wrong_answers() {
    for seed in 1..9 {
        let mut game = quiz(seed);
        for left in [2, 1, 0] {
            game.key("h").unwrap();
            assert_eq!(game.state()["clues"], left);
            let ids = spot_ids(&mut game);
            assert!(ids.len() == 2 && ids.contains(&"1".to_string()), "{ids:?}");
            game.key("h").unwrap();
            assert_eq!(game.state()["clues"], left);
            game.key("2").unwrap();
            for _ in 0..40 { game.frame(0.05).unwrap(); }
        }
        assert!(!spot_ids(&mut game).contains(&"rule".to_string()));
        assert_eq!(game.state()["right"], 3);
    }
}

/// A round saved before there were second looks can be played on.
#[test]
fn a_quiz_from_before_second_looks_goes_on() {
    let mut game = quiz(3);
    let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
    for name in ["outs", "gone", "second", "run", "clues", "says", "since"] {
        assert!(saved["state"].as_object_mut().unwrap().remove(name).is_some(), "{name}");
    }
    assert!(game.restore(&saved.to_string()).unwrap());
    for key in ["1", "2"] { spot_ids(&mut game); game.key(key).unwrap(); }
    for _ in 0..40 { game.frame(0.05).unwrap(); }
    assert_eq!((&game.state()["at"], &game.state()["second"]), (&json!(1), &json!(1)));
}

/// Saves from before the story kept how long a line had been there still go on.
#[test]
fn a_story_saved_without_its_time_goes_on() {
    let script = SCRIPT.replace("g.tell(\"one\"); g }", "g.talk = content(\"tale\").one; g.said = 0; g }");
    let data = json!({ "name": "Test", "background": "#ffffff", "height": 1.5, "content": { "tale": { "one": [["you", "Hello."], ["you", "Bye."]] }, "people": { "you": { "who": "You", "color": "#3366cc" } } } });
    let mut game = Player::new(&data.to_string(), &script, 0, 3, "").unwrap();
    for _ in 0..10 { game.frame(0.05).unwrap(); }
    game.key("Enter").unwrap();
    assert_eq!(game.state()["said"], 1);
}

/// A map's squares come as strips across, and strips down where they're longer than a square, that cover each one.
#[test]
fn stretches_cover_the_squares_asked_for_and_no_others() {
    let script = r##"
fn start(puzzle) { let rows = [[1, 1, 0], [1, 0, 2], [1, 3, 2]]; #{ ones: stretches(rows, 1, 1), more: stretches(rows, 2, 9), text: as_text(fill([[".", "."], [".", "."]], 1, 0, 1, 2, "#")) } }
fn draw() { draw_stretches(this.ones, 0.1, 0.2, 0.1, 0.5, 0.25, "#ff0000"); }
fn finished() { false }
"##;
    let mut game = Player::new(&json!({ "name": "Test", "background": "#ffffff", "height": 1.5 }).to_string(), script, 0, 3, "").unwrap();
    assert_eq!(game.state()["ones"], json!([[0, 0, 2, 1], [0, 1, 1, 1], [0, 2, 1, 1], [0, 0, 1, 3]]));
    assert_eq!(game.state()["more"], json!([[2, 1, 1, 1], [1, 2, 2, 1], [2, 1, 1, 2]]));
    assert_eq!(game.state()["text"], json!([".#", ".#"]));
    assert_eq!(game.items(true).unwrap().len(), 4);
}

/// Coins are paid, earned while nobody plays for a day at most, and collected once.
#[test]
fn coins_can_be_spent_and_earned_while_away() {
    const SCRIPT: &str = r##"
fn start(puzzle) { #{ coins: 30, note: "", note_time: 0.0, avg: 240.0, last_seen: (), away: (), open: "shop" } }
fn came_back() { this.open = ""; }
fn draw() { this.draw_note(0.2); coins_text(this.coins, 0.1, 0.1, 0.05, paint("ink")); if this.away != () { this.draw_welcome("#33aa66"); } }
fn finished() { false }
fn spots() { if this.away != () { card_spots([["take", "Collect"]]) } else { [#{ id: "buy", x: 0.1, y: 0.1, w: 0.3, h: 0.2, label: "Buy" }] } }
fn on_spot(id) { if id == "take" { this.take_away(); } else { this.spend(20); } "keep" }
fn on_frame(seconds) { this.note_frame(seconds); this.welcome_back(); true }
"##;
    let data = json!({ "name": "Test", "background": "#ffffff", "height": 1.5, "settings": { "away_hours_a_day": 0.5 }, "sounds": { "no": {}, "coins": {} } });
    let mut game = Player::new(&data.to_string(), SCRIPT, 0, 3, "").unwrap();
    let press = |game: &mut Player, id: &str| {
        let (x, y) = game.spots().iter().find(|s| s.id == id).unwrap().middle();
        game.pointer(fabric_engine_web::PointerPhase::Down, x, y).unwrap();
        game.pointer(fabric_engine_web::PointerPhase::Up, x, y).unwrap();
        game.items(true).unwrap();
    };
    press(&mut game, "buy");
    press(&mut game, "buy");
    assert_eq!((&game.state()["coins"], &game.state()["note"]), (&json!(10), &json!("You need 10 more coins")));
    game.set_clock(1_000_000);
    game.frame(0.05).unwrap();
    game.set_clock(1_000_000 + 100 * 3600);
    game.frame(0.05).unwrap();
    assert_eq!((&game.state()["away"]["coins"], &game.state()["open"]), (&json!(24 * 120), &json!("")));
    press(&mut game, "take");
    game.frame(0.05).unwrap();
    assert_eq!((&game.state()["coins"], &game.state()["away"]), (&json!(10 + 24 * 120), &Value::Null));
}

/// A model with a version is made again when that changes, and can be made of others.
#[test]
fn a_model_is_made_again_for_a_new_version() {
    const SCRIPT: &str = r##"
fn start(puzzle) { #{ many: 1 } }
fn draw() {
    camera(0, 5, 5, 0, 0, 0, 45);
    if model("brick") { solid_block(#{ w: 1 }); solid_ball(#{ y: 1 }); end_model(); }
    if model("wall", this.many) { for i in 0..this.many { solid_model("brick", #{ x: i }); } end_model(); }
    solid_model("wall", #{});
}
fn finished() { false }
fn on_key(key) { this.many += 1; true }
"##;
    let mut game = Player::new(&json!({ "name": "Test", "background": "#ffffff" }).to_string(), SCRIPT, 0, 3, "").unwrap();
    let solids = |game: &mut Player| { game.items(true).unwrap(); game.scene().map_or(0, |s| s.solids.len()) };
    assert_eq!(solids(&mut game), 2);
    game.key("a").unwrap();
    assert_eq!((solids(&mut game), solids(&mut game)), (4, 4));
}

const DAYS: &str = r##"
fn start(puzzle) { #{ diary: new_diary(), out: "" } }
fn draw() { this.draw_streak(0.2, "#cc3344"); draw_today(#{ x: 0.1, y: 0.7, w: 0.8, h: 0.15 }, "Today", true); }
fn on_key(key) {
    if key == "p" { this.out = this.keep_day(today(), 1); } else if key == "g" { this.out = this.keep_day(today(), 2); } else { this.out = #{ streak: this.streak_now(), words: this.streak_words(), date: date_of(today()) }; }
    "keep"
}
fn finished() { false }
fn share() { "Streak " + this.streak_now() }
"##;

fn days() -> Player {
    let data = json!({ "name": "Days", "height": 1.0, "background": "#ffffff" }).to_string();
    Player::new(&data, DAYS, 0, 1, "").unwrap()
}

#[test]
fn a_streak_forgives_one_missed_day_and_no_more() {
    let mut player = days();
    let mut play = |day: i64, key: &str| {
        player.set_today(day);
        player.key(key).unwrap();
        player.items(false).unwrap();
        player.key("s").unwrap();
        player.state()["out"]["streak"].as_i64().unwrap()
    };
    assert_eq!(play(100, "s"), 0);
    assert_eq!(play(100, "p"), 1);
    assert_eq!(play(100, "g"), 1, "a day counts once");
    assert_eq!(play(101, "g"), 2);
    assert_eq!(play(103, "p"), 3, "one missed day is forgiven");
    assert_eq!(play(105, "s"), 3, "and still is until the next one is over");
    assert_eq!(play(106, "s"), 0);
    assert_eq!(play(106, "p"), 1);
    assert_eq!(play(104, "p"), 1, "a clock that was set back changes nothing");
    assert_eq!(play(107, "p"), 2);
    let state = player.state();
    assert_eq!(state["diary"]["best"], 3);
    assert_eq!(player.status().unwrap().share, "Streak 2");
}

#[test]
fn days_have_their_dates() {
    let mut player = days();
    for (day, name, weekday, year) in [(1, "January 2", "Friday", 1970), (20_811, "December 24", "Thursday", 2026), (11_016, "February 29", "Tuesday", 2000), (20_818, "December 31", "Thursday", 2026), (20_819, "January 1", "Friday", 2027)] {
        player.set_today(day);
        player.key("s").unwrap();
        let date = player.state()["out"]["date"].clone();
        assert_eq!((date["name"].as_str(), date["weekday"].as_str(), date["year"].as_i64()), (Some(name), Some(weekday), Some(year)), "day {day}");
    }
}

/// Two pages of three levels, then more without end, and one a day.
const TREK: &str = r##"
fn journey() { #{ pages: ["Here", "There"], each: 3, names: ["A", "B", "C", "D", "E", "F"], wild: "Encore" } }
fn begin(n) { this.playing = n; this.over = false; }
fn start(puzzle) { let g = #{ trek: new_trek(), diary: new_diary(), playing: 0, over: false }; g.trek_play(1); g }
fn draw() { if this.on_map() { this.draw_trek(); return; } text(this.trek_name(), 0.5, 0.1, 0.05, "#000000"); if this.over { this.draw_trek_end(#{ title: "Done", good: true, stars: 2, goo: "#33aa66", says: "Good." }); } }
fn finished() { false }
fn spots() { if this.on_map() { return this.trek_spots(); } if this.over { return this.trek_end_spots(); } [#{ id: "win", x: 0.2, y: 0.5, w: 0.5, h: 0.2, label: "Win" }, #{ id: "map", x: 0.0, y: 0.0, w: 0.1, h: 0.1, label: "Map" }] }
fn on_spot(id) { if id == "win" && !this.over { this.over = true; this.trek_won(2); return "keep"; } this.trek_spot(id) }
fn on_key(key) { this.trek_key(key) }
"##;

fn press_spot(game: &mut Player, id: &str) {
    let (x, y) = game.spots().iter().find(|s| s.id == id).unwrap_or_else(|| panic!("no spot named {id}")).middle();
    game.pointer(fabric_engine_web::PointerPhase::Down, x, y).unwrap();
    game.pointer(fabric_engine_web::PointerPhase::Up, x, y).unwrap();
}

#[test]
fn a_way_through_levels_goes_on_without_end_and_keeps_the_best() {
    let mut game = Player::new(r##"{ "name": "Trek", "background": "#ffffff", "height": 1.5 }"##, TREK, 0, 5, "").unwrap();
    game.set_today(20_000);
    let press = |game: &mut Player, id: &str| { game.items(true).unwrap(); press_spot(game, id); };
    for n in 1..=8 {
        assert_eq!(game.state()["playing"], n);
        press(&mut game, "win");
        assert_eq!(game.state()["trek"]["stars"].as_array().unwrap().len(), n);
        press(&mut game, "on");
    }
    press(&mut game, "map");
    assert_eq!(game.state()["trek"]["page"], 1);
    press(&mut game, "before");
    press(&mut game, "stop2");
    assert_eq!((game.state()["playing"].clone(), game.state()["trek"]["reached"].clone()), (json!(2), json!(9)));
    press(&mut game, "map");
    press(&mut game, "play");
    assert_eq!(game.state()["playing"], 9);
    // Today's counts for the streak and for nothing else
    press(&mut game, "map");
    press(&mut game, "today");
    press(&mut game, "win");
    assert_eq!(game.state()["diary"]["days"], json!([[20_000, 2]]));
    assert_eq!(game.state()["trek"]["reached"], 9);
    for spot in game.spots() { assert!(spot.x >= 0.0 && spot.x + spot.w <= 1.0 && spot.y >= 0.0 && spot.y + spot.h <= 1.5, "{} is out of view", spot.id); }
    press(&mut game, "again");
    assert_eq!(game.state()["playing"], 0);
}

#[test]
fn keys_do_what_the_map_and_the_end_card_show() {
    let mut game = Player::new(r##"{ "name": "Trek", "background": "#ffffff", "height": 1.5, "content": { "levels": [{ "name": "First" }, { "name": "Second" }, { "name": "Third" }, { "name": "Fourth" }, { "name": "Fifth" }, { "name": "Sixth" }] } }"##,
        &TREK.replace(r#"["A", "B", "C", "D", "E", "F"]"#, r#""levels""#).replace("text(this.trek_name()", r#"text(this.trek_title("Long Way")"#).replace("this.over = true;", r#"this.over = true; this.trek.screen = "end";"#), 0, 5, "").unwrap();
    game.set_today(20_000);
    let press = |game: &mut Player, id: &str| { game.items(true).unwrap(); press_spot(game, id); };
    let key = |game: &mut Player, key: &str| { game.items(true).unwrap(); game.key(key).unwrap(); };
    assert!(format!("{:?}", game.items(true).unwrap()).contains("1. Long Way"));
    // While a level is played they are the game's own
    for k in ["t", "r", "m"] { key(&mut game, k); }
    assert_eq!((&game.state()["playing"], &game.state()["trek"]["screen"]), (&json!(1), &json!("play")));
    press(&mut game, "win");
    key(&mut game, " ");
    assert_eq!(game.state()["playing"], 2);
    press(&mut game, "win");
    key(&mut game, "r");
    assert_eq!(game.state()["playing"], 2);
    press(&mut game, "win");
    key(&mut game, "m");
    assert_eq!(game.state()["trek"]["screen"], "map");
    // A page's levels are named by the content's list of them
    assert!(game.spots().iter().any(|s| s.label.starts_with("2, Second")));
    // The arrows turn the pages and stop at both ends
    for (k, page) in [("ArrowLeft", 0), ("ArrowRight", 1), ("ArrowRight", 1), ("ArrowLeft", 0)] { key(&mut game, k); assert_eq!(game.state()["trek"]["page"], page, "after {k}"); }
    // Enter on the end card of today's opens the map, as its main button does
    key(&mut game, "t");
    assert_eq!(game.state()["playing"], 0);
    assert!(format!("{:?}", game.items(true).unwrap()).contains("Today"));
    press(&mut game, "win");
    key(&mut game, "Enter");
    assert_eq!((&game.state()["playing"], &game.state()["trek"]["screen"]), (&json!(0), &json!("map")));
    key(&mut game, "Enter");
    assert_eq!((&game.state()["playing"], &game.state()["trek"]["screen"]), (&json!(3), &json!("play")));
}

#[test]
fn somebody_talking_wears_their_clothes() {
    let drawn = |person: Value| {
        let script = r##"fn start(puzzle) { let g = #{ talk: [], said: 0, told: [] }; g.tell("one"); g } fn draw() { this.draw_talk(); } fn finished() { false }"##;
        let data = json!({ "name": "Test", "background": "#ffffff", "height": 1.5, "content": { "tale": { "one": [["ann", "Hello."]] }, "people": { "ann": person } } });
        Player::new(&data.to_string(), script, 0, 1, "").unwrap().items(true).unwrap().len()
    };
    let bare = drawn(json!({ "who": "Ann", "color": "#44aa66" }));
    assert_eq!(drawn(json!({ "who": "Ann", "color": "#44aa66", "wears": [] })), bare);
    assert!(drawn(json!({ "who": "Ann", "color": "#44aa66", "wears": ["top_hat", "scarf"] })) > bare + 3);
}

#[test]
fn an_end_cards_goo_wears_what_it_is_given_and_it_can_have_no_buttons() {
    let card = |wears: &str, buttons: &str| {
        let script = format!(r##"fn start(puzzle) {{ #{{}} }} fn draw() {{ draw_card(#{{ title: "Done", good: true, stars: 2, goo: "#33aa66", wears: {wears} }}, {buttons}); }} fn finished() {{ false }}"##);
        Player::new(r##"{ "name": "Card", "background": "#ffffff", "height": 1.5 }"##, &script, 0, 5, "").unwrap().items(true).unwrap().len()
    };
    let next = r#"[["on", "Next"]]"#;
    assert!(card(r#"["crown"]"#, next) > card("[]", next));
    assert!(card("[]", "[]") > 0);
}

/// Pages of two and three levels, with everything a journey can change, and none a day.
const WAY: &str = r##"
fn journey() { #{ pages: ["Here", "There"], each: [2, 3], called: "Hole", wild: "Wild", more: "More holes", daily: false, back: "Back", low: 0.15 } }
fn trek_names(page) { if page == 0 { ["A", "B"] } else { ["C", "D", "E"] } }
fn begin(n) { this.playing = n; this.over = false; }
fn start(puzzle) { let g = #{ trek: new_trek(), playing: 0, over: false }; g.trek_play(1); g }
fn draw() { if this.on_map() { this.draw_trek(); return; } text(this.trek_name() + " " + this.trek_total(), 0.5, 0.1, 0.05, "#000000"); if this.over { this.draw_trek_end(#{ title: "Done", good: true, stars: 3, goo: "#33aa66" }); } }
fn finished() { false }
fn spots() { if this.on_map() { return this.trek_spots(); } if this.over { return this.trek_end_spots(); } [#{ id: "win", x: 0.2, y: 0.5, w: 0.5, h: 0.2, label: "Win" }, #{ id: "map", x: 0.0, y: 0.0, w: 0.1, h: 0.1, label: "Map" }] }
fn on_spot(id) { if id == "win" && !this.over { this.over = true; this.trek_won(3); return "keep"; } this.trek_spot(id) }
"##;

#[test]
fn a_way_can_have_pages_of_different_lengths_and_none_a_day() {
    let mut game = Player::new(r##"{ "name": "Way", "background": "#ffffff", "height": 1.5 }"##, WAY, 0, 5, "").unwrap();
    let press = |game: &mut Player, id: &str| { game.items(true).unwrap(); press_spot(game, id); };
    let label = |game: &Player, id: &str| game.spots().iter().find(|s| s.id == id).map(|s| s.label.clone());
    for n in 1..=5 {
        press(&mut game, "win");
        assert_eq!(label(&game, "on").unwrap(), if n == 5 { "More holes" } else { "Next" });
        // Holes 1 and 2 are the first page, and 3 to 5 the second
        press(&mut game, "map");
        assert_eq!(game.state()["trek"]["page"], i32::from(n > 2));
        assert_eq!(game.spots().iter().filter(|s| s.id.starts_with("stop")).count(), if n > 2 { 3.min(n - 1) } else { 2 });
        assert_eq!(label(&game, "today"), None);
        assert_eq!(label(&game, "play").unwrap(), if n == 5 { "Play Wild 1".into() } else { format!("Play hole {}", n + 1) });
        // Back closes the map and changes nothing else
        let before = game.state()["playing"].clone();
        press(&mut game, "shut");
        assert_eq!((game.state()["trek"]["screen"].as_str(), &game.state()["playing"]), (Some("play"), &before));
        press(&mut game, "on");
    }
    assert_eq!((&game.state()["playing"], &game.state()["trek"]["stars"]), (&json!(6), &json!([3, 3, 3, 3, 3])));
    assert!(format!("{:?}", game.items(true).unwrap()).contains("Wild 1 15"));
}

/// Every solid thing in one line: put_ has y at its middle, and stand_ stands on it.
#[test]
fn solid_things_in_one_line_are_where_they_say() {
    let solids = |line: &str| {
        let script = format!(r##"fn start(puzzle) {{ #{{}} }} fn finished() {{ false }} fn draw() {{ camera_flat(0, 4, 8, 0, 0, 0, 10); {line} }}"##);
        let mut game = Player::new(r##"{ "name": "Shapes", "background": "#ffffff" }"##, &script, 0, 5, "").unwrap_or_else(|error| panic!("{line}: {error}"));
        game.items(true).unwrap_or_else(|error| panic!("{line}: {error}"));
        game.scene().map_or_else(Vec::new, |scene| scene.solids.clone())
    };
    for (line, y, size) in [
        (r##"put_box(1, 2, 3, 0.4, 0.6, 0.8, "#ff0000");"##, 2.0, [0.4, 0.6, 0.8]), (r##"put_box(1, 2, 3, 0.4, 0.6, 0.8, "#ff0000", 0.1);"##, 2.0, [0.4, 0.6, 0.8]),
        (r##"put_wood(1, 2, 3, 0.4, 0.6, 0.8, "#ff0000");"##, 2.0, [0.4, 0.6, 0.8]), (r##"put_rock(1, 2, 3, 0.4, 0.6, 0.8, "#ff0000", 0);"##, 2.0, [0.4, 0.6, 0.8]),
        (r##"put_can(1, 2, 3, 0.4, 0.6, "#ff0000");"##, 2.0, [0.4, 0.6, 0.4]), (r##"put_can(1, 2, 3, 0.4, 0.6, "#ff0000", 0.5);"##, 2.0, [0.4, 0.6, 0.4]),
        (r##"put_ball(1, 2, 3, 0.4, "#ff0000");"##, 2.0, [0.4, 0.4, 0.4]), (r##"put_egg(1, 2, 3, 0.4, 0.6, "#ff0000");"##, 2.0, [0.4, 0.6, 0.4]),
        (r##"put_egg(1, 2, 3, 0.4, 0.6, 0.8, "#ff0000");"##, 2.0, [0.4, 0.6, 0.8]), (r##"put_lamp(1, 2, 3, 0.4, "#ff0000");"##, 2.0, [0.4, 0.4, 0.4]),
        (r##"put_bush(1, 2, 3, 0.4, 0.6, "#ff0000");"##, 2.0, [0.4, 0.6, 0.4]), (r##"put_rod(1, 2, 3, 0.4, 0.6, "#ff0000", 0, 0);"##, 2.0, [0.4, 0.6, 0.4]),
        (r##"stand_box(1, 2, 3, 0.4, 0.6, 0.8, "#ff0000");"##, 2.3, [0.4, 0.6, 0.8]), (r##"stand_box(1, 2, 3, 0.4, 0.6, 0.8, "#ff0000", "wood");"##, 2.3, [0.4, 0.6, 0.8]),
        (r##"stand_box(1, 2, 3, 0.4, 0.6, 0.8, "#ff0000", "wood", 0, 0, 0);"##, 2.3, [0.4, 0.6, 0.8]), (r##"stand_egg(1, 2, 3, 0.4, 0.6, 0.8, "#ff0000");"##, 2.3, [0.4, 0.6, 0.8]),
        (r##"stand_egg(1, 2, 3, 0.4, 0.6, 0.8, "#ff0000", "rock");"##, 2.3, [0.4, 0.6, 0.8]), (r##"stand_can(1, 2, 3, 0.4, 0.6, 1, "#ff0000");"##, 2.3, [0.4, 0.6, 0.4]),
        (r##"stand_can(1, 2, 3, 0.4, 0.6, 1, "#ff0000", "stone");"##, 2.3, [0.4, 0.6, 0.4]),
    ] {
        let all = solids(line);
        assert_eq!(all.len(), 1, "{line}");
        for i in 0..3 {
            assert!((all[0].at[i] - [1.0, y, 3.0][i]).abs() < 1e-4, "{line}: at {:?}", all[0].at);
            assert!((all[0].size[i] - size[i]).abs() < 1e-4, "{line}: {:?} large", all[0].size);
        }
    }
    // What grows stands on the ground, twice as large at twice the size
    for line in [r##"grow_toadstool(0, 0, 0, SIZE, "#ff0000");"##, r##"grow_cactus(0, 0, 0, SIZE, 2 * SIZE, "#00ff00", 3);"##, r##"grow_palm(0, 0, 0, SIZE, 3 * SIZE, 0.4 * SIZE);"##, r##"grow_crystals(0, 0, 0, SIZE, "#a8dcff", "jelly");"##, r##"grow_glowcap(0, 0, 0, SIZE, 2 * SIZE, 0.2 * SIZE, "#6a4f8f", "#5fd8ff", "jelly");"##] {
        let (one, two) = (solids(&line.replace("SIZE", "1.0")), solids(&line.replace("SIZE", "2.0")));
        assert!(one.len() > 2 && one.len() == two.len(), "{line}");
        for (a, b) in one.iter().zip(&two) {
            assert!(a.at[1] + a.size[1] / 2.0 > 0.0, "{line}: something is under the ground");
            for i in 0..3 { assert!((a.at[i] * 2.0 - b.at[i]).abs() < 0.03 && (a.size[i] * 2.0 - b.size[i]).abs() < 0.03, "{line}: {:?} and {:?}", a.at, b.at); }
        }
    }
}

#[test]
fn what_to_do_next_fits_its_card_and_shows_how_much_is_done() {
    let script = r##"
fn start(puzzle) { #{ now: 0, n: 5, words: hour_words(6.5) + " " + hour_words(13.99) + " " + hour_words(0) } }
fn draw() { draw_goal_card(#{ says: "Bring twelve berries to the goos on the other side of the river", n: this.n }, this.now, 1, 0.2, "star"); draw_rank(2, 5, 0.2, 0.5, 0.05); }
fn finished() { false }
"##;
    let mut game = Player::new(r##"{ "name": "Goals", "background": "#ffffff" }"##, script, 0, 5, "").unwrap();
    assert_eq!(game.state()["words"], "06:30 13:50 00:00");
    for (now, n, count) in [(-3, 5, "0/5"), (0, 5, "0/5"), (3, 5, "3/5"), (9, 5, "5/5"), (1200, 1500, "1200/1500")] {
        game.act(&json!(["set", { "now": now, "n": n }])).unwrap();
        let drawn = format!("{:?}", game.items(true).unwrap());
        assert!(drawn.contains(&format!("\"{count}\"")), "{now} of {n}: {drawn}");
    }
    // One thing to do has no count, and words alone have no bar either
    let mut shapes = [0; 2];
    for n in 0..2 {
        game.act(&json!(["set", { "now": 0, "n": n }])).unwrap();
        let drawn = format!("{:?}", game.items(true).unwrap());
        assert!(!drawn.contains("0/"), "{drawn}");
        shapes[n] = drawn.matches("Shape(").count();
    }
    assert_eq!(shapes[1], shapes[0] + 1);
}

#[test]
fn big_boxes_cover_every_square_of_their_letters_once() {
    let rows = ["##.#", "##..", "o###", "#.##"];
    let script = format!("fn start(puzzle) {{ let rows = {rows:?}; let lists = []; for r in rows {{ let row = []; for c in r {{ row.push(c); }} lists.push(row); }} #{{ all: big_boxes(rows, \"#o\"), lists: big_boxes(lists, \"#o\"), none: big_boxes(rows, \"x\") }} }} fn draw() {{ }} fn finished() {{ false }}");
    let game = Player::new(r##"{ "name": "Boxes", "background": "#ffffff" }"##, &script, 0, 5, "").unwrap();
    let state = game.state();
    assert_eq!((&state["all"], &state["none"]), (&state["lists"], &json!([])));
    let mut covered = [[0; 4]; 4];
    for b in state["all"].as_array().unwrap() {
        let b: Vec<usize> = b.as_array().unwrap().iter().map(|n| usize::try_from(n.as_u64().unwrap()).unwrap()).collect();
        for row in covered.iter_mut().skip(b[1]).take(b[3]) { for square in row.iter_mut().skip(b[0]).take(b[2]) { *square += 1; } }
    }
    for (row, line) in rows.iter().enumerate() { for (col, letter) in line.chars().enumerate() { assert_eq!(covered[row][col], i32::from(letter != '.'), "row {row}, column {col}"); } }
    assert!(state["all"].as_array().unwrap().len() <= 6, "{}", state["all"]);
}

#[test]
fn dice_fall_the_same_way_from_the_same_start_and_on_every_side() {
    let rolls = |luck: u64| {
        let script = format!("fn start(puzzle) {{ let g = #{{ luck: {luck}, all: [] }}; for i in 0..600 {{ g.all.push(g.dice(6)); }} g }} fn draw() {{ }} fn finished() {{ false }}");
        let game = Player::new(r##"{ "name": "Dice", "background": "#ffffff" }"##, &script, 0, 5, "").unwrap();
        game.state()["all"].as_array().unwrap().iter().map(|n| n.as_u64().unwrap()).collect::<Vec<_>>()
    };
    let one = rolls(20_811);
    assert_eq!(one, rolls(20_811));
    assert_ne!(one, rolls(20_812));
    for side in 0..6 { let many = one.iter().filter(|n| **n == side).count(); assert!((60..=140).contains(&many), "{side} came {many} times in 600"); }
    assert!(one.iter().all(|n| *n < 6));
}

#[test]
fn a_die_has_as_many_dots_as_its_number_in_places_of_their_own() {
    let game = Player::new(r##"{ "name": "Dots", "background": "#ffffff" }"##, "fn start(puzzle) { let all = []; for n in 0..=6 { all.push(pip_places(n)); } #{ all: all } } fn draw() { } fn finished() { false }", 0, 5, "").unwrap();
    for (n, dots) in game.state()["all"].as_array().unwrap().iter().enumerate() {
        let places: std::collections::HashSet<String> = dots.as_array().unwrap().iter().map(ToString::to_string).collect();
        assert_eq!((dots.as_array().unwrap().len(), places.len()), (n, n));
        // The same upside down
        for dot in dots.as_array().unwrap() { assert!(places.contains(&json!([-dot[0].as_i64().unwrap(), -dot[1].as_i64().unwrap()]).to_string()), "{n}: {dots}"); }
    }
}

#[test]
fn everything_a_goo_can_wear_has_a_picture_of_its_own() {
    let mut drawn = std::collections::HashSet::new();
    for (name, _) in fabric_engine_web::WEARS {
        let script = format!(r#"fn start(puzzle) {{ #{{ name: worn_name("{name}") }} }} fn draw() {{ worn_picture("{name}", 0.2, 0.2, 0.5, ""); }} fn finished() {{ false }}"#);
        let mut game = Player::new(r##"{ "name": "Wears", "background": "#ffffff" }"##, &script, 0, 5, "").unwrap_or_else(|error| panic!("{name}: {error}"));
        assert!(!game.state()["name"].as_str().unwrap().contains('_'));
        assert!(drawn.insert(format!("{:?}", game.items(false).unwrap())), "{name} looks like something else");
    }
}

#[test]
fn a_puzzles_stars_and_buttons_go_by_its_fewest_moves() {
    let script = r#"fn start(puzzle) { let all = []; for least in 1..40 { all.push([least, riddle_stars(least, least), riddle_stars(riddle_most(3, least), least), riddle_stars(riddle_most(3, least) + 1, least), riddle_stars(riddle_most(2, least) + 1, least)]); } #{ all: all, tells: riddle_tells(12, "step", 2, 9), one: riddle_tells(1, "move", 0, 1), row: riddle_row([["undo", 1, "Undo", "Take it back", true], ["hint", 2, "Hint", "Show a move"]]) } } fn draw() { draw_riddle_row(this.row, #{ hint: "good" }, "undo"); } fn finished() { false }"#;
    let mut game = Player::new(r##"{ "name": "Riddle", "background": "#ffffff", "colors": { "good": "#22aa55" } }"##, script, 0, 5, "").unwrap();
    let state = game.state();
    for row in state["all"].as_array().unwrap() {
        assert_eq!((&row[1], &row[2], &row[3], &row[4]), (&json!(3), &json!(3), &json!(2), &json!(1)), "the fewest are {}", row[0]);
    }
    assert_eq!((&state["tells"], &state["one"]), (&json!("In 12 steps and 2 hints. 3 stars take 10."), &json!("In 1 move.")));
    let row = state["row"].as_array().unwrap();
    let (x, w) = (|i: usize| row[i]["x"].as_f64().unwrap(), |i: usize| row[i]["w"].as_f64().unwrap());
    assert!(x(0) + w(0) < x(1) && x(1) + w(1) <= 1.0 && (w(1) / w(0) - 2.0).abs() < 0.01);
    assert!(!game.items(false).unwrap().is_empty());
}

const MATCH: &str = r##"
fn versus() { #{ title: "Hop", cup: "The Hop Cup", cup_says: "Two ponds", solo_says: "Any pond", two_says: "Side by side", two_tips: "One thumb each", pick: "Choose a pond" } }
fn start(puzzle) { #{ vs: new_versus(), talk: [], said: 0, told: [], begun: 0, moved: 0 } }
fn match_begins() { this.begun += 1; }
fn draw() { rect(0, 0, 1, 1, 0, "#336699"); if this.vs.screen == "play" { this.draw_vs_sides(0.03, [1, 2], 1); draw_hold(this.spots()[0]); } this.draw_vs(); }
fn finished() { false }
fn on_frame(seconds) { if this.vs_frame(seconds) { return true; } this.moved += 1; true }
fn spots() { if this.vs_away() { return this.vs_spots(); } [#{ id: "hold", x: 0.4, y: 0.5, w: 0.1, h: 0.1, label: "Stop" }] }
fn on_spot(id) { this.vs_spot(id) }
fn on_key(key) { if this.vs_key(key) { return true; } if key == "w" { this.match_over(1, 2, "2 to 1"); return true; } if key == "l" { this.match_over(2, 1, "1 to 2"); return true; } false }
"##;

#[test]
fn a_match_between_two_sides_has_a_cup_a_choice_and_a_pause() {
    let foe = |who: &str| json!({ "who": who, "says": "Easy", "color": "#44aa66", "eyes": "one", "wears": ["bow"] });
    let arena = |name: &str| json!({ "name": name, "says": "Flat", "sign": "leaf", "color": "#44aa66" });
    let data = json!({ "name": "Test", "background": "#ffffff", "height": 1.6, "colors": { "blue": "#3366cc", "red": "#cc3333", "night": "#112244" }, "content": {
        "arenas": [arena("One"), arena("Two")], "foes": [foe("Ann"), foe("Bo"), foe("Cy")], "cup": [[0, 0, "scarf"], [2, 1, "crown"]],
        "tale": { "c1": [["ann", "Hello."]], "end": [["ann", "Well done."]] }, "people": { "ann": { "who": "Ann", "color": "#44aa66" } }
    } });
    let mut game = Player::new(&data.to_string(), MATCH, 0, 3, "").unwrap();
    let press = |game: &mut Player, id: &str| { game.act(&json!(["spot", id])).unwrap(); game.items(true).unwrap(); };
    let later = |game: &mut Player| for _ in 0..30 { game.frame(0.05).unwrap(); };
    // One match against a goo of choice, in a place of choice, which keeps still while it's stopped
    for id in ["solo", "arena1", "foe2", "play"] { press(&mut game, id); }
    later(&mut game);
    assert_eq!((game.state()["vs"]["arena"].clone(), game.state()["vs"]["foe"].clone(), game.state()["moved"].clone()), (json!(1), json!(2), json!(30)));
    press(&mut game, "hold");
    later(&mut game);
    assert_eq!(game.state()["moved"], 30);
    press(&mut game, "menu");
    // The cup's first match, lost, and then won, which opens the second
    for id in ["cup", "stop1", "skip"] { press(&mut game, id); }
    game.key("l").unwrap();
    later(&mut game);
    assert_eq!(game.state()["vs"]["stars"], json!([]));
    press(&mut game, "again");
    game.key("w").unwrap();
    later(&mut game);
    assert_eq!((game.state()["vs"]["stars"].clone(), game.state()["vs"]["hat"].clone()), (json!([2]), json!("scarf")));
    press(&mut game, "next");
    game.key("w").unwrap();
    press(&mut game, "skip");
    later(&mut game);
    assert_eq!((game.state()["vs"]["stars"].clone(), game.state()["begun"].clone()), (json!([2, 2]), json!(4)));
    // Two people, and a draw
    for id in ["menu", "two", "play"] { press(&mut game, id); }
    assert!(game.spots().iter().all(|s| s.id == "hold"));
}

#[test]
fn a_pass_the_phone_card_names_who_is_next_and_has_a_button() {
    let script = r##"
fn start(puzzle) { #{ turn: 1, passing: true } }
fn look() { if this.turn == 1 { side_look(1) } else { #{ who: "Rose", color: "#cc3366", wears: ["bow"] } } }
fn spots() { if this.passing { [pass_spot(this.look())] } else { [] } }
fn on_spot(id) { if id != "ready" { return false; } if this.turn == 2 { this.passing = false; } this.turn = 2; true }
fn draw() { if this.passing { draw_pass(this.look()); } }
fn finished() { false }
"##;
    let data = json!({ "name": "Test", "background": "#ffffff", "height": 1.4, "levels": [{ "name": "Two" }] });
    let mut game = Player::new(&data.to_string(), script, 0, 3, "").unwrap();
    for who in ["Blue", "Rose"] {
        assert!(!game.items(true).unwrap().is_empty());
        assert_eq!(game.spots()[0].label, format!("{who} is ready"));
        press_spot(&mut game, "ready");
    }
    assert!(game.spots().is_empty() && game.items(true).unwrap().is_empty());
}

#[test]
fn a_paper_to_draw_on_keeps_undoes_and_goes_by_link() {
    let data = json!({ "name": "Test", "background": "#ffffff", "height": 1.5, "content": { "inks": ["#e8433f", "#ff9330", "#ffd23a", "#4fbf52", "#2f86f0", "#8a55e0", "#ff78b4", "#25c4c0", "#9a6642", "#ffffff", "#8b90a6", "#262338"] }, "settings": {}, "levels": [], "sounds": {} }).to_string();
    let script = r#"
        fn start(puzzle) { #{ art: new_sketch(), code: "", again: () } }
        fn finished() { false }
        fn draw() { drawing(this.sketch_all(), 0, 0, 1, content("inks"), "white"); this.draw_sketch_tools(1.05); this.draw_sketch_pen(0, 0, 1); }
        fn spots() { sketch_spots(1.05) }
        fn on_spot(id) { if this.sketch_spot(id) { return "keep"; } false }
        fn on_press(x, y) { if y > 1.0 { return false; } this.sketch_down([x, y]); true }
        fn on_move(x, y) { this.sketch_move([x, y]) }
        fn on_release(x, y) { this.sketch_up(); "keep" }
        fn on_frame(seconds) { this.sketch_frame(seconds) }
        fn on_key(key) { if key == "c" { this.sketch_clean(); return true; } if key == "l" { this.code = sketch_link("Q", this.art.lines); this.again = sketch_read(this.code, 1); return true; } this.sketch_key(key) }
    "#;
    let mut player = Player::new(&data, &script, 0, 1, "").unwrap();
    let count = |player: &Player| player.state()["art"]["lines"].as_array().unwrap().len();
    let spot = |player: &mut Player, id: &str| { player.items(false).unwrap(); player.act(&json!(["spot", id])).unwrap(); };
    spot(&mut player, "ink2");
    player.act(&json!(["pull", 0.2, 0.2, 0.6, 0.4])).unwrap();
    spot(&mut player, "brush_drip");
    player.act(&json!(["pull", 0.2, 0.3, 0.8, 0.3])).unwrap();
    assert!(!player.state()["art"]["drips"].as_array().unwrap().is_empty());
    player.act(&json!(["wait", 4.0])).unwrap();
    assert_eq!(player.state()["art"]["drips"], json!([]));
    assert!(count(&player) > 3);
    player.key("l").unwrap();
    assert_eq!(player.state()["again"], player.state()["art"]["lines"], "a link has all of it");
    // A line and what drips from it are one step, and a clean paper is another
    let all = player.state()["art"]["lines"].clone();
    player.key("c").unwrap();
    assert_eq!(count(&player), 0);
    player.key("u").unwrap();
    assert_eq!(player.state()["art"]["lines"], all);
    player.act(&json!(["pull", 0.2, 0.5, 0.8, 0.5])).unwrap();
    player.key("u").unwrap();
    assert_eq!(player.state()["art"]["lines"], all);
    // With keys
    for key in ["d", "Enter"] { player.key(key).unwrap(); player.key_up(key); }
    player.key("ArrowRight").unwrap();
    player.act(&json!(["wait", 0.5])).unwrap();
    player.key_up("ArrowRight");
    player.key("Enter").unwrap();
    assert!(count(&player) > all.as_array().unwrap().len());
}

#[test]
fn a_crowd_sits_on_its_stand_in_the_teams_colors_and_jumps_when_glad() {
    let script = r##"
        fn start(puzzle) { #{ glad: 0.0, away: false } }
        fn on_frame(seconds) { true }
        fn finished() { false }
        fn draw() {
            camera(0, 3, 12, 0, 1, 0, 40);
            draw_stand(#{ x: 0, y: 0, z: 0, seats: 6, rows: 2, full: 1.0, flags: false, glad: this.glad, colors: if this.away { ["#00ff00"] } else { ["#ff0000"] } });
            draw_fans([[3, 0, 0], [4, 0, 1, 90]], #{ colors: ["#0000ff"], flags: false });
        }
    "##;
    let mut game = Player::new(r##"{ "name": "Test", "description": "A test", "how": ["Watch"], "background": "#ffffff", "height": 1 }"##, script, 0, 1, "").unwrap();
    let goos = |game: &mut Player| {
        game.frame(0.02).unwrap();
        game.animate(0.02);
        game.items(false).unwrap();
        game.scene().unwrap().solids.iter().filter(|s| s.face.is_some()).map(|s| (s.at, s.color)).collect::<Vec<_>>()
    };
    let still = goos(&mut game);
    assert_eq!(still.len(), 14, "twelve seats, and two who stand about");
    let of = |all: &[([f32; 3], [f32; 4])], part: usize| all.iter().filter(|(_, c)| c[part] > 0.9 && c.iter().take(3).sum::<f32>() < 1.1).count();
    assert_eq!((of(&still, 0), of(&still, 2)), (12, 2));
    let top = |all: &[([f32; 3], [f32; 4])]| all.iter().map(|(at, _)| at[1]).fold(0.0, f32::max);
    let quiet = (0..50).map(|_| top(&goos(&mut game))).fold(0.0, f32::max);
    game.act(&json!(["set", { "glad": 1.0 }])).unwrap();
    let glad = (0..50).map(|_| top(&goos(&mut game))).fold(0.0, f32::max);
    assert!(glad > quiet + 0.15, "quiet {quiet}, glad {glad}");
    // Another team's side
    game.act(&json!(["set", { "away": true }])).unwrap();
    assert_eq!(of(&goos(&mut game), 1), 12);
}

#[test]
fn one_of_a_thing_has_no_s() {
    let script = r##"
        fn start(puzzle) { #{ n: 0 } }
        fn draw() { }
        fn finished() { false }
        fn status() { counted(this.n, "move") }
    "##;
    let mut game = Player::new(r##"{ "name": "Test", "description": "A test", "how": ["Watch"], "background": "#ffffff", "height": 1 }"##, script, 0, 1, "").unwrap();
    for (n, said) in [(0, "0 moves"), (1, "1 move"), (2, "2 moves")] {
        game.act(&json!(["set", { "n": n }])).unwrap();
        assert_eq!(game.status().unwrap().status, said);
    }
}

/// A script without its comments and what's in its strings, cut into functions.
fn functions(script: &str) -> BTreeMap<String, String> {
    let mut plain = String::new();
    let mut rest = script.chars().peekable();
    while let Some(c) = rest.next() {
        if c == '/' && rest.peek() == Some(&'/') {
            while rest.peek().is_some_and(|c| *c != '\n') { rest.next(); }
        } else if c == '/' && rest.peek() == Some(&'*') {
            let mut before = ' ';
            for c in rest.by_ref() { if before == '*' && c == '/' { break; } before = c; }
        } else if c == '"' {
            while let Some(c) = rest.next() { if c == '\\' { rest.next(); } else if c == '"' { break; } }
            plain.push_str("\"\"");
        } else {
            plain.push(c);
        }
    }
    let blocks = format!("\n{plain}");
    blocks.split("\nfn ").skip(1).map(|body| (body.split('(').next().unwrap().to_string(), body.to_string())).collect()
}
fn is_name(c: char) -> bool { c.is_alphanumeric() || c == '_' }
fn name_at(text: &str) -> &str { text.split(|c| !is_name(c)).next().unwrap() }

/// What kind of thing is written out here, where it can be told.
fn kind(text: &str) -> Option<&'static str> {
    let text = text.trim_start();
    [("[", "a list"), ("#{", "a map"), ("\"", "text"), ("true", "true or false"), ("false", "true or false")].into_iter().find(|(start, _)| text.starts_with(start)).map(|(_, kind)| kind)
        .or_else(|| text.trim_start_matches('-').starts_with(|c: char| c.is_ascii_digit()).then_some("a number"))
}

/// The names in the state a function sets, each with its kind. One it looks at first with type_of is left out.
fn sets(body: &str) -> Vec<(&str, &'static str)> {
    body.match_indices("this.").filter_map(|(i, _)| {
        let name = name_at(&body[i + 5..]);
        let value = body[i + 5 + name.len()..].trim_start().strip_prefix('=').filter(|value| !value.starts_with('='))?;
        if body.contains(&format!("type_of(this.{name})")) { return None; }
        Some((name, kind(value)?))
    }).collect()
}
/// The names a game's start begins with, as `#{ name: value }`.
fn begins(body: &str) -> Vec<(&str, &'static str)> {
    let mut inside: Vec<bool> = Vec::new();
    let mut all = Vec::new();
    let mut before = ' ';
    for (i, c) in body.char_indices() {
        match c {
            '{' | '(' | '[' => inside.push(before == '#'),
            '}' | ')' | ']' => { inside.pop(); }
            _ if is_name(c) && !is_name(before) && inside.last() == Some(&true) && inside.iter().filter(|map| **map).count() == 1 => {
                let name = name_at(&body[i..]);
                if let Some(kind) = body[i + name.len()..].trim_start().strip_prefix(':').and_then(kind) { all.push((name, kind)); }
            }
            _ => {}
        }
        before = c;
    }
    all
}

/// A story once put a thumb's place in `this.pull`, where Goo Tug keeps its rope. A name that a shared function sets, in a game that
/// calls it, holds the same kind of thing there as the game itself puts in it.
#[test]
fn shared_functions_never_use_a_games_own_names_for_something_else() {
    let folder = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("src/shared");
    let shared: BTreeMap<String, String> = std::fs::read_dir(folder).unwrap().flat_map(|file| functions(&std::fs::read_to_string(file.unwrap().path()).unwrap())).collect();
    let (mut compared, mut clashes) = (0, Vec::new());
    for (id, _) in common::games() {
        let own = functions(&common::read(&id, "script.rhai"));
        // The shared functions it can come to. One that the game has too is replaced by the game's
        let mut called: BTreeMap<&str, &str> = BTreeMap::new();
        let mut next: Vec<&str> = own.values().map(String::as_str).collect();
        while let Some(body) = next.pop() {
            for (i, _) in body.match_indices('(') {
                let from = body[..i].rfind(|c| !is_name(c)).map_or(0, |at| at + body[at..].chars().next().unwrap().len_utf8());
                let name = &body[from..i];
                if own.contains_key(name) || called.contains_key(name) { continue; }
                if let Some(body) = shared.get(name) { called.insert(name, body); next.push(body); }
            }
        }
        let mut mine: BTreeMap<&str, BTreeSet<&str>> = BTreeMap::new();
        for (name, kind) in own.values().flat_map(|body| sets(body)).chain(own.get("start").into_iter().flat_map(|body| begins(body))) { mine.entry(name).or_default().insert(kind); }
        let mut theirs: BTreeMap<&str, BTreeSet<&str>> = BTreeMap::new();
        for (name, kind) in called.values().flat_map(|body| sets(body)) { theirs.entry(name).or_default().insert(kind); }
        for (name, kinds) in &mine {
            let Some(other) = theirs.get(name) else { continue };
            compared += 1;
            if !kinds.is_subset(other) { clashes.push(format!("{id}: this.{name} is {kinds:?} in the game, and {other:?} in a shared function")); }
        }
    }
    assert!(clashes.is_empty(), "{}", clashes.join("\n"));
    assert!(compared > 300, "only {compared} names were found");
}
