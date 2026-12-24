//! Goo Pusher: every level can be done, hints lead home from anywhere that still can be won, and nobody is ever stuck.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{
    Player, PointerPhase, Random,
    crates::{Answer, KINDS, Push, Search, Stand, Yard, fewest},
};
use serde_json::{Value, json};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}

/// A level at its start, with all the story told.
fn at_level(level: i64) -> Player {
    let data: Value = serde_json::from_str(&common::read("goo-pusher", "game.json")).unwrap();
    let told: Vec<String> = data["content"]["tale"].as_object().unwrap().keys().cloned().collect();
    let mut game = open("goo-pusher", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told, "trek": common::map_of(level, 0) }));
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], level);
    game
}

/// How things stand in the game, for the engine's own search.
fn stand(state: &Value) -> (Yard, Stand) {
    let rows: Vec<String> = state["rows"].as_array().unwrap().iter().map(|r| r.as_str().unwrap().to_string()).collect();
    let yard = Yard::new(&rows).unwrap();
    let at = |v: &Value| yard.square(v[0].as_i64().unwrap() as i32, v[1].as_i64().unwrap() as i32).unwrap();
    let crates: Vec<_> = state["crates"].as_array().unwrap().iter().map(|c| (at(c), KINDS.iter().find(|k| c[2] == k.0).unwrap().1)).collect();
    let stand = yard.stand(&crates, at(&state["you"])).unwrap();
    (yard, stand)
}

fn way_home(state: &Value) -> Answer {
    let (yard, from) = stand(state);
    Search::new(yard, from, 1).go_on(usize::MAX).clone()
}

const WAYS: [(&str, i64, i64); 4] = [("ArrowUp", -1, 0), ("ArrowRight", 0, 1), ("ArrowDown", 1, 0), ("ArrowLeft", 0, -1)];

/// Walks behind a crate and pushes it, with the arrow keys alone.
fn push(game: &mut Player, (r, c, way): (i64, i64, usize)) {
    let state = game.state();
    let (_, dr, dc) = WAYS[way];
    let to = (r - dr, c - dc);
    let open = |(r, c): (i64, i64)| {
        let letter = state["rows"][r as usize].as_str().and_then(|row| row.as_bytes().get(c as usize)).copied().unwrap_or(b'#');
        b".,x~".contains(&letter) && !state["crates"].as_array().unwrap().iter().any(|k| k[0] == r && k[1] == c)
    };
    let from = (state["you"][0].as_i64().unwrap(), state["you"][1].as_i64().unwrap());
    let mut list = vec![(from, Vec::new())];
    let mut i = 0;
    while list[i].0 != to {
        let (at, keys) = list[i].clone();
        for (key, dr, dc) in WAYS {
            let next = (at.0 + dr, at.1 + dc);
            if open(next) && !list.iter().any(|l| l.0 == next) {
                list.push((next, [keys.clone(), vec![key]].concat()));
            }
        }
        i += 1;
        assert!(i < list.len(), "nobody can get behind the crate at {r}, {c}");
    }
    for key in &list[i].1 {
        tap_key(game, key);
    }
    tap_key(game, WAYS[way].0);
}

fn tap_key(game: &mut Player, key: &str) {
    game.key(key).unwrap();
    game.key_up(key);
}

/// Every push there is, as the game's rows and columns.
fn pushes(state: &Value) -> Vec<(i64, i64, usize)> {
    let (yard, from) = stand(state);
    let mut all = Vec::new();
    yard.pushes(&from, |(square, way): Push, _| {
        let (r, c) = yard.squares[usize::from(square)];
        all.push((r as i64, c as i64, usize::from(way)));
    });
    all
}

