//! Flip World: every room can be left in the turns it says, hints lead out from anywhere, and dead ends are told.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Form, Player, PointerPhase, Random};
use serde_json::{Value, json};
use std::collections::{HashSet, VecDeque};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}

/// A room at its start, with all the story told.
fn at_level(level: i64) -> Player {
    let data: Value = serde_json::from_str(&common::read("flip-world", "game.json")).unwrap();
    let told: Vec<String> = data["content"]["tale"].as_object().unwrap().keys().cloned().collect();
    let mut game = open("flip-world", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told, "trek": common::map_of(level, 0) }));
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], level);
    game
}

fn turn(game: &mut Player, way: char) {
    let key = if way == 'l' { "ArrowLeft" } else { "ArrowRight" };
    game.key(key).unwrap();
    game.key_up(key);
    wait_for(game, "the end of the fall", |s| s["act"].is_null());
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

fn end(game: &mut Player) {
    wait_for(game, "the end of the room", |s| s["trek"]["screen"] == "end");
}

/// Runs something for many levels, on a few threads.
fn each<T: Send>(levels: impl Iterator<Item = i64>, run: impl Fn(i64) -> T + Sync) -> Vec<T> {
    let levels: Vec<i64> = levels.collect();
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..4)
            .map(|n| {
                let (levels, run) = (&levels, &run);
                scope.spawn(move || levels.iter().skip(n).step_by(4).map(|&level| run(level)).collect::<Vec<_>>())
            })
            .collect();
        runs.into_iter().flat_map(|run| run.join().unwrap()).collect()
    })
}

fn follow_hints(game: &mut Player, level: i64) {
    for _ in 0..80 {
        if game.state()["won"] != 0 {
            return end(game);
        }
        press_spot(game, "hint");
        wait_for(game, "a hint", |s| s["tip"] != "");
        press_spot(game, "hint");
        wait_for(game, "the turn that was shown", |s| s["act"].is_null());
    }
    panic!("the hints of {level} go on forever: {}", game.state());
}

#[test]
fn every_room_can_be_left_in_the_turns_it_says() {
    // (Past 240, the made rooms come round again as in a mirror)
    each((1..=240).chain((241..640).step_by(9)), |level| {
        let mut game = at_level(level);
        let plan = game.state()["plan"].clone();
        let way = plan["way"].as_str().unwrap();
        assert_eq!(way.len() as i64, plan["par"].as_i64().unwrap());
        for (i, turned) in way.chars().enumerate() {
            assert_eq!(game.state()["won"], 0, "level {level} is over after {i} turns: {plan}");
            turn(&mut game, turned);
        }
        assert_eq!(game.state()["won"], 3, "level {level}: {plan}");
        end(&mut game);
        assert_eq!(game.state()["trek"]["reached"], level + 1);
    });
}

#[test]
fn there_is_no_shorter_way_than_a_room_says() {
    // Every place the game can come to in fewer turns, by playing it
    each((1..=10).chain([14, 21, 24, 31]), |level| {
        let mut game = at_level(level);
        let par = game.state()["par"].as_u64().or(game.state()["plan"]["par"].as_u64()).unwrap() as usize;
        let mut seen = HashSet::from([game.state()["at"].to_string()]);
        let mut line = VecDeque::from([(game.save(), 0)]);
        while let Some((saved, turns)) = line.pop_front() {
            if turns + 1 >= par.min(8) {
                break;
            }
            for way in ['l', 'r'] {
                assert!(game.restore(&saved).unwrap());
                turn(&mut game, way);
                let state = game.state();
                assert_eq!(state["won"], 0, "level {level} takes {par} turns, but {} will do", state["past"]);
                if !state["at"].as_array().unwrap()[3..].contains(&json!(-2)) && seen.insert(state["at"].to_string()) {
                    line.push_back((game.save(), turns + 1));
                }
            }
        }
    });
}

