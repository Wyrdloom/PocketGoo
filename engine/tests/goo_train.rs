//! Goo Train: a bot lays the track, turns the points as they're due, and brings every train home.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

const HAND: i64 = 40;

fn told() -> Value {
    let game: Value = serde_json::from_str(&common::read("goo-train", "game.json")).unwrap();
    game["content"]["tale"].as_object().unwrap().keys().cloned().collect::<Vec<_>>().into()
}
fn number(v: &Value) -> i64 {
    v.as_f64().unwrap() as i64
}
fn has(game: &Player, id: &str) -> bool {
    game.spots().iter().any(|s| s.id == id)
}
fn at_level(n: i64) -> Result<Player, String> {
    let mut game = open("goo-train", 0, 5)?;
    game.act(&json!(["set", { "talk": [], "told": told(), "trek": common::map_of(n, 0) }]))?;
    game.act(&json!(["spot", "play"]))?;
    Ok(game)
}
/// Turns whichever points the solver would, as soon as they can be turned and a person would have got to them.
fn play(game: &mut Player) -> String {
    let list = game.state()["plan"]["list"].clone();
    let asleep = game.state()["plan"]["asleep"] == true;
    let mut left: Vec<Vec<i64>> = list.as_array().unwrap().iter().map(|l| l.as_array().unwrap().iter().map(number).collect()).collect();
    // What can be turned before they go
    left.retain(|l| {
        if l[2] == 0 { for _ in 0..l[4] { press_spot(game, &format!("q{}", l[0])); } }
        l[2] != 0
    });
    press_spot(game, "depart");
    if !asleep { for i in 0..4 { if has(game, &format!("cow{i}")) { press_spot(game, &format!("cow{i}")); } } }
    // (Half a second between one press and the next, as a person has)
    let mut rest = 0.0;
    for _ in 0..200 * 30 {
        game.frame(0.04).unwrap(); common::moment(&game);
        rest -= 0.04;
        let state = game.state();
        if state["trek"]["screen"] == "end" { return "won".into(); }
        if state["run"].is_null() { return state["note"].as_str().unwrap().into(); }
        if !state["run"]["bump"].is_null() { continue; }
        let beat = number(&state["run"]["beat"]);
        if rest <= 0.0 && let Some(k) = left.iter().position(|l| l[2] <= beat && beat < l[3]) {
            let before = number(&state["run"]["turns"]);
            press_spot(game, &format!("q{}", left[k][0]));
            if number(&game.state()["run"]["turns"]) > before {
                left[k][4] -= 1;
                if left[k][4] == 0 { left.remove(k); }
                rest = 0.5;
            }
        }
    }
    "never ends".into()
}

#[test]
#[ignore = "It only prints how each level goes, for making them"]
fn how_each_level_goes() {
    let only: Option<i64> = std::env::var("LEVEL").ok().map(|v| v.parse().unwrap());
    for n in (if std::env::var("MADE").is_ok() { 41 } else { 1 })..=90 {
        if only.is_some_and(|o| o != n) { continue; }
        let began = std::time::Instant::now();
        let mut game = match at_level(n) { Ok(g) => g, Err(e) => { println!("{n}: {e}"); if e.contains("mistake") || e.contains("stopped in draw") { return; } continue; } };
        let took = began.elapsed();
        let state = game.state();
        let name = state["name"].as_str().unwrap().to_string();
        if state["b"]["bad"] != "" { println!("{n} {name}: BAD {}", state["b"]["bad"]); continue; }
        if state["plan"].is_null() { println!("{n} {name}: NO WAY"); continue; }
        for _ in 0..number(&state["b"]["budget"]) { game.key("h").unwrap(); }
        let how = play(&mut game);
        println!("{n} {name}: {how} stars {} par {} moves {} asleep {} opened in {took:?}, trains {}", game.state()["won"], state["par"], game.state()["moves"], state["plan"]["asleep"], state["b"]["trains"].as_array().unwrap().len());
    }
}

fn lay_all(game: &mut Player) {
    for _ in 0..number(&game.state()["b"]["budget"]) { game.key("h").unwrap(); }
}
fn in_parts(levels: std::ops::RangeInclusive<i64>, check: fn(i64)) {
    std::thread::scope(|scope| {
        for part in 0..4 {
            let levels = levels.clone();
            scope.spawn(move || levels.filter(|n| n % 4 == part).for_each(check));
        }
    });
}

#[test]
fn every_level_can_be_won_with_three_stars_by_an_unhurried_hand() {
    in_parts(1..=HAND, |n| {
        let mut game = at_level(n).unwrap();
        let state = game.state();
        assert_eq!(state["b"]["bad"], "", "level {n}");
        assert!(!state["plan"].is_null(), "level {n} can't be solved");
        lay_all(&mut game);
        assert_eq!(play(&mut game), "won", "level {n}");
        assert_eq!(number(&game.state()["won"]), 3, "level {n}");
        assert_eq!(number(&game.state()["trek"]["reached"]), n + 1);
    });
}

#[test]
fn made_levels_can_be_won_too() {
    in_parts(HAND + 1..=HAND + 40, |n| {
        let mut game = at_level(n).unwrap();
        lay_all(&mut game);
        assert_eq!(play(&mut game), "won", "level {n}");
        assert_eq!(number(&game.state()["won"]), 3, "level {n}");
    });
}

