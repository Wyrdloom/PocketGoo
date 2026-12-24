//! Scenes in the dark, and the light of their lamps.

use fabric_engine_web::{
    Player,
    dark::{LIGHTS, Lamp, lit},
};
use serde_json::json;

fn game(draw: &str) -> Player {
    let data = json!({ "name": "Test", "background": "blue", "height": 1.5, "colors": { "blue": "#0a4a78" }, "content": {}, "settings": {}, "levels": [] }).to_string();
    let script = format!("fn start(puzzle) {{ #{{ x: 2.5 }} }}\nfn finished() {{ false }}\nfn on_key(key) {{ if key == \"x\" {{ this.x = 6.5; }} true }}\nfn draw() {{ camera_flat(5, 9, 7, 5, 0, 5, 10); solid_block(#{{ w: 1, h: 1, d: 1, color: \"blue\" }});\n{draw}\n}}");
    Player::new(&data, &script, 0, 1, "").unwrap()
}

fn at(cells: &[u8], x: f32, z: f32) -> u8 {
    let dot = |v: f32| (v / 10.0 * LIGHTS as f32) as usize;
    cells[(dot(z) * LIGHTS + dot(x)) * 4]
}

const LAMP: Lamp = Lamp { at: [2.5, 5.0], reach: 6.0, color: [1.0, 0.8, 0.5] };
const ALL: [f32; 4] = [0.0, 0.0, 10.0, 10.0];

#[test]
fn light_fades_with_distance_and_ends() {
    let cells = lit(&[LAMP], &[], ALL);
    assert!(at(&cells, 2.6, 5.0) > at(&cells, 4.5, 5.0) && at(&cells, 4.5, 5.0) > at(&cells, 6.5, 5.0));
    assert_eq!(at(&cells, 9.0, 5.0), 0);
}

#[test]
fn walls_keep_light_out_but_their_near_side_is_lit() {
    let walls: Vec<Vec<bool>> = (0..10).map(|_| (0..10).map(|c| c == 4 || c == 5).collect()).collect();
    let (open, shut) = (lit(&[LAMP], &[], ALL), lit(&[LAMP], &walls, ALL));
    assert!(at(&open, 6.7, 5.0) > 0);
    assert_eq!(at(&shut, 6.7, 5.0), 0, "nothing gets through two squares of wall");
    assert_eq!(at(&shut, 3.7, 5.0), at(&open, 3.7, 5.0));
    assert!(at(&shut, 4.3, 5.0) > 0, "the wall's edge is lit");
}

#[test]
fn a_script_asks_for_the_dark_each_time_it_draws() {
    let mut player = game("if this.x < 9.0 { dark(#{ color: \"#404060\", much: 0.5, wide: 10, deep: 10, x: 5, z: 5, lamps: [[this.x, 5, 3, \"#ffcc88\"]] }); }");
    let mut seen = || {
        player.items(false).unwrap();
        let dark = player.scene().unwrap().dark.expect("it's dark");
        player.key("x").unwrap();
        dark
    };
    let (first, second) = (seen(), seen());
    assert!((first.color[0] - (1.0 + 64.0 / 255.0) / 2.0).abs() < 0.01);
    assert!(at(&first.cells, 2.5, 5.0) > 0 && at(&second.cells, 2.5, 5.0) == 0 && at(&second.cells, 6.5, 5.0) > 0, "the light goes where the lamp goes");
    let mut bright = game("");
    bright.items(false).unwrap();
    assert!(bright.scene().unwrap().dark.is_none());
}
