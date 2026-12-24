//! Ground with a height for every place: what a script says it's made of, and walking on it.

use fabric_engine_web::Player;
use serde_json::json;

fn player(body: &str) -> Player {
    let data = json!({ "name": "T", "background": "ink", "height": 1.6, "colors": { "ink": "#223344" }, "pieces": [] });
    let script = format!(
        r##"fn start(p) {{ #{{ got: [] }} }}
        fn finished() {{ false }}
        fn isle() {{ if new_land("isle", 1) {{ land("isle", 1, #{{ wide: 30, deep: 30, step: 0.5, base: -2, ragged: 0,
            kinds: [#{{ name: "grass", color: "#00ff00", look: "grass" }}, #{{ name: "sand", color: "#ffff00", look: "sand" }}],
            shore: #{{ kind: "sand", over: "grass", to: 0.5 }}, solid: [[15, 20, 1.0]],
            parts: [#{{ x: 15, z: 15, w: 26, d: 26, h: 1, soft: 0.2 }}, #{{ x: 15, z: 8, w: 14, d: 8, h: 4, soft: 0.08 }}, #{{ way: [[24, 12, 1], [19, 9, 4]], w: 2, soft: 0.3 }}] }}); }} }}
        fn draw() {{}}
        fn on_key(k) {{ isle(); {body} true }}"##
    );
    Player::new(&data.to_string(), &script, 0, 1, "").unwrap()
}

fn got(body: &str) -> Vec<f64> {
    let mut game = player(body);
    game.key("x").unwrap();
    game.state()["got"].as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect()
}

#[test]
fn hills_have_their_heights() {
    let all = got(r#"this.got = [land_high("isle", 15, 15), land_high("isle", 15, 8), land_high("isle", 1, 1), if land_kind("isle", 15, 15) == "grass" { 1 } else { 0 }, if land_kind("isle", 1, 1) == "sand" { 1 } else { 0 }];"#);
    assert_eq!(all, [1.0, 4.0, -2.0, 1.0, 1.0]);
}

#[test]
fn nobody_walks_up_a_cliff_or_through_a_rock_or_out_to_sea() {
    let all = got(r#"let how = #{ size: 0.4, climb: 1, least: 0 };
        let up = [15.0, 14.0]; for i in 0..60 { up = land_walk("isle", up[0], up[1], 0, -0.2, how); }
        let past = [15.1, 24.0]; for i in 0..60 { past = land_walk("isle", past[0], past[1], 0, -0.2, how); }
        let out = [15.0, 25.0]; for i in 0..99 { out = land_walk("isle", out[0], out[1], 0, 0.2, how); }
        let grip = [15.0, 14.0]; for i in 0..30 { grip = land_walk("isle", grip[0], grip[1], 0, -0.2, #{ climb: 40, least: 0 }); }
        this.got = [land_high("isle", up[0], up[1]), past[1], land_high("isle", out[0], out[1]), land_high("isle", grip[0], grip[1])];"#);
    assert!(all[0] < 1.6, "{all:?}");
    assert!(all[1] < 18.0, "it goes around a rock: {all:?}");
    assert!(all[2] >= -0.01, "{all:?}");
    assert!(all[3] > 3.9, "{all:?}");
}

#[test]
fn a_way_goes_up_the_ramp_and_can_be_walked() {
    let all = got(r#"let how = #{ size: 0.4, climb: 1.2, least: 0 };
        let way = land_way("isle", [15, 24], [15, 8], how); let at = [15.0, 24.0];
        for p in way { for i in 0..400 { let far = distance(at[0], at[1], p[0], p[1]); if far < 0.12 { break; } at = land_walk("isle", at[0], at[1], (p[0] - at[0]) / far * 0.1, (p[1] - at[1]) / far * 0.1, how); } }
        this.got = [way.len(), at[0], at[1], land_high("isle", at[0], at[1]), land_way("isle", [15, 24], [15, 8], #{ size: 0.4, climb: 1.2, least: 0, avoid: [[23, 11.4, 2.5]] }).len()];"#);
    assert!(all[0] > 1.0 && (all[1] - 15.0).abs() < 0.8 && (all[2] - 8.0).abs() < 0.8 && all[3] > 3.5, "{all:?}");
    assert_eq!(all[4], 0.0, "there's no other way up");
}

#[test]
fn a_crack_joins_two_places() {
    let all = got(r#"let way = land_way("isle", [15, 24], [15, 8], #{ climb: 1.2, least: 0, avoid: [[23, 11.4, 2.5]], links: [[15, 13.5, 15, 10]] });
        for p in way { if p.len() > 2 { this.got = [p[0], p[1], p[2]]; } }"#);
    assert_eq!(all, [15.0, 13.5, 0.0]);
}

#[test]
fn a_press_finds_the_ground() {
    let all = got(r#"camera(15, 12, 20, 15, 1, 15, 45); let p = land_seen("isle", 0.5, 0.8); this.got = [p.x, p.y, p.z];"#);
    assert!((all[0] - 15.0).abs() < 0.05 && (all[1] - 1.0).abs() < 0.05 && (all[2] - 15.0).abs() < 0.05, "{all:?}");
}

#[test]
fn a_way_can_end_straight_across() {
    let all = got(r##"let make = |flat| { land("way", 1, #{ wide: 30, deep: 30, step: 0.5, base: 0, ragged: 0, kinds: [#{ name: "grass", color: "#00ff00" }], parts: [#{ way: [[15, 20, 2], [15, 10, 2]], w: 6, soft: 0.1, flat: flat }] }); [land_high("way", 15, 21.5), land_high("way", 17, 19), land_high("way", 15, 8.5)] };
        this.got = make.call(false) + make.call(true);"##);
    assert_eq!(all, [2.0, 2.0, 2.0, 0.0, 2.0, 0.0]);
}

#[test]
fn whoever_floats_goes_over_the_sea() {
    let all = got(r#"let how = #{ size: 0.4, climb: 1, least: 0 }; let walks = land_way("isle", [15, 24], [2, 2], how).len();
        how.floats = 0; let way = land_way("isle", [15, 24], [2, 2], how); let out = [15.0, 25.0]; for i in 0..99 { out = land_walk("isle", out[0], out[1], 0, 0.2, how); }
        this.got = [walks, way.len(), out[1]];"#);
    assert!(all[0] == 0.0 && all[1] > 0.0 && all[2] > 27.0, "{all:?}");
}

#[test]
fn going_along_a_cliff_gets_nobody_up_it() {
    let all = got(r#"let how = #{ size: 0.4, climb: 1, least: 0 }; let best = -9.0;
        for q in 0..24 { let at = [15.0, 14.0]; for i in 0..80 { at = land_walk("isle", at[0], at[1], sin(q * 0.262) * 0.2, 0.0 - cos(q * 0.262) * 0.2, how); if at[1] < 12.5 && at[0] < 19.0 && at[0] > 11.0 { best = max(best, land_high("isle", at[0], at[1])); } } }
        this.got = [best];"#);
    assert!(all[0] < 3.0, "{all:?}");
}
