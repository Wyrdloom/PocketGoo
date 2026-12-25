//! Every game that keeps a challenge a day of its own: the page can go straight to today's, and hears once it's done.

mod common;
use common::open;
use fabric_engine_web::Player;
use serde_json::{Value, json};

/// Thursday, December 24, 2026
const DAY: i64 = 20_811;

fn games() -> Vec<String> {
    let mut all: Vec<String> = common::games().into_iter().map(|(id, _)| id).collect();
    all.dedup();
    all.retain(|id| serde_json::from_str::<Value>(&common::read(id, "game.json")).unwrap()["one_a_day"] == json!(true));
    all
}
/// What the state looks like once today's is over, from how it looks when today's is open.
fn ended(id: &str, state: &mut Value) {
    if state["trek"].is_object() { state["trek"]["screen"] = json!("end"); return; }
    if state["tops"].is_object() { state["tops"]["screen"] = json!("end"); return; }
    match id {
        "chess" => { state["solved"] = json!(true); state["today_done"] = json!([DAY, 2]); }
        "finish-the-picture" => { state["screen"] = json!("show"); state["seen"] = json!(0); state["shown"] = json!({ "day": DAY, "lines": "" }); }
        "five-letters" => { let word = state["today"]["word"].clone(); state["today"]["tries"] = json!([word]); }
        "four-groups" => state["today"]["found"] = json!([0, 1, 2, 3]),
        "goo-detective" => state["games"]["today"]["over"] = json!(true),
        _ => state["screen"] = json!("end"),
    }
}
fn with(game: &mut Player, change: impl Fn(&mut Value)) {
    let mut saved: Value = serde_json::from_str(&game.save()).unwrap();
    change(&mut saved["state"]);
    assert!(game.restore(&saved.to_string()).unwrap(), "the changed state can't be drawn");
}

#[test]
fn a_game_with_a_day_of_its_own_opens_it_from_anywhere_and_says_when_it_is_over() {
    let all = games();
    assert!(!all.is_empty() || std::env::var("GAME").is_ok());
    for id in all {
        let mut game = open(&id, 0, 5).unwrap_or_else(|e| panic!("{id}: {e}"));
        game.set_today(DAY);
        assert!(!game.status().unwrap().today_over, "{id} says today's is over before it began");
        assert!(game.open_today().unwrap_or_else(|e| panic!("{id}: {e}")), "{id}");
        for i in 0..4000 {
            game.frame(0.02).unwrap_or_else(|e| panic!("{id}: {e}"));
            common::moment(&game);
            // (Some make theirs over many frames)
            let state = game.state();
            if i > 5 && !(id == "goo-detective" && state["games"]["today"].is_null()) && !(id == "daily-path" && !state["f"].is_object()) { break; }
        }
        let state = game.state();
        let open = if state["trek"].is_object() { state["trek"]["level"] == json!(0) && state["trek"]["screen"] == json!("play") }
            else if state["tops"].is_object() { state["tops"]["topic"] == json!(-2) && state["tops"]["screen"] == json!("play") }
            else if id == "finish-the-picture" { state["screen"] == json!("paint") && state["day"] == json!(-1) }
            else { state["mode"] == json!("today") && state["screen"] != json!("home") };
        assert!(open, "{id} isn't at today's: {}", ["mode", "screen", "trek", "tops"].map(|k| state[k].to_string()).join(" "));
        assert!(!game.status().unwrap().today_over, "{id} says today's is over as it begins");
        with(&mut game, |state| ended(&id, state));
        assert!(game.status().unwrap_or_else(|e| panic!("{id}: {e}")).today_over, "{id} doesn't say that today's is over");
        // (Tomorrow it's another day's)
        game.set_today(DAY + 1);
        assert!(!game.status().unwrap().today_over, "{id} counts yesterday's as today's");
        assert!(game.open_today().unwrap(), "{id} can't open the next day's");
    }
}
