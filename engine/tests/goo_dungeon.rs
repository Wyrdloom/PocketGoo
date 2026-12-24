//! Goo Dungeon: a bot that only looks one turn ahead, at what the foes show, gets to the bottom of every day's dungeon for well
//! over a year ahead. One that doesn't look falls, and still gets there.

mod common;
use common::{open, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};
use std::collections::HashSet;

const GAME: &str = "goo-dungeon";
/// Thursday, December 24, 2026
const FIRST: i64 = 20_811;
const KEYS: [&str; 4] = ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"];
const TOLD: [&str; 4] = ["start", "first", "heavy", "last"];

fn set(game: &mut Player, parts: Value) { game.act(&json!(["set", parts])).unwrap(); }
fn int(v: &Value) -> i64 { v.as_i64().unwrap_or_else(|| v.as_f64().unwrap_or_else(|| panic!("{v} is no number")) as i64) }
fn num(v: &Value) -> f64 { v.as_f64().unwrap_or_else(|| panic!("{v} is no number")) }
fn list(v: &Value) -> Vec<i64> { v.as_array().unwrap_or_else(|| panic!("{v} is no list")).iter().map(int).collect() }
fn wait(game: &mut Player, seconds: f64) { for _ in 0..(seconds / 0.05).ceil() as i32 { game.frame(0.05).unwrap(); common::moment(&game); } }
fn key(game: &mut Player, name: &str) { game.key(name).unwrap(); game.key_up(name); }

fn told(day: i64) -> Player {
    let mut game = open(GAME, 0, 5).unwrap();
    game.set_today(day);
    set(&mut game, json!({ "talk": [], "told": TOLD }));
    game
}
fn on_day(day: i64) -> Player { let mut game = told(day); press_spot(&mut game, "today"); game }
fn practice(done: usize) -> Player { let mut game = told(FIRST); set(&mut game, json!({ "best_of": vec![1; done] })); press_spot(&mut game, "more"); game }

fn beside(at: i64, way: usize) -> Option<i64> {
    let (r, c) = (at / 7 + [-1, 0, 1, 0][way], at % 7 + [0, 1, 0, -1][way]);
    ((0..8).contains(&r) && (0..7).contains(&c)).then_some(r * 7 + c)
}
fn apart(a: i64, b: i64) -> i64 { (a / 7 - b / 7).abs() + (a % 7 - b % 7).abs() }

