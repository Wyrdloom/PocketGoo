//! Goo Park: a bot runs the park with the same presses a player has.

mod common;
use common::*;
use fabric_engine_web::Player;
use serde_json::{Value, json};

const NOON: i64 = 1_800_000_000;

struct Park {
    game: Player,
    seconds: f64,
}

/// Numbers that are different each time but the same in every run.
struct Dice(u64);
impl Dice {
    fn roll(&mut self, n: usize) -> usize {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 33) as usize) % n
    }
}

impl Park {
    fn new(seed: u64) -> Self {
        let mut game = open("goo-park", 0, seed).unwrap();
        game.set_clock(NOON);
        let mut park = Self { game, seconds: 0.0 };
        park.wait(1.0);
        park
    }
    fn get(&self, name: &str) -> Value {
        self.game.state()[name].clone()
    }
    fn n(&self, name: &str) -> f64 {
        self.get(name).as_f64().unwrap_or_else(|| panic!("no number {name}"))
    }
    fn set(&mut self, what: Value) {
        self.game.act(&json!(["set", what])).unwrap();
    }
    fn wait(&mut self, seconds: f64) {
        for _ in 0..(seconds / 0.1).round() as usize {
            self.game.frame(0.1).unwrap();
            self.hush();
        }
        self.seconds += seconds;
    }
    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }
    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
    }
    fn hush(&mut self) {
        while self.has("skip") {
            self.press("skip");
        }
    }
    fn close(&mut self) {
        for id in ["close", "ready"] {
            if self.has(id) {
                self.press(id);
            }
        }
    }
    fn edited(&self) -> Value {
        let state = self.game.state();
        let id = &state["edit"]["id"];
        state["places"].as_array().unwrap().iter().find(|p| p["id"] == *id).unwrap().clone()
    }
    /// Opens a lot and begins a ride there, or goes on with the one it has.
    fn lot(&mut self, lot: u64, kind: &str) {
        self.close();
        self.press("rides");
        for _ in 0..3 {
            if self.get("lot") == lot {
                break;
            }
            self.press("after");
        }
        if self.has("change") { self.press("change") } else { self.press(&format!("new {kind}")) }
    }
    fn lay(&mut self, code: &str) -> bool {
        code.chars().all(|c| {
            let ok = self.get("edit")["can"][c.to_string()] == "";
            if ok {
                self.press(&format!("add {c}"));
            }
            ok
        })
    }
}

/// A track made by somebody who climbs first and then picks at random from what can go next.
fn wild(park: &mut Park, dice: &mut Dice, slide: bool, most: usize) -> String {
    let mut code = String::new();
    let mut climb = if slide { 0 } else { 3 + dice.roll(3) };
    while code.len() < most {
        let can = park.get("edit")["can"].clone();
        let mut from: Vec<char> = if climb > 0 { climb -= 1; vec!['u'] } else { "ssllrrdddduooffbwx".chars().collect() };
        from.retain(|c| can[c.to_string()] == "");
        if from.is_empty() { climb = 0; if park.get("edit")["can"].as_object().unwrap().values().all(|v| v != "") { break; } continue; }
        let c = from[dice.roll(from.len())];
        park.press(&format!("add {c}"));
        code.push(c);
        if park.get("edit")["stop"] != Value::Null { break; }
    }
    code
}

/* ---- Running a park ---- */

fn content(name: &str) -> Value {
    serde_json::from_str::<Value>(&read("goo-park", "game.json")).unwrap()["content"][name].clone()
}

