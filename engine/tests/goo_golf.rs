//! Goo Golf: bots play every hole, careful and careless, and check that nobody is ever stuck.

mod common;
use common::{open, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}

/// All that Dimple would say has been said.
fn told() -> Value {
    let game: Value = serde_json::from_str(&common::read("goo-golf", "game.json")).unwrap();
    game["content"]["tale"].as_object().unwrap().keys().cloned().collect::<Vec<_>>().into()
}

/// At the tee of a hole, with the way over it seen.
fn at_hole(hole: i64, players: i64) -> Player {
    let mut game = open("goo-golf", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(hole, 0), "players": players }));
    press_spot(&mut game, "play");
    game.key("Enter").unwrap();
    game.frame(0.02).unwrap(); common::moment(&game);
    game
}

fn number(state: &Value, name: &str) -> f64 {
    state[name].as_f64().unwrap_or_else(|| panic!("{name} is {}", state[name]))
}

#[derive(Clone, Copy, PartialEq)]
enum Hands {
    /// Does as Dimple says, exactly
    Careful,
    /// Means to do that, but the hand is a little off and the tap a little late
    Ordinary,
    /// Shoots along the way as hard as it likes, and never does a trick
    Careless,
}

/// Small numbers by chance, from -1 to 1, the same each time.
struct Luck(u64);
impl Luck {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 33) as f64 / (1u64 << 31) as f64) * 2.0 - 1.0
    }
}

/// Plays a hole to its end, and gives its strokes and stars. One that takes too long goes on with one star, as a player can.
fn play(hole: i64, hands: Hands, seed: u64) -> (i64, i64) {
    let mut game = at_hole(hole, 1);
    let mut luck = Luck(seed * 977 + hole as u64);
    let mut tap = 0.0;
    let mut frames = 0;
    loop {
        frames += 1;
        assert!(frames < 40_000, "hole {hole} never ends");
        let state = game.state();
        if state["trek"]["screen"] == "end" {
            return (state["goos"][0]["strokes"].as_i64().unwrap(), state["won"].as_i64().unwrap());
        }
        match state["phase"].as_str().unwrap() {
            "aim" => {
                if game.spots().iter().any(|s| s.id == "leave") {
                    press_spot(&mut game, "leave");
                    continue;
                }
                let (mut yaw, mut power) = (number(&state, "yaw") + luck.next() * 0.3, 0.65 + luck.next() * 0.35);
                tap = 0.0;
                if hands != Hands::Careless {
                    press_spot(&mut game, "help");
                    while game.state()["phase"] == "think" {
                        game.frame(0.001).unwrap(); common::moment(&game);
                    }
                    let state = game.state();
                    let off = if hands == Hands::Ordinary { 1.0 } else { 0.0 };
                    yaw = number(&state, "yaw") + luck.next() * 0.045 * off;
                    power = (number(&state, "power") * (1.0 + luck.next() * 0.08 * off)).clamp(0.05, 1.0);
                    tap = number(&state, "tap");
                    if tap > 0.0 { tap = (tap + luck.next() * 0.12 * off).max(0.09); }
                }
                set(&mut game, json!({ "yaw": yaw, "power": power, "keys": true }));
                game.key(" ").unwrap();
            }
            "roll" if tap > 0.0 && state["tricked"] == false && number(&state, "rolled") >= tap - 0.011 => {
                game.key(" ").unwrap();
            }
            _ => {}
        }
        game.frame(0.02).unwrap(); common::moment(&game);
    }
}

/// The same for many holes at once.
fn play_all(holes: std::ops::RangeInclusive<i64>, hands: Hands, seeds: u64) -> Vec<(i64, Vec<(i64, i64)>)> {
    let holes: Vec<i64> = holes.collect();
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..4).map(|n| {
            let holes = &holes;
            scope.spawn(move || holes.iter().skip(n).step_by(4).map(|&hole| (hole, (1..=seeds).map(|seed| play(hole, hands, seed)).collect())).collect::<Vec<_>>())
        }).collect();
        let mut all: Vec<(i64, Vec<(i64, i64)>)> = runs.into_iter().flat_map(|run| run.join().unwrap()).collect();
        all.sort();
        all
    })
}

