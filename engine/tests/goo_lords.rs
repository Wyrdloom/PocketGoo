//! Goo Lords, played by test players that gather, build, and lead as a person would.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

/// `cargo test --release --test goo_lords -- --ignored --nocapture how_long` prints how long its frames take.
#[test]
#[ignore = "It only prints times"]
fn how_long_frames_take() {
    for (mission, more) in [(1, 0), (6, 0), (6, 20), (6, 45), (6, 80)] {
        let mut game = open("goo-lords", 0, 1).unwrap();
        begin(&mut game, mission);
        let state = game.state();
        let mut b = state["b"].clone();
        let like: Vec<Value> = b["all"].as_array().unwrap().iter().filter(|t| t["kind"] == "guard" || t["kind"] == "slinger").cloned().collect();
        for i in 0..more {
            let mut one = like[i % like.len()].clone();
            one["id"] = json!(1000 + i);
            b["all"].as_array_mut().unwrap().push(one);
        }
        game.act(&json!(["set", { "b": b }])).unwrap();
        let (mut frame, mut draw, mut worst) = (0.0, 0.0, 0.0_f64);
        for _ in 0..600 {
            let began = std::time::Instant::now();
            game.frame(0.016).unwrap(); common::moment(&game);
            let t = began.elapsed().as_secs_f64() * 1000.0;
            frame += t / 600.0;
            worst = worst.max(t);
            let began = std::time::Instant::now();
            game.items(false).unwrap();
            game.scene();
            draw += began.elapsed().as_secs_f64() * 1000.0 / 600.0;
        }
        println!("mission {mission}, {} things: frame {frame:.2} ms, slowest {worst:.2}, drawing {draw:.2}", game.state()["b"]["all"].as_array().unwrap().len());
    }
}

/// Opens a mission as if the ones before were done, past its first lines.
fn begin(game: &mut Player, mission: usize) {
    game.act(&json!(["set", { "reached": 9, "talk": [], "phase": "map" }])).unwrap();
    game.act(&json!(["spot", format!("stop{mission}")])).unwrap();
    game.act(&json!(["set", { "talk": [] }])).unwrap();
}

fn num(v: &Value) -> f64 {
    v.as_f64().unwrap_or(0.0)
}

/// How a player plays: `careful` ones build up and choose their moment, others go at once with whoever they have.
struct Leader {
    careful: bool,
    /// Seconds until the fighters get another order
    rest: f64,
}

struct Outcome {
    phase: String,
    seconds: f64,
    setbacks: usize,
}

/// Taps a place on the land, with the view moved there first.
fn tap(game: &mut Player, x: f64, z: f64) {
    game.act(&json!(["set", { "cx": x, "cz": z }])).unwrap();
    press(game, 0.5, 0.72);
}

/// Presses a button if it's there now.
fn try_spot(game: &mut Player, id: &str) -> bool {
    let there = game.spots().iter().any(|s| s.id == id);
    if there {
        press_spot(game, id);
    }
    there
}

fn things<'a>(b: &'a Value, side: &'a str, kind: &'a str) -> impl Iterator<Item = &'a Value> {
    b["all"].as_array().unwrap().iter().filter(move |t| t["side"] == side && (kind.is_empty() || t["kind"] == kind))
}

