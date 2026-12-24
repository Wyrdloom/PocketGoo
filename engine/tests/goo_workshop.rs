//! Goo Workshop: a bot plans a line for each order and builds it with the same presses a player has, all the way through the
//! orders written by hand and on into the made ones. Nothing a player does loses anything or leaves them stuck.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet, VecDeque};

type At = (i64, i64);
const WAYS: [At; 4] = [(-1, 0), (0, 1), (1, 0), (0, -1)];

struct Shop {
    game: Player,
    data: Value,
    /// Seconds played, with one and a half for each press.
    seconds: f64,
}

/// A line to build: each machine with what it makes, and each belt from one place to another.
#[derive(Clone, Debug, Default)]
struct Plan {
    machines: Vec<(At, String)>,
    belts: Vec<Vec<At>>,
}

fn whole(v: &Value) -> i64 {
    v.as_f64().unwrap_or_else(|| panic!("no number: {v}")) as i64
}
fn way(a: At, b: At) -> usize {
    WAYS.iter().position(|w| (a.0 + w.0, a.1 + w.1) == b).unwrap()
}

impl Shop {
    fn new() -> Self {
        let mut shop = Self { game: open("goo-workshop", 0, 7).unwrap(), data: serde_json::from_str(&read("goo-workshop", "game.json")).unwrap(), seconds: 0.0 };
        shop.hush();
        shop
    }
    fn at_order(n: i64, coins: i64) -> Self {
        let mut shop = Self::new();
        shop.set(json!({ "n": n - 1, "joy": 0.01, "coins": coins }));
        for (first, plot) in [(7, 5), (12, 7), (17, 8), (21, 3)] {
            if n > first {
                // (Asked for as its own order would have)
                shop.set(json!({ "n": first - 1, "joy": 0.01 }));
                shop.wait(0.1);
                shop.hush();
                assert!(shop.game.state()["plots"].as_array().unwrap().contains(&json!(plot)));
            }
        }
        shop.set(json!({ "n": n - 1, "joy": 0.01, "coins": coins }));
        shop.wait(0.1);
        shop.hush();
        assert_eq!(shop.n("n"), n);
        shop
    }
    fn set(&mut self, parts: Value) {
        self.game.act(&json!(["set", parts])).unwrap();
    }
    fn n(&self, name: &str) -> i64 {
        whole(&self.game.state()[name])
    }
    fn wait(&mut self, seconds: f64) {
        for _ in 0..(seconds / 0.05).ceil() as usize {
            self.game.frame(0.05).unwrap();
        }
        self.seconds += seconds;
    }
    fn hush(&mut self) {
        while self.has("skip") {
            self.press("skip");
        }
    }
    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }
    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
        self.seconds += 1.5;
    }
    fn floor(&self) -> Vec<Value> {
        self.game.state()["floor"].as_array().unwrap().clone()
    }
    fn on(&self, at: At) -> Option<Value> {
        self.floor().into_iter().find(|t| (whole(&t["r"]), whole(&t["c"])) == at)
    }
    fn wide(&self) -> f64 {
        if self.game.state()["far"] == true { 15.0 } else { 8.8 }
    }
    fn look(&mut self, at: At) {
        self.set(json!({ "cx": at.1 as f64 + 0.5, "cz": at.0 as f64 + 0.5 }));
    }
    fn place(&self, at: At) -> (f32, f32) {
        let get = |n: &str| self.game.state()[n].as_f64().unwrap();
        ((0.5 + (at.1 as f64 + 0.5 - get("cx")) / self.wide()) as f32, (0.75 + ((at.0 as f64 + 0.5 - get("cz")) * 0.7878 - 0.0616) / self.wide()) as f32)
    }
    fn tap(&mut self, at: At) {
        self.look(at);
        let (x, y) = self.place(at);
        press(&mut self.game, x, y);
        self.seconds += 1.5;
    }
    /// Lays a belt with one slide.
    fn lay(&mut self, cells: &[At]) {
        let middle = |f: fn(&At) -> i64| (cells.iter().map(f).min().unwrap() + cells.iter().map(f).max().unwrap()) / 2;
        self.look((middle(|c| c.0), middle(|c| c.1)));
        let (x, y) = self.place(cells[0]);
        self.game.pointer(PointerPhase::Down, x, y).unwrap();
        for at in cells {
            let (x, y) = self.place(*at);
            self.game.pointer(PointerPhase::Move, x, y).unwrap();
        }
        let (x, y) = self.place(cells[cells.len() - 1]);
        self.game.pointer(PointerPhase::Up, x, y).unwrap();
        self.seconds += 2.5;
    }
    fn wealth(&self) -> i64 {
        self.n("coins") + self.floor().iter().map(|t| whole(&t["paid"].as_f64().map_or(json!(0), |v| json!(v)))).sum::<i64>()
    }

    /// Takes away everything but the springs and the counter.
    fn clear(&mut self) {
        while let Some(t) = self.floor().iter().rev().find(|t| t["k"] != "spring" && t["first"] != true).cloned() {
            self.tap((whole(&t["r"]), whole(&t["c"])));
            if t["k"] == "belt" {
                self.press("take_up");
            } else {
                self.press("lift");
                self.press("away");
            }
        }
    }

    fn needs(&self, good: &str) -> Vec<String> {
        self.data["content"][format!("good {good}")]["needs"].as_object().map(|n| n.keys().cloned().collect()).unwrap_or_default()
    }

    /// A line that makes a good and takes it to the counter: machines wherever there's room, and the shortest belts around
    /// and over each other, the best of many tries.
    fn plan(&self, good: &str, random: &mut Random) -> Option<Plan> {
        let floor = self.floor();
        let state = self.game.state();
        let plots: HashSet<i64> = state["plots"].as_array().unwrap().iter().map(whole).collect();
        let fixed: HashMap<At, String> = floor.iter().map(|t| ((whole(&t["r"]), whole(&t["c"])), if t["first"] == true { "counter" } else { t["good"].as_str().filter(|_| t["k"] == "spring").unwrap_or("full") }.to_string())).collect();
        let open: Vec<At> = (0..32).flat_map(|r| (0..24).map(move |c| (r, c))).filter(|(r, c)| plots.contains(&(r / 8 * 3 + c / 8)) && !fixed.contains_key(&(*r, *c))).collect();
        let counter = *fixed.iter().find(|(_, g)| *g == "counter").unwrap().0;
        let mut best: Option<(usize, Plan)> = None;
        for _ in 0..160 {
            let mut plan = Plan::default();
            let mut taken: HashMap<At, Option<(usize, usize)>> = fixed.keys().map(|at| (*at, None)).collect();
            if self.grow(good, counter, &fixed, &open, &mut taken, &mut plan, random).is_some() {
                let long = plan.belts.iter().map(Vec::len).sum();
                if best.as_ref().is_none_or(|(b, _)| long < *b) {
                    best = Some((long, plan));
                }
            }
        }
        best.map(|(_, plan)| plan)
    }

    #[allow(clippy::too_many_arguments)]
    fn grow(&self, good: &str, to: At, fixed: &HashMap<At, String>, open: &[At], taken: &mut HashMap<At, Option<(usize, usize)>>, plan: &mut Plan, random: &mut Random) -> Option<()> {
        let needs = self.needs(good);
        if needs.is_empty() {
            let mut ways: Vec<Vec<At>> = fixed.iter().filter(|(_, g)| *g == good).filter_map(|(at, _)| route(*at, to, open, taken)).collect();
            ways.sort_by_key(|w| (w.len(), w[0]));
            let way = ways.into_iter().next()?;
            belt(&way, taken);
            plan.belts.push(way);
            return Some(());
        }
        // Close to where it's going, and close to its spring when it needs one
        let near: Vec<At> = open.iter().copied().filter(|at| !taken.contains_key(at) && (2..=7).contains(&((at.0 - to.0).abs() + (at.1 - to.1).abs()))).collect();
        let at = *near.get(random.below(near.len().max(1)))?;
        taken.insert(at, None);
        plan.machines.push((at, good.to_string()));
        let way = route(at, to, open, taken)?;
        belt(&way, taken);
        plan.belts.push(way);
        needs.iter().try_for_each(|part| self.grow(part, at, fixed, open, taken, plan, random))
    }

    fn build(&mut self, plan: &Plan) {
        for (at, good) in &plan.machines {
            let kind = self.data["content"][format!("good {good}")]["by"].as_str().unwrap().to_string();
            self.press(&format!("tool {kind}"));
            self.tap(*at);
            let made = self.on(*at).unwrap_or_else(|| panic!("no {kind} at {at:?}, order {}, {} coins", self.n("n"), self.n("coins")));
            // (It's set to what's needed most by itself, nearly always)
            if made["good"] != good.as_str() {
                self.press(&format!("make {good}"));
            }
            self.press("done");
        }
        for belt in &plan.belts {
            self.lay(belt);
        }
    }

    /// Fills the order there is now, one good after another, and answers how long it took.
    fn fill(&mut self, random: &mut Random) -> f64 {
        let (n, from) = (self.n("n"), self.seconds);
        self.hush();
        for i in 0..self.game.state()["order"]["goods"].as_array().unwrap().len() {
            let good = self.game.state()["order"]["goods"][i][0].as_str().unwrap().to_string();
            self.clear();
            let plan = self.plan(&good, random).unwrap_or_else(|| panic!("order {n}: no room for {good}"));
            self.build(&plan);
            let began = self.seconds;
            while self.n("n") == n && whole(&self.game.state()["order"]["goods"][i][2]) < whole(&self.game.state()["order"]["goods"][i][1]) {
                self.wait(1.0);
                if self.seconds - began > 300.0 {
                    let floor: Vec<String> = self.floor().iter().filter(|t| t["k"] != "spring").map(|t| format!("{} at {},{} to {}{} has {} makes {} lacks {}", t["does"], t["r"], t["c"], t["to"], t["to2"], t["has"], t["good"], t["lacks"])).collect();
                    panic!("order {n}: {good} got stuck\n{plan:?}\n{}", floor.join("\n"));
                }
            }
        }
        while self.n("n") == n {
            self.wait(0.5);
        }
        self.seconds - from
    }
}