#[test]
#[ignore = "It only prints how each hole goes, for setting how many strokes earn three stars"]
fn how_each_hole_goes() {
    let last = std::env::var("LAST").map_or(18, |v| v.parse().unwrap());
    for (name, hands, seeds) in [("careful", Hands::Careful, 1), ("ordinary", Hands::Ordinary, 4), ("careless", Hands::Careless, 4)] {
        let began = std::time::Instant::now();
        println!("{name}");
        for (hole, went) in play_all(1..=last, hands, seeds) { println!("  {hole}: {went:?}"); }
        println!("  {:?}", began.elapsed());
    }
}

#[test]
fn every_hole_can_be_done_with_three_stars() {
    for (hole, went) in play_all(1..=18, Hands::Careful, 1) {
        assert_eq!(went[0].1, 3, "hole {hole} took Dimple {} strokes", went[0].0);
    }
}

/// It used to stop at the rim.
#[test]
fn a_goo_that_is_in_falls_out_of_sight() {
    let mut game = at_hole(1, 1);
    until(&mut game, "the way over the hole", "aim");
    set(&mut game, json!({ "power": 0.3, "keys": true }));
    game.key(" ").unwrap();
    game.frame(0.001).unwrap();
    let state = game.state();
    let cup: Vec<f64> = state["now"]["cup"].as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect();
    let mut ball = state["rolling"][0].clone();
    for (name, value) in [("x", cup[0]), ("y", cup[3] + 0.4), ("z", cup[1]), ("vx", 0.0), ("vy", 0.0), ("vz", 0.0)] { ball[name] = value.into(); }
    set(&mut game, json!({ "rolling": [ball] }));
    let mut lowest = f64::MAX;
    for _ in 0..200 {
        game.frame(0.02).unwrap();
        let state = game.state();
        if state["phase"] == "sink" { lowest = lowest.min(number(&state["rolling"][0], "y")); } else if lowest < f64::MAX { break; }
    }
    assert!(lowest < cup[3] - 1.2, "it only fell to {lowest}, in a cup whose rim is at {}", cup[3]);
}

#[test]
fn made_holes_can_be_done_too() {
    let all = play_all(19..=42, Hands::Careful, 1);
    for (hole, went) in &all {
        assert!(went[0].1 >= 2, "hole {hole} took Dimple {} strokes", went[0].0);
    }
    let three = all.iter().filter(|(_, went)| went[0].1 == 3).count();
    assert!(three >= 19, "only {three} of 24 made holes have three stars in them for Dimple");
}

#[test]
fn careless_shots_do_worse_but_are_never_stuck() {
    let sum = |hands| {
        let all = play_all(1..=18, hands, 1);
        (all.iter().map(|(_, went)| went[0].0).sum::<i64>(), all.iter().map(|(_, went)| went[0].1).sum::<i64>())
    };
    let (ordinary, careless) = (sum(Hands::Ordinary), sum(Hands::Careless));
    // (`play` fails when a hole has no end)
    assert!(careless.0 > ordinary.0 * 3 / 2, "careless took {} strokes, and ordinary {}", careless.0, ordinary.0);
    assert!((38..=52).contains(&ordinary.1) && careless.1 < 32, "ordinary got {} stars of 54, and careless {}", ordinary.1, careless.1);
}

fn until(game: &mut Player, what: &str, phase: &str) {
    for _ in 0..2000 {
        if game.state()["phase"] == phase {
            return;
        }
        game.frame(0.02).unwrap(); common::moment(&game);
    }
    panic!("{what}: it stays at {}", game.state()["phase"]);
}

#[test]
fn a_ball_in_the_water_comes_back_beside_where_it_left() {
    // Hole 5 has gaps to hop, with no wall in front of the first
    let mut game = at_hole(5, 1);
    set(&mut game, json!({ "yaw": 0.0, "power": 0.45, "keys": true }));
    let from = game.state()["goos"][0]["ball"].clone();
    game.key(" ").unwrap();
    until(&mut game, "a shot into the water", "back");
    until(&mut game, "after the water", "aim");
    let ball = game.state()["goos"][0]["ball"].clone();
    assert!(ball["wet"] == false && number(&ball, "y") > 0.5, "{ball}");
    let on = (number(&ball, "x") - number(&from, "x")).hypot(number(&ball, "z") - number(&from, "z"));
    assert!((2.0..12.0).contains(&on), "it's back {on} from the tee");
    assert_eq!(game.state()["goos"][0]["strokes"], 1, "the water costs nothing more");
    // It stays there while the player takes their time
    for _ in 0..200 { game.frame(0.02).unwrap(); common::moment(&game); }
    assert_eq!(game.state()["phase"], "aim");
}