impl Leader {
    fn turn(&mut self, game: &mut Player, content: &Value, seconds: f64) {
        let state = game.state();
        let b = &state["b"];
        let mission = &content["missions"][state["mission"].as_u64().unwrap() as usize - 1];
        let builds: Vec<&str> = mission["builds"].as_array().unwrap().iter().filter_map(|k| k.as_str()).collect();
        let you = &b["tally"]["you"];
        let goal = &mission["goals"][num(&b["goal"]) as usize];
        let (crystals, wood) = (num(&b["store"]["you"][0]), num(&b["store"]["you"][1]));
        let has = |kind: &str| things(b, "you", kind).count();
        let home = (num(&b["home"][0]), num(&b["home"][1]));
        if !builds.is_empty() {
            // Somebody with nothing to do
            if num(&you["idle"]) > 0.0 {
                press_spot(game, "idle");
                let want = if wood < crystals { 't' } else { 'c' };
                let mut best = (99.0, 0.0, 0.0);
                for (r, row) in b["land"].as_array().unwrap().iter().enumerate() {
                    for (c, ch) in row.as_str().unwrap().chars().enumerate() {
                        let d = (r as f64 + 0.5 - home.1).hypot(c as f64 + 0.5 - home.0);
                        if ch == want && d < best.0 {
                            best = (d, c as f64 + 0.5, r as f64 + 0.5);
                        }
                    }
                }
                tap(game, best.1, best.2);
            }
            let (yards, burrows) = (has("yard"), has("burrow"));
            let tight = num(&you["room"]) - num(&you["goos"]) < 2.0 && num(&you["room"]) < 28.0 && things(b, "you", "burrow").all(|t| num(&t["done"]) >= 1.0);
            let next = if burrows == 0 && has("yard") == 0 {
                "burrow"
            } else if yards == 0 {
                "yard"
            } else if goal["kind"] == "have" && has(goal["what"].as_str().unwrap()) < num(&goal["n"]) as usize {
                goal["what"].as_str().unwrap()
            } else if self.careful && tight {
                "burrow"
            } else if self.careful && builds.contains(&"tower") && has("tower") < 2 {
                "tower"
            } else if self.careful && builds.contains(&"shop") && has("shop") == 0 {
                "shop"
            } else {
                ""
            };
            let price = match next { "burrow" => (20.0, 60.0), "yard" => (70.0, 80.0), "tower" => (50.0, 70.0), "shop" => (100.0, 110.0), _ => (0.0, 0.0) };
            let saving = !next.is_empty() && (crystals < price.0 || wood < price.1);
            if !next.is_empty() && !saving {
                press_spot(game, "idle");
                if try_spot(game, &format!("o{next}")) {
                    // Around the hearth, one place after another
                    let k = has("") as f64 * 1.3 + num(&b["time"]);
                    let far = 4.5 + (k % 3.0);
                    tap(game, home.0 + k.sin() * far, home.1 + k.cos() * far);
                    try_spot(game, "none");
                }
                return;
            }
            let trains = |game: &mut Player, kind: &str, what: &str, most: usize| {
                for t in things(b, "you", kind) {
                    if num(&t["done"]) >= 1.0 && t["queue"].as_array().unwrap().len() < most {
                        tap(game, num(&t["x"]), num(&t["z"]));
                        try_spot(game, &format!("o{what}"));
                    }
                }
            };
            let crew = if self.careful { 8.0 } else { 3.0 };
            if num(&you["workers"]) < crew {
                trains(game, "hearth", "worker", 1);
            }
            if !saving || crystals > 140.0 {
                trains(game, "yard", if num(&you["fighters"]) as i64 % 3 == 2 { "slinger" } else { "guard" }, 2);
                trains(game, "shop", "big", 1);
            }
        }
        self.rest -= seconds;
        if self.rest > 0.0 || num(&you["fighters"]) < 1.0 {
            return;
        }
        let fighters: Vec<&Value> = things(b, "you", "").filter(|t| t["site"] == false && t["kind"] != "worker").collect();
        let (mx, mz) = (fighters.iter().map(|t| num(&t["x"])).sum::<f64>() / fighters.len() as f64, fighters.iter().map(|t| num(&t["z"])).sum::<f64>() / fighters.len() as f64);
        let d = |t: &Value| (num(&t["x"]) - mx).hypot(num(&t["z"]) - mz);
        // Foes at home come first
        let near = things(b, "foe", "").filter(|t| (num(&t["x"]) - home.0).hypot(num(&t["z"]) - home.1) < 11.0).min_by(|a, c| d(a).total_cmp(&d(c)));
        let enough = if !self.careful { 1.0 } else if builds.is_empty() { 1.0 } else if goal["kind"] == "fighters" || goal["kind"] == "have" || goal["kind"] == "until" { 99.0 } else if num(&state["mission"]) < 2.0 { 5.0 } else { 14.0 };
        let hurt = fighters.iter().map(|t| num(&t["hp"]) / num(&t["most"])).sum::<f64>() / (fighters.len() as f64);
        let resting = self.careful && builds.is_empty() && hurt < 0.85 && !fighters.iter().any(|t| !t["foe"].is_null());
        let to = if let Some(t) = near.filter(|_| !builds.is_empty()) {
            Some((num(&t["x"]), num(&t["z"])))
        } else if resting {
            None
        } else if goal["kind"] == "free" {
            things(b, "none", "cage").min_by(|a, c| d(a).total_cmp(&d(c))).map(|t| (num(&t["x"]), num(&t["z"]) + 1.0))
        } else if goal["kind"] == "reach" {
            Some((num(&goal["at"][1]) + 0.5, num(&goal["at"][0]) + 0.5))
        } else if num(&you["fighters"]) >= enough {
            let what = if goal["kind"] == "pop" && goal["what"] != "all" { goal["what"].as_str().unwrap() } else { "" };
            things(b, "foe", what).min_by(|a, c| d(a).total_cmp(&d(c))).map(|t| (num(&t["x"]), num(&t["z"])))
        } else {
            None
        };
        if let Some((x, z)) = to {
            if self.careful || !builds.is_empty() || goal["kind"] == "reach" {
                press_spot(game, "fighters");
            } else {
                // One at a time
                try_spot(game, "none");
                tap(game, num(&fighters[0]["x"]), num(&fighters[0]["z"]));
            }
            tap(game, x, z);
            self.rest = 6.0;
        }
    }
}

