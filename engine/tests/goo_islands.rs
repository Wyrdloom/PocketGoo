//! Goo Islands: a bot sails, settles, builds, and lays out round trips with the same presses a player has, as far as the last
//! island made by hand and on to made ones. Careless play does clearly worse, and nothing that runs short needs money to mend.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

const NOON: i64 = 1_800_000_000;

struct Sea {
    game: Player,
    now: i64,
    seconds: f64,
    goods: Value,
}

impl Sea {
    fn new(seed: u64) -> Self {
        let mut game = open("goo-islands", 0, seed).unwrap();
        game.set_clock(NOON);
        let data: Value = serde_json::from_str(&read("goo-islands", "game.json")).unwrap();
        let mut sea = Self { game, now: NOON, seconds: 0.0, goods: data["content"]["goods"].clone() };
        sea.wait(0.05);
        sea
    }

    fn state(&self) -> Value {
        self.game.state()
    }

    fn n(&self, name: &str) -> f64 {
        self.game.state()[name].as_f64().unwrap_or_else(|| panic!("no number {name}"))
    }

    fn mode(&self) -> String {
        self.state()["mode"].as_str().unwrap().to_string()
    }

    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }

    /// Presses a spot when it's there.
    fn try_press(&mut self, id: &str) -> bool {
        let there = self.has(id);
        if there {
            press_spot(&mut self.game, id);
        }
        there
    }

    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
    }

    /// Lets time pass, and reads or closes whatever comes up.
    fn wait(&mut self, seconds: f64) {
        let mut left = seconds;
        while left > 0.0 {
            self.game.frame(0.05).unwrap();
            left -= 0.05;
            self.try_press("skip");
            if self.has("shut") && !self.has("wide") {
                self.press("shut");
            }
        }
        self.seconds += seconds;
    }

    fn put(&mut self, parts: Value) {
        self.game.act(&json!(["set", parts])).unwrap();
    }

    fn to_sea(&mut self) {
        match self.mode().as_str() {
            "land" => self.press("sail"),
            "chart" => self.press("shut"),
            _ => {}
        }
    }

    /// Picks an island on the chart, and waits until the boat is there. False when it isn't found within some time.
    fn go(&mut self, isle: usize) -> bool {
        let state = self.state();
        if state["mode"] == "land" && state["here"] == isle {
            return true;
        }
        self.to_sea();
        self.press("chart");
        if !self.has(&format!("isle {isle}")) {
            self.press("wide");
        }
        self.press(&format!("isle {isle}"));
        for _ in 0..240 {
            self.wait(0.25);
            if self.mode() == "land" {
                return self.state()["here"] == isle;
            }
        }
        let s = self.state();
        panic!("Never got to {isle}: at {} {}, bound {}, path {}, mode {}, sheet {}, pace {}", s["x"], s["z"], s["bound"], s["path"], s["mode"], s["sheet"], s["pace"]);
    }

    fn holds(&self, good: &str) -> i64 {
        self.state()["hold"][good].as_i64().unwrap_or(0)
    }

    /// Builds on the island it's on, if it can be paid.
    fn build(&mut self, plot: &str) -> bool {
        self.press(&format!("plot {plot}"));
        let before = self.n("coins");
        self.try_press("build");
        self.try_press("unplot");
        self.n("coins") < before
    }

    fn buy(&mut self, what: &str) -> bool {
        self.to_sea();
        self.press("boats");
        let before = self.n("coins");
        self.press(what);
        self.press("shut");
        self.n("coins") < before
    }

    fn route(&mut self, boat: usize, stops: &[usize]) {
        self.to_sea();
        self.press("chart");
        self.press(&format!("who {boat}"));
        self.try_press("clear");
        for stop in stops {
            if !self.has(&format!("isle {stop}")) {
                self.press("wide");
            }
            self.press(&format!("isle {stop}"));
        }
        self.press("shut");
    }

    fn settled(&self) -> usize {
        self.state()["isles"].as_array().unwrap().iter().filter(|l| l["put"] == true).count()
    }

    /// What an island would take, and what it makes, worked out from what a player can see.
    fn takes(&self, isle: &Value) -> Vec<String> {
        let mut all: Vec<String> = isle["wants"].as_array().unwrap().iter().map(|g| g.as_str().unwrap().to_string()).collect();
        let known = self.state()["known"].clone();
        all.retain(|g| known.as_array().unwrap().iter().any(|k| k == g));
        for k in 0..2 {
            let needs = self.goods[isle["makes"][k].as_str().unwrap()]["needs"].as_str().unwrap();
            if isle["shops"][k].as_i64().unwrap() > 0 && !needs.is_empty() {
                all.push(needs.to_string());
            }
        }
        all
    }

    /// The best round trip for one more boat: what its islands need that no other boat brings yet, for how far it is.
    fn best_route(&self, taken: &[Vec<usize>]) -> Vec<usize> {
        let state = self.state();
        let isles = state["isles"].as_array().unwrap();
        let live: Vec<usize> = (0..isles.len()).filter(|&i| isles[i]["put"] == true).collect();
        let takes: Vec<Vec<String>> = isles.iter().map(|l| self.takes(l)).collect();
        let place = |i: usize| (isles[i]["x"].as_f64().unwrap(), isles[i]["z"].as_f64().unwrap());
        let gives = |stops: &[usize]| {
            let mut all = Vec::new();
            for &from in stops {
                for k in 0..2 {
                    if isles[from]["shops"][k].as_i64().unwrap() == 0 {
                        continue;
                    }
                    let good = isles[from]["makes"][k].as_str().unwrap();
                    all.extend(stops.iter().filter(|&&to| to != from && takes[to].iter().any(|g| g == good)).map(|&to| (good.to_string(), to)));
                }
            }
            all
        };
        let served: Vec<(String, usize)> = taken.iter().flat_map(|r| gives(r)).collect();
        let mut best = (0.0, vec![0, 1]);
        let mut consider = |stops: Vec<usize>| {
            let mut far = 0.0;
            for k in 0..stops.len() {
                let (a, b) = (place(stops[k]), place(stops[(k + 1) % stops.len()]));
                far += (a.0 - b.0).hypot(a.1 - b.1) + 12.0;
            }
            let worth: f64 = gives(&stops).iter().map(|part| (self.goods[&part.0]["price"].as_f64().unwrap() + 8.0) / (1.0 + 4.0 * served.iter().filter(|s| *s == part).count() as f64)).sum();
            if worth / far > best.0 {
                best = (worth / far, stops);
            }
        };
        for &a in &live {
            for &b in &live {
                if a < b {
                    consider(vec![a, b]);
                }
                for &c in &live {
                    if a < b && a < c && b != c {
                        consider(vec![a, b, c]);
                    }
                }
            }
        }
        best.1
    }

    fn maker(&self, good: &str) -> Option<usize> {
        self.state()["isles"].as_array().unwrap().iter().position(|l| (0..2).any(|k| l["makes"][k] == good && l["shops"][k].as_i64().unwrap() > 0))
    }

    /// Buys what helps most, wherever it is.
    fn grow(&mut self) {
        let state = self.state();
        let (crew, settled) = (state["crew"].as_array().unwrap().len(), self.settled());
        if settled > 1 && crew < settled + 1 && crew < 12 && self.buy("up crew") {
            // Every boat gets a trip that suits what there is by now
            let mut routes: Vec<Vec<usize>> = Vec::new();
            for boat in 0..=crew {
                let stops = self.best_route(&routes);
                self.route(boat, &stops);
                routes.push(stops);
            }
        }
        let rooms = [6, 14, 20, 28, 38];
        let room = self.n("room") as usize;
        if crew > 1 && room < 5 && self.n("coins") > f64::from(rooms[room]) * 24.0 {
            self.buy("up room");
        }
        if crew > 2 && self.n("coins") > 700.0 {
            self.buy("up sails");
        }
    }

    /// What to build on the island it stands on.
    fn improve(&mut self) {
        let here = self.n("here") as usize;
        let isle = self.state()["isles"][here].clone();
        if isle["put"] != true {
            return;
        }
        if isle["shops"][1] == 0 && !self.build("shop1") {
            return;
        }
        for plot in ["hut0", "shop1", "hut1", "shop0", "jetty"] {
            let level = match plot {
                "hut0" => &isle["huts"][0],
                "hut1" => &isle["huts"][1],
                "shop0" => &isle["shops"][0],
                "shop1" => &isle["shops"][1],
                _ => &isle["jetty"],
            };
            if level.as_i64().unwrap() < 1 + self.settled() as i64 / 3 {
                self.build(plot);
            }
        }
    }

    /// Fetches what an island waits for, a hold at a time, and takes it there.
    fn supply(&mut self, isle: usize, until: f64) {
        while self.seconds < until {
            let target = self.state()["isles"][isle].clone();
            let due: Vec<(String, i64)> = target["due"].as_object().unwrap().iter().map(|(g, n)| (g.clone(), n.as_i64().unwrap())).collect();
            if due.is_empty() {
                return;
            }
            let mut got = false;
            for (good, n) in &due {
                let Some(from) = self.maker(good) else {
                    // Somebody has to build the workshop first
                    let home = self.state()["isles"].as_array().unwrap().iter().position(|l| l["put"] == true && (0..2).any(|k| l["makes"][k] == good.as_str())).unwrap();
                    self.go(home);
                    if !self.build("shop1") {
                        self.earn(home);
                    }
                    continue;
                };
                if self.holds(good) >= *n || !self.go(from) {
                    continue;
                }
                self.clear_hold(&due);
                for _ in 0..12 {
                    if self.holds(good) >= *n {
                        break;
                    }
                    let had = self.holds(good);
                    self.press(&format!("load {good}"));
                    if self.holds(good) == had {
                        // Full, or nothing there yet
                        let state = self.state();
                        let used: i64 = state["hold"].as_object().unwrap().values().map(|v| v.as_i64().unwrap()).sum();
                        if used >= [8, 14, 20, 28, 38, 50][state["room"].as_u64().unwrap() as usize] {
                            break;
                        }
                        self.wait(8.0);
                    }
                }
                // (No more than is due, so there's room for the rest)
                got |= self.holds(good) > 0;
                self.improve();
            }
            if got {
                self.go(isle);
            }
            self.grow();
        }
    }

    /// Leaves at the jetty whatever isn't due.
    fn clear_hold(&mut self, due: &[(String, i64)]) {
        let hold = self.state()["hold"].clone();
        for good in hold.as_object().unwrap().keys() {
            if !due.iter().any(|(g, _)| g == good) {
                self.try_press(&format!("leave {good}"));
            }
        }
    }

    /// Carries something by hand from here to somebody who wants it.
    fn earn(&mut self, here: usize) {
        let state = self.state();
        let isles = state["isles"].as_array().unwrap();
        for k in 0..2 {
            let good = isles[here]["makes"][k].as_str().unwrap().to_string();
            if isles[here]["shops"][k].as_i64().unwrap() == 0 {
                continue;
            }
            if let Some(to) = (0..isles.len()).find(|&i| i != here && isles[i]["put"] == true && self.takes(&isles[i]).contains(&good)) {
                self.press(&format!("load {good}"));
                self.press(&format!("load {good}"));
                self.go(to);
                self.improve();
                return;
            }
        }
        self.wait(15.0);
    }

    /// Plays well until some islands are settled, or time runs out.
    fn play(&mut self, islands: usize, until: f64) {
        self.go(0);
        let mut told = 0;
        while self.settled() < islands && self.seconds < until {
            let next = self.state()["isles"].as_array().unwrap().iter().position(|l| l["put"] != true).unwrap();
            self.supply(next, until);
            if self.settled() != told {
                told = self.settled();
                let state = self.state();
                println!("{:>5.1} min: {told} islands, {} coins, {} boats, goal {}, room {}, sails {}", self.seconds / 60.0, state["coins"], state["crew"].as_array().unwrap().len(), state["goal"], state["room"], state["sails"]);
            }
        }
    }
}