#[test]
fn hints_lead_out_from_anywhere_and_a_dead_end_is_told() {
    let lost = each(1..=100, |level| {
        let mut game = at_level(level);
        let mut random = Random::new(level as u64 * 71);
        for _ in 0..random.below(14) + 1 {
            if game.state()["won"] != 0 {
                return false;
            }
            turn(&mut game, ['l', 'r'][random.below(2)]);
        }
        if game.state()["won"] != 0 {
            return false;
        }
        wait_for(&mut game, "knowing whether there's a way", |s| s["state"] == "way" || s["state"] == "lost");
        let lost = game.state()["state"] == "lost";
        if lost {
            press_spot(&mut game, "good");
            wait_for(&mut game, "knowing there's a way again", |s| s["state"] == "way" || s["state"] == "lost");
            assert_eq!(game.state()["state"], "way");
        }
        follow_hints(&mut game, level);
        lost
    });
    let lost = lost.iter().filter(|&&l| l).count();
    assert!((10..=90).contains(&lost), "{lost} of 100 were lost, which leaves something untested");
}

#[test]
fn careless_turns_leave_few_rooms() {
    let out = each(5..=40, |level| {
        let mut game = at_level(level);
        let mut random = Random::new(level as u64 * 13 + 1);
        for _ in 0..game.state()["plan"]["par"].as_i64().unwrap() * 3 {
            if game.state()["won"] != 0 {
                return 1;
            }
            if game.state()["at"].as_array().unwrap()[3..].contains(&json!(-2)) {
                press_spot(&mut game, "undo");
            }
            turn(&mut game, ['l', 'r'][random.below(2)]);
        }
        0
    });
    let out = out.iter().sum::<i32>();
    assert!(out <= 7, "careless turns got out of {out} of 36 rooms");
}

