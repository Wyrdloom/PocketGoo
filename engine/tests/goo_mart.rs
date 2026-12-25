//! Goo Mart: a bot runs the store with the same keys and buttons a player has.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

const NOON: i64 = 1_800_000_000;

struct Mart {
    game: Player,
}

/// Something to put out: its kind, what it sells, its top left square, and its quarter turns.
type Thing = (&'static str, &'static str, i64, i64, usize);

/// Numbers that are different each time but the same in every run.
struct Dice(u64);
impl Dice {
    fn roll(&mut self, n: i64) -> i64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 33) as i64) % n
    }
}

fn number(value: &Value) -> i64 {
    value.as_f64().unwrap_or_else(|| panic!("{value} is no number")) as i64
}

impl Mart {
    fn new(seed: u64) -> Self {
        let mut game = open("goo-mart", 0, seed).unwrap();
        game.set_clock(NOON);
        let mut mart = Self { game };
        mart.wait(0.2);
        mart
    }
    fn get(&self, name: &str) -> Value {
        self.game.state()[name].clone()
    }
    fn n(&self, name: &str) -> i64 {
        number(&self.get(name))
    }
    fn set(&mut self, what: Value) {
        self.game.act(&json!(["set", what])).unwrap();
    }
    fn hush(&mut self) {
        while self.game.spots().iter().any(|s| s.id == "skip") {
            self.press("skip");
        }
    }
    fn wait(&mut self, seconds: f64) {
        for _ in 0..(seconds / 0.05).round() as usize {
            self.game.frame(0.05).unwrap();
        }
        self.hush();
    }
    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }
    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
    }
    fn key(&mut self, key: &str) {
        self.game.key(key).unwrap();
    }
    fn things(&self) -> Vec<Value> {
        self.get("things").as_array().unwrap().clone()
    }
    fn picked(&self) -> Option<Value> {
        let id = self.n("pick");
        self.things().into_iter().find(|f| number(&f["id"]) == id)
    }
    fn plan(&mut self) {
        self.press("plan");
        self.hush();
    }
    /// The frame, with the arrow keys, to a square.
    fn move_to(&mut self, x: i64, z: i64) {
        let at = self.get("cur");
        for (now, to, less, more) in [(number(&at[0]), x, "ArrowLeft", "ArrowRight"), (number(&at[1]), z, "ArrowUp", "ArrowDown")] {
            for _ in 0..(to - now).abs() {
                self.key(if to < now { less } else { more });
            }
        }
    }
    /// Carries what's picked to a square. False when it can't stand there, and goes back.
    fn carry(&mut self, x: i64, z: i64) -> bool {
        let f = self.picked().expect("nothing is picked");
        self.move_to(number(&f["x"]), number(&f["z"]));
        self.key("Enter");
        self.move_to(x, z);
        self.key("Enter");
        let f = self.picked().unwrap();
        (number(&f["x"]), number(&f["z"])) == (x, z)
    }
    fn let_go(&mut self) {
        if self.n("pick") != 0 {
            self.key("Backspace");
        }
    }
    fn pick(&mut self, x: i64, z: i64) {
        self.let_go();
        self.move_to(x, z);
        self.key("Enter");
        self.key("Backspace");
        assert_ne!(self.n("pick"), 0, "nothing stands at {x}, {z}");
    }
    fn buy(&mut self, kind: &str, good: &str, turns: usize) {
        self.let_go();
        let before = self.things().len();
        self.press(&format!("buy {kind}"));
        assert_eq!(self.things().len(), before + 1, "a {kind} couldn't be bought: {}", self.get("note"));
        if !good.is_empty() {
            self.press(&format!("sell {good}"));
        }
        for _ in 0..turns {
            self.key("t");
        }
    }
    /// An empty store with everything unlocked, the garden corner open, and a crew of three.
    fn grown(seed: u64) -> Self {
        let mut mart = Self::new(seed);
        mart.set(json!({ "goal": 21, "coins": 90_000, "told": ["start", "plan", "all"], "talk": [] }));
        mart.press("crew");
        for crew in ["hire 0", "hire 2", "hire 3", "hire 5"] {
            mart.press(crew);
        }
        mart.press("close");
        mart.plan();
        for _ in 0..3 {
            mart.press("out");
            mart.wait(1.0);
        }
        mart.press("room west");
        mart.wait(1.0);
        for (x, z) in [(9, 6), (13, 5)] {
            mart.pick(x, z);
            mart.press("away");
        }
        mart
    }
    /// Days of the crew at work, and what each one made.
    fn days(&mut self, count: usize) -> Vec<i64> {
        let mut made = vec![];
        if self.get("mode") == "plan" {
            self.let_go();
            self.press("ready");
        }
        while made.len() < count {
            self.wait(1.0);
            if self.get("card") == true {
                made.push(self.n("earned"));
                self.press("next");
            }
        }
        made
    }
}