struct Foe { q: i64, hp: i64, heavy: bool, boss: bool, awake: bool, rest: i64, plan: String, squares: Vec<i64> }
struct Room { me: i64, cells: Vec<i64>, stair: i64, things: Vec<i64>, foes: Vec<Foe>, strong: i64 }
impl Room {
    fn of(state: &Value) -> Self {
        let b = &state["b"];
        Room {
            me: int(&state["me"]), cells: list(&b["cells"]), stair: int(&b["stair"]), things: b["things"].as_array().unwrap().iter().map(|t| int(&t[0])).collect(),
            foes: b["foes"].as_array().unwrap().iter().map(|f| Foe { q: int(&f["q"]), hp: int(&f["hp"]), heavy: int(&f["kind"]) > 3, boss: int(&f["kind"]) == 5, awake: f["awake"] == true, rest: int(&f["rest"]), plan: f["plan"][0].as_str().unwrap().into(), squares: list(&f["plan"][1]) }).collect(),
            strong: 1 + i64::from(state["gifts"].as_array().unwrap().iter().any(|g| g == "strong")),
        }
    }
    /// Steps from everywhere to one of some squares.
    fn far(&self, to: &[i64], leave_out: i64) -> Vec<i64> {
        let mut far = vec![99; 56];
        let mut line: Vec<i64> = to.to_vec();
        for q in to { far[*q as usize] = 0; }
        let mut i = 0;
        while i < line.len() {
            for way in 0..4 { if let Some(n) = beside(line[i], way) { if self.cells[n as usize] == 0 && n != leave_out && far[n as usize] == 99 { far[n as usize] = far[line[i] as usize] + 1; line.push(n); } } }
            i += 1;
        }
        far
    }
    fn hits(&self, q: i64, but: Option<usize>) -> i64 { self.land(q, but).map(|f| if f.heavy { 2 } else { 1 }).sum() }
    fn land(&self, q: i64, but: Option<usize>) -> impl Iterator<Item = &Foe> { self.foes.iter().enumerate().filter(move |(i, f)| Some(*i) != but && ["hit", "charge"].contains(&f.plan.as_str()) && f.squares.contains(&q)).map(|(_, f)| f) }
    /// The best key to press, from what's shown and nothing more.
    fn choose(&self, whooshes: i64, fear: i64, patient: bool) -> &'static str {
        let foes: Vec<i64> = self.foes.iter().map(|f| f.q).collect();
        // First what's awake, then what lies about, then who's asleep, and then the stair
        let awake: Vec<i64> = self.foes.iter().filter(|f| f.awake && patient).map(|f| f.q).collect();
        let goal = if !awake.is_empty() { awake } else if !self.things.is_empty() { self.things.clone() } else if !foes.is_empty() && patient { foes.clone() } else { vec![self.stair] };
        // (Old Grumble holds on to what's at the bottom)
        let boss: Vec<i64> = self.foes.iter().filter(|f| f.boss).map(|f| f.q).collect();
        let goal = if goal == [self.stair] && !boss.is_empty() { boss } else { goal };
        let out = if goal == [self.stair] { -1 } else { self.stair };
        let mut far = self.far(&goal, out);
        if far[self.me as usize] == 99 { far = self.far(&[self.stair], -1); }
        let near = |q: i64, but: Option<usize>| self.foes.iter().enumerate().filter(|(i, f)| Some(*i) != but && f.awake && f.plan != "hit" && if f.heavy { (f.q / 7 - q / 7).abs().max((f.q % 7 - q % 7).abs()) == 1 && f.rest < 2 && patient } else { f.plan != "rest" && apart(f.q, q) == 1 }).count() as i64;
        let ways = |q: i64| (0..4).filter(|w| beside(q, *w).is_some_and(|n| self.cells[n as usize] == 0 && !foes.contains(&n))).count() as i64;
        let mut best = (-self.hits(self.me, None) * fear - near(self.me, None) * 15 - 6 + ways(self.me), " ");
        for way in 0..4 {
            let Some(n) = beside(self.me, way) else { continue };
            if self.cells[n as usize] != 0 { continue; }
            let worth = if let Some(i) = self.foes.iter().position(|f| f.q == n) {
                let f = &self.foes[i];
                let behind = beside(n, way);
                let hurt = self.strong + i64::from(!f.heavy && behind.is_none_or(|b| self.cells[b as usize] == 1 || foes.contains(&b)));
                let gone = hurt >= f.hp || (!f.heavy && behind.is_some_and(|b| self.cells[b as usize] == 2));
                -self.hits(self.me, (gone || !f.heavy).then_some(i)) * fear - near(self.me, Some(i)) * 15 + if gone { 60 } else { 35 }
            } else {
                -self.hits(n, None) * fear - near(n, None) * 15 + (far[self.me as usize] - far[n as usize]) * 10 + ways(n) - if n == self.stair && out >= 0 { 500 } else { 0 }
            };
            if worth > best.0 { best = (worth, KEYS[way]); }
        }
        let around = self.foes.iter().filter(|f| f.awake && (f.q / 7 - self.me / 7).abs().max((f.q % 7 - self.me % 7).abs()) == 1).count();
        if best.0 <= -900 && whooshes > 0 && around > 0 { return "2"; }
        best.1
    }
}

