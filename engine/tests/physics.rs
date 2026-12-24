//! Simple physics, as scripts use it.

use fabric_engine_web::{MARKS, Player, PointerPhase, WEARS, physics::{Body, ground, step, step_on}};
use serde_json::json;

fn body(x: f64, y: f64, w: f64, h: f64) -> Body {
    Body { at: [x, y], ball: false, half: [w / 2.0, h / 2.0], angle: 0.0, speed: [0.0; 2], spin: 0.0, fixed: false, bounce: 0.1, grip: 0.7, weight: 1.0, touches: Vec::new(), hit: 0.0 }
}

fn floor() -> Body {
    Body { fixed: true, ..body(0.0, -0.5, 20.0, 1.0) }
}

fn run(bodies: &mut [Body], seconds: f64) {
    for _ in 0..(seconds * 60.0) as usize {
        step(bodies, [0.0, -9.8], 1.0 / 60.0);
    }
}

#[test]
fn a_stack_stands_still() {
    let mut all = vec![floor()];
    all.extend((0..12).map(|i| body(0.03 * (i % 2) as f64, 0.52 + i as f64 * 1.02, 1.4, 1.0)));
    run(&mut all, 10.0);
    for (i, b) in all.iter().enumerate().skip(1) {
        assert!((b.at[1] - (i as f64 - 0.5)).abs() < 0.12 && b.at[0].abs() < 0.12 && b.angle.abs() < 0.03, "{i}: {b:?}");
        assert!(b.speed[0].hypot(b.speed[1]) < 0.05, "{i} is still moving: {b:?}");
    }
    assert_eq!(all[3].touches, [2, 4]);
}

#[test]
fn what_hangs_over_falls_off_and_balls_roll_down() {
    let mut all = vec![floor(), Body { fixed: true, ..body(0.0, 2.0, 2.0, 0.2) }, body(1.3, 2.65, 1.0, 1.0), body(0.0, 2.65, 1.0, 1.0)];
    run(&mut all, 4.0);
    assert!(all[2].at[1] < 1.0, "{:?}", all[2]);
    assert!((all[3].at[1] - 2.6).abs() < 0.05, "{:?}", all[3]);
    let mut slope = vec![floor(), Body { fixed: true, angle: -0.3, ..body(0.0, 1.0, 6.0, 0.2) }, Body { ball: true, ..body(-1.0, 2.0, 0.6, 0.6) }];
    run(&mut slope, 3.0);
    assert!(slope[2].at[0] > 1.0 && slope[2].at[1] > 0.25, "{:?}", slope[2]);
}

#[test]
fn a_bouncy_ball_bounces_and_nothing_falls_through() {
    let mut all = vec![floor(), Body { ball: true, bounce: 0.8, ..body(0.0, 3.0, 0.5, 0.5) }];
    run(&mut all, 0.8);
    let low = all[1].at[1];
    run(&mut all, 0.3);
    assert!(all[1].at[1] > low + 0.3, "{:?}", all[1]);
    let wall = |x: f64| Body { fixed: true, ..body(x, 5.0, 1.0, 12.0) };
    let mut heap = vec![floor(), wall(-3.5), wall(3.5)];
    heap.extend((0..30).map(|i| Body { ball: i % 3 == 0, angle: i as f64, ..body((i % 5) as f64 * 0.7 - 1.4, 1.0 + i as f64 * 0.5, 0.7, 0.5) }));
    run(&mut heap, 6.0);
    for b in &heap[3..] {
        assert!(b.at[1] > 0.15 && b.at[1] < 6.0 && b.at[0].abs() < 3.0 && b.speed[0].hypot(b.speed[1]) < 0.3, "{b:?}");
    }
}

fn game(script: &str) -> Player {
    let data = json!({
        "name": "Test", "background": "#ffffff", "height": 1.0, "undo": false, "colors": { "goo": "#e2574c" },
        "pieces": [{ "type": "button", "id": "boost", "text": "Boost", "x": 0.6, "y": 0.8, "w": 0.3, "h": 0.1 }]
    });
    Player::new(&data.to_string(), script, 0, 1, "").unwrap()
}