#[test]
fn undo_goes_all_the_way_back_and_a_saved_room_goes_on() {
    let mut game = at_level(12);
    let first = game.state();
    let way = first["plan"]["way"].as_str().unwrap().to_string();
    way[..6].chars().for_each(|turned| turn(&mut game, turned));
    let mut again = open("flip-world", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    again.frame(0.1).unwrap();
    assert_eq!((&again.state()["at"], &again.state()["past"]), (&game.state()["at"], &json!(way[..6])));
    for _ in 0..6 {
        press_spot(&mut again, "undo");
    }
    assert_eq!((&again.state()["at"], &again.state()["past"]), (&first["at"], &json!("")));
    way.chars().for_each(|turned| turn(&mut again, turned));
    assert_eq!(again.state()["won"], 3);
}

#[test]
fn a_finger_spins_the_room_like_a_wheel() {
    // Over the top to the right is a turn to the right, and so is under the bottom to the left
    for (from, to, way) in [([0.35, 0.4], [0.6, 0.38], "r"), ([0.6, 1.05], [0.35, 1.05], "r"), ([0.65, 0.4], [0.4, 0.38], "l"), ([0.2, 0.6], [0.2, 0.85], "l")] {
        let mut game = at_level(6);
        game.act(&json!(["pull", from[0], from[1], to[0], to[1]])).unwrap();
        assert_eq!(game.state()["past"], way, "from {from:?} to {to:?}");
    }
    // A tap turns it to that side
    let mut game = at_level(6);
    game.act(&json!(["press", 0.8, 0.7])).unwrap();
    assert_eq!(game.state()["past"], "r");
}

#[test]
fn quick_presses_are_all_counted() {
    let mut game = at_level(6);
    for _ in 0..3 {
        press_spot(&mut game, "left");
        game.frame(0.2).unwrap(); common::moment(&game);
        press_spot(&mut game, "left");
        game.frame(0.2).unwrap(); common::moment(&game);
        wait_for(&mut game, "the end of both turns", |s| s["act"].is_null() && s["next"] == "");
    }
    assert!(game.state()["won"] != 0 || game.state()["past"] == "llllll", "{}", game.state()["past"]);
}

/// Checks a room as it's drawn against the rules: every wall and arrow is where the turned room has it, and everybody
/// who's still in it stands on an open square, clear of the walls.
fn check_drawing(game: &mut Player, when: &str) {
    let state = game.state();
    let (hall, at) = (&state["hall"], state["at"].as_array().unwrap());
    game.items(false).unwrap();
    let solids = game.scene().unwrap().solids;
    let (wide, side) = (hall["wide"].as_i64().unwrap(), at[0].as_i64().unwrap());
    let place = |q: i64| {
        let middle = (wide - 1) as f32 / 2.0;
        let (mut x, mut y) = ((q % wide) as f32 - middle, middle - (q / wide) as f32);
        for _ in 0..side {
            (x, y) = (-y, x);
        }
        [x, y]
    };
    let near = |a: [f32; 3], b: [f32; 2], far: f32| (a[0] - b[0]).abs() < far && (a[1] - b[1]).abs() < far;
    let walls: Vec<_> = solids.iter().filter(|s| s.form == Form::Block && (s.size[2] - 1.2).abs() < 0.001 && (s.size[0] - 1.0).abs() < 0.001).collect();
    assert!(walls.len() > 8, "{when}: only {} walls", walls.len());
    let letters: Vec<&str> = hall["fix"].as_array().unwrap().iter().map(|k| k.as_str().unwrap()).collect();
    for wall in &walls {
        assert!((0..letters.len()).any(|q| letters[q] == "#" && near(wall.at, place(q as i64), 0.05)), "{when}: a wall is drawn at {:?}, where there's none", wall.at);
    }
    let goos = hall["goos"].as_u64().unwrap() as usize;
    let drawn: Vec<_> = solids.iter().filter(|s| s.form == Form::Goo && s.size[1] > 0.6).collect();
    for q in at[3..3 + goos].iter().map(|q| q.as_i64().unwrap()).filter(|q| *q >= 0) {
        assert_ne!(letters[q as usize], "#", "{when}: somebody is in a wall");
        let goo = drawn.iter().find(|s| near(s.at, place(q), 0.3)).unwrap_or_else(|| panic!("{when}: nobody is drawn at {q}: {:?}", drawn.iter().map(|s| s.at).collect::<Vec<_>>()));
        assert!(walls.iter().all(|wall| !near(goo.at, [wall.at[0], wall.at[1]], 0.7)), "{when}: a goo is drawn in a wall at {:?}", goo.at);
    }
    // The parts of an arrow lie nearer to its tip the nearer they are to its middle
    for (q, letter) in letters.iter().enumerate() {
        let Some(way) = ["^", ">", "v", "<"].iter().position(|k| k == letter) else { continue };
        let ahead = [[0.0, 1.0], [1.0, 0.0], [0.0, -1.0], [-1.0, 0.0]][(way + 4 - side as usize) % 4];
        let middle = place(q as i64);
        let arms: Vec<_> = solids.iter().filter(|s| s.form == Form::Block && (s.size[0] - 0.44).abs() < 0.001 && (s.size[1] - 0.12).abs() < 0.001 && near(s.at, middle, 0.5)).collect();
        assert_eq!(arms.len(), 4, "{when}");
        for arm in arms {
            let aside = [ahead[1], -ahead[0]];
            let out = ((arm.at[0] - middle[0]) * aside[0] + (arm.at[1] - middle[1]) * aside[1]).signum();
            // (A roll turns a thing clockwise. Along the arm toward the arrow's middle, it goes ahead)
            let along = [arm.roll.cos(), -arm.roll.sin()];
            let (onward, outward) = (along[0] * ahead[0] + along[1] * ahead[1], (along[0] * aside[0] + along[1] * aside[1]) * out);
            assert!(onward * outward < -0.3, "{when}: an arrow at {q} points the wrong way");
        }
    }
}

#[test]
fn everybody_is_drawn_where_they_are_and_never_in_a_wall() {
    each((1..=40).chain((41..240).step_by(7)).chain([245, 300]), |level| {
        let mut game = at_level(level);
        check_drawing(&mut game, &format!("room {level}"));
        let way = game.state()["plan"]["way"].as_str().unwrap().to_string();
        for (i, turned) in way.chars().enumerate() {
            turn(&mut game, turned);
            check_drawing(&mut game, &format!("room {level} after {}", &way[..=i]));
            if i % 3 == 1 && game.state()["won"] == 0 {
                let mut again = open("flip-world", 0, 5).unwrap();
                assert!(again.restore(&game.save()).unwrap());
                check_drawing(&mut again, &format!("room {level}, opened again after {}", &way[..=i]));
                press_spot(&mut again, "undo");
                check_drawing(&mut again, &format!("room {level}, with {} taken back", &way[i..=i]));
            }
        }
    });
}

#[test]
fn a_room_opened_after_starting_over_has_its_own_walls() {
    let mut game = at_level(31);
    check_drawing(&mut game, "room 31");
    game.reset().unwrap();
    game.act(&json!(["set", { "talk": [] }])).unwrap();
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], 1);
    check_drawing(&mut game, "room 1 after starting over");
}

