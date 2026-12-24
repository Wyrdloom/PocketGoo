//! Marble Run: bots put every puzzle's pieces back and roll the goos, build at the shelf, and send a track by its words.

mod common;
use common::{open, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};

const HAND: i64 = 32;

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn told() -> Value {
    let game: Value = serde_json::from_str(&common::read("marble-run", "game.json")).unwrap();
    game["content"]["tale"].as_object().unwrap().keys().cloned().collect::<Vec<_>>().into()
}
fn has(game: &Player, id: &str) -> bool {
    game.spots().iter().any(|s| s.id == id)
}
fn at_level(n: i64) -> Player {
    let mut game = open("marble-run", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(n, 0) }));
    press_spot(&mut game, "play");
    game
}
/// Lets the goos roll until the puzzle is won or they've stopped. Gives the stars.
fn roll(game: &mut Player) -> i64 {
    game.key(" ").unwrap();
    for _ in 0..100 * 25 {
        game.frame(0.04).unwrap(); common::moment(&game);
        let state = game.state();
        if state["trek"]["screen"] == "end" {
            return state["won"].as_i64().unwrap();
        }
        if state["run"].is_null() {
            return 0;
        }
    }
    panic!("the goos never stop");
}

#[test]
#[ignore = "It only prints how each puzzle goes, for making them"]
fn how_each_puzzle_goes() {
    let only: Option<i64> = std::env::var("LEVEL").ok().map(|v| v.parse().unwrap());
    for n in 1..=HAND {
        if only.is_some_and(|o| o != n) { continue; }
        let mut game = match std::panic::catch_unwind(|| at_level(n)) { Ok(g) => g, Err(_) => { println!("{n}: doesn't open"); continue; } };
        let name = game.state()["name"].clone();
        for _ in 0..20 { game.key("h").unwrap(); }
        let state = game.state();
        // Pieces in each other's way, or past the edge
        let all: Vec<Vec<i64>> = serde_json::from_value(state["pieces"].clone()).unwrap();
        let mut bad = Vec::new();
        for (i, p) in all.iter().enumerate() {
            let off = p[1] < 0 || p[2] < 0 || p[1] >= state["wide"].as_i64().unwrap() || p[2] >= state["deep"].as_i64().unwrap() || p[3] < 0;
            if off || all[..i].iter().any(|q| q[1] == p[1] && q[2] == p[2] && (q[3] - p[3]).abs() < 1) { bad.push((i, p.clone())); }
        }
        game.key(" ").unwrap();
        let mut last = Value::Null;
        let mut won = -1;
        for _ in 0..2500 {
            game.frame(0.04).unwrap(); common::moment(&game);
            let state = game.state();
            if state["trek"]["screen"] == "end" { won = state["won"].as_i64().unwrap(); println!("{n} {name}: {won} stars, lead {}, took {}", state["lead"], last["goos"][0]["took"]); break; }
            if state["run"].is_null() { break; }
            last = state["run"].clone();
        }
        if won < 3 || !bad.is_empty() {
            println!("{n} {name}: won {won} bad {bad:?} got {}", last["got"]);
            for g in last["goos"].as_array().into_iter().flatten() {
                let w = &last["ways"][g["w"].as_u64().unwrap_or(0) as usize];
                println!("   {} team {} at {} piece {} kind {} took {} place {:.1} {:.1} {:.1}", g["who"], g["team"], g["at"], w["i"], w["k"], g["took"], g["x"].as_f64().unwrap(), g["y"].as_f64().unwrap(), g["z"].as_f64().unwrap());
            }
            println!("   {:?}", all);
        }
    }
}

#[test]
#[ignore = "It only prints times"]
fn how_long_it_takes() {
    let mut game = open("marble-run", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told() }));
    press_spot(&mut game, "build");
    press_spot(&mut game, "idea0");
    let time = |game: &mut Player, name: &str| {
        game.items(false).unwrap();
        let began = std::time::Instant::now();
        for _ in 0..200 { game.items(false).unwrap(); }
        let draw = began.elapsed() / 200;
        let began = std::time::Instant::now();
        for _ in 0..200 { game.frame(0.016).unwrap(); common::moment(&game); }
        println!("{name}: draw {draw:?} frame {:?} solids {}", began.elapsed() / 200, game.scene().map_or(0, |s| s.solids.len()));
    };
    time(&mut game, "building");
    game.key(" ").unwrap();
    game.act(&json!(["wait", 4])).unwrap();
    time(&mut game, "rolling");
    press_spot(&mut game, "ride");
    time(&mut game, "riding");
}

