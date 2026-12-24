//! Drawings that become soft shapes.

use fabric_engine_web::{Item, Kind, Player, doodle::DOTS, soft::{EACH, Soft}};
use serde_json::{Value, json};
use std::rc::Rc;

/// Draws some strokes, each [what, color, size, points], and makes a shape of them.
fn drawn(strokes: &str) -> Result<(Value, Rc<Soft>, usize), String> {
    let data = r##"{"name": "T", "background": "back", "colors": {"back": "#ffffff", "red": "#ff0000", "blue": "#0000ff"}, "pieces": [], "settings": {}, "levels": []}"##;
    let script = format!(r#"
        fn start(puzzle) {{ let lines = ""; for s in [{strokes}] {{ lines += " " + stroke(s[0], s[1], s[2], s[3]); }} #{{ lines: lines, look: () }} }}
        fn round(x, y, w, h) {{ let all = []; for i in 0..41 {{ let a = i * 0.15708; all.push([x + a.cos() * w, y + a.sin() * h]); }} all }}
        fn finished() {{ false }}
        fn on_key(key) {{ this.look = drawing_look(this.lines, ["red", "blue"]); true }}
        fn draw() {{ camera(0, 2, 5, 0, 0.5, 0, 45); drawing(this.lines, 0, 0, 1, ["red", "blue"], "back"); if new_shape("it", 1) {{ shape("it", 1, #{{ drawing: this.lines, colors: ["red", "blue"], face: #{{ x: 0.5, y: 0.4, size: 0.2 }} }}); }} solid_shape("it", #{{ }}); }}"#);
    let mut player = Player::new(data, &script, 0, 1, "")?;
    let items = player.items(false)?.len();
    player.key("x")?;
    let shape = player.scene().unwrap().shapes[0].clone();
    Ok((player.state(), shape, items))
}

fn color(shape: &Soft, x: f32, y: f32) -> [u8; 3] {
    let dots = &shape.picture.as_ref().unwrap().dots;
    let at = ((y * DOTS as f32) as usize * DOTS + (x * DOTS as f32) as usize) * 4;
    [dots[at], dots[at + 1], dots[at + 2]]
}

#[test]
fn a_ring_becomes_a_ball_with_the_line_on_it() {
    let (state, shape, items) = drawn(r#"["line", 0, 3, round(0.5, 0.5, 0.3, 0.3)]"#).unwrap();
    assert!(items > 10, "it's shown flat");
    assert!(state["lines"].as_str().unwrap().len() < 130, "{}", state["lines"]);
    let size: Vec<f32> = (0..3).map(|i| shape.high[i] - shape.low[i]).collect();
    // As wide and high as it was drawn, standing on the ground, round, and nearly as thick
    assert!((size[0] - 0.65).abs() < 0.03 && (size[1] - 0.65).abs() < 0.03 && shape.low[1].abs() < 0.02, "{size:?} from {:?}", shape.low);
    assert!(size[2] > 0.4 && size[2] < 0.7, "{size:?}");
    let [r, g, b] = color(&shape, 0.8, 0.5);
    assert!(r > 240 && g < 40 && b < 40, "the line is as it was drawn");
    let [r, g, b] = color(&shape, 0.5, 0.5);
    assert!(r > 240 && g > 120 && b > 120, "inside is paler: {r} {g} {b}");
    let face = shape.face.unwrap();
    assert!((face.at[1] - 0.425).abs() < 0.03 && face.at[2] > shape.high[2] * 0.7);
    for t in shape.triangles.chunks_exact(3) {
        assert!(t.iter().all(|i| (*i as usize) < shape.corners.len() / EACH));
    }
}

#[test]
fn a_small_gap_still_closes() {
    let ring = |gap: usize| drawn(&format!(r#"["line", 0, 2, round(0.5, 0.5, 0.3, 0.3).extract(0, {})]"#, 41 - gap)).unwrap().0["look"]["full"].as_f64().unwrap();
    assert!(ring(1) > 0.25, "a gap of a finger's width is inside: {}", ring(1));
    assert!(ring(16) < 0.15, "a bow isn't");
}

#[test]
fn legs_and_wings_are_found() {
    let body = r#"["fill", 0, 3, round(0.5, 0.4, 0.2, 0.18)]"#;
    let count = |more: &str| { let look = drawn(&format!("{body}{more}")).unwrap().0["look"].clone(); (look["legs"].as_i64().unwrap(), look["wings"].as_i64().unwrap()) };
    assert_eq!(count(""), (0, 0));
    let legs = r#", ["line", 1, 3, [[0.4, 0.5], [0.4, 0.85]]], ["line", 1, 3, [[0.6, 0.5], [0.6, 0.85]]]"#;
    assert_eq!(count(legs), (2, 0));
    let wings = r#", ["line", 1, 5, [[0.4, 0.35], [0.1, 0.25]]], ["line", 1, 5, [[0.6, 0.35], [0.9, 0.25]]]"#;
    assert_eq!(count(wings), (0, 2));
    assert_eq!(count(&format!("{legs}{wings}")), (2, 2));
    // A stick figure has only its lines
    let stick = r#"["line", 0, 1, [[0.5, 0.2], [0.5, 0.6], [0.35, 0.9]]], ["line", 0, 1, [[0.5, 0.6], [0.65, 0.9]]]"#;
    assert_eq!(drawn(stick).unwrap().0["look"]["legs"], 2);
    // Each leg swings the other way, and most at its end
    let (_, shape, _) = drawn(&format!("{body}{legs}")).unwrap();
    let foot = |left: bool| shape.corners.chunks_exact(EACH).filter(|c| (c[0] < 0.0) == left && c[1] < 0.05).map(|c| c[8]).sum::<f32>();
    assert!(foot(true) * foot(false) < 0.0);
    assert!(shape.corners.chunks_exact(EACH).filter(|c| c[1] > 0.45).all(|c| c[8] == 0.0));
}

#[test]
fn a_capital_letter_mirrors_a_stroke() {
    let data = r##"{"name": "T", "background": "#ffffff", "pieces": [], "settings": {}, "levels": []}"##;
    let script = r#"fn start(p) { let one = stroke("line", 0, 4, [[0.1, 0.4], [0.3, 0.6]]); #{ one: drawing_look(one, ["\#ff0000"]), two: drawing_look(one.sub_string(0, 1).to_upper() + one.sub_string(1), ["\#ff0000"]) } }
        fn finished() { false } fn draw() { }"#.replace("\\#", "#");
    let state = Player::new(data, &script, 0, 1, "").unwrap().state();
    let wide = |name: &str| state[name]["w"].as_f64().unwrap();
    assert!(wide("one") < 0.32 && wide("two") > 0.82, "{state}");
}

#[test]
fn an_eraser_takes_away_and_too_little_is_said() {
    let (_, whole, _) = drawn(r#"["fill", 1, 2, round(0.5, 0.5, 0.3, 0.2)]"#).unwrap();
    let (state, half, _) = drawn(r#"["fill", 1, 2, round(0.5, 0.5, 0.3, 0.2)], ["erase", 0, 9, [[0.75, 0.2], [0.75, 0.8]]], ["erase", 0, 9, [[0.68, 0.2], [0.68, 0.8]]]"#).unwrap();
    assert!(half.high[0] - half.low[0] < whole.high[0] - whole.low[0] - 0.1);
    assert_eq!(state["look"]["color"], 1);
    assert!(drawn(r#"["line", 0, 0, [[0.5, 0.5]]]"#).err().unwrap().contains("too little"));
    assert!(drawn(r#"["scribble", 0, 0, [[0.5, 0.5]]]"#).err().unwrap().contains("can't scribble"));
}

#[test]
fn a_filled_place_has_no_seams_at_any_size() {
    for size in [0.1f32, 0.3, 1.0] {
        let script = format!(r#"fn start(p) {{ #{{ one: stroke("fill", 0, 0, [[0.2, 0.2], [0.8, 0.2], [0.8, 0.8], [0.2, 0.8]]) }} }} fn finished() {{ false }} fn draw() {{ drawing(this.one, 0, 0, {size:?}, ["black"], "white"); }}"#);
        let mut player = Player::new(r##"{"name": "T", "background": "#ffffff", "colors": {"black": "#000000", "white": "#ffffff"}, "pieces": [], "settings": {}, "levels": []}"##, &script, 0, 1, "").unwrap();
        let rows: Vec<[f32; 2]> = player.items(false).unwrap().into_iter().filter_map(|i| if let Item::Shape(s) = i { (s.kind == Kind::Rect && s.w > size * 0.5 && s.angle == 0.0 && s.round == 0.0).then_some([s.y, s.y + s.h]) } else { None }).collect();
        assert!(rows.len() > 10, "{} rows at {size}", rows.len());
        // A small phone is 340 dots wide
        assert!(rows.windows(2).all(|two| (two[0][1] - two[1][0]) * 340.0 > 1.0), "a seam at {size}");
        assert!(rows[0][0] > size * 0.17 && rows[rows.len() - 1][1] < size * 0.83, "a fill stays inside its line at {size}");
    }
}

#[test]
fn copies_looks_parts_and_small_pictures() {
    let count = |draw: &str| {
        let data = json!({ "name": "Test", "background": "blue", "height": 1.5, "colors": { "blue": "#0a4a78", "red": "#ff0000" }, "content": {}, "settings": {}, "levels": [] }).to_string();
        let script = format!("fn start(puzzle) {{ #{{}} }}\nfn finished() {{ false }}\nfn draw() {{ let p = [[0.2, 0.2], [0.5, 0.3], [0.8, 0.2], [0.8, 0.8]]; {draw} }}");
        Player::new(&data, &script, 0, 1, "").unwrap().items(false).unwrap().len()
    };
    let show = |does: &str, how: &str| count(&format!("drawing(stroke(\"{does}\", 0, 3, p), 0, 0, 1, [\"red\"], \"blue\", #{{ {how} }});"));
    let one = show("line", "");
    assert_eq!(show("line", "copies: [[0.5, 0.5, 1, 0], [0.5, 0.5, 1, 90, true]]"), one * 2);
    assert_eq!(show("goo", ""), one * 3);
    assert_eq!(show("line", "part: 0"), 0);
    assert!(show("line", "part: 0.5") < one);
    // What it says it takes is what it takes, and a small picture takes no more than it may
    let says = |does: &str| count(&format!("for i in 0..drawing_many(stroke(\"{does}\", 0, 3, p)) {{ plain_rect(0, 0, 1, 1, \"red\"); }}"));
    for does in ["line", "goo", "glow", "beads"] {
        assert_eq!(says(does), show(does, ""), "{does}");
        assert!(show(does, "most: 2") <= 2, "{does}");
    }
    assert!(show("fill", "") <= says("fill"));
    assert_eq!(count("if is_drawing(\"zz9 nonsense\") || !is_drawing(stroke(\"glow\", 1, 2, p)) { plain_rect(0, 0, 1, 1, \"red\"); }"), 0);
}
