//! Tracks through a scene: where places along one are, which way they point, and what's drawn.

use fabric_engine_web::{Player, track::Track};
use serde_json::Value;

const UP: [f32; 3] = [0.0, 1.0, 0.0];

fn dot(a: [f32; 3], b: [f32; 3]) -> f32 {
    (0..3).map(|i| a[i] * b[i]).sum()
}

/// A loop, seen from the side, with its middle for up.
fn ring() -> Track {
    let points: Vec<_> = (0..=24)
        .map(|i| {
            let a = i as f32 / 24.0 * std::f32::consts::TAU;
            ([a.sin() * 2.0, 2.0 - a.cos() * 2.0, i as f32 * 0.04], [-a.sin(), a.cos(), 0.0])
        })
        .collect();
    Track::new(&points).unwrap()
}

#[test]
fn a_place_moves_smoothly_and_stays_upright_to_the_track() {
    let ring = ring();
    assert!((ring.long() - 12.6).abs() < 0.2, "{}", ring.long());
    let mut last = ring.place(0.0);
    for i in 1..=600 {
        let here = ring.place(ring.long() * i as f32 / 600.0);
        assert!((dot(here.ahead, here.ahead) - 1.0).abs() < 0.001 && dot(here.ahead, here.up).abs() < 0.001);
        assert!(dot(last.ahead, here.ahead) > 0.998 && dot(last.up, here.up) > 0.998, "a jump at {i}");
        let step = (0..3).map(|k| (here.at[k] - last.at[k]).powi(2)).sum::<f32>().sqrt();
        assert!((step / (ring.long() / 600.0) - 1.0).abs() < 0.1, "uneven at {i}: {step}");
        last = here;
    }
    // Upside down at the top
    assert!(ring.place(ring.long() / 2.0).up[1] < -0.99);
}

#[test]
fn it_knows_how_near_it_comes() {
    let line = Track::new(&[([0.0, 1.0, 0.0], UP), ([4.0, 1.0, 0.0], UP), ([8.0, 1.0, 0.0], UP)]).unwrap();
    assert!((line.close([2.0, 3.0, 0.0], 0.0, 8.0) - 2.0).abs() < 0.001);
    assert!((line.close([0.0, 1.0, 0.0], 4.5, 8.0) - 4.0).abs() < 0.001);
    assert!(Track::new(&[([0.0; 3], UP), ([0.0; 3], UP)]).is_none());
}

fn game(draw: &str) -> Player {
    Player::new(r##"{"name":"A ride","background":"#ffffff"}"##, &format!("fn start(p) {{ #{{ at: () }} }}\nfn finished() {{ false }}\nfn draw() {{ camera(0, 2, 9, 0, 1, 0, 50); {draw} }}"), 0, 1, "").unwrap()
}

#[test]
fn a_script_lays_a_track_once_and_draws_it() {
    let lay = r#"if track("way") { track_point(0, 1, 0); track_point(3, 1, 0); track_point(6, 2, 0); end_track(); }"#;
    let count = |more: &str| {
        let mut game = game(&format!("{lay} solid_track(\"way\", #{{ {more} }});"));
        game.items(false).unwrap();
        game.items(false).unwrap();
        game.scene().unwrap().solids.len()
    };
    let rails = count("");
    assert!(rails >= 4 && rails % 2 == 0);
    assert!(count("floor: \"#ff0000\"") > rails && count("floor: \"#ff0000\", walls: 0.3") > count("floor: \"#ff0000\"") && count("ties: 0.5") > rails + 8 && count("legs: 1") > rails + 4);
    assert!(game("solid_track(\"none\", #{});").items(false).unwrap_err().contains("no track named none"));
}

#[test]
fn what_stands_on_a_track_looks_along_it() {
    // A goo that isn't turned looks towards the player, which is up Z.
    let mut game = Player::new(
        r##"{"name":"A ride","background":"#ffffff"}"##,
        r#"
        fn start(p) { if track("way") { track_point(0, 0, 0); track_point(0, 0, 4); end_track(); } if track("side") { track_point(0, 0, 0); track_point(4, 0, 0); end_track(); } #{ a: track_at("way", 1), b: track_at("side", 1), long: track_long("side") } }
        fn finished() { false }
        fn draw() { camera(0, 2, 9, 0, 1, 0, 50); camera_up(1, 0, 0); solid_ball(#{}); }
        "#,
        0,
        1,
        "",
    )
    .unwrap();
    let state = game.state();
    let turn = |way: &Value| way["turn"].as_f64().unwrap();
    assert!(turn(&state["a"]).abs() < 0.01 && (turn(&state["b"]) - 90.0).abs() < 0.01 && state["long"] == 4.0, "{state}");
    // With the camera on its side, what was to the right is seen above
    game.items(false).unwrap();
    let camera = game.scene().unwrap().camera;
    let at = camera.place([2.0, 1.0, 0.0], 1.0).unwrap();
    assert!((at[0] - 0.5).abs() < 0.01 && at[1] < 0.45, "{at:?}");
}

#[test]
fn rails_on_level_ground_run_along_the_track() {
    for step in 0..12 {
        let a = step as f32 * 0.53;
        let (x, z) = (a.sin(), a.cos());
        let mut game = game(&format!(r##"if track("way") {{ track_point(0, 0, 0); track_point({:?}, 0, {:?}); end_track(); }} solid_track("way", #{{ wide: 2, rail: 0.2, color: "#cccccc" }});"##, x * 5.0, z * 5.0));
        game.items(false).unwrap();
        let rails = game.scene().unwrap().solids.clone();
        assert_eq!(rails.len(), 2);
        for rail in rails {
            // (Which way a post's length points once it's turned)
            let ((sy, cy), (sx, cx), (sz, cz)) = (rail.turn.sin_cos(), rail.tilt.sin_cos(), (-rail.roll).sin_cos());
            let along = dot([sy * sx * cz - cy * sz, cx * cz, sy * sz + cy * sx * cz], [x, 0.0, z]);
            assert!(along.abs() > 0.999, "a rail turned away from a track towards {a}: {along}");
        }
    }
}
