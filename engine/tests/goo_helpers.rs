//! Goo Helpers: every level made by hand is won with its own answer, and none by doing nothing. Made levels can be won too, going
//! back never leaves anybody stuck, and a kept game goes on where it was.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::sync::{Mutex, atomic::{AtomicU64, Ordering}};

const ID: &str = "goo-helpers";

fn at(stage: u64) -> Player {
    let mut game = open(ID, 0, 1).unwrap();
    game.act(&json!(["set", { "stage": stage, "phase": "lost", "wait": 1.0, "talk": [], "stars": vec![1; stage as usize - 1] }])).unwrap();
    press_spot(&mut game, "again");
    game
}

fn number(v: &Value) -> i64 { v.as_i64().unwrap_or_else(|| v.as_f64().unwrap() as i64) }
fn text(v: &Value) -> &str { v.as_str().unwrap_or("") }

/// Where a goo is seen now, by its squares and how far it is from one to the next.
fn seen(state: &Value, goo: &Value) -> (f32, f32) {
    let part = state["part"].as_f64().unwrap();
    let place = |now: &str, was: &str| { let (a, b) = (goo[was].as_f64().unwrap(), goo[now].as_f64().unwrap()); a + (b - a) * part };
    (((place("x", "px") + 0.5) * 0.02) as f32, (0.115 + (place("y", "py") + 1.0) * 0.02 - 0.025) as f32)
}

fn staying(goo: &Value) -> bool { ["stop", "bridge", "ladder", "cushion", "spring"].contains(&text(&goo["s"])) }

/// Plays a level with the steps of its answer, as fast as it goes, and gives the state it ends with.
fn play(game: &mut Player, answer: &[Value], ticks: i64) -> Value {
    let state = game.state();
    if state["phase"] == "ready" { press_spot(game, "begin"); }
    if state["fast"] != true { press_spot(game, "fast"); }
    let mut next = 0;
    let mut were = Vec::new();
    loop {
        game.frame(0.05).unwrap(); common::moment(&game);
        let state = game.state();
        if std::env::var("TRACE").is_ok() {
            let now = state["goos"].as_array().unwrap().clone();
            for g in &were { let g: &Value = g; if !now.iter().any(|n| n["id"] == g["id"]) { println!("t{} gone: {g}", state["t"]); } }
            were = now;
        }
        if state["phase"] != "play" || number(&state["t"]) > ticks {
            if std::env::var("SHOW").is_ok() { println!("{} {}: {} at {}, {} home of {}, {} lost, step {next}", state["stage"], state["plan"]["name"], state["phase"], state["t"], state["home"], state["plan"]["count"], state["gone"]); }
            return state;
        }
        let goos = state["goos"].as_array().unwrap();
        if let Some(step) = answer.get(next) {
            let done = match text(&step[0]) {
                "opened" => state["opened"] == true,
                "home" => number(&state["home"]) >= number(&step[1]),
                // So many are past a place
                "past" => goos.iter().filter(|g| !staying(g) && number(&g["x"]) >= number(&step[2])).count() as i64 >= number(&step[1]),
                "free" => {
                    let y = 0.115 + (number(&step[2]) + 1) as f32 * 0.02;
                    let before = goos.iter().filter(|g| staying(g)).count();
                    press(game, (number(&step[1]) as f32 + 0.5) * 0.02, y);
                    game.state()["goos"].as_array().unwrap().iter().filter(|g| staying(g)).count() < before
                }
                job => {
                    let ready = |g: &&Value| {
                        number(&g["x"]) == number(&step[1]) && (number(&g["y"]) - number(&step[2])).abs() <= 1 && (step[3].is_null() || step[3] == g["d"])
                            && ["walk", "dig"].contains(&text(&g["s"])) && g["want"] == "" && g["s"] != job
                    };
                    goos.iter().find(ready).is_some_and(|goo| {
                        press_spot(game, &format!("job {job}"));
                        let (x, y) = seen(&state, goo);
                        press(game, x, y);
                        let after = game.state();
                        let same = after["goos"].as_array().unwrap().iter().find(|g| g["id"] == goo["id"]).unwrap().clone();
                        same["want"] == job || same["s"] == job || (job == "leaf" && same["leaf"] == true)
                    })
                }
            };
            if done { next += 1; }
        }
    }
}