/// Plays to the bottom. `look` is false for somebody who just goes for the stair and hits what's in the way.
fn play(game: &mut Player, look: bool) -> Result<Value, String> {
    // (On one floor, after which it leaves the ones that are hard to catch)
    let (mut turns, mut floor, mut news, mut left) = (0, 0, 0, 0);
    for _ in 0..1500 {
        let state = game.state();
        turns += 1;
        if int(&state["floor"]) != floor { (turns, news, floor) = (0, 0, int(&state["floor"])); }
        // (Nothing new for a while, and it takes a hit to get on, as long as it has hearts to spare)
        let now = state["b"]["foes"].as_array().unwrap().len() + state["b"]["things"].as_array().unwrap().len();
        if now != left { (news, left) = (turns, now); }
        if state["screen"] == "end" { return Ok(state); }
        if state["talk"].as_array().is_some_and(|t| !t.is_empty()) { set(game, json!({ "talk": [] })); }
        match state["phase"].as_str().unwrap() {
            "gift" => {
                let offer = state["offer"].as_array().unwrap();
                let i = ["strong", "heart", "bubble"].iter().find_map(|g| offer.iter().position(|o| o == g)).unwrap_or(0);
                press_spot(game, &format!("gift{i}"));
            }
            "walk" => {
                let room = Room::of(&state);
                let (hearts, most) = (int(&state["hearts"]), int(&state["most"]));
                if look && most - hearts >= 2 && int(&state["berries"]) > 0 { key(game, "3"); }
                else if look { key(game, room.choose(int(&state["whooshes"]), if turns - news > 30 && hearts > 2 { 5 } else if turns - news > 12 && hearts > 2 { 25 } else { 1000 }, turns < 70)); }
                else {
                    let boss = room.foes.iter().find(|f| f.boss).map_or(room.stair, |f| f.q);
                    let far = room.far(&[boss], if boss == room.stair { -1 } else { room.stair });
                    let way = (0..4).find(|w| beside(room.me, *w).is_some_and(|n| far[n as usize] < far[room.me as usize])).ok_or("no way to the stair")?;
                    key(game, KEYS[way]);
                }
            }
            _ => {}
        }
        // (Until the foes have had their turn)
        for _ in 0..8 { if num(&game.state()["due"]) <= 0.0 { break; } game.frame(0.05).unwrap(); common::moment(&game); }
        if state["phase"] != "walk" { wait(game, 0.3); }
    }
    let s = game.state();
    Err(format!("it never ends (looking: {look}): floor {} phase {} at {} hearts {} falls {} turns {} due {} foes {} things {} cells {} stair {}", s["floor"], s["phase"], s["me"], s["hearts"], s["falls"], s["turns"], s["due"], s["b"]["foes"], s["b"]["things"], s["b"]["cells"], s["b"]["stair"]))
}

/// Many at once, on a few threads.
fn each(all: impl Iterator<Item = i64>, check: impl Fn(i64) -> Result<(), String> + Sync) {
    let all: Vec<i64> = all.collect();
    let next = std::sync::atomic::AtomicUsize::new(0);
    let wrong = std::sync::Mutex::new(Vec::new());
    std::thread::scope(|scope| for _ in 0..4 {
        scope.spawn(|| while let Some(&one) = all.get(next.fetch_add(1, std::sync::atomic::Ordering::Relaxed)) {
            if let Err(what) = check(one) { wrong.lock().unwrap().push(format!("{one}: {what}")); }
        });
    });
    let wrong = wrong.into_inner().unwrap();
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}
fn stats(all: &[Value]) -> (f64, f64, f64) {
    let n = all.len() as f64;
    let sum = |name: &str| all.iter().map(|s| int(&s[name])).sum::<i64>() as f64 / n;
    (sum("stars"), sum("falls"), sum("turns"))
}