fn play(mission: usize, seed: u64, careful: bool, minutes: f64) -> Outcome {
    let mut game = open("goo-lords", 0, seed).unwrap();
    begin(&mut game, mission);
    let content: Value = serde_json::from_str::<Value>(&read("goo-lords", "game.json")).unwrap()["content"].clone();
    let mut leader = Leader { careful, rest: 0.0 };
    let mut done = Outcome { phase: String::new(), seconds: 0.0, setbacks: 0 };
    let loud = std::env::var("LOUD").is_ok();
    while done.seconds < minutes * 60.0 {
        for _ in 0..15 {
            game.frame(1.0 / 15.0).unwrap(); common::moment(&game);
        }
        done.seconds += 1.0;
        let state = game.state();
        done.phase = state["phase"].as_str().unwrap().to_string();
        if !state["talk"].as_array().unwrap().is_empty() {
            press_spot(&mut game, "skip");
            continue;
        }
        match done.phase.as_str() {
            "won" => break,
            "lost" => {
                if num(&state["wait"]) <= 0.0 {
                    done.setbacks += 1;
                    press_spot(&mut game, "back");
                    leader.rest = 0.0;
                }
            }
            "play" => leader.turn(&mut game, &content, 1.0),
            _ => {}
        }
        if loud && done.seconds % 30.0 == 0.0 {
            println!("  {:>4} goal {} store {} you {} foe {}", done.seconds, state["b"]["goal"], state["b"]["store"], state["b"]["tally"]["you"], state["b"]["tally"]["foe"]["has"]);
        }
    }
    done
}

#[test]
#[ignore = "It only prints how missions go"]
fn how_missions_go() {
    let only: usize = std::env::var("MISSION").ok().and_then(|m| m.parse().ok()).unwrap_or(0);
    std::thread::scope(|s| {
        for mission in (1..=9).filter(|m| only == 0 || *m == only) {
            for careful in [true, false].into_iter().filter(|c| *c || std::env::var("SEED").is_err()) {
                s.spawn(move || {
                    let o = play(mission, std::env::var("SEED").ok().and_then(|m| m.parse().ok()).unwrap_or(1), careful, std::env::var("MINUTES").ok().and_then(|m| m.parse().ok()).unwrap_or(20.0));
                    println!("mission {mission} careful {careful}: {} after {} s, {} setbacks", o.phase, o.seconds, o.setbacks);
                });
            }
        }
    });
}

