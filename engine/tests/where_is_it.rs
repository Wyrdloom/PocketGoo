//! Where Is It?: its map can be zoomed and moved, and it plays itself for somebody to watch.

mod common;
use serde_json::Value;
use common::{open, press_spot};
use fabric_engine_web::{Item, Kind, Player, PointerPhase};

#[test]
fn a_demo_plays_by_itself() {
    let mut game = open("where-is-it", 0, 5).unwrap();
    // Started in the middle of a game, with a pin down
    common::press(&mut game, 0.1, 0.43);
    press_spot(&mut game, "check");
    // The demo's list has nothing of the players', so it can't show today's puzzle or their next one
    let names = |list: &str| -> std::collections::HashSet<String> { game.data().content[list].as_array().unwrap().iter().map(|one| one["name"].to_string()).collect() };
    assert!(names("places").is_disjoint(&names("demo")), "the demo's list has some of the players'");
    game.set_demo(true);
    let (mut ends, mut ended, mut frames) = (0, false, 0);
    let (mut dragged, mut clue) = (std::collections::BTreeSet::new(), false);
    while ends < 2 || ended {
        frames += 1;
        assert!(frames < 6_000, "it stopped going on: {}", game.state());
        game.frame(0.05).unwrap();
        if frames % 10 == 0 {
            game.items(false).unwrap();
            // (Nothing pressed reaches it)
            assert!(!game.pointer(PointerPhase::Down, 0.5, 0.4).unwrap());
            assert!(!game.key("Enter").unwrap());
        }
        assert!(!game.is_finished(), "a demo never ends for the page");
        let state = game.state();
        let own: Vec<&Value> = game.data().content["demo"].as_array().unwrap().iter().map(|one| &one["name"]).collect();
        for shown in state["places"].as_array().unwrap().iter().map(|one| &one["name"]) {
            assert!(own.contains(&shown), "it showed what can be in a daily round: {shown}");
        }
        if state["demo_aim"] == "drag" && state["pin"].is_object() { dragged.insert(state["pin"]["x"].to_string()); }
        clue |= state["clue"].is_object();
        let at_end = state["demo_aim"] == "end";
        if at_end && !ended {
            game.items(false).unwrap();
            ends += 1;
            // All five places found, one of them with a clue, which halves its points
            assert_eq!(state["tried"].as_array().unwrap().len(), 5);
            assert_eq!(state["points"], 4500, "it doesn't play very well");
        }
        // (It goes on from a new game, not the one that was being played)
        if ended && !at_end {
            assert_eq!((&state["round"], &state["points"]), (&0.into(), &0.into()));
        }
        ended = at_end;
    }
    assert!(clue && dragged.len() > 20, "the pin is dragged, and a clue asked for");
}

/// Where the pin is on the map, and the view: the place in its middle and how much bigger it is.
fn now(game: &Player) -> ([f64; 2], [f64; 3]) {
    let state = game.state();
    let n = |one: &Value, name: &str| one[name].as_f64().unwrap_or(f64::NAN);
    let view = if state["view"].is_object() { [n(&state["view"], "x"), n(&state["view"], "y"), n(&state["view"], "z")] } else { [0.5, 0.4, 1.0] };
    ([n(&state["pin"], "x"), n(&state["pin"], "y")], view)
}

/// What's on the map where the window shows something.
fn under(game: &Player, x: f64, y: f64) -> [f64; 2] {
    let (_, [vx, vy, z]) = now(game);
    [(x - 0.5) / z + vx, (y - 0.53) / z + vy]
}

fn close(a: [f64; 2], b: [f64; 2]) -> bool { (a[0] - b[0]).hypot(a[1] - b[1]) < 0.002 }

/// Until it has stopped moving by itself.
fn rest(game: &mut Player) { for _ in 0..200 { if !game.frame(0.03).unwrap() { return; } } panic!("It never came to rest: {}", game.state()); }