#[test]
fn everybody_in_the_guides_pictures_is_clear_of_the_walls() {
    // Its steps only open a room and turn it, so whatever they show has been reached by playing
    let guide: Value = serde_json::from_str(&common::read("flip-world", "guide.json")).unwrap();
    for (i, step) in guide["steps"].as_array().unwrap().iter().enumerate() {
        let mut game = open("flip-world", 0, 7).unwrap();
        for part in ["do", "show"] {
            for action in step[part].as_array().unwrap() {
                assert!(action[0] != "set" || action[1].as_object().unwrap().keys().all(|k| ["talk", "told", "trek"].contains(&k.as_str())), "step {} sets {action}", i + 1);
                game.act(action).unwrap();
            }
            check_drawing(&mut game, &format!("step {}, {part}", i + 1));
        }
    }
}

/// How far the house is seen turned to the left, in degrees, by where its chimney is.
fn seen_turned(game: &mut Player) -> f32 {
    game.items(false).unwrap();
    let solids = game.scene().unwrap().solids;
    let chimney = solids.iter().find(|s| s.form == Form::Block && s.size.iter().zip([0.62, 0.9, 0.62]).all(|(a, b)| (a - b).abs() < 0.001)).expect("the house has its chimney");
    (-chimney.at[0]).atan2(chimney.at[1]).to_degrees()
}

/// Let go of anywhere, the room goes on from where it was, whether it turns or swings back.
#[test]
fn a_room_that_is_let_go_of_never_jumps() {
    for (to, turns) in [(0.66, true), (0.34, true), (0.546, false)] {
        let mut game = at_level(2);
        game.pointer(PointerPhase::Down, 0.5, 0.4).unwrap();
        let mut was = seen_turned(&mut game);
        let mut step = |game: &mut Player, what: &str| {
            let now = seen_turned(game);
            let far = (now - was + 540.0).rem_euclid(360.0) - 180.0;
            assert!(far.abs() < 12.0, "slid to {to}, it jumps {far} degrees {what}");
            was = now;
        };
        for i in 1..=10 {
            game.pointer(PointerPhase::Move, 0.5 + (to - 0.5) * i as f32 / 10.0, 0.4).unwrap();
            step(&mut game, "with the finger");
        }
        game.pointer(PointerPhase::Up, to, 0.4).unwrap();
        step(&mut game, "when it's let go of");
        for _ in 0..200 {
            game.frame(1.0 / 60.0).unwrap();
            step(&mut game, "after it's let go of");
        }
        assert_eq!(game.state()["past"] != "", turns, "slid to {to}");
        assert_eq!(game.state()["lean"].as_f64().unwrap(), 0.0);
    }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("flip-world", || {
        let mut game = at_level(2);
        let way = game.state()["plan"]["way"].as_str().unwrap().to_string();
        way.chars().for_each(|turned| turn(&mut game, turned));
        for _ in 0..200 { game.frame(0.05).unwrap(); common::moment(&game); }
    });
}
