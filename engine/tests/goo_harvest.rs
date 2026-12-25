//! Goo Harvest's kinds of farm: which two can be chosen next, and what each does by itself.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

fn set(game: &mut Player, what: Value) {
    game.act(&json!(["set", what])).unwrap();
}

/// A second farm of one kind, with nobody asking for anything.
fn farm(land: &str) -> Player {
    let mut game = open("goo-harvest", 0, 3).unwrap();
    set(&mut game, json!({ "farm": 1, "phase": "won", "wait": 0.0, "offer": [land, "meadow"] }));
    press_spot(&mut game, "on");
    assert_eq!(game.state()["land"], land);
    set(&mut game, json!({ "next_ask": 999.0, "next_gold": 999.0 }));
    game
}

fn wait(game: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.05) as usize { game.frame(0.05).unwrap(); }
}

fn growing(game: &Player) -> usize {
    let state = game.state();
    state["fields"][0]["ripe"].as_array().unwrap().iter().filter(|r| r.as_f64() > state["time"].as_f64()).count()
}

#[test]
fn a_finished_farm_offers_two_other_kinds() {
    let mut game = open("goo-harvest", 0, 3).unwrap();
    let mut seen = std::collections::BTreeSet::new();
    for farm in 1..=6 {
        let state = game.state();
        let was = state["land"].clone();
        let mut fields = state["fields"].clone();
        for field in fields.as_array_mut().unwrap() { field["open"] = json!(true); }
        set(&mut game, json!({ "fields": fields, "sold": state["order"], "held": [1, 0, 0, 0], "x": 0.0, "z": 1.5 }));
        wait(&mut game, 1.2);
        let offer = game.state()["offer"].clone();
        assert!(offer[0] != offer[1] && offer[0] != was && offer[1] != was, "after {was}: {offer}");
        press_spot(&mut game, if farm % 2 == 0 { "other" } else { "on" });
        assert_eq!(game.state()["farm"], farm + 1);
        seen.insert(game.state()["land"].to_string());
        seen.insert(offer[0].to_string());
    }
    assert_eq!(seen.len(), 5, "all of them come up in the first few: {seen:?}");
}

#[test]
fn rain_ripens_frost_slides_and_a_bunny_can_be_caught() {
    let unripe = |game: &mut Player| {
        let mut fields = game.state()["fields"].clone();
        fields[0]["ripe"] = json!(vec![900.0; 42]);
        set(game, json!({ "fields": fields }));
    };
    let mut rain = farm("rain");
    let mut dry = farm("meadow");
    for game in [&mut rain, &mut dry] { unripe(game); wait(game, 21.0); }
    assert_eq!((growing(&rain), growing(&dry)), (0, 42));

    // Let go of, frost carries on for a while
    let mut gone = Vec::new();
    for land in ["snow", "meadow"] {
        let mut game = farm(land);
        set(&mut game, json!({ "x": 0.0, "z": 3.0 }));
        for _ in 0..20 { game.key("ArrowRight").unwrap(); game.frame(0.05).unwrap(); }
        game.key_up("ArrowRight");
        game.frame(0.05).unwrap();
        let x = game.state()["x"].as_f64().unwrap();
        wait(&mut game, 1.0);
        gone.push(game.state()["x"].as_f64().unwrap() - x);
    }
    assert!(gone[0] > 0.4 && gone[1] < 0.2, "{gone:?}");

    let mut game = farm("bunny");
    set(&mut game, json!({ "coins": 0, "x": 0.0, "z": 3.5, "next_bunny": 99.0, "bunnies": [{ "x": -4.0, "z": 3.5, "way": 1.0, "crop": 1, "id": 1, "t": 0.0 }] }));
    wait(&mut game, 1.0);
    assert_eq!(game.state()["coins"], 0);
    wait(&mut game, 1.5);
    assert_eq!((&game.state()["coins"], &game.state()["bunnies"]), (&json!(30), &json!([])));
}

#[test]
fn a_farm_from_before_there_were_kinds_goes_on() {
    let mut game = open("goo-harvest", 0, 3).unwrap();
    let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
    let state = saved["state"].as_object_mut().unwrap();
    for key in ["land", "offer", "slide", "bunnies", "next_rain", "wet", "next_bunny"] { state.remove(key); }
    state.insert("phase".into(), json!("won"));
    assert!(game.restore(&saved.to_string()).unwrap());
    wait(&mut game, 0.2);
    press_spot(&mut game, "on");
    wait(&mut game, 0.2);
    assert_eq!((&game.state()["farm"], &game.state()["land"]), (&json!(2), &Value::Null));
}

/// A demo keeps selling on every kind of farm, also where it slides.
#[test]
fn a_demo_farms_every_kind() {
    for land in ["meadow", "rain", "bunny", "moon", "snow"] {
        let mut game = open("goo-harvest", 0, 5).unwrap();
        game.set_demo(true);
        game.frame(0.05).unwrap();
        set(&mut game, json!({ "land": land, "slide": [0.0, 0.0] }));
        let sold = |game: &Player| game.state()["sold"].as_array().unwrap().iter().map(|n| n.as_i64().unwrap()).sum::<i64>();
        for part in 0..3 {
            let before = sold(&game);
            wait(&mut game, 20.0);
            assert!(sold(&game) > before || game.state()["phase"] != "play", "{land}: sold nothing in part {part}");
            if game.state()["phase"] != "play" { break; }
        }
    }
}
