//! Mirror Light: every cave can be lit with as few mirrors as it says, hints lead there from anywhere, and careless taps
//! seldom do.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Form, Player, Random};
use serde_json::{Value, json};

/// A cave at its start, with all the story told.
fn at_level(level: i64) -> Player {
    let data: Value = serde_json::from_str(&common::read("mirror-light", "game.json")).unwrap();
    let told: Vec<String> = data["content"]["tale"].as_object().unwrap().keys().cloned().collect();
    let mut game = open("mirror-light", 0, 5).unwrap();
    game.act(&json!(["set", { "talk": [], "told": told, "trek": common::map_of(level, 0) }])).unwrap();
    press_spot(&mut game, "play");
    assert_eq!(game.state()["trek"]["level"], level);
    game
}

fn whole(value: &Value) -> i64 {
    value.as_i64().unwrap()
}

fn right_ones(game: &Player) -> Vec<i64> {
    game.state()["plan"]["to"].as_str().unwrap().bytes().map(|b| i64::from(b - b'0')).collect()
}

/// Picks a mirror with the arrow keys alone, which every one of them can be.
fn pick(game: &mut Player, mirror: usize) {
    let many = game.state()["set"].as_array().unwrap().len();
    let mut line = std::collections::VecDeque::from([(game.save(), 0)]);
    let mut seen = std::collections::HashSet::new();
    while let Some((saved, steps)) = line.pop_front() {
        assert!(game.restore(&saved).unwrap());
        let at = whole(&game.state()["pick"]);
        if at == mirror as i64 {
            return;
        }
        if steps > many || !seen.insert(at) {
            continue;
        }
        for key in ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"] {
            assert!(game.restore(&saved).unwrap());
            game.key(key).unwrap();
            game.key_up(key);
            line.push_back((game.save(), steps + 1));
        }
    }
    panic!("mirror {mirror} can't be picked in {}", game.state()["plan"]);
}

fn turn(game: &mut Player, key: &str) {
    game.key(key).unwrap();
    game.key_up(key);
}