/// Everything a store sells, laid out with some thought: what goes together side by side, along the way in and out.
const THOUGHT: [Thing; 10] = [("shelf", "bread", 8, 9, 0), ("shelf", "jam", 10, 9, 0), ("fridge", "milk", 7, 6, 0), ("shelf", "cookies", 9, 6, 0), ("fridge", "ice", 11, 6, 0), ("stand", "apples", 6, 9, 0), ("stand", "carrots", 5, 9, 0), ("stand", "flowers", 4, 9, 0), ("shelf", "soap", 3, 6, 0), ("shelf", "toys", 5, 6, 0)];

fn thought_out(seed: u64) -> Mart {
    let mut mart = Mart::grown(seed);
    mart.pick(13, 8);
    assert!(mart.carry(13, 9));
    mart.buy("till", "", 0);
    assert!(mart.carry(13, 6));
    for (kind, good, x, z, turns) in THOUGHT {
        mart.buy(kind, good, turns);
        assert!(mart.carry(x, z), "{good}: {}", mart.get("note"));
    }
    mart
}

/// The same things, bought in the same order, each put wherever it happens to fit.
fn scattered(seed: u64) -> Mart {
    let mut mart = Mart::grown(seed);
    let mut dice = Dice(seed * 77);
    mart.buy("till", "", 0);
    for (kind, good, ..) in THOUGHT {
        mart.buy(kind, good, dice.roll(2) as usize);
        for _ in 0..40 {
            if mart.carry(3 + dice.roll(13), 3 + dice.roll(9)) {
                break;
            }
        }
    }
    mart
}

#[test]
fn a_store_that_is_thought_about_earns_far_more_than_the_same_things_put_anywhere() {
    let made = many(6, |i| {
        let mut mart = if i % 2 == 0 { thought_out(i as u64 / 2 + 1) } else { scattered(i as u64 / 2 + 1) };
        let days = mart.days(3);
        let size = mart.game.state().to_string().len();
        assert!(size < 40_000, "a save of {size}");
        days[1..].iter().sum::<i64>()
    });
    let of = |which: usize| made.iter().skip(which).step_by(2).sum::<i64>();
    assert!(of(0) * 100 > of(1) * 125, "with thought {:?}, anywhere {:?}", made.iter().step_by(2).collect::<Vec<_>>(), made.iter().skip(1).step_by(2).collect::<Vec<_>>());
}

#[test]
fn on_a_busy_day_nobody_walks_through_things_and_everybody_gets_home() {
    let mut mart = scattered(4);
    mart.let_go();
    mart.press("ready");
    let mut since = std::collections::HashMap::new();
    for step in 0.. {
        mart.wait(0.25);
        if mart.get("card") == true {
            break;
        }
        assert!(step < 4 * 240, "the day never ends: {}", mart.get("folk"));
        let things = mart.things();
        for f in mart.get("folk").as_array().unwrap() {
            let (x, z) = (f["x"].as_f64().unwrap(), f["z"].as_f64().unwrap());
            for t in &things {
                let (w, d) = if t["k"] == "stand" { (1, 1) } else if number(&t["t"]) % 2 == 0 { (2, 1) } else { (1, 2) };
                let (left, back) = (number(&t["x"]) as f64, number(&t["z"]) as f64);
                let inside = x > left + 0.1 && x < left + w as f64 - 0.1 && z > back + 0.1 && z < back + d as f64 - 0.1;
                assert!(!inside, "{f} is inside {t}");
            }
            if f["role"].is_null() {
                let came = *since.entry(number(&f["id"])).or_insert(step);
                assert!(step - came < 4 * 110, "stuck in the store: {f}");
            }
        }
    }
    assert!(since.len() > 30 && mart.n("rung") > 30, "{} came", since.len());
}

