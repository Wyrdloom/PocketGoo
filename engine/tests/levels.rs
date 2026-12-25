//! Levels the games make for themselves: each can be won the way its maker meant, and careless play still can't win it.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::Value;

/// The levels a game makes after the ones made by hand, all at once on every processor.
fn made(id: &'static str, count: u64, check: impl Fn(u64, &Value, &mut Player) + Sync) {
    made_one_in(1, id, count, check);
}

/// The same for some of them, which are the ones whose number can be divided by `some`.
fn made_one_in(some: u64, id: &'static str, count: u64, check: impl Fn(u64, &Value, &mut Player) + Sync) {
    let data: Value = serde_json::from_str(&read(id, "game.json")).unwrap();
    let first = data["recipe"]["first"].as_str().map_or(0, |list| data["content"][list].as_array().unwrap().len() as u64);
    let next = std::sync::atomic::AtomicU64::new(first + 1);
    std::thread::scope(|all| {
        for _ in 0..std::thread::available_parallelism().map_or(4, |n| n.get().min(12)) {
            all.spawn(|| loop {
                let number = next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                if number > first + count { break; }
                if number % some != 0 { continue; }
                let mut game = open(id, 0, 1).unwrap();
                let level = game.made_level(number).unwrap();
                check(number, &level, &mut game);
            });
        }
    });
}

/// A game with levels of its own gives new ones for a long time, hardly any of them alike.
#[test]
fn made_levels_dont_repeat() {
    for id in ["goo-factory", "goo-escape"] {
        let seen = std::sync::Mutex::new(std::collections::HashSet::new());
        made(id, 200, |_, level, _| { seen.lock().unwrap().insert(level.to_string()); });
        assert_eq!(seen.into_inner().unwrap().len(), 200, "{id}");
    }
}

/// Goo Factory's belts, laid square by square with the keys as its answer says.
#[test]
fn goo_factorys_made_levels_can_be_finished() {
    made("goo-factory", 60, |number, level, _| {
        let mut game = open("goo-factory", 0, 1).unwrap();
        game.act(&serde_json::json!(["set", { "stage": number - 1, "phase": "won", "wait": 0.0 }])).unwrap();
        press_spot_of(&mut game, "next");
        let state = game.state();
        assert_eq!((&state["answer"], &state["stage"]), (&level["solution"], &serde_json::json!(number)));
        for path in level["solution"].as_array().unwrap() {
            let cells: Vec<(i64, i64)> = serde_json::from_value(path.clone()).unwrap();
            assert!(cells.windows(2).all(|w| (w[0].0 - w[1].0).abs() + (w[0].1 - w[1].1).abs() == 1), "level {number}: {path}");
            let mut at: (i64, i64) = serde_json::from_value(game.state()["at"].clone()).unwrap();
            let mut to = |game: &mut Player, cell: (i64, i64)| while at != cell {
                let (key, next) = if at.0 < cell.0 { ("ArrowDown", (at.0 + 1, at.1)) } else if at.0 > cell.0 { ("ArrowUp", (at.0 - 1, at.1)) } else if at.1 < cell.1 { ("ArrowRight", (at.0, at.1 + 1)) } else { ("ArrowLeft", (at.0, at.1 - 1)) };
                game.key(key).unwrap();
                game.key_up(key);
                at = next;
            };
            to(&mut game, cells[0]);
            game.key(" ").unwrap();
            for cell in &cells[1..] { to(&mut game, *cell); }
            game.key_up(" ");
        }
        assert_eq!(game.state()["phase"], "run", "level {number}: {}", game.state()["belts"]);
        if number % 60 == 0 {
            let saved = game.save();
            keeps_its_wins("goo-factory", || { moment(&game); run(&mut game, 5.5); });
            game.restore(&saved).unwrap();
        }
        run(&mut game, 5.5);
        let state = game.state();
        assert_eq!((&state["phase"], state["stars"][number as usize - 1].as_i64()), (&Value::from("won"), Some(3)), "level {number}");
    });
}

