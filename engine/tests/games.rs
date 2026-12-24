//! Every game in the site's game-data, checked the same way: it opens at every level, draws, takes any input without its
//! script stopping, can be undone, and carries on from where it was saved.

mod common;
use std::collections::HashSet;
use common::{games, many, open, spot_at};
use fabric_engine_web::{Player, PointerPhase, Random};

/// Presses, drags, and keys at random places, as someone who doesn't know the rules would.
fn play_wildly(player: &mut Player, random: &mut Random, steps: usize) -> Result<(), String> {
    let keys = ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", "Enter", " ", "f", "1", "5", "a", "e", "s", "Backspace", "z"];
    for _ in 0..steps {
        let place = |random: &mut Random| {
            // Mostly on something that can be pressed.
            if !player.spots().is_empty() && random.below(3) > 0 { spot_at(player, random.below(player.spots().len())) } else { (random.part() as f32, random.part() as f32 * player.height()) }
        };
        let (from, to) = (place(random), place(random));
        match random.below(8) {
            0..=3 => {
                player.pointer(PointerPhase::Down, from.0, from.1)?;
                player.pointer(PointerPhase::Up, from.0, from.1)?;
            }
            4 | 5 => {
                player.pointer(PointerPhase::Down, from.0, from.1)?;
                for part in 1..=4 {
                    let t = part as f32 / 4.0;
                    player.pointer(PointerPhase::Move, from.0 + (to.0 - from.0) * t, from.1 + (to.1 - from.1) * t)?;
                    player.items(false)?;
                }
                player.pointer(PointerPhase::Up, to.0, to.1)?;
            }
            6 => {
                let key = keys[random.below(keys.len())];
                player.key(key)?;
                player.describe()?;
                player.key_up(key);
            }
            _ => {
                player.pointer(PointerPhase::Long, from.0, from.1)?;
            }
        }
        for _ in 0..3 {
            player.frame(0.03)?;
        }
        player.items(true)?;
        player.status()?;
    }
    Ok(())
}

/// Checks every level of every game, as many at once as there are processors.
fn each_game(check: impl Fn(&str, usize) -> Result<(), String> + Sync) {
    let all: Vec<_> = games().into_iter().flat_map(|(id, levels)| (0..levels).map(move |level| (id.clone(), level))).collect();
    let failed = many(all.len(), |i| {
        let (id, level) = &all[i];
        check(id, *level).err().map(|error| format!("{id}, level {level}: {error}"))
    });
    let failed: Vec<_> = failed.into_iter().flatten().collect();
    assert!(failed.is_empty(), "\n{}", failed.join("\n"));
}

#[test]
fn every_game_opens_and_draws_at_every_level() {
    each_game(|id, level| {
        for seed in [20261222, 20261223, 20270101, 7, 123_456_789] {
            let mut player = open(id, level, seed)?;
            if player.items(false)?.is_empty() && player.scene().is_none() {
                return Err(String::from("It draws nothing"));
            }
            if player.is_finished() {
                return Err(String::from("It's over before it starts"));
            }
        }
        Ok(())
    });
}

// (Wherever a game opens, such as on its map, and not only in the middle of play)
#[test]
fn a_tap_on_what_somebody_says_goes_on() {
    each_game(|id, level| {
        let data: serde_json::Value = serde_json::from_str(&common::read(id, "game.json")).map_err(|e| e.to_string())?;
        let mut player = open(id, level, 1)?;
        let Some(who) = data["content"]["people"].as_object().and_then(|all| all.keys().next()) else { return Ok(()) };
        if player.state()["talk"].is_null() || player.state()["said"].is_null() {
            return Ok(());
        }
        for by_key in [false, true] {
            player.act(&serde_json::json!(["set", { "talk": [[who, "One."], [who, "Two."]], "said": 0 }]))?;
            // (Lost in the Goo Lands opens on a chapter's card, and nobody talks behind it)
            if player.state()["card"].as_str().is_some_and(|card| !card.is_empty()) {
                player.act(&serde_json::json!(["set", { "card": "" }]))?;
            }
            for line in 1..=2 {
                for _ in 0..30 {
                    player.frame(0.05)?;
                }
                if by_key {
                    player.key("Enter")?;
                    player.key_up("Enter");
                } else {
                    let y = player.height() - 0.32;
                    player.pointer(PointerPhase::Down, 0.5, y)?;
                    player.pointer(PointerPhase::Up, 0.5, y)?;
                }
                let state = player.state();
                let gone = state["talk"].as_array().is_none_or(Vec::is_empty);
                if if line == 1 { gone || state["said"] != 1 } else { !gone } {
                    return Err(format!("{} line {line} stays: said {}, talk {}", if by_key { "with a key," } else { "with a tap," }, state["said"], state["talk"]));
                }
            }
        }
        Ok(())
    });
}