impl Park {
    /// Moves the frame to a square with the arrow keys, and presses Enter there.
    fn key_to(&mut self, x: i64, z: i64) {
        self.game.key("ArrowDown").unwrap();
        self.game.key_up("ArrowDown");
        for _ in 0..80 {
            let cur = self.get("cur");
            let (dx, dz) = (x - cur[0].as_i64().unwrap(), z - cur[1].as_i64().unwrap());
            let key = if dx > 0 { "ArrowRight" } else if dx < 0 { "ArrowLeft" } else if dz > 0 { "ArrowDown" } else if dz < 0 { "ArrowUp" } else { break };
            self.game.key(key).unwrap();
            self.game.key_up(key);
        }
        self.game.key("Enter").unwrap();
        self.game.key_up("Enter");
    }
    fn count(&self, kind: &str) -> usize {
        self.get("places").as_array().unwrap().iter().filter(|p| p["k"] == kind).count()
    }
    fn price(&self, kind: &str) -> f64 {
        let about = content(kind);
        let (cost, n) = (about["cost"].as_f64().unwrap(), self.count(kind) as f64);
        if kind == "path" { cost } else if about["sort"] == "ride" || about["sort"] == "shop" { cost * (1.0 + n * 0.25) + 5.0 } else { cost + (n / 3.0).floor() }
    }
    /// A square to put something on: beside a path that's there, on land that's open.
    fn room(&self, kind: &str, dice: &mut Dice, careful: bool) -> Option<(i64, i64)> {
        let about = content(kind);
        let (w, d) = (about["w"].as_i64().unwrap(), about["d"].as_i64().unwrap());
        let (rows, star) = (self.get("rows"), self.n("star"));
        let path = |x: i64, z: i64| (0..8).contains(&z) && (0..48).contains(&x) && rows[z as usize].as_str().unwrap().as_bytes()[x as usize] == b'.';
        let places = self.get("places");
        let taken = |x: i64, z: i64| places.as_array().unwrap().iter().any(|p| { let n = |k: &str| p[k].as_i64().unwrap(); x >= n("x") && x < n("x") + n("w") && z >= n("z") && z < n("z") + n("d") });
        let (low, high) = (if star > 3.0 { 0 } else { 16 }, if star > 1.0 { 48 } else { 32 });
        let mut all = Vec::new();
        for z in 0..=8 - d {
            for x in low..=high - w {
                let free = (0..w).all(|i| (0..d).all(|j| !path(x + i, z + j) && !taken(x + i, z + j)));
                let beside = (0..w).any(|i| path(x + i, z - 1) || path(x + i, z + d)) || (0..d).any(|j| path(x - 1, z + j) || path(x + w, z + j));
                // (A careful player keeps the streets clear, for more path)
                let street = careful && (0..d).any(|j| z + j == 0 || z + j == 4);
                if free && !street && (beside || !careful) { all.push((((x - 24).abs() + z * 2) as i64, x, z)); }
            }
        }
        // (A careful player keeps to the middle. The tool puts a wide thing around the square that's tapped)
        all.sort();
        let at = if careful && about["sort"] == "deco" { *all.last()? } else if careful { *all.first()? } else { *all.get(dice.roll(all.len().max(1)))? };
        Some((at.1 + (w - 1) / 2, at.2 + (d - 1) / 2))
    }
    fn put(&mut self, kind: &str, dice: &mut Dice, careful: bool) -> bool {
        if self.n("coins") < self.price(kind) { return false; }
        let Some((x, z)) = self.room(kind, dice, careful) else { return false };
        self.close();
        let before = self.count(kind);
        self.press("build");
        self.press(&format!("make {kind}"));
        self.key_to(x, z);
        self.close();
        self.count(kind) > before
    }
    /// Lays the squares of a street that aren't there yet, from the middle out.
    fn street(&mut self, z: i64, low: i64, high: i64) {
        let rows = self.get("rows");
        let mut all: Vec<i64> = (low..=high).filter(|x| rows[z as usize].as_str().unwrap().as_bytes()[*x as usize] != b'.').collect();
        if all.is_empty() || self.n("coins") < 150.0 + all.len() as f64 * 4.0 { return; }
        all.sort_by_key(|x| (x - 24).abs());
        self.close();
        self.press("build");
        self.press("make path");
        for x in all { self.key_to(x, z); }
        self.close();
    }
    fn mend(&mut self) {
        let broken: Vec<(i64, i64)> = self.get("places").as_array().unwrap().iter().filter(|p| p["st"] == "broken").map(|p| (p["x"].as_i64().unwrap() + 1, p["z"].as_i64().unwrap())).collect();
        for (x, z) in broken {
            self.close();
            self.key_to(x, z.max(-1));
        }
    }
    /// Builds on a lot with one of the game's own plans, or the pieces given, and opens it.
    fn coaster(&mut self, lot: u64, kind: &str, code: &str) -> bool {
        self.lot(lot, kind);
        while self.edited()["code"] != "" { self.press("off"); }
        if code.is_empty() { self.press("plan") } else if !self.lay(code) { self.press("done"); return false; }
        if self.edited()["code"] == "" { self.press("done"); return false; }
        self.press("join");
        let open = self.edited()["open"] == true;
        self.press("done");
        self.close();
        open
    }
    fn say(&self) -> String {
        let s = self.game.state();
        format!("{:>5.0}s day {} star {} goal {} coins {} avg {:.0} earned {} here {} all {} mood {:.0}", self.seconds, s["day"], s["star"], s["goal"], s["coins"], s["avg"].as_f64().unwrap(), s["earned"], s["folk"].as_array().unwrap().len(), s["all"], s["mood"].as_f64().unwrap())
    }
}

