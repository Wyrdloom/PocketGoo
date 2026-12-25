//! Goo Heights: a bot builds a tower with the same presses a player has, all the way to the observatory. Careless building
//! does clearly worse, nothing that goes wrong leaves a player stuck, and earning while away can't be fooled by the clock.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

const NOON: i64 = 1_800_000_000;

struct Tower {
    game: Player,
    now: i64,
    seconds: f64,
}

impl Tower {
    fn new(seed: u64) -> Self {
        let mut game = open("goo-heights", 0, seed).unwrap();
        game.set_clock(NOON);
        let mut tower = Self { game, now: NOON, seconds: 0.0 };
        tower.hush();
        tower.press("fast");
        tower
    }

    fn n(&self, name: &str) -> f64 {
        self.game.state()[name].as_f64().unwrap_or_else(|| panic!("no number {name}"))
    }

    fn wait(&mut self, seconds: f64) {
        // (With the button that makes it go three times as fast, once it's pressed)
        let each = if self.game.state()["fast"] == true { 0.15 } else { 0.05 };
        for _ in 0..(seconds / each).ceil() as usize {
            self.game.frame(0.05).unwrap();
        }
        self.seconds += seconds;
    }

    /// Stops playing for some hours, and collects what came in.
    fn sleep(&mut self, hours: i64) {
        self.now += hours * 3600;
        self.game.set_clock(self.now);
        self.wait(0.05);
        self.press("take");
    }

    /// Reads whatever story is being told.
    fn hush(&mut self) {
        while self.game.spots().iter().any(|s| s.id == "skip") {
            press_spot(&mut self.game, "skip");
        }
    }

    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }

    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
    }

    fn close(&mut self) {
        if self.has("close") {
            self.press("close");
        }
    }

    /// Drags until a floor is in view, then taps it at a place across.
    fn tap(&mut self, x: f64, floor: usize) {
        self.close();
        for _ in 0..40 {
            self.wait(0.05);
            let y = 0.8 - ((floor as f64 * 2.2 + 1.0 - self.n("look")) * 0.982 - 0.05) / 12.3;
            if y > 0.3 && y < 1.35 {
                return press(&mut self.game, (0.5 + x / 12.3) as f32, y as f32);
            }
            let to = if y < 0.3 { 1.3 } else { 0.35 };
            self.game.pointer(PointerPhase::Down, 0.5, 0.8).unwrap();
            self.game.pointer(PointerPhase::Move, 0.5, to).unwrap();
            self.game.pointer(PointerPhase::Move, 0.5, to).unwrap();
            self.game.pointer(PointerPhase::Up, 0.5, to).unwrap();
        }
        panic!("floor {floor} never came into view");
    }

    /// Builds a kind of room, and says whether it's there now.
    fn build(&mut self, place: usize, kind: &str) -> bool {
        self.tap(-4.45 + (place % 3) as f64 * 3.9, place / 3);
        let id = format!("make {kind}");
        if !self.has(&id) {
            return false;
        }
        self.press(&id);
        let built = self.game.state()["rooms"][place]["k"] == kind;
        self.close();
        built
    }

    fn lift(&mut self, id: &str) {
        self.close();
        self.press("lifts");
        if self.has(id) {
            self.press(id);
        }
        self.close();
    }
}

fn content(name: &str) -> Value {
    serde_json::from_str::<Value>(&read("goo-heights", "game.json")).unwrap()["content"][name].clone()
}

/// How good a place is, by what the game tells players: quiet for homes, and gardens beside them.
fn suits(rooms: &[String], place: usize, kind: &str) -> i32 {
    let mut near = Vec::new();
    if !place.is_multiple_of(3) { near.push(place - 1); }
    if place % 3 < 2 { near.push(place + 1); }
    if place >= 6 { near.push(place - 3); }
    if place + 3 < rooms.len() { near.push(place + 3); }
    let quiet = |k: &str| ["home", "ice", "guest", "pent"].contains(&k);
    let loud = |k: &str| ["cafe", "cinema"].contains(&k);
    near.iter().map(|&n| {
        let other = rooms[n].as_str();
        if (quiet(kind) && loud(other)) || (loud(kind) && quiet(other)) { -5 } else if kind == "garden" && quiet(other) || quiet(kind) && other == "garden" { 3 } else { 0 }
    }).sum()
}