/// Putts gently at the cup from every side, on every hole: also on one whose cup goes down below the sea's level.
#[test]
fn a_gentle_putt_into_the_cup_counts() {
    for hole in 1..=18 {
        let mut game = at_hole(hole, 1);
        let cup: Vec<f64> = game.state()["now"]["cup"].as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect();
        until(&mut game, "the way over the hole", "aim");
        set(&mut game, json!({ "power": 0.3, "keys": true }));
        game.key(" ").unwrap();
        game.frame(0.001).unwrap();
        let putt = |turn: f64, speed: f64| {
            let mut ball = game.state()["rolling"][0].clone();
            for (name, value) in [("x", cup[0] - turn.sin() * 0.9), ("z", cup[1] - turn.cos() * 0.9), ("y", cup[3] + 0.4), ("vx", turn.sin() * speed), ("vy", 0.0), ("vz", turn.cos() * speed)] { ball[name] = value.into(); }
            ball
        };
        for (turn, speed) in [(0.0, 2.6), (1.6, 3.2), (3.1, 2.6), (4.7, 3.2)] {
            let ball = putt(turn, speed);
            let mut now = open("goo-golf", 0, 5).unwrap();
            assert!(now.restore(&game.save()).unwrap());
            now.frame(0.001).unwrap();
            set(&mut now, json!({ "phase": "roll", "rolling": [ball], "rolled": 0.0 }));
            until(&mut now, &format!("hole {hole}, a putt towards {turn}"), "sink");
        }
    }
}