/// One look at the park, and what's worth doing.
fn play(park: &mut Park, dice: &mut Dice, careful: bool) {
    let star = park.n("star") as i64;
    let goals = content("goals");
    let goal = goals.get(park.n("goal") as usize).cloned().unwrap_or(json!({ "what": "" }));
    let coins = park.n("coins");
    if !careful {
        let kinds: Vec<String> = content("kinds").as_array().unwrap().iter().map(|k| k.as_str().unwrap().to_string()).filter(|k| content(k)["star"].as_i64().unwrap() <= star).collect();
        let kind = kinds[dice.roll(kinds.len())].clone();
        park.put(&kind, dice, false);
        return;
    }
    park.mend();
    if star >= 1 { park.street(4, 17, 30); }
    if star >= 2 { park.street(4, 31, 46); park.street(0, 30, 46); }
    if star >= 4 { park.street(4, 1, 16); park.street(0, 1, 17); }
    let what = goal["what"].as_str().unwrap();
    let kind = goal["k"].as_str().unwrap_or("");
    match what {
        "open" | "slide" | "part" | "thrill" | "scare" => {
            let lots = park.get("lots");
            let free = [1_u64, 2, 0].into_iter().find(|n| lots[*n as usize] == 0 && [4, 0, 2][*n as usize] <= star);
            let on = if what == "slide" || (what == "open" && park.count("slide") == 0 && star >= 2) { "slide" } else { "coaster" };
            let id = park.get("places").as_array().unwrap().iter().find(|p| p["k"] == on).map(|p| (p["x"].as_u64().unwrap() / 16, p["paid"].as_f64().unwrap()));
            let least = [230.0, 520.0, 700.0, 1300.0, 1700.0, 1700.0][star as usize];
            let (lot, back) = match (what, free, id) { ("open" | "slide", Some(lot), _) => (lot, 0.0), (_, _, Some((lot, paid))) => (lot, paid), (_, Some(lot), _) => (lot, 0.0), _ => return };
            if coins + back >= least { park.coaster(lot, on, ""); }
            else { park.put(["flowers", "bench", "tree"][dice.roll(3)], dice, true); }
        }
        "rode" => { park.close(); park.press("rides"); park.press("ride"); park.wait(1.0); while park.get("trip") != Value::Null { park.wait(1.0); } park.press("on"); park.close(); }
        "have" => { park.put(kind, dice, true); }
        "crew" => { park.close(); park.press("help"); if coins >= 90.0 { park.press("hire sweep"); } park.close(); }
        _ => {
            // Whatever makes the park better: what goos missed, then rides, then pretty things
            if star >= 2 && !park.get("crew").as_array().unwrap().iter().any(|c| c["k"] == "mend") && coins > 160.0 { park.press("help"); park.press("hire mend"); park.close(); return; }
            let missed = park.get("missed");
            for (wish, kind, from) in [("food", "buns", 0), ("drink", "slush", 1), ("rest", "bench", 0)] {
                if missed[wish].as_i64().unwrap() > 2 && star >= from && park.count(kind) < 4 && park.put(kind, dice, true) { return; }
            }
            let next = [("round", 0, 1), ("cups", 1, 1), ("buns", 0, 1), ("slush", 1, 1), ("bench", 0, 3), ("wheel", 2, 1), ("balloons", 2, 1), ("plop", 3, 1), ("ice", 3, 1), ("fountain", 2, 3), ("flowers", 0, 14), ("bench", 0, 6), ("cups", 1, 2), ("round", 0, 2), ("wheel", 2, 2), ("plop", 3, 2)];
            for (kind, from, most) in next {
                if star >= from && park.count(kind) < most { park.put(kind, dice, true); return; }
            }
        }
    }
}