#[test]
fn every_day_can_be_done_and_looking_is_what_does_it() {
    let (good, bad) = (std::sync::Mutex::new(Vec::new()), std::sync::Mutex::new(Vec::new()));
    // (DAYS=400 for more than a year ahead, which takes a minute or two)
    let days: i64 = std::env::var("DAYS").map_or(60, |n| n.parse().unwrap());
    each(FIRST..FIRST + days, |day| {
        let mut game = on_day(day);
        good.lock().unwrap().push(play(&mut game, true)?);
        if day % 8 == 0 { bad.lock().unwrap().push(play(&mut on_day(day), false)?); }
        Ok(())
    });
    let (good, bad) = (good.into_inner().unwrap(), bad.into_inner().unwrap());
    let (looks, blind) = (stats(&good), stats(&bad));
    println!("looking {looks:?} blind {blind:?}, {} days without a fall, {} with three stars", good.iter().filter(|s| int(&s["falls"]) == 0).count(), good.iter().filter(|s| int(&s["stars"]) == 3).count());
    assert!(looks.1 < 0.1 && looks.0 > 2.8, "somebody who looks falls {} times, for {} stars", looks.1, looks.0);
    assert!(blind.1 > 0.5 && blind.0 < 2.3, "somebody who doesn't look falls {} times, for {} stars", blind.1, blind.0);
    // Long enough to be a dungeon, and short enough for every day
    assert!((150.0..400.0).contains(&looks.2), "{} turns", looks.2);
    let floors: HashSet<String> = good.iter().map(|s| s["b"]["cells"].to_string()).collect();
    assert!(floors.len() as i64 > days * 98 / 100);
}

#[test]
fn nothing_hurts_that_was_not_shown_before() {
    for day in FIRST..FIRST + 25 {
        let mut game = on_day(day);
        let mut luck = day as u64;
        for _ in 0..150 {
            let state = game.state();
            if state["screen"] == "end" { break; }
            if state["talk"].as_array().is_some_and(|t| !t.is_empty()) { set(&mut game, json!({ "talk": [] })); }
            if state["phase"] == "gift" { press_spot(&mut game, "gift0"); continue; }
            if state["phase"] != "walk" { wait(&mut game, 0.3); continue; }
            luck = luck.wrapping_mul(6_364_136_223_846_793_005).wrapping_add(1_442_695_040_888_963_407);
            key(&mut game, [KEYS[0], KEYS[1], KEYS[2], KEYS[3], " ", KEYS[0]][(luck >> 40) as usize % 6]);
            let moved = Room::of(&game.state());
            wait(&mut game, 0.2);
            let after = game.state();
            if int(&after["floor"]) != int(&state["floor"]) || after["phase"] == "gift" { continue; }
            let lost = int(&state["hearts"]) - int(&after["hearts"]);
            assert!(lost <= moved.hits(moved.me, None), "day {day}: {lost} hearts went, and {} were shown", moved.hits(moved.me, None));
        }
    }
}

#[test]
fn everything_on_a_floor_can_be_reached_before_the_stair() {
    for day in FIRST..FIRST + 60 {
        let mut game = on_day(day);
        for floor in 1..=6 {
            let state = game.state();
            assert_eq!(int(&state["floor"]), floor);
            let room = Room::of(&state);
            let far = room.far(&[room.me], room.stair);
            for q in room.things.iter().chain(room.foes.iter().map(|f| &f.q)) { assert!(far[*q as usize] < 99, "day {day}, floor {floor}: nobody gets to {q}"); }
            assert!(room.foes.iter().all(|f| far[f.q as usize] > 5 || f.awake));
            if floor < 6 { set(&mut game, json!({ "phase": "gift", "offer": ["heart"] })); press_spot(&mut game, "gift0"); set(&mut game, json!({ "talk": [] })); }
        }
    }
}

#[test]
fn a_fall_only_sends_you_back_to_the_stair_and_gets_easier() {
    let mut game = practice(4);
    set(&mut game, json!({ "phase": "gift", "offer": ["bubble"], "floor": 3, "coins": 20 }));
    press_spot(&mut game, "gift0");
    let first = game.state();
    let mut coins = 20;
    for falls in 1..=4 {
        let foes = game.state()["b"]["foes"].as_array().unwrap().len();
        set(&mut game, json!({ "hearts": 0, "phase": "fell", "pause": 0.1, "coins": 33, "falls": falls, "here": if falls == 1 { 1 } else { 2 }, "berries": 0 }));
        wait(&mut game, 0.3);
        let state = game.state();
        assert_eq!((&state["phase"], &state["floor"], &state["hearts"], &state["me"]), (&json!("walk"), &json!(4), &state["most"], &first["b"]["start"]));
        assert_eq!(state["b"]["cells"], first["b"]["cells"]);
        assert_eq!(state["b"]["things"], first["b"]["things"]);
        assert_eq!(state["b"]["foes"].as_array().unwrap().len(), if falls == 1 { foes } else { foes - 1 });
        // A little less treasure each time, and never all of it
        assert!(int(&state["coins"]) < coins && int(&state["coins"]) >= coins * 8 / 10, "{} after {coins}", state["coins"]);
        coins = int(&state["coins"]);
    }
    let end = play(&mut game, true).unwrap();
    assert_eq!(end["screen"], "end");
}