// (In play, a level maker that stops with an error quietly gives an earlier level again, so only this shows it)
#[test]
fn every_level_maker_makes_its_levels() {
    each_game(|id, level| {
        let data: serde_json::Value = serde_json::from_str(&common::read(id, "game.json")).map_err(|e| e.to_string())?;
        if level > 0 || data["recipe"].is_null() {
            return Ok(());
        }
        let player = open(id, 0, 1)?;
        let first = player.levels_by_hand() + 1;
        for number in [first, first + 1, first + 4, first + 11, first + 40] {
            player.made_level(number)?;
        }
        Ok(())
    });
}

#[test]
fn the_same_seed_gives_the_same_game() {
    each_game(|id, level| {
        let (a, b) = (open(id, level, 42)?, open(id, level, 42)?);
        if a.state() == b.state() { Ok(()) } else { Err(String::from("It opened differently the second time")) }
    });
}

/// Goes on for 250 steps, and looks now and then for a place or size that isn't a number: it draws nothing, or everything,
/// depending on the device.
fn stands_any_input(id: &str, level: usize, seed: u64) -> Result<(), String> {
    let (mut player, mut random) = (open(id, level, seed)?, Random::new(seed));
    for turn in 0..50 {
        play_wildly(&mut player, &mut random, 5)?;
        let drawn = format!("{:?} {:?}", player.items(true)?, player.scene());
        for wrong in ["NaN", "inf"] {
            if let Some(at) = drawn.find(wrong) {
                let from = drawn[..at].rfind("{").unwrap_or(0).saturating_sub(40);
                return Err(format!("seed {seed}, turn {turn} draws {wrong}: {}", &drawn[from..(at + 40).min(drawn.len())]));
            }
        }
    }
    Ok(())
}

/// Every game is played three times, and one with several levels at least once at each.
#[test]
fn no_input_stops_a_games_script_or_draws_what_isnt_a_number() {
    let levels: std::collections::HashMap<_, _> = games().into_iter().collect();
    each_game(|id, level| (level..levels[id].max(3)).step_by(levels[id]).try_for_each(|n| stands_any_input(id, level, n as u64 + 1)));
}

/// `cargo test --test games -- --ignored no_input` after a change to the engine's input or drawing.
#[test]
#[ignore = "Long: every level of every game three times"]
fn no_input_stops_any_level_of_a_games_script() {
    each_game(|id, level| (1..4).try_for_each(|seed| stands_any_input(id, level, seed)));
}

#[test]
fn undoing_every_step_goes_back_to_the_start() {
    each_game(|id, level| {
        let mut player = open(id, level, 9)?;
        if !player.data().undo {
            return Ok(());
        }
        // (A game with stages goes back to where its stage began, not to its very start. A map of levels, trek, is one with stages)
        let script = common::read(id, "script.rhai");
        let stages = script.contains("\"fresh\"") || script.contains("trek_spot(");
        let start = player.state();
        play_wildly(&mut player, &mut Random::new(9), 60)?;
        player.reset()?;
        if (stages || player.state() == start) && !player.can_undo() { Ok(()) } else { Err(String::from("Reset didn't go back to the start")) }
    });
}

#[test]
fn a_saved_game_carries_on_as_it_was() {
    each_game(|id, level| {
        let mut player = open(id, level, 5)?;
        play_wildly(&mut player, &mut Random::new(5), 40)?;
        let saved = player.save();
        let mut again = open(id, level, 5)?;
        if !again.restore(&saved)? {
            return Err(String::from("It wouldn't open what it saved"));
        }
        if again.state() != player.state() {
            return Err(String::from("It came back changed"));
        }
        play_wildly(&mut again, &mut Random::new(6), 40)?;
        if open(id, level, 6)?.restore(&saved)? { Err(String::from("It took another puzzle's save")) } else { Ok(()) }
    });
}

/// `cargo test --release -- --ignored --nocapture how_long` prints each game's slowest opening and drawing.
#[test]
#[ignore = "It only prints times"]
fn how_long_games_take() {
    for (id, levels) in games() {
        let (mut open_time, mut draw_time) = (std::time::Duration::ZERO, std::time::Duration::ZERO);
        for level in 0..levels {
            for seed in 1..6 {
                let began = std::time::Instant::now();
                let mut player = open(&id, level, seed).unwrap();
                open_time = open_time.max(began.elapsed());
                play_wildly(&mut player, &mut Random::new(seed), 30).unwrap();
                let began = std::time::Instant::now();
                player.items(true).unwrap();
                draw_time = draw_time.max(began.elapsed());
            }
        }
        println!("{id}: opens in {open_time:.1?}, draws in {draw_time:.1?}");
    }
}