#[test]
fn a_shopkeeper_fills_shelves_and_rings_up_goods_by_hand() {
    let mut mart = Mart::new(3);
    mart.move_to(9, 6);
    mart.key("Enter");
    mart.wait(4.0);
    assert_eq!((mart.things()[0]["n"].clone(), mart.n("goal")), (json!(12), 1));
    let mut coins = mart.n("coins");
    for _ in 0..60 {
        mart.wait(1.0);
        mart.move_to(13, 8);
        mart.key("Enter");
        if mart.n("rung") > 0 {
            break;
        }
        coins = mart.n("coins");
    }
    assert!(mart.n("coins") > coins && mart.n("earned") > 0);
}

#[test]
fn things_go_where_there_is_room_and_putting_them_away_costs_nothing() {
    let mut mart = Mart::grown(2);
    let coins = mart.n("coins");
    mart.buy("shelf", "bread", 0);
    assert!(mart.n("coins") < coins);
    let at = |mart: &Mart| (number(&mart.picked().unwrap()["x"]), number(&mart.picked().unwrap()["z"]));
    let from = at(&mart);
    // In the doorway, over the till, and outside: it goes back where it was, and says why
    for (x, z) in [(11, 11), (13, 8), (3, 0)] {
        assert!(!mart.carry(x, z));
        assert!(at(&mart) == from && mart.get("note").as_str().unwrap().len() > 9);
    }
    // A row of shelves across the whole store would shut off what's behind it
    let mut shut = 0;
    for x in [3, 5, 7, 9, 11, 13, 14] {
        if x > 3 {
            mart.buy("shelf", "bread", 0);
        }
        shut += i64::from(!mart.carry(x, 7));
    }
    assert!(shut > 0);
    while let Some(shelf) = mart.things().iter().find(|f| f["k"] == "shelf") {
        mart.pick(number(&shelf["x"]), number(&shelf["z"]));
        mart.press("away");
    }
    assert_eq!(mart.n("coins"), coins);
    mart.pick(13, 8);
    mart.press("away");
    assert_eq!(mart.things().len(), 1, "a store keeps its last till");
}

#[test]
fn crew_costs_nothing_to_try_and_there_are_two_of_each_at_most() {
    let mut mart = Mart::grown(2);
    mart.press("ready");
    let coins = mart.n("coins");
    mart.press("crew");
    mart.press("hire 1");
    assert_eq!((mart.n("coins"), mart.get("folk").as_array().unwrap().iter().filter(|f| f["role"] == "stock").count()), (coins, 2));
    mart.press("hire 0");
    assert!(mart.n("coins") > coins);
    mart.press("hire 1");
    assert!(mart.get("folk").as_array().unwrap().iter().any(|f| f["who"] == 1));
}

#[test]
fn an_oven_stands_only_in_the_bakery_and_fills_itself() {
    let mut mart = Mart::grown(3);
    mart.set(json!({ "goal": 22 }));
    let before = mart.things().len();
    mart.press("buy oven");
    assert_eq!(mart.things().len(), before, "there's no bakery yet");
    mart.press("room bakery");
    mart.wait(1.0);
    mart.buy("oven", "pie", 0);
    let stood = (number(&mart.picked().unwrap()["x"]), number(&mart.picked().unwrap()["z"]));
    assert!((3..8).contains(&stood.0) && stood.1 < 3, "{stood:?}");
    assert!(!mart.carry(9, 6));
    mart.let_go();
    // Nobody works here now but you, and nobody taps it
    mart.set(json!({ "came": 999 }));
    mart.press("ready");
    mart.press("crew");
    for crew in ["hire 0", "hire 2", "hire 3", "hire 5"] {
        mart.press(crew);
    }
    mart.press("close");
    let left = |mart: &Mart| number(&mart.things().iter().find(|f| f["k"] == "oven").unwrap()["n"]);
    let was = left(&mart);
    mart.wait(20.0);
    assert!(left(&mart) > was);
    mart.wait(40.0);
    assert_eq!(left(&mart), number(&content_of("goo-mart")["kinds"]["oven"]["cap"]));
}

#[test]
fn a_goo_who_was_greeted_at_the_door_walks_farther() {
    let legs = [false, true].map(|greeted| {
        let mut mart = thought_out(2);
        mart.let_go();
        mart.set(json!({ "goal": 23 }));
        mart.press("ready");
        mart.press("crew");
        if greeted {
            mart.press("hire 6");
        }
        mart.press("close");
        mart.wait(30.0);
        let inside: Vec<_> = mart.get("folk").as_array().unwrap().iter().filter(|f| f["role"].is_null() && f["st"] != "in").map(|f| f["legs"].as_f64().unwrap()).collect();
        assert!(inside.len() > 2, "{} came in", inside.len());
        inside.iter().sum::<f64>() / inside.len() as f64
    });
    assert!(legs[1] > legs[0] + 3.0, "{legs:?}");
}