#[test]
fn helpers_keep_gathering_by_themselves() {
    for mission in [1, 2, 4, 5, 6] {
        let mut game = open("goo-lords", 0, 1).unwrap();
        begin(&mut game, mission);
        let before = game.state()["b"]["store"]["you"].clone();
        for _ in 0..40 * 15 {
            game.frame(1.0 / 15.0).unwrap(); common::moment(&game);
            if std::env::var("LOUD").is_ok() {
                let s = game.state();
                for t in things(&s["b"], "you", "worker").filter(|t| t["job"] == "") { println!("{mission} {} {t}", s["b"]["time"]); }
                if things(&s["b"], "you", "worker").any(|t| t["job"] == "") { break; }
            }
        }
        let state = game.state();
        assert_eq!(state["b"]["tally"]["you"]["idle"], 0, "mission {mission}");
        assert!(num(&state["b"]["store"]["you"][0]) >= num(&before[0]) + 50.0, "mission {mission}: {}", state["b"]["store"]);
    }
}

#[test]
fn every_mission_can_be_won_by_building_up_first_and_careless_play_does_worse() {
    std::thread::scope(|s| {
        for mission in 1..=9 {
            s.spawn(move || {
                let good = play(mission, 1, true, 20.0);
                // (The last of each story may take a second try)
                assert!(good.phase == "won" && good.setbacks <= usize::from(mission == 6 || mission == 9), "mission {mission}: {} after {} s and {} setbacks", good.phase, good.seconds, good.setbacks);
                if [3, 4].contains(&mission) {
                    // (It's won in the end too, since each setback brings more help)
                    let bad = play(mission, 1, false, 60.0);
                    assert_eq!(bad.phase, "won", "mission {mission}, careless, after {} setbacks", bad.setbacks);
                    assert!(bad.setbacks > 0 && bad.seconds > good.seconds, "mission {mission}: {} s and {} setbacks when careless, {} s when careful", bad.seconds, bad.setbacks, good.seconds);
                }
            });
        }
    });
}

fn started(mission: usize) -> Player {
    let mut game = open("goo-lords", 0, 1).unwrap();
    begin(&mut game, mission);
    game
}

fn run(game: &mut Player, seconds: f64) {
    for _ in 0..(seconds * 30.0).round() as usize {
        game.frame(1.0 / 30.0).unwrap(); common::moment(&game);
    }
}

#[test]
fn friends_come_when_a_goal_takes_very_long() {
    let mut game = started(8);
    let before = num(&game.state()["b"]["tally"]["you"]["fighters"]);
    run(&mut game, 3.0);
    assert_eq!(num(&game.state()["b"]["tally"]["you"]["fighters"]), before);
    let mut b = game.state()["b"].clone();
    b["goal_at"] = json!(-300.0);
    game.act(&json!(["set", { "b": b }])).unwrap();
    run(&mut game, 5.0);
    let b = game.state()["b"].clone();
    assert_eq!(num(&b["tally"]["you"]["fighters"]), before + 3.0, "they come once, and not again at once");
    assert!(num(&b["ease"]) < 1.0);
}

fn thing(game: &Player, id: &Value) -> Value {
    game.state()["b"]["all"].as_array().unwrap().iter().find(|t| t["id"] == *id).cloned().unwrap_or(Value::Null)
}

fn chosen(game: &Player) -> usize {
    game.state()["sel"].as_array().unwrap().len()
}

/// Where a place on the land is on the canvas.
fn seen_at(game: &Player, x: f64, z: f64) -> (f32, f32) {
    let s = game.state();
    ((0.5 + (x - num(&s["cx"])) / 10.4) as f32, (0.72 + (z - num(&s["cz"])) * 0.841 / 10.4) as f32)
}