/// Letting the trains go without a thought wins little, and takes nothing away.
#[test]
fn careless_play_seldom_wins_and_costs_nothing() {
    let mut won = Vec::new();
    for n in 1..=HAND {
        let mut game = at_level(n).unwrap();
        let before = game.state()["b"].clone();
        press_spot(&mut game, "depart");
        for _ in 0..200 * 30 {
            game.frame(0.04).unwrap(); common::moment(&game);
            if game.state()["run"].is_null() { break; }
        }
        let state = game.state();
        assert!(state["run"].is_null(), "level {n} never ends");
        if state["trek"]["screen"] == "end" { won.push(n); } else { assert_eq!((&state["b"], number(&state["bumps"])), (&before, 1), "level {n}"); }
    }
    assert!(won.len() <= 5, "won without a thought: {won:?}");
}

/// Where a square of the board is on the view.
fn seen(game: &Player, x: f64, z: f64) -> (f64, f64) {
    let state = game.state();
    let at = |k: &str| state[k].as_f64().unwrap();
    (0.5 + (x + 0.5 - at("cx")) / at("zoom"), 0.8 + (z + 0.5 - at("cz")) * 0.7071 / at("zoom"))
}
fn draw_through(game: &mut Player, squares: &[(f64, f64)]) {
    for (i, s) in squares.iter().enumerate() {
        let (x, y) = seen(game, s.0, s.1);
        if i == 0 { game.pointer(PointerPhase::Down, x as f32, y as f32).unwrap(); } else { game.pointer(PointerPhase::Move, x as f32, y as f32).unwrap(); }
    }
    let last = squares[squares.len() - 1];
    let (x, y) = seen(game, last.0, last.1);
    game.pointer(PointerPhase::Up, x as f32, y as f32).unwrap();
}

#[test]
fn track_is_drawn_with_a_finger_in_one_step_to_undo() {
    let mut game = at_level(2).unwrap();
    let before = game.state()["b"].clone();
    // From the end of the track, round the bend to the other end
    draw_through(&mut game, &[(1.0, 5.0), (1.0, 4.0), (2.0, 4.0), (3.0, 4.0), (4.0, 4.0), (4.0, 3.0)]);
    let drawn = game.state();
    assert_eq!(number(&drawn["b"]["budget"]), 4);
    game.undo().unwrap();
    assert_eq!(game.state()["b"], before);
    draw_through(&mut game, &[(1.0, 5.0), (1.0, 4.0), (2.0, 4.0), (3.0, 4.0), (4.0, 4.0), (4.0, 3.0)]);
    assert_eq!(play(&mut game), "won");
    assert_eq!(number(&game.state()["won"]), 3);
}

#[test]
fn a_track_is_laid_with_the_keys_and_is_still_there_when_the_game_opens_again() {
    let mut game = at_level(1).unwrap();
    // The two squares in the middle of the way, which the cursor begins beside
    for key in ["ArrowLeft", "Enter", "ArrowUp", "Enter"] { game.key(key).unwrap(); }
    let kept = game.save();
    let mut again = open("goo-train", 0, 5).unwrap();
    assert!(again.restore(&kept).unwrap());
    assert_eq!(again.state()["b"], game.state()["b"]);
    assert_eq!(play(&mut again), "won");
    // Reset goes back to the start of a level, not of the game
    press_spot(&mut again, "on");
    let began = again.state();
    again.key("h").unwrap();
    again.reset().unwrap();
    assert_eq!((&again.state()["trek"]["level"], &again.state()["trek"]["stars"]), (&began["trek"]["level"], &began["trek"]["stars"]));
}

#[test]
fn points_dont_turn_under_a_train_and_a_wrong_station_sends_it_back() {
    let mut game = at_level(3).unwrap();
    let q = game.spots().iter().find(|s| s.id.starts_with('q') && s.id != "quick").unwrap().id.clone();
    // Turned the wrong way before they go, the first train comes to the other's station
    press_spot(&mut game, &q);
    press_spot(&mut game, "depart");
    let mut held = false;
    for _ in 0..400 {
        game.frame(0.04).unwrap(); common::moment(&game);
        let state = game.state();
        if state["run"].is_null() { break; }
        if state["run"]["bump"].is_null() && number(&state["run"]["trains"][0]["q"]) == q[1..].parse::<i64>().unwrap() && state["run"]["trains"][0]["st"] == "on" {
            press_spot(&mut game, &q);
            held = true;
            assert_eq!(number(&game.state()["run"]["turns"]), 0);
        }
    }
    assert!(held);
    assert!(game.state()["note"].as_str().unwrap().starts_with("Wrong station"));
}

#[test]
fn a_tap_on_track_thats_there_lays_nothing_unless_other_track_leads_to_it() {
    let mut game = at_level(6).unwrap();
    draw_through(&mut game, &[(3.0, 3.0)]);
    assert!(!game.can_undo(), "a stray tap used a piece");
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins_from("goo-train", |state| !state["run"].is_null() && state["run"]["home"].as_f64() == Some(state["run"]["trains"].as_array().map_or(0, Vec::len) as f64), || {
        let mut game = at_level(2).unwrap();
        lay_all(&mut game);
        assert_eq!(play(&mut game), "won");
    });
}