fn belt(way: &[At], taken: &mut HashMap<At, Option<(usize, usize)>>) {
    for three in way.windows(3) {
        // (A bridge can't be crossed again)
        let new = if taken.contains_key(&three[1]) { None } else { Some((self::way(three[0], three[1]), self::way(three[1], three[2]))) };
        taken.insert(three[1], new);
    }
}

/// The shortest way for a belt, straight over any others.
fn route(from: At, to: At, open: &[At], taken: &HashMap<At, Option<(usize, usize)>>) -> Option<Vec<At>> {
    let open: HashSet<&At> = open.iter().collect();
    let mut came: HashMap<(At, usize), (At, usize)> = HashMap::new();
    let mut todo = VecDeque::from([(from, 9)]);
    while let Some((at, going)) = todo.pop_front() {
        for (i, w) in WAYS.iter().enumerate() {
            let next = (at.0 + w.0, at.1 + w.1);
            // Over another belt there's only straight on
            if at != from && taken.get(&at).is_some() && i != going {
                continue;
            }
            let free = open.contains(&next) && match taken.get(&next) {
                None => true,
                Some(Some((a, b))) => a == b && a % 2 != i % 2,
                Some(None) => false,
            };
            if (next != to && !free) || next == from || came.contains_key(&(next, i)) {
                continue;
            }
            came.insert((next, i), (at, going));
            if next == to {
                let mut way = vec![to];
                let mut step = (to, i);
                while let Some(before) = came.get(&step) {
                    way.push(before.0);
                    step = *before;
                }
                way.reverse();
                let mut seen = HashSet::new();
                return way.iter().all(|at| seen.insert(*at)).then_some(way);
            }
            todo.push_back((next, i));
        }
    }
    None
}

