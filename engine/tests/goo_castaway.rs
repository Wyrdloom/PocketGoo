//! The quick tests run by themselves. The long ones play whole islands, and take a few minutes together:
//! `cargo test --release --test goo_castaway -- --ignored`. `MANY=40` tries that many made islands.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

const ID: &str = "goo-castaway";

fn num(v: &Value) -> f64 {
    v.as_f64().unwrap_or(0.0)
}

fn has(game: &Player, id: &str) -> bool {
    game.spots().iter().any(|s| s.id == id)
}

thread_local!(static TIMES: std::cell::RefCell<Option<Vec<(f32, String)>>> = const { std::cell::RefCell::new(None) });

/// Lets some time go by, skipping whatever anybody says.
fn pass(game: &mut Player, seconds: f32) {
    let mut left = seconds;
    // (What's drawn has to work as well, wherever the player is)
    game.items(false).unwrap();
    while left > 0.0 {
        let from = std::time::Instant::now();
        game.frame(0.05).unwrap();
        TIMES.with_borrow_mut(|t| if let Some(t) = t { t.push((from.elapsed().as_secs_f32() * 1000.0, game.state()["next"]["says"].to_string())) });
        left -= 0.05;
        if has(game, "skip") {
            press_spot(game, "skip");
        }
    }
}

/// Plays as somebody who does what the words at the top say, and nothing else. Answers how long it took on the game's clock.
struct Bot {
    game: Player,
    /// Never rests until it's told to, and lets other things wait.
    careless: bool,
    seconds: f32,
    says: String,
    since: f32,
    log: Vec<String>,
    tries: usize,
}

impl Bot {
    fn new(seed: u64) -> Self {
        let mut game = open(ID, 0, seed).unwrap();
        pass(&mut game, 0.1);
        Self { game, careless: false, seconds: 0.0, says: String::new(), since: 0.0, log: Vec::new(), tries: 0 }
    }

    fn set(&mut self, state: Value) {
        self.game.act(&json!(["set", state])).unwrap();
    }

    fn hold(&mut self, key: &str, seconds: f32) {
        self.game.key(key).unwrap();
        self.pass(seconds);
        self.game.key_up(key);
    }

    fn pass(&mut self, seconds: f32) {
        pass(&mut self.game, seconds);
        self.seconds += seconds;
    }

    /// Two times in three, something else comes first for a careless player, who does stand still for five seconds at a
    /// time when that's what's asked.
    fn wander(&mut self, still: bool) -> bool {
        self.tries += 1;
        if still { self.tries % 25 == 0 } else { self.tries % 3 > 0 }
    }

    /// One thing to do, and then whatever comes of it.
    fn go(&mut self) {
        if has(&self.game, "skip") {
            return self.pass(0.05);
        }
        let state = self.game.state();
        let says = state["next"]["says"].as_str().unwrap_or("nothing").to_string();
        if says != self.says {
            self.log.push(format!("{:5.0} {says} at {:.0},{:.0} {}", self.seconds, num(&state["x"]), num(&state["z"]), state["place"]));
            self.says = says;
            self.since = self.seconds;
        }
        assert!(self.seconds - self.since < 300.0, "stuck: {:#?} {}", self.log, ["mode", "note", "x", "z", "y", "near", "lead", "path", "bag", "tools", "power", "sea", "next", "pages", "shards", "friends"].map(|k| format!("{k}={} ", state[k])).concat());
        match state["mode"].as_str().unwrap() {
            "walk" => {
                if state["lead"] == false && state["squeeze"].is_null() && state["drift"].is_null() {
                    if self.careless && self.wander(state["next"]["job"] == "still") {
                        // Off somewhere else first, and all it carries gets lost now and then
                        self.hold(["ArrowRight", "ArrowDown", "ArrowLeft", "ArrowUp"][self.tries * 7 % 11 % 4], 1.0 + (self.tries % 5) as f32);
                        if self.tries % 12 == 0 {
                            self.set(json!({ "bag": {}, "pieces": [] }));
                        }
                        if has(&self.game, "skip") || !has(&self.game, "goal") {
                            return;
                        }
                    }
                    press_spot(&mut self.game, "goal");
                }
                self.pass(0.2);
            }
            "put" => {
                press_spot(&mut self.game, "do");
                if self.game.state()["mode"] == "put" {
                    let key = ["ArrowRight", "ArrowDown", "ArrowLeft", "ArrowUp"][self.tries % 4];
                    self.tries += 1;
                    self.hold(key, 0.3 + (self.tries % 7) as f32 * 0.2);
                }
            }
            "stone" => {
                if has(&self.game, "make") {
                    press_spot(&mut self.game, "make");
                } else if has(&self.game, "nice") {
                    self.pass(0.6);
                    press_spot(&mut self.game, "nice");
                } else {
                    press_spot(&mut self.game, "close");
                }
                self.pass(0.2);
            }
            "ride" => {
                let to = format!("shore {}", state["next"]["to"]);
                press_spot(&mut self.game, &to);
            }
            "reply" => press_spot(&mut self.game, "say 0"),
            "ending" => press_spot(&mut self.game, "end stay"),
            "ended" => press_spot(&mut self.game, "on"),
            "sail" => {
                let on = self.game.spots().iter().filter(|s| s.id.starts_with("sail ")).map(|s| s.id.clone()).max().unwrap_or("close".into());
                press_spot(&mut self.game, &on);
            }
            _ => self.pass(0.2),
        }
    }

