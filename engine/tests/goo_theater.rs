//! Goo Theater: a bot writes a show for every goal through the buttons, and plays it. Shows come through links as they were, and
//! nothing that isn't a show gets in. What's written, and the stars, are never lost.

mod common;
use common::{open, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};

const ID: &str = "goo-theater";
/// Who, move, line, and mood. Who is 4 for the stage.
type Beat = (usize, usize, usize, usize);

fn content() -> Value {
    serde_json::from_str::<Value>(&common::read(ID, "game.json")).unwrap()["content"].take()
}
fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn fresh() -> Player {
    let mut game = open(ID, 0, 5).unwrap();
    let told: Vec<_> = content()["tale"].as_object().unwrap().keys().cloned().collect();
    set(&mut game, json!({ "talk": [], "told": told }));
    game
}
fn tap(game: &mut Player, id: &str) {
    game.items(false).unwrap();
    press_spot(game, id);
}
fn has_spot(game: &mut Player, id: &str) -> bool {
    game.items(false).unwrap();
    game.spots().iter().any(|spot| spot.id == id)
}
/// Which line has these words.
fn line(c: &Value, words: &str) -> usize {
    (1..c["line_count"].as_u64().unwrap() as usize).find(|n| c[format!("line {n}")][0] == words).unwrap_or_else(|| panic!("nobody says {words}"))
}
/// Writes the steps into the show that's open, which has one of its own, as a player does.
fn write(game: &mut Player, beats: &[Beat]) {
    for (i, &(who, does, says, feels)) in beats.iter().enumerate() {
        if i > 0 {
            tap(game, "add");
        }
        tap(game, "tab_who");
        while who < 4 && !has_spot(game, &format!("who{who}")) {
            tap(game, "newactor");
        }
        tap(game, &format!("who{who}"));
        tap(game, "tab_move");
        tap(game, &format!("move{does}"));
        if who == 4 {
            continue;
        }
        tap(game, "tab_say");
        if says == 0 {
            tap(game, "group0");
        } else {
            tap(game, &format!("group{}", (says - 1) / 12 + 1));
            tap(game, &format!("line{}", (says - 1) % 12));
        }
        tap(game, "tab_feel");
        tap(game, &format!("mood{feels}"));
    }
    let written: Vec<Beat> = serde_json::from_value(game.state()["show"]["beats"].clone()).unwrap();
    assert_eq!(written, beats);
}
/// Lets a show play to its end.
fn play_out(game: &mut Player) {
    for _ in 0..400 {
        if game.state()["screen"] == "end" {
            return;
        }
        game.act(&json!(["wait", 0.5])).unwrap();
        game.items(false).unwrap();
    }
    panic!("the show never ends");
}

