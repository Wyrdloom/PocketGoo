//! The toys and memory games, each playing itself (`shared/demo.rhai`).

mod common;
use common::open;
use serde_json::Value;

/// Watches a demo until it has gone through `games` games, and gives how each was at its end. It never stops, never says it's
/// finished, which the page would keep, and nothing pressed reaches it. It begins in the middle of a game of the player's.
fn watch(id: &str, games: usize) -> Vec<Value> {
    let mut game = open(id, 0, 5).unwrap();
    game.items(true).unwrap();
    let (x, y) = game.spots().first().map_or((0.3, 0.3), |s| (s.x + s.w / 2.0, s.y + s.h / 2.0));
    common::press(&mut game, x, y);
    game.set_demo(true);
    let mut ends: Vec<Value> = Vec::new();
    let mut last = Value::Null;
    for frames in 0.. {
        assert!(frames < 20_000, "{id} stopped going on: {}", game.state());
        game.frame(0.03).unwrap();
        if frames % 10 == 0 { common::calls_nobody_you(&mut game); }
        assert!(game.is_moving() && !game.is_finished());
        assert!(!game.key("Enter").unwrap());
        let state = game.state();
        if state["auto"]["n"] != last["auto"]["n"] && !last.is_null() { ends.push(last); }
        if ends.len() == games { break; }
        last = state;
    }
    ends
}

fn count(value: &Value) -> usize {
    value.as_array().unwrap().len()
}

#[test]
fn quick_tap_a_demo_plays_by_itself() {
    for end in watch("quick-tap", 2) { assert_eq!((end["wrong"].as_u64(), end["best"].as_u64()), (Some(0), Some(count(&end["numbers"]) as u64)), "every tap was in one flow"); }
}

#[test]
fn odd_one_out_a_demo_plays_by_itself() {
    for end in watch("odd-one-out", 2) { assert!(end["over"] == false && end["run"] == end["found"], "none was wrong"); }
}

#[test]
fn pairs_a_demo_plays_by_itself() {
    for end in watch("pairs", 3) { assert_eq!(count(&end["matched"]), count(&end["cards"])); }
}

#[test]
fn echo_a_demo_plays_by_itself() {
    for end in watch("echo", 2) { assert!(end["hearts"] == 3 && count(&end["pattern"]) == 13); }
}

#[test]
fn jigsaw_a_demo_plays_by_itself() {
    for end in watch("jigsaw", 2) { assert_eq!(count(&end["placed"]), count(&end["pieces"])); }
}

#[test]
fn color_sort_a_demo_plays_by_itself() {
    // (The second one has goo that's asleep)
    let ends = watch("color-sort", 2);
    assert!(count(&ends[1]["hidden"]) > 0);
    for end in ends { for jar in end["jars"].as_array().unwrap() { assert!(count(jar) == 0 || (count(jar) == 4 && jar.as_array().unwrap().iter().all(|goo| *goo == jar[0]))); } }
}

#[test]
fn color_by_number_a_demo_plays_by_itself() {
    let ends = watch("color-by-number", 2);
    assert!(ends[0]["left"] == 0 && ends[1]["left"] == 0 && ends[0]["rows"] == 16 && ends[0]["numbers"] != ends[1]["numbers"]);
}

#[test]
fn mirror_paint_a_demo_plays_by_itself() {
    let ends = watch("mirror-paint", 2);
    assert!(count(&ends[0]["pictures"]) == 1 && count(&ends[1]["pictures"]) == 2, "each painting hangs in the gallery");
}

#[test]
fn goo_doodle_a_demo_plays_by_itself() {
    let ends = watch("goo-doodle", 3);
    assert!(count(&ends[2]["goos"]) == 3 && ends[2]["opened"] == 2, "three drawn, and another home open");
}

#[test]
fn finish_the_picture_a_demo_plays_by_itself() {
    let ends = watch("finish-the-picture", 2);
    assert!(count(&ends[0]["pictures"]) == 1 && count(&ends[1]["pictures"]) == 2, "each picture hangs in the album");
    assert!(ends[1]["diary"] == ends[0]["diary"], "no streak comes of it");
}

#[test]
fn stack_up_a_demo_plays_by_itself() {
    let ends = watch("stack-up", 2);
    assert!(ends.iter().all(|end| count(&end["blocks"]) == 41 && end["over"] == false && end["friends"] == 4));
}

#[test]
fn goo_mold_a_demo_plays_by_itself() {
    for end in watch("goo-mold", 3) { assert_eq!(end["stars"], 3, "poured to every line: {}", end["misses"]); }
}

#[test]
fn goo_marble_a_demo_plays_by_itself() {
    for end in watch("goo-marble", 3) { assert_eq!((end["won"].as_u64(), end["falls"].as_u64()), (Some(3), Some(0)), "maze {}", end["trek"]["level"]); }
}

#[test]
fn goo_pinball_a_demo_plays_by_itself() {
    for end in watch("goo-pinball", 1) { assert_eq!((end["screen"].as_str(), end["mission"].as_u64()), (Some("end"), Some(6))); }
}