    fn until(&mut self, done: impl Fn(&Value) -> bool) {
        while !done(&self.game.state()) {
            self.go();
        }
    }
}

#[test]
fn the_words_lead_from_the_beach_into_the_hut() {
    let mut bot = Bot::new(7);
    bot.until(|s| s["made"] == 1);
    assert!(bot.seconds < 60.0, "nothing made in the first minute");
    bot.until(|s| s["pages"].as_array().unwrap().contains(&json!(2)));
}

#[test]
fn wings_bring_you_down_slowly_from_the_top() {
    let mut bot = settled();
    let mut falls = [0.0; 2];
    for (n, tools) in [json!(["digger"]), json!(["digger", "wings"])].into_iter().enumerate() {
        bot.set(json!({ "x": 60.0, "z": 45.0, "y": 14.0, "tools": tools, "path": [], "lead": false }));
        bot.pass(1.0);
        falls[n] = num(&bot.game.state()["y"]);
        bot.pass(15.0);
        assert!(num(&bot.game.state()["y"]) < 6.0, "it comes down in the end");
    }
    assert!(falls[1] > falls[0] + 1.0, "{falls:?}");
}

#[test]
#[ignore = "Long: the whole story"]
fn the_first_island_can_be_finished_by_following_the_words() {
    let mut bot = Bot::new(7);
    bot.until(|s| s["made"] == 1);
    assert!(bot.seconds < 60.0, "nothing made in the first minute");
    bot.until(|s| s["ended"] == "stay");
    let state = bot.game.state();
    assert_eq!(state["shards"].as_array().unwrap().len(), 10);
    println!("finished in {:.0} s of walking, day {}", bot.seconds, state["days"]);
    // And on to the next one, which nobody has mapped
    bot.until(|s| s["isle"] == 1);
}

/// Somebody with a camp, all their friends, and most of the tools, far enough along for every little story.
fn settled() -> Bot {
    let mut bot = Bot::new(7);
    bot.set(json!({ "made": 1, "ate": true, "x": 62.0, "z": 94.0, "camp": [{ "m": { "id": "campfire", "key": "stone+wood", "from": ["stone", "wood"] }, "x": 62.0, "z": 92.0, "y": 0.5, "turn": 0, "ripe": 0 }],
        "friends": ["crab", "frog", "moth", "goat", "turtle"], "tools": ["digger", "torch", "flute"], "pages": [0], "told": ["start", "camp", "elder", "cave", "night", "rain", "snow"], "fresh": true }));
    bot
}

/// Picks a little story from the bag, as a player does.
fn pick_story(bot: &mut Bot, starts: &str) {
    bot.set(json!({ "mode": "bag", "page": 3 }));
    let story = bot.game.spots().iter().find(|s| s.id.starts_with("story ") && s.label.starts_with(starts)).map(|s| s.id.clone());
    let story = story.unwrap_or_else(|| panic!("{starts} isn't one of the stories"));
    press_spot(&mut bot.game, &story);
    press_spot(&mut bot.game, "close");
}

fn done(state: &Value, id: &str) -> bool {
    state["done"].as_array().unwrap().contains(&json!(id))
}

#[test]
fn every_friends_wish_can_come_true() {
    for id in ["crab", "frog", "moth", "goat", "turtle"] {
        let mut bot = settled();
        bot.set(json!({ "friends": [id] }));
        bot.set(json!({ "side": format!("wish {id}"), "fresh": true }));
        bot.until(|s| done(s, &format!("wish {id}")));
        println!("{id}: {:.0} s", bot.seconds);
        assert_eq!(bot.game.state()["side"], "", "it goes back to the big story");
    }
}