#[test]
fn a_bot_settles_every_island_made_by_hand() {
    let mut sea = Sea::new(3);
    sea.play(8, 5400.0);
    assert_eq!(sea.settled(), 8, "after {} minutes", sea.seconds / 60.0);
    // By then its boats keep every island going, though none is ever without a wish
    let state = sea.state();
    let glad = state["isles"].as_array().unwrap().iter().filter(|l| l["joy"].as_f64().unwrap() > 0.45).count();
    assert!(glad >= 5, "Only {glad} islands are doing well");
}

/// Goes anywhere, loads anything, builds whatever it can pay, and sends boats wherever.
#[test]
fn careless_play_does_clearly_worse() {
    let mut sea = Sea::new(4);
    let mut random = Random::new(4);
    while sea.seconds < 2400.0 {
        let known: Vec<usize> = sea.state()["isles"].as_array().unwrap().iter().enumerate().filter(|(_, l)| l["found"] == true).map(|(i, _)| i).collect();
        if random.below(4) == 0 {
            // Off into the fog
            let next = known.len().min(7);
            sea.go(next);
        } else {
            sea.go(known[random.below(known.len())]);
        }
        let here = sea.n("here") as usize;
        let isle = sea.state()["isles"][here].clone();
        for k in 0..2 {
            sea.try_press(&format!("load {}", isle["makes"][k].as_str().unwrap()));
        }
        if isle["put"] == true {
            sea.build(["shop0", "shop1", "hut0", "hut1", "jetty"][random.below(5)]);
        }
        let crew = sea.state()["crew"].as_array().unwrap().len();
        sea.buy(["up crew", "up sails", "up room", "up lamp"][random.below(4)]);
        if crew > 0 {
            let live: Vec<usize> = known.into_iter().filter(|&i| sea.state()["isles"][i]["put"] == true).collect();
            let stops: Vec<usize> = (0..2).map(|_| live[random.below(live.len())]).collect();
            sea.route(random.below(crew), &stops);
        }
        sea.wait(3.0);
    }
    println!("careless: {} islands", sea.settled());
    assert!(sea.settled() <= 5, "It settled {} islands", sea.settled());
}