/// One look at the tower, and whatever's worth doing. A careful player follows the goals, puts rooms where they suit, and
/// looks after the lifts. A careless one builds whatever they can wherever there's room.
fn play(t: &mut Tower, careful: bool) {
    t.hush();
    let state = t.game.state();
    let (coins, floors, star) = (state["coins"].as_f64().unwrap(), state["floors"].as_u64().unwrap() as usize, state["star"].as_u64().unwrap());
    let rooms: Vec<String> = state["rooms"].as_array().unwrap().iter().map(|r| r["k"].as_str().unwrap().to_string()).collect();
    let count = |k: &str| rooms.iter().filter(|r| *r == k).count();
    let goals = content("goals");
    let goal = &goals[state["goal"].as_u64().unwrap() as usize];
    let wants = goal["what"].as_str().unwrap_or("");
    let lifts = state["lifts"].as_array().unwrap();
    let empty: Vec<usize> = (3..rooms.len()).filter(|&i| rooms[i].is_empty()).collect();
    if careful {
        // (Any lift that's stuck, and each in a rush)
        for (l, lift) in lifts.iter().enumerate() {
            let waiting = state["goos"].as_array().unwrap().iter().filter(|g| g["st"] == "wait" && g["l"] == l).count();
            if lift["own"] == true && (lift["stuck"].as_f64().unwrap() > 0.0 || (waiting > 3 && lift["rest"].as_f64().unwrap() <= 0.0)) {
                t.tap(-2.5 + l as f64 * 3.9, (lift["y"].as_f64().unwrap() as usize).max(1));
                t.close();
            }
        }
        for (l, lift) in lifts.iter().enumerate() {
            if lift["own"] == true {
                if lift["hi"].as_u64().unwrap() < floors as u64 { t.lift(&format!("reach {l}")); }
                let (fast, big) = (lift["fast"].as_u64().unwrap() as usize, lift["big"].as_u64().unwrap() as usize);
                if fast < 3 && floors >= [4, 9, 14][fast] && coins > [260.0, 1000.0, 3400.0][fast] { t.lift(&format!("faster {l}")); }
                if big < 2 && floors >= [6, 12][big] && coins > [260.0, 900.0][big] { t.lift(&format!("bigger {l}")); }
            } else if (l == 0 && floors >= 2 && coins >= 120.0) || (l == 1 && star >= 2 && coins >= 480.0) {
                t.lift(&format!("buy {l}"));
            }
        }
    } else if wants == "lifts" || wants == "reach" {
        for id in ["buy 0", "buy 1", "reach 0"] { t.lift(id); }
    }
    // What the goal asks for comes first
    if wants == "have" {
        let kind = goal["k"].as_str().unwrap();
        let mut places: Vec<usize> = empty.iter().copied().filter(|i| kind != "pent" || i / 3 >= 15).collect();
        if careful { places.sort_by_key(|&i| -suits(&rooms, i, kind)); }
        if let Some(&place) = places.first() {
            t.build(place, kind);
            return;
        }
    }
    if wants == "dome" || ((wants == "floors" || empty.is_empty()) && floors < 30) {
        t.press("floor");
        if wants == "dome" { return; }
    }
    if empty.is_empty() { return; }
    let kinds: &[&str] = match star { 0 => &["home", "cafe"], 1 => &["home", "office", "garden", "cafe"], 2 => &["office", "ice", "shop", "garden", "home", "cafe"], 3 => &["guest", "cinema", "office", "shop", "ice", "garden", "cafe"], _ => &["spa", "guest", "cinema", "ice", "garden", "office", "shop"] };
    let kinds: Vec<&str> = if careful && wants == "people" { ["home", "office", "ice", "guest"].into_iter().take(star as usize + 1).collect() } else { kinds.to_vec() };
    let place = empty[0];
    let kind = if careful {
        // What suits the place, and what there's least of for its use
        kinds.iter().copied().min_by_key(|k| (count(k) as i32) * 2 - suits(&rooms, place, k) * 2 + if *k == "cafe" { 1 + (count(k) as i32) * 4 } else { 0 } - if star == 0 && *k == "home" { 3 } else { 0 }).unwrap()
    } else { kinds[(place * 7 + t.seconds as usize) % kinds.len()] };
    // (One floor's place is kept for the King)
    if place == 47 && count("pent") == 0 { return; }
    let cost = content(kind)["cost"].as_f64().unwrap() * (1.0 + count(kind) as f64 * 0.12);
    if cost <= coins { t.build(place, kind); }
}

