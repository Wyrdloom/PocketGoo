//! Goo Café: every order can be made with what's on the shelves, the whole café can be earned and every story heard, and a
//! wrong order never does more than miss a few coins.

mod common;

use common::*;
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};

const GAME: &str = "goo-cafe";

/// Lets time pass, and people talk, until there's something to do.
fn until_asked(player: &mut Player) {
    for _ in 0..2000 {
        if player.spots().iter().any(|s| s.id == "skip") {
            press_spot(player, "skip");
        } else if ["board", "tell", "make", "close", "shop"].contains(&phase(player).as_str()) {
            return;
        } else {
            player.frame(0.05).unwrap();
        }
    }
    panic!("nobody comes: {}", phase(player));
}

fn phase(player: &Player) -> String {
    player.state()["phase"].as_str().unwrap().to_string()
}

fn number(player: &Player, name: &str) -> i64 {
    player.state()[name].as_i64().unwrap()
}

fn begin(seed: u64) -> Player {
    let mut player = open(GAME, 0, seed).unwrap();
    until_asked(&mut player);
    player
}

fn put(player: &mut Player, order: &Value) {
    let mut parts = vec![("cups", &order["cup"]), ("drinks", &order["drink"]), ("treats", &order["treat"])];
    parts.extend(order["tops"].as_array().unwrap().iter().map(|top| ("tops", top)));
    for (kind, id) in parts {
        let id = id.as_str().unwrap();
        if !id.is_empty() {
            press_spot(player, &format!("put {kind} {id}"));
        }
    }
}

/// What the guest being served now asked for.
fn wanted(player: &Player) -> Value {
    let state = player.state();
    state["who"][state["at"].as_u64().unwrap() as usize]["want"].clone()
}

/// Serves everybody until the café closes, each with what `choose` says.
fn play_day(player: &mut Player, mut choose: impl FnMut(&Player) -> Value) {
    loop {
        until_asked(player);
        match phase(player).as_str() {
            "tell" | "board" => press_spot(player, "got"),
            "make" => {
                let order = choose(player);
                put(player, &order);
                press_spot(player, "serve");
                assert_eq!(phase(player), "happy");
            }
            _ => return,
        }
    }
}

/// Buys what there are coins for, and opens the next day.
fn shop(player: &mut Player, prices: &[(String, i64)]) {
    press_spot(player, "shop");
    until_asked(player);
    for page in 0..3 {
        for (i, (id, price)) in prices.iter().enumerate().skip(page * 8).take(8) {
            if player.state()["own"][id].is_null() && number(player, "coins") >= *price {
                press_spot(player, &format!("thing{i}"));
                assert!(!player.state()["own"][id].is_null(), "{id} was paid for");
                until_asked(player);
            }
        }
        press_spot(player, "page");
    }
    press_spot(player, "next");
}

fn data() -> Value {
    serde_json::from_str(&read(GAME, "game.json")).unwrap()
}

#[test]
fn a_good_memory_earns_the_whole_cafe_and_hears_every_story() {
    let data = data();
    let prices: Vec<(String, i64)> =
        data["content"]["things"].as_array().unwrap().iter().map(|t| (t["id"].as_str().unwrap().to_string(), t["price"].as_i64().unwrap())).collect();
    let regulars = data["content"]["regulars"].as_array().unwrap().len();
    let mut player = begin(3);
    let (mut hidden, mut specials, mut changed) = (0, 0, 0);
    for day in 1..=90 {
        assert_eq!(number(&player, "day"), day);
        play_day(&mut player, |p| {
            hidden += i32::from(p.state()["who"][0]["usual"] == true);
            let state = p.state();
            let guest = &state["who"][state["at"].as_u64().unwrap() as usize];
            if guest["ask"].is_string() {
                specials += 1;
                // Asked for just as it was on the board, or with one thing changed, which is said
                let (want, board) = (&guest["want"], &state["special"]["want"]);
                let same = ["cup", "drink", "tops", "treat"].iter().filter(|part| want[*part] == board[*part]).count();
                let ask = guest["ask"].as_str().unwrap();
                assert!(ask.ends_with("yesterday!") || same == if ask.ends_with("please!") { 4 } else { 3 }, "{ask}: {want} and {board}");
                changed += i32::from(same == 3);
            }
            wanted(p)
        });
        // Closed and opened again, all of it is still there
        if day == 9 {
            let mut again = open(GAME, 0, 3).unwrap();
            assert!(again.restore(&player.save()).unwrap());
            assert_eq!(again.state(), player.state());
            player = again;
        }
        shop(&mut player, &prices);
        let state = player.state();
        if state["own"].as_object().unwrap().len() == prices.len() && state["gifts"].as_array().unwrap().len() == regulars {
            println!("all of it by day {day}, after {} guests, {specials} specials, {changed} changed", state["served"]);
            assert_eq!(state["best"], state["served"], "every order was made by heart");
            assert!(day > 15, "it's over too soon");
            assert!(hidden > 10, "regulars come to ask for the usual");
            assert!(specials > 20 && changed > 5, "{specials} specials, {changed} with something changed");
            return;
        }
    }
    panic!("not finished: {}", player.state());
}