/// Fills the orders from one to another, beginning with as many coins as the bot has by then.
fn orders(from: i64, to: i64, coins: i64) {
    let mut shop = if from == 1 { Shop::new() } else { Shop::at_order(from, coins) };
    let mut random = Random::new(5);
    let mut times = Vec::new();
    while shop.n("n") <= to {
        let (n, goods) = (shop.n("n"), shop.game.state()["order"]["goods"].as_array().unwrap().len());
        times.push((n, goods, shop.fill(&mut random) as i64, shop.n("coins")));
    }
    println!("{times:?}");
    // The first goo is on its way within moments, and no order takes ages, even with the floor built anew for each good
    assert!(from > 1 || times[0].2 < 20, "{times:?}");
    assert!(times.iter().all(|(_, goods, took, _)| *took < 60 + *goods as i64 * 170), "{times:?}");
}

#[test]
fn a_bot_fills_the_first_orders() {
    orders(1, 11, 0);
}
#[test]
fn a_bot_fills_the_next_orders() {
    orders(12, 17, 900);
}
#[test]
fn a_bot_fills_the_orders_for_toys() {
    orders(18, 21, 2000);
}
#[test]
fn a_bot_fills_the_orders_for_machines() {
    orders(22, 24, 3000);
}
#[test]
fn a_bot_fills_the_order_for_the_fair() {
    orders(25, 25, 4000);
}
#[test]
fn a_bot_fills_orders_that_never_end() {
    orders(26, 29, 5000);
}

