//! Tidy Up: every room, and the ones without end, can be packed away with both wishes met, and nothing is ever stuck.

mod common;

use common::*;
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};

const GAME: &str = "tidy-up";

fn hush(player: &mut Player) {
    while player.spots().iter().any(|s| s.id == "skip") {
        press_spot(player, "skip");
    }
}

/// Opens a room, as Next does at the end of the one before.
fn room(number: i64) -> Player {
    let mut player = open(GAME, 0, 5).unwrap();
    hush(&mut player);
    if number == 1 {
        press_spot(&mut player, "play");
        hush(&mut player);
        return player;
    }
    player.act(&json!(["set", { "trek": { "screen": "end", "page": 0, "level": number - 1, "reached": number, "stars": [], "day": 0 } }])).unwrap();
    press_spot(&mut player, "on");
    hush(&mut player);
    player
}

fn data() -> Value {
    serde_json::from_str(&read(GAME, "game.json")).unwrap()
}

fn turned(rows: &Value, turns: i64) -> Vec<(i64, i64)> {
    let mut cells: Vec<(i64, i64)> = Vec::new();
    for (y, row) in rows.as_array().unwrap().iter().enumerate() {
        cells.extend(row.as_str().unwrap().char_indices().filter(|c| c.1 == '#').map(|c| (c.0 as i64, y as i64)));
    }
    for _ in 0..turns {
        let high = cells.iter().map(|c| c.1).max().unwrap();
        cells = cells.iter().map(|c| (high - c.1, c.0)).collect();
    }
    cells
}

/// Checks that everything that's put away is in one box, on nothing else.
fn check(player: &Player, data: &Value) {
    let state = player.state();
    let mut taken = std::collections::HashSet::new();
    for thing in state["things"].as_array().unwrap().iter().filter(|t| !t["at"].is_null()) {
        let rows = &data["content"]["things"].as_array().unwrap().iter().find(|t| t["id"] == thing["id"]).unwrap()["cells"];
        let mut boxes = std::collections::HashSet::new();
        for (x, y) in turned(rows, thing["turn"].as_i64().unwrap()) {
            let (x, y) = (x + thing["at"][0].as_i64().unwrap(), y + thing["at"][1].as_i64().unwrap());
            assert!(taken.insert((x, y)), "two things on one square: {state}");
            boxes.insert(state["plan"]["map"][y as usize].as_str().unwrap().chars().nth(x as usize).unwrap());
        }
        assert!(boxes.len() == 1 && !boxes.contains(&'.'), "{} is outside its box: {state}", thing["id"]);
    }
}

/// Puts everything where it was when the room was made, by tapping, or by dragging.
fn pack(player: &mut Player, data: &Value, drag: bool) {
    let plan = player.state()["plan"].clone();
    for (i, goal) in plan["things"].as_array().unwrap().iter().enumerate() {
        press_spot(player, &format!("t{i}"));
        let turns = goal[1].as_i64().unwrap();
        for _ in 0..turns {
            press_spot(player, "turn");
        }
        let (x, y) = (goal[2].as_i64().unwrap(), goal[3].as_i64().unwrap());
        let rows = &data["content"]["things"].as_array().unwrap().iter().find(|t| t["id"] == goal[0]).unwrap()["cells"];
        let cells = turned(rows, turns);
        if drag {
            let middle = |id: String| {
                let at = player.spots().iter().position(|s| s.id == id).unwrap();
                spot_at(player, at)
            };
            // From its middle to the middle of the squares it goes on. It's carried a little above the finger
            let (wide, high) = (cells.iter().map(|c| c.0).max().unwrap(), cells.iter().map(|c| c.1).max().unwrap());
            let map = plan["map"].as_array().unwrap();
            let any = (0..map.len()).flat_map(|r| map[r].as_str().unwrap().char_indices().map(move |(c, l)| (c, r, l))).filter(|s| s.2 != '.').collect::<Vec<_>>();
            let (first, other) = (any[0], any.iter().find(|s| s.0 != any[0].0).unwrap());
            let (a, b) = (middle(format!("sq{},{}", first.0, first.1)), middle(format!("sq{},{}", other.0, other.1)));
            let size = (b.0 - a.0) / (other.0 as f32 - first.0 as f32);
            let to = (a.0 + (x as f32 + wide as f32 / 2.0 - first.0 as f32) * size, a.1 + (y as f32 + high as f32 / 2.0 - first.1 as f32) * size + 0.045);
            let from = middle(format!("t{i}"));
            player.act(&json!(["pull", from.0, from.1, to.0, to.1])).unwrap();
        } else {
            // The square under its middle, or the nearest it covers
            let (wide, high) = (cells.iter().map(|c| c.0).max().unwrap() as f32 / 2.0, cells.iter().map(|c| c.1).max().unwrap() as f32 / 2.0);
            let near = |c: &(i64, i64)| (c.0 as f32 - wide).hypot(c.1 as f32 - high);
            let best = cells.iter().min_by(|a, b| near(a).total_cmp(&near(b))).unwrap();
            press_spot(player, &format!("sq{},{}", x + best.0, y + best.1));
        }
        assert!(!player.state()["things"][i]["at"].is_null(), "{} didn't go in at {x}, {y}: {}", goal[0], player.state()["things"]);
        check(player, data);
    }
}