fn number(v: &Value) -> i64 {
    v.as_f64().unwrap() as i64
}
/// Presses a piece on the shelf, turning its pages to get there.
fn shelf(game: &mut Player, n: usize) {
    let id = format!("piece{n}");
    for _ in 0..6 {
        if has(game, &id) { return press_spot(game, &id); }
        press_spot(game, "more");
    }
    panic!("{id} isn't on the shelf");
}
fn tray(game: &Player) -> Vec<(i64, i64)> {
    game.state()["tray"].as_array().unwrap().iter().map(|t| (number(&t[0]), number(&t[1]))).collect()
}

#[test]
fn every_puzzle_and_race_can_be_won_with_three_stars() {
    std::thread::scope(|scope| {
        for part in 0..4 {
            scope.spawn(move || {
                for n in (1..=HAND).filter(|n| n % 4 == part) {
                    let mut game = at_level(n);
                    // In the order a player meets the gaps, from the shelf
                    let fix = game.state()["fix"].clone();
                    for f in fix.as_array().unwrap() {
                        let at = tray(&game).iter().position(|t| t.0 == number(&f[0]) && t.1 > 0).unwrap_or_else(|| panic!("level {n} lacks a piece"));
                        shelf(&mut game, at);
                    }
                    let placed = game.state()["pieces"].clone();
                    for f in fix.as_array().unwrap() {
                        assert!(placed.as_array().unwrap().iter().any(|p| (0..5).all(|i| number(&p[i]) == number(&f[i]))), "level {n}: {f} doesn't go where it should: {placed}");
                    }
                    assert_eq!(roll(&mut game), 3, "level {n}");
                    assert_eq!(number(&game.state()["trek"]["reached"]), n + 1);
                }
            });
        }
    });
}

#[test]
fn careless_building_seldom_wins_and_takes_nothing_away() {
    let mut won = 0;
    for n in 1..=HAND {
        let mut game = at_level(n);
        let mut turn = n as usize * 7;
        // Whatever comes to hand, until nothing is left
        for _ in 0..40 {
            let left: Vec<usize> = tray(&game).iter().enumerate().filter(|(_, t)| t.1 > 0).map(|(i, _)| i).collect();
            if left.is_empty() { break; }
            turn = turn.wrapping_mul(31).wrapping_add(11);
            shelf(&mut game, left[turn / 7 % left.len()]);
        }
        let built = game.state()["pieces"].clone();
        let stars = roll(&mut game);
        if stars > 0 { won += 1; } else { assert_eq!(game.state()["pieces"], built, "level {n} took the player's pieces"); }
    }
    assert!(won <= 12, "careless building won {won} of {HAND}");
}

#[test]
fn made_tracks_can_be_done() {
    for n in [33, 34, 37, 41, 46, 52, 61, 75, 120] {
        let mut game = at_level(n);
        for _ in 0..12 { game.key("h").unwrap(); }
        assert_eq!(roll(&mut game), 3, "level {n}");
    }
}

#[test]
fn a_track_is_built_at_the_shelf_undone_and_kept() {
    let mut game = open("marble-run", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told() }));
    press_spot(&mut game, "build");
    press_spot(&mut game, "slot2");
    let empty = game.state();
    // A drop, a loop, a right turn, and a cup, which together lead from the start to the cup
    for name in ["Drop", "Straight", "Loop", "Right", "Cup"] {
        for _ in 0..6 {
            if let Some(id) = game.spots().iter().find(|s| s.label == name).map(|s| s.id.clone()) { press_spot(&mut game, &id); break; }
            press_spot(&mut game, "more");
        }
    }
    assert_eq!(game.state()["pieces"].as_array().unwrap().len(), 6);
    let mut again = open("marble-run", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    again.key(" ").unwrap();
    let mut home = 0;
    for _ in 0..600 {
        again.frame(0.04).unwrap();
        home = home.max(number(&again.state()["run"]["home"]));
    }
    assert!(home > 3, "the goos should reach the cup again and again, and {home} did");
    press_spot(&mut again, "roll");
    // One press for each piece takes them away again, and the table is as it was
    while game.can_undo() { game.undo().unwrap(); }
    assert_eq!(game.state()["pieces"], empty["pieces"]);
    // A piece is dragged to another square, turned with a second tap, and taken away
    set(&mut again, json!({ "chosen": 5 }));
    press_spot(&mut again, "up");
    press_spot(&mut again, "turn");
    press_spot(&mut again, "off");
    assert_eq!(again.state()["pieces"].as_array().unwrap().len(), 5);
}