/// With no coins, no boats at work, and nothing in any crate, an hour of nothing but sailing by hand still mends it.
#[test]
fn a_shortage_can_be_mended_without_money() {
    let mut sea = Sea::new(5);
    sea.play(4, 3600.0);
    let mut state = sea.state();
    for isle in state["isles"].as_array_mut().unwrap() {
        isle["stock"] = json!({});
        isle["pantry"] = json!({});
        isle["joy"] = json!(0.0);
    }
    for boat in state["crew"].as_array_mut().unwrap() {
        boat["stops"] = json!([]);
        boat["way"] = json!([]);
        boat["load"] = json!({});
    }
    sea.to_sea();
    sea.put(json!({ "coins": 0, "hold": {}, "isles": state["isles"], "crew": state["crew"] }));
    sea.wait(60.0);
    let isles = sea.state()["isles"].clone();
    for l in isles.as_array().unwrap().iter().filter(|l| l["put"] == true) {
        for k in 0..2 {
            if l["shops"][k].as_i64().unwrap() > 0 {
                assert!(l["stock"][l["makes"][k].as_str().unwrap()].as_f64().unwrap() > 0.5, "{} makes nothing", l["name"]);
            }
        }
    }
    sea.go(0);
    sea.press("load fruit");
    let before = sea.n("coins");
    sea.go(1);
    assert!(sea.n("coins") > before, "Carrying fruit by hand pays");
    let until = sea.seconds + 1800.0;
    sea.play(5, until);
    assert!(sea.settled() >= 5, "It never got going again");
}

