//! Every game in the site's game-data, checked the same way: it opens at every level, draws, takes any input without its
//! script stopping, can be undone, and carries on from where it was saved.

mod common;
use std::collections::HashSet;
use common::{games, many, open, spot_at};
use fabric_engine_web::{Item, Player, PointerPhase, Random};

/// Presses, drags, and keys at random places, as someone who doesn't know the rules would, with everything drawn.
fn play_wildly(player: &mut Player, random: &mut Random, steps: usize) -> Result<(), String> {
    press_wildly(player, random, steps, true).map(|_| ())
}

/// The same, for a check of the rules alone when nothing is `drawn`, which takes most of the time. It gives what was drawn last.
fn press_wildly(player: &mut Player, random: &mut Random, steps: usize, drawn: bool) -> Result<Vec<Item>, String> {
    let mut last = Vec::new();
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
                    if drawn { player.items(false)?; }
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
        if drawn { last = player.items(true)?; }
        player.status()?;
    }
    Ok(last)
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

/// Every game that tells a story is played on after its first one, as the first match of a cup is.
#[test]
fn a_game_goes_on_after_its_first_story() {
    let told: Vec<_> = games().into_iter().filter(|(id, _)| common::content_of(id)["tale"].is_object()).collect();
    let went = many(told.len(), |i| {
        let id = &told[i].0;
        let play = || -> Result<bool, String> {
            let mut player = open(id, 0, 3)?;
            let mut random = Random::new(3);
            let talking = |player: &Player| player.spots().iter().any(|spot| spot.id == "skip") && player.state()["talk"].as_array().is_some_and(|talk| !talk.is_empty());
            let mut heard = false;
            // To the story, and then on for 20 seconds
            let mut left = 40;
            while left > 0 {
                left -= 1;
                if talking(&player) {
                    if !heard { left = 40; }
                    heard = true;
                    player.act(&serde_json::json!(["spot", "skip"]))?;
                    continue;
                }
                // (A cup's story is behind its button, and its first match)
                if !heard && let Some(way) = ["cup", "stop1"].iter().find(|id| player.spots().iter().any(|spot| spot.id == **id)) {
                    player.act(&serde_json::json!(["spot", way]))?;
                    continue;
                }
                let all: Vec<usize> = (0..player.spots().len()).filter(|i| !["hold", "menu", "map", "close", "solo", "two"].contains(&player.spots()[*i].id.as_str())).collect();
                let (x, y) = if all.is_empty() || random.below(4) == 0 { (random.part() as f32, random.part() as f32 * player.height()) } else { spot_at(&player, all[random.below(all.len())]) };
                player.pointer(PointerPhase::Down, x, y)?;
                player.pointer(PointerPhase::Up, x, y)?;
                for _ in 0..10 { player.frame(0.05)?; }
                if left % 5 == 0 { player.items(true)?; }
            }
            Ok(heard)
        };
        play().map_err(|error| format!("{id}: {error}"))
    });
    let failed: Vec<_> = went.iter().filter_map(|one| one.as_ref().err().cloned()).collect();
    assert!(failed.is_empty(), "{}", failed.join("\n"));
    let silent: Vec<_> = told.iter().zip(&went).filter(|(_, heard)| **heard == Ok(false)).map(|(game, _)| &game.0).collect();
    println!("{} games tell a story, and these didn't yet: {silent:?}", told.len());
    // (One game by itself may tell none)
    assert!(silent.len() * 4 < told.len() || std::env::var("GAME").is_ok(), "{silent:?}");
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
        let drawn = press_wildly(&mut player, &mut random, 5, true)?;
        let drawn = format!("{drawn:?} {:?}", player.scene());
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
        press_wildly(&mut player, &mut Random::new(9), 60, false)?;
        player.reset()?;
        if (stages || player.state() == start) && !player.can_undo() { Ok(()) } else { Err(String::from("Reset didn't go back to the start")) }
    });
}