#[test]
fn a_script_moves_its_own_things() {
    let mut game = game(r#"
        fn start(p) { #{ things: [#{ x: 0, y: 1, w: 9, h: 0.1, fixed: true }, #{ x: 0, y: 0, size: 0.2, ball: true, color: "goo" }] } }
        fn on_frame(seconds) { this.things = physics(this.things, 5, seconds); true }
        fn draw() { }
        fn finished() { false }
    "#);
    for _ in 0..120 {
        game.frame(1.0 / 60.0).unwrap();
    }
    let ball = &game.state()["things"][1];
    assert!((ball["y"].as_f64().unwrap() - 0.85).abs() < 0.01 && ball["touches"] == json!([0]) && ball["color"] == "goo", "{ball}");
}

#[test]
fn a_second_finger_presses_a_button_while_the_first_steers() {
    let mut game = game(r#"
        fn start(p) { #{ x: 0.0, boosts: 0, boosting: false, time: 0 } }
        fn on_press(x, y) { this.x = x; true }
        fn on_move(x, y) { this.x = x; true }
        fn on_release(x, y) { this.x = 0.0; true }
        fn on_button(id) { this.boosts += 1; true }
        fn on_frame(seconds) { this.boosting = pressing("boost"); this.time = clock(); true }
        fn draw() { }
        fn finished() { false }
    "#);
    game.set_clock(1234);
    game.touch(0, PointerPhase::Down, 0.2, 0.2).unwrap();
    game.touch(7, PointerPhase::Down, 0.7, 0.85).unwrap();
    game.touch(0, PointerPhase::Move, 0.4, 0.2).unwrap();
    game.frame(0.02).unwrap();
    assert_eq!((&game.state()["x"], &game.state()["boosting"], &game.state()["time"]), (&json!(0.4000000059604645), &json!(true), &json!(1234)));
    // Another finger on the board is no second hand on the wheel.
    game.touch(9, PointerPhase::Down, 0.9, 0.1).unwrap();
    game.touch(9, PointerPhase::Up, 0.9, 0.1).unwrap();
    game.touch(7, PointerPhase::Up, 0.7, 0.85).unwrap();
    game.frame(0.02).unwrap();
    assert_eq!((&game.state()["boosts"], &game.state()["boosting"]), (&json!(1), &json!(false)));
    assert!(game.state()["x"].as_f64().unwrap() > 0.3);
    game.touch(0, PointerPhase::Up, 0.4, 0.2).unwrap();
    assert_eq!(game.state()["x"], 0.0);
}

#[test]
fn a_goo_wears_everything_there_is() {
    let draw = |wears: &str| {
        let mut game = game(&format!("fn start(p) {{ #{{ }} }} fn draw() {{ camera(0, 1, 4, 0, 0, 0, 40); solid_goo(#{{ wears: {wears}, turn: 30 }}); }} fn finished() {{ false }}"));
        game.items(false).map(|_| game.scene().unwrap().solids)
    };
    for (name, _) in WEARS {
        let solids = draw(&format!("[\"{name}\"]")).unwrap();
        assert!(solids.len() > 1 && solids.iter().all(|s| s.at.iter().all(|v| v.abs() < 3.0)), "{name}");
    }
    let red = draw(r##"#{ crown: "#ff0000" }"##).unwrap();
    assert_eq!(red[1].color, [1.0, 0.0, 0.0, 1.0]);
    assert!(draw(r#"["sock"]"#).unwrap_err().contains("party_hat"));
}

#[test]
fn a_goo_has_marks_and_glows() {
    let skin = |more: &str| {
        let mut game = game(&format!("fn start(p) {{ #{{ }} }} fn draw() {{ camera(0, 1, 4, 0, 0, 0, 40); solid_goo(#{{ {more} }}); }} fn finished() {{ false }}"));
        game.items(false).map(|_| game.scene().unwrap().solids[0].round)
    };
    assert_eq!(skin("size: 1"), Ok(0.0));
    let mut seen = std::collections::HashSet::new();
    for marks in MARKS {
        for color in ["#ffffff", "#ff0000", "#0000ff"] {
            for glow in [0, 1] {
                let own = skin(&format!(r##"marks: "{marks}", mark: "{color}", glow: {glow}"##)).unwrap();
                // (The drawing takes it apart again, so it has to be a whole number an f32 holds exactly)
                assert!(own.fract() == 0.0 && own < 16_777_216.0, "{marks}: {own}");
                seen.insert(own.to_bits());
            }
        }
    }
    assert_eq!(seen.len(), (MARKS.len() - 1) * 6 + 2, "each looks its own way, but for the color of no marks");
    assert!(skin(r#"marks: "sock""#).unwrap_err().contains("spots"));
}

#[test]
fn whole_numbers_work_wherever_others_do() {
    let data = json!({ "name": "Test", "background": "#ffffff", "pieces": [] }).to_string();
    let script = "fn start(p) { #{ a: atan(1, 1) - atan(1.0, 1.0), b: atan(1, 2.0) - atan(1.0, 2), c: sin(0) + cos(0) + sqrt(4), d: 3.floor().to_int() + 3.round().to_int() + 3.ceiling().to_int() } } fn draw() {} fn finished() { false }";
    let game = Player::new(&data, script, 0, 1, "").unwrap();
    assert_eq!(game.state(), json!({ "a": 0.0, "b": 0.0, "c": 3.0, "d": 9 }));
}

#[test]
fn balls_run_through_a_map_and_stay_out_of_its_ground() {
    let rows: Vec<Vec<bool>> = ["#....#", "#.####", "#.####", "#....#", "######"].iter().map(|r| r.chars().map(|c| c == '#').collect()).collect();
    let ball = |x: f64, y: f64| Body { at: [x, y], ball: true, half: [0.4, 0.4], angle: 0.0, speed: [0.5, 0.0], spin: 0.0, fixed: false, bounce: 0.1, grip: 0.2, weight: 1.0, touches: Vec::new(), hit: 0.0 };
    let mut bodies = vec![ball(1.5, 0.5), ball(1.5, 1.5)];
    bodies.extend(ground(&rows, 1.0));
    for _ in 0..400 {
        step_on(&mut bodies, 2, [0.0, 12.0], 0.02);
    }
    for body in &bodies[..2] {
        assert!((body.at[1] - 3.6).abs() < 0.05 && body.at[0] > 1.3 && body.at[0] < 4.7, "{:?}", body.at);
    }
    assert!((bodies[0].at[0] - bodies[1].at[0]).abs() > 0.75, "they're in the same place");
}

#[test]
fn what_a_goo_holds_keeps_its_shape_on_a_tall_goo() {
    // How far apart the sword's lowest and highest pieces are, on goos of one width
    let reach = |tall: f32| {
        let mut game = game(&format!("fn start(p) {{ #{{ }} }} fn draw() {{ camera(0, 1, 4, 0, 0, 0, 40); solid_goo(#{{ w: 1, h: {tall}, wears: [\"sword\"] }}); }} fn finished() {{ false }}"));
        game.items(false).unwrap();
        let heights: Vec<f32> = game.scene().unwrap().solids.iter().skip(1).map(|s| s.at[1]).collect();
        heights.iter().copied().fold(f32::MIN, f32::max) - heights.iter().copied().fold(f32::MAX, f32::min)
    };
    assert!((reach(1.0) - reach(2.0)).abs() < 0.01, "{} and {}", reach(1.0), reach(2.0));
}

#[test]
fn a_hit_is_felt_by_both_even_when_only_one_can_move() {
    // Dropped from 1 high onto one that stands on the floor
    let mut all = vec![floor(), Body { ball: true, ..body(0.0, 0.5, 1.0, 1.0) }, body(0.0, 2.3, 2.0, 0.6)];
    let mut most = [0.0_f64; 2];
    for _ in 0..100 {
        step(&mut all, [0.0, -10.0], 0.02);
        for i in 0..2 { most[i] = most[i].max(all[i + 1].hit); }
    }
    assert!(most.iter().all(|hit| (3.8..5.2).contains(hit)), "{most:?}");
    assert!(all[1].hit < 0.5, "lying still isn't a hit: {}", all[1].hit);
}
