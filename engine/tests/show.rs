//! Movement that's only for show, and solid things.

use fabric_engine_web::{Air, Camera, Face, Form, Item, Kind, Look, MOODS, Player, PointerPhase, Shape, outer_sides, triangles};
use serde_json::json;

fn game(script: &str) -> Player {
    let data = json!({
        "name": "Test", "background": "paper", "height": 1.0, "undo": true,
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
        Camera { from: [2.0, 3.0, 4.0], to: [0.0, 0.0, 0.0], angle: 45.0, wide: 0.0, up: fabric_engine_web::UPRIGHT },
        Camera { from: [2.0, 2.0, 2.0], to: [0.0, 0.5, 0.0], angle: 0.0, wide: 3.0, up: fabric_engine_web::UPRIGHT },
        Camera { from: [0.0, 5.0, 0.0], to: [0.0, 0.0, 0.0], angle: 30.0, wide: 0.0, up: fabric_engine_web::UPRIGHT },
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
fn a_tree_stands_where_it_is_put_and_keeps_its_shape_for_its_seed() {
    let tree = |more: &str| {
        let mut game = game(&format!("fn start(p) {{ #{{ }} }} fn draw() {{ camera(0, 2, 9, 0, 1, 0, 40); solid_tree(#{{ y: 1, w: 2, h: 3, color: \"goo\", trunk: \"goo\", {more} }}); }} fn finished() {{ false }}"));
        game.items(false).map(|_| game.scene().unwrap().solids.clone())
    };
    for kind in ["leafy", "pine"] {
        let made = tree(&format!("kind: \"{kind}\", seed: 4")).unwrap();
        assert!(made.iter().any(|s| s.form == Form::Crown) && made.iter().any(|s| s.form == Form::Can), "{kind} has leaves and wood");
        let (low, high) = made.iter().filter(|s| s.roll == 0.0).fold((f32::MAX, f32::MIN), |(low, high), s| (low.min(s.at[1] - s.size[1] / 2.0), high.max(s.at[1] + s.size[1] / 2.0)));
        assert!((low - 1.0).abs() < 0.05 && (high - 4.0).abs() < 0.15, "{kind} goes from {low} to {high}");
        assert_eq!(made, tree(&format!("kind: \"{kind}\", seed: 4")).unwrap());
        assert_ne!(made, tree(&format!("kind: \"{kind}\", seed: 5")).unwrap());
    }
    assert!(tree("kind: \"palm\"").unwrap_err().contains("pine"));
}

#[test]
fn only_what_stands_on_the_board_casts_a_shadow() {
    let piece = Shape { kind: Kind::Oval, w: 0.1, h: 0.1, ..Shape::default() };
    assert!(piece.shadow().is_some());
    assert!(Shape { plain: true, ..piece }.shadow().is_none());
    assert!(Shape { sunk: true, ..piece }.shadow().is_none());
    assert!(Shape { kind: Kind::Rect, ..piece }.shadow().is_none(), "a board's square cells lie flat");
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
    let data = r##"{ "name": "Test", "background": "paper", "height": 1.0, "colors": { "paper": "#ffffff" }, "pieces": [] }"##;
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

/// A planet is one ball with its land's color along with it, and a glow around it when it has air. The sun goes where it's told.
#[test]
fn a_planet_floats_in_space_under_a_sun_that_moves() {
    let scene = |code: &str| {
        let mut player = game(&format!("fn start(p) {{ #{{ }} }} fn draw() {{ camera(0, 2, 4, 0, 0, 0, 40); {code} }} fn finished() {{ false }}"));
        player.items(false).unwrap();
        player.scene().unwrap()
    };
    let drawn = scene(r##"space("goo", "goo"); sunlight(0, 3, 4, 0.5); solid_planet(#{ size: 10, sea: "goo", land: "#ff8000", clouds: 0.5, lights: true, air: "goo" });"##);
    assert!(drawn.air.space && drawn.air.sun == Some(([0.0, 0.6, 0.8], 0.5)));
    let [ball, air] = &drawn.solids[..] else { panic!("{} solids", drawn.solids.len()) };
    assert_eq!((ball.look, ball.form, ball.lean), (Look::Planet, Form::Ball, [f32::from(0xff_u8) * 65536.0 + f32::from(0x80_u8) * 256.0, 6.5]));
    assert!(air.size[0] > ball.size[0] && air.color[3] < 0.5, "its air is a thin ball around it");
    let plain = scene(r#"sky("goo", "goo"); solid_planet(#{ size: 10 });"#);
    assert!(!plain.air.space && plain.air.sun.is_none() && plain.solids.len() == 1);
    let held = scene("solid_ball(#{}); no_shadows(); solid_ball(#{}); solid_ball(#{});");
    assert_eq!((plain.air.held_up, held.air.held_up), (None, Some(1)), "only what comes after casts none");
}

#[test]
fn a_scene_has_materials_haze_sky_and_a_bend() {
    let script = |draw: &str| format!("fn start(p) {{ #{{ }} }} fn draw() {{ camera(0, 2, 4, 0, 0, 0, 40); {draw} }} fn finished() {{ false }}");
    let mut scene = game(&script(r#"sky("goo", "goo"); haze("goo", 5, 20); bend(0.1, 0); solid_block(#{ look: "wood", color: "goo" }); solid_star(#{ look: "water", flow: 2, color: "goo" });"#));
    scene.items(false).unwrap();
    let drawn = scene.scene().unwrap();
    assert_eq!((drawn.solids[0].look, drawn.solids[1].flow), (Look::Wood, 2.0));
    assert!(drawn.air.sky.is_some() && drawn.air.haze.unwrap().2 == 20.0);
    let ahead = |camera: &Camera, air: &Air| camera.place(air.bent(camera, [0.0, 0.0, -6.0]), 1.0).unwrap()[0];
    assert!((ahead(&drawn.camera, &Air::default()) - 0.5).abs() < 0.001 && ahead(&drawn.camera, &drawn.air) > 0.6, "far things move to the right");
    for (draw, wanted) in [(r#"haze("goo", 20, 5);"#, "larger"), (r#"solid_ball(#{ look: "cheese", color: "goo" });"#, "stone")] {
        assert!(game(&script(draw)).items(false).unwrap_err().contains(wanted), "{draw}");
    }
}

#[test]
fn a_backdrop_shows_past_the_view_unless_there_are_solid_things() {
    let open = |backdrop: &str, draw: &str| {
        let data = json!({ "name": "Test", "background": "paper", "backdrop": backdrop, "colors": { "paper": "#ffffff" } });
        Player::new(&data.to_string(), &format!("fn start(puzzle) {{ #{{}} }} fn draw() {{ {draw} }} fn finished() {{ false }}"), 0, 1, "")
    };
    let margin = |backdrop: &str, draw: &str| {
        let mut game = open(backdrop, draw).unwrap();
        game.items(false).unwrap();
        game.margin()
    };
    assert_eq!(margin("", ""), 0.0);
    assert!(margin("meadow", "") > 0.0);
    // (A camera's view fills the picture, so nothing it shows would be where the script says)
    assert_eq!(margin("meadow", "camera_flat(1, 2, 2, 0, 0, 0, 3); solid_ball(#{ color: \"paper\" });"), 0.0);
    let problem = open("ocean", "").err().unwrap();
    assert!(problem.contains("no backdrop named ocean") && problem.contains("meadow"), "{problem}");
}

#[test]
fn a_framed_board_has_its_frame_over_the_cells_and_under_the_pieces() {
    let data = json!({
        "name": "Test", "background": "paper", "colors": { "paper": "#ffffff", "wood": "#9a5b34", "goo": "#e2574c" },
        "pieces": [{ "type": "grid", "x": 0, "y": 0, "w": 1, "h": 1, "rows": 2, "cols": 2, "fill": "paper", "frame": "wood" }]
    });
    let mut game = Player::new(&data.to_string(), "fn start(puzzle) { #{} } fn draw() { oval(0.1, 0.1, 0.2, 0.2, \"goo\"); } fn finished() { false }", 0, 1, "").unwrap();
    let seen = shapes(&mut game);
    let frame = seen.iter().position(|s| s.kind == Kind::Frame).unwrap();
    let last_cell = seen.iter().rposition(|s| s.kind == Kind::Rect).unwrap();
    let piece = seen.iter().position(|s| s.kind == Kind::Oval).unwrap();
    assert!(last_cell < frame && frame < piece);
}

#[test]
fn a_sign_there_is_none_of_is_refused_with_the_ones_there_are() {
    let script = |name: &str| format!("fn start(puzzle) {{ #{{}} }}\nfn draw() {{ sign(\"{name}\", 0, 0, 0.1, 0.1, \"goo\", 90); }}\nfn finished() {{ false }}");
    let mut whale = game(&script("whale"));
    let said = whale.items(false).unwrap_err();
    assert!(said.contains("whale") && said.contains("heart"), "{said}");
    let heart = shapes(&mut game(&script("heart"))).into_iter().find(|s| s.kind == Kind::Sign).unwrap();
    assert!((heart.angle - std::f32::consts::FRAC_PI_2).abs() < 0.001);
}

#[test]
fn a_tube_turns_at_square_corners_and_changes_color_along_the_way() {
    let mut game = game(r##"
fn start(puzzle) { #{} }
fn draw() {
    tube([[0.1, 0.1], [0.5, 0.1], [0.5, 0.5]], 0.1, "#ff0000", "#0000ff");
    // One point, or the same one twice, is nowhere to go.
    tube([[0.8, 0.8]], 0.1, "goo");
    tube([[0.8, 0.8], [0.8, 0.8]], 0.1, "goo");
}
fn finished() { false }"##);
    // (Without the shadows)
    let drawn: Vec<_> = shapes(&mut game).into_iter().filter(|s| s.soft == 0.0 && matches!(s.kind, Kind::Tube | Kind::Bend)).collect();
    assert_eq!(drawn.iter().filter(|s| s.kind == Kind::Bend).count(), 1);
    let straight: Vec<_> = drawn.iter().filter(|s| s.kind == Kind::Tube).collect();
    assert_eq!(straight.len(), 2);
    assert!(straight[0].color[0] > straight[1].color[0] && straight[0].color[2] < straight[1].color[2]);
    assert!(drawn.iter().all(|s| s.x < 0.7));
}

#[test]
fn a_wave_swings_by_itself_and_stays_still_for_less_motion() {
    const WAVES: &str = "fn start(puzzle) { #{} }\nfn draw() { rect(0.5 + wave(2, 1) * 0.1, 0, 0.1, 0.1, \"goo\"); }\nfn finished() { false }";
    let places = |calm: bool| {
        let mut game = game(WAVES);
        game.set_calm(calm);
        let places: Vec<f32> = (0..20).map(|_| { game.animate(0.2); shapes(&mut game).last().unwrap().x }).collect();
        (places, game.is_alive())
    };
    let (moving, alive) = places(false);
    assert!(alive && moving.iter().any(|x| *x > 0.55) && moving.iter().any(|x| *x < 0.45), "{moving:?}");
    assert!(moving.iter().all(|x| (0.4..=0.6).contains(x)));
    let (still, alive) = places(true);
    assert!(!alive && still.iter().all(|x| *x == 0.5), "{still:?}");
}

#[test]
fn an_idle_goo_breathes_and_acts_but_not_for_less_motion() {
    let bodies = |calm: bool| {
        let mut game = game(GOO);
        game.set_calm(calm);
        (0..400).map(|_| { game.animate(0.05); shapes(&mut game).into_iter().find(|s| s.kind == Kind::Goo).map(|s| [s.w, s.h, s.y]).unwrap() }).collect::<Vec<_>>()
    };
    let lively = bodies(false);
    assert!(lively.iter().any(|b| *b != lively[0]));
    assert!(lively.iter().all(|b| (0.15..0.6).contains(&b[1]) && b[2] > -0.3), "it stays near its own size and place");
    let calm = bodies(true);
    assert!(calm.iter().all(|b| *b == calm[0]));
}

#[test]
fn the_painting_is_drawn_apart_from_the_game_and_its_pieces_show_parts_of_it() {
    let mut game = game(r#"
fn start(puzzle) { #{ size: 0.4 } }
fn art() { plain_oval(0, 0, this.size, this.size, "goo"); }
fn draw() { art_piece(0.2, 0.2, 0.4, 0.4, [0, 0.5, 0.5, 0.5], [0, 1, -1, 0]); }
fn finished() { false }"#);
    let art = game.art().unwrap();
    assert!(matches!(art.as_slice(), [Item::Shape(oval)] if oval.kind == Kind::Oval && oval.w == 0.4));
    let drawn = shapes(&mut game);
    assert!(drawn.iter().all(|s| s.kind != Kind::Oval));
    let piece = drawn.iter().find(|s| s.kind == Kind::Piece).unwrap();
    assert_eq!(piece.color, [0.0, 0.5, 0.5, 0.5]);
    assert_eq!(piece.round, 3.0 + 9.0 * 2.0, "a tab on the right and a hollow below");
    assert!(piece.shadow().is_some(), "whichever part it shows");
}

#[test]
fn a_widened_camera_sees_more_around_the_same_view() {
    let point = [0.4, 0.3, -1.0];
    for angle in [0.0, 40.0] {
        let camera = fabric_engine_web::Camera { from: [0.0, 1.0, 6.0], to: [0.0; 3], angle, wide: 4.0, up: fabric_engine_web::UPRIGHT };
        let (before, after) = (camera.place(point, 1.0).unwrap(), camera.widened(2.0).place(point, 1.0).unwrap());
        for i in 0..2 {
            assert!(((after[i] - 0.5) * 2.0 - (before[i] - 0.5)).abs() < 0.0001, "half as far from the middle, at {angle} degrees");
        }
    }
}

#[test]
fn a_button_shows_a_sign_before_its_text_and_names_no_picture_there_is_not() {
    let open = |button: serde_json::Value| {
        let data = json!({ "name": "Test", "background": "#ffffff", "height": 1.0, "pieces": [button] });
        Player::new(&data.to_string(), "fn start(puzzle) { #{ } } fn draw() {} fn finished() { false }", 0, 1, "")
    };
    let mut both = open(json!({ "type": "button", "id": "go", "text": "Go", "picture": "check", "x": 0.2, "y": 0.4, "w": 0.6, "h": 0.2 })).unwrap();
    let items = both.items(false).unwrap();
    let sign = items.iter().find_map(|item| if let Item::Shape(s) = item && s.kind == Kind::Sign { Some(*s) } else { None }).unwrap();
    let text = items.iter().find_map(|item| if let Item::Text(t) = item { Some(t.clone()) } else { None }).unwrap();
    assert!(sign.x > 0.2 && sign.x + sign.w < text.x, "the sign is in the button, before the text");
    assert!(text.x < 0.8);
    assert!(open(json!({ "type": "button", "id": "go", "picture": "nothing", "x": 0.2, "y": 0.4, "w": 0.6, "h": 0.2 })).is_err());
}

#[test]
fn a_goo_with_no_body_is_only_a_face() {
    let mut game = game(r#"
fn start(puzzle) { #{ } }
fn draw() { goo(#{ x: 0.2, y: 0.2, size: 0.4, body: false }); }
fn finished() { false }"#);
    let items = game.items(false).unwrap();
    assert_eq!(items.iter().filter(|item| matches!(item, Item::Face(..))).count(), 1);
    assert!(!items.iter().any(|item| matches!(item, Item::Shape(s) if s.kind == Kind::Goo)));
}

#[test]
fn a_model_is_made_once_and_set_down_as_one_thing() {
    let mut game = game(r#"
fn start(puzzle) { #{ made: 0, turn: 0.0 } }
fn draw() {
    camera(0, 5, 5, 0, 0, 0, 40);
    if model("cart") {
        this.made += 1;
        solid_block(#{ x: 0, y: 0.5, z: 0, w: 1, h: 0.4, d: 2, color: "goo" });
        solid_ball(#{ x: 1, y: 0, z: 0, size: 0.5, color: "goo" });
        end_model();
    }
    solid_model("cart", #{ x: 10, y: 1, z: 3, turn: 90, size: 2 });
    solid_model("cart", #{ });
}
fn finished() { false }"#);
    for _ in 0..2 {
        game.items(false).unwrap();
        let solids = game.scene().unwrap().solids;
        assert_eq!(solids.len(), 4, "two pieces, set down twice, and not drawn where they were made");
        let near = |a: [f32; 3], b: [f32; 3]| (0..3).all(|i| (a[i] - b[i]).abs() < 0.0001);
        assert!(near(solids[0].at, [10.0, 2.0, 3.0]) && near(solids[0].size, [2.0, 0.8, 4.0]), "{:?}", solids[0]);
        // (Turned a quarter, what was at its right is at its back)
        assert!(near(solids[1].at, [10.0, 1.0, 1.0]), "{:?}", solids[1].at);
        assert!((solids[0].turn - std::f32::consts::FRAC_PI_2).abs() < 0.0001);
        assert_eq!(solids[2].at, [0.0, 0.5, 0.0]);
    }
    assert_eq!(game.state()["made"], 1);
}

#[test]
fn every_finger_on_the_board_is_told_apart() {
    use fabric_engine_web::PointerPhase::{Down, Move, Up};
    let data = r##"{"name": "Two hands", "background": "#ffffff", "height": 1}"##;
    let script = r#"
        fn start(puzzle) { #{ seen: [], presses: 0 } }
        fn spots() { [#{ id: "button", x: 0.0, y: 0.0, w: 0.2, h: 0.2, label: "A button" }] }
        fn on_press(x, y) { this.presses += 1; true }
        fn on_frame(seconds) { this.seen = fingers().map(|f| [f.id, f.x, f.y, f.from_x, f.from_y]); true }
        fn finished() { false }
        fn draw() { text("Turned", 0.5, 0.5, 0.1, "\#ffffff", 180); }
    "#;
    let mut game = Player::new(data, &script.replace("\\#", "#"), 0, 1, "").unwrap();
    let seen = |game: &mut Player| -> Vec<Vec<f64>> {
        game.frame(0.02).unwrap();
        serde_json::from_value(game.state()["seen"].clone()).unwrap()
    };
    game.touch(0, Down, 0.5, 0.75).unwrap();
    game.touch(7, Down, 0.5, 0.25).unwrap();
    game.touch(9, Down, 0.1, 0.1).unwrap();
    game.touch(7, Move, 0.25, 0.25).unwrap();
    game.touch(0, Move, 0.75, 0.75).unwrap();
    assert_eq!(seen(&mut game), [[0.0, 0.75, 0.75, 0.5, 0.75], [7.0, 0.25, 0.25, 0.5, 0.25]], "both, and not the one on a button");
    assert_eq!(game.state()["presses"], 1, "only the first presses");
    game.touch(0, Up, 0.75, 0.75).unwrap();
    game.touch(7, Move, 0.5, 0.5).unwrap();
    assert_eq!(seen(&mut game), [[7.0, 0.5, 0.5, 0.5, 0.25]]);
    game.touch(7, Up, 0.5, 0.5).unwrap();
    assert!(seen(&mut game).is_empty());
    game.items(false).unwrap();
}

/// Games count what they load, to know when to make a model or a land again, and that count begins anew with the game.
#[test]
fn starting_over_or_opening_a_save_leaves_nothing_made_before() {
    let script = r##"
        fn start(puzzle) { #{ made: 1, wide: 1.0, left: 9 } }
        fn on_key(key) { this.made += 1; this.wide = if key == "a" { 3.0 } else { 5.0 }; this.left = this.search("map" + this.made, "ways", [0], 50).left; true }
        fn ways(at) { if at[0] == this.wide.to_int() { return true; } if at[0] > 9 { return []; } [["on", [at[0] + 1]]] }
        fn draw() {
            camera(0, 5, 10, 0, 0, 0, 40);
            if model("thing", this.made) { solid_block(#{ w: this.wide }); end_model(); }
            solid_model("thing", #{ x: 0 });
            if new_shape("soft", this.made) { shape("soft", this.made, #{ parts: [#{ w: this.wide, h: 1, d: 1 }] }); }
            solid_shape("soft", #{ x: 0 });
        }
        fn finished() { false }"##;
    let mut game = Player::new(r##"{ "name": "Again", "background": "#ffffff" }"##, script, 0, 5, "").unwrap();
    let check = |game: &mut Player, wide: f32, left: i64| {
        game.items(false).unwrap();
        let scene = game.scene().unwrap();
        assert!((scene.solids[0].size[0] - wide).abs() < 0.001, "it's still {} wide, and not {wide}", scene.solids[0].size[0]);
let across = scene.shapes[0].high[0] - scene.shapes[0].low[0];
        assert!((across - wide).abs() < 1.0, "the shape is still {across} wide, and not {wide}");
        assert_eq!(game.state()["left"], left);
    };
    game.key("a").unwrap();
    let saved = game.save();
    check(&mut game, 3.0, 3);
    game.reset().unwrap();
    game.key("b").unwrap();
    check(&mut game, 5.0, 5);
    assert!(game.restore(&saved).unwrap());
    check(&mut game, 3.0, 3);
}

/// A game at rest asks for no more frames, and one opened from a save in the middle of a move has to.
#[test]
fn a_save_from_the_middle_of_a_move_goes_on_in_a_game_at_rest() {
    let script = r##"
        fn start(puzzle) { #{ left: 0.5 } }
        fn on_frame(seconds) { this.left = max(this.left - seconds, 0.0); this.left > 0.0 }
        fn draw() {}
        fn finished() { false }"##;
    let mut game = Player::new(r##"{ "name": "Rest", "background": "#ffffff" }"##, script, 0, 5, "").unwrap();
    let saved = game.save();
    while game.frame(0.05).unwrap() {}
    assert!(!game.is_moving());
    assert!(game.restore(&saved).unwrap());
    while game.frame(0.05).unwrap() {}
    assert_eq!(game.state()["left"], 0.0);
}

#[test]
fn stone_in_a_model_keeps_its_pattern_as_the_model_turns() {
    let laid = |place: &str| {
        let script = format!(r##"fn start(p) {{ #{{ }} }} fn draw() {{ camera(0, 2, 9, 0, 0, 0, 40); if model("wall") {{ solid_block(#{{ x: 0, look: "stone", color: "goo" }}); solid_block(#{{ x: 1, y: 2, turn: 90, look: "stone", color: "goo" }}); end_model(); }} solid_model("wall", #{{ {place} }}); }} fn finished() {{ false }}"##);
        let mut scene = game(&script);
        scene.items(false).unwrap();
        scene.scene().unwrap().solids.iter().map(|s| s.flow).collect::<Vec<_>>()
    };
    let still = laid("");
    assert_eq!(still, laid("x: 3, y: 0.4, roll: 35, turn: 20"));
    assert!(still[0] >= 2048.0 && still[0] != still[1]);
}