fn wait_for(game: &mut Player, what: &str, mut ready: impl FnMut(&Value) -> bool) {
    for _ in 0..20_000 {
        if ready(&game.state()) {
            return;
        }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    panic!("it never comes to {what}: {}", game.state());
}

/// Presses Hint for the way and again to go it, until the level ends.
fn follow_hints(game: &mut Player) {
    for _ in 0..400 {
        if game.state()["trek"]["screen"] == "end" {
            return;
        }
        if game.state()["won"] != 0 {
            wait_for(game, "the end of the level", |s| s["trek"]["screen"] == "end");
            return;
        }
        press_spot(game, "hint");
        wait_for(game, "a hint", |s| s["shown"] == true);
        let before = game.state()["pushes"].as_i64().unwrap();
        press_spot(game, "hint");
        wait_for(game, "the push that was shown", |s| s["pushes"].as_i64().unwrap() == before + 1 && s["act"].is_null());
    }
    panic!("the hints go on forever");
}

/// Runs something for many levels, on a few threads.
fn each<T: Send>(levels: std::ops::RangeInclusive<i64>, run: impl Fn(i64) -> T + Sync) -> Vec<(i64, T)> {
    let levels: Vec<i64> = levels.collect();
    let mut all: Vec<(i64, T)> = std::thread::scope(|scope| {
        let runs: Vec<_> = (0..4).map(|n| {
            let (levels, run) = (&levels, &run);
            scope.spawn(move || levels.iter().skip(n).step_by(4).map(|&level| (level, run(level))).collect::<Vec<_>>())
        }).collect();
        runs.into_iter().flat_map(|run| run.join().unwrap()).collect()
    });
    all.sort_by_key(|a| a.0);
    all
}

#[test]
fn every_level_by_hand_can_be_done_in_the_pushes_it_says() {
    each(1..=40, |level| {
        let mut game = at_level(level);
        let least = game.state()["least"].as_i64().unwrap();
        let Answer::Way(mut way) = way_home(&game.state()) else { panic!("level {level} can't be done") };
        if way.len() as i64 > least + (least / 8).max(1) {
            // (The quick search isn't always the shortest)
            let (yard, from) = stand(&game.state());
            way = fewest(&yard, from).unwrap();
        }
        assert!(way.len() as i64 <= least + (least / 8).max(1), "level {level} says {least}, and takes {}", way.len());
        let squares = stand(&game.state()).0.squares;
        for (square, way) in way {
            let (r, c) = squares[usize::from(square)];
            push(&mut game, (r as i64, c as i64, usize::from(way)));
        }
        wait_for(&mut game, "the end of the level", |s| s["trek"]["screen"] == "end");
        assert_eq!(game.state()["won"], 3, "level {level}, for {} pushes", game.state()["pushes"]);
    });
}

#[test]
fn two_hundred_made_levels_can_be_done() {
    let all = each(41..=240, |level| {
        let game = at_level(level);
        let state = game.state();
        let Answer::Way(way) = way_home(&state) else { panic!("made level {level} can't be done: {}", state["rows"]) };
        (way.len(), state["least"].as_i64().unwrap() as usize, state["land"].as_i64().unwrap())
    });
    let sum = |from: usize, to: usize| all[from..to].iter().map(|a| a.1.0).sum::<usize>() as f64 / (to - from) as f64;
    assert!(sum(100, 200) > sum(0, 15) + 2.0, "they get harder: {} pushes at first, and {} later", sum(0, 15), sum(100, 200));
    for land in 0..4 {
        assert!(all.iter().filter(|a| a.1.2 == land).count() > 20, "land {land} hardly comes up");
    }
}

#[test]
fn hints_lead_home_from_wherever_it_can_still_be_won() {
    // Some pushes at random first: where that can't be won anymore, one tap goes back to where it could
    let lost = each(1..=52, |level| {
        let mut game = at_level(level);
        let mut random = Random::new(level as u64 * 71);
        let mut last_good = 0;
        for _ in 0..random.below(9) + 2 {
            let all = pushes(&game.state());
            if all.is_empty() || game.state()["won"] != 0 {
                break;
            }
            push(&mut game, all[random.below(all.len())]);
            game.frame(2.0).unwrap(); common::moment(&game);
            if way_home(&game.state()) != Answer::Never {
                last_good = game.state()["pushes"].as_i64().unwrap();
            }
        }
        wait_for(&mut game, "the last push to finish", |s| s["act"].is_null());
        let (yard, now) = stand(&game.state());
        if yard.done(&now) {
            return false;
        }
        let gone = way_home(&game.state()) == Answer::Never;
        wait_for(&mut game, "knowing whether it can be won", |s| s["known"] == true);
        assert_eq!(game.state()["lost"], gone, "level {level}");
        if gone {
            for _ in 0..20_000 {
                if game.spots().iter().any(|s| s.id == "good") { break; }
                game.frame(0.05).unwrap(); common::moment(&game);
            }
            press_spot(&mut game, "good");
            assert_eq!(game.state()["pushes"], last_good, "level {level} goes back to the last place it could be won from");
            assert_ne!(way_home(&game.state()), Answer::Never);
        }
        follow_hints(&mut game);
        gone
    });
    let lost = lost.iter().filter(|l| l.1).count();
    assert!((8..=48).contains(&lost), "{lost} of 52 were lost, which leaves something untested");
}

#[test]
fn thinking_ahead_does_better_than_pushing_anything() {
    // An ordinary player finds a right push four times of five, and takes the way back when it's offered; a careless one just pushes
    let run = |careful: bool| {
        each(1..=20, |level| {
            let mut game = at_level(level);
            let mut random = Random::new(level as u64 * 13 + 1);
            let least = game.state()["least"].as_i64().unwrap();
            for _ in 0..least * 4 + 10 {
                let state = game.state();
                if state["won"] != 0 {
                    wait_for(&mut game, "the end of the level", |s| s["trek"]["screen"] == "end");
                    return game.state()["won"].as_i64().unwrap();
                }
                if careful && state["lost"] == true && game.spots().iter().any(|s| s.id == "good") {
                    press_spot(&mut game, "good");
                }
                let all = pushes(&game.state());
                if all.is_empty() {
                    press_spot(&mut game, "undo");
                    continue;
                }
                let at = if careful && random.below(5) > 0 {
                    match way_home(&game.state()) {
                        Answer::Way(way) if !way.is_empty() => {
                            let (r, c) = stand(&game.state()).0.squares[usize::from(way[0].0)];
                            (r as i64, c as i64, usize::from(way[0].1))
                        }
                        _ => all[random.below(all.len())],
                    }
                } else {
                    all[random.below(all.len())]
                };
                push(&mut game, at);
                for _ in 0..if careful { 40 } else { 1 } {
                    game.frame(0.3).unwrap(); common::moment(&game);
                }
            }
            0
        }).iter().map(|a| a.1).sum::<i64>()
    };
    let (ordinary, careless) = (run(true), run(false));
    assert!(ordinary >= 34 && careless <= ordinary / 2, "ordinary got {ordinary} stars of 60, and careless {careless}");
}

#[test]
fn undo_goes_all_the_way_back_and_a_saved_level_goes_on() {
    let mut game = at_level(2);
    let first = game.state();
    let mut random = Random::new(4);
    let mut done = 0;
    while done < 300 {
        // Any push that leaves it unfinished, but still to be won, so there's always another
        let (yard, from) = stand(&game.state());
        let mut all = Vec::new();
        yard.pushes(&from, |(square, way), next| {
            if !yard.done(&next) && matches!(Search::new(yard.clone(), next, 1).go_on(usize::MAX), Answer::Way(_)) {
                let (r, c) = yard.squares[usize::from(square)];
                all.push((r as i64, c as i64, usize::from(way)));
            }
        });
        push(&mut game, all[random.below(all.len())]);
        done += 1;
    }
    let saved = game.save();
    let mut again = open("goo-pusher", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    again.frame(0.5).unwrap();
    assert_eq!((&again.state()["crates"], &again.state()["pushes"]), (&game.state()["crates"], &json!(done)));
    for _ in 0..done {
        press_spot(&mut again, "undo");
    }
    let now = again.state();
    assert_eq!((&now["crates"], &now["rows"], &now["pushes"]), (&first["crates"], &first["rows"], &json!(0)));
}

fn seen_at(game: &mut Player, r: i64, c: i64, ready: impl Fn(&Value) -> bool) -> bool {
    // (Nothing says where a square is drawn, so presses go over the board until one lands there)
    for y in 12..60 {
        for x in 1..40 {
            let (x, y) = (x as f32 / 40.0, y as f32 / 50.0);
            if game.spots().iter().any(|s| { let (a, b) = s.middle(); (a - x).abs() < 0.15 && (b - y).abs() < 0.09 }) { continue; }
            game.pointer(PointerPhase::Down, x, y).unwrap();
            let grab = game.state()["grab"].clone();
            if grab.is_array() && grab[0] == r && grab[1] == c && ready(&grab) {
                return true;
            }
            game.pointer(PointerPhase::Up, x, y).unwrap();
            set(game, json!({ "walk": [], "then": null }));
        }
    }
    false
}

#[test]
fn a_tap_walks_and_a_slide_pushes_from_behind() {
    let mut game = at_level(1);
    // Rows 1 to 4 and columns 1 to 6, with the crate at 2, 4 and the player at 2, 2
    assert!(seen_at(&mut game, 4, 1, |_| true));
    let at = game.state()["grab"].clone();
    let (x, y) = (at[3].as_f64().unwrap() as f32, at[4].as_f64().unwrap() as f32);
    game.pointer(PointerPhase::Up, x, y).unwrap();
    wait_for(&mut game, "the square that was tapped", |s| s["you"] == json!([4, 1]));
    assert!(seen_at(&mut game, 2, 4, |g| g[2] == true));
    let at = game.state()["grab"].clone();
    let (x, y) = (at[3].as_f64().unwrap() as f32, at[4].as_f64().unwrap() as f32);
    game.pointer(PointerPhase::Move, x + 0.25, y).unwrap();
    game.pointer(PointerPhase::Up, x + 0.25, y).unwrap();
    wait_for(&mut game, "the end of the level", |s| s["trek"]["screen"] == "end");
    assert_eq!(game.state()["pushes"], 2);
}

#[test]
#[ignore = "It only prints a way through some levels, for the guide's pictures"]
fn how_levels_go() {
    for level in [6, 7, 11, 12, 13, 14, 15, 18] {
        let mut game = at_level(level);
        let (yard, from) = stand(&game.state());
        println!("{level} from {}", game.state()["you"]);
        for (square, way) in fewest(&yard, from).unwrap() {
            let (r, c) = yard.squares[usize::from(square)];
            push(&mut game, (r as i64, c as i64, usize::from(way)));
            println!("  {r},{c} {} -> {}", WAYS[usize::from(way)].0, game.state()["crates"]);
        }
    }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-pusher", || {
        follow_hints(&mut at_level(2));
    });
}