/// A show for each goal, in their order.
fn plans(c: &Value) -> Vec<Vec<Beat>> {
    let l = |words| line(c, words);
    vec![
        vec![(0, 9, 0, 0), (1, 5, 0, 0), (0, 6, 0, 0), (1, 7, 0, 0), (0, 14, 0, 0), (1, 8, 0, 1)],
        vec![(0, 0, l("Quack."), 0), (1, 0, l("Moo?"), 0), (0, 0, l("Boing!"), 0), (1, 0, l("I'm a teapot."), 1)],
        vec![(4, 0, 0, 0), (0, 14, l("Behind you!"), 4), (1, 0, l("We're doomed!"), 4), (0, 0, l("It's alive!"), 4)],
        vec![(0, 0, l("Who's there?"), 0), (1, 0, l("It's only me."), 0), (0, 0, l("Where are we?"), 3), (1, 0, l("Nobody knows."), 0), (0, 0, l("Who ate my cake?"), 5), (4, 1, 0, 0), (1, 0, l("It was me. I'm sorry."), 2)],
        vec![(0, 0, l("I missed you."), 2), (1, 0, l("Let's share it."), 0), (0, 0, l("Take my hand."), 0), (1, 0, l("I forgive you."), 0)],
        vec![(4, 1, 0, 0), (0, 14, 0, 3), (1, 1, 0, 3), (0, 5, 0, 4), (1, 6, 0, 0), (4, 2, 0, 0)],
        vec![(0, 9, 0, 0), (4, 9, 0, 0), (4, 10, 0, 0), (4, 11, 0, 0), (4, 12, 0, 0)],
        vec![(0, 7, 0, 1), (1, 7, 0, 1), (2, 7, 0, 1), (3, 7, 0, 1)],
        vec![(0, 0, l("Quack."), 0), (1, 0, l("Quack."), 0), (0, 5, l("Quack."), 0), (1, 0, l("Moo?"), 0)],
        vec![(0, 7, 0, 0), (1, 7, 0, 0), (0, 5, 0, 0), (1, 5, 0, 0), (0, 6, 0, 0), (1, 6, 0, 0), (0, 3, 0, 0), (1, 4, 0, 0)],
        vec![(0, 13, 0, 0), (4, 7, 0, 0), (1, 13, 0, 0)],
        vec![
            (0, 0, l("Quack."), 0), (1, 0, l("Moo?"), 0), (0, 0, l("Boing!"), 0), (1, 0, l("Behind you!"), 0), (0, 0, l("Nobody move!"), 0), (1, 0, l("It's alive!"), 0),
            (0, 0, l("I missed you."), 0), (1, 0, l("Let's share it."), 0), (0, 0, l("Home at last."), 0), (4, 5, 0, 0),
        ],
    ]
}

#[test]
fn a_show_can_be_written_for_every_goal() {
    let c = content();
    let plans = plans(&c);
    assert_eq!(plans.len(), c["goals"].as_array().unwrap().len());
    let mut game = fresh();
    for (i, plan) in plans.iter().enumerate() {
        tap(&mut game, "shelf1");
        tap(&mut game, &format!("goal{i}"));
        tap(&mut game, "take");
        // A show that isn't what was asked for gets roses, and no star
        tap(&mut game, "play");
        play_out(&mut game);
        assert_eq!(game.state()["stars"].as_array().unwrap().len(), i, "goal {i} is met by the first step alone");
        tap(&mut game, "write");
        write(&mut game, plan);
        tap(&mut game, "play");
        play_out(&mut game);
        assert_eq!(game.state()["stars"].as_array().unwrap().len(), i + 1, "goal {i}");
        // Undo can't take it back
        while game.undo().unwrap() {}
        assert_eq!(game.state()["stars"].as_array().unwrap().len(), i + 1);
        tap(&mut game, "home");
        // (The wall has room for six)
        tap(&mut game, "shelf0");
        tap(&mut game, "bin0");
        tap(&mut game, "bin0");
        assert_eq!(game.state()["shows"][0], "");
    }
}

#[test]
fn a_link_brings_the_show_as_it_was() {
    let c = content();
    for show in c["shows"].as_array().unwrap() {
        let code = show["code"].as_str().unwrap();
        let mut game = fresh();
        let wall = game.state()["shows"].clone();
        game.open_link(code).unwrap();
        assert_eq!(game.status().unwrap().link, code);
        assert_eq!(game.state()["screen"], "play");
        play_out(&mut game);
        // Watching it writes nothing on the wall, until it's kept
        assert_eq!(game.state()["shows"], wall);
        tap(&mut game, "keepit");
        assert_eq!(game.state()["shows"][0], code);
        assert_eq!(game.state()["screen"], "edit");
        assert!(common::read(ID, "guide.json").len() < 50_000 && code.len() < 200);
    }
}

