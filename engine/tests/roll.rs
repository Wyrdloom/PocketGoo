//! Balls that roll over a land and among solid things.

use fabric_engine_web::Player;
use serde_json::json;

/// A land 40 by 40: level ground at 0, a steep ramp up to the right of 20, ice near the front, and whatever `course` adds.
fn got(course: &str, body: &str) -> Vec<f64> {
    let data = json!({ "name": "T", "background": "ink", "height": 1.6, "colors": { "ink": "#223344" }, "pieces": [] });
    let script = format!(
        r##"fn start(p) {{ #{{ got: [] }} }}
        fn finished() {{ false }}
        fn make_it() {{
            land("hill", 1, #{{ wide: 40, deep: 40, step: 0.5, base: 0, ragged: 0, kinds: [#{{ name: "grass", color: "#00ff00" }}, #{{ name: "ice", color: "#aaddff" }}],
                parts: [#{{ way: [[20, 10, 0], [36, 10, 6]], w: 8, soft: 0.1 }}, #{{ x: 10, z: 35, w: 20, d: 6, square: true, soft: 0.1, h: 0, kind: "ice" }}] }});
            let more = #{{ {course} }};
            more.land = "hill"; more.kinds = #{{ grass: #{{ slow: 3, bounce: 0.4 }}, ice: #{{ slow: 0.4 }}, tar: #{{ sticky: true }}, spring: #{{ bounce: 1.4 }} }};
            course("hill", 1, more);
        }}
        fn ball(x, y, z, vx, vy, vz) {{ #{{ x: x, y: y, z: z, vx: vx, vy: vy, vz: vz, size: 0.5 }} }}
        fn far(b, seconds) {{ let balls = [b]; let t = 0.0; while t < seconds {{ t += 0.02; balls = roll(balls, "hill", t, 0.02); }} balls[0] }}
        fn draw() {{}}
        fn on_key(k) {{ make_it(); {body} true }}"##
    );
    let mut game = Player::new(&data.to_string(), &script, 0, 1, "").unwrap();
    game.key("x").unwrap();
    game.state()["got"].as_array().unwrap().iter().map(|v| v.as_f64().unwrap_or_else(|| f64::from(u8::from(v.as_bool().unwrap())))).collect()
}

#[test]
fn a_ball_rolls_on_and_comes_to_rest() {
    let all = got("", r#"let a = far(ball(4, 0.25, 20, 6, 0, 0), 5.0); let b = far(ball(4, 0.25, 35, 6, 0, 0), 1.5); let c = far(ball(4, 0.25, 20, 6, 0, 0), 1.5);
        this.got = [a.x, a.y, a.z, a.rest, b.vx, c.vx];"#);
    // Slowing by 3 a second from 6, it goes a little under 6 along
    assert!((8.5..10.0).contains(&all[0]) && (all[1] - 0.25).abs() < 0.02 && (all[2] - 20.0).abs() < 0.01 && all[3] == 1.0, "{all:?}");
    assert!(all[4] > all[5] + 2.0, "ice hardly slows it: {all:?}");
}

#[test]
fn a_slope_sends_it_back_down_as_a_rolling_ball() {
    let all = got("", r#"let a = far(ball(28, 3.3, 10, 0, 0, 0), 0.6); let b = far(ball(18, 0.25, 10, 9, 0, 0), 1.3); let c = far(ball(18, 0.25, 10, 9, 0, 0), 5.0); this.got = [a.vx, b.x, c.x, c.rest];"#);
    // The slope is 0.375: 20 * 5/7 * sin - slow, for 0.6 seconds, less what it takes to land on it
    assert!((-2.0..-0.8).contains(&all[0]), "{all:?}");
    assert!(all[1] > 21.0 && all[2] < 20.0 && all[3] == 1.0, "up, and back to the foot: {all:?}");
}

#[test]
fn it_bounces_off_walls_and_is_kicked_by_springs() {
    let all = got(r#"solids: [#{ x: 10, y: 0.5, z: 20, w: 1, h: 2, d: 4 }, #{ form: "can", x: 10, y: 0.5, z: 30, w: 1, h: 2, kind: "spring" }, #{ x: 10, y: 0.5, z: 5, w: 1, h: 2, d: 8, turn: 45, kind: "ice" }]"#,
        r#"let a = far(ball(5, 0.25, 20, 9, 0, 0), 0.8); let b = far(ball(5, 0.25, 30, 9, 0, 0), 0.8); let c = far(ball(5, 0.25, 5, 9, 0, 0), 0.8); this.got = [a.x, a.vx, b.vx, c.vz, c.vx];"#);
    assert!(all[0] < 9.26 && all[1] < 0.0, "{all:?}");
    assert!(all[2] < all[1] - 3.0, "a spring sends it back faster: {all:?}");
    assert!(all[3].abs() > 2.0 && all[4].abs() < all[3].abs(), "a wall turned half way sends it to the side: {all:?}");
}

#[test]
fn it_drops_into_a_hole_unless_its_too_fast() {
    let all = got("holes: [[12, 20, 0.5, 0.8]]", r#"let a = far(ball(9, 0.25, 20, 5, 0, 0), 3.0); let b = far(ball(9, 0.25, 20, 14, 0, 0), 3.0); this.got = [a.hole, a.y, a.x, b.hole, b.x];"#);
    assert!(all[0] == 0.0 && all[1] < -0.4 && (all[2] - 12.0).abs() < 0.5, "{all:?}");
    assert!(all[3] == -1.0 && all[4] > 20.0, "{all:?}");
}

#[test]
fn it_sticks_rides_and_lets_go() {
    let all = got(r#"solids: [#{ x: 10, y: 1, z: 20, w: 1, h: 4, d: 4, kind: "tar", slide: [0, 0, 6], every: 4 }]"#,
        r#"let a = far(ball(5, 0.25, 20, 9, 0, 0), 0.8); let b = roll([a], "hill", 2.0, 0.02)[0]; let was = b.z; b.held = (); b.vx = -8.0; b.vy = 3.0; let c = roll([b], "hill", 2.3, 0.3)[0];
        let cling = ball(28, 3.4, 10, 0, 0, 0); cling.sticky = true; let d = far(cling, 2.0); this.got = [a.rest, a.x, was, c.x, d.x, d.sticky];"#);
    assert!(all[0] == 1.0 && all[1] < 9.4 && all[2] > 24.9, "stuck, and carried along: {all:?}");
    assert!(all[3] < 7.5, "it lets go: {all:?}");
    assert!((all[4] - 28.0).abs() < 0.2 && all[5] == 0.0, "a sticky ball stays on a slope, once: {all:?}");
}

#[test]
fn it_rides_a_platform_and_is_swept_by_a_mill() {
    let all = got(r#"solids: [#{ x: 10, y: 2, z: 20, w: 3, h: 0.5, d: 3, slide: [8, 0, 0], every: 6 }, #{ x: 10, y: 0.3, z: 32, w: 6, h: 0.5, d: 0.4, spin: 120 }]"#,
        r#"let a = far(ball(10, 2.5, 20, 0, 0, 0), 3.0); let b = far(ball(12, 0.25, 31, 0, 0, 0), 2.0); this.got = [a.x, a.y, a.rest, distance(b.x, b.z, 12, 31)];"#);
    assert!(all[0] > 16.5 && all[1] > 2.4, "{all:?}");
    assert!(all[3] > 1.0, "{all:?}");
}

#[test]
fn water_skips_a_fast_ball_and_takes_a_slow_one() {
    let course = "water: 1, skip: 6";
    let all = got(course, r#"let a = far(ball(5, 1.5, 20, 11, 0, 0), 1.0); let b = far(ball(5, 1.5, 20, 3, 0, 0), 1.0); this.got = [a.skips, a.x, b.wet, b.skips];"#);
    assert!(all[0] >= 2.0 && all[1] > 11.0 && all[2] == 1.0 && all[3] == 0.0, "{all:?}");
}

#[test]
fn looking_ahead_is_what_happens() {
    let all = got(r#"solids: [#{ x: 10, y: 0.5, z: 20, w: 0.5, h: 1, d: 6, spin: 90 }], winds: [#{ x: 14, z: 20, y: 0, w: 4, d: 30, h: 4, push: [0, 0, 3] }]"#,
        r#"let b = ball(5, 0.25, 20.5, 9, 0, 0.5); let p = roll_ahead(b, "hill", 1.0, 5.0, 0.02); let balls = [b]; let t = 1.0;
        for i in 0..p.points.len() { t += 0.02; balls = roll(balls, "hill", t, 0.02); } let last = p.points[p.points.len() - 1];
        this.got = [distance(last[0], last[2], balls[0].x, balls[0].z), p.rest, course_now("hill", 1.0)[0].turn];"#);
    assert!(all[0] < 1e-3 && all[1] == 1.0 && (all[2] - 90.0).abs() < 1e-6, "{all:?}");
}

#[test]
fn balls_knock_each_other() {
    let all = got("", r#"let balls = [ball(5, 0.25, 20, 6, 0, 0), ball(7, 0.25, 20, 0, 0, 0)]; let t = 0.0; for i in 0..60 { t += 0.02; balls = roll(balls, "hill", t, 0.02, true); } this.got = [balls[0].x, balls[1].x, balls[1].vx];"#);
    assert!(all[1] > 8.5 && all[0] < all[1] - 0.49, "{all:?}");
}

#[test]
fn it_comes_to_rest_leaning_on_a_wall() {
    let all = got(r#"solids: [#{ x: 26, y: 2, z: 10, w: 1, h: 6, d: 8 }]"#, r#"let a = far(ball(27.5, 3.2, 10, -1, 0, 0), 4.0); let b = far(ball(18, 0.25, 10, 9, 0, 0), 5.0); this.got = [a.x, a.rest, b.rest];"#);
    assert!((26.5..27.0).contains(&all[0]) && all[1] == 1.0 && all[2] == 1.0, "{all:?}");
}

#[test]
fn a_mover_bats_a_ball_away_and_opens_a_gate() {
    let script = r#"
        fn start(puzzle) { #{ ball: #{ x: 0.0, y: 0.25, z: 0.0, vx: 0.0, vy: 0.0, vz: 0.0, size: 0.5 }, bat: 0.0, gate: 0.0, time: 0.0 } }
        fn lay() {
            if new_course("table", 1) { course("table", 1, #{ kinds: #{ plain: #{ slow: 0.2, bounce: 0.4 } }, solids: [
                #{ x: 0, y: -0.5, z: 0, w: 40, h: 1, d: 80, kind: "plain" },
                #{ x: 0, y: 0.25, z: 0.6, w: 3, h: 0.5, d: 0.4, kind: "plain", by: "bat", twist: 50, pivot: [-1.5, 0, 0.6] },
                #{ x: 0, y: 0.5, z: -8, w: 40, h: 1, d: 0.5, kind: "plain", by: "gate", slide: [0, -2, 0] },
            ] }); }
        }
        fn on_key(key) { if key == "g" { this.gate = 1.0; } else { this.bat = 1.0; } true }
        fn on_frame(seconds) {
            lay();
            this.time += 0.02;
            let was = this.ball.was ?? 0.0;
            let to = min(was + 0.25, this.bat);
            this.ball = roll([this.ball], "table", this.time, 0.02, false, #{ bat: [was, to], gate: this.gate })[0];
            this.ball.was = to;
            true
        }
        fn draw() { lay(); let now = course_now("table", this.time, #{ bat: this.bat, gate: this.gate }); if now.len() != 2 { throw "two things move"; } }
        fn finished() { false }
    "#;
    let mut far = Vec::new();
    for open in [false, true] {
        let mut game = Player::new(r##"{ "name": "Test", "background": "paper", "height": 1, "undo": false, "colors": { "paper": "#ffffff" }, "levels": [], "settings": {}, "content": {}, "pictures": {}, "sounds": {}, "pieces": [] }"##, script, 0, 1, "").unwrap();
        for _ in 0..10 { game.frame(0.02).unwrap(); }
        let still = game.state()["ball"]["z"].as_f64().unwrap();
        assert!(still.abs() < 0.01, "it lies still until it's hit: {still}");
        if open { game.key("g").unwrap(); }
        game.key("b").unwrap();
        let mut least = 0.0f64;
        for _ in 0..150 { game.frame(0.02).unwrap(); game.items(false).unwrap(); least = least.min(game.state()["ball"]["z"].as_f64().unwrap()); }
        far.push(least);
    }
    assert!(far[0] > -7.6 && far[0] < -7.0, "the shut gate stops it: {far:?}");
    assert!(far[1] < -9.0, "and an open one lets it by: {far:?}");
}

#[test]
fn a_spin_bends_the_way_of_a_ball() {
    let all = got("", r#"let straight = ball(5, 3, 20, 8, 0, 4); let bent = straight; bent.curve = 4.0; let left = straight; left.curve = -4.0;
        this.got = [far(straight, 0.5).z, far(bent, 0.5).z, far(left, 0.5).z];"#);
    assert!((all[0] - 22.0).abs() < 1e-3 && all[1] > 22.3 && all[2] < 21.7, "its right is toward the player as it goes to the right: {all:?}");
}
