//! `look_ahead`, for a computer player in a game of any rules: it plays both sides' best, a little at a time, minds who goes
//! next, and stops when told. Then `line_places` and `line_worth`, for games of making lines.

use fabric_engine_web::Player;
use serde_json::{Value, json};

/// Take 1 to 3 from a pile, and whoever takes the last one wins. With `again`, taking exactly 2 gives another turn. And a tree
/// of [name, worth, what follows], for steps worth something along the way.
const PILE: &str = r#"
fn start(puzzle) { #{ pile: 21, again: false, how: #{ ahead: 30, now: 3, most: 5000 }, found: (), asked: 0, tree: [], board: [], places: [], worth: 0 } }
fn takes(at) {
    this.asked += 1;
    let all = [];
    for n in 1..=min(3, at) { let left = at - n; all.push(if left == 0 { [n, 0, 100, "over"] } else if this.again && n == 2 { [n, left, 0, "again"] } else { [n, left, 0] }); }
    all
}
fn follow(at) { let here = this.tree; if at != "" { for i in at.split(",") { here = here[parse_int(i)][2]; } } let all = []; for i in 0..here.len() { all.push([here[i][0], (if at == "" { "" } else { at + "," }) + i, here[i][1]]); } all }
fn on_key(key) {
    switch key {
        "a" => { this.found = this.look_ahead("pile", "takes", this.pile, this.how); }
        "b" => { this.found = this.look_ahead("tree", "follow", "", this.how); }
        "c" => { this.places = line_places(this.board, 5, 1, 400); this.worth = line_worth(this.board, 5, 1); }
        _ => { return false; }
    }
    true
}
fn finished() { false }
fn draw() { }
"#;

fn open() -> Player {
    Player::new(&json!({ "name": "Pile", "background": "#ffffff", "height": 1 }).to_string(), PILE, 0, 1, "").unwrap()
}

fn think(game: &mut Player, key: &str) -> (Value, usize) {
    for goes in 1..3000 {
        game.key(key).unwrap();
        let found = game.state()["found"].clone();
        if found["done"] == true {
            return (found, goes);
        }
    }
    panic!("it never ends");
}

/// Which takes win from each pile, worked out here from the smallest up.
fn winners(most: usize, again: bool) -> Vec<Vec<i64>> {
    let mut wins: Vec<Vec<i64>> = vec![vec![]];
    for pile in 1..=most {
        let good = |n: &usize| if *n == pile { true } else if again && *n == 2 { !wins[pile - n].is_empty() } else { wins[pile - n].is_empty() };
        let list = (1..=3.min(pile)).filter(good).map(|n| n as i64).collect();
        wins.push(list);
    }
    wins
}

#[test]
fn it_plays_a_game_it_can_see_to_the_end_perfectly() {
    for again in [false, true] {
        let wins = winners(21, again);
        for pile in 1..=21 {
            let mut game = open();
            game.act(&json!(["set", { "pile": pile, "again": again }])).unwrap();
            let (found, _) = think(&mut game, "a");
            let (step, worth) = (found["steps"][0][0].as_i64().unwrap(), found["steps"][0][1].as_f64().unwrap());
            if wins[pile].is_empty() {
                assert!(worth <= -100.0, "{pile} is lost: {found}");
            } else {
                assert!(worth >= 100.0 && wins[pile].contains(&step), "{pile}, again {again}: {:?} win, not {found}", wins[pile]);
            }
        }
    }
}

#[test]
fn it_goes_on_a_little_at_a_time_and_remembers() {
    let mut game = open();
    let (found, goes) = think(&mut game, "a");
    let asked = game.state()["asked"].as_i64().unwrap();
    assert_eq!(found["asked"], asked);
    // (Only 21 piles there are, however many ways lead to them)
    assert!(goes >= 6 && asked <= 21, "{goes} goes for {asked}");
    // Asked again, it knows
    game.key("a").unwrap();
    assert_eq!(game.state()["asked"], asked);
    // The same answer whether it's asked for all at once or not
    let mut whole = open();
    whole.act(&json!(["set", { "how": { "ahead": 30, "now": 5000, "most": 5000 } }])).unwrap();
    assert_eq!(think(&mut whole, "a").0["steps"], found["steps"]);
}

#[test]
fn it_looks_as_far_as_its_told_and_no_further() {
    // "bait" looks best at once, but the answer to it is worse than anything after "plain"
    let tree = json!([["bait", 9, [["take", 20, []]]], ["plain", 1, [["small", 2, []]]], ["also", 1, [["small", 2.5, []]]]]);
    let best = |ahead: i64, near: f64| {
        let mut game = open();
        game.act(&json!(["set", { "tree": tree, "how": { "ahead": ahead, "now": 9, "most": 100, "near": near } }])).unwrap();
        think(&mut game, "b").0["steps"].as_array().unwrap().iter().map(|s| s[0].as_str().unwrap().to_string()).collect::<Vec<_>>()
    };
    assert_eq!(best(1, 0.0), ["bait"]);
    assert_eq!(best(2, 0.0), ["plain"]);
    assert_eq!(best(2, 1.0), ["plain", "also"]);
    // It never asks about more than it may, once it has looked one turn ahead
    let mut game = open();
    game.act(&json!(["set", { "how": { "ahead": 30, "now": 50, "most": 4 } }])).unwrap();
    assert!(think(&mut game, "a").0["asked"].as_i64().unwrap() <= 4);
}

#[test]
fn a_position_it_cannot_read_is_said_plainly() {
    let script = PILE.replace("[n, left, 0]", "[n, left]");
    let mut game = Player::new(&json!({ "name": "Pile", "background": "#ffffff", "height": 1 }).to_string(), &script, 0, 1, "").unwrap();
    assert!(game.key("a").unwrap_err().contains("takes answers a list"));
}

/// What `line_places` says of a cell, on a board drawn with x for player 1 and o for 2.
fn lines(rows: [&str; 9]) -> (Vec<Vec<i64>>, i64) {
    let board: Vec<Vec<i64>> = rows.iter().map(|row| row.chars().map(|c| match c { 'x' => 1, 'o' => 2, _ => 0 }).collect()).collect();
    let mut game = open();
    game.act(&json!(["set", { "board": board }])).unwrap();
    game.key("c").unwrap();
    let state = game.state();
    (serde_json::from_value(state["places"].clone()).unwrap(), state["worth"].as_i64().unwrap())
}

fn at(places: &[Vec<i64>], row: i64, col: i64) -> (i64, i64) {
    places.iter().find(|p| p[0] == row && p[1] == col).map(|p| (p[2], p[3])).unwrap()
}

#[test]
fn places_in_lines_are_graded_by_what_they_make_and_stop() {
    let e = ".........";
    // Four in a row with one end closed, and a gap filled in
    let (places, _) = lines([e, e, "oxxxx....", e, e, "..xx.xx..", e, e, e]);
    assert_eq!(at(&places, 2, 5).0, 1000);
    assert_eq!(at(&places, 5, 4).0, 1000);
    assert_eq!(places[0][2], 1000);
    // Three open at both ends become a four with two ways to finish, and closed at one end only one way
    let (places, _) = lines([e, e, "..xxx....", e, e, e, "oxxx.....", e, e]);
    assert_eq!(at(&places, 2, 5).0, 500);
    assert!((100..140).contains(&at(&places, 6, 4).0));
    // Two twos that cross make two threes, and a two alone one
    let (places, _) = lines([e, e, "....x....", "....x....", "..xx.....", e, e, e, e]);
    assert_eq!(at(&places, 4, 4).0, 300);
    assert!((60..100).contains(&at(&places, 1, 4).0));
    // The same for the other side is what a place stops
    let (places, _) = lines([e, e, "..oooo...", e, e, e, e, "xx.......", e]);
    assert_eq!(at(&places, 2, 1).1, 1000);
    assert_eq!(places[0][3], 1000);
    // The board's edge closes a line: no five fits here
    let (places, _) = lines(["xxxo.....", e, e, e, e, e, e, e, e]);
    assert!(places.iter().all(|p| p[2] < 100), "{places:?}");
}

#[test]
fn a_boards_worth_in_lines_knows_whose_turn_it_is() {
    let e = ".........";
    let win = lines([e, e, "xxxxx....", e, e, e, e, e, e]).1;
    let two_ways = lines([e, e, "..xxxx...", e, e, e, e, e, e]).1;
    let one_way = lines([e, e, "oxxxx....", e, e, e, e, e, e]).1;
    // (The other side finishes first, whatever is made here)
    let too_late = lines([e, e, "..xxxx...", e, e, "oooo.....", e, e, e]).1;
    assert!(win > two_ways && two_ways > one_way && one_way > 0 && too_late < 0, "{win} {two_ways} {one_way} {too_late}");
}
