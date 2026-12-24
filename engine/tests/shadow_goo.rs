//! Shadow Goo: bots that see nothing but how alive a shadow is find every picture, and check what counts as right.

mod common;
use common::{map_of, open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn number(value: &Value) -> f64 {
    value.as_f64().unwrap_or_else(|| panic!("{value} is no number"))
}
fn near(game: &Player) -> f64 {
    number(&game.state()["near"])
}

/// At the start of a level, with everything said already.
fn at(level: i64) -> Player {
    let mut game = open("shadow-goo", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": ["start", "land1", "land2", "land3", "end", "wild"], "taught": true, "trek": map_of(level.max(41), ((level - 1) / 10).min(3)) }));
    press_spot(&mut game, &if level > 40 { "play".to_string() } else { format!("stop{level}") });
    assert_eq!(game.state()["trek"]["level"], level);
    game
}

/// How near a way of holding one thing is, from the shadow alone. (A key turns it by 3 degrees, which is where it's kept)
fn tried(game: &mut Player, thing: usize, way: [f64; 3], key: &str) -> (f64, Value) {
    let mut held = game.state()["held"].clone();
    held[thing] = json!(way);
    set(game, json!({ "held": held, "picked": thing }));
    game.key(key).unwrap();
    game.key_up(key);
    (near(game), game.state()["held"][thing].clone())
}
fn angles(way: &Value) -> [f64; 3] {
    [0, 1, 2].map(|i| number(&way[i]))
}

/// Turns one thing every way there is, coarsely, and then a little to each side for as long as that helps. It's left the best
/// way, and the others that looked good are given too.
fn search(game: &mut Player, thing: usize, wide: bool) -> Vec<(f64, Value)> {
    let turns = game.state()["plan"]["turns"].as_i64().unwrap();
    let mut seen = vec![(near(game), game.state()["held"][thing].clone())];
    if wide {
        'looking: for roll in if turns == 3 { 0..8 } else { 0..1 } {
            for tilt in if turns == 1 { 0..=0 } else { -2..=2 } {
                for turn in 0..8 {
                    seen.push(tried(game, thing, [f64::from(turn) * 45.0, f64::from(tilt) * 36.0, f64::from(roll) * 45.0], "ArrowRight"));
                    // (So much alike can only be a little off)
                    if seen.last().is_some_and(|s| s.0 > 0.8) { break 'looking; }
                }
            }
        }
    }
    seen.sort_by(|a, b| b.0.total_cmp(&a.0));
    seen.truncate(3);
    let mut all: Vec<_> = seen.into_iter().map(|start| nudged(game, thing, turns, start)).collect();
    all.sort_by(|a, b| b.0.total_cmp(&a.0));
    hold(game, thing, &all[0]);
    all
}
fn hold(game: &mut Player, thing: usize, way: &(f64, Value)) {
    let mut held = game.state()["held"].clone();
    held[thing] = way.1.clone();
    set(game, json!({ "held": held, "near": way.0, "parts": [] }));
}

/// Goes on from one way of holding a thing for as long as a little to some side is better.
fn nudged(game: &mut Player, thing: usize, turns: i64, mut best: (f64, Value)) -> (f64, Value) {
    let mut step = 14.0;
    while step > 1.5 {
        let from = angles(&best.1);
        let mut better = false;
        for (i, side) in [(0, 1.0), (0, -1.0), (1, 1.0), (1, -1.0), (2, 1.0), (2, -1.0)] {
            if i as i64 >= turns { continue; }
            let mut way = from;
            way[i] += side * step;
            let now = tried(game, thing, way, if i == 0 { "ArrowRight" } else if i == 1 { "ArrowDown" } else { "e" });
            if now.0 > best.0 + 0.0005 { (best, better) = (now, true); }
        }
        if !better { step *= 0.5; }
    }
    best
}

/// Slides the goo or the lamp to where the shadow is most alive.
fn slide(game: &mut Player) {
    let y = game.height() - 0.22;
    let mut best = (near(game), None);
    for i in 0..=36 {
        let x = 0.14 + 0.72 * i as f32 / 36.0;
        game.pointer(PointerPhase::Down, x, y).unwrap();
        game.pointer(PointerPhase::Move, x + 0.001, y).unwrap();
        if near(game) > best.0 { best = (near(game), Some(x)); }
        if game.state()["phase"] != "turn" { return; }
    }
    if let Some(x) = best.1 { game.pointer(PointerPhase::Move, x, y).unwrap(); }
}
fn let_go(game: &mut Player) -> bool {
    game.pointer(PointerPhase::Up, 0.5, 0.5).unwrap();
    for _ in 0..60 {
        if game.state()["phase"] != "turn" { return true; }
        game.frame(0.02).unwrap(); common::moment(&game);
    }
    game.state()["phase"] != "turn"
}

fn solved(level: i64) -> (bool, f64) {
    let mut game = at(level);
    let plan = game.state()["plan"].clone();
    let slides = plan["goo"] == true || !plan["lamp"].is_null();
    let things = plan["things"].as_array().unwrap().len();
    // (What the goo or the lamp should be isn't known, so each of a few guesses gets a look around)
    let guesses: &[f32] = if slides { &[0.5, 0.34, 0.66] } else { &[0.5] };
    let mut best = (0.0, Value::Null);
    for guess in guesses {
        if slides {
            let y = game.height() - 0.22;
            game.pointer(PointerPhase::Down, *guess, y).unwrap();
            game.pointer(PointerPhase::Move, *guess + 0.001, y).unwrap();
        }
        for round in 0..2 {
            for thing in 0..things { search(&mut game, thing, round == 0 || (things > 1 && !slides)); }
            if slides { slide(&mut game); }
            if near(&game) > 0.85 && let_go(&mut game) { return (true, near(&game)); }
        }
        if near(&game) > best.0 {
            let state = game.state();
            best = (near(&game), json!({ "held": state["held"], "squeeze": state["squeeze"], "lamp": state["lamp"] }));
        }
    }
    set(&mut game, best.1);
    // Something looks nearly right from more than one side, so each of those gets a try
    for thing in 0..things {
        let ways = search(&mut game, thing, true);
        for way in ways.iter().rev() {
            hold(&mut game, thing, way);
            if slides { slide(&mut game); }
            for other in 0..things { search(&mut game, other, false); }
            if slides { slide(&mut game); }
            if let_go(&mut game) { return (true, near(&game)); }
        }
    }
    (false, near(&game))
}

/// Many levels at once, on a few threads.
fn each(levels: impl Iterator<Item = i64>, check: impl Fn(i64) -> Option<String> + Sync) -> Vec<String> {
    let levels: Vec<i64> = levels.collect();
    let next = std::sync::atomic::AtomicUsize::new(0);
    let wrong = std::sync::Mutex::new(Vec::new());
    std::thread::scope(|scope| {
        for _ in 0..8 {
            scope.spawn(|| while let Some(level) = levels.get(next.fetch_add(1, std::sync::atomic::Ordering::Relaxed)) {
                if let Some(what) = check(*level) { wrong.lock().unwrap().push(format!("{level}: {what}")); }
            });
        }
    });
    wrong.into_inner().unwrap()
}

#[test]
fn a_bot_finds_every_shadow_from_how_alive_it_is() {
    let wrong = each((1..=40).chain((41..=70).step_by(6)), |level| { let (found, near) = solved(level); (!found).then(|| format!("only {near:.2}")) });
    assert!(wrong.is_empty(), "{wrong:?}");
}

#[test]
fn nothing_starts_solved_and_the_answer_is_always_right() {
    let wrong = each(1..=70, |level| {
        let mut game = at(level);
        let first = near(&game);
        let state = game.state();
        let things = state["held"].as_array().unwrap().len();
        if first > 0.8 { return Some(format!("starts {first:.2} alike")); }
        if let_go(&mut game) { return Some("is solved by letting go".into()); }
        let lamp = state["plan"]["lamp"].as_f64().unwrap_or(0.0);
        set(&mut game, json!({ "held": (0..things).map(|i| [if i == 0 { 3.0 } else { 0.0 }, 0.0, 0.0]).collect::<Vec<_>>(), "picked": 0, "parts": [], "squeeze": 1.0, "lamp": lamp }));
        game.key("ArrowLeft").unwrap();
        game.key_up("ArrowLeft");
        let right = near(&game);
        if right < 0.97 { return Some(format!("the answer is only {right:.3} alike")); }
        if !let_go(&mut game) { return Some("the answer isn't taken".into()); }
        for _ in 0..100 { game.frame(0.05).unwrap(); common::moment(&game); }
        (game.state()["phase"] != "done").then(|| format!("it never ends: {}", game.state()["phase"]))
    });
    assert!(wrong.is_empty(), "{wrong:?}");
}

#[test]
fn careless_turning_finds_few_shadows() {
    let found = std::sync::atomic::AtomicUsize::new(0);
    each(1..=40, |level| {
        let mut game = at(level);
        let mut luck = level as u64 * 7919;
        let mut next = || { luck = luck.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407); (luck >> 40) as f32 / (1u64 << 24) as f32 };
        for _ in 0..4 {
            // A swipe anywhere, a roll, and a slide, then wait and see
            for y in [1.0, game.height() - 0.08, game.height() - 0.2] {
                let from = 0.2 + next() * 0.6;
                game.pointer(PointerPhase::Down, from, y).unwrap();
                game.pointer(PointerPhase::Move, 0.1 + next() * 0.8, if y > 1.1 { y } else { 0.7 + next() * 0.5 }).unwrap();
                if let_go(&mut game) { found.fetch_add(1, std::sync::atomic::Ordering::Relaxed); return None; }
            }
        }
        None
    });
    let found = found.into_inner();
    assert!(found <= 6, "careless turning finds {found} of 40");
}

#[test]
fn hints_always_get_there_and_cost_stars() {
    let wrong = each([1, 7, 14, 23, 25, 33, 36, 40, 52, 66].into_iter(), |level| {
        let mut game = at(level);
        let mut asked = 0;
        while game.state()["phase"] == "turn" {
            if asked > 24 { return Some("hints never get there".into()); }
            press_spot(&mut game, "hint");
            asked += 1;
            for _ in 0..30 { game.frame(0.02).unwrap(); common::moment(&game); }
        }
        for _ in 0..100 { game.frame(0.05).unwrap(); common::moment(&game); }
        let stars = game.state()["trek"]["stars"][level as usize - 1].as_i64().unwrap();
        (stars != (3 - asked).max(1)).then(|| format!("{asked} hints left {stars} stars"))
    });
    assert!(wrong.is_empty(), "{wrong:?}");
}

#[test]
fn a_level_goes_on_after_it_is_opened_again() {
    for level in [12, 25, 36] {
        let mut game = at(level);
        game.key("ArrowRight").unwrap();
        game.key_up("ArrowRight");
        let (saved, before) = (game.save(), near(&game));
        let mut again = open("shadow-goo", 0, 5).unwrap();
        assert!(again.restore(&saved).unwrap());
        // (Its shadow has to be made anew, before anything was drawn)
        again.frame(0.02).unwrap();
        again.key("ArrowRight").unwrap();
        again.key_up("ArrowRight");
        again.key("ArrowLeft").unwrap();
        again.key_up("ArrowLeft");
        assert!((near(&again) - before).abs() < 0.03, "{} was {before}", near(&again));
        again.items(false).unwrap();
        assert!(again.scene().is_some());
    }
}

#[test]
fn a_finger_turns_things_as_it_goes() {
    // The near side follows the finger, however the thing is held, and two fingers roll it
    for held in [[0.0, 0.0, 0.0], [120.0, -50.0, 80.0]] {
        let mut game = at(12);
        set(&mut game, json!({ "held": [held] }));
        game.pointer(PointerPhase::Down, 0.4, 1.0).unwrap();
        game.pointer(PointerPhase::Move, 0.5, 1.0).unwrap();
        let after = angles(&game.state()["held"][0]);
        assert_ne!(after, held);
        if held[0] == 0.0 { assert!((after[0] - 21.0).abs() < 0.5 && after[1].abs() < 0.5, "{after:?}"); }
        game.pointer(PointerPhase::Move, 0.4, 1.0).unwrap();
        for (now, was) in angles(&game.state()["held"][0]).iter().zip(held) { assert!((now - was).abs() < 0.5, "{now} was {was}"); }
    }
    let mut game = at(12);
    set(&mut game, json!({ "held": [[0.0, 0.0, 0.0]] }));
    game.touch(1, PointerPhase::Down, 0.4, 1.0).unwrap();
    game.touch(2, PointerPhase::Down, 0.6, 1.0).unwrap();
    game.frame(0.02).unwrap(); common::moment(&game);
    game.touch(2, PointerPhase::Move, 0.6, 1.1).unwrap();
    game.frame(0.02).unwrap(); common::moment(&game);
    let roll = angles(&game.state()["held"][0])[2];
    assert!((roll - 26.6).abs() < 1.0, "it rolled {roll}");
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("shadow-goo", || {
        let mut game = at(1);
        while game.state()["phase"] == "turn" {
            press_spot(&mut game, "hint");
            for _ in 0..30 { game.frame(0.02).unwrap(); common::moment(&game); }
        }
    });
}
