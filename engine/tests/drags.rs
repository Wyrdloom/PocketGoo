//! Games where something is dragged onto a place: whatever lands there on a phone held upright lands there sideways too, with
//! a finger where things show.

mod common;
use common::{games, many, open, press_spot, read};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::Value;

fn middle(player: &Player, id: &str) -> Option<[f32; 2]> {
    let [x, y, w, h] = player.spots().iter().find(|s| s.id == id).map(|s| player.shown_at([s.x, s.y, s.w, s.h]))?;
    Some([x + w / 2.0, y + (h / 2.0).min(0.02)])
}

/// What a drag from one place to another, by a finger, leaves changed. None when nothing is there to drop it on.
fn dragged(player: &mut Player, saved: &str, id: &str, over: &str) -> Option<Value> {
    assert!(player.restore(saved).unwrap());
    let from = middle(player, id)?;
    player.touch(0, PointerPhase::Down, from[0], from[1]).unwrap();
    player.touch(0, PointerPhase::Move, from[0], from[1] - 0.04).unwrap();
    player.items(false).unwrap();
    let to = middle(player, over);
    if let Some(to) = to {
        player.touch(0, PointerPhase::Move, to[0], to[1]).unwrap();
        player.items(false).unwrap();
        player.touch(0, PointerPhase::Up, to[0], to[1]).unwrap();
    } else {
        player.touch(0, PointerPhase::Cancel, from[0], from[1]).unwrap();
    }
    to.map(|_| player.state())
}

fn can_drag(player: &Player) -> Vec<String> {
    player.spots().iter().filter(|s| s.drag).map(|s| s.id.clone()).collect()
}

/// Plays by itself until there's something to drag.
fn ready(id: &str, seed: u64) -> Option<Player> {
    let mut player = open(id, 0, seed).unwrap();
    let mut random = Random::new(seed);
    for step in 0..600 {
        if can_drag(&player).len() > 1 && step > 3 {
            return Some(player);
        }
        let spots: Vec<String> = player.spots().iter().map(|s| s.id.clone()).collect();
        if !spots.is_empty() && step % 3 == 0 {
            press_spot(&mut player, &spots[random.below(spots.len())]);
        }
        player.frame(0.2).unwrap();
    }
    None
}

/// What a drop may change without landing: what's said of it, and what was last held.
const TOLD: [&str; 4] = ["says", "bump", "picked", "quip"];

#[test]
fn what_is_dragged_onto_a_place_lands_there_upright_and_sideways() {
    // (Goo Studio's goo is only turned by a drag, and Locked In's things go where they're used up close, which its own tests do)
    let list: Vec<String> = games().into_iter().map(|g| g.0).filter(|id| !["goo-studio", "locked-in"].contains(&id.as_str()) && read(id, "script.rhai").contains("fn on_drop(")).collect();
    many(list.len(), |i| {
        let id = &list[i];
        let mut player = ready(id, 5).unwrap_or_else(|| panic!("{id} has nothing to drag"));
        let saved = player.save();
        let mut landed = None;
        'all: for from in can_drag(&player) {
            let still = dragged(&mut player, &saved, &from, &from);
            assert!(player.restore(&saved).unwrap());
            // (What it can be dropped on may only show while it's held)
            let at = middle(&player, &from).unwrap();
            player.touch(0, PointerPhase::Down, at[0], at[1]).unwrap();
            player.touch(0, PointerPhase::Move, at[0], at[1] - 0.04).unwrap();
            let overs: Vec<String> = player.spots().iter().map(|s| s.id.clone()).filter(|over| *over != from).collect();
            player.touch(0, PointerPhase::Cancel, at[0], at[1]).unwrap();
            for over in overs {
                if let (Some(Value::Object(new)), Some(old)) = (dragged(&mut player, &saved, &from, &over), &still) {
                    if new.iter().any(|(key, value)| !TOLD.contains(&key.as_str()) && old[key.as_str()] != *value) {
                        landed = Some((from, over, Value::Object(new)));
                        break 'all;
                    }
                }
            }
        }
        let (from, over, upright) = landed.unwrap_or_else(|| panic!("{id}: nothing lands anywhere it's dragged"));
        player.set_spare([1.0, 0.0]).unwrap();
        assert_eq!(dragged(&mut player, &saved, &from, &over), Some(upright), "{id}: {from} dragged onto {over} lands upright, not sideways");
    });
}

