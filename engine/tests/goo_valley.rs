//! Goo Valley's neighbors: they become friends an order at a time, their helpers do what they're said to, and six
//! lanterns bring a fair with a wish. (Farming itself is in rules.rs.)

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

const NOON: i64 = 1_800_000_000;

fn farm(state: Value) -> Player {
    let mut game = open("goo-valley", 0, 4).unwrap();
    game.set_clock(NOON);
    game.frame(0.05).unwrap();
    press_spot(&mut game, "skip");
    let stock: serde_json::Map<String, Value> = ["wheat", "carrot", "berry", "pumpkin", "star", "flour", "jam", "soup", "bread", "pie"].iter().map(|id| (id.to_string(), json!(500))).collect();
    game.act(&json!(["set", { "stock": stock, "goal": 99, "next_call": 9999.0, "tab": "orders" }])).unwrap();
    game.act(&json!(["set", state])).unwrap();
    game
}

fn run_for(game: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.05) as usize {
        game.frame(0.05).unwrap();
    }
}

fn set_up(game: &mut Player, change: impl Fn(&mut Value)) {
    let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
    change(&mut saved["state"]);
    assert!(game.restore(&saved.to_string()).unwrap());
}

/// Fills one of the three orders, and gives back who it was for.
fn fill(game: &mut Player, card: usize) -> usize {
    let who = game.state()["orders"][card]["who"].as_u64().unwrap() as usize;
    press_spot(game, &format!("card {card}"));
    who
}

#[test]
fn every_neighbor_becomes_a_friend_and_six_lanterns_bring_a_fair() {
    let mut game = farm(json!({}));
    let mut filled = [0; 6];
    let mut orders = 0;
    while game.state()["fairs"] == 0 {
        let who = fill(&mut game, orders % 3);
        filled[who] += 1;
        orders += 1;
        assert!(orders < 120, "{filled:?}");
        let told = game.state()["talk"].as_array().is_some_and(|talk| !talk.is_empty());
        assert_eq!(told, [1, 3, 6].contains(&filled[who]), "neighbor {who} after {} orders", filled[who]);
        if told { press_spot(&mut game, "skip"); }
        // Nobody asks for two things at once
        let mut asking: Vec<i64> = game.state()["orders"].as_array().unwrap().iter().map(|o| o["who"].as_i64().unwrap()).collect();
        asking.sort();
        asking.dedup();
        assert_eq!(asking.len(), 3);
        game.frame(0.05).unwrap();
    }
    assert!(filled.iter().all(|&n| n >= 6), "{filled:?}");
    press_spot(&mut game, "skip");
    press_spot(&mut game, "wish pay");
    assert_eq!(game.state()["wishes"], json!({ "pay": 1 }));
    // The next one comes 24 orders on
    for n in 0..24 {
        assert_eq!(game.state()["fairs"], 1, "after {n}");
        fill(&mut game, n % 3);
        game.frame(0.05).unwrap();
    }
    assert_eq!(game.state()["fairs"], 2);
}

#[test]
fn helpers_water_dig_and_plant_again() {
    let wheat = |at: i64| json!([{ "kind": "field", "c": 2, "r": 3, "crop": "wheat", "at": at, "wet": false }]);
    let mut alone = farm(json!({ "things": wheat(NOON) }));
    let mut helped = farm(json!({ "things": wheat(NOON), "bond": [3, 3, 0, 0, 3, 0] }));
    let had = |game: &Player| game.state()["stock"].as_object().unwrap().values().map(|n| n.as_i64().unwrap()).sum::<i64>();
    let before = had(&helped);
    run_for(&mut alone, 45.0);
    run_for(&mut helped, 45.0);
    assert_eq!((&alone.state()["things"][0]["wet"], &helped.state()["things"][0]["wet"]), (&json!(false), &json!(true)));
    assert_eq!((had(&alone), had(&helped)), (before, before + 1));
    // Some fields are planted again by themselves, and without that helper none are
    for (game, some) in [(&mut alone, false), (&mut helped, true)] {
        let again = (0..30).filter(|_| {
            game.act(&json!(["set", { "things": wheat(0) }])).unwrap();
            press_spot(game, "at 2 3");
            game.state()["things"][0]["crop"] == "wheat"
        }).count();
        assert_eq!((again > 0, again < 30), (some, true), "{again} of 30");
    }
}

#[test]
fn a_farm_from_before_there_were_friends_knows_its_neighbors() {
    let mut game = farm(json!({}));
    set_up(&mut game, |state| {
        for key in ["bond", "help", "drip", "fairs", "fair_from", "wishes", "wishing", "began", "talk", "said", "told"] { state.as_object_mut().unwrap().remove(key); }
        state["filled"] = json!(40);
    });
    game.frame(0.05).unwrap();
    assert_eq!(game.state()["bond"], json!([2, 2, 2, 2, 2, 2]));
    // So the next order brings a helper
    let who = fill(&mut game, 0);
    assert_eq!((&game.state()["bond"][who], &game.state()["told"]), (&json!(3), &json!([format!("n{who} 2")])));
}

#[test]
fn every_eight_orders_bring_a_season_that_helps() {
    let field = |crop: &str| json!([{ "kind": "field", "c": 2, "r": 3, "crop": crop, "at": 0 }, { "kind": "pot", "c": 4, "r": 3, "job": "", "at": 0 }]);
    let bond = json!([1, 1, 0, 0, 0, 0]);
    // What a ripe crop gives (no giant gives less than six), and how old what's planted or cooked is at once
    let gives = |filled: i64, crop: &str| {
        let mut game = farm(json!({ "filled": filled, "tab": "farm", "bond": bond }));
        game.items(true).unwrap();
        let mut least = i64::MAX;
        for _ in 0..6 {
            let before = game.state()["stock"][crop].as_i64().unwrap();
            game.act(&json!(["set", { "things": field(crop) }])).unwrap();
            press_spot(&mut game, "at 2 3");
            least = least.min(game.state()["stock"][crop].as_i64().unwrap() - before);
        }
        least
    };
    assert_eq!([gives(0, "wheat"), gives(8, "wheat"), gives(8, "berry"), gives(16, "pumpkin"), gives(24, "carrot"), gives(32, "wheat")], [2, 2, 3, 3, 3, 3]);
    let age = |filled: i64, tab: &str, press: &str, thing: usize| {
        let mut game = farm(json!({ "filled": filled, "tab": tab, "seed": "berry", "bond": bond, "things": field("") }));
        press_spot(&mut game, press);
        NOON - game.state()["things"][thing]["at"].as_i64().unwrap()
    };
    let (plants, cooks) = (|filled| age(filled, "farm", "at 2 3", 0), |filled| age(filled, "craft", "card jam", 1));
    assert_eq!([plants(0), plants(8), plants(16), plants(24), plants(32)], [0, 30, 0, 0, 36]);
    assert_eq!([cooks(0), cooks(8), cooks(24), cooks(32)], [0, 0, 30, 0]);
}

#[test]
fn the_eighth_order_turns_the_season() {
    let mut game = farm(json!({ "filled": 7 }));
    fill(&mut game, 0);
    assert!(game.state()["note"].as_str().unwrap().starts_with("Summer"), "{}", game.state()["note"]);
    assert!(game.spots().iter().any(|s| s.id == "season" && s.label.starts_with("Summer. 8 orders")) || !game.state()["talk"].as_array().unwrap().is_empty());
}