#[test]
fn every_room_can_be_packed_with_both_wishes_met() {
    let data = data();
    for number in 1..=30 {
        let mut player = room(number);
        assert_eq!(player.state()["plan"]["name"], data["content"]["rooms"][number as usize - 1]["name"]);
        pack(&mut player, &data, number % 2 == 0);
        // (A wish can be met some other way where two places are as good, but the room is always done)
        press_spot(&mut player, "done");
        let state = player.state();
        assert_eq!((&state["trek"]["screen"], &state["stars"]), (&json!("end"), &json!(3)), "{} {}", state["plan"]["name"], state["things"]);
    }
}

#[test]
fn moving_days_never_run_out() {
    for number in (31..75).chain([200, 1000]) {
        let mut player = room(number);
        let plan = player.state()["plan"].clone();
        for _ in plan["things"].as_array().unwrap() {
            press_spot(&mut player, "help");
        }
        assert_eq!(player.state()["met"], json!([true, true]), "{plan}");
        press_spot(&mut player, "done");
        assert_eq!(player.state()["stars"], 2, "a room done by Help alone gives two");
        assert_eq!(room(number).state()["plan"], plan, "the same number is the same room");
    }
}

#[test]
fn help_always_gets_on_whatever_was_done_before() {
    let data = data();
    let mut random = Random::new(3);
    for number in [6, 13, 18, 22, 30, 41] {
        let mut player = room(number);
        for _ in 0..80 {
            let spots: Vec<String> = player.spots().iter().map(|s| s.id.clone()).filter(|id| id.starts_with("sq") || id.starts_with('t')).collect();
            let id = random.pick(&spots).unwrap().clone();
            press_spot(&mut player, &id);
            check(&player, &data);
        }
        // Something left on the floor is said, and ends nothing
        let count = player.state()["things"].as_array().unwrap().len();
        for _ in 0..count {
            press_spot(&mut player, "help");
            check(&player, &data);
        }
        press_spot(&mut player, "done");
        assert_eq!(player.state()["trek"]["screen"], "end");
    }
}

#[test]
fn a_room_isnt_done_until_everything_is_away() {
    let mut player = room(3);
    press_spot(&mut player, "done");
    assert_eq!(player.state()["trek"]["screen"], "play");
    // Whatever's in a box can come out again
    press_spot(&mut player, "help");
    let at = player.state()["things"].as_array().unwrap().iter().position(|t| !t["at"].is_null()).unwrap();
    let square = player.spots().iter().position(|s| s.id.starts_with("sq") && !s.label.starts_with("Free")).unwrap();
    let (x, y) = spot_at(&player, square);
    let was = player.state();
    player.act(&json!(["pull", x, y, 0.5, 1.3])).unwrap_or_else(|e| panic!("{e}: {was} {}", player.state()));
    assert!(player.state()["things"][at]["at"].is_null());
    let mut again = open(GAME, 0, 5).unwrap();
    assert!(again.restore(&player.save()).unwrap());
    assert_eq!(again.state(), player.state());
}

#[test]
fn todays_room_is_the_same_for_everybody() {
    let today = |seed| {
        let mut player = open(GAME, 0, seed).unwrap();
        hush(&mut player);
        press_spot(&mut player, "today");
        hush(&mut player);
        player.state()["plan"].clone()
    };
    assert_eq!(today(1), today(2));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("tidy-up", || {
        let mut player = room(2);
        pack(&mut player, &data(), false);
        press_spot(&mut player, "done");
    });
}