#[test]
fn a_finger_chooses_sends_drags_and_draws_a_loop() {
    let mut game = started(3);
    let guard = things(&game.state()["b"], "you", "guard").next().unwrap().clone();
    let (x, z) = (num(&guard["x"]), num(&guard["z"]));
    tap(&mut game, x, z);
    assert_eq!(game.state()["sel"], json!([guard["id"]]));
    let (px, py) = seen_at(&game, x, z);
    press(&mut game, px, py);
    assert_eq!(chosen(&game), 5, "a second tap chooses all like it");
    // Held still, then drawn around everyone
    press_spot(&mut game, "none");
    game.act(&json!(["set", { "cx": 7.0, "cz": 35.0 }])).unwrap();
    game.pointer(PointerPhase::Down, 0.08, 0.35).unwrap();
    game.pointer(PointerPhase::Long, 0.08, 0.35).unwrap();
    for (x, y) in [(0.5, 0.33), (0.95, 0.45), (0.95, 1.0), (0.5, 1.1), (0.05, 1.0), (0.05, 0.4)] {
        game.pointer(PointerPhase::Move, x, y).unwrap();
    }
    game.pointer(PointerPhase::Up, 0.08, 0.35).unwrap();
    assert_eq!(chosen(&game), 10, "the loop chooses everyone inside");
    // Sent a little way
    tap(&mut game, 14.0, 35.0);
    run(&mut game, 8.0);
    let state = game.state();
    assert!(things(&state["b"], "you", "").all(|t| (num(&t["x"]) - 14.0).hypot(num(&t["z"]) - 35.0) < 4.0), "they all go there");
    // A drag moves the view and gives no orders
    game.pointer(PointerPhase::Down, 0.5, 0.7).unwrap();
    game.pointer(PointerPhase::Move, 0.3, 0.7).unwrap();
    game.pointer(PointerPhase::Up, 0.3, 0.7).unwrap();
    let after = game.state();
    assert!(num(&after["cx"]) > num(&state["cx"]) + 1.0);
    assert!(things(&after["b"], "you", "").all(|t| t["to"].is_null()));
}

#[test]
fn orders_can_be_given_while_paused() {
    let mut game = started(3);
    press_spot(&mut game, "still");
    press_spot(&mut game, "fighters");
    let before = game.state()["b"]["time"].clone();
    tap(&mut game, 14.0, 35.0);
    run(&mut game, 2.0);
    let state = game.state();
    assert_eq!(state["b"]["time"], before);
    assert!(things(&state["b"], "you", "").all(|t| t["job"] == "go"));
    press_spot(&mut game, "still");
    run(&mut game, 1.0);
    assert!(num(&game.state()["b"]["time"]) > num(&before) + 0.9);
}

#[test]
fn a_group_is_kept_and_chosen_again() {
    let mut game = started(3);
    press_spot(&mut game, "fighters");
    press_spot(&mut game, "g2");
    press_spot(&mut game, "none");
    assert_eq!(chosen(&game), 0);
    press_spot(&mut game, "g2");
    assert_eq!(chosen(&game), 10);
}

#[test]
fn a_burrow_is_built_with_the_keys_alone_and_makes_room() {
    let mut game = started(1);
    let room = game.state()["b"]["tally"]["you"]["room"].clone();
    game.key("h").unwrap();
    game.key("z").unwrap();
    assert_eq!(game.state()["placing"], "burrow");
    // The ring goes to open ground, and Enter builds there
    game.key("ArrowDown").unwrap();
    run(&mut game, 0.2);
    game.key_up("ArrowDown");
    game.key("Enter").unwrap();
    assert_eq!(things(&game.state()["b"], "you", "burrow").count(), 1);
    run(&mut game, 45.0);
    let state = game.state();
    assert_eq!(num(&state["b"]["tally"]["you"]["room"]), num(&room) + 5.0);
    assert_eq!(state["b"]["goal"], 1);
}

#[test]
fn a_setback_goes_back_to_the_checkpoint_with_help() {
    for mission in [2, 8, 9] {
        let mut game = started(mission);
        run(&mut game, 5.0);
        let point = game.state()["point"].clone();
        // Everything of yours is gone
        let mut b = game.state()["b"].clone();
        for t in b["all"].as_array_mut().unwrap() {
            if t["side"] == "you" {
                t["hp"] = json!(0);
            }
        }
        game.act(&json!(["set", { "b": b }])).unwrap();
        run(&mut game, 4.0);
        assert_eq!(game.state()["phase"], "lost");
        press_spot(&mut game, "back");
        let state = game.state();
        assert_eq!((&state["phase"], &state["mission"]), (&json!("play"), &json!(mission)));
        assert!(num(&state["b"]["tally"]["you"]["fighters"]) > num(&point["tally"]["you"]["fighters"]));
        assert!(num(&state["b"]["store"]["you"][0]) > num(&point["store"]["you"][0]));
        assert!(num(&state["b"]["ease"]) < 1.0);
    }
}

