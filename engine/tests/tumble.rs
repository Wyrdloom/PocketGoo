//! Things that stand, tip over, and knock each other down.

use fabric_engine_web::Player;
use serde_json::{Value, json};

/// Runs a script's moment, and gives what's in its state.
fn after(things: &str, how: &str, seconds: f64) -> Vec<Value> {
    let data = json!({ "name": "T", "background": "ink", "height": 1, "colors": { "ink": "#223344" }, "pieces": [] });
    let script = format!(
        "fn start(p) {{ #{{ things: [] }} }} fn finished() {{ false }} fn draw() {{}}
        fn pins(z) {{ let all = []; for row in 0..4 {{ for i in 0..=row {{ all.push(#{{ form: \"pin\", x: (i - row / 2.0) * 1.0, y: 0.6, z: z - row * 0.87, w: 0.4, h: 1.2, weight: 1.5 }}); }} }} all }}
        fn on_key(k) {{ this.things = {things}; true }}
        fn on_frame(seconds) {{ if this.things.len() > 0 {{ this.things = tumble(this.things, {how}, seconds); }} true }}"
    );
    let mut game = Player::new(&data.to_string(), &script, 0, 1, "").unwrap();
    game.key("x").unwrap();
    for _ in 0..(seconds / 0.02) as usize {
        game.frame(0.02).unwrap();
    }
    game.state()["things"].as_array().unwrap().clone()
}
fn number(of: &Value, name: &str) -> f64 {
    of[name].as_f64().unwrap()
}
fn down(things: &[Value]) -> usize {
    things.iter().filter(|t| t["form"] == "pin" && number(t, "up") < 0.7).count()
}

#[test]
fn pins_stand_still_until_they_are_hit() {
    let things = after("pins(0.0)", "#{ floor: 0 }", 4.0);
    assert_eq!(down(&things), 0);
    for (i, t) in things.iter().enumerate() {
        assert!(t["asleep"] == true && (number(t, "y") - 0.6).abs() < 0.02, "{i}: {t}");
    }
    let leaning = after(r#"[#{ form: "pin", x: 0.0, y: 0.7, z: 0.0, w: 0.4, h: 1.2, roll: 40.0 }]"#, "#{ floor: 0 }", 3.0);
    assert!(number(&leaning[0], "up").abs() < 0.3 && number(&leaning[0], "x") > 0.1, "one that leans to the right falls that way: {}", leaning[0]);
}

#[test]
fn a_ball_knocks_down_pins_and_a_miss_does_not() {
    let throw = |x: f64, speed: f64| after(&format!(r#"{{ let all = pins(0.0); all.push(#{{ form: "ball", x: {x:?}, y: 0.45, z: 8.0, vz: -{speed:?}, size: 0.9, weight: 7 }}); all }}"#), "#{ floor: 0 }", 5.0);
    let middle = throw(0.15, 14.0);
    assert!(down(&middle) >= 6, "{} fell", down(&middle));
    assert_eq!(down(&throw(3.5, 14.0)), 0);
    assert!((1..=4).contains(&down(&throw(1.75, 14.0))), "one that brushes the side: {}", down(&throw(1.75, 14.0)));
    for t in &middle {
        assert!(number(t, "y") > 0.05 && number(t, "y") < 3.0, "nothing sinks or flies off: {t}");
        assert!(t["form"] == "ball" || t["asleep"] == true || number(t, "z") < -4.0, "it all comes to rest: {t}");
    }
}

#[test]
fn a_row_of_dominoes_falls_to_its_end() {
    let row = |hit: &str| after(&format!(r#"{{ let all = []; for i in 0..14 {{ all.push(#{{ form: "block", x: i * 0.6, y: 0.6, z: 0.0, w: 0.2, h: 1.2, d: 0.7 }}); }} {hit} all }}"#), "#{ floor: 0 }", 5.0);
    let fell = |all: &[Value]| all.iter().filter(|t| number(t, "up") < 0.8).count();
    assert_eq!(fell(&row("")), 0);
    let all = row("all[0].roll = 24.0;");
    assert_eq!(fell(&all), 14);
    assert!(number(&all[13], "x") > 7.8, "each falls onto the next: {}", all[13]);
}

#[test]
fn a_sticky_ball_takes_what_it_touches_along() {
    let throw = |sticky: bool| after(&format!(r#"[#{{ form: "ball", x: 0.0, y: 0.5, z: 6.0, vz: -9.0, size: 1.0, weight: 8, sticky: {sticky} }}, #{{ form: "pin", x: 0.1, y: 0.6, z: 0.0, w: 0.4, h: 1.2, weight: 1 }}]"#), "#{ floor: 0 }", 1.4);
    let apart = |all: &[Value]| (number(&all[0], "z") - number(&all[1], "z")).hypot(number(&all[0], "x") - number(&all[1], "x"));
    let (held, loose) = (throw(true), throw(false));
    assert!(number(&held[0], "z") < -1.0 && apart(&held) < 1.3, "{} and {}", held[0], held[1]);
    assert!(apart(&loose) > apart(&held) + 0.3, "{} and {}", loose[0], loose[1]);
}

#[test]
fn walls_and_steps_are_in_the_way() {
    let all = after(r#"[#{ form: "ball", x: 0.0, y: 0.5, z: 4.0, vz: -9.0, size: 1.0 }, #{ form: "block", x: 3.0, y: 1.7, z: 0.0, size: 0.6, tilt: 20.0, roll: 33.0 }]"#, r#"#{ floor: 0, solids: [#{ x: 0, y: 1, z: -2, w: 4, h: 2, d: 0.4 }, #{ x: 3, y: 0.5, z: 0, w: 2, h: 1, d: 2 }] }"#, 4.0);
    assert!(number(&all[0], "z") > -1.4, "the wall stops the ball: {}", all[0]);
    assert!((number(&all[1], "y") - 1.3).abs() < 0.05, "the box lies flat on the step: {}", all[1]);
}