#[test]
fn a_dungeon_goes_on_after_it_is_closed_and_a_day_counts_once() {
    let mut game = on_day(FIRST);
    for _ in 0..6 { let room = Room::of(&game.state()); key(&mut game, room.choose(1, 1000, true)); wait(&mut game, 0.2); }
    let mut again = open(GAME, 0, 5).unwrap();
    again.set_today(FIRST);
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state()["b"], game.state()["b"]);
    press_spot(&mut again, "home");
    press_spot(&mut again, "today");
    assert_eq!(again.state()["b"], game.state()["b"], "it went on with another one");
    assert_eq!(again.status().unwrap().share, "");
    let end = play(&mut again, true).unwrap();
    assert_eq!((int(&end["diary"]["streak"]), end["found"].as_array().unwrap().len()), (1, 1));
    assert_eq!(end["wearing"], end["found"][0]);
    let words = again.status().unwrap().share;
    assert!(words.starts_with("Goo Dungeon, December 24\n⭐") && !words.contains(end["found"][0].as_str().unwrap()), "{words}");
    // A worse one afterwards takes nothing away
    let kept = end["results"].clone();
    press_spot(&mut again, "home");
    press_spot(&mut again, "today");
    set(&mut again, json!({ "phase": "won", "pause": 0.05, "coins": 0, "falls": 5, "floor": 6 }));
    wait(&mut again, 0.2);
    assert_eq!((again.state()["results"].clone(), int(&again.state()["diary"]["streak"])), (kept, 1));
    // The same for everybody, whatever they did before
    let mut other = practice(3);
    press_spot(&mut other, "home");
    press_spot(&mut other, "today");
    assert_eq!(other.state()["b"], on_day(FIRST).state()["b"]);
}

#[test]
fn old_grumble_holds_on_to_what_is_at_the_bottom() {
    let mut game = practice(2);
    set(&mut game, json!({ "phase": "gift", "offer": ["berries"], "floor": 5 }));
    press_spot(&mut game, "gift0");
    set(&mut game, json!({ "talk": [] }));
    let state = game.state();
    let stair = int(&state["b"]["stair"]);
    let way = (0..4).find(|w| beside(stair, *w).is_some_and(|n| state["b"]["cells"][n as usize] == 0)).unwrap();
    let mut b = state["b"].clone();
    let boss = b["foes"].as_array().unwrap().iter().find(|f| f["kind"] == 5).unwrap().clone();
    b["foes"] = json!([boss]);
    b["foes"][0]["q"] = b["start"].clone();
    let next = beside(stair, way).unwrap();
    set(&mut game, json!({ "me": next, "b": b.clone() }));
    key(&mut game, KEYS[(way + 2) % 4]);
    assert_eq!((int(&game.state()["me"]), &game.state()["phase"]), (next, &json!("walk")));
    // Even standing right on it, Old Grumble can be hit
    let hearts = int(&b["foes"][0]["hp"]);
    b["foes"][0]["q"] = json!(stair);
    set(&mut game, json!({ "b": b.clone(), "due": 0.0 }));
    key(&mut game, KEYS[(way + 2) % 4]);
    assert_eq!(int(&game.state()["b"]["foes"][0]["hp"]), hearts - 1);
    b["foes"] = json!([]);
    set(&mut game, json!({ "b": b, "due": 0.0 }));
    key(&mut game, KEYS[(way + 2) % 4]);
    assert_eq!(game.state()["phase"], "won");
}

#[test]
fn practice_dungeons_can_be_done_too() { each(0..24, |done| play(&mut practice(done as usize), true).map(|_| ())); }

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-dungeon", || {
        play(&mut practice(0), true).unwrap();
    });
}
