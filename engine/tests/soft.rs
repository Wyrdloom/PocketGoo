//! Soft shapes: one smooth skin around a few parts.

use fabric_engine_web::{Player, soft::{EACH, Soft}};
use std::{collections::HashMap, rc::Rc};

/// A game that makes a shape of some parts and draws it.
fn play(shape: &str, how: &str) -> Result<Player, String> {
    let data = r##"{"name": "T", "background": "back", "colors": {"back": "#ffffff", "red": "#ff0000", "blue": "#0000ff"}, "pieces": [], "settings": {}, "levels": []}"##;
    let script = format!("fn start(puzzle) {{ #{{ version: 1, x: 0.0 }} }}\nfn finished() {{ false }}\nfn on_key(key) {{ this.version += 1; true }}\nfn draw() {{ camera(0, 2, 5, 0, 0.5, 0, 45); if new_shape(\"it\", this.version) {{ shape(\"it\", this.version, #{{ {shape} }}); }} solid_shape(\"it\", #{{ {how} }}); solid_shape(\"it\", #{{ x: 2 }}); }}");
    let mut player = Player::new(data, &script, 0, 1, "")?;
    player.items(false)?;
    Ok(player)
}

fn made(shape: &str) -> Rc<Soft> {
    play(shape, "").unwrap().scene().unwrap().shapes[0].clone()
}

fn corners(shape: &Soft) -> Vec<&[f32]> {
    shape.corners.chunks_exact(EACH).collect()
}

/// Every edge has a triangle on both sides, so nobody can see into it.
fn assert_closed(shape: &Soft, what: &str) {
    let mut edges: HashMap<(u32, u32), i32> = HashMap::new();
    for t in shape.triangles.chunks_exact(3) {
        for (a, b) in [(t[0], t[1]), (t[1], t[2]), (t[2], t[0])] {
            *edges.entry((a.min(b), a.max(b))).or_default() += if a < b { 1 } else { -1 };
        }
    }
    assert!(edges.values().all(|n| *n == 0), "{what} has a hole");
    // Triangles face the way their corners say, which is out
    let all = corners(shape);
    let mut wrong = 0;
    let mut room = 0.0;
    for t in shape.triangles.chunks_exact(3) {
        let [a, b, c] = [0, 1, 2].map(|i| all[t[i] as usize]);
        let (u, v) = ([b[0] - a[0], b[1] - a[1], b[2] - a[2]], [c[0] - a[0], c[1] - a[1], c[2] - a[2]]);
        let n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
        wrong += usize::from(n[0] * a[3] + n[1] * a[4] + n[2] * a[5] < 0.0);
        room += (n[0] * a[0] + n[1] * a[1] + n[2] * a[2]) / 6.0;
    }
    assert!(room > 0.0, "{what} is inside out");
    assert!(wrong * 50 < shape.triangles.len() / 3, "{what} has {wrong} triangles that face another way");
}

