//! Shadows that a game can measure, and turning things by hand.

use fabric_engine_web::{Player, shade::DOTS};
use serde_json::Value;

/// A game with some models, whose `draw` keeps numbers in the state's `out`.
fn play(draw: &str) -> Vec<f64> {
    let data = r##"{ "name": "Test", "background": "#ffffff", "height": 1, "colors": {}, "levels": [], "pieces": [] }"##;
    let script = format!(
        "fn start(puzzle) {{ #{{ out: [] }} }}\nfn finished() {{ false }}\nfn draw() {{}}\nfn on_key(key) {{
            if model(\"block\") {{ solid_block(#{{ w: 1, h: 1, d: 1 }}); end_model(); }}
            if model(\"long\") {{ solid_block(#{{ w: 2, h: 0.5, d: 0.5 }}); end_model(); }}
            if model(\"ball\") {{ solid_ball(#{{ size: 1 }}); end_model(); }}
            if model(\"cone\") {{ solid_can(#{{ w: 1, h: 1, top: 0 }}); end_model(); }}
            if model(\"star\") {{ solid_star(#{{ w: 1, h: 1, d: 0.3 }}); end_model(); }}
            {draw}
            true
        }}"
    );
    let mut player = Player::new(data, &script, 0, 1, "").unwrap();
    player.key("x").unwrap();
    player.state()["out"].as_array().unwrap().iter().map(|v: &Value| v.as_f64().unwrap()).collect()
}

fn near(value: f64, wanted: f64, by: f64) {
    assert!((value - wanted).abs() < by, "{value} isn't {wanted}");
}

#[test]
fn a_shadow_changes_as_a_thing_turns() {
    let out = play(
        "shade(\"goal\", [#{ model: \"long\" }], #{ wide: 4 });
         for turn in [0, 90, 180, 30] { shade(\"now\", [#{ model: \"long\", turn: turn }], #{ wide: 4 }); this.out.push(alike(\"now\", \"goal\")); }
         shade(\"now\", [#{ model: \"long\", roll: 90 }], #{ wide: 4 }); this.out.push(alike(\"now\", \"goal\"));",
    );
    near(out[0], 1.0, 0.001);
    // (From its end, a long block is a quarter as wide)
    near(out[1], 0.25, 0.03);
    near(out[2], 1.0, 0.01);
    assert!(out[3] < 0.999 && out[3] > 0.9);
    near(out[4], 0.25 / 1.75, 0.03);
}

#[test]
fn shapes_have_the_area_they_should() {
    // A block as wide as the thing covers 1, so how alike they are is the thing's part of that block
    let out = play(
        "shade(\"goal\", [#{ model: \"block\" }], #{ wide: 2 });
         for name in [\"ball\", \"cone\", \"star\"] { shade(\"now\", [#{ model: name, turn: 40 }], #{ wide: 2 }); this.out.push(alike(\"now\", \"goal\")); }",
    );
    near(out[0], std::f64::consts::FRAC_PI_4, 0.01);
    near(out[1], 0.5, 0.015);
    assert!(out[2] > 0.25 && out[2] < 0.45, "a star covers {}", out[2]);
}

#[test]
fn a_lamp_to_the_side_moves_a_shadow() {
    let out = play(
        "shade(\"goal\", [#{ model: \"ball\" }], #{ wide: 4 });
         shade(\"now\", [#{ model: \"ball\", z: 2 }], #{ wide: 4 }); this.out.push(alike(\"now\", \"goal\"));
         shade(\"now\", [#{ model: \"ball\", z: 2 }], #{ wide: 4, right: 0.25 }); this.out.push(alike(\"now\", \"goal\")); this.out.push(alike(\"now\", \"goal\", 0.2));
         shade(\"now\", [#{ model: \"ball\", z: 2, x: 0.5 }], #{ wide: 4, right: 0.25 }); this.out.push(alike(\"now\", \"goal\"));
         shade(\"now\", [#{ model: \"long\", turn: 90 }], #{ wide: 4 }); shade(\"goal\", [#{ model: \"long\" }], #{ wide: 4, turn: 90 }); this.out.push(alike(\"now\", \"goal\"));",
    );
    near(out[0], 1.0, 0.001);
    assert!(out[1] < 0.5);
    // (Seen from the side it's an egg, a little longer)
    assert!(out[2] > 0.93);
    assert!(out[3] > 0.93);
    near(out[4], 1.0, 0.01);
}

#[test]
fn things_turn_as_they_are_pushed_however_they_stand() {
    let out = play(
        "let at = turn_by([0, 0, 0], 30, 0, 0); this.out.append(at);
         at = turn_by([0, 0, 0], 0, 20, 0); this.out.append(at);
         at = turn_by([0, 0, 0], 0, 0, 40); this.out.append(at);
         let from = [70, -40, 130];
         this.out.push(turn_apart(from, turn_by(from, 0, 25, 0)));
         let step = turn_toward(from, [0, 0, 0], 10); this.out.push(turn_apart(from, step)); this.out.push(turn_apart(from, [0, 0, 0]) - turn_apart(step, [0, 0, 0]));
         this.out.push(turn_apart(turn_toward(from, [0, 0, 0], 400), [0, 0, 0]));
         this.out.push(turn_apart([0, 0, 0], [180, 0, 0])); this.out.push(turn_apart(turn_toward([0, 0, 0], [180, 0, 0], 30), [0, 0, 0]));",
    );
    let wanted = [30.0, 0.0, 0.0, 0.0, 20.0, 0.0, 0.0, 0.0, 40.0, 25.0, 10.0, 10.0, 0.0, 180.0, 30.0];
    for (value, wanted) in out.iter().zip(wanted) {
        near(*value, wanted, 0.1);
    }
}

#[test]
fn a_wall_shows_the_shade_it_is_given() {
    let data = r##"{ "name": "Test", "background": "#ffffff", "height": 1, "colors": {}, "levels": [], "pieces": [] }"##;
    let script = "fn start(puzzle) { #{} }\nfn finished() { false }\nfn draw() { camera(0, 0, 9, 0, 0, 0, 40); if model(\"ball\") { solid_ball(#{ size: 1 }); end_model(); }
        shade(\"now\", [#{ model: \"ball\" }], #{ wide: 3 }); beam(#{ shade: \"now\", outline: \"now\", wide: 6 }); solid_block(#{ w: 9, h: 9, d: 0.1 }); }";
    let mut player = Player::new(data, script, 0, 1, "").unwrap();
    for _ in 0..2 {
        player.items(false).unwrap();
        let scene = player.scene().unwrap();
        assert_eq!(scene.beams.len(), 1);
        assert_eq!(scene.beams[0].wide, 6.0);
        assert!(scene.beams[0].outline.is_some());
        let cells = &scene.beams[0].shade.cells;
        assert!(cells[DOTS * DOTS / 2 + DOTS / 2] > 200 && cells[0] == 0);
    }
}