#[test]
fn the_store_earns_while_nobody_plays_for_a_day_at_most() {
    let earned = [10, 24, 24 * 30].map(|hours| {
        let mut mart = Mart::new(2);
        mart.set(json!({ "avg": 400.0 }));
        mart.wait(1.0);
        let coins = mart.n("coins");
        mart.game.set_clock(NOON + hours * 3600);
        mart.wait(1.0);
        mart.press("take");
        mart.n("coins") - coins
    });
    assert!(earned[0] > 500 && earned[0] < earned[1] && earned[1] == earned[2], "{earned:?}");
}

#[test]
fn a_store_grows_from_goal_to_goal_for_somebody_who_does_what_they_say() {
    let mut mart = Mart::new(1);
    let goods = &content_of("goo-mart")["goods"];
    for second in 0.. {
        assert!(second < 600, "still at goal {} with {} coins", mart.n("goal"), mart.n("coins"));
        mart.wait(1.0);
        let goal = mart.n("goal") as usize;
        if goal == 10 {
            break;
        }
        let what = content_of("goo-mart")["goals"][goal]["what"].as_str().unwrap();
        let coins = mart.n("coins");
        if ["have", "kinds", "beside"].contains(&what) {
            mart.plan();
            if what == "beside" {
                let jam = mart.things().into_iter().find(|f| f["g"] == "jam").unwrap();
                mart.pick(number(&jam["x"]), number(&jam["z"]));
                assert!(mart.carry(9, 7), "{}", mart.get("note"));
            } else {
                let next = [("shelf", "jam"), ("fridge", "milk"), ("shelf", "cookies"), ("stand", "carrots"), ("shelf", "soap")].into_iter().find(|(_, g)| number(&goods[g]["from"]) <= goal as i64 && !mart.things().iter().any(|f| f["g"] == *g));
                if let Some((kind, good)) = next.filter(|_| coins > 110) {
                    mart.buy(kind, good, 0);
                }
            }
            mart.let_go();
            mart.press("ready");
        } else if mart.get("card") == true {
            mart.press("next");
        } else if what == "role" && coins >= 180 {
            mart.press("crew");
            mart.press(if goal == 6 { "hire 0" } else { "hire 3" });
            mart.press("close");
        }
        for f in mart.things() {
            let low = f["g"] != "" && number(&f["n"]) < 4;
            if low || f["k"] == "till" && !f["queue"].as_array().unwrap().is_empty() {
                mart.move_to(number(&f["x"]), number(&f["z"]));
                mart.key("Enter");
            }
        }
    }
}

#[test]
fn at_any_width_nothing_to_press_lies_over_anything_else_or_past_the_screen() {
    for beside in [0.0_f32, 0.35, 0.6, 1.1] {
        let mut mart = Mart::grown(1);
        mart.game.set_spare([beside, 0.0]).unwrap();
        let a = if beside < 0.3 { 0.0 } else { beside };
        let fits = |mart: &Mart, what: &str| {
            let spots: Vec<_> = mart.game.spots().iter().map(|s| (s.id.clone(), s.x, s.y, s.w, s.h)).collect();
            for (i, s) in spots.iter().enumerate() {
                assert!(s.1 >= -a && s.1 + s.3 <= 1.0 + a && s.2 >= 0.0 && s.2 + s.4 <= 1.6 && s.3 > 0.097 && s.4 > 0.097, "{what} at {beside}: {s:?}");
                for o in &spots[i + 1..] {
                    assert!(s.1 + s.3 <= o.1 || o.1 + o.3 <= s.1 || s.2 + s.4 <= o.2 || o.2 + o.4 <= s.2, "{what} at {beside}: {s:?} over {o:?}");
                }
            }
        };
        fits(&mart, "planning");
        mart.pick(13, 8);
        fits(&mart, "a thing");
        mart.let_go();
        mart.press("ready");
        let shopper = loop {
            mart.wait(1.0);
            if let Some(f) = mart.get("folk").as_array().unwrap().iter().find(|f| f["role"].is_null()) {
                break f["id"].clone();
            }
        };
        mart.set(json!({ "watch": shopper }));
        assert!(mart.has("unwatch"));
        fits(&mart, "a shopper");
        mart.press("crew");
        fits(&mart, "the crew");
    }
}