/// Goo Escape's tunnels, dug from the home up as its answer says, and then one straight down.
#[test]
fn goo_escapes_made_levels_can_be_won_with_every_star() {
    made_one_in(one_in(4), "goo-escape", 60, |number, level, _| {
        let play = |digs: &[Vec<[f64; 2]>]| {
            let mut game = open("goo-escape", 0, 1).unwrap();
            game.act(&serde_json::json!(["set", { "level": number - 1, "phase": "lost", "wait": 0.0 }])).unwrap();
            press_spot_of(&mut game, "again");
            for line in digs {
                let points = line.iter().rev().flat_map(|p| [Value::from(p[0] * 0.05), Value::from(0.2 + p[1] * 0.05)]);
                game.act(&Value::Array([Value::from("pull")].into_iter().chain(points).collect())).ok();
            }
            run_to_end(&mut game, 25.0);
            let state = game.state();
            (state["phase"].as_str().unwrap().to_string(), state["found"].as_array().unwrap().iter().filter(|f| **f == true).count())
        };
        let digs: Vec<Vec<[f64; 2]>> = serde_json::from_value(level["digs"].clone()).unwrap();
        if number % 60 == 0 { keeps_its_wins("goo-escape", || { play(&digs); }); }
        let (ending, stars) = play(&digs);
        println!("level {number}: {ending} {stars}");
        assert!(ending == "won" && stars == 3, "level {number}: {ending} with {stars} stars\n{}", serde_json::to_string_pretty(level).unwrap());
        let (ending, stars) = play(&[vec![digs[0][0], *digs[0].last().unwrap()]]);
        assert!(ending != "won" || stars < 3, "level {number} is as good with a straight tunnel");
    });
}

fn press_spot_of(game: &mut Player, id: &str) {
    game.act(&serde_json::json!(["spot", id])).unwrap();
}

fn run(game: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.05) as usize { game.frame(0.05).unwrap(); moment(game); }
}

/// The same, but once it's over only three seconds more, for what is told and kept then.
fn run_to_end(game: &mut Player, seconds: f32) {
    let mut left = seconds;
    while left > 0.0 {
        run(game, 1.0);
        left -= 1.0;
        if game.state()["phase"] == "won" || game.state()["phase"] == "lost" { left = left.min(3.0); }
    }
}

/// Goo Rescue's lines, drawn as its answer says, and a line that's no help.
#[test]
fn goo_rescues_made_levels_are_won_by_a_shield_and_lost_without() {
    let bad = std::sync::Mutex::new(Vec::new());
    made_one_in(one_in(4), "goo-rescue", 60, |number, level, _| {
        let play = |line: &[[f64; 2]]| {
            let mut game = open("goo-rescue", 0, 1).unwrap();
            game.act(&serde_json::json!(["set", { "level": number - 1, "phase": "lost", "wait": 0.0 }])).unwrap();
            press_spot_of(&mut game, "again");
            let points = line.iter().flat_map(|p| [Value::from(p[0] * 0.05), Value::from(0.2 + p[1] * 0.05)]);
            game.act(&Value::Array([Value::from("pull")].into_iter().chain(points).collect())).unwrap();
            run_to_end(&mut game, 9.0);
            let state = game.state();
            (state["phase"].as_str().unwrap().to_string(), state["by"].to_string(), state["stars"].get(number as usize - 1).and_then(Value::as_i64).unwrap_or(0))
        };
        let line: Vec<[f64; 2]> = serde_json::from_value(level["line"].clone()).unwrap();
        if number % 60 == 0 { keeps_its_wins("goo-rescue", || { play(&line); }); }
        let ended = play(&line);
        if ended.0 != "won" || ended.2 != 3 { bad.lock().unwrap().push(format!("level {number}: {ended:?} {} {} {}\n{}", level["things"], level["line"], level["ink"], level["rows"].as_array().unwrap().iter().map(|r| r.as_str().unwrap()).collect::<Vec<_>>().join("\n"))); }
        let careless = play(&[[15.6, 0.6], [18.4, 0.6]]);
        if careless.0 != "lost" { bad.lock().unwrap().push(format!("level {number} is {} without a shield: {}", careless.0, level["things"])); }
    });
    let bad = bad.into_inner().unwrap();
    assert!(bad.is_empty(), "{} are wrong\n{}", bad.len(), bad.join("\n"));
}

/// Lava that's sent to a spiky goo is put out before the gems come, so there has to be as much water. (Room 308 had less.)
#[test]
fn pull_the_goo_has_water_enough_for_its_lava() {
    made("pull-the-goo", 320, |number, level, _| {
        let rows: Vec<&str> = level["rows"].as_array().unwrap().iter().map(|r| r.as_str().unwrap()).collect();
        let count = |letter: char| rows.iter().flat_map(|r| r.chars()).filter(|c| *c == letter).count();
        if count('E') > 0 && count('w') > 0 { assert!(count('w') >= count('l'), "room {number}\n{}", rows.join("\n")); }
    });
}

