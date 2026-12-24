//! `search`, for hints and dead ends: it finds the shortest way, goes on a little at a time, and knows when there's none.

use fabric_engine_web::Player;
use serde_json::{Value, json};

/// Two jars of 5 and 3, and 4 to measure out. A position is a list, or the same as a text. A jar that fell over is a dead end.
const JARS: &str = r#"
fn start(puzzle) { #{ rules: #{ goal: 4, asked: 0 }, at: [0, 0], words: "0,0", found: (), said: (), learned: () } }
fn pours(a, b) {
    if a < 0 { return []; }
    let to_b = min(a, 3 - b); let to_a = min(b, 5 - a);
    [["fill a", [5, b]], ["fill b", [a, 3]], ["empty a", [0, b]], ["empty b", [a, 0]], ["a to b", [a - to_b, b + to_b]], ["b to a", [a + to_a, b - to_a]], ["drop", [-1, 0]]]
}
fn moves(at) { this.asked += 1; if at[0] == this.goal { true } else { pours(at[0], at[1]) } }
fn moves_in_words(at) {
    let n = at.split(","); let a = parse_int(n[0]); let b = parse_int(n[1]);
    if a == this.goal { true } else { pours(a, b).map(|m| [m[0], m[1][0] + "," + m[1][1]]) }
}
fn on_key(key) {
    switch key {
        "a" => { this.found = this.rules.search("jars", "moves", this.at, 1); }
        "b" => { this.said = this.rules.search("words", "moves_in_words", this.words, 500); }
        "c" => { this.at = [-1, 0]; }
        "d" => { this.learned = [this.rules.search_learn("known", "moves", [0, 0], ["fill a", "a to b", "empty b", "a to b", "fill a", "a to b"]), this.rules.search_learn("known", "moves", [0, 0], ["fill a", "fly"])]; this.rules.asked = 0; this.found = this.rules.search("known", "moves", [0, 0], 1); }
        "e" => { this.found = this.rules.search_deep("deep jars", "moves", this.at, 1); }
        _ => { return false; }
    }
    true
}
fn finished() { false }
fn draw() { }
"#;

fn open() -> Player {
    let data = json!({ "name": "Jars", "background": "#ffffff", "height": 1 }).to_string();
    Player::new(&data, JARS, 0, 1, "").unwrap()
}

/// Searches from where it is until it's done, and gives the answer and how many goes that took.
fn search(game: &mut Player) -> (Value, usize) {
    for goes in 1..200 {
        game.key("a").unwrap();
        let found = game.state()["found"].clone();
        if found["done"] == true { return (found, goes); }
    }
    panic!("the search never ends");
}

#[test]
fn the_shortest_way_is_found_a_little_at_a_time() {
    let mut game = open();
    let (mut found, goes) = search(&mut game);
    assert_eq!(found["left"], 6, "4 of 5 and 3 takes six moves: {found}");
    assert!(goes > 5, "one position at a time can't be done in {goes} goes");
    // Following it leads there, one move closer each time
    for left in (0..6).rev() {
        game.act(&json!(["set", { "at": found["steps"][0][1] }])).unwrap();
        found = search(&mut game).0;
        assert_eq!(found["left"], left);
    }
    assert_eq!(found["steps"], json!([]));
}

#[test]
fn no_way_any_more_is_said_and_texts_work_too() {
    let mut game = open();
    game.key("c").unwrap();
    assert_eq!(search(&mut game).0["left"], -1);
    game.key("b").unwrap();
    assert_eq!((&game.state()["said"]["left"], &game.state()["said"]["done"]), (&json!(6), &json!(true)));
}

#[test]
fn a_way_learned_before_is_known_at_once() {
    let mut game = open();
    game.key("d").unwrap();
    let state = game.state();
    assert_eq!(state["learned"], json!([true, false]));
    assert_eq!((&state["found"]["left"], &state["rules"]["asked"]), (&json!(6), &json!(0)));
}

#[test]
fn a_deep_search_follows_the_first_step_and_finds_a_way_too() {
    let mut game = open();
    let mut goes = 0;
    while game.state()["found"]["done"] != true {
        game.key("e").unwrap();
        goes += 1;
        assert!(goes < 100);
    }
    // Following it leads to the end, whether or not it's the shortest
    let left = game.state()["found"]["left"].as_i64().unwrap();
    assert!((6..20).contains(&left), "{left}");
    for left in (0..left).rev() {
        let next = game.state()["found"]["steps"][0][1].clone();
        game.act(&json!(["set", { "at": next, "found": {} }])).unwrap();
        while game.state()["found"]["done"] != true { game.key("e").unwrap(); }
        assert!(game.state()["found"]["left"].as_i64().unwrap() <= left);
    }
    game.key("c").unwrap();
    while game.state()["found"]["left"] != -1 { game.key("e").unwrap(); }
}
