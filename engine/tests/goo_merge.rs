//! Goo Merge's shining squares: where they are, what they do, and a save from before there were any. (Merging and
//! whole campaigns are in concepts.rs.)

mod common;
use common::*;
use serde_json::{Value, json};

#[test]
fn two_squares_shine_from_the_third_stage_and_whoever_starts_there_hits_harder() {
    let mut game = open("goo-merge", 0, 1).unwrap();
    assert_eq!(game.state()["bright"], json!([]));
    let mut places = std::collections::BTreeSet::new();
    for stage in 3..9 {
        // Winning the stage before sets this one up
        let one = |id: i64, level: i64, at: i64| json!({ "id": id, "kind": "sword", "level": level, "at": at });
        game.act(&json!(["set", { "stage": stage - 1, "phase": "plan", "gifts": { "prize": 9 }, "team": [one(901, 9, 2)], "foes": [one(801, 1, 2)] }])).unwrap();
        press_spot(&mut game, "fight");
        for _ in 0..400 { if game.state()["phase"] == "fight" { game.frame(0.05).unwrap(); } }
        assert_eq!((&game.state()["phase"], &game.state()["stage"]), (&json!("won"), &json!(stage)));
        let bright: Vec<i64> = game.state()["bright"].as_array().unwrap().iter().map(|at| at.as_i64().unwrap()).collect();
        assert!(bright.len() == 2 && bright[0] < 5 && (5..10).contains(&bright[1]), "{bright:?}");
        places.insert(bright);
    }
    assert!(places.len() > 2, "they move: {places:?}");

    let one = |id: i64, kind: &str, at: i64| json!({ "id": id, "kind": kind, "level": 3, "at": at });
    let hits = |bright: Value| {
        let mut game = open("goo-merge", 0, 1).unwrap();
        game.act(&json!(["set", { "stage": 6, "gifts": { "prize": 1 }, "bright": bright, "team": [one(901, "sword", 1), one(902, "sword", 2), one(903, "shield", 7)] }])).unwrap();
        press_spot(&mut game, "fight");
        let fighters = game.state()["fighters"].clone();
        let of = |id: i64, key: &str| fighters.as_array().unwrap().iter().find(|f| f["id"] == id).unwrap()[key].as_f64().unwrap();
        [of(901, "hits"), of(902, "hits"), of(903, "hp")]
    };
    let (with, plain) = (hits(json!([1, 7])), hits(Value::Null));
    assert!((with[0] / plain[0] - 1.4).abs() < 0.01 && with[1] == plain[1] && (with[2] / plain[2] - 1.4).abs() < 0.01, "{with:?} {plain:?}");
}