#[test]
fn a_pin_goes_where_it_is_tapped_however_the_map_is_zoomed() {
    let mut game = open("where-is-it", 0, 5).unwrap();
    for _ in 0..3 { press_spot(&mut game, "in"); }
    press_spot(&mut game, "right");
    press_spot(&mut game, "up");
    rest(&mut game);
    let (_, view) = now(&game);
    assert!(view[2] > 4.0 && view[0] > 0.52 && view[1] < 0.39, "{view:?}");
    let wanted = under(&game, 0.3, 0.7);
    common::press(&mut game, 0.3, 0.7);
    assert!(close(now(&game).0, wanted) && now(&game).1 == view, "the map stays while the pin drops");
    // Dragging the pin moves it finely, and dragging the map leaves it
    let drag = |game: &mut Player, from: [f32; 2], to: [f32; 2]| for (phase, [x, y]) in [(PointerPhase::Down, from), (PointerPhase::Move, to), (PointerPhase::Up, to)] { game.pointer(phase, x, y).unwrap(); };
    drag(&mut game, [0.31, 0.68], [0.41, 0.68]);
    let pin = now(&game).0;
    assert!(close(pin, [wanted[0] + 0.1 / view[2], wanted[1]]), "{pin:?}");
    drag(&mut game, [0.8, 0.4], [0.7, 0.5]);
    let (after, moved) = now(&game);
    assert!(after == pin && close([moved[0], moved[1]], [view[0] + 0.1 / view[2], view[1] - 0.1 / view[2]]), "{moved:?}");
    press_spot(&mut game, "whole");
    rest(&mut game);
    assert_eq!(now(&game), (pin, [0.5, 0.4, 1.0]));
}

#[test]
fn two_fingers_zoom_what_is_between_them_and_leave_the_pin() {
    let mut game = open("where-is-it", 0, 5).unwrap();
    common::press(&mut game, 0.2, 0.5);
    let pin = now(&game).0;
    let between = under(&game, 0.6, 0.5);
    for (finger, phase, x, y) in [(1, PointerPhase::Down, 0.55, 0.5), (2, PointerPhase::Down, 0.65, 0.5)] { game.touch(finger, phase, x, y).unwrap(); }
    game.frame(0.016).unwrap();
    for step in 1..=10 {
        let apart = 0.05 + step as f32 * 0.015;
        game.touch(1, PointerPhase::Move, 0.6 - apart, 0.5).unwrap();
        game.touch(2, PointerPhase::Move, 0.6 + apart, 0.5).unwrap();
        game.frame(0.016).unwrap();
    }
    let zoom = now(&game).1[2];
    assert!((zoom - 4.0).abs() < 0.05 && close(under(&game, 0.6, 0.5), between), "{zoom}");
    // The finger that's left doesn't drag the map or drop a pin
    let view = now(&game).1;
    game.touch(1, PointerPhase::Up, 0.4, 0.5).unwrap();
    game.frame(0.016).unwrap();
    game.touch(2, PointerPhase::Move, 0.7, 0.6).unwrap();
    game.touch(2, PointerPhase::Up, 0.7, 0.6).unwrap();
    game.frame(0.016).unwrap();
    assert_eq!(now(&game), (pin, view));
    // And the next one is a tap again
    let wanted = under(&game, 0.5, 0.6);
    common::press(&mut game, 0.5, 0.6);
    assert!(close(now(&game).0, wanted));
}