/// Slides a finger between two places of the view, wherever they show, and says what that leaves.
fn slid(player: &mut Player, saved: &str, from: [f32; 2], to: [f32; 2]) -> Value {
    assert!(player.restore(saved).unwrap());
    let shown = |player: &Player, [x, y]: [f32; 2]| player.shown_at([x, y, 0.0, 0.0]);
    let at = shown(player, from);
    player.touch(0, PointerPhase::Down, at[0], at[1]).unwrap();
    for step in 1..=8 {
        let part = step as f32 / 8.0;
        let at = shown(player, [from[0] + (to[0] - from[0]) * part, from[1] + (to[1] - from[1]) * part]);
        player.touch(0, PointerPhase::Move, at[0], at[1]).unwrap();
    }
    let at = shown(player, to);
    player.touch(0, PointerPhase::Up, at[0], at[1]).unwrap();
    player.state()
}

/// Whether two states are the same, but for how a finger's place is rounded.
fn alike(a: &Value, b: &Value) -> bool {
    match (a, b) {
        (Value::Number(a), Value::Number(b)) => (a.as_f64().unwrap() - b.as_f64().unwrap()).abs() < 0.0001,
        (Value::Array(a), Value::Array(b)) => a.len() == b.len() && a.iter().zip(b).all(|(a, b)| alike(a, b)),
        (Value::Object(a), Value::Object(b)) => a.len() == b.len() && a.iter().all(|(key, a)| b.get(key).is_some_and(|b| alike(a, b))),
        _ => a == b,
    }
}

#[test]
fn a_finger_that_slides_does_the_same_upright_and_sideways() {
    let slides = |id: &str| { let s = read(id, "script.rhai"); s.contains("fn sideways()") && s.contains("fn on_move(") };
    let list: Vec<String> = games().into_iter().map(|g| g.0).filter(|id| slides(id)).collect();
    many(list.len(), |i| {
        let id = &list[i];
        let mut player = open(id, 0, 8).unwrap();
        let mut random = Random::new(8);
        player.set_spare([1.0, 0.0]).unwrap();
        for step in 0..240 {
            if player.is_sideways() && step > 60 {
                break;
            }
            let spots: Vec<String> = player.spots().iter().map(|s| s.id.clone()).collect();
            if !spots.is_empty() && step % 4 == 0 {
                press_spot(&mut player, &spots[random.below(spots.len())]);
            }
            player.frame(0.2).unwrap();
        }
        assert!(player.is_sideways(), "{id} is never side by side");
        let (saved, high) = (player.save(), player.height());
        for _ in 0..60 {
            let mut place = || [random.below(1000) as f32 / 1000.0, random.below(1000) as f32 / 1000.0 * high];
            let (from, to) = (place(), place());
            // (Only within one part: from one to another, a finger crosses other things sideways)
            assert!(player.restore(&saved).unwrap());
            player.set_spare([1.0, 0.0]).unwrap();
            let shown = |p: [f32; 2]| player.shown_at([p[0], p[1], 0.0, 0.0]);
            let (a, b) = (shown(from), shown(to));
            let within = (0..=8).all(|k| {
                let part = k as f32 / 8.0;
                let along = |p: f32, q: f32| p + (q - p) * part;
                let own = [along(from[0], to[0]), along(from[1], to[1])];
                let (seen, back) = (shown(own), player.under([along(a[0], b[0]), along(a[1], b[1])]));
                (seen[0] - along(a[0], b[0])).hypot(seen[1] - along(a[1], b[1])) < 0.001 && (back[0] - own[0]).hypot(back[1] - own[1]) < 0.001
            });
            if !within {
                continue;
            }
            let sideways = slid(&mut player, &saved, from, to);
            player.set_spare([0.0; 2]).unwrap();
            let upright = slid(&mut player, &saved, from, to);
            assert!(alike(&sideways, &upright), "{id}: a slide from {from:?} to {to:?} leaves {sideways} sideways and {upright} upright");
        }
        // (And wherever its parts show, such as a scene that moves with its camera, some slide does something)
        let does = (0..600).any(|_| {
            assert!(player.restore(&saved).unwrap());
            player.set_spare([1.0, 0.0]).unwrap();
            let before = player.state();
            let mut place = || [random.below(3000) as f32 / 1000.0 - 1.0, random.below(1000) as f32 / 1000.0 * high];
            let (from, to) = (place(), place());
            player.touch(0, PointerPhase::Down, from[0], from[1]).unwrap();
            player.touch(0, PointerPhase::Move, to[0], to[1]).unwrap();
            player.touch(0, PointerPhase::Up, to[0], to[1]).unwrap();
            player.state() != before
        });
        assert!(does, "{id}: no slide does anything sideways");
    });
}