#[test]
fn made_orders_only_ask_for_what_can_be_made() {
    let mut shop = Shop::at_order(26, 1000);
    let mut kinds = HashSet::new();
    for n in 26..90 {
        shop.set(json!({ "n": n - 1, "joy": 0.01 }));
        shop.wait(0.1);
        shop.hush();
        let goods = shop.game.state()["order"]["goods"].as_array().unwrap().clone();
        assert!((1..=3).contains(&goods.len()), "{goods:?}");
        for g in goods {
            assert!(!shop.needs(g[0].as_str().unwrap()).is_empty() && (2..=40).contains(&whole(&g[1])), "{n}: {g}");
            kinds.insert(g[0].as_str().unwrap().to_string());
        }
    }
    assert!(kinds.len() > 14, "{kinds:?}");
}

#[test]
fn a_careless_line_makes_nothing_says_why_and_can_be_put_right() {
    let mut shop = Shop::at_order(3, 200);
    let rich = shop.wealth();
    // A mixer with blue on both sides
    shop.press("tool mixer");
    shop.tap((12, 11));
    shop.press("done");
    assert_eq!(shop.wealth(), rich);
    shop.lay(&[(12, 11), (13, 11), (14, 11)]);
    shop.lay(&[(10, 9), (11, 9), (12, 9), (12, 10), (12, 11)]);
    shop.wait(40.0);
    assert_eq!(whole(&shop.game.state()["order"]["goods"][0][2]), 0);
    let mixer = shop.on((12, 11)).unwrap();
    assert_eq!(mixer["lacks"], "yellow");
    assert!(shop.game.state()["stuck"].as_array().unwrap().iter().any(|i| shop.floor()[whole(i) as usize]["k"] == "mixer"));
    // Yellow from its other side is all it takes
    shop.lay(&[(9, 13), (10, 13), (11, 13), (12, 13), (12, 12), (12, 11)]);
    shop.wait(20.0);
    assert!(whole(&shop.game.state()["order"]["goods"][0][2]) > 3 || shop.n("n") > 3);
}

#[test]
fn a_jammed_belt_is_swept_clean_and_its_goods_are_sold() {
    let mut shop = Shop::at_order(9, 500);
    shop.press("tool press");
    shop.tap((12, 11));
    shop.press("make star");
    shop.press("done");
    shop.lay(&[(10, 9), (11, 9), (12, 9), (12, 10), (12, 11)]);
    shop.wait(12.0);
    assert_eq!(shop.on((12, 10)).unwrap()["lacks"], "refused");
    let coins = shop.n("coins");
    shop.tap((12, 10));
    shop.press("sweep");
    assert_eq!(shop.n("coins"), coins + 3);
    // It takes the belt away too, and everything put down gives back all it cost
    shop.tap((12, 10));
    shop.press("take_up");
    assert!(shop.floor().iter().all(|t| t["k"] != "belt"));
    shop.tap((12, 11));
    shop.press("lift");
    shop.press("away");
    assert_eq!(shop.n("coins"), 503);
}