#[test]
fn a_saved_game_carries_on_as_it_was() {
    each_game(|id, level| {
        let mut player = open(id, level, 5)?;
        press_wildly(&mut player, &mut Random::new(5), 40, false)?;
        // (Opening a save draws it, and a few games note down what they drew)
        player.items(false)?;
        let saved = player.save();
        let mut again = open(id, level, 5)?;
        if !again.restore(&saved)? {
            return Err(String::from("It wouldn't open what it saved"));
        }
        if again.state() != player.state() {
            return Err(String::from("It came back changed"));
        }
        press_wildly(&mut again, &mut Random::new(6), 40, false)?;
        if open(id, level, 6)?.restore(&saved)? { Err(String::from("It took another puzzle's save")) } else { Ok(()) }
    });
}

/// The slowest of a few things, in thousandths of a second of processor time, and which it was.
#[derive(Default)]
struct Slowest { all: Vec<(f64, String)> }

impl Slowest {
    fn time<T>(&mut self, what: impl std::fmt::Display, run: impl FnOnce() -> T) -> T {
        let began = common::worked();
        let given = run();
        self.all.push(((common::worked() - began).as_secs_f64() * 1000.0, what.to_string()));
        given
    }
    fn worst(&self) -> (f64, &str) {
        self.all.iter().max_by(|a, b| a.0.total_cmp(&b.0)).map_or((0.0, "-"), |(took, what)| (*took, what))
    }
    fn usual(&self) -> f64 { self.all.iter().map(|(took, _)| took).sum::<f64>() / self.all.len().max(1) as f64 }
}

/// Opening a game, going to later levels of its own, and its demo's frames, each with the longest wait there is.
fn waits(id: &str, levels: usize) -> [Slowest; 3] {
    use serde_json::json;
    let [mut opens, mut goes, mut frames] = [Slowest::default(), Slowest::default(), Slowest::default()];
    for level in 0..levels {
        for seed in [1, 2, 3, 20_811, 20_812] { opens.time(format_args!("level {level} seed {seed}"), || open(id, level, seed).unwrap()); }
    }
    let data: serde_json::Value = serde_json::from_str(&common::read(id, "game.json")).unwrap();
    let game = open(id, 0, 1).unwrap();
    let first = game.levels_by_hand() + 1;
    let numbers: Vec<u64> = (0..12).chain((12..200).step_by(9)).collect();
    if !data["recipe"].is_null() {
        for n in &numbers { goes.time(format_args!("made {}", first + n), || game.made_level(first + n).ok()); }
    }
    let start = game.state();
    if start["trek"]["reached"].is_number() {
        let mut go = |spot: &str, n: u64, day: u64| {
            let mut game = open(id, 0, 1).unwrap();
            game.set_today(day as i64);
            let mut set = json!({ "trek": common::map_of(n as i64, 0) });
            if start["talk"].is_array() { set["talk"] = json!([]); }
            game.act(&json!(["set", set])).unwrap();
            let Some((x, y)) = game.spots().iter().find(|s| s.id == spot).map(|s| s.middle()) else { return };
            game.pointer(PointerPhase::Down, x, y).unwrap();
            goes.time(format_args!("{spot} {}", if spot == "today" { day } else { n }), || { game.pointer(PointerPhase::Up, x, y).unwrap(); game.frame(0.02).unwrap(); });
        };
        for n in (1..60).step_by(3).chain((60..200).step_by(20)) { go("play", n, 20_811); }
        for day in 20_811..20_831 { go("today", 2, day); }
    }
    for stage in [2, 3, 5, 7, 11, 16, 24, 40, 70, 99] {
        let Some((set, button)) = later(id, stage) else { break };
        let mut game = open(id, 0, stage as u64).unwrap();
        if game.act(&json!(["set", set])).is_err() { continue; }
        game.items(false).unwrap();
        let press = match button { "Enter" => json!(["key", "Enter"]), "a cell" => json!(["cell", 0, 0]), spot => json!(["spot", spot]) };
        goes.time(format_args!("stage {stage}"), || game.act(&press).unwrap());
    }
    let mut game = open(id, 0, 1).unwrap();
    game.set_demo(true);
    for frame in 0..2400 {
        frames.time(format_args!("{:.1} s", f64::from(frame) * 0.05), || { game.frame(0.05).unwrap(); game.items(false).unwrap(); let _ = game.scene(); });
    }
    [opens, goes, frames]
}

