//! Two Goos: every island has a way home in the moves it says and in no fewer, hints lead there from anywhere, dead ends are
//! told, and what's drawn is where the rules have it.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Form, Player, Random};
use serde_json::{Value, json};
use std::collections::HashSet;

/// An island at its start, with all the story told.
fn at_level(level: i64) -> Player {
    let data: Value = serde_json::from_str(&common::read("two-goos", "game.json")).unwrap();
    let told: Vec<String> = data["content"]["tale"].as_object().unwrap().keys().cloned().collect();
    let mut game = open("two-goos", 0, 5).unwrap();
    game.act(&json!(["set", { "talk": [], "told": told, "trek": common::map_of(level, 0) }])).unwrap();
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], level);
    game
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

fn step(game: &mut Player, way: char) {
    let key = match way {
        'u' => "ArrowUp",
        'r' => "ArrowRight",
        'd' => "ArrowDown",
        _ => "ArrowLeft",
    };
    game.key(key).unwrap();
    game.key_up(key);
    wait_for(game, "the end of the move", |s| s["act"].is_null());
}

fn path(game: &Player) -> String {
    game.state()["plan"]["path"].as_str().unwrap().to_string()
}

fn fell(game: &Player) -> bool {
    let at = game.state()["at"].clone();
    at[0] == -2 || at[1] == -2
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

/// Checks that both goos and every wall are drawn on the squares where the rules have them.
fn check_drawing(game: &mut Player, when: &str) {
    let state = game.state();
    let (hall, at) = (&state["hall"], &state["at"]);
    game.items(false).unwrap();
    let solids = game.scene().unwrap().solids;
    let (wide, high) = (hall["wide"].as_i64().unwrap(), hall["high"].as_i64().unwrap());
    let place = |q: i64| [(q % wide) as f32 - (wide - 1) as f32 / 2.0, (q / wide) as f32 - (high - 1) as f32 / 2.0];
    let on = |s: &fabric_engine_web::Solid, q: i64, far: f32| (s.at[0] - place(q)[0]).abs() < far && (s.at[2] - place(q)[1]).abs() < far;
    let goos: Vec<_> = solids.iter().filter(|s| s.form == Form::Goo).collect();
    for i in 0..2 {
        let q = at[i].as_i64().unwrap();
        if q >= 0 {
            assert_ne!(hall["fix"][q as usize], "#", "{when}: goo {i} is in a wall");
            assert!(goos.iter().any(|goo| on(goo, q, 0.2)), "{when}: goo {i} isn't drawn at {q}");
        }
    }
    for (q, letter) in hall["fix"].as_array().unwrap().iter().enumerate() {
        let (row, col) = (q as i64 / wide, q as i64 % wide);
        if row == 0 || col == 0 || row == high - 1 || col == wide - 1 {
            continue;
        }
        // (A square with a floor has a block below it, higher ones have a wall, and holes and small clouds have neither)
        let floor = solids.iter().any(|s| s.form == Form::Block && s.size[0] > 0.9 && s.at[1] < -0.3 && on(s, q as i64, 0.05));
        assert_eq!(floor, letter != "o" && letter != "x", "{when}: square {q} is {letter}");
    }
}

#[test]
fn every_island_has_a_way_home_in_the_moves_it_says() {
    // (Past 240, the made islands come round again as in a mirror)
    each((1..=240).chain((241..640).step_by(9)), |level| {
        let mut game = at_level(level);
        let way = path(&game);
        assert_eq!(way.len() as i64, game.state()["plan"]["par"].as_i64().unwrap());
        for (i, moved) in way.chars().enumerate() {
            assert_eq!(game.state()["won"], 0, "island {level} is over after {i} moves");
            step(&mut game, moved);
        }
        assert_eq!(game.state()["won"], 3, "island {level}: {}", game.state()["plan"]);
        wait_for(&mut game, "the end of the island", |s| s["trek"]["screen"] == "end");
        assert_eq!(game.state()["trek"]["reached"], level + 1);
    });
}

#[test]
fn there_is_no_shorter_way_than_an_island_says() {
    // Every place there is, a move at a time, by playing it
    each([1, 2, 3, 4, 5, 11, 12, 14, 21, 23, 31, 34].into_iter(), |level| {
        let mut game = at_level(level);
        let par = path(&game).len();
        let mut seen = HashSet::from([game.state()["at"].to_string()]);
        let mut line = vec![game.save()];
        for moves in 1..par {
            let mut next = Vec::new();
            for saved in &line {
                for way in ['u', 'r', 'd', 'l'] {
                    assert!(game.restore(saved).unwrap());
                    step(&mut game, way);
                    assert_eq!(game.state()["won"], 0, "island {level} takes {moves} moves and not {par}");
                    if !fell(&game) && seen.insert(game.state()["at"].to_string()) {
                        next.push(game.save());
                    }
                }
            }
            line = next;
        }
    });
}

#[test]
fn hints_lead_home_from_anywhere_and_a_dead_end_is_told() {
    let lost = each(1..=100, |level| {
        let mut game = at_level(level);
        let mut random = Random::new(level as u64 * 71);
        for _ in 0..random.below(25) + 5 {
            if game.state()["won"] != 0 || fell(&game) {
                break;
            }
            step(&mut game, ['u', 'r', 'd', 'l'][random.below(4)]);
        }
        wait_for(&mut game, "knowing whether there's a way", |s| s["won"] != 0 || s["state"] == "way" || s["state"] == "lost");
        let lost = game.state()["state"] == "lost";
        if lost {
            press_spot(&mut game, "good");
            wait_for(&mut game, "knowing there's a way again", |s| s["state"] == "way" || s["state"] == "lost");
            assert_eq!(game.state()["state"], "way", "island {level}");
        }
        for _ in 0..80 {
            if game.state()["won"] != 0 {
                return lost;
            }
            press_spot(&mut game, "hint");
            wait_for(&mut game, "a hint", |s| s["tip"] != -1);
            press_spot(&mut game, "hint");
            wait_for(&mut game, "the end of the move", |s| s["act"].is_null());
        }
        panic!("the hints of {level} go on forever: {}", game.state());
    });
    let lost = lost.iter().filter(|&&l| l).count();
    assert!((8..=80).contains(&lost), "{lost} of 100 were lost, which leaves something untested");
}

#[test]
fn careless_moves_bring_few_home() {
    let home = each(4..=40, |level| {
        let mut game = at_level(level);
        let mut random = Random::new(level as u64 * 13 + 1);
        for _ in 0..path(&game).len() * 4 {
            if game.state()["won"] != 0 {
                return 1;
            }
            if fell(&game) {
                press_spot(&mut game, "undo");
            }
            step(&mut game, ['u', 'r', 'd', 'l'][random.below(4)]);
        }
        0
    });
    let home = home.iter().sum::<i32>();
    assert!(home <= 5, "careless moves did {home} of 37 islands");
}

#[test]
fn both_goos_and_the_island_are_drawn_where_they_are() {
    each((1..=40).chain((41..240).step_by(9)).chain([245, 300]), |level| {
        let mut game = at_level(level);
        check_drawing(&mut game, &format!("island {level}"));
        let way = path(&game);
        for (i, moved) in way.chars().enumerate() {
            step(&mut game, moved);
            if game.state()["won"] == 0 {
                check_drawing(&mut game, &format!("island {level} after {}", &way[..=i]));
            }
            if i == 3 && game.state()["won"] == 0 {
                let mut again = open("two-goos", 0, 5).unwrap();
                assert!(again.restore(&game.save()).unwrap());
                check_drawing(&mut again, &format!("island {level}, opened again"));
                press_spot(&mut again, "undo");
                check_drawing(&mut again, &format!("island {level}, with a move taken back"));
            }
        }
    });
    // Starting over leaves nothing of the island before it
    let mut game = at_level(35);
    check_drawing(&mut game, "island 35");
    game.reset().unwrap();
    game.act(&json!(["set", { "talk": [] }])).unwrap();
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], 1);
    check_drawing(&mut game, "island 1 after starting over");
}