#[test]
fn what_isnt_a_show_is_turned_away() {
    let good = content()["shows"][0]["code"].as_str().unwrap().to_string();
    let mut bad = vec![String::new(), "T".into(), "D".to_string() + &good[1..], good[..good.len() - 1].into(), good.clone() + "A", good.clone() + "!!!!!", format!("{good}{}", "AAAAA".repeat(40)), "é".repeat(20)];
    // Any one letter as high as it goes, where the lists are shorter than that
    for i in 1..15 {
        bad.push(format!("{}_{}", &good[..i], &good[i + 1..]));
    }
    // A line past the last, somebody who isn't there, and a stage that talks
    for beat in ["AAB_A", "CAAAA", "EAABA", "E_AAA", "AAAAJ", "AQAAA"] {
        bad.push(good.clone() + beat);
    }
    let mut game = fresh();
    for code in bad {
        game.open_link(&code).unwrap();
        assert_eq!(game.state()["screen"], "home", "{code} was let in");
        game.items(false).unwrap();
    }
    game.open_link(&good).unwrap();
    assert_eq!(game.state()["screen"], "play");
}

#[test]
fn everything_there_is_can_be_played() {
    let c = content();
    let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_".as_bytes();
    let count = |name: &str| c[name].as_array().unwrap().len();
    let mut beats: Vec<Beat> = (0..count("moves")).flat_map(|m| [(0, m, 0, m % count("moods")), (1, m, 0, 0), (0, 4, 0, 0)]).collect();
    beats.extend((0..count("effects") + count("places")).map(|m| (4, m, 0, 0)));
    beats.extend((1..c["line_count"].as_u64().unwrap() as usize).map(|l| (l % 2, l % 16, l, l % 8)));
    let mut worn = 0;
    for part in beats.chunks(30) {
        let mut code: Vec<u8> = vec![b'T', letters[worn % count("places")], b'C'];
        for _ in 0..2 {
            for (list, step) in [("colors", 1), ("marks", 1), ("eyes", 1), ("hats", 1), ("extras", 1), ("names", 1)] {
                code.push(letters[worn * step % count(list)]);
            }
            worn += 1;
        }
        for &(who, does, says, feels) in part {
            code.extend([who, does, says / 64, says % 64, feels].map(|n| letters[n]));
        }
        let mut game = fresh();
        game.open_link(std::str::from_utf8(&code).unwrap()).unwrap();
        assert_eq!(game.state()["screen"], "play");
        play_out(&mut game);
        // The house took it as it does when the show is hurried along
        let took = game.state()["took"].clone();
        tap(&mut game, "again");
        for _ in 0..400 {
            if game.state()["screen"] == "end" {
                break;
            }
            game.act(&json!(["wait", 0.5])).unwrap();
            if game.state()["screen"] == "play" && game.state()["run"]["phase"] == "beat" {
                tap(&mut game, "skip");
            }
        }
        assert_eq!(game.state()["took"], took);
    }
    assert!(worn >= 6);
}

#[test]
fn everybody_can_be_dressed_in_everything() {
    let c = content();
    let mut game = fresh();
    tap(&mut game, "slot0");
    tap(&mut game, "tab_who");
    tap(&mut game, "dressup");
    for (tab, (list, part)) in [("colors", "c"), ("marks", "m"), ("eyes", "e"), ("hats", "h"), ("extras", "x"), ("names", "n")].into_iter().enumerate() {
        tap(&mut game, &format!("dress{tab}"));
        for i in (0..c[list].as_array().unwrap().len()).rev() {
            let id = format!("wear{i}");
            tap(&mut game, &id);
            assert_eq!(game.state()["show"]["cast"][0][part], i);
        }
    }
    tap(&mut game, "done");
    assert_eq!(game.state()["screen"], "edit");
}