/// Prints how long a player waits, by the processor's time, with the longest waits first. GAMES=one,two picks some.
#[test]
#[ignore = "It only prints times"]
fn how_long_games_take() {
    let some = std::env::var("GAMES").unwrap_or_default();
    let all: Vec<_> = games().into_iter().filter(|(id, _)| some.is_empty() || some.split(',').any(|one| one == id)).collect();
    let next = std::sync::atomic::AtomicUsize::new(0);
    let done = std::sync::Mutex::new(Vec::new());
    // (Only a few at once, since they slow each other down)
    std::thread::scope(|scope| for _ in 0..4 { scope.spawn(|| while let Some((id, levels)) = all.get(next.fetch_add(1, std::sync::atomic::Ordering::Relaxed)) {
        let Ok(parts) = std::panic::catch_unwind(|| waits(id, *levels)) else { continue };
        let worst = parts.iter().map(|part| part.worst().0).fold(0.0, f64::max);
        let said = ["opens", "goes on", "demo"].iter().zip(&parts).map(|(name, part)| format!("{name} {:.0} ms, at worst {:.0} ({})", part.usual(), part.worst().0, part.worst().1)).collect::<Vec<_>>();
        eprintln!("{id}: {worst:.0} ms");
        done.lock().unwrap().push((worst, format!("{id}: {}", said.join("; "))));
    }); });
    let mut done = done.into_inner().unwrap();
    done.sort_by(|a, b| b.0.total_cmp(&a.0));
    for (_, line) in done { println!("{line}"); }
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

/// Saves made by another version of the games, such as the published one, open in this version and can be played on.
/// OLD is a folder with its game-data: `git archive HEAD webapp/root_files/game-data | tar -x -C /some/folder`, then
/// `OLD=/some/folder/webapp/root_files/game-data cargo test --release --test all -- --ignored saves_of_another`. GAME=id limits it.
#[test]
#[ignore = "Needs the games of another version"]
fn saves_of_another_version_can_be_played_on() {
    let old = std::path::PathBuf::from(std::env::var("OLD").expect("OLD is a folder with another version's game-data"));
    let words = std::fs::read_to_string(old.join("words.txt")).unwrap_or_default();
    each_game(|id, level| {
        let read = |name: &str| std::fs::read_to_string(old.join(id).join(name)).ok();
        let (Some(data), Some(script)) = (read("game.json"), read("script.rhai")) else { return Ok(()) };
        if read("game.json") == Some(common::read(id, "game.json")) && script == common::read(id, "script.rhai") {
            return Ok(());
        }
        let was: serde_json::Value = serde_json::from_str(&data).map_err(|e| e.to_string())?;
        if level >= was["levels"].as_array().map_or(1, |all| all.len().max(1)) {
            return Ok(());
        }
        // (A short run or a puzzle that was begun may start again, but what a game keeps for good may not)
        let kept = was["keep"] == true;
        let guide: serde_json::Value = serde_json::from_str(&read("guide.json").unwrap_or_default()).unwrap_or_default();
        let new = |seed: u64| Player::new(&data, &script, level, seed, &words).map(|mut player| { player.set_today(20_800); player });
        // At the start, after wild play, and at each place its guide shows
        let mut saves = Vec::new();
        for seed in 1..=3 {
            let Ok(mut player) = new(seed) else { return Err(String::from("The old version doesn't open on this engine")) };
            saves.push((seed, "at the start".to_string(), player.save()));
            for more in 1..=2 {
                if play_wildly(&mut player, &mut Random::new(seed), 40).is_err() { break; }
                saves.push((seed, format!("after {} wild steps", more * 40), player.save()));
            }
        }
        if guide["level"].as_u64().unwrap_or(0) == level as u64 {
            let seed = guide["seed"].as_u64().unwrap_or(1);
            let mut player = new(seed)?;
            let preview = serde_json::json!({ "fresh": true, "do": guide["preview"] });
            for (n, step) in guide["steps"].as_array().into_iter().flatten().chain([&preview]).enumerate() {
                if step["fresh"] == true { player = new(seed)?; }
                for part in ["do", "show"] {
                    if step[part].as_array().into_iter().flatten().any(|action| player.act(action).is_err()) { break; }
                    saves.push((seed, format!("at guide step {n}, {part}"), player.save()));
                }
            }
        }
        let mut wrong = Vec::new();
        for (seed, place, saved) in &saves {
            let mut player = open(id, level, *seed)?;
            player.set_today(20_800);
            match player.restore(saved) {
                Ok(true) => if let Err(error) = play_wildly(&mut player, &mut Random::new(*seed), 60) { wrong.push(format!("{place} (seed {seed}): {error}")); },
                Ok(false) if !kept => {}
                Ok(false) => wrong.push(format!("{place} (seed {seed}): it isn't opened, so what was kept is lost")),
                Err(error) => wrong.push(format!("{place} (seed {seed}): {error}")),
            }
        }
        if wrong.is_empty() { Ok(()) } else { Err(format!("{} of {} saves: {}", wrong.len(), saves.len(), wrong.into_iter().take(3).collect::<Vec<_>>().join("; "))) }
    });
}

/// Prints the largest save of every game that keeps one, largest first, with the parts that take the most: from its demo, wild
/// play, and any saves in the folder `SAVES` (`goo-city.json` or `goo-city 2.json`), such as those a bot reached. The site's
/// saves hold 64 KB each. GAME=id limits it.
#[test]
#[ignore = "It only prints sizes"]
fn prints_the_largest_save_of_each_game() {
    let kept: Vec<_> = games().into_iter().filter(|(id, _)| serde_json::from_str::<serde_json::Value>(&common::read(id, "game.json")).unwrap()["keep"] == true).collect();
    let mut all = many(kept.len(), |i| {
        let id = &kept[i].0;
        let mut best = (0, "nothing", String::new());
        let mut look = |from: &'static str, saved: String| if saved.len() > best.0 { best = (saved.len(), from, saved); };
        // (Some demos end in a state no player reaches, such as a railway in full swing, and that's what this is for)
        let mut game = open(id, 0, 5).unwrap();
        game.set_demo(true);
        for frame in 0..12_000 {
            if game.frame(0.05).is_err() { break; }
            if frame % 40 == 0 { let _ = game.items(false); }
            if frame % 400 == 0 { look("its demo", game.save()); }
        }
        let mut random = Random::new(3);
        let mut game = open(id, 0, 3).unwrap();
        for _ in 0..12 {
            if play_wildly(&mut game, &mut random, 40).is_err() { break; }
            look("wild play", game.save());
        }
        for file in std::env::var("SAVES").ok().and_then(|folder| std::fs::read_dir(folder).ok()).into_iter().flatten() {
            let path = file.unwrap().path();
            let name = path.file_stem().unwrap_or_default().to_string_lossy().to_string();
            if name.split(' ').next() == Some(id) { look("a bot", std::fs::read_to_string(&path).unwrap()); }
        }
        let saved: serde_json::Value = serde_json::from_str(&best.2).unwrap();
        let mut parts = Vec::new();
        for (name, part) in saved["state"].as_object().unwrap() {
            parts.push((part.to_string().len(), name.clone()));
            for (inner, part) in part.as_object().into_iter().flatten() { parts.push((part.to_string().len(), format!("{name}.{inner}"))); }
        }
        if saved["start"].is_object() { parts.push((saved["start"].to_string().len(), "(the stage's start)".into())); }
        parts.sort_by(|a, b| b.cmp(a));
        let parts: Vec<_> = parts.iter().take(6).map(|(size, name)| format!("{name} {size}")).collect();
        (best.0, format!("{id:<22} {:>6.1} KB from {:<9} {}", best.0 as f64 / 1024.0, best.1, parts.join(", ")))
    });
    all.sort_by(|a, b| b.cmp(a));
    for (_, line) in all { println!("{line}"); }
}