/// Runs something for each of some numbers, on every processor, and gives what went wrong.
fn each(from: u64, to: u64, check: impl Fn(u64) -> Option<String> + Sync) -> Vec<String> {
    let (next, wrong) = (AtomicU64::new(from), Mutex::new(Vec::new()));
    std::thread::scope(|all| {
        for _ in 0..std::thread::available_parallelism().map_or(4, |n| n.get().min(12)) {
            all.spawn(|| loop {
                let n = next.fetch_add(1, Ordering::Relaxed);
                if n > to { break; }
                if let Some(problem) = check(n) { wrong.lock().unwrap().push(problem); }
            });
        }
    });
    let mut wrong = wrong.into_inner().unwrap();
    wrong.sort();
    wrong
}

/// `LEVEL=n` plays one, and `SHOW=1` tells how each ended.
#[test]
fn every_level_by_hand_is_won_with_three_stars_by_its_answer() {
    let only = std::env::var("LEVEL").ok().and_then(|n| n.parse().ok());
    let wrong = each(only.unwrap_or(1), only.unwrap_or(24), |stage| {
        let mut game = at(stage);
        let answer = game.state()["plan"]["answer"].as_array().unwrap().clone();
        let end = play(&mut game, &answer, 1500);
        let stars = end["stars"].get(stage as usize - 1).and_then(Value::as_i64).unwrap_or(0);
        (end["phase"] != "won" || stars != 3).then(|| format!("{stage:02}: {} with {stars} stars, {} of {} home, {} lost, at {}", end["phase"], end["home"], end["plan"]["count"], end["gone"], end["t"]))
    });
    assert!(wrong.is_empty(), "\n{}", wrong.join("\n"));
}