#[test]
fn steps_move_and_go_and_undo_brings_them_back() {
    let c = content();
    let mut game = fresh();
    tap(&mut game, "slot3");
    write(&mut game, &[(0, 9, line(&c, "Quack."), 0), (2, 5, line(&c, "Moo?"), 1), (4, 3, 0, 0)]);
    let beats = |game: &Player| game.state()["show"]["beats"].clone();
    let before = beats(&game);
    tap(&mut game, "tab_who");
    tap(&mut game, "sooner");
    assert_eq!(beats(&game), json!([before[0], before[2], before[1]]));
    tap(&mut game, "remove");
    assert_eq!(beats(&game).as_array().unwrap().len(), 2);
    assert!(game.undo().unwrap() && game.undo().unwrap());
    assert_eq!(beats(&game), before);
    // The poster on the wall always has what's written
    assert_eq!(game.state()["shows"][3], game.status().unwrap().link.as_str());
    // Somebody sent home leaves their lines to another
    tap(&mut game, "beat1");
    tap(&mut game, "tab_who");
    let cast = game.state()["show"]["cast"].as_array().unwrap().len();
    tap(&mut game, "sendoff");
    assert_eq!(game.state()["show"]["cast"].as_array().unwrap().len(), cast - 1);
    assert_eq!(beats(&game)[1], json!([1, before[1][1], before[1][2], before[1][3]]));
    // A poster that's taken down comes back too
    tap(&mut game, "home");
    let wall = game.state()["shows"].clone();
    tap(&mut game, "bin3");
    assert_eq!(game.state()["shows"], wall);
    tap(&mut game, "bin3");
    assert_eq!(game.state()["shows"][3], "");
    assert!(game.undo().unwrap());
    assert_eq!(game.state()["shows"], wall);
}

#[test]
fn a_full_wall_is_kept_small_and_nothing_pushes_a_show_off_it() {
    let c = content();
    let mut game = fresh();
    for slot in 0..6 {
        tap(&mut game, &format!("slot{slot}"));
        while game.state()["show"]["beats"].as_array().unwrap().len() < 30 {
            tap(&mut game, "add");
        }
        // (No more fit)
        assert!(!has_spot(&mut game, "add"));
        game.key("n").unwrap();
        assert_eq!(game.state()["show"]["beats"].as_array().unwrap().len(), 30);
        tap(&mut game, "home");
    }
    let wall = game.state()["shows"].clone();
    let saved = game.save();
    assert!(saved.len() < 20_000, "{} letters", saved.len());
    let mut other = open(ID, 0, 5).unwrap();
    assert!(other.restore(&saved).unwrap());
    assert_eq!(other.state()["shows"], wall);
    other.open_link(c["shows"][1]["code"].as_str().unwrap()).unwrap();
    tap(&mut other, "stop");
    tap(&mut other, "keepit");
    assert_eq!(other.state()["shows"], wall);
    tap(&mut other, "home");
    tap(&mut other, "shelf1");
    tap(&mut other, "goal0");
    tap(&mut other, "take");
    assert_eq!(other.state()["shows"], wall);
}

#[test]
fn nobody_stands_in_front_of_another() {
    let c = content();
    for show in c["shows"].as_array().unwrap() {
        let mut game = fresh();
        game.open_link(show["code"].as_str().unwrap()).unwrap();
        for _ in 0..400 {
            let state = game.state();
            if state["screen"] == "end" {
                break;
            }
            let on: Vec<f64> = state["run"]["now"]["all"].as_array().unwrap().iter().filter(|a| a["on"] == true).map(|a| a["x"].as_f64().unwrap()).collect();
            for (i, x) in on.iter().enumerate() {
                assert!(on[..i].iter().all(|other| (other - x).abs() > 0.5), "{}: {on:?}", show["name"]);
            }
            game.act(&json!(["wait", 0.5])).unwrap();
        }
    }
}

#[test]
fn it_can_be_written_and_played_with_keys_alone() {
    let mut game = fresh();
    tap(&mut game, "slot0");
    game.key("n").unwrap();
    assert_eq!(game.state()["show"]["beats"].as_array().unwrap().len(), 2);
    game.key("p").unwrap();
    assert_eq!(game.state()["screen"], "play");
    game.key("m").unwrap();
    assert_eq!(game.state()["screen"], "edit");
    game.key("m").unwrap();
    assert_eq!(game.state()["screen"], "home");
}