/// After the Great Light, more islands turn up two at a time, each one a place that can be reached, settled, and traded with.
#[test]
fn islands_go_on_without_end() {
    let mut sea = Sea::new(6);
    let mut state = sea.state();
    for (i, isle) in state["isles"].as_array_mut().unwrap().iter_mut().enumerate() {
        isle["found"] = json!(true);
        isle["put"] = json!(true);
        isle["shops"] = json!([1, 1]);
        isle["huts"] = json!([1, 0]);
        isle["due"] = if i == 7 { json!({ "star": 1 }) } else { json!({}) };
        isle["pride"] = json!(if i == 7 { 1 } else { 0 });
    }
    let known: Vec<&String> = sea.goods.as_object().unwrap().keys().collect();
    let known = json!(known);
    sea.put(json!({ "isles": state["isles"], "known": known, "hold": { "star": 1 } }));
    assert_eq!(sea.state()["isles"].as_array().unwrap().len(), 8);
    sea.go(7);
    sea.wait(0.1);
    assert_eq!(sea.state()["isles"].as_array().unwrap().len(), 10, "Lighting the Great Light shows two more");
    for n in 8..34 {
        let isles = sea.state()["isles"].clone();
        let isle = isles[n].clone();
        let (makes, due) = (isle["makes"].as_array().unwrap(), isle["due"].as_object().unwrap());
        assert_ne!(makes[0], makes[1]);
        assert_eq!(due.len(), 3);
        for good in due.keys() {
            assert!((0..n).any(|i| isles[i]["makes"].as_array().unwrap().iter().any(|m| m == good.as_str())), "{good} comes from nowhere");
        }
        for other in 0..n {
            let far = (isles[other]["x"].as_f64().unwrap() - isle["x"].as_f64().unwrap()).hypot(isles[other]["z"].as_f64().unwrap() - isle["z"].as_f64().unwrap());
            assert!(far > 30.0, "{} is {far} from {}", isle["name"], isles[other]["name"]);
        }
        sea.to_sea();
        sea.put(json!({ "hold": due, "x": isle["x"].as_f64().unwrap() + 20.0, "z": isle["z"].as_f64().unwrap() + 20.0 }));
        assert!(sea.go(n));
        sea.wait(0.1);
        assert_eq!(sea.settled(), n + 1, "{} didn't settle", isle["name"]);
    }
    sea.game.items(true).unwrap();
    // (What a moment costs with this many: `cargo test --release -- --nocapture without_end`)
    let state = sea.state();
    let crew: Vec<Value> = (0..12).map(|k| json!({ "stops": [k, k + 1, k + 9], "at": 0, "way": [], "long": 0.0, "gone": 0.0, "wait": 0.0, "load": {}, "x": state["x"], "z": state["z"], "turn": 0.0 })).collect();
    sea.to_sea();
    sea.put(json!({ "crew": crew }));
    let began = std::time::Instant::now();
    for _ in 0..1000 {
        sea.game.frame(0.05).unwrap();
    }
    let moved = began.elapsed();
    let began = std::time::Instant::now();
    for _ in 0..200 {
        sea.game.items(true).unwrap();
    }
    println!("{moved:?} for 1000 moments, {:?} for 1000 drawings", began.elapsed() * 5);
}