#[test]
fn parts_become_one_closed_skin() {
    for (what, parts) in [
        ("a ball", r#"#{ form: "ball", y: 0.5, w: 1 }"#),
        ("an egg", r#"#{ form: "ball", y: 0.5, w: 0.6, h: 1, d: 0.4 }"#),
        ("a block", r#"#{ form: "block", y: 0.5, w: 1, h: 0.4, d: 0.7, turn: 30, tilt: 20 }"#),
        ("a can", r#"#{ form: "can", y: 0.5, w: 1, h: 1, top: 0.4 }"#),
        ("a cone", r#"#{ form: "can", y: 0.5, w: 1, h: 1, top: 0 }"#),
        ("a ring", r#"#{ form: "ring", y: 0.5, w: 1, h: 0.3 }"#),
        ("a line", r#"#{ form: "line", y: 0.2, to: [0.5, 1, 0.2], w: 0.4, top: 0.5 }"#),
        ("a cup", r#"#{ form: "can", y: 0.5, w: 1, h: 1 }, #{ form: "can", y: 0.8, w: 0.7, h: 0.9, cut: true }"#),
        ("a crown", r#"#{ form: "can", y: 0.3, w: 0.8, h: 0.4 }, #{ form: "line", y: 0.4, z: 0.3, to: [0, 0.9, 0.4], w: 0.15, around: 7 }"#),
    ] {
        assert_closed(&made(&format!("parts: [{parts}]")), what);
    }
}

#[test]
fn it_is_as_large_as_its_parts() {
    let ball = made(r#"parts: [#{ form: "ball", x: 1, y: 0.5, w: 1 }]"#);
    for (found, expected) in ball.low.iter().chain(&ball.high).zip([0.5, 0.0, -0.5, 1.5, 1.0, 0.5]) {
        assert!((found - expected).abs() < 0.01, "{:?} to {:?}", ball.low, ball.high);
    }
    for c in corners(&ball) {
        assert!(((c[0] - 1.0).hypot(c[1] - 0.5).hypot(c[2]) - 0.5).abs() < 0.004, "the skin is where the ball's is");
    }
    let line = made(r#"parts: [#{ form: "line", to: [0, 2, 0], w: 0.4 }]"#);
    assert!((line.high[1] - 2.2).abs() < 0.02 && (line.low[1] + 0.2).abs() < 0.02);
    // The same shape turned a quarter is as wide as it was deep
    let block = |turn: i32| made(&format!(r#"parts: [#{{ form: "block", w: 2, h: 0.5, d: 1, turn: {turn} }}]"#));
    let (as_is, turned) = (block(0), block(90));
    assert!((as_is.high[0] - 1.0).abs() < 0.02 && (turned.high[0] - 0.5).abs() < 0.02 && (turned.high[2] - 1.0).abs() < 0.02);
}

#[test]
fn parts_melt_together_and_keep_their_colors() {
    let two = |soft: f32| made(&format!(r#"parts: [#{{ x: -0.4, w: 1, color: "red" }}, #{{ x: 0.4, w: 1, color: "blue", soft: {soft} }}]"#));
    // (Between two balls, soft ones fill the gap)
    let waist = |shape: &Soft| corners(shape).iter().filter(|c| c[0].abs() < 0.03).map(|c| c[1]).fold(0.0, f32::max);
    assert!(waist(&two(0.5)) > waist(&two(0.0)) + 0.05);
    let shape = two(0.2);
    for c in corners(&shape) {
        if c[0].abs() > 0.3 {
            let own = if c[0] < 0.0 { [1.0, 0.0] } else { [0.0, 1.0] };
            assert!((c[10] - own[0]).abs() < 0.05 && (c[12] - own[1]).abs() < 0.05, "{c:?}");
        }
    }
    let around = made(r#"parts: [#{ w: 0.5 }, #{ z: 1, w: 0.4, around: 4 }]"#);
    for (x, z) in [(0.0, 1.0), (1.0, 0.0), (0.0, -1.0), (-1.0, 0.0)] {
        assert!(corners(&around).iter().any(|c| (c[0] - x).hypot(c[2] - z) < 0.21), "one at {x}, {z}");
    }
}

#[test]
fn a_shape_is_made_once_for_each_version() {
    let mut player = play(r#"parts: [#{ y: 0.5 }], face: #{ y: 0.5, z: 0.5, size: 0.4 }"#, r#"name: "a", mood: "joy""#).unwrap();
    let scene = player.scene().unwrap();
    assert_eq!((scene.shapes.len(), scene.solids.len()), (1, 2), "two of the same share one skin");
    assert!(scene.solids.iter().all(|s| s.face.is_some()));
    player.items(false).unwrap();
    let again = player.scene().unwrap().shapes[0].id;
    assert_eq!(scene.shapes[0].id, again);
    player.key("x").unwrap();
    player.items(false).unwrap();
    assert_ne!(player.scene().unwrap().shapes[0].id, again);
}

#[test]
fn mistakes_are_explained() {
    for (shape, says) in [("parts: []", "from 1 to 80"), (r#"parts: [#{ form: "blob" }]"#, "no part named blob"), (r#"parts: [#{ form: "line" }]"#, "needs to"), ("face: #{ }", "needs its parts"), (r#"parts: [#{ w: 1 }, #{ w: 3, cut: true }]"#, "nothing in that shape")] {
        let error = play(shape, "").err().unwrap();
        assert!(error.contains(says), "{error}");
    }
    let error = play("parts: [#{ }]", r#"marks: "plaid""#).err().unwrap();
    assert!(error.contains("no marks named plaid"), "{error}");
}