/// A checkpoint is kept small, and everybody comes back from it exactly as they were.
#[test]
fn everybody_comes_back_from_a_checkpoint_as_they_were() {
    let mut game = started(6);
    // (The first checkpoint after the start, where goos have jobs, loads, and wounds)
    let first = num(&game.state()["b"]["kept_at"]);
    let mut frames = 0;
    while num(&game.state()["b"]["kept_at"]) == first {
        game.frame(1.0 / 30.0).unwrap();
        frames += 1;
        assert!(frames < 6000, "no checkpoint was kept");
    }
    let mut b = game.state()["b"].clone();
    let were = b["all"].as_array().unwrap().clone();
    let size = |all: &Value| all.to_string().len();
    assert!(size(&game.state()["point"]["all"]) * 3 < size(&b["all"]) * 2);
    for t in b["all"].as_array_mut().unwrap() { if t["side"] == "you" { t["hp"] = json!(0); } }
    game.act(&json!(["set", { "b": b }])).unwrap();
    run(&mut game, 4.0);
    press_spot(&mut game, "back");
    let now = game.state()["b"]["all"].as_array().unwrap().clone();
    for was in &were {
        let mut back = now.iter().find(|t| t["id"] == was["id"]).unwrap().clone();
        // (Whether you can see somebody is found out again at once)
        back["known"] = was["known"].clone();
        assert_eq!(&back, was);
    }
}

#[test]
fn a_battle_saves_and_goes_on_as_it_was() {
    let mut game = started(6);
    run(&mut game, 60.0);
    let saved = game.save();
    assert!(saved.len() < 250_000, "{} bytes", saved.len());
    let mut again = open("goo-lords", 0, 1).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), game.state());
    run(&mut again, 30.0);
    let (was, now) = (game.state(), again.state());
    assert!(num(&now["b"]["time"]) > num(&was["b"]["time"]) + 29.0);
    let guard = things(&was["b"], "you", "guard").next().unwrap()["id"].clone();
    assert!(!thing(&again, &guard).is_null());
}

#[test]
fn a_hidden_chest_and_no_help_are_worth_a_star_each() {
    let mut game = started(1);
    let mut b = game.state()["b"].clone();
    b["found"] = json!(true);
    b["goal"] = json!(3);
    b["all"].as_array_mut().unwrap().retain(|t| t["side"] == "you");
    game.act(&json!(["set", { "b": b }])).unwrap();
    run(&mut game, 5.0);
    if game.spots().iter().any(|s| s.id == "skip") {
        press_spot(&mut game, "skip");
        run(&mut game, 1.0);
    }
    let state = game.state();
    assert_eq!((&state["phase"], &state["stars"][0]), (&json!("won"), &json!(3)));
    press_spot(&mut game, "on");
    assert_eq!(game.state()["mission"], 2);
}

#[test]
fn a_building_whose_builder_leaves_is_finished_by_somebody_else() {
    let mut game = started(1);
    press_spot(&mut game, "idle");
    press_spot(&mut game, "oburrow");
    tap(&mut game, 14.0, 30.0);
    let builder = game.state()["sel"][0].clone();
    run(&mut game, 3.0);
    // Sent far away, and busy with that
    tap(&mut game, 20.0, 22.0);
    assert_eq!(thing(&game, &builder)["job"], "go");
    run(&mut game, 40.0);
    assert_eq!(things(&game.state()["b"], "you", "burrow").next().unwrap()["done"], 1.0);
}

#[test]
fn a_controller_chooses_with_the_ring_and_a_right_click_sends() {
    let mut game = started(3);
    game.act(&json!(["set", { "cur": [7.0, 35.5], "cx": 7.0, "cz": 35.0 }])).unwrap();
    // Held longer, the ring grows to take in everyone near
    game.key("l").unwrap();
    run(&mut game, 1.2);
    game.key_up("l");
    run(&mut game, 0.1);
    assert_eq!(chosen(&game), 10);
    // (The page sends a right click as a long press with nothing held)
    let (x, y) = seen_at(&game, 11.0, 35.0);
    game.pointer(PointerPhase::Long, x, y).unwrap();
    let state = game.state();
    assert_eq!(state["sel"].as_array().unwrap().len(), 10, "nobody else is chosen");
    assert!(things(&state["b"], "you", "").all(|t| t["job"] == "go"));
    // A group's key held down keeps those chosen now, in place of whoever it had
    game.act(&json!(["set", { "groups": [[1], [], []] }])).unwrap();
    game.key("1").unwrap();
    game.act(&json!(["set", { "sel": state["sel"] }])).unwrap();
    run(&mut game, 0.8);
    game.key_up("1");
    assert_eq!(game.state()["groups"][0].as_array().unwrap().len(), 10);
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-lords", || {
        assert_eq!(play(1, 1, true, 30.0).phase, "won");
    });
}