#[test]
#[ignore = "Long: a treasure hunt all over the island"]
fn the_treasure_hunt_ends_with_a_hat() {
    let mut bot = settled();
    // It begins with a page somebody lost on the west side
    bot.set(json!({ "x": 33.0, "z": 85.0 }));
    bot.pass(0.2);
    press_spot(&mut bot.game, "do");
    bot.pass(0.2);
    pick_story(&mut bot, "Crumb's treasure hunt");
    bot.until(|s| done(s, "hunt5"));
    println!("hunt: {:.0} s", bot.seconds);
    assert!(bot.seconds < 300.0, "something held it up: {:#?}", bot.log);
    assert_eq!(bot.game.state()["hat"], "hat");
}

#[test]
#[ignore = "Long: five sleepers all over the island"]
fn all_the_stone_sleepers_wake() {
    let mut bot = settled();
    pick_story(&mut bot, "Wake the stone sleepers");
    bot.until(|s| done(s, "elders"));
    println!("elders: {:.0} s", bot.seconds);
    assert!(bot.seconds < 300.0, "something held it up: {:#?}", bot.log);
    assert!(bot.game.state()["tools"].as_array().unwrap().contains(&json!("crown")));
}

#[test]
fn a_letter_a_day_brings_a_new_friend() {
    let mut bot = settled();
    for n in 0..6 {
        bot.set(json!({ "days": 10 + n }));
        pick_story(&mut bot, if n == 0 { "A bottle" } else { "A new letter" });
        bot.until(|s| s["moss"] == n + 1 && s["mode"] == "walk");
        bot.set(json!({ "mode": "bag", "page": 3 }));
        assert!(!bot.game.spots().iter().any(|s| s.label.starts_with("A new letter")), "the next letter waits for the next day");
        press_spot(&mut bot.game, "close");
    }
    assert!(bot.game.state()["friends"].as_array().unwrap().contains(&json!("moss")));
}

#[test]
fn a_flight_ends_gently_wherever_it_is() {
    for (x, z) in [(60.0, 19.0), (26.0, 40.0), (4.0, 60.0), (110.0, 90.0)] {
        let mut bot = settled();
        bot.set(json!({ "ended": "stay", "power": "fly", "left": 30.0, "day": 0.82, "x": x, "z": z }));
        bot.pass(2.0);
        press_spot(&mut bot.game, "do");
        bot.pass(6.0);
        let state = bot.game.state();
        assert_eq!(state["power"], "");
        assert_eq!(state["mode"], "walk");
        bot.set(json!({ "ended": "", "left": 0.0, "rest": 1.0, "day": 0.2, "fresh": true }));
        // And there's a way on from there
        bot.until(|s| s["pages"].as_array().unwrap().len() > 1 || s["made"].as_i64() > Some(1));
    }
}

#[test]
fn a_game_saved_before_the_little_stories_gets_them() {
    let mut bot = Bot::new(7);
    bot.until(|s| s["camp"].as_array().unwrap().len() == 1);
    let mut saved: Value = serde_json::from_str(&bot.game.save()).unwrap();
    for part in ["state", "start"] {
        let Some(state) = saved[part].as_object_mut() else { continue };
        for new in ["side", "chats", "moss", "moss_day", "answers", "hat", "blooms", "bloomed", "wet", "wet_till", "dance", "glide"] {
            state.remove(new);
        }
        let things = state["things"].as_array_mut().unwrap();
        let old = things.iter().position(|t| t["k"] == "elder").unwrap();
        things.truncate(old);
        state["close"] = json!([]);
    }
    let all = bot.game.state()["things"].as_array().unwrap().len();
    let mut again = open(ID, 0, 7).unwrap();
    assert!(again.restore(&saved.to_string()).unwrap());
    bot.game = again;
    bot.pass(0.2);
    assert_eq!(bot.game.state()["things"].as_array().unwrap().len(), all);
    bot.until(|s| s["pages"].as_array().unwrap().len() == 2);
}

#[test]
#[ignore = "Long: the whole story, slowly"]
fn careless_play_is_slower_but_gets_there() {
    let mut bot = Bot::new(3);
    bot.careless = true;
    bot.until(|s| s["ended"] == "stay");
    println!("careless: {:.0} s, day {}", bot.seconds, bot.game.state()["days"]);
}

