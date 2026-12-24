//! Goo Carve: every statue can be told from its numbers without a guess, and bots carve them with taps and with keys alone.

mod common;
use common::{map_of, open, press_spot};
use fabric_engine_web::{Player, PointerPhase, cubes::{Clue, Rows}};
use serde_json::{Value, json};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn list(value: &Value) -> Vec<i64> {
    value.as_array().unwrap().iter().map(|v| v.as_i64().unwrap()).collect()
}

/// At the start of a statue, with everything said already.
fn at(level: i64) -> Player {
    let mut game = open("goo-carve", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": ["start", "hall1", "hall2", "hall3", "end", "wild"], "taught": 2, "trek": map_of(level.max(41), ((level - 1) / 10).min(3)) }));
    press_spot(&mut game, &if level > 40 { "play".to_string() } else { format!("stop{level}") });
    assert_eq!(game.state()["trek"]["level"], level);
    game
}

fn rows(state: &Value) -> (Rows, Vec<Clue>) {
    let size = ["w", "h", "d"].map(|n| state[n].as_u64().unwrap() as usize);
    (Rows::new(size).unwrap(), list(&state["clues"]).into_iter().map(|v| (v >= 0).then_some(((v / 4) as u8, (v % 4) as u8))).collect())
}
/// All that can be told now from the numbers and what's on the board: 0 for a cube that goes, 2 for one that stays.
fn told(state: &Value) -> Vec<u8> {
    let (rows, clues) = rows(state);
    let mut cubes: Vec<u8> = list(&state["cubes"]).into_iter().map(|v| v.min(2) as u8).collect();
    rows.reason(&clues, &mut cubes);
    cubes
}
fn rest(game: &mut Player) {
    for _ in 0..200 {
        game.frame(0.05).unwrap(); common::moment(&game);
        if game.state()["falls"].as_array().unwrap().is_empty() { return; }
    }
    panic!("rows never stop falling");
}

#[test]
fn every_statue_can_be_told_from_its_numbers() {
    let (mut few, mut kinds) = (0, std::collections::BTreeMap::new());
    for level in 1..=140 {
        let state = at(level).state();
        let (rows, clues) = rows(&state);
        assert!(rows.solves(&clues), "statue {level} needs a guess");
        few += usize::from(clues.iter().flatten().count() < clues.len());
        let answer = told(&state);
        let much = answer.iter().filter(|v| **v == 2).count();
        assert!(much * 10 > answer.len() && much < answer.len(), "statue {level} keeps {much} of {}", answer.len());
        // (Many shapes, not a few over and over)
        *kinds.entry(answer).or_insert(0) += 1;
    }
    assert!(few > 120, "only {few} leave out numbers that aren't needed");
    assert!(kinds.len() > 125, "only {} different statues", kinds.len());
}

/// Taps what the block shows, from all around and with its layers peeled, wherever `wants` says so.
fn carve(game: &mut Player, mut wants: impl FnMut(usize, &Value) -> bool) -> bool {
    for round in 0..14 {
        for (yaw, pitch) in [(-30.0, 25.0), (60.0, 25.0), (150.0, -30.0), (240.0, -30.0), (0.0, 80.0), (0.0, -80.0)] {
            for peel in 0..if round > 1 { 7 } else { 1 } {
                set(game, json!({ "yaw": yaw, "pitch": pitch, "push": [0.0, 0.0], "peel": { "side": 2, "out": 1, "n": 0 } }));
                for _ in 0..peel { game.key("e").unwrap(); game.key_up("e"); }
                for row in 0..30 {
                    for col in 0..28 {
                        let (x, y) = (0.02 + col as f32 * 0.0355, 0.16 + row as f32 * 0.0345);
                        game.pointer(PointerPhase::Down, x, y).unwrap();
                        let state = game.state();
                        let aim = state["aim"]["at"].as_u64();
                        if aim.is_some_and(|c| wants(c as usize, &state)) {
                            game.pointer(PointerPhase::Up, x, y).unwrap();
                            rest(game);
                            if game.state()["phase"] != "carve" { return true; }
                        } else {
                            // Slides off, so nothing is chipped
                            let before = state["cubes"].clone();
                            game.pointer(PointerPhase::Move, x + 0.03, y).unwrap();
                            game.pointer(PointerPhase::Up, x + 0.03, y).unwrap();
                            assert_eq!(game.state()["cubes"], before);
                            set(game, json!({ "yaw": yaw, "pitch": pitch, "push": [0.0, 0.0] }));
                        }
                    }
                }
            }
        }
    }
    false
}

fn each(levels: &[i64], check: impl Fn(i64) + Sync) {
    let next = std::sync::atomic::AtomicUsize::new(0);
    std::thread::scope(|scope| for _ in 0..4 {
        scope.spawn(|| while let Some(level) = levels.get(next.fetch_add(1, std::sync::atomic::Ordering::Relaxed)) { check(*level); });
    });
}

#[test]
fn a_bot_that_reasons_carves_with_taps_and_makes_no_mistake() {
    each(&[1, 3, 8, 12, 18, 23, 45], |level| {
        let mut game = at(level);
        let (mut seen, mut known) = (Value::Null, Vec::new());
        assert!(carve(&mut game, |c, state| {
            if state["cubes"] != seen { known = told(state); seen = state["cubes"].clone(); }
            known[c] == 0
        }), "statue {level} was never finished");
        assert_eq!(game.state()["wrong"], 0, "statue {level}");
        assert_eq!(game.state()["trek"]["stars"][level as usize - 1], 3);
        assert_eq!(game.state()["trek"]["reached"], level.max(41).max(level + 1));
    });
}

#[test]
fn careless_chipping_costs_stars_and_still_gets_there() {
    each(&[2, 8, 14, 47], |level| {
        let mut game = at(level);
        // Taps every block that isn't known to belong
        assert!(carve(&mut game, |c, state| state["cubes"][c] == 1), "statue {level} was never finished");
        let state = game.state();
        assert!(state["wrong"].as_i64().unwrap() > 1);
        assert_eq!(state["trek"]["stars"][level as usize - 1], 1);
    });
}

#[test]
fn hints_are_true_and_always_get_there() {
    each(&(1..=40).chain([44, 58, 73]).collect::<Vec<_>>(), |level| {
        let mut game = at(level);
        for asked in 0.. {
            assert!(asked < 400, "statue {level}: hints never get there");
            press_spot(&mut game, "hint");
            let state = game.state();
            assert!(!state["help"].is_null(), "statue {level} has no hint");
            press_spot(&mut game, "do");
            rest(&mut game);
            if game.state()["phase"] != "carve" { break; }
        }
        assert_eq!(game.state()["wrong"], 0, "statue {level}");
        for _ in 0..120 { game.frame(0.05).unwrap(); common::moment(&game); }
        assert_eq!(game.state()["phase"], "done");
    });
}

#[test]
fn a_pin_in_the_wrong_place_is_pointed_out() {
    let mut game = at(3);
    let waste = told(&game.state()).iter().position(|v| *v == 0).unwrap();
    let mut cubes = list(&game.state()["cubes"]);
    cubes[waste] = 2;
    set(&mut game, json!({ "cubes": cubes }));
    press_spot(&mut game, "hint");
    assert_eq!(game.state()["help"]["gone"], json!([waste]));
    press_spot(&mut game, "do");
    assert_eq!(game.state()["cubes"][waste], 1);
    assert_eq!(game.state()["asked"], 0);
}

#[test]
fn keys_alone_can_carve_a_statue() {
    let mut game = at(1);
    let mut luck = 11u64;
    for _ in 0..3000 {
        let state = game.state();
        if state["phase"] != "carve" { break; }
        let on = state["cursor"]["at"].as_u64().map(|c| c as usize);
        if on.is_some_and(|c| state["cubes"][c] == 1 && told(&state)[c] == 0) {
            game.key(" ").unwrap();
            rest(&mut game);
            continue;
        }
        luck = luck.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        game.key(["ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"][(luck >> 60) as usize % 4]).unwrap();
    }
    assert_eq!(game.state()["phase"], "alive");
    assert_eq!(game.state()["wrong"], 0);
}

#[test]
fn a_finger_that_rests_uses_the_other_tool() {
    let mut game = at(2);
    game.pointer(PointerPhase::Down, 0.45, 0.7).unwrap();
    let on = game.state()["aim"]["at"].as_u64().unwrap() as usize;
    for _ in 0..12 { game.frame(0.05).unwrap(); common::moment(&game); }
    assert_eq!(game.state()["cubes"][on], 2);
    game.pointer(PointerPhase::Up, 0.45, 0.7).unwrap();
    assert_eq!(game.state()["cubes"][on], 2);
    // The hammer does nothing to it
    game.pointer(PointerPhase::Down, 0.45, 0.7).unwrap();
    game.pointer(PointerPhase::Up, 0.45, 0.7).unwrap();
    assert_eq!((game.state()["cubes"][on].clone(), game.state()["wrong"].clone()), (json!(2), json!(0)));
}

#[test]
fn a_statue_goes_on_after_it_is_opened_again() {
    let mut game = at(12);
    press_spot(&mut game, "hint");
    press_spot(&mut game, "do");
    rest(&mut game);
    let mut again = open("goo-carve", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state()["cubes"], game.state()["cubes"]);
    again.items(false).unwrap();
    press_spot(&mut again, "hint");
    assert!(!again.state()["help"].is_null());
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-carve", || {
        let mut game = at(1);
        while game.state()["phase"] == "carve" {
            press_spot(&mut game, "hint");
            press_spot(&mut game, "do");
            rest(&mut game);
        }
    });
}