fn end(game: &mut Player) {
    for _ in 0..200 {
        if game.state()["trek"]["screen"] == "end" {
            return;
        }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    panic!("the cave never ends: {}", game.state());
}

#[test]
fn every_cave_can_be_lit_with_the_keys_and_as_few_mirrors_as_it_says() {
    // (Past 240, the made caves come round again from their other side)
    for level in (1..=240).chain((241..640).step_by(9)) {
        let mut game = at_level(level);
        let par = whole(&game.state()["plan"]["par"]);
        for (mirror, to) in right_ones(&game).into_iter().enumerate() {
            if game.state()["set"][mirror] == to {
                continue;
            }
            assert_eq!(game.state()["won"], 0, "cave {level}: {}", game.state()["plan"]);
            if level <= 40 {
                pick(&mut game, mirror);
            } else {
                game.act(&json!(["set", { "pick": mirror }])).unwrap();
            }
            while game.state()["set"][mirror] != to && game.state()["won"] == 0 {
                turn(&mut game, " ");
            }
        }
        assert_eq!(game.state()["won"], 3, "cave {level}: {}", game.state()["plan"]);
        assert_eq!(game.state()["past"].as_array().unwrap().len() as i64, par, "cave {level}");
        end(&mut game);
        assert_eq!(game.state()["trek"]["reached"], level + 1);
    }
}

#[test]
fn hints_light_every_cave_from_anywhere() {
    for level in 1..=100 {
        let mut game = at_level(level);
        let mut random = Random::new(level as u64 * 17);
        scatter(&mut game, &mut random, 12);
        for _ in 0..12 {
            if game.state()["won"] != 0 {
                break;
            }
            press_spot(&mut game, "hint");
            assert!(whole(&game.state()["tip"]) >= 0);
            press_spot(&mut game, "hint");
        }
        assert_ne!(game.state()["won"], 0, "hints don't light cave {level}: {}", game.state());
        end(&mut game);
    }
}

/// Turns mirrors anyhow, so many times, as careless taps would.
fn scatter(game: &mut Player, random: &mut Random, times: usize) {
    let many = game.state()["set"].as_array().unwrap().len();
    for _ in 0..times {
        if game.state()["won"] != 0 {
            return;
        }
        let mirror = random.below(many);
        game.act(&json!(["set", { "pick": mirror }])).unwrap();
        for _ in 0..=random.below(7) {
            turn(game, " ");
        }
    }
}

#[test]
fn careless_taps_light_few_caves() {
    let mut lit = 0;
    for level in 5..=40 {
        let mut game = at_level(level);
        scatter(&mut game, &mut Random::new(level as u64 * 5 + 3), 12);
        lit += i32::from(game.state()["won"] != 0);
    }
    assert!(lit <= 7, "careless taps lit {lit} of 36 caves");
}

#[test]
fn turning_one_mirror_is_one_move_and_undo_takes_all_of_it_back() {
    let mut game = at_level(8);
    let first = game.state()["set"].clone();
    pick(&mut game, 0);
    turn(&mut game, " ");
    turn(&mut game, " ");
    pick(&mut game, 1);
    turn(&mut game, "x");
    assert_eq!(game.state()["past"].as_array().unwrap().len(), 2);
    let mut again = open("mirror-light", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!((&again.state()["set"], &again.state()["rays"]), (&game.state()["set"], &game.state()["rays"]));
    press_spot(&mut again, "undo");
    assert_eq!(again.state()["set"][1], first[1]);
    press_spot(&mut again, "undo");
    assert_eq!((&again.state()["set"], again.state()["past"].as_array().unwrap().len()), (&first, 0));
    // All the way round is no move at all
    pick(&mut again, 0);
    for _ in 0..8 {
        turn(&mut again, " ");
    }
    assert_eq!((&again.state()["set"], again.state()["past"].as_array().unwrap().len()), (&first, 0));
}

#[test]
fn a_tap_turns_the_mirror_under_it_and_a_drag_points_it() {
    let mut game = at_level(1);
    let mirror = game.state()["things"].as_array().unwrap().iter().find(|t| t["k"] == "m").unwrap().clone();
    let was = whole(&game.state()["set"][0]);
    // Wherever a tap turns the mirror is on it, and there are such places
    let mut on = Vec::new();
    for y in 4..28 {
        for x in 0..20 {
            let mut tried = open("mirror-light", 0, 5).unwrap();
            assert!(tried.restore(&game.save()).unwrap());
            let (px, py) = (f64::from(x) * 0.05, f64::from(y) * 0.05);
            // (A tap that does nothing is a mistake to a guide, but not here)
            let _ = tried.act(&json!(["press", px, py]));
            if tried.state()["set"][0] != was {
                assert_eq!(tried.state()["set"][0], (was + 1) % 8);
                on.push([px, py]);
            }
        }
    }
    assert!((4..60).contains(&on.len()), "{} places turn the mirror at {mirror}", on.len());
    let middle = [on.iter().map(|p| p[0]).sum::<f64>() / on.len() as f64, on.iter().map(|p| p[1]).sum::<f64>() / on.len() as f64];
    game.act(&json!(["pull", middle[0], middle[1], middle[0], middle[1] - 0.25])).unwrap();
    assert_eq!(game.state()["set"][0], 0, "dragged straight up, it stands up and down");
    game.act(&json!(["pull", middle[0], middle[1], middle[0] + 0.3, middle[1]])).unwrap();
    assert_eq!(game.state()["set"][0], 4, "dragged to the side, it lies across");
}

#[test]
fn a_level_opened_after_starting_over_looks_as_it_does_in_a_new_game() {
    let blocks = |game: &mut Player| {
        game.items(false).unwrap();
        let solids = game.scene().unwrap().solids;
        solids.iter().filter(|s| s.form == Form::Block).map(|s| (s.at, s.size, s.color)).collect::<Vec<_>>()
    };
    let (mut new, mut old) = (at_level(1), at_level(35));
    let before = blocks(&mut old);
    old.reset().unwrap();
    old.act(&json!(["set", { "talk": [] }])).unwrap();
    press_spot(&mut old, "play");
    old.act(&json!(["set", { "talk": [] }])).unwrap();
    assert_eq!(old.state()["trek"]["level"], 1);
    let after = blocks(&mut old);
    assert_ne!(before, after);
    assert_eq!(after, blocks(&mut new));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("mirror-light", || {
        let mut game = at_level(2);
        for (mirror, to) in right_ones(&game).into_iter().enumerate() {
            game.act(&json!(["set", { "pick": mirror }])).unwrap();
            while game.state()["set"][mirror] != to && game.state()["won"] == 0 { turn(&mut game, " "); }
        }
        for _ in 0..200 { game.frame(0.05).unwrap(); common::moment(&game); }
    });
}