#[test]
fn a_hole_goes_on_from_where_it_was() {
    let mut game = at_hole(3, 1);
    set(&mut game, json!({ "yaw": 0.2, "power": 0.5, "keys": true }));
    game.key(" ").unwrap();
    until(&mut game, "a shot", "aim");
    let saved = game.save();
    let mut again = open("goo-golf", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    again.frame(0.02).unwrap();
    let (was, now) = (game.state(), again.state());
    assert_eq!((&now["trek"]["level"], &now["goos"][0]["strokes"]), (&json!(3), &json!(1)));
    assert!((number(&was["goos"][0]["ball"], "x") - number(&now["goos"][0]["ball"], "x")).abs() < 0.05);
    // And it can be shot from there
    again.key("ArrowUp").unwrap();
    again.key(" ").unwrap();
    until(&mut again, "a shot after opening it again", "aim");
    assert_eq!(again.state()["goos"][0]["strokes"], 2);
}

#[test]
fn two_take_turns_until_both_are_in() {
    let mut game = at_hole(1, 2);
    let mut turns = Vec::new();
    for _ in 0..20 {
        until_ready(&mut game);
        if game.state()["trek"]["screen"] == "end" {
            break;
        }
        turns.push(game.state()["turn"].as_i64().unwrap());
        press_spot(&mut game, "help");
        until(&mut game, "Dimple", "aim");
        game.key(" ").unwrap();
    }
    let state = game.state();
    assert_eq!(state["trek"]["screen"], "end");
    assert!(state["goos"][0]["done"] == true && state["goos"][1]["done"] == true);
    assert_eq!(turns[..2], [0, 1], "{turns:?}");
    assert_eq!(state["sums"], json!([state["goos"][0]["strokes"], state["goos"][1]["strokes"]]));
}
fn until_ready(game: &mut Player) {
    for _ in 0..2000 {
        let state = game.state();
        if state["trek"]["screen"] == "end" || state["phase"] == "aim" {
            return;
        }
        game.frame(0.02).unwrap(); common::moment(&game);
    }
    panic!("no turn comes");
}

#[test]
fn a_pull_anywhere_aims_and_shoots() {
    let mut game = at_hole(1, 1);
    game.act(&json!(["pull", 0.5, 0.8, 0.5, 1.2])).unwrap();
    let state = game.state();
    assert_eq!((&state["phase"], &state["goos"][0]["strokes"]), (&json!("roll"), &json!(1)));
    let ball = &state["rolling"][0];
    assert!(number(ball, "vz") < -5.0, "straight back is straight ahead: {ball}");
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins_from("goo-golf", |state| state["phase"] == "sink", || {
        play(1, Hands::Careful, 1);
    });
}

#[test]
fn a_demo_plays_by_itself() {
    let mut game = open("goo-golf", 0, 5).unwrap();
    game.set_demo(true);
    let mut seen = std::collections::BTreeSet::new();
    let mut tricks = std::collections::BTreeSet::new();
    let mut stars = Vec::new();
    let mut ended = false;
    let mut frames = 0;
    // How far the view swings while a shot is being lined up, at least and in all
    let (mut pulled, mut swings): (Vec<f64>, Vec<f64>) = (Vec::new(), Vec::new());
    loop {
        frames += 1;
        assert!(frames < 80_000, "it stopped going on: {}", game.state());
        game.frame(0.02).unwrap();
        let state = game.state();
        let screen = state["trek"]["screen"].as_str().unwrap().to_string();
        if state["talk"].as_array().is_some_and(|t| !t.is_empty()) { seen.insert("story"); }
        if screen == "map" { seen.insert("map"); }
        if screen == "end" && !ended { stars.push((state["trek"]["level"].as_i64().unwrap(), state["won"].as_i64().unwrap())); }
        ended = screen == "end";
        if screen != "play" { continue; }
        assert_ne!(state["trek"]["level"], 1, "it showed the hole the player would open next");
        if state["trek"]["level"] == 11 { break; }
        if state["players"] == 2 { seen.insert(if state["turn"] == 0 { "blue" } else { "orange" }); } else { seen.insert("one player"); }
        // (Nobody shoots as a coin, and whoever waits is one by then)
        if state["players"] == 2 && state["phase"] == "roll" {
            let turn = state["turn"].as_u64().unwrap() as usize;
            assert_eq!([turn, 1 - turn].map(|p| number(&state["goos"][p], "coin")), [0.0, 1.0]);
        }
        if state["high"] == true { seen.insert("whole hole"); }
        if state["phase"] == "think" { seen.insert("Dimple"); }
        if state["sling"].is_array() && number(&state, "power") > 0.2 { seen.insert("pull back"); }
        if state["sling"].is_array() { pulled.push(state["cam"].as_f64().unwrap()); }
        else if !pulled.is_empty() {
            let (low, high) = pulled.iter().fold((f64::MAX, f64::MIN), |(low, high), v| (low.min(*v), high.max(*v)));
            swings.push(high - low);
            pulled.clear();
        }
        // (Noted by the demo, since clinging can end the roll in the same frame)
        if let Some(did) = state["auto"]["did"].as_str() { tricks.insert(did.to_string()); }
        // (Nothing pressed reaches it)
        assert!(!game.pointer(fabric_engine_web::PointerPhase::Down, 0.5, 0.95).unwrap());
        assert!(!game.key(" ").unwrap());
    }
    println!("{stars:?} {tricks:?} {frames}");
    assert!(swings.len() > 9 && swings.iter().all(|swing| *swing > 0.25), "the view hardly turned: {swings:?}");
    for what in ["story", "map", "one player", "blue", "orange", "whole hole", "Dimple", "pull back"] {
        assert!(seen.contains(what), "{what} was never shown: {seen:?}");
    }
    assert_eq!(tricks.len(), 5, "not every trick: {tricks:?}");
    assert_eq!(stars.len(), 9, "{stars:?}");
    let three = stars.iter().filter(|(_, s)| *s == 3).count();
    assert!(three >= 3, "it doesn't play well enough: {stars:?}");
}

/// Whoever waits lies flat as a coin, so two at one spot don't stand in each other, and both are goos again in turn.
#[test]
fn whoever_waits_is_a_coin() {
    let mut game = at_hole(1, 2);
    until_ready(&mut game);
    let coins = |game: &Player| [0, 1].map(|p| number(&game.state()["goos"][p], "coin"));
    assert_eq!(coins(&game), [0.0, 1.0]);
    press_spot(&mut game, "help");
    until(&mut game, "Dimple", "aim");
    game.key(" ").unwrap();
    for _ in 0..2000 {
        if game.state()["turn"] == 1 && game.state()["phase"] == "aim" { break; }
        game.frame(0.02).unwrap(); common::moment(&game);
    }
    for _ in 0..40 { game.frame(0.02).unwrap(); common::moment(&game); }
    assert_eq!(coins(&game), [1.0, 0.0]);
    let mut alone = at_hole(1, 1);
    until_ready(&mut alone);
    assert_eq!(number(&alone.state()["goos"][0], "coin"), 0.0);
}