/// Whatever can be pressed can be reached with only a controller's stick, A, and the button that goes between the board
/// and its buttons.
#[test]
fn everything_can_be_reached_without_a_pointer() {
    each_game(|id, level| {
        if level > 0 {
            return Ok(());
        }
        let start = open(id, 0, 3)?;
        let wanted: HashSet<String> = start.spots().iter().map(|spot| spot.id.clone()).collect();
        let mut reached = HashSet::new();
        for jump in [false, true] {
            let mut game = open(id, 0, 3)?;
            if jump { game.key("Jump").unwrap(); }
            let mut turn = 7_u32;
            for _ in 0..3000 {
                if reached.is_superset(&wanted) { break; }
                turn = turn.wrapping_mul(1_103_515_245).wrapping_add(12345);
                let key = ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight"][(turn >> 16) as usize % 4];
                game.key(key).unwrap();
                game.key_up(key);
                reached.extend(game.focused_spot());
            }
        }
        let missed: Vec<_> = wanted.difference(&reached).collect();
        if missed.is_empty() { Ok(()) } else { Err(format!("{missed:?}")) }
    });
}

/// Games that keep their own stage, with what opens a later one: something set as if the one before was just won, and
/// the button, key, or place that goes on.
fn later(id: &str, stage: i64) -> Option<(serde_json::Value, &'static str)> {
    use serde_json::json;
    let won = |key: &str, n: i64| json!({ key: n, "phase": "won", "wait": 0.0 });
    Some(match id {
        "goo-knight" => (json!({ "stage": stage - 1, "phase": "won", "talk": [] }), "go"),
        "goo-tower" | "goo-multiplier" => (json!({ "stage": stage - 1, "phase": "won" }), "Enter"),
        "goo-match" => (json!({ "stage": stage - 1, "phase": "won", "gift": "hammer" }), "a cell"),
        "pull-the-goo" => (json!({ "room": stage - 2, "phase": "won" }), "next"),
        "goo-survivor" => (won("night", stage - 1), "go"),
        "goo-vacuum" | "goo-screw" => (won("stage", stage - 1), "on"),
        "goo-siege" => (json!({ "stage": stage - 1, "phase": "won", "wait": 0.0, "talk": [] }), "on"),
        "goo-factory" => (won("stage", stage - 1), "next"),
        "goo-escape" | "goo-rescue" => (json!({ "level": stage - 1, "phase": "lost", "wait": 0.0 }), "again"),
        "goo-excavator" => (json!({ "site": stage - 1, "phase": "won", "wait": 0.0, "talk": [] }), "on"),
        "goo-harvest" => (won("farm", stage - 1), "on"),
        "goo-bridge" => (won("race", stage - 1), "on"),
        "goo-sky-guard" => (won("wave", stage - 1), "on"),
        "goo-outpost" => (json!({ "day": stage - 1, "phase": "won", "wait": 0.0, "talk": [] }), "on"),
        "goo-evolution" => (json!({ "road": stage - 1, "phase": "won", "wait": 0.0, "choice": ["shell"], "talk": [] }), "t0"),
        "goo-miner" => (json!({ "mine": stage, "pick": 3, "phase": "shop" }), "on"),
        _ => return None,
    })
}

#[test]
fn later_stages_take_any_input_too() {
    each_game(|id, level| {
        if level > 0 || later(id, 2).is_none() {
            return Ok(());
        }
        for stage in [2, 7, 24, 99] {
            let (set, button) = later(id, stage).unwrap();
            let mut player = open(id, 0, stage as u64)?;
            let place = |error: String| format!("stage {stage}: {error}");
            player.act(&serde_json::json!(["set", set])).map_err(place)?;
            player.items(false).map_err(place)?;
            let press = match button { "Enter" => serde_json::json!(["key", "Enter"]), "a cell" => serde_json::json!(["cell", 0, 0]), spot => serde_json::json!(["spot", spot]) };
            player.act(&press).map_err(place)?;
            play_wildly(&mut player, &mut Random::new(stage as u64), 150).map_err(place)?;
        }
        Ok(())
    });
}

/// Reset is for the stage being played: what was won before it stays, also after the game was closed and opened again.
#[test]
fn reset_never_takes_earlier_stages_away() {
    let mut game = open("goo-knight", 0, 3).unwrap();
    game.act(&serde_json::json!(["set", { "stage": 4, "stars": [3, 2, 3, 1], "phase": "won", "talk": [] }])).unwrap();
    common::press_spot(&mut game, "go");
    let began = game.state();
    assert_eq!(began["stage"], 5);
    game.act(&serde_json::json!(["set", { "hero": 999 }])).unwrap();
    game.reset().unwrap();
    assert_eq!(game.state(), began);
    // What an earlier version saved has no beginning of its stage in it
    for old in [false, true] {
        let mut saved: serde_json::Value = serde_json::from_str(&game.save()).unwrap();
        if old { saved.as_object_mut().unwrap().remove("start"); }
        let mut again = open("goo-knight", 0, 3).unwrap();
        assert!(again.restore(&saved.to_string()).unwrap());
        again.reset().unwrap();
        assert_eq!(again.state()["stage"], 5);
    }
}