#[test]
fn taking_up_a_belt_leaves_the_one_it_crosses() {
    let mut shop = Shop::at_order(2, 0);
    shop.lay(&[(10, 9), (11, 9), (12, 9), (13, 9), (14, 9), (14, 10), (14, 11)]);
    shop.lay(&[(9, 13), (9, 12), (10, 12), (11, 12), (11, 11), (11, 10), (11, 9), (11, 8), (12, 8)]);
    assert_eq!(shop.on((11, 9)).unwrap()["does"], "cross");
    shop.wait(8.0);
    // Blue goes on under it, and yellow over it
    assert!(shop.n("coins") > 0);
    assert_eq!(shop.on((11, 8)).unwrap()["has"], "yellow");
    shop.tap((11, 10));
    shop.press("take_up");
    let left = shop.on((11, 9)).unwrap();
    assert_eq!((left["does"].as_str(), whole(&left["to"])), (Some("belt"), 2));
    assert!(shop.on((9, 12)).is_none() && shop.on((12, 8)).is_none());
}

#[test]
fn the_first_counter_always_comes_back() {
    let mut shop = Shop::at_order(4, 0);
    shop.tap((14, 11));
    shop.press("lift");
    assert!(shop.on((14, 11)).is_none());
    shop.press("away");
    assert_eq!(shop.on((14, 11)).unwrap()["first"], true);
    shop.tap((14, 11));
    shop.press("lift");
    shop.tap((11, 11));
    assert_eq!(shop.on((11, 11)).unwrap()["first"], true);
    assert_eq!(shop.floor().iter().filter(|t| t["k"] == "counter").count(), 1);
}

#[test]
fn a_store_saves_up_for_later_and_land_can_be_bought() {
    let mut shop = Shop::at_order(12, 2000);
    // Blue goo into a store, and from there to the counter: nobody asks for it now, so it stays
    shop.press("tool store");
    shop.tap((12, 9));
    shop.press("done");
    shop.lay(&[(10, 9), (11, 9), (12, 9)]);
    shop.lay(&[(12, 9), (13, 9), (14, 9), (14, 10), (14, 11)]);
    shop.wait(20.0);
    assert!(whole(&shop.on((12, 9)).unwrap()["bag"]["blue"]) >= 15);
    assert!(shop.on((13, 9)).unwrap()["has"] == "");
    shop.set(json!({ "order": { "who": 1, "goods": [["blue", 9, 0]], "bonus": 10, "t": 0.0, "quick": 60.0 } }));
    let i = shop.floor().iter().position(|t| t["k"] == "store").unwrap();
    let mut floor = shop.floor();
    floor[i]["only"] = json!(["blue"]);
    shop.set(json!({ "floor": floor }));
    shop.wait(14.0);
    assert_eq!(shop.n("n"), 13);
    let coins = shop.n("coins");
    shop.tap((4, 11));
    shop.press("buy");
    assert!(shop.game.state()["plots"].as_array().unwrap().contains(&json!(1)));
    assert!(shop.n("coins") < coins && shop.on((3, 10)).unwrap()["k"] == "spring");
}

#[test]
fn kits_nobody_asked_for_are_free_machines() {
    let mut shop = Shop::at_order(22, 0);
    let mut floor = shop.floor();
    floor.push(json!({ "r": 13, "c": 11, "id": 1311, "k": "belt", "does": "belt", "from": 2, "to": 2, "has": "kit_press", "at": 0.5, "came": 2, "held": 0.0, "lacks": "" }));
    shop.set(json!({ "floor": floor }));
    shop.wait(1.0);
    assert_eq!(whole(&shop.game.state()["stock"]["press"]), 1);
    shop.press("tool press");
    shop.tap((11, 11));
    assert_eq!(shop.n("coins"), 0);
    assert_eq!(shop.on((11, 11)).unwrap()["k"], "press");
}