#[test]
fn being_away_pays_for_a_day_at_most_and_only_once() {
    let mut sea = Sea::new(7);
    sea.wait(0.1);
    let mut earned = |hours: i64| {
        sea.now += hours * 3600;
        sea.game.set_clock(sea.now);
        let before = sea.n("coins");
        sea.wait(0.05);
        sea.try_press("take");
        sea.n("coins") - before
    };
    let (eight, day, week, back, again) = (earned(8), earned(24), earned(168), earned(-300), earned(0));
    assert!(eight > 0.0 && day > eight * 2.0 && week == day, "{eight} {day} {week}");
    assert_eq!((back, again), (0.0, 0.0), "Setting the clock back pays nothing");
}

/// Sliding a thumb steers, a tap on the water or on an island sails there, and none of it needs a finger held down.
#[test]
fn a_boat_goes_where_its_told() {
    let mut sea = Sea::new(8);
    let place = |sea: &Sea| (sea.n("x"), sea.n("z"));
    sea.game.pointer(PointerPhase::Down, 0.5, 1.1).unwrap();
    sea.game.pointer(PointerPhase::Move, 0.65, 1.1).unwrap();
    let from = place(&sea);
    sea.wait(2.0);
    sea.game.pointer(PointerPhase::Up, 0.65, 1.1).unwrap();
    assert!(place(&sea).0 > from.0 + 3.0, "Sliding right went from {from:?} to {:?}", place(&sea));
    // A tap behind the boat
    sea.wait(3.0);
    let from = place(&sea);
    press(&mut sea.game, 0.5, 1.45);
    assert_eq!(sea.state()["path"].as_array().unwrap().len(), 1);
    sea.wait(0.5);
    press(&mut sea.game, 0.3, 0.75);
    sea.wait(3.0);
    assert!((place(&sea).0 - from.0).hypot(place(&sea).1 - from.1) > 3.0);
    // Puddle Cay, right ahead
    let mut sea = Sea::new(8);
    sea.put(json!({ "x": 0.0, "z": 26.0, "head": 0.0, "yaw": 0.0 }));
    press(&mut sea.game, 0.5, 0.52);
    assert_eq!(sea.n("bound"), 0.0);
    sea.wait(8.0);
    assert_eq!(sea.mode(), "land");
    // The same with keys only
    let key = |sea: &mut Sea, key: &str| {
        sea.game.key(key).unwrap();
        sea.game.key_up(key);
    };
    key(&mut sea, "Enter");
    assert!(sea.holds("fruit") > 0, "Enter takes the first thing there, the crates");
    key(&mut sea, "e");
    assert_eq!(sea.mode(), "sea");
    let from = place(&sea);
    sea.game.key("ArrowRight").unwrap();
    sea.wait(2.0);
    sea.game.key_up("ArrowRight");
    assert!((place(&sea).0 - from.0).hypot(place(&sea).1 - from.1) > 2.0);
    key(&mut sea, "c");
    assert_eq!(sea.mode(), "chart");
    key(&mut sea, "Backspace");
    key(&mut sea, "g");
    assert!(!sea.state()["path"].as_array().unwrap().is_empty());
}

