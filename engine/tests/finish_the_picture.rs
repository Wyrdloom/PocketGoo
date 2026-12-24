//! Finish the Picture: one squiggle a day that's the same for everybody, a streak, and an album that always fits.

mod common;

use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::BTreeSet;

const TODAY: i64 = 20_811;

fn pass(player: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.05).round() as usize {
        player.frame(0.05).unwrap();
    }
}

fn begin(day: i64) -> Player {
    let mut player = open("finish-the-picture", 0, 5).unwrap();
    player.set_today(day);
    pass(&mut player, 1.0);
    press_spot(&mut player, "skip");
    player
}

fn tap(player: &mut Player, id: &str) {
    player.items(false).unwrap();
    press_spot(player, id);
}

fn has(player: &Player, id: &str) -> bool {
    player.spots().iter().any(|spot| spot.id == id)
}

/// A squiggle of the player's own, another one for each number.
fn draw(player: &mut Player, n: usize) {
    let at = |i: usize| { let a = (n * 37 + i * 41) as f32 / 30.0; let r = 0.08 + ((n * 13 + i * 7) % 36) as f32 / 100.0; (0.055 + (0.5 + a.sin() * r) * 0.89, 0.225 + (0.5 + a.cos() * r) * 0.89) };
    player.pointer(PointerPhase::Down, at(0).0, at(0).1).unwrap();
    for i in 0..40 {
        let (a, b, part) = (at(i / 5), at(i / 5 + 1), (i % 5) as f32 / 5.0);
        player.pointer(PointerPhase::Move, a.0 + (b.0 - a.0) * part, a.1 + (b.1 - a.1) * part).unwrap();
    }
    player.pointer(PointerPhase::Up, at(8).0, at(8).1).unwrap();
}

fn lines(player: &Player) -> usize {
    player.state()["art"]["lines"].as_array().unwrap().len()
}

fn pictures(player: &Player) -> Vec<Value> {
    player.state()["pictures"].as_array().unwrap().clone()
}

fn link(player: &mut Player) -> String {
    serde_json::to_value(player.status().unwrap()).unwrap()["link"].as_str().unwrap().to_string()
}

/// What an empty paper shows, for telling squiggles apart.
fn seen(player: &mut Player) -> String {
    format!("{:?}", player.items(true).unwrap().iter().filter(|i| format!("{i:?}").contains("Rect")).map(|i| format!("{i:?}")).collect::<Vec<_>>())
}

#[test]
fn a_squiggle_a_day_is_the_same_for_everybody_and_all_of_them_come() {
    let game: Value = serde_json::from_str(&read("finish-the-picture", "game.json")).unwrap();
    let mut first = BTreeSet::new();
    let mut player = begin(TODAY);
    for day in TODAY..TODAY + 25 {
        player.set_today(day);
        pass(&mut player, 0.1);
        tap(&mut player, "idea");
        let idea = player.state()["idea"].as_u64().unwrap() as usize;
        assert_eq!(idea, 1, "a new day has ideas of its own");
        first.insert(seen(&mut player));
        assert_eq!(player.state()["day"], -1);
    }
    assert_eq!(first.len(), 25);
    for squiggle in game["content"]["squiggles"].as_array().unwrap() {
        let ideas: BTreeSet<_> = squiggle["ideas"].as_array().unwrap().iter().map(|i| i.as_str().unwrap()).collect();
        assert_eq!(ideas.len(), 6, "{}", squiggle["name"]);
    }
    let (mut one, mut two) = (begin(TODAY), open("finish-the-picture", 0, 77).unwrap());
    two.set_today(TODAY);
    pass(&mut two, 1.0);
    press_spot(&mut two, "skip");
    draw(&mut one, 1);
    draw(&mut two, 1);
    for player in [&mut one, &mut two] { tap(player, "done"); }
    assert_eq!(link(&mut one), link(&mut two));
}

#[test]
fn a_finished_picture_keeps_the_streak_and_missed_days_can_be_drawn() {
    let mut player = begin(TODAY);
    tap(&mut player, "done");
    assert_eq!(player.state()["screen"], "paint", "there's nothing on it yet");
    draw(&mut player, 1);
    tap(&mut player, "done");
    pass(&mut player, 12.0);
    let state = player.state();
    assert_eq!((&state["screen"], &state["diary"]["days"], pictures(&player).len()), (&json!("show"), &json!([[TODAY, 2]]), 1));
    // An older one hangs beside it, and leaves the streak as it is
    tap(&mut player, "album");
    tap(&mut player, "back");
    for _ in 0..6 { tap(&mut player, "earlier"); }
    assert_eq!(player.state()["day"], TODAY - 6);
    player.items(false).unwrap();
    assert!(!has(&player, "earlier") && has(&player, "later"));
    draw(&mut player, 2);
    // (What's drawn is never lost by a tap on the arrows)
    tap(&mut player, "later");
    assert_eq!((lines(&player), &player.state()["day"]), (1, &json!(TODAY - 6)));
    tap(&mut player, "done");
    assert_eq!((pictures(&player).len(), &player.state()["diary"]["days"]), (2, &json!([[TODAY, 2]])));
    // The next day, after a night with something half done
    let mut player = begin(TODAY);
    draw(&mut player, 3);
    player.set_today(TODAY + 1);
    pass(&mut player, 0.2);
    assert_eq!((lines(&player), &player.state()["day"]), (1, &json!(TODAY)), "it's still yesterday's picture");
    tap(&mut player, "done");
    tap(&mut player, "album");
    tap(&mut player, "back");
    tap(&mut player, "later");
    assert_eq!((lines(&player), &player.state()["day"]), (0, &json!(-1)));
    draw(&mut player, 4);
    tap(&mut player, "done");
    assert_eq!(player.state()["diary"]["days"], json!([[TODAY + 1, 2]]));
}