#[test]
fn a_track_is_sent_as_a_code_and_opens_as_a_copy() {
    let mut game = open("marble-run", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told() }));
    press_spot(&mut game, "build");
    press_spot(&mut game, "idea1");
    let code = game.status().unwrap().link;
    let sent = game.state()["pieces"].clone();
    assert!(code.len() > 20 && code.len() < 420, "{code}");

    let mut other = open("marble-run", 0, 8).unwrap();
    set(&mut other, json!({ "told": told(), "tables": ["", code.clone(), "", "", "", ""] }));
    let own = other.state()["tables"].clone();
    assert!(other.open_link(&code).unwrap());
    let state = other.state();
    assert_eq!((state["mode"].as_str(), &state["pieces"], &state["tables"]), (Some("show"), &sent, &own));
    assert!(!state["run"].is_null(), "it rolls by itself");
    press_spot(&mut other, "copy");
    let state = other.state();
    assert_eq!((state["mode"].as_str(), &state["pieces"], number(&state["at"])), (Some("free"), &sent, 0));
    assert_eq!(state["tables"][1], own[1]);

    // Whatever else is in an address does no harm, and is never shown
    for bad in ["B", "hello-there", "BAAA", "B____________", "BADzzzzzzzz", &code[..code.len() - 1], &code.replace('B', "_"), "<b>", "a b"] {
        let mut game = open("marble-run", 0, 8).unwrap();
        let before = game.state()["pieces"].clone();
        game.open_link(bad).unwrap();
        game.items(false).unwrap();
        assert_eq!(game.state()["pieces"], before, "{bad}");
        assert!(!game.status().unwrap().status.contains(bad));
    }
}

#[test]
fn every_ready_made_track_keeps_its_goos_going() {
    for (n, laps) in [(0, 4), (1, 3), (2, 4), (3, 0)] {
        let mut game = open("marble-run", 0, 5).unwrap();
        set(&mut game, json!({ "talk": [], "told": told() }));
        press_spot(&mut game, "build");
        press_spot(&mut game, &format!("idea{n}"));
        game.key(" ").unwrap();
        for _ in 0..1000 {
            game.frame(0.04).unwrap(); common::moment(&game);
            for g in game.state()["run"]["goos"].as_array().unwrap() { assert!(!["nap", "floor", "lost"].contains(&g["at"].as_str().unwrap()), "track {n}: {g}"); }
        }
        assert!(number(&game.state()["run"]["home"]) >= laps, "track {n}");
    }
}

/// A table is kept as its code, so one that couldn't be read back would be lost.
#[test]
fn every_ready_made_track_opens_from_its_code() {
    for n in 0..4 {
        let mut game = open("marble-run", 0, 5).unwrap();
        set(&mut game, json!({ "talk": [], "told": told() }));
        press_spot(&mut game, "build");
        press_spot(&mut game, &format!("idea{n}"));
        let mut other = open("marble-run", 0, 8).unwrap();
        assert!(other.open_link(&game.status().unwrap().link).unwrap());
        assert_eq!(other.state()["pieces"], game.state()["pieces"], "track {n}");
    }
}

/// Each piece is drawn on the shelf and chosen on the table, where a picture that can't be drawn would stop the game.
#[test]
fn every_piece_can_be_chosen_and_drawn() {
    let mut game = open("marble-run", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told() }));
    press_spot(&mut game, "build");
    press_spot(&mut game, "slot0");
    for kind in 0..25 {
        set(&mut game, json!({ "pieces": [[0, 4, 9, 8, 0, 0, 0], [kind, 4, 5, 4, 0, 0, 0]], "chosen": 1, "mark": kind + 1 }));
        game.items(false).unwrap_or_else(|e| panic!("piece {kind}: {e}"));
    }
}

#[test]
fn the_map_opens_where_the_player_has_got_to() {
    for (reached, page) in [(1, 0), (8, 0), (9, 1), (30, 3), (60, 3)] {
        let mut game = open("marble-run", 0, 5).unwrap();
        set(&mut game, json!({ "talk": [], "told": told() }));
        let mut trek = game.state()["trek"].clone();
        trek["reached"] = json!(reached);
        set(&mut game, json!({ "trek": trek }));
        press_spot(&mut game, "map");
        assert_eq!(number(&game.state()["trek"]["page"]), page, "at level {reached}");
    }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins_from("marble-run", |state| state["waited"].as_f64().is_some_and(|waited| waited > 0.0), || {
        let mut game = at_level(2);
        for f in game.state()["fix"].as_array().unwrap() {
            let at = tray(&game).iter().position(|t| t.0 == number(&f[0]) && t.1 > 0).unwrap();
            shelf(&mut game, at);
        }
        assert!(roll(&mut game) > 0);
    });
}