/// Somebody new is told what to do about each goal of the first mission, until they've chosen somebody to do it.
#[test]
fn the_first_mission_says_what_to_do_next() {
    let said = |game: &mut Player, words: &str| {
        game.items(false).unwrap().iter().any(|item| matches!(item, fabric_engine_web::Item::Text(t) if t.text.contains(words)))
    };
    let mut game = started(1);
    assert!(said(&mut game, "Tap a helper"));
    press_spot(&mut game, "idle");
    assert!(!said(&mut game, "Tap a helper"), "still said with a helper chosen");
    press_spot(&mut game, "none");
    // The goals after that, with a yard that's done and room for more, then none, and then with enough fighters
    let mut b = game.state()["b"].clone();
    let mut yard = things(&b, "you", "hearth").next().unwrap().clone();
    (yard["kind"], yard["id"], yard["done"], yard["queue"]) = (json!("yard"), json!(900), json!(1.0), json!([]));
    b["all"].as_array_mut().unwrap().push(yard);
    b["goal"] = json!(2);
    game.act(&json!(["set", { "b": b }])).unwrap();
    assert!(said(&mut game, "Tap your yard"));
    b["tally"]["you"]["room"] = b["tally"]["you"]["goos"].clone();
    game.act(&json!(["set", { "b": b }])).unwrap();
    assert!(said(&mut game, "no room for more"));
    b["goal"] = json!(3);
    game.act(&json!(["set", { "b": b }])).unwrap();
    assert!(said(&mut game, "button with the shield"));
}

/// Somebody who had finished when there were six missions finds the seventh open.
#[test]
fn a_finished_story_goes_on_to_new_missions() {
    let mut game = started(6);
    game.act(&json!(["set", { "stars": [3, 2, 3, 1, 3, 2], "reached": 6, "phase": "map", "talk": [] }])).unwrap();
    assert!(!game.spots().iter().any(|s| s.id == "stop8"));
    press_spot(&mut game, "stop7");
    assert_eq!((&game.state()["mission"], &game.state()["phase"]), (&json!(7), &json!("play")));
    assert_eq!(game.state()["stars"], json!([3, 2, 3, 1, 3, 2]));
}

/// Somebody who only waits is attacked in every mission, never in the first two minutes of one with a Hearth to build up unless
/// that's what it's about, and the first who come are few. In the first mission, the guard who's there stops them.
#[test]
fn whoever_only_waits_is_attacked_in_every_mission() {
    std::thread::scope(|s| {
        for mission in 1..=9 {
            s.spawn(move || {
                let mut game = started(mission);
                let mine = |game: &Player| game.state()["b"]["all"].as_array().unwrap().iter().filter(|t| t["side"] == "you").count();
                let (mut struck, mut seconds) = (false, 0);
                while !struck && seconds < 400 {
                    run(&mut game, 1.0);
                    seconds += 1;
                    if game.state()["talk"] != json!([]) { press_spot(&mut game, "skip"); }
                    // (Strays beside a cage may start sooner, and that's not a raid)
                    struck = num(&game.state()["b"]["struck_at"]) > 30.0;
                }
                assert!(struck, "mission {mission}: nobody ever comes");
                assert!(seconds > if mission == 4 || mission == 7 { 50 } else { 120 }, "mission {mission}: they come after {seconds} s");
                if mission == 1 {
                    run(&mut game, 60.0);
                    assert!(game.state()["phase"] == "play" && mine(&game) >= 4, "the first raid is too hard: {} left", mine(&game));
                }
            });
        }
    });
}
