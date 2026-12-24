//! Under water: schools that keep together and keep away, color that comes back, and what grows and swings.

use fabric_engine_web::{Form, Look, Player, Scene, Solid};
use serde_json::json;

fn game(draw: &str) -> Player {
    let data = json!({ "name": "Test", "background": "blue", "height": 1.5, "colors": { "blue": "#0a4a78", "fish": "#ff8800" }, "content": {}, "settings": {}, "levels": [] }).to_string();
    let script = format!("fn start(puzzle) {{ #{{ x: 0.0, shy: false, part: 0.0 }} }}\nfn finished() {{ false }}\nfn on_key(key) {{ if key == \"x\" {{ this.x = 6.0; }} else {{ this.shy = true; }} true }}\nfn score() {{ (this.part * 100.0).to_int() }}\nfn draw() {{ camera_flat(0, 9, 7, 0, 0, 0, 30);\n{draw}\n}}");
    Player::new(&data, &script, 0, 1, "").unwrap()
}

fn scene(player: &mut Player) -> Scene {
    player.items(false).unwrap();
    player.scene().unwrap()
}

fn fish(scene: &Scene) -> Vec<Solid> {
    scene.solids.iter().filter(|s| s.form == Form::Fish).copied().collect()
}

/// Draws for some seconds, as the site does.
fn swim(player: &mut Player, seconds: f32) -> Vec<Solid> {
    for _ in 0..(seconds / 0.05) as usize {
        player.animate(0.05);
        player.items(false).unwrap();
        player.scene();
    }
    fish(&scene(player))
}

const SCHOOL: &str = r##"school("reds", #{ x: this.x, y: 1, z: 0, count: 12, wide: 1, size: 0.3, color: "fish", pattern: "stripes", shy: if this.shy { [[this.x + 0.6, 0, 1.4]] } else { [] } });"##;

#[test]
fn a_school_keeps_together_and_follows_its_place() {
    let mut player = game(SCHOOL);
    let near = |all: &[Solid], x: f32| all.iter().all(|f| (f.at[0] - x).hypot(f.at[2]) < 2.6);
    let first = swim(&mut player, 4.0);
    assert_eq!(first.len(), 12);
    assert!(near(&first, 0.0), "{first:?}");
    let later = swim(&mut player, 1.0);
    assert!(first.iter().zip(&later).all(|(a, b)| a.at != b.at), "every one of them swims");
    for (i, a) in later.iter().enumerate() {
        for b in &later[i + 1..] {
            assert!((0..3).map(|k| (a.at[k] - b.at[k]).powi(2)).sum::<f32>().sqrt() > 0.03, "two are in one place");
        }
    }
    player.key("x").unwrap();
    assert!(near(&swim(&mut player, 9.0), 6.0), "they come along when their place moves");
}

#[test]
fn a_school_keeps_away_from_what_it_is_shy_of() {
    let mut player = game(SCHOOL);
    let close = |all: &[Solid]| all.iter().filter(|f| (f.at[0] - 0.6).hypot(f.at[2]) < 0.8).count();
    let times = |player: &mut Player| (0..30).map(|_| close(&swim(player, 0.5))).sum::<usize>();
    let before = times(&mut player);
    player.key("s").unwrap();
    swim(&mut player, 2.0);
    let after = times(&mut player);
    assert!(before > 20 && after * 6 < before, "{before} came close, and then {after}");
}

#[test]
fn a_player_who_wants_less_motion_sees_them_keep_still() {
    let mut player = game(SCHOOL);
    player.set_calm(true);
    let first = swim(&mut player, 1.0);
    assert_eq!(first.len(), 12);
    assert_eq!(first, swim(&mut player, 1.0));
}

#[test]
fn color_reaches_as_far_as_it_is_told() {
    let mut player = game(r##"solid_ball(#{}); this.part = color_in([[0, 0, 5]], #{ wide: 20, gray: "#889099" });"##);
    let scene = scene(&mut player);
    let tints = scene.tints.unwrap();
    let side = fabric_engine_web::sea::TINTS;
    let at = |x: f32, z: f32| tints.cells[((z + 10.0) / 20.0 * side as f32) as usize * side + ((x + 10.0) / 20.0 * side as f32) as usize];
    assert!(at(0.0, 0.0) > 240 && at(4.0, 0.0) >= 128 && at(0.0, -4.0) >= 128, "gray inside");
    assert!(at(6.0, 0.0) < 128 && at(4.5, 4.5) < 128 && at(-9.9, 9.0) == 0, "color outside");
    // (A circle 5 wide in a square 20 wide)
    let (_, part) = fabric_engine_web::sea::tinted(&[[0.0, 0.0, 5.0]], [-10.0, -10.0, 20.0]);
    assert!((part - 0.196).abs() < 0.02, "{part}");
}

#[test]
fn a_model_swings_as_one_from_where_it_stands() {
    let mut player = game(r##"if model("weed") { solid_stalk(#{ h: 1, w: 0.1, top: 0.2, color: "fish" }); solid_stalk(#{ x: 0.2, y: 0.3, h: 0.5, w: 0.1 }); end_model(); }
        solid_model("weed", #{ x: 2, y: 1.5, sway: 0.2 }); solid_block(#{ look: "sand" }); solid_fish(#{ size: 1, mark: "#ff0000" });"##);
    let scene = scene(&mut player);
    let stalks: Vec<_> = scene.solids.iter().filter(|s| s.form == Form::Stalk).collect();
    assert_eq!(stalks.len(), 2);
    assert!(stalks.iter().all(|s| s.sway == [0.2, 1.5]), "{stalks:?}");
    assert!(scene.solids.iter().any(|s| s.look == Look::Sand));
    let fish = fish(&scene)[0];
    assert!(fish.size[2] > fish.size[1] && fish.size[1] > fish.size[0], "a fish is long and thin");
    assert_eq!(fish.lean[0], 16_711_680.0);
}

#[test]
fn a_wrong_name_or_place_says_what_is_there() {
    for (draw, says) in [(r#"solid_fish(#{ pattern: "tartan" });"#, "stripes"), (r#"color_in([1, 2], #{});"#, "[x, z,"), (r#"school("a", #{ shy: [[1]] });"#, "shy is")] {
        let mut player = game(draw);
        let error = player.items(false).unwrap_err();
        assert!(error.contains(says), "{error}");
    }
}

#[test]
fn a_tank_keeps_the_water_in_a_box() {
    let tank = |how: &str| scene(&mut game(&format!("solid_ball(#{{ size: 1 }}); sea(#{{ top: 3, {how} }});"))).air.sea.unwrap().tank;
    assert_eq!(tank(""), None);
    assert_eq!(tank("tank: [1, 2, 8, 3.5]"), Some([1.0, 2.0, 8.0, 3.5]));
}
