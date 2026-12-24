//! Mirror Paint: painting in eight mirrors, a gallery that always fits, and paintings as links.

mod common;

use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

type Flat = (f32, f32);

fn pass(player: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.05).round() as usize {
        player.frame(0.05).unwrap();
    }
}

fn begin() -> Player {
    let mut player = open("mirror-paint", 0, 5).unwrap();
    pass(&mut player, 0.5);
    press_spot(&mut player, "skip");
    player
}

fn tap(player: &mut Player, id: &str) {
    player.items(false).unwrap();
    press_spot(player, id);
}

/// A finger goes over places on the paper, each from 0 to 1.
fn line(player: &mut Player, points: &[Flat]) {
    let at = |p: &Flat| (0.045 + p.0 * 0.91, 0.125 + p.1 * 0.91);
    let (x, y) = at(&points[0]);
    player.pointer(PointerPhase::Down, x, y).unwrap();
    for two in points.windows(2) {
        for step in 1..=5 {
            let part = step as f32 / 5.0;
            let (x, y) = at(&(two[0].0 + (two[1].0 - two[0].0) * part, two[0].1 + (two[1].1 - two[0].1) * part));
            player.pointer(PointerPhase::Move, x, y).unwrap();
        }
    }
    let (x, y) = at(points.last().unwrap());
    player.pointer(PointerPhase::Up, x, y).unwrap();
}

fn lines(player: &Player) -> Vec<String> {
    player.state()["art"]["lines"].as_array().unwrap().iter().map(|l| l.as_str().unwrap().to_string()).collect()
}

fn pictures(player: &Player) -> Vec<Value> {
    player.state()["pictures"].as_array().unwrap().clone()
}

fn link(player: &mut Player) -> String {
    serde_json::to_value(player.status().unwrap()).unwrap()["link"].as_str().unwrap().to_string()
}

/// A squiggle that's another one for each number.
fn squiggle(n: usize) -> Vec<Flat> {
    (0..9).map(|i| { let a = (n * 37 + i * 41) as f32 / 30.0; let r = 0.08 + ((n * 13 + i * 7) % 36) as f32 / 100.0; (0.5 + a.sin() * r, 0.5 + a.cos() * r) }).collect()
}

/// Paints until the paper takes no more.
fn fill_up(player: &mut Player, brushes: &[&str]) {
    for n in 0..200 {
        let before = lines(player).len();
        tap(player, &format!("brush_{}", brushes[n % brushes.len()]));
        tap(player, &format!("ink{}", n % 12));
        line(player, &squiggle(n));
        pass(player, 0.1);
        if lines(player).len() == before {
            return;
        }
    }
    panic!("the paper never fills");
}

#[test]
fn every_mirror_shows_every_brush() {
    let mut player = begin();
    let mut one = None;
    for (way, copies) in [2, 4, 5, 10, 12, 16, 15, 7].into_iter().enumerate() {
        tap(&mut player, &format!("way{way}"));
        // Each line shows once in every part of the mirror
        tap(&mut player, "brush_line");
        line(&mut player, &[(0.5, 0.45), (0.56, 0.4)]);
        pass(&mut player, 1.0);
        let before = player.items(false).unwrap().len();
        line(&mut player, &[(0.5, 0.55), (0.56, 0.5)]);
        pass(&mut player, 1.0);
        let more = player.items(false).unwrap().len() - before;
        assert_eq!(more, *one.get_or_insert(more / copies) * copies, "way {way}");
        tap(&mut player, "clean");
        for brush in ["line", "goo", "glow", "beads", "drip", "fill", "erase"] {
            tap(&mut player, &format!("brush_{brush}"));
            let before = lines(&player).len();
            line(&mut player, &[(0.5, 0.3), (0.6, 0.35), (0.55, 0.2)]);
            pass(&mut player, 3.0);
            // (What drips from a line has strokes of its own)
            assert!(lines(&player).len() >= before + if brush == "drip" { 3 } else { 1 }, "{brush}");
            tap(&mut player, "undo");
            assert_eq!(lines(&player).len(), before, "{brush} is one step to undo");
        }
    }
}