/// Pull the Goo's pins, in the order its answer says, and then in the opposite one.
#[test]
fn pull_the_goos_made_rooms_are_won_by_the_right_order_only() {
    let bad = std::sync::Mutex::new(Vec::new());
    made_one_in(one_in(4), "pull-the-goo", 60, |number, level, _| {
        let play = |order: &[usize]| {
            let mut game = open("pull-the-goo", 0, 1).unwrap();
            game.act(&serde_json::json!(["set", { "room": number - 1, "phase": "lost" }])).unwrap();
            press_spot_of(&mut game, "again");
            for pin in order {
                run(&mut game, 5.0);
                if game.state()["phase"] != "play" { break; }
                press_spot_of(&mut game, &format!("pin{pin}"));
            }
            run_to_end(&mut game, 14.0);
            let state = game.state();
            let (saved, gems) = (state["saved"].as_i64().unwrap(), state["gems"].as_i64().unwrap());
            (state["phase"] == "won" && saved * 6 >= gems * 5, format!("{} {} {saved} of {gems}", state["phase"], state["by"]))
        };
        let order: Vec<usize> = serde_json::from_value(level["order"].clone()).unwrap();
        let show = || format!("{} {}\n{}", level["pins"], level["order"], level["rows"].as_array().unwrap().iter().map(|r| r.as_str().unwrap()).collect::<Vec<_>>().join("\n"));
        if number % 60 == 0 { keeps_its_wins_from("pull-the-goo", |state| state["ending"].as_f64().is_some_and(|ending| ending > 0.0), || { play(&order); }); }
        let (well, how) = play(&order);
        if !well { bad.lock().unwrap().push(format!("room {number}: {how} {}", show())); }
        let wrong: Vec<usize> = (0..level["pins"].as_array().unwrap().len()).filter(|p| !order.contains(p)).chain(order.iter().rev().copied()).collect();
        let (well, how) = play(&wrong);
        if well { bad.lock().unwrap().push(format!("room {number} is as good in the wrong order: {how} {}", show())); }
    });
    let bad = bad.into_inner().unwrap();
    assert!(bad.is_empty(), "{} are wrong\n{}", bad.len(), bad.join("\n"));
}

/// The first day that games keep the tries of: 2026-12-24.
const FIRST_DAY: u64 = 20_811;

/// The games with a level maker, each with its data, for those of them that `some` picks.
fn makers(some: impl Fn(&str, &Value) -> bool) -> Vec<(String, Value)> {
    let all = games().into_iter().map(|(id, _)| { let data = serde_json::from_str(&read(&id, "game.json")).unwrap(); (id, data) });
    all.filter(|(id, data): &(String, Value)| data["recipe"].is_object() && some(id, data)).collect()
}

/// At which try a game makes a level, with what its recipe knows of that, or without.
struct Tries<'a> { id: &'a str, data: String, script: String, talks: bool }

impl<'a> Tries<'a> {
    fn new(id: &'a str, data: &Value, known: bool) -> Self {
        let mut data = data.clone();
        if !known {
            data["recipe"].as_object_mut().unwrap().remove("known");
            // (A player gets a level made by hand again when none of the tries gives one, so more of them may be looked through)
            data["recipe"]["tries"] = 100.into();
        }
        let mut tries = Self { id, data: data.to_string(), script: read(id, "script.rhai"), talks: false };
        tries.talks = tries.open().state()["talk"].is_array();
        tries
    }
    fn open(&self) -> Player { Player::new(&self.data, &self.script, 0, 1, "").unwrap() }
    /// The made level `made`, counted from 0, with its try, or nothing when none of them gives one.
    fn level(&self, made: u64) -> Option<(Value, u64)> {
        let game = self.open();
        let level = game.made_level(game.levels_by_hand() + 1 + made).ok()?;
        Some((level, game.tried().unwrap().1))
    }
    /// The first try past the hundred a recipe can have that gives a level, for the few that need one. `known` has the recipe
    /// know a try of it, and `made` gives the try it came from.
    fn further(&self, what: &str, known: impl Fn(u64) -> Value, made: impl Fn(&Self) -> Option<u64>) -> u64 {
        let mut data: Value = serde_json::from_str(&self.data).unwrap();
        data["recipe"]["tries"] = 1.into();
        // (A maker that leaves out its checks when a try is known has to do them all here)
        let script = read(self.id, "script.rhai").replace("plan.known", "false");
        (100..2000).find(|at| {
            data["recipe"]["known"] = known(*at);
            made(&Self { data: data.to_string(), script: script.clone(), ..*self }) == Some(*at)
        }).unwrap_or_else(|| panic!("{}: {what} can't be made", self.id))
    }
    /// The seed and the try of a day's level, or nothing for a game that has none each day, or one with a seed of another kind.
    fn day(&self, day: u64) -> Option<(u64, u64)> {
        let mut game = self.open();
        game.set_today(day as i64);
        let mut set = serde_json::json!({ "trek": map_of(2, 0) });
        if self.talks { set["talk"] = serde_json::json!([]); }
        game.act(&serde_json::json!(["set", set])).ok()?;
        let (x, y) = game.spots().iter().find(|spot| spot.id == "today")?.middle();
        game.pointer(PointerPhase::Down, x, y).unwrap();
        game.pointer(PointerPhase::Up, x, y).unwrap();
        game.tried().and_then(|(seed, at)| Some((seed?, at)))
    }
}