#[test]
fn doing_nothing_never_wins() {
    let wrong = each(1, 24, |stage| {
        let end = play(&mut at(stage), &[], 700);
        (end["phase"] == "won" || end["home"].as_i64() > Some(0)).then(|| format!("{stage}: {} home", end["home"]))
    });
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

#[test]
fn made_levels_are_won_by_their_answers_and_not_by_doing_nothing() {
    let only = std::env::var("LEVEL").ok().and_then(|n| n.parse().ok());
    let wrong = each(only.unwrap_or(25), only.unwrap_or(104), |stage| {
        if only.is_none() && stage % one_in(4) != 0 { return None; }
        let mut game = at(stage);
        let level = game.state()["plan"].clone();
        let end = play(&mut game, level["answer"].as_array().unwrap(), 1800);
        if end["phase"] != "won" { return Some(format!("{stage}: {} with {} of {} home, {} lost, at {}: {}", end["phase"], end["home"], level["count"], end["gone"], end["t"], level["answer"])); }
        if stage > 48 { return None; }
        let end = play(&mut at(stage), &[], 700);
        (end["home"].as_i64() > Some(0)).then(|| format!("{stage}: {} get home by themselves", end["home"]))
    });
    assert!(wrong.is_empty(), "{} are wrong\n{}", wrong.len(), wrong.join("\n"));
}

/// Losing everybody in the first gap, then going back until it can still be won.
#[test]
fn going_back_puts_everything_right_after_a_mistake() {
    let mut game = at(1);
    let end = play(&mut game, &[], 700);
    assert_eq!(end["phase"], "lost");
    for _ in 0..40 { game.frame(0.05).unwrap(); common::moment(&game); }
    for _ in 0..9 { if game.spots().iter().any(|s| s.id == "back") { press_spot(&mut game, "back"); } }
    let state = game.state();
    assert_eq!((&state["phase"], &state["gone"]), (&json!("play"), &json!(0)));
    let end = play(&mut game, &[json!(["bridge", 12, 29])], 900);
    assert_eq!((&end["phase"], &end["home"]), (&json!("won"), &json!(6)));
}

/// The ground, the jobs, and the goos are as they were, whatever was dug or built since.
#[test]
fn going_back_undoes_digging_and_bridges() {
    for stage in [3, 6, 24] {
        let mut game = at(stage);
        let ground = game.state()["map"].clone();
        let answer = game.state()["plan"]["answer"].as_array().unwrap().clone();
        let left = game.state()["left"].clone();
        let after = play(&mut game, &answer, 80);
        assert_ne!(after["map"], ground, "level {stage}");
        while number(&game.state()["t"]) > 1 { let t = number(&game.state()["t"]); if !game.spots().iter().any(|s| s.id == "back") { break; } press_spot(&mut game, "back"); if number(&game.state()["t"]) >= t { break; } }
        let state = game.state();
        assert_eq!((&state["map"], &state["left"], &state["home"]), (&ground, &left, &json!(0)), "level {stage}, at {}", state["t"]);
    }
}

#[test]
fn a_goo_that_is_let_go_gives_its_job_back() {
    let mut game = at(4);
    let state = play(&mut game, &[json!(["stop", 30, 29])], 60);
    assert_eq!(state["left"]["stop"], 0);
    press(&mut game, 30.5 * 0.02, 0.115 + 29.5 * 0.02);
    let state = game.state();
    assert_eq!(state["left"]["stop"], 1);
    assert!(state["goos"].as_array().unwrap().iter().all(|g| g["s"] != "stop"));
}

/// In a crowd, a press is for one who can do the job, and never for one who's already going to.
#[test]
fn a_press_in_a_crowd_finds_somebody_who_can_use_the_job() {
    let mut game = at(8);
    play(&mut game, &[], 30);
    let mut goos = game.state()["goos"].clone();
    for goo in goos.as_array_mut().unwrap() { for (name, value) in [("x", 10), ("px", 10), ("y", 15), ("py", 15)] { goo[name] = json!(value); } goo["s"] = json!("walk"); }
    let many = goos.as_array().unwrap().len();
    assert!(many > 1);
    game.act(&json!(["set", { "goos": goos }])).unwrap();
    for given in 1..=many {
        press(&mut game, 10.5 * 0.02, 0.115 + 15.0 * 0.02);
        assert_eq!(game.state()["goos"].as_array().unwrap().iter().filter(|g| g["leaf"] == true).count(), given);
    }
}

/// While a finger looks for somebody, and in a pause, there's time to choose.
#[test]
fn time_slows_for_a_finger_and_stops_in_a_pause() {
    let mut game = at(2);
    press_spot(&mut game, "begin");
    let run = |game: &mut Player| { let before = number(&game.state()["t"]); for _ in 0..40 { game.frame(0.05).unwrap(); common::moment(&game); } number(&game.state()["t"]) - before };
    let normal = run(&mut game);
    game.pointer(PointerPhase::Down, 0.5, 0.3).unwrap();
    let slow = run(&mut game);
    game.pointer(PointerPhase::Up, 0.5, 0.3).unwrap();
    press_spot(&mut game, "still");
    assert!(normal >= 10 && slow <= 3, "{normal} {slow}");
    assert_eq!(run(&mut game), 0);
}

#[test]
fn it_can_be_played_with_keys_alone() {
    let mut game = at(1);
    game.key(" ").unwrap();
    // The ring waits where they walk by, and gives the job to whoever comes
    game.key("ArrowLeft").unwrap();
    for _ in 0..25 { game.frame(0.02).unwrap(); common::moment(&game); }
    game.key_up("ArrowLeft");
    game.key("ArrowDown").unwrap();
    for _ in 0..13 { game.frame(0.02).unwrap(); common::moment(&game); }
    game.key_up("ArrowDown");
    for _ in 0..3000 {
        game.frame(0.05).unwrap(); common::moment(&game);
        let state = game.state();
        if state["phase"] != "play" { break; }
        if state["left"]["bridge"] == 2 { game.key("Enter").unwrap(); game.key_up("Enter"); }
    }
    assert_eq!(game.state()["phase"], "won");
}

#[test]
fn a_kept_game_goes_on_and_keeps_its_stars() {
    let mut game = at(6);
    let answer = game.state()["plan"]["answer"].as_array().unwrap().clone();
    play(&mut game, &answer, 120);
    let saved = game.save();
    let mut again = open(ID, 0, 1).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), game.state());
    for _ in 0..100 { game.frame(0.05).unwrap(); common::moment(&game); again.frame(0.05).unwrap(); }
    assert_eq!(again.state(), game.state());
    assert_eq!(again.state()["stars"].as_array().unwrap().len(), 5);
}