/// A boat brings what its stops want, never more than is there, and what it carries survives saving.
#[test]
fn a_round_trip_trades_by_itself() {
    let mut sea = Sea::new(9);
    sea.play(2, 600.0);
    sea.put(json!({ "coins": 5000, "crew": [] }));
    sea.buy("up crew");
    sea.route(0, &[0, 1]);
    let before = sea.n("coins");
    sea.wait(90.0);
    assert!(sea.n("coins") > before, "Nothing was paid");
    let fruit = sea.state()["isles"][1]["pantry"]["fruit"].as_f64().unwrap();
    assert!(fruit > 0.0);
    let saved = sea.game.save();
    let mut again = open("goo-islands", 0, 9).unwrap();
    again.set_clock(sea.now);
    assert!(again.restore(&saved).unwrap());
    assert!(again.state() == sea.state(), "It came back changed");
    let coins = again.state()["coins"].as_f64().unwrap();
    for _ in 0..2400 {
        again.frame(0.05).unwrap();
    }
    assert!(again.state()["coins"].as_f64().unwrap() > coins);
    // Taking its stops away stops it, and loses nothing
    sea.to_sea();
    sea.press("chart");
    sea.press("who 0");
    sea.press("clear");
    assert_eq!(sea.state()["crew"][0]["stops"], json!([]));
}