/// Whoever goes to a level waits for one try and no more: what a recipe knows of its tries is so, and gives the same levels as
/// without it.
#[test]
fn a_recipe_knows_which_try_gives_a_level() {
    let all = makers(|_, data| data["recipe"]["known"].is_object());
    many(all.len(), |i| {
        let (id, data) = &all[i];
        let (with, without) = (Tries::new(id, data, true), Tries::new(id, data, false));
        let known = &data["recipe"]["known"];
        let has = |list: &str| known[list].as_array().map_or(0, |all| all.len() as u64);
        let run = "run prints_the_tries_that_give_a_level";
        for made in (0..has("levels")).step_by(one_in(37) as usize) {
            let (level, tried) = with.level(made).unwrap_or_else(|| panic!("{id}: made level {made} can't be made: {run}"));
            assert_eq!(known["levels"][made as usize], tried, "{id}: made level {made}: {run}");
            assert!(tried >= 100 || without.level(made).is_some_and(|plain| plain == (level, tried)), "{id}: made level {made} is another now: {run}");
        }
        for at in (0..has("days")).step_by(one_in(211) as usize) {
            let (seed, went) = with.day(FIRST_DAY + at).unwrap_or_else(|| panic!("{id}: day {at} has no level: {run}"));
            assert_eq!((seed, &known["days"][at as usize]), (known["from"].as_u64().unwrap() + at, &Value::from(went)), "{id}: day {at}: {run}");
            assert!(went >= 100 || without.day(FIRST_DAY + at) == Some((seed, went)), "{id}: day {at} is another now: {run}");
        }
    });
}

/// `GAMES=goo-train,goo-hotel cargo test --test levels -- --ignored --nocapture prints_the_tries` prints a `known` for the recipe
/// of each, for LEVELS made levels and DAYS days.
#[test]
#[ignore = "It finds `known` for a recipe in game.json: run it after a change to how a game with one makes its levels"]
fn prints_the_tries_that_give_a_level() {
    let number = |name: &str, usual: usize| std::env::var(name).ok().and_then(|n| n.parse().ok()).unwrap_or(usual);
    let some = std::env::var("GAMES").unwrap_or_default();
    for (id, data) in makers(|id, data| if some.is_empty() { data["recipe"]["known"].is_object() } else { some.split(',').any(|one| one == id) }) {
        let tries = Tries::new(&id, &data, false);
        let levels: Vec<u64> = many(number("LEVELS", 300), |made| tries.level(made as u64).map_or_else(|| tries.further(&format!("made level {made}"), |at| serde_json::json!({ "levels": vec![at; made + 1] }), |one| Some(one.level(made as u64)?.1)), |(_, at)| at));
        let mut known = serde_json::json!({ "levels": levels });
        if let Some((from, _)) = tries.day(FIRST_DAY) {
            let days = many(number("DAYS", 1500), |day| tries.day(FIRST_DAY + day as u64).unwrap_or_else(|| {
                let known = |at: u64| serde_json::json!({ "from": from, "days": vec![at; day + 1] });
                (from + day as u64, tries.further(&format!("the level of day {day}"), known, |one| Some(one.day(FIRST_DAY + day as u64)?.1)))
            }));
            if days.iter().zip(from..).all(|((seed, _), day)| *seed == day) {
                let plain = data["recipe"]["tries"].as_u64().unwrap_or(20);
                println!("{id}: {} days of {} had no level of their own in {plain} tries", days.iter().filter(|(_, at)| *at >= plain).count(), days.len());
                known["from"] = from.into();
                known["days"] = days.iter().map(|(_, at)| *at).collect();
            }
        }
        println!("KNOWN {id} {known}");
    }
}