/// From here, the words at the top still lead to the first letter on the beach.
fn way_back(state: Value, name: &str) {
    let mut bot = Bot::new(7);
    bot.set(json!({ "made": 1, "ate": true, "camp": [{ "m": { "id": "campfire", "from": ["wood", "stone"] }, "x": 62.0, "z": 92.0, "y": 0.5, "turn": 0, "ripe": 0 }], "told": ["start", "cave", "camp"], "fresh": true }));
    bot.set(state);
    bot.log.push(name.to_string());
    bot.until(|s| s["pages"].as_array().unwrap().contains(&json!(0)));
}

fn way_back_at(x: f64, z: f64, tide: f64) {
    way_back(json!({ "x": x, "z": z, "time": tide, "dry": [x, z] }), &format!("{x}, {z}, tide {tide}"));
}

#[test]
fn there_is_a_way_back_from_the_top_and_over_the_sea() {
    way_back_at(60.0, 19.0, 0.0);
    way_back_at(105.0, 101.0, 70.0);
}

#[test]
#[ignore = "Long: many places at two tides"]
fn there_is_a_way_back_from_everywhere_at_every_tide() {
    // The top, the crater, the hollow, both small islands, the lighthouse, the swamp, the shelf, and the far shores
    let places = [(60.0, 19.0), (26.0, 40.0), (49.5, 51.4), (16.0, 104.0), (105.0, 101.0), (106.0, 24.0), (88.0, 67.0), (76.0, 30.0), (18.0, 50.0), (43.5, 50.0), (60.0, 45.0), (20.0, 62.0), (98.0, 60.0), (14.0, 40.0)];
    for (x, z) in places {
        for tide in [0.0, 70.0] {
            way_back_at(x, z, tide);
        }
    }
    // And out of both ends of the cave
    for (x, z) in [(12.0, 28.0), (37.0, 11.0), (40.0, 28.0), (24.0, 18.0)] {
        way_back(json!({ "place": "cave", "x": x, "z": z }), &format!("cave {x}, {z}"));
    }
}

/// Sails to a made island and follows the words till its lamp is lit. Answers what kind of island it was.
fn finish_made(n: u64) -> String {
    let mut bot = Bot::new(7);
    bot.set(json!({ "home_lit": true, "made": 1, "ate": true, "best": n - 1, "mode": "sail" }));
    press_spot(&mut bot.game, &format!("sail {n}"));
    let state = bot.game.state();
    assert_eq!(state["isle"], n);
    bot.until(|s| s["lit"] == true);
    println!("{n} {} {} {}: {:.0} s", state["info"]["name"], state["info"]["look"], state["info"]["wide"], bot.seconds);
    state["info"]["look"].to_string()
}

#[test]
fn a_made_island_can_be_finished() {
    finish_made(1);
}

#[test]
#[ignore = "Long: eight whole islands"]
fn made_islands_can_all_be_finished() {
    let many: u64 = std::env::var("MANY").ok().and_then(|v| v.parse().ok()).unwrap_or(8);
    let looks: std::collections::BTreeSet<String> = (1..=many).map(|n| { open(ID, 0, 7).unwrap().made_level(n + 1).unwrap(); finish_made(n) }).collect();
    assert!(looks.len() >= 3);
}

#[test]
fn everything_stands_above_the_high_tide() {
    let state = Bot::new(7).game.state();
    let wet: Vec<String> = state["things"].as_array().unwrap().iter().filter(|t| num(&t["y"]) < 0.42 && t["cave"] != true && t["bare"] != true && t["look"] != "pier").map(|t| format!("{} {} {} {:.2}", t["k"], t["x"], t["z"], num(&t["y"]))).collect();
    assert!(wet.is_empty(), "{wet:#?}");
}