fn run(seed: u64, careful: bool, looks: usize) -> Park {
    let mut park = Park::new(seed);
    let mut dice = Dice(seed);
    park.press("fast");
    if !careful {
        park.lot(1, "coaster");
        wild(&mut park, &mut dice, false, 9);
        if park.edited()["code"].as_str().unwrap().len() > 2 { park.press("join"); }
        park.press("done");
        park.close();
    }
    for _ in 0..looks {
        play(&mut park, &mut dice, careful);
        park.wait(4.0);
        if park.n("star") >= 5.0 { break; }
    }
    park
}

/// Where the car would stop on the track being built.
fn stuck_at(park: &Park) -> Value {
    park.get("edit")["stop"].clone()
}

/// A park with plenty of coins and every star, to try things out in.
fn rich(seed: u64, star: u64) -> Park {
    let mut park = Park::new(seed);
    park.set(json!({ "coins": 90000, "star": star, "told": ["start", "star1", "star2", "star3", "star4", "star5"] }));
    park
}

#[test]
fn a_careful_player_earns_every_star_and_a_careless_one_does_worse() {
    let careful = run(3, true, 260);
    println!("careful  {}", careful.say());
    assert_eq!(careful.n("star"), 5.0);
    let looks = (careful.seconds / 4.0) as usize;
    let careless = run(3, false, looks.min(110));
    println!("careless {}", careless.say());
    assert!(careless.n("star") < 3.0);
    // (And it goes on after the last star, with goals that never end)
    assert!(careful.n("avg") > careless.n("avg") * 2.0);
    assert!(careless.n("coins") >= 0.0);
}

#[test]
fn any_track_can_be_joined() {
    let mut dice = Dice(11);
    for n in 0..36 {
        let slide = n % 3 == 0;
        let mut park = rich(n, [2, 3, 5][n as usize / 3 % 3]);
        park.lot(1, if slide { "slide" } else { "coaster" });
        let most = 4 + dice.roll(14);
        wild(&mut park, &mut dice, slide, most);
        // Whatever was too slow is taken off, as the mark says, and other pieces go on
        for _ in 0..40 {
            if stuck_at(&park) != Value::Null { park.press("off"); continue; }
            if park.edited()["code"].as_str().unwrap().len() > 2 { break; }
            let first = dice.roll(4);
            if !(0..4).any(|i| park.lay(["l", "d", "s", "r"][(first + i) % 4])) && !park.lay("u") { park.press("off"); }
        }
        park.press("join");
        let ride = park.edited();
        let code = ride["code"].as_str().unwrap().to_string();
        assert!(code.ends_with(|c: char| c.is_ascii_uppercase()), "{code} isn't joined");
        // What's joined comes all the way around, or shows where the car stops and can be changed
        if ride["open"] == true {
            assert!(ride["run"]["thrill"].as_f64().unwrap() > 0.5, "{code}");
        } else {
            assert_ne!(stuck_at(&park), Value::Null, "{code}");
            park.press("off");
            assert!(park.edited()["code"].as_str().unwrap().len() < code.len());
        }
    }
}