/// Somebody met at sea rides along to another island and pays there, a wind blows for a while, and an odd thing gets its mark.
#[test]
fn goos_met_at_sea_ride_along_and_help() {
    let met = |id: &str, button: &str| {
        let mut sea = Sea::new(4);
        while sea.game.spots().iter().any(|s| s.id == "skip") { sea.press("skip"); }
        let mut isles = sea.state()["isles"].clone();
        for i in 0..3 { (isles[i]["put"], isles[i]["found"], isles[i]["due"], isles[i]["shops"]) = (json!(true), json!(true), json!({}), json!([1, 0])); }
        let data: Value = serde_json::from_str(&read("goo-islands", "game.json")).unwrap();
        let n = data["content"]["callers"].as_array().unwrap().iter().position(|c| c["id"] == id).unwrap();
        sea.put(json!({ "coins": 500, "goal": 7, "isles": isles, "x": 12.0, "z": 3.0, "caller": { "n": n, "open": true, "on": 0 } }));
        sea.press(button);
        sea
    };
    let mut sea = met("drift", "answer 0");
    let ride = sea.state()["ride"].clone();
    let had = sea.n("coins");
    sea.press("rider");
    for _ in 0..240 {
        if sea.state()["mode"] == "land" { break; }
        sea.wait(0.5);
    }
    assert_eq!((&sea.state()["here"], &sea.state()["ride"]), (&ride["to"], &json!(null)));
    assert!(sea.n("coins") >= had + ride["pay"].as_f64().unwrap());

    let mut sea = met("gale", "answer 0");
    assert!(sea.n("gust") > 0.0);
    sea.wait(sea.n("gust") + 1.0);
    assert!(sea.n("gust") <= 0.0);

    let sea = met("maps", "answer 0");
    assert_eq!(sea.state()["finds"].as_array().unwrap().iter().filter(|f| f["seen"] == true).count(), 1);
}

/// Past the last goal, each new island brings a wish: something an island can be brought, built, or found, and it pays once.
#[test]
fn goos_have_wishes_past_the_last_goal() {
    let mut sea = Sea::new(6);
    let mut isles = sea.state()["isles"].clone();
    for isle in isles.as_array_mut().unwrap() {
        (isle["found"], isle["put"], isle["due"], isle["pride"]) = (json!(true), json!(true), json!({}), json!(2));
        (isle["shops"], isle["huts"]) = (json!([1, 1]), json!([2, 1]));
    }
    let known: Vec<&String> = sea.goods.as_object().unwrap().keys().collect();
    let known = json!(known);
    let goals = open("goo-islands", 0, 1).unwrap().state()["isles"].as_array().unwrap().len();
    assert_eq!(goals, 8);
    // (A ninth island that's settled)
    let mut ninth = isles[3].clone();
    (ninth["name"], ninth["x"], ninth["z"]) = (json!("Test Rock"), json!(60.0), json!(40.0));
    isles.as_array_mut().unwrap().push(ninth);
    let mut kinds = std::collections::BTreeSet::new();
    let mut last = String::new();
    for _ in 0..24 {
        sea.put(json!({ "isles": isles, "known": known, "goal": 99, "wish": null, "wish_at": 8, "coins": 1000, "hold": {}, "caller": null, "aim": null }));
        for _ in 0..200 { sea.wait(0.1); if !sea.state()["wish"].is_null() { break; } }
        let wish = sea.state()["wish"].clone();
        let what = wish["what"].as_str().expect("a wish").to_string();
        assert_ne!(what, last);
        kinds.insert(what.clone());
        last = what.clone();
        if what == "bring" && !kinds.contains("brought") {
            kinds.insert("brought".into());
            let i = wish["i"].as_u64().unwrap() as usize;
            let had = sea.state()["coins"].as_i64().unwrap();
            let mut hold = json!({});
            hold[wish["g"].as_str().unwrap()] = wish["n"].clone();
            sea.to_sea();
            sea.put(json!({ "hold": hold, "x": isles[i]["x"].as_f64().unwrap() + 12.0, "z": isles[i]["z"].as_f64().unwrap() + 12.0 }));
            assert!(sea.go(i));
            for _ in 0..200 { sea.wait(0.1); if sea.state()["wish"].is_null() { break; } }
            assert!(sea.state()["wish"].is_null(), "{wish} was brought");
            assert!(sea.state()["coins"].as_i64().unwrap() >= had + wish["pay"].as_i64().unwrap());
            sea.wait(8.0);
            assert!(sea.state()["wish"].is_null(), "The next wish waits for the next island");
            sea.to_sea();
        }
    }
    assert!(kinds.len() >= 5, "{kinds:?}");
}
