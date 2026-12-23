//! Movement that's only for show, and solid things.

use fabric_engine_web::{Camera, Face, Item, Kind, MOODS, Player, PointerPhase, Shape, Style, outer_sides, triangles};
use serde_json::json;

fn game(script: &str) -> Player {
    let data = json!({
        "name": "Test", "style": "glossy", "background": "paper", "height": 1.0, "undo": true,
        "colors": { "paper": "#ffffff", "goo": "#e2574c" }, "pieces": [{ "type": "grid", "x": 0, "y": 0, "w": 1, "h": 1, "rows": 2, "cols": 2 }]
    });
    Player::new(&data.to_string(), script, 0, 1, "").unwrap()
}

fn tap(game: &mut Player, x: f32, y: f32) {
    game.pointer(PointerPhase::Down, x, y).unwrap();
    game.pointer(PointerPhase::Up, x, y).unwrap();
}

fn shapes(game: &mut Player) -> Vec<Shape> {
    game.items(false).unwrap().into_iter().filter_map(|item| if let Item::Shape(s) = item { Some(s) } else { None }).collect()
}

const MOVES: &str = r#"
fn start(puzzle) { #{ x: 0.0 } }
fn on_tap(row, col) { this.x = col * 0.5; true }
fn draw() { rect(glide("x", this.x), 0, 0.1, 0.1, "goo"); }
fn finished() { false }
"#;

#[test]
fn a_piece_glides_to_its_new_place_and_back_on_undo() {
    let mut game = game(MOVES);
    assert_eq!(shapes(&mut game)[0].x, 0.0);
    assert!(!game.is_animating());
    tap(&mut game, 0.75, 0.25);
    assert_eq!(shapes(&mut game)[0].x, 0.0, "it starts from where it was");
    assert!(game.is_animating());
    game.animate(0.05);
    let part = shapes(&mut game)[0].x;
    assert!(part > 0.0 && part < 0.5, "{part}");
    for _ in 0..40 {
        game.animate(0.05);
    }
    assert_eq!(shapes(&mut game)[0].x, 0.5);
    assert!(!game.is_animating(), "it stops, so nothing is drawn when nothing moves");
    game.undo().unwrap();
    shapes(&mut game);
    assert!(game.is_animating());
}

#[test]
fn a_calm_game_puts_everything_in_place_at_once() {
    let mut game = game(MOVES);
    game.set_calm(true);
    game.enter();
    shapes(&mut game);
    tap(&mut game, 0.75, 0.25);
    assert_eq!(shapes(&mut game)[0].x, 0.5);
    assert!(!game.is_animating());
}

#[test]
fn a_win_throws_confetti_that_ends() {
    let mut game = game(r#"
        fn start(puzzle) { #{ won: false } }
        fn on_tap(row, col) { this.won = true; burst(0.5, 0.5, "goo", 10); rise("Yes", 0.5, 0.5, 0.1, "goo"); shake(1); true }
        fn draw() { }
        fn finished() { this.won }
    "#);
    assert!(shapes(&mut game).is_empty());
    tap(&mut game, 0.5, 0.5);
    assert!(game.has_won() && shapes(&mut game).len() > 50);
    for _ in 0..80 {
        game.animate(0.05);
    }
    assert!(shapes(&mut game).is_empty() && !game.is_animating());
}

#[test]
fn a_place_on_the_ground_is_seen_where_it_was_pressed() {
    for camera in [
        Camera { from: [2.0, 3.0, 4.0], to: [0.0, 0.0, 0.0], angle: 45.0, wide: 0.0 },
        Camera { from: [2.0, 2.0, 2.0], to: [0.0, 0.5, 0.0], angle: 0.0, wide: 3.0 },
        Camera { from: [0.0, 5.0, 0.0], to: [0.0, 0.0, 0.0], angle: 30.0, wide: 0.0 },
    ] {
        for (x, y) in [(0.5, 0.7), (0.2, 1.0), (0.9, 0.6)] {
            let ground = camera.ground(x, y, 1.4, 0.0).unwrap();
            let seen = camera.place(ground, 1.4).unwrap();
            assert!((seen[0] - x).abs() < 0.001 && (seen[1] - y).abs() < 0.001, "{camera:?}: {x}, {y} was seen at {seen:?}");
        }
    }
}

#[test]
fn solid_things_need_a_camera_and_go_with_the_drawing() {
    let mut solid = game(r#"
        fn start(puzzle) { #{ } }
        fn draw() { camera(3, 3, 3, 0, 0, 0, 40); solid_block(#{ size: 1, color: "goo" }); solid_ball(#{ x: 2, size: 0.5 }); solid_can(#{ z: 2, top: 0 }); }
        fn finished() { false }
    "#);
    solid.items(false).unwrap();
    assert_eq!(solid.scene().unwrap().solids.len(), 3);
    let mut flat = game(MOVES);
    flat.items(false).unwrap();
    assert!(flat.scene().is_none());
    let mut blind = game("fn start(p) { #{} } fn draw() { on_screen(0, 0, 0); } fn finished() { false }");
    assert!(blind.items(false).unwrap_err().contains("camera"));
}

#[test]
fn only_what_stands_on_the_board_casts_a_shadow() {
    let piece = Shape { kind: Kind::Oval, w: 0.1, h: 0.1, ..Shape::default() };
    assert!(piece.shadow(Style::Glossy).is_some());
    assert!(piece.shadow(Style::Flat).is_none());
    assert!(Shape { plain: true, ..piece }.shadow(Style::Glossy).is_none());
    assert!(Shape { sunk: true, ..piece }.shadow(Style::Glossy).is_none());
    assert!(Shape { kind: Kind::Rect, ..piece }.shadow(Style::Glossy).is_none(), "a board's square cells lie flat");
}

#[test]
fn a_picture_smooths_its_outline_and_not_the_cuts_inside_it() {
    let square = [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 1.0]];
    let sides: Vec<u32> = triangles(&square).into_iter().map(|part| outer_sides(&square, part).count_ones()).collect();
    assert_eq!(sides, [2, 2]);
}

const GOO: &str = r#"
fn start(puzzle) { #{ x: 0.0, won: false } }
fn on_tap(row, col) { this.x = col * 0.5; this.won = row == 1; true }
fn draw() { goo(#{ name: "goo", x: glide("x", this.x), y: 0.1, size: 0.3, color: "goo" }); }
fn finished() { this.won }
"#;

fn faces(game: &mut Player) -> Vec<Face> {
    game.items(false).unwrap().into_iter().filter_map(|item| if let Item::Face(_, face) = item { Some(face) } else { None }).collect()
}

/// Draws and steps until nothing moves, and says whether it did stop.
fn comes_to_rest(game: &mut Player) -> bool {
    for _ in 0..200 {
        shapes(game);
        if !game.is_animating() {
            return true;
        }
        game.animate(0.05);
    }
    false
}

#[test]
fn a_goo_wobbles_as_it_moves_and_then_rests() {
    let mut game = game(GOO);
    assert!(comes_to_rest(&mut game));
    let still = shapes(&mut game).into_iter().find(|s| s.kind == Kind::Goo).unwrap();
    tap(&mut game, 0.75, 0.25);
    let mut changed = false;
    for _ in 0..6 {
        let now = shapes(&mut game).into_iter().find(|s| s.kind == Kind::Goo).unwrap();
        changed |= now.w != still.w || now.round != still.round;
        game.animate(0.05);
    }
    assert!(changed, "its body moves, not only its place");
    assert!(comes_to_rest(&mut game), "nothing is drawn once it's still");
}

#[test]
fn only_a_game_with_goo_wakes_to_blink() {
    let mut plain = game(MOVES);
    shapes(&mut plain);
    assert!(plain.rest().is_none());
    let mut goo = game(GOO);
    assert!(comes_to_rest(&mut goo));
    assert!(goo.rest().is_some_and(|seconds| seconds > 0.0));
    goo.set_calm(true);
    shapes(&mut goo);
    assert!(goo.rest().is_none(), "a calm goo doesn't move by itself");
}

#[test]
fn a_calm_goo_changes_its_face_but_not_its_body() {
    let mut game = game(GOO);
    game.set_calm(true);
    let before = shapes(&mut game).into_iter().find(|s| s.kind == Kind::Goo).unwrap();
    let happy = faces(&mut game)[0].eyes;
    tap(&mut game, 0.75, 0.75);
    let after = shapes(&mut game).into_iter().find(|s| s.kind == Kind::Goo).unwrap();
    assert_eq!((before.w, before.h), (after.w, after.h));
    assert!(faces(&mut game)[0].eyes != happy, "it's glad of the win");
    assert!(!game.is_animating());
}

#[test]
fn a_mood_there_is_none_of_is_refused_with_the_ones_there_are() {
    let data = r##"{ "name": "Test", "style": "glossy", "background": "paper", "height": 1.0, "colors": { "paper": "#ffffff" }, "pieces": [] }"##;
    let script = r##"fn start(p) { #{} } fn finished() { false } fn draw() { goo(#{ x: 0, y: 0, size: 0.3, color: "paper", mood: "hungry" }); }"##;
    let said = match Player::new(data, script, 0, 1, "") {
        Err(said) => said,
        Ok(mut game) => game.items(false).unwrap_err(),
    };
    for mood in MOODS {
        assert!(said.contains(mood), "{said}");
    }
}

#[test]
fn a_goo_left_alone_always_opens_its_eyes_again() {
    let mut game = game(GOO);
    assert!(comes_to_rest(&mut game));
    let open = faces(&mut game)[0].lids;
    let (mut blinks, mut looks) = (0, 0);
    for _ in 0..60 {
        game.stir();
        // (However long a slow device takes between two drawings)
        let mut half = 0;
        while game.is_animating() {
            game.animate(0.05);
            let lids = faces(&mut game)[0].lids;
            blinks += usize::from(lids < open * 0.4);
            half += usize::from((lids - 0.5).abs() < 0.05);
            assert!(half < 200, "its eyes stay half closed");
        }
        looks += usize::from(half > 10);
        assert_eq!(faces(&mut game)[0].lids, open);
    }
    assert!(blinks > 0 && looks > 0, "{blinks} blinks and {looks} half-closed looks");
}