#[test]
fn a_hill_can_be_too_high() {
    let mut park = rich(1, 5);
    park.lot(1, "coaster");
    // Down a little, then up higher than it came from
    assert!(park.lay("uuslllduu"));
    assert_ne!(stuck_at(&park), Value::Null);
    let high = park.edited()["paid"].as_f64().unwrap();
    park.press("off");
    park.press("off");
    assert_eq!(stuck_at(&park), Value::Null);
    assert!(park.edited()["paid"].as_f64().unwrap() < high);
    park.press("join");
    assert_eq!(park.edited()["open"], true);
}

#[test]
fn every_plan_works_at_its_star() {
    for (kind, plans) in content("plans").as_object().unwrap() {
        for plan in plans.as_array().unwrap() {
            let mut park = rich(2, plan["star"].as_u64().unwrap());
            park.lot(1, kind);
            assert!(park.lay(plan["code"].as_str().unwrap()), "{plan} can't be laid: {}", park.edited()["code"]);
            park.press("join");
            let ride = park.edited();
            println!("{kind} {} thrill {} scare {}", ride["code"], ride["run"]["thrill"], ride["run"]["scare"]);
            assert_eq!(ride["open"], true, "{plan}");
            assert_eq!(ride["run"]["rough"], false, "{plan}");
        }
    }
}

#[test]
fn a_ride_ends_and_a_player_can_look_from_beside_it() {
    let mut park = rich(4, 1);
    assert!(park.coaster(1, "coaster", ""));
    park.press("rides");
    park.press("ride");
    park.wait(3.0);
    park.press("beside");
    assert_eq!(park.get("trip")["beside"], true);
    for _ in 0..90 {
        if park.get("trip") == Value::Null { break; }
        park.wait(1.0);
        park.game.items(false).unwrap();
    }
    assert_eq!(park.get("trip"), Value::Null);
    park.press("on");
    assert_eq!(park.n("rode"), 1.0);
}

#[test]
fn a_broken_ride_and_no_coins_never_leave_anyone_stuck() {
    let mut park = Park::new(5);
    assert!(park.coaster(1, "coaster", ""));
    // Every coin is gone, and the only ride has stopped
    let mut places = park.get("places");
    for p in places.as_array_mut().unwrap() {
        if p["k"] == "coaster" { p["st"] = json!("broken"); }
    }
    park.set(json!({ "coins": 0, "places": places }));
    park.wait(20.0);
    assert!(park.game.state()["places"].as_array().unwrap().iter().any(|p| p["st"] == "broken"));
    park.mend();
    park.press("fast");
    park.wait(60.0);
    assert!(park.n("coins") > 60.0, "only {} coins", park.n("coins"));
    // What was paid for something comes back
    let paid = park.get("places").as_array().unwrap().iter().find(|p| p["k"] == "coaster").unwrap()["paid"].as_f64().unwrap();
    park.close();
    park.press("rides");
    let before = park.n("coins");
    park.press("scrap");
    if park.has("scrap") { park.press("scrap"); }
    assert_eq!(park.count("coaster"), 0);
    assert!(park.n("coins") >= before + paid);
}

#[test]
fn only_keys_can_build_open_and_ride_a_coaster() {
    let mut park = Park::new(6);
    for _ in 0..6 { park.game.key("ArrowUp").unwrap(); park.game.key_up("ArrowUp"); }
    park.game.key("Enter").unwrap();
    // (Tab and Enter press a choice on a sheet, in the page)
    park.press("new coaster");
    for k in ["ArrowUp", "ArrowUp", "ArrowUp", "Enter", "ArrowLeft", "ArrowLeft", "ArrowLeft", "ArrowLeft", "ArrowDown", "j"] {
        park.game.key(k).unwrap();
        park.game.key_up(k);
    }
    assert_eq!(park.edited()["open"], true);
    park.game.key("Enter").unwrap();
    assert_ne!(park.get("trip"), Value::Null);
    park.game.key("Escape").unwrap();
    assert_eq!(park.get("trip"), Value::Null);
}