#[test]
fn any_two_or_three_things_make_something() {
    let content: Value = serde_json::from_str(&read(ID, "game.json")).unwrap();
    let items: Vec<String> = content["content"]["shown"].as_array().unwrap().iter().map(|v| v.as_str().unwrap().to_string()).collect();
    let mut bot = Bot::new(7);
    let mut slabs: Vec<Vec<&String>> = Vec::new();
    for (i, a) in items.iter().enumerate() {
        for (j, b) in items.iter().enumerate().skip(i) {
            slabs.push(vec![a, b]);
            slabs.push(vec![a, b, &items[(i * 5 + j * 3) % items.len()]]);
        }
    }
    for slab in slabs {
        let mut bag = serde_json::Map::new();
        for one in &slab {
            bag.insert((*one).clone(), json!(5));
        }
        bot.set(json!({ "mode": "stone", "bag": bag, "slab": slab, "tools": [], "pieces": [], "show": null }));
        press_spot(&mut bot.game, "make");
        let state = bot.game.state();
        assert!(!state["show"].is_null(), "{slab:?}");
        bot.game.items(false).unwrap();
    }
    // Every recipe in the book works, and says so
    for (key, id) in content["content"]["recipes"].as_object().unwrap() {
        let parts: Vec<&str> = key.split('+').collect();
        let bag: serde_json::Map<String, Value> = parts.iter().map(|p| (p.to_string(), json!(5))).collect();
        bot.set(json!({ "mode": "stone", "bag": bag, "slab": parts, "tools": [], "pieces": [], "show": null }));
        press_spot(&mut bot.game, "make");
        let state = bot.game.state();
        assert_eq!(&state["show"]["id"], id);
        assert!(state["book"].as_array().unwrap().contains(&json!(key)));
    }
}

#[test]
fn a_piece_taken_up_or_apart_is_given_back() {
    let mut bot = Bot::new(7);
    bot.until(|s| s["camp"].as_array().unwrap().len() == 1);
    let before = bot.game.state();
    let camp = &before["camp"][0];
    bot.set(json!({ "x": camp["x"], "z": num(&camp["z"]) + 1.0, "path": [], "lead": false }));
    bot.pass(0.1);
    press_spot(&mut bot.game, "up");
    let state = bot.game.state();
    assert!(state["camp"].as_array().unwrap().is_empty());
    assert_eq!(state["pieces"][0]["id"], "campfire");
    bot.set(json!({ "mode": "bag", "page": 1 }));
    press_spot(&mut bot.game, "apart 0");
    let after = bot.game.state();
    for part in ["wood", "stone"] {
        assert_eq!(num(&after["bag"][part]), num(&before["bag"][part]) + 1.0);
    }
}

#[test]
fn a_bad_night_ends_at_camp_with_everything_safe() {
    let mut bot = Bot::new(7);
    bot.until(|s| s["camp"].as_array().unwrap().len() == 1);
    bot.set(json!({ "x": 60.0, "z": 45.0, "day": 0.8, "rest": 0.02, "path": [], "lead": false, "bag": { "wood": 3 }, "slept": true }));
    bot.pass(4.0);
    let state = bot.game.state();
    let camp = &state["camp"][0];
    assert!((num(&camp["x"]) - num(&state["x"])).hypot(num(&camp["z"]) - num(&state["z"])) < 4.0);
    assert_eq!(state["bag"]["wood"], 3);
    assert!(num(&state["day"]) < 0.3 && num(&state["rest"]) > 0.9);
}

#[test]
fn the_sea_carries_you_back() {
    let mut bot = Bot::new(7);
    bot.set(json!({ "moved": 9 }));
    bot.hold("ArrowDown", 6.0);
    bot.pass(3.0);
    assert!(num(&bot.game.state()["y"]) > -0.6);
}

#[test]
fn a_saved_game_goes_on_where_it_was() {
    let mut bot = Bot::new(7);
    bot.until(|s| s["pages"].as_array().unwrap().len() == 2);
    let saved = bot.game.save();
    let mut again = open(ID, 0, 7).unwrap();
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), bot.game.state());
    bot.game = again;
    bot.until(|s| s["pages"].as_array().unwrap().len() == 3);
}

/// How long the longest moments of the whole story take. Played three times just the same, and the least of each moment counts,
/// so whatever else the computer is doing matters less.
#[test]
#[ignore = "It only prints times"]
fn how_long_moments_take() {
    let mut least: Vec<(f32, String)> = Vec::new();
    for _ in 0..3 {
        let mut bot = Bot::new(7);
        let mut n = 0;
        TIMES.with_borrow_mut(|t| *t = Some(Vec::new()));
        bot.until(|s| s["ended"] == "stay");
        for (took, says) in TIMES.take().unwrap() {
            if n == least.len() { least.push((took, says)); } else if took < least[n].0 { least[n].0 = took; }
            n += 1;
        }
    }
    let total: f32 = least.iter().map(|l| l.0).sum();
    println!("{} moments, {:.2} ms each, {} over 4 ms, {} over 8 ms", least.len(), total / least.len() as f32, least.iter().filter(|l| l.0 > 4.0).count(), least.iter().filter(|l| l.0 > 8.0).count());
    least.sort_by(|a, b| b.0.total_cmp(&a.0));
    for (took, says) in least.iter().take(12) { println!("{took:.1} ms: {says}"); }
}