#[test]
fn it_can_be_played_with_keys_alone() {
    let mut shop = Shop::new();
    let tap = |game: &mut Player, key: &str| {
        game.key(key).unwrap();
        game.key_up(key);
    };
    // From where the keys begin to the blue spring
    for key in ["ArrowUp", "ArrowUp", "ArrowUp", "ArrowLeft", "ArrowLeft"] {
        tap(&mut shop.game, key);
    }
    shop.game.key(" ").unwrap();
    for key in ["ArrowDown", "ArrowDown", "ArrowDown", "ArrowDown", "ArrowRight", "ArrowRight"] {
        tap(&mut shop.game, key);
    }
    shop.game.key_up(" ");
    shop.wait(20.0);
    assert_eq!(shop.n("n"), 2);
}

#[test]
fn a_finger_on_empty_floor_looks_around_and_changes_nothing() {
    let mut shop = Shop::at_order(12, 0);
    let (floor, cz) = (shop.floor().len(), shop.game.state()["cz"].as_f64().unwrap());
    let (x, y) = shop.place((12, 11));
    shop.game.pointer(PointerPhase::Down, x, y).unwrap();
    for i in 0..10 {
        shop.game.pointer(PointerPhase::Move, x, y - 0.04 * i as f32).unwrap();
    }
    shop.game.pointer(PointerPhase::Up, x, y - 0.36).unwrap();
    assert!(shop.game.state()["cz"].as_f64().unwrap() > cz + 2.0);
    assert_eq!((shop.floor().len(), shop.game.state()["sheet"].as_str()), (floor, Some("")));
}

#[test]
fn it_goes_on_where_it_was_left_and_earns_for_a_day_at_most() {
    let mut shop = Shop::at_order(2, 0);
    let now = 1_800_000_000;
    shop.game.set_clock(now);
    shop.lay(&[(9, 13), (10, 13), (11, 13), (12, 13), (13, 13), (14, 13), (14, 12), (14, 11)]);
    shop.wait(4.5);
    let saved = shop.game.save();
    let earned = |hours: i64| {
        let mut back = open("goo-workshop", 0, 7).unwrap();
        assert!(back.restore(&saved).unwrap());
        back.set_clock(now + hours * 3600);
        back.frame(0.05).unwrap();
        let away = back.state()["away"].clone();
        if hours > 0 {
            press_spot(&mut back, "take");
            assert!(back.state()["away"].is_null());
        }
        // Everything goes on from there
        (0..500).for_each(|_| { back.frame(0.05).unwrap(); });
        assert_eq!(whole(&back.state()["n"]), 3);
        away["coins"].as_f64().unwrap_or(0.0) as i64
    };
    let (hour, day, week) = (earned(1), earned(24), earned(168));
    assert!(hour > 0 && day > hour * 20 && day == week, "{hour} {day} {week}");
    // A clock that was set back earns nothing, and stops nothing
    assert_eq!(earned(-5), 0);
}

/// Builds a busy floor and writes it down as a guide's `set`, for pictures: `cargo test ... scene -- --ignored`, with `AT` as
/// order:good,good and `OUT` as a file.
#[test]
#[ignore = "makes pictures, not a check"]
fn scene() {
    let at = std::env::var("AT").unwrap();
    let (n, goods) = at.split_once(':').unwrap();
    let mut shop = Shop::at_order(n.parse().unwrap(), 3000);
    let mut random = Random::new(std::env::var("SEED").map_or(11, |s| s.parse().unwrap()));
    for good in goods.split(',') {
        let plan = shop.plan(good, &mut random).unwrap_or_else(|| panic!("no room for {good}"));
        shop.build(&plan);
    }
    shop.wait(std::env::var("WAIT").map_or(4.0, |w| w.parse().unwrap()));
    let state = shop.game.state();
    let picked: serde_json::Map<String, Value> = ["floor", "many", "plots", "lands", "n", "order", "coins", "told"].iter().map(|k| (k.to_string(), state[*k].clone())).collect();
    std::fs::write(std::env::var("OUT").unwrap(), json!(picked).to_string()).unwrap();
}