#[test]
fn undo_goes_back_to_the_start_and_a_saved_island_goes_on() {
    let mut game = at_level(25);
    let first = game.state()["at"].clone();
    let way = path(&game);
    way[..5].chars().for_each(|moved| step(&mut game, moved));
    let mut again = open("two-goos", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!((&again.state()["at"], &again.state()["past"]), (&game.state()["at"], &json!(way[..5])));
    for _ in 0..5 {
        press_spot(&mut again, "undo");
    }
    assert_eq!((&again.state()["at"], &again.state()["past"]), (&first, &json!("")));
    way.chars().for_each(|moved| step(&mut again, moved));
    assert_eq!(again.state()["won"], 3);
}

#[test]
fn a_swipe_and_a_tap_move_both() {
    for (drag, way) in [([0.4, 0.7, 0.6, 0.72], "r"), ([0.5, 0.6, 0.52, 0.8], "d")] {
        let mut game = at_level(1);
        let from = game.state()["at"].clone();
        game.act(&json!(["pull", drag[0], drag[1], drag[2], drag[3]])).unwrap();
        let to = game.state()["at"].clone();
        assert_eq!(game.state()["past"], way);
        assert!((0..2).all(|i| way == "d" || to[i] != from[i]), "{from} {to}");
    }
    // A tap to the right of you
    let mut game = at_level(1);
    game.act(&json!(["press", 0.85, 0.55])).unwrap();
    assert_eq!(game.state()["past"], "r");
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("two-goos", || {
        let mut game = at_level(2);
        path(&game).chars().for_each(|moved| step(&mut game, moved));
        for _ in 0..200 { game.frame(0.05).unwrap(); common::moment(&game); }
    });
}