fn run(seed: u64, careful: bool, days: f64, mut each: impl FnMut(&Tower)) -> Tower {
    let mut t = Tower::new(seed);
    while t.n("day") <= days && !(t.game.state()["star"] == 5) {
        play(&mut t, careful);
        t.wait(4.0);
        each(&t);
    }
    t
}

#[test]
#[ignore = "It only prints how a game goes, to tune costs by"]
fn how_a_tower_goes() {
    for careful in [true, false] {
        let mut last = (-1.0, 0.0);
        let began = std::time::Instant::now();
        let t = run(3, careful, 50.0, |t| {
            let now = (t.n("goal"), t.n("day"));
            if now.0 > last.0 || now.1 >= last.1 + 5.0 {
                last = now;
                let s = t.game.state();
                let rooms = s["rooms"].as_array().unwrap();
                let real: Vec<f64> = rooms.iter().filter(|r| r["k"] != "" && r["k"] != "lobby").map(|r| r["c"].as_f64().unwrap()).collect();
                println!("{:5.1} min  day {:2}  star {}  goal {:2}  floors {:2}  coins {:5}  yesterday {:5}  visits {:3}  cheer {:3.0} (least {:3.0})  shut {}  due {}", t.seconds / 60.0, now.1, s["star"], now.0, s["floors"], s["coins"], s["last_day"], s["last_visits"], real.iter().sum::<f64>() / real.len() as f64, real.iter().copied().fold(100.0, f64::min), rooms.iter().filter(|r| r["shut"] != 0).count(), s["due"].as_array().unwrap().len());
            }
        });
        println!("careful {careful}: {:.1} min, star {}, took {:.1?}", t.seconds / 60.0, t.n("star"), began.elapsed());
    }
}

/// Answers whoever has a question, with coins when that's free, and says how many coins that brought.
fn answer(t: &mut Tower) -> f64 {
    t.close();
    if !t.has("caller") { return 0.0; }
    t.press("caller");
    let picks = content("callers")[t.game.state()["caller"]["n"].as_u64().unwrap() as usize]["picks"].clone();
    let free = |i: usize| picks[i]["cost"].is_null();
    let pick = (0..2).find(|&i| free(i) && picks[i]["gives"] == "coins").or_else(|| (0..2).find(|&i| free(i))).unwrap();
    let had = t.n("coins");
    t.press(&format!("answer {pick}"));
    t.n("coins") - had
}