#[test]
fn a_shop_can_be_made_better_three_times_and_then_earns_more() {
    let mut dice = Dice(5);
    let mut park = rich(4, 3);
    assert!(park.put("buns", &mut dice, true));
    // (As a park saved before shops could be made better has them, without a level)
    let shop = |park: &Park| park.get("places").as_array().unwrap().iter().find(|p| p["k"] == "buns").unwrap().clone();
    assert!(shop(&park)["lv"].is_null());
    let id = shop(&park)["id"].clone();
    park.close();
    park.set(json!({ "sheet": "thing", "pick": id }));
    for level in 1..=3 {
        let (coins, paid) = (park.n("coins"), shop(&park)["paid"].as_f64().unwrap());
        park.press("better");
        assert_eq!(shop(&park)["lv"], level);
        // What it cost comes back when it's taken away
        assert_eq!(coins - park.n("coins"), shop(&park)["paid"].as_f64().unwrap() - paid);
        assert!(park.n("coins") < coins);
    }
    let coins = park.n("coins");
    park.press("better");
    assert_eq!(shop(&park)["lv"], 3);
    assert_eq!(park.n("coins"), coins);
    // Nobody can buy what they can't pay for
    park.set(json!({ "coins": 0, "places": park.get("places").as_array().unwrap().iter().cloned().map(|mut p| { if p["k"] == "buns" { p["lv"] = json!(1); } p }).collect::<Vec<_>>() }));
    park.press("better");
    assert_eq!(shop(&park)["lv"], 1);
}

#[test]
fn a_saved_park_opens_and_goes_on_the_same() {
    let mut park = Park::new(8);
    assert!(park.coaster(1, "coaster", ""));
    park.wait(20.0);
    let saved = park.game.save();
    let mut again = open("goo-park", 0, 8).unwrap();
    again.set_clock(NOON);
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), park.game.state());
    for _ in 0..400 {
        park.game.frame(0.05).unwrap();
        again.frame(0.05).unwrap();
    }
    assert_eq!(again.state(), park.game.state());
}

#[test]
fn time_away_earns_for_one_day_at_most() {
    let mut park = Park::new(9);
    park.set(json!({ "avg": 500.0 }));
    park.wait(0.2);
    let saved = park.game.save();
    let back = |hours: i64| {
        let mut game = open("goo-park", 0, 9).unwrap();
        game.set_clock(NOON + hours * 3600);
        assert!(game.restore(&saved).unwrap());
        game.frame(0.05).unwrap();
        game.state()["away"]["coins"].as_f64().unwrap_or(0.0)
    };
    assert!(back(2) > 0.0);
    assert!(back(10) > back(2) * 4.0);
    assert_eq!(back(24), back(24 * 30));
    // A clock that was set back gives nothing, and takes nothing
    assert_eq!(back(-5), 0.0);
}

#[test]
fn a_park_full_of_everything_can_still_be_drawn() {
    let mut park = rich(12, 5);
    for (lot, code) in [(1, "uuuulllluddsollld"), (2, "uuuullllddsxs"), (0, "uuuulllluddsollld")] {
        assert!(park.coaster(lot, "coaster", code));
    }
    for z in [0, 4] { park.street(z, 1, 46); }
    let mut dice = Dice(4);
    for kind in ["wheel", "plop", "round", "cups", "buns", "slush", "balloons", "ice", "flowers", "bench", "fountain", "lamp", "tree"] {
        for _ in 0..if content(kind)["w"].as_i64().unwrap() > 1 { 4 } else { 9 } {
            park.set(json!({ "coins": 90000 }));
            park.put(kind, &mut dice, true);
        }
    }
    park.press("fast");
    park.wait(45.0);
    for (x, far, t) in [(8.0, true, 12.0), (24.0, true, 12.0), (40.0, false, 20.8)] {
        park.set(json!({ "cx": x, "far": far, "t": t }));
        park.game.items(false).unwrap();
        println!("at {x}: {} solid things, {} goos in the park", park.game.scene().unwrap().solids.len(), park.get("folk").as_array().unwrap().len());
    }
    park.press("rides");
    park.press("ride");
    while park.get("trip") != Value::Null {
        park.wait(0.5);
        park.game.items(false).unwrap();
    }
}