#[test]
fn a_full_gallery_of_full_paintings_is_kept() {
    let mut player = begin();
    for n in 0..12 {
        tap(&mut player, &format!("way{}", n % 8));
        fill_up(&mut player, [&["goo", "drip"][..], &["line"], &["glow", "beads", "fill"]][n % 3]);
        // (The fullest painting is drawn in every mirror)
        for way in 0..8 {
            tap(&mut player, &format!("way{way}"));
            assert!(player.items(false).unwrap().len() < 8000);
        }
        tap(&mut player, &format!("way{}", n % 8));
        tap(&mut player, "keep");
        assert_eq!((pictures(&player).len(), player.state()["screen"].as_str().unwrap().to_string()), (n + 1, "show".to_string()));
        tap(&mut player, "gallery");
        assert!(player.items(false).unwrap().len() < 8000);
        tap(&mut player, "back");
        tap(&mut player, "clean");
        assert_eq!(lines(&player).len(), 0);
    }
    fill_up(&mut player, &["line"]);
    tap(&mut player, "keep");
    assert_eq!((pictures(&player).len(), &player.state()["screen"]), (12, &json!("gallery")), "there's no room for one more, and none is lost");
    let saved = player.save();
    println!("{} letters with a full gallery", saved.len());
    assert!(serde_json::to_string(&player.state()).unwrap().len() < 90_000);
    let mut again = open("mirror-paint", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), player.state());
    tap(&mut again, "picture3");
    pass(&mut again, 6.0);
    assert!(again.items(false).unwrap().len() < 8000);
    // Taken down, and hung up again
    tap(&mut again, "down");
    assert_eq!(pictures(&again).len(), 11);
    tap(&mut again, "rehang");
    assert_eq!(pictures(&again).len(), 12);
}

#[test]
fn a_painting_goes_by_link_and_leaves_mine_alone() {
    let mut player = begin();
    tap(&mut player, "way4");
    for n in 0..6 {
        tap(&mut player, ["brush_goo", "brush_glow", "brush_beads"][n % 3]);
        line(&mut player, &squiggle(n));
    }
    assert_eq!(link(&mut player), "", "nothing is sent while it's painted");
    tap(&mut player, "keep");
    let code = link(&mut player);
    assert!((50..=2000).contains(&code.len()), "{}", code.len());
    let mut other = begin();
    line(&mut other, &squiggle(9));
    let mine = lines(&other);
    assert!(other.open_link(&code).unwrap());
    assert_eq!(other.state()["shown"], pictures(&player)[0]);
    assert_eq!((lines(&other), pictures(&other).len()), (mine.clone(), 0));
    tap(&mut other, "hang");
    assert_eq!(pictures(&other), pictures(&player));
    // A copy to paint on, and what was on the paper comes back
    tap(&mut other, "copy");
    assert_eq!((lines(&other).len(), &other.state()["way"]), (6, &json!(4)));
    tap(&mut other, "undo");
    assert_eq!(lines(&other), mine);
    // Whatever somebody writes in an address, nothing breaks
    for bad in ["", "A", "zzzzzzzzzzzzzzzz", "AAle0AAAAA", "AAle0AB", "ABge2__ABCABC", &code[..code.len() - 1], &format!("{code}ga"), &code.replace('g', "q")] {
        let mut player = begin();
        let _ = player.open_link(bad);
        player.items(false).unwrap();
        assert_ne!(player.state()["screen"], "show", "{bad}");
    }
    // One that's too full has none, and says so
    tap(&mut player, "gallery");
    tap(&mut player, "back");
    fill_up(&mut player, &["line"]);
    tap(&mut player, "keep");
    assert!(link(&mut player).len() <= 2000);
}

#[test]
fn everything_can_be_painted_with_keys() {
    let mut player = begin();
    let hold = |player: &mut Player, key: &str, seconds: f32| {
        player.key(key).unwrap();
        pass(player, seconds);
        player.key_up(key);
    };
    player.key("d").unwrap();
    hold(&mut player, "ArrowUp", 0.4);
    player.key("Enter").unwrap();
    for key in ["ArrowRight", "ArrowDown", "ArrowLeft"] {
        hold(&mut player, key, 0.5);
    }
    player.key("Enter").unwrap();
    assert_eq!(lines(&player).len(), 1);
    player.key("Escape").unwrap();
    player.key("m").unwrap();
    assert_eq!(player.state()["way"], 6);
    player.key("k").unwrap();
    assert_eq!((pictures(&player).len(), &player.state()["screen"]), (1, &json!("show")));
    player.key("Escape").unwrap();
    player.key("Escape").unwrap();
    assert_eq!(player.state()["screen"], "paint");
    player.key("u").unwrap();
    assert_eq!(lines(&player).len(), 0);
}