#[test]
fn the_map_never_leaves_its_window_or_the_world() {
    let mut game = open("where-is-it", 0, 5).unwrap();
    for _ in 0..8 { press_spot(&mut game, "in"); }
    for way in ["left", "up", "right", "down"] {
        for _ in 0..60 { press_spot(&mut game, way); }
        rest(&mut game);
        let [x, y, z] = now(&game).1;
        assert!(z <= 10.0 && x - 0.5 / z >= -1e-6 && x + 0.5 / z <= 1.000001 && y - 0.33 / z >= 0.2 - 1e-6 && y + 0.33 / z <= 0.600001, "{way}: {x} {y} {z}");
        for item in game.items(false).unwrap() {
            let Item::Shape(s) = item else { continue };
            if s.kind == Kind::Corners && s.y > 0.1 && s.y < 0.99 { for [x, y] in [[s.x, s.y], [s.w, s.h], s.third] { assert!((-1e-4..=1.0001).contains(&x) && (0.1999..=0.8601).contains(&y) || y > 0.87, "land at {x}, {y}"); } }
        }
    }
}

#[test]
fn a_triangle_cut_to_a_box_keeps_what_was_inside() {
    use fabric_engine_web::{Shape, cut_to};
    let area = |s: &Shape| ((s.w - s.x) * (s.third[1] - s.y) - (s.third[0] - s.x) * (s.h - s.y)).abs() / 2.0;
    // Right-angled, from the box's middle to past two of its sides
    let shape = Shape { kind: Kind::Corners, x: 0.5, y: 0.5, w: 2.5, h: 0.5, third: [0.5, 2.5], outer: 7, ..Shape::default() };
    let parts = cut_to(&shape, [0.0, 0.0, 1.0, 1.0]);
    assert!((parts.iter().map(area).sum::<f32>() - 0.25).abs() < 1e-5);
    // The two sides still inside are the outline's, and those the box cut aren't
    assert_eq!(parts.iter().map(|s| s.outer.count_ones()).sum::<u32>(), 2);
    assert!(cut_to(&shape, [3.0, 3.0, 4.0, 4.0]).is_empty());
    assert_eq!(cut_to(&shape, [0.0, 0.0, 3.0, 3.0]), vec![shape]);
}

#[test]
fn on_a_wide_screen_the_map_fills_it_and_everything_can_still_be_pressed() {
    for beside in [0.3_f32, 0.55, 0.9] {
        let mut game = open("where-is-it", 0, 5).unwrap();
        game.set_spare([beside, 0.0]).unwrap();
        let across = (0.94 + beside * 2.0).min(2.02);
        for round in 0..2 {
            let place = game.state()["places"][round].clone();
            let (lat, lon) = (place["lat"].as_f64().unwrap() as f32, place["lon"].as_f64().unwrap() as f32);
            common::press(&mut game, 0.5 + lon / 360.0 * across, 0.595 + ((84.0 - lat) / 360.0 - 0.2) * across);
            // Nothing lies over anything else, or past the screen's sides
            let spots: Vec<_> = game.spots().iter().map(|s| (s.id.clone(), s.x, s.y, s.w, s.h)).collect();
            assert!(spots.iter().any(|s| s.0 == "check") && spots.iter().any(|s| s.0 == "clue"));
            for (i, a) in spots.iter().enumerate() {
                assert!(a.1 > -beside && a.1 + a.3 < 1.0 + beside && a.2 > 0.99 && a.2 + a.4 < 1.16, "{a:?}");
                for b in &spots[i + 1..] { assert!(a.1 + a.3 < b.1 || b.1 + b.3 < a.1, "{a:?} {b:?}"); }
            }
            press_spot(&mut game, "check");
            assert_eq!(game.state()["points"], (round + 1) * 1000, "{place} at {beside}");
            press_spot(&mut game, "next");
            rest(&mut game);
        }
        // The whole of a detailed map is a lot to draw, at any size
        for zoom in 0..8 {
            let many = game.items(false).unwrap().len();
            assert!(many < 6500, "{many} things after {zoom} at {beside}");
            press_spot(&mut game, "in");
            rest(&mut game);
        }
        // Turned upright again, it's back as it was
        game.set_spare([0.0, 0.3]).unwrap();
        assert!(game.spots().iter().all(|s| s.x > 0.0 && s.x + s.w < 1.0));
    }
}