#[test]
fn a_full_album_of_full_pictures_is_kept() {
    let mut player = begin(TODAY);
    for n in 0..12 {
        for i in 0..300 {
            let before = lines(&player);
            if i % 5 == 0 { tap(&mut player, ["brush_line", "brush_drip", "brush_glow", "brush_beads", "brush_goo"][(n + i / 5) % 5]); }
            draw(&mut player, n * 31 + i);
            player.frame(0.05).unwrap();
            if lines(&player) == before { break; }
            assert!(i < 299);
        }
        assert!(player.items(false).unwrap().len() < 8000);
        tap(&mut player, "done");
        pass(&mut player, 3.5);
        assert!(player.items(false).unwrap().len() < 8000);
        assert_eq!(pictures(&player).len(), n + 1);
        assert!(link(&mut player).len() <= 2000);
        tap(&mut player, "album");
        assert!(player.items(false).unwrap().len() < 8000);
        tap(&mut player, "back");
        tap(&mut player, "clean");
    }
    draw(&mut player, 1);
    tap(&mut player, "done");
    assert_eq!((pictures(&player).len(), &player.state()["screen"], lines(&player)), (12, &json!("album"), 1), "no room, and nothing is lost");
    assert!(serde_json::to_string(&player.state()).unwrap().len() < 90_000);
    let mut again = open("finish-the-picture", 0, 5).unwrap();
    again.set_today(TODAY);
    assert!(again.restore(&player.save()).unwrap());
    assert_eq!(again.state(), player.state());
    tap(&mut again, "picture4");
    tap(&mut again, "down");
    tap(&mut again, "rehang");
    assert_eq!(pictures(&again).len(), 12);
}

#[test]
fn a_picture_goes_by_link_and_asks_for_one_of_yours() {
    let mut player = begin(TODAY - 9);
    for n in 0..4 { draw(&mut player, n); }
    assert_eq!(link(&mut player), "", "nothing is sent while it's drawn");
    tap(&mut player, "done");
    let code = link(&mut player);
    assert!((50..=2000).contains(&code.len()));
    let mut other = begin(TODAY);
    assert!(other.open_link(&code).unwrap());
    assert_eq!((&other.state()["shown"], pictures(&other).len()), (&pictures(&player)[0], 0));
    tap(&mut other, "mine");
    assert_eq!((&other.state()["day"], lines(&other)), (&json!(TODAY - 9), 0));
    draw(&mut other, 8);
    // (Another link leaves what's on the paper)
    assert!(other.open_link(&code).unwrap());
    tap(&mut other, "mine");
    assert_eq!(lines(&other), 1);
    tap(&mut other, "done");
    assert_eq!((pictures(&other)[0]["day"].as_i64(), &other.state()["diary"]["days"]), (Some(TODAY - 9), &json!([])));
    for bad in ["", "A", "zzzzzzzzzzzzzzzz", "AAAle0AAAAA", "___ge2AB", &code[..code.len() - 1], &format!("{code}ga"), &format!("___{}", &code[3..])] {
        let mut player = begin(TODAY);
        let _ = player.open_link(bad);
        player.items(false).unwrap();
        assert_eq!(player.state()["screen"], "paint", "{bad}");
    }
}

#[test]
fn everything_can_be_drawn_with_keys() {
    let mut player = begin(TODAY);
    player.key("d").unwrap();
    player.key("Enter").unwrap();
    for key in ["ArrowRight", "ArrowDown"] {
        player.key(key).unwrap();
        pass(&mut player, 0.5);
        player.key_up(key);
    }
    player.key("Enter").unwrap();
    player.key("Escape").unwrap();
    player.key("i").unwrap();
    assert_eq!((lines(&player), &player.state()["idea"]), (1, &json!(1)));
    player.key("f").unwrap();
    assert_eq!((pictures(&player).len(), &player.state()["screen"]), (1, &json!("show")));
    player.key("Escape").unwrap();
    player.key("Escape").unwrap();
    assert_eq!(player.state()["screen"], "paint");
    player.key("u").unwrap();
    assert_eq!(lines(&player), 0);
}