/// Giving jobs to anybody, anywhere, gets far fewer levels done than looking first.
#[test]
fn giving_jobs_without_looking_wins_few_levels() {
    let won = Mutex::new(0);
    each(1, 24, |stage| {
        let mut game = at(stage);
        let jobs: Vec<String> = game.state()["plan"]["jobs"].as_object().unwrap().keys().cloned().collect();
        press_spot(&mut game, "begin");
        press_spot(&mut game, "fast");
        let mut dice = stage.wrapping_mul(0x9E37_79B9_7F4A_7C15) | 1;
        let mut roll = |n: usize| { dice ^= dice << 13; dice ^= dice >> 7; dice ^= dice << 17; (dice % n as u64) as usize };
        while game.state()["phase"] == "play" && number(&game.state()["t"]) < 700 {
            for _ in 0..10 + roll(30) { game.frame(0.05).unwrap(); common::moment(&game); }
            let state = game.state();
            let goos = state["goos"].as_array().unwrap();
            if state["phase"] != "play" || goos.is_empty() { continue; }
            press_spot(&mut game, &format!("job {}", jobs[roll(jobs.len())]));
            let (x, y) = seen(&state, &goos[roll(goos.len())]);
            press(&mut game, x, y);
        }
        if game.state()["phase"] == "won" { *won.lock().unwrap() += 1; }
        None
    });
    let won = won.into_inner().unwrap();
    println!("{won} of 24 won without looking");
    assert!(won <= 10, "{won} of 24 are won without looking");
}

/// `cargo test --release --test goo_helpers how_long -- --ignored --nocapture`
#[test]
#[ignore = "It only prints times"]
fn how_long_a_crowd_takes() {
    for (stage, many) in [(22, 0), (22, 20), (22, 60), (24, 60), (40, 60)] {
        let mut game = at(stage);
        press_spot(&mut game, "begin");
        // (Everybody comes out at once, to walk on the first floor)
        let mut state = game.state();
        let door = state["plan"]["door"].clone();
        let goos: Vec<Value> = (0..many).map(|i| { let x = number(&door[0]) + i % 3; json!({ "id": i, "x": x, "y": door[1], "px": x, "py": door[1], "d": 1, "s": "fall", "n": 0, "fell": 0, "leaf": false, "want": "" }) }).collect();
        state["plan"]["count"] = json!(60);
        game.act(&json!(["set", { "goos": goos, "out": 60, "plan": state["plan"] }])).unwrap();
        let (mut step, mut draw) = (Vec::new(), Vec::new());
        for _ in 0..60 {
            let began = std::time::Instant::now();
            game.frame(0.016).unwrap(); common::moment(&game);
            step.push(began.elapsed());
            let began = std::time::Instant::now();
            game.items(true).unwrap();
            draw.push(began.elapsed());
        }
        step.sort(); draw.sort();
        println!("{stage}: {} goos, step {:.1?} and at most {:.1?}, draw {:.1?} and at best {:.1?}", game.state()["goos"].as_array().unwrap().len(), step[30], step[59], draw[30], draw[0]);
    }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins_from("goo-helpers", |state| state["goos"].as_array().is_some_and(Vec::is_empty), || {
        let mut game = at(1);
        let answer = game.state()["plan"]["answer"].as_array().unwrap().clone();
        assert_eq!(play(&mut game, &answer, 1500)["phase"], "won");
    });
}

/// What the hints of a level show, and nothing else, gets it won: each job at its place, in their order, once what it waits for is so.
#[test]
fn hints_alone_win_levels() {
    let stages = [4, 8, 11, 15, 20, 21, 23, 24, 29, 38];
    let wrong = each(0, stages.len() as u64 - 1, |i| {
        let mut game = at(stages[i as usize]);
        let mut shown = Vec::new();
        // (After the last one they all go)
        for _ in 0..40 {
            press_spot(&mut game, "hint");
            game.items(false).unwrap();
            let now = game.state()["pointed"].as_array().unwrap().clone();
            if now.is_empty() { break; }
            assert_eq!(now.len(), shown.len() + 1);
            shown = now;
        }
        let mut steps = Vec::new();
        for h in &shown {
            if !h["after"].is_null() { steps.push(h["after"].clone()); }
            for _ in 0..number(&h["many"]) { steps.push(if h["way"].is_null() { json!([h["job"], h["x"], h["y"]]) } else { json!([h["job"], h["x"], h["y"], h["way"]]) }); }
        }
        let end = play(&mut game, &steps, 1800);
        (end["phase"] != "won").then(|| format!("{}: {} with {} home, {} lost: {steps:?}", stages[i as usize], end["phase"], end["home"], end["gone"]))
    });
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}