/// A careful player reaches the observatory, with only so many goos on the way at once. Callers' gifts stay a small part of
/// what the tower earns.
#[test]
fn care_wins_the_observatory() {
    let (mut crowd, mut due) = (0, 0);
    let mut t = Tower::new(3);
    // (Five of its days are twenty minutes. Then the player is away for a night, as people are.)
    let mut nights = 0;
    let (mut answers, mut gifts, mut earned, mut day) = (0, 0.0, 0.0, 1.0);
    while t.n("day") < 60.0 && t.n("star") < 5.0 {
        play(&mut t, true);
        t.wait(4.0);
        t.hush();
        let gift = answer(&mut t);
        (answers, gifts) = (answers + i32::from(gift > 0.0), gifts + gift);
        if t.n("day") > day { (day, earned) = (t.n("day"), earned + t.n("last_day")); }
        let s = t.game.state();
        crowd = crowd.max(s["goos"].as_array().unwrap().len());
        due = due.max(s["due"].as_array().unwrap().len());
        if t.n("day") >= (nights + 1) as f64 * 5.0 && !t.has("skip") {
            t.sleep(10);
            nights += 1;
        }
    }
    println!("observatory on day {} after {:.0} minutes and {nights} nights, {crowd} on the way at most, {due} waiting to go", t.n("day"), t.seconds / 60.0);
    assert!(t.n("star") == 5.0 && t.game.state()["dome"] == true, "careful play ended day {} with {} stars", t.n("day"), t.n("star"));
    println!("{answers} callers brought {gifts} coins, and the rooms {earned}");
    assert!(answers > 5 && gifts < earned * 0.2, "{answers} callers brought {gifts} coins, and the rooms {earned}");
    let most = content_setting("crowd") as usize + 40;
    assert!(crowd <= most, "{crowd} goos were on the way at once");
    assert!(due < 400, "{due} trips were waiting for room");
}

/// Building anything anywhere, and never minding the lifts, earns less and pleases fewer.
#[test]
fn carelessness_does_clearly_worse() {
    let (good, bad) = (run(3, true, 10.0, |_| {}), run(3, false, 10.0, |_| {}));
    let cheer = |t: &Tower| {
        let s = t.game.state();
        let rooms: Vec<f64> = s["rooms"].as_array().unwrap().iter().skip(3).filter(|r| r["k"] != "").map(|r| r["c"].as_f64().unwrap()).collect();
        rooms.iter().sum::<f64>() / rooms.len() as f64
    };
    println!("goals {} and {}, a day's coins {} and {}, cheer {:.0} and {:.0}", good.n("goal"), bad.n("goal"), good.n("avg"), bad.n("avg"), cheer(&good), cheer(&bad));
    assert!(bad.n("avg") * 1.25 < good.n("avg") && cheer(&bad) + 10.0 < cheer(&good));
}

fn content_setting(name: &str) -> f64 {
    serde_json::from_str::<Value>(&read("goo-heights", "game.json")).unwrap()["settings"][name].as_f64().unwrap()
}

/// With no coins and every room closed, coins still come in, and there's always something to build with again.
#[test]
fn a_bad_day_never_leaves_a_player_stuck() {
    let mut t = run(5, true, 6.0, |_| {});
    t.close();
    let mut rooms = t.game.state()["rooms"].clone();
    for room in rooms.as_array_mut().unwrap().iter_mut().skip(3) {
        room["c"] = json!(0.0);
    }
    t.game.act(&json!(["set", { "t": 6.9, "hour": 6, "due": [], "rooms": rooms, "coins": 0, "earned": 0, "avg": 0.0 }])).unwrap();
    let built = |t: &Tower| t.game.state()["rooms"].as_array().unwrap().iter().filter(|r| r["k"] != "").count();
    let (before, day) = (built(&t), t.n("day"));
    let mut closed = 0;
    while t.n("day") < day + 4.0 {
        t.wait(2.0);
        t.hush();
        closed = closed.max(t.game.state()["rooms"].as_array().unwrap().iter().filter(|r| r["shut"] != 0).count());
    }
    assert!(closed > 0, "nobody moved out of a tower with no cheer at all");
    assert_eq!(built(&t), before, "a room was lost for good");
    assert!(t.n("coins") >= 90.0, "only {} coins after four days", t.n("coins"));
}

