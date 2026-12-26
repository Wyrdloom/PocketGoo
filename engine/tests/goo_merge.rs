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

/// A boss shows a slam for over a second. It hurts whoever's near, unless the bucket is tipped over the boss meanwhile. That stops
/// it and leaves the boss dizzy, and the bucket fills again.
#[test]
fn a_boss_shows_a_slam_that_the_bucket_stops() {
    let slam = |tips: bool| {
        let mut game = open("goo-merge", 0, 1).unwrap();
        let one = |id: i64, at: i64| json!({ "id": id, "kind": "sword", "level": 4, "at": at });
        game.act(&json!(["set", { "stage": 5, "bright": [], "team": [one(901, 1), one(902, 2), one(903, 3)], "foes": [{ "id": 801, "kind": "sword", "level": 4, "at": 2, "boss": true }] }])).unwrap();
        press_spot(&mut game, "fight");
        let of = |game: &fabric_engine_web::Player, id: i64| game.state()["fighters"].as_array().unwrap().iter().find(|f| f["id"] == id).cloned().unwrap();
        // (Everybody holds out for long enough)
        let mut fighters = game.state()["fighters"].clone();
        for f in fighters.as_array_mut().unwrap() { f["hp"] = json!(9000.0); f["most"] = json!(9000.0); }
        game.act(&json!(["set", { "fighters": fighters }])).unwrap();
        let gathering = |game: &fabric_engine_web::Player| of(game, 801)["gather"].as_f64().unwrap_or(0.0) > 0.0;
        let mut waited = 0;
        while !gathering(&game) { game.frame(0.05).unwrap(); waited += 1; assert!(waited < 200, "the boss never gathers himself"); }
        let mine = |game: &fabric_engine_web::Player| (901..904).map(|id| of(game, id)["hp"].as_f64().unwrap()).sum::<f64>();
        let (before, mut shown) = (mine(&game), 0);
        if tips { for _ in 0..6 { game.frame(0.05).unwrap(); }; press_spot(&mut game, "splash"); }
        while gathering(&game) { game.frame(0.05).unwrap(); shown += 1; assert!(shown < 100); }
        for _ in 0..2 { game.frame(0.05).unwrap(); }
        (before - mine(&game), shown, of(&game, 801)["dizzy"].as_f64().unwrap(), game.state()["splash"].as_f64().unwrap())
    };
    let (hurt, shown, _, _) = slam(false);
    let (spared, _, dizzy, bucket) = slam(true);
    assert!(shown > 20, "{shown}");
    assert!(hurt > spared + 30.0, "{hurt} {spared}");
    // Tipped too soon, it does nothing to the boss, and it's slow to fill again
    let mut game = open("goo-merge", 0, 1).unwrap();
    let one = |id: i64, at: i64| json!({ "id": id, "kind": "sword", "level": 4, "at": at });
    game.act(&json!(["set", { "stage": 5, "bright": [], "team": [one(901, 1)], "foes": [{ "id": 801, "kind": "sword", "level": 4, "at": 12, "boss": true }] }])).unwrap();
    press_spot(&mut game, "fight");
    game.act(&json!(["set", { "splash": 1.0 }])).unwrap();
    let boss = |game: &fabric_engine_web::Player| game.state()["fighters"].as_array().unwrap().iter().find(|f| f["id"] == 801).unwrap()["hp"].clone();
    let before = boss(&game);
    press_spot(&mut game, "splash");
    assert_eq!(boss(&game), before);
    for _ in 0..40 { game.frame(0.05).unwrap(); }
    assert!(game.state()["splash"].as_f64().unwrap() < 0.3 && bucket > 0.3);
    assert!(dizzy > 2.0 && (0.0..1.0).contains(&bucket), "{dizzy} {bucket}");
}