#[test]
fn guessing_earns_much_less_and_still_gets_on() {
    let (mut good, mut poor) = (begin(8), begin(8));
    let mut random = Random::new(4);
    let (mut good_coins, mut poor_coins) = (0, 0);
    for _ in 0..12 {
        play_day(&mut good, wanted);
        play_day(&mut poor, |p| {
            let shelf = p.state()["shelf"].clone();
            let mut any = |row: usize| random.pick(shelf[row].as_array().unwrap()).map_or(json!(""), |part| part["id"].clone());
            json!({ "cup": any(0), "drink": any(1), "tops": [], "treat": any(3) })
        });
        good_coins += number(&good, "earned");
        poor_coins += number(&poor, "earned");
        press_spot(&mut good, "next");
        press_spot(&mut poor, "next");
    }
    assert!(poor_coins > 60, "guessing still earns something: {poor_coins}");
    assert!(poor_coins * 2 < good_coins, "guessing earned {poor_coins}, and a good memory {good_coins}");
}

#[test]
fn asking_again_costs_only_the_tip() {
    let earned = |ask: bool| {
        let mut player = begin(5);
        press_spot(&mut player, "got");
        if ask {
            for _ in 0..3 {
                press_spot(&mut player, "ask");
                assert_eq!(player.state()["peek"], true);
                press_spot(&mut player, "got");
            }
        }
        let order = wanted(&player);
        put(&mut player, &order);
        press_spot(&mut player, "serve");
        (number(&player, "coins"), number(&player, "row"))
    };
    let tip = data()["settings"]["tip"].as_i64().unwrap();
    let (by_heart, asked) = (earned(false), earned(true));
    assert_eq!(by_heart.0 - asked.0, tip);
    assert_eq!((by_heart.1, asked.1), (1, 0));
    assert!(asked.0 > 0);
}

#[test]
fn a_slip_of_the_finger_can_be_taken_back() {
    let mut player = begin(5);
    press_spot(&mut player, "got");
    // Nothing is served until there's something in a cup
    press_spot(&mut player, "serve");
    assert_eq!(phase(&player), "make");
    press_spot(&mut player, "put cups mug");
    press_spot(&mut player, "put cups mug");
    assert_eq!(player.state()["tray"]["cup"], "");
    press_spot(&mut player, "put cups glass");
    press_spot(&mut player, "put drinks tea");
    player.key("Backspace").unwrap();
    assert_eq!(player.state()["tray"], json!({ "cup": "", "drink": "", "tops": [], "treat": "" }));
    press_spot(&mut player, "serve");
    assert_eq!(phase(&player), "make");
}

#[test]
fn space_takes_and_serves_every_order_and_opens_the_next_day() {
    let mut player = begin(6);
    for _ in 0..40 {
        until_asked(&mut player);
        if phase(&player) == "make" {
            let order = wanted(&player);
            put(&mut player, &order);
        }
        assert!(player.key(" ").unwrap());
        if number(&player, "day") == 2 {
            return;
        }
    }
    panic!("the day never ended");
}

#[test]
fn at_any_width_everything_can_be_pressed_and_every_thing_bought() {
    let things = data()["content"]["things"].as_array().unwrap().len();
    for beside in [0.0_f32, 0.35, 0.6, 1.1, 1.6] {
        let mut player = begin(3);
        player.set_spare([beside, 0.0]).unwrap();
        let a = if beside < 0.5 { 0.0 } else { beside };
        let fits = |player: &Player, what: &str| {
            let spots: Vec<_> = player.spots().iter().map(|s| (s.id.clone(), s.x, s.y, s.w, s.h)).collect();
            for (i, s) in spots.iter().enumerate() {
                assert!(s.1 >= -a && s.1 + s.3 <= 1.0 + a && s.2 >= 0.0 && s.2 + s.4 <= 1.6, "{what} at {beside}: {s:?}");
                for o in &spots[i + 1..] {
                    assert!(s.1 + s.3 <= o.1 + 0.001 || o.1 + o.3 <= s.1 + 0.001 || s.2 + s.4 <= o.2 + 0.001 || o.2 + o.4 <= s.2 + 0.001, "{what} at {beside}: {s:?} over {o:?}");
                }
            }
        };
        // (With everything on the shelves)
        let set = |player: &mut Player, state: Value| player.act(&json!(["set", state])).unwrap();
        set(&mut player, json!({ "served": 200, "coins": 0, "talk": [], "told": ["start", "shop", "all", "special", "ask", "swap", "before"] }));
        press_spot(&mut player, "got");
        fits(&player, "making");
        press_spot(&mut player, "ask");
        fits(&player, "asking again");
        set(&mut player, json!({ "peek": false, "phase": "shop", "coins": 100_000, "talk": [] }));
        // Every page of the shop, however many there are
        for _ in 0..3 {
            fits(&player, "the shop");
            let ids: Vec<String> = player.spots().iter().map(|s| s.id.clone()).collect();
            let own = player.state()["own"].as_object().unwrap().len();
            for id in ids.iter().filter(|id| id.starts_with("thing")) {
                press_spot(&mut player, id);
            }
            if player.state()["own"].as_object().unwrap().len() == things {
                break;
            }
            assert!(player.state()["own"].as_object().unwrap().len() > own, "nothing new at {beside}");
            press_spot(&mut player, "page");
        }
        assert_eq!(player.state()["own"].as_object().unwrap().len(), things, "at {beside}");
    }
}