#[test]
fn a_saved_tower_goes_on_as_it_was() {
    let mut t = run(7, true, 7.0, |_| {});
    let saved = t.game.save();
    let mut again = open("goo-heights", 0, 7).unwrap();
    again.set_clock(NOON);
    assert!(again.restore(&saved).unwrap());
    assert_eq!(again.state(), t.game.state());
    for _ in 0..600 {
        t.game.frame(0.05).unwrap();
        again.frame(0.05).unwrap();
    }
    assert_eq!(again.state(), t.game.state());
}

/// Comes back at a time, and says what's waiting to be collected.
fn back_at(saved: &str, now: i64) -> (Player, f64, f64) {
    let mut game = open("goo-heights", 0, 9).unwrap();
    game.set_clock(now);
    assert!(game.restore(saved).unwrap());
    let before = game.state()["coins"].as_f64().unwrap();
    game.frame(0.05).unwrap();
    let state = game.state();
    (game, state["away"]["coins"].as_f64().unwrap_or(0.0), state["coins"].as_f64().unwrap() - before)
}

#[test]
fn a_tower_earns_while_away_for_a_day_at_most_and_no_clock_fools_it() {
    let t = run(9, true, 6.0, |_| {});
    let saved = t.game.save();
    let hour = 3600;
    let (_, some, _) = back_at(&saved, NOON + 8 * hour);
    let (mut game, day, _) = back_at(&saved, NOON + 24 * hour);
    let (_, month, _) = back_at(&saved, NOON + 30 * 24 * hour);
    assert!(some > 0.0 && day > some * 2.0, "8 hours brought {some} and 24 brought {day}");
    assert_eq!(day, month);

    // Leaving again without collecting never makes it more than a day's worth
    let (mut later, still, _) = back_at(&game.save(), NOON + 60 * hour);
    assert_eq!(still, day);
    let had = later.state()["coins"].as_f64().unwrap();
    press_spot(&mut later, "take");
    assert_eq!(later.state()["coins"].as_f64().unwrap(), had + day);
    later.frame(0.05).unwrap();
    assert!(later.state()["away"].is_null(), "it was given twice");

    // A clock set back brings nothing and takes nothing, and time counts on from there
    let (mut early, none, change) = back_at(&saved, NOON - 50 * hour);
    assert_eq!((none, change), (0.0, 0.0));
    early.set_clock(NOON - 42 * hour);
    early.frame(0.05).unwrap();
    assert_eq!(early.state()["away"]["coins"].as_f64().unwrap(), some);
    game.set_clock(0);
    game.frame(0.05).unwrap();
}

#[test]
fn keys_alone_can_build() {
    let mut t = Tower::new(2);
    for key in ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowLeft", "ArrowLeft", "ArrowLeft", "Enter"] {
        t.game.key(key).unwrap();
    }
    assert_eq!(t.game.state()["sheet"], "build");
    t.press("make home");
    assert_eq!(t.game.state()["rooms"][3]["k"], "home");
    t.game.key("l").unwrap();
    assert_eq!(t.game.state()["sheet"], "lifts");
    t.game.key("Backspace").unwrap();
    assert_eq!(t.game.state()["sheet"], "");
}

#[test]
#[ignore = "It only prints times"]
fn how_long_a_moment_takes() {
    let mut t = run(3, true, 24.0, |_| {});
    t.close();
    for (name, step) in [("a moment", 0.016), ("a slow phone's moment", 0.05)] {
        let began = std::time::Instant::now();
        for _ in 0..5000 { t.game.frame(step).unwrap(); }
        println!("{name}: {:.3} ms, {} goos", began.elapsed().as_secs_f64() / 5.0, t.game.state()["goos"].as_array().unwrap().len());
    }
    let began = std::time::Instant::now();
    for _ in 0..500 { t.game.state(); }
    println!("state: {:.3} ms", began.elapsed().as_secs_f64() * 2.0);
}
