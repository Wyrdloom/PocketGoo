//! Daily Path: a solver of its own, which knows the rules only from here, finds the fewest steps of every field for well over a
//! year ahead, and a bot walks them with the arrow keys.

mod common;
use common::{one_in, open, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet, VecDeque};

const GAME: &str = "daily-path";
/// Thursday, December 24, 2026
const FIRST: i64 = 20_811;
const KEYS: [&str; 4] = ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"];
const TOLD: [&str; 6] = ["start", "ice", "planks", "turtle", "mushroom", "cow"];

fn set(game: &mut Player, parts: Value) { game.act(&json!(["set", parts])).unwrap(); }
fn int(v: &Value) -> i64 { v.as_i64().unwrap_or_else(|| v.as_f64().unwrap_or_else(|| panic!("{v} is no number")) as i64) }
fn num(v: &Value) -> f64 { v.as_f64().unwrap_or_else(|| panic!("{v} is no number")) }
fn list(v: &Value) -> Vec<i64> { v.as_array().unwrap_or_else(|| panic!("{v} is no list")).iter().map(int).collect() }
fn wait(game: &mut Player, seconds: f64) { for _ in 0..(seconds / 0.05).ceil() as i32 { game.frame(0.05).unwrap(); common::moment(&game); } }
fn key(game: &mut Player, name: &str) { game.key(name).unwrap(); game.key_up(name); }

fn grown(game: &mut Player) -> usize {
    for i in 0..20000 { if game.state()["f"].is_object() && game.state()["grow"].is_null() { if std::env::var("SHOW").is_ok() { println!("frames {i}"); } return i; } game.frame(0.02).unwrap(); common::moment(&game); }
    panic!("no field after 4000 frames");
}
fn told(day: i64) -> Player {
    let mut game = open(GAME, 0, 5).unwrap();
    game.set_today(day);
    set(&mut game, json!({ "talk": [], "told": TOLD }));
    game
}
fn on_day(day: i64) -> Player { let mut game = told(day); press_spot(&mut game, "today"); grown(&mut game); game }
fn practice(done: usize) -> Player { let mut game = told(FIRST); set(&mut game, json!({ "best_of": vec![1; done] })); press_spot(&mut game, "more"); grown(&mut game); game }

/// Where you are, the parcels you have, the planks that fell, the turtles that are across, and the cow.
type At = (i64, i64, i64, i64, i64);
struct Field { cells: Vec<i64>, parcels: Vec<i64>, rafts: Vec<Vec<i64>>, goal: i64, first: At }
impl Field {
    fn of(state: &Value) -> Self {
        let f = &state["f"];
        Field { cells: list(&f["cells"]), parcels: list(&f["parcels"]), rafts: f["rafts"].as_array().unwrap().iter().map(list).collect(), goal: int(&f["goal"]), first: (int(&f["start"]), 0, 0, 0, int(&f["cow"])) }
    }
    fn beside(at: i64, way: usize) -> Option<i64> {
        let (r, c) = (at / 7 + [-1, 0, 1, 0][way], at % 7 + [0, 1, 0, -1][way]);
        ((0..8).contains(&r) && (0..7).contains(&c)).then_some(r * 7 + c)
    }
    /// Ground to come to rest on or slide over: not a mushroom or a turtle.
    fn ground(&self, q: i64, have: i64, fell: i64) -> bool {
        match self.cells[q as usize] { 0 | 3 => true, 5 => have + 1 == 1 << self.parcels.len(), k if k >= 30 => fell >> (k - 30) & 1 == 0, _ => false }
    }
    fn step(&self, at: At, way: usize) -> Option<At> {
        let (mut q, mut have, mut fell, mut rafts, mut cow) = at;
        if self.cells[q as usize] >= 30 { fell |= 1 << (self.cells[q as usize] - 30); }
        let mut moved = false;
        while let Some(n) = Self::beside(q, way) {
            let kind = self.cells[n as usize];
            if n == cow {
                if moved { break; }
                let (mut to, mut far) = (cow, cow);
                while let Some(next) = Self::beside(far, way) {
                    if ![0, 3].contains(&self.cells[next as usize]) || self.parcels.contains(&next) { break; }
                    (to, far) = (next, next);
                    if self.cells[next as usize] == 0 { break; }
                }
                if to == cow { break; }
                cow = to;
            }
            if (10..30).contains(&kind) {
                let i = (kind - 10) as usize;
                let side = (rafts >> i & 1) as usize;
                if self.rafts[i][side] != n { break; }
                return Some((self.rafts[i][1 - side], have, fell, rafts ^ 1 << i, cow));
            }
            if kind == 4 {
                let Some(to) = Self::beside(n, way).and_then(|over| Self::beside(over, way)) else { break };
                if to == cow || !self.ground(to, have, fell) { break; }
                q = to;
            } else if self.ground(n, have, fell) { q = n; } else { break; }
            moved = true;
            if let Some(i) = self.parcels.iter().position(|p| *p == q) { have |= 1 << i; }
            if self.cells[q as usize] != 3 { break; }
        }
        rafts &= 3;
        moved.then_some((q, have, fell, rafts, cow))
    }
    /// The steps of a best way from the start, and how many of all the positions have no way on.
    fn best(&self) -> Option<(Vec<usize>, f64)> {
        let mut from: HashMap<At, (At, usize)> = HashMap::new();
        let mut back: HashMap<At, Vec<At>> = HashMap::new();
        let mut line = VecDeque::from([self.first]);
        let mut seen = HashSet::from([self.first]);
        let (mut end, mut ends) = (None, Vec::new());
        while let Some(at) = line.pop_front() {
            if at.0 == self.goal { end = end.or(Some(at)); ends.push(at); continue; }
            for way in 0..4 { if let Some(to) = self.step(at, way) { back.entry(to).or_default().push(at); if seen.insert(to) { from.insert(to, (at, way)); line.push_back(to); } } }
        }
        let mut at = end?;
        let mut steps = Vec::new();
        while let Some((was, way)) = from.get(&at) { steps.push(*way); at = *was; }
        steps.reverse();
        let mut good: HashSet<At> = ends.iter().copied().collect();
        while let Some(at) = ends.pop() { for was in back.get(&at).into_iter().flatten() { if good.insert(*was) { ends.push(*was); } } }
        Some((steps, 1.0 - good.len() as f64 / seen.len() as f64))
    }
    /// Somebody who always goes the shortest way to the closest parcel, and then to the end, without looking further ahead.
    fn careless(&self) -> Option<usize> {
        let (mut at, mut steps) = (self.first, 0);
        while at.0 != self.goal {
            let mut line = VecDeque::from([(at, 0)]);
            let mut seen = HashSet::from([at]);
            (at, steps) = loop {
                let (now, far) = line.pop_front()?;
                if now.1 != at.1 || now.0 == self.goal { break (now, steps + far); }
                for way in 0..4 { if let Some(to) = self.step(now, way) { if seen.insert(to) { line.push_back((to, far + 1)); } } }
            };
        }
        Some(steps)
    }
    fn at(state: &Value) -> At { let a = list(&state["at"]); (a[0], a[1], a[2], a[3], a[4]) }
}

/// The best way through a field, worked out without the game, which is as long as the game says.
fn best_way(state: &Value) -> Result<(Field, Vec<usize>, f64), String> {
    let field = Field::of(state);
    let (way, dead) = field.best().ok_or("there's no way")?;
    if way.len() as i64 != int(&state["f"]["best"]) { return Err(format!("the best is {} rather than {}", way.len(), state["f"]["best"])); }
    Ok((field, way, dead))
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
fn walk_best(game: &mut Player) -> Result<(), String> {
    let state = game.state();
    let (field, way, dead) = best_way(&state)?;
    if std::env::var("SHOW").is_ok() { println!("careless {} {:?} best {} ideas {} tries {} dead {dead:.2}", state["f"]["long"], field.careless().map(|n| n - way.len()), way.len(), state["f"]["ideas"], state["f"]["name"]); }
    let mut at = field.first;
    for step in &way {
        key(game, KEYS[*step]);
        at = field.step(at, *step).unwrap();
        if Field::at(&game.state()) != at { return Err(format!("the game stands at {} and not at {at:?}", game.state()["at"])); }
        wait(game, 1.0);
    }
    wait(game, 1.7);
    let state = game.state();
    if state["screen"] == "end" && int(&state["stars"]) == 3 { Ok(()) } else { Err(format!("it ended on {} with {} stars", state["screen"], state["stars"])) }
}

#[test]
fn every_day_of_the_next_400_has_a_best_way_and_is_like_no_other() {
    let days = std::sync::Mutex::new(vec![Value::Null; 400]);
    each(FIRST..FIRST + 400, |day| {
        let mut game = on_day(day);
        days.lock().unwrap()[(day - FIRST) as usize] = game.state()["f"].clone();
        // (All of them have the best way they say, and it's walked on each of the first 100 days and some of the rest)
        if day >= FIRST + 100 && day as u64 % one_in(5) != 0 { return best_way(&game.state()).map(|_| ()); }
        walk_best(&mut game)
    });
    let days = days.into_inner().unwrap();
    let all: HashSet<String> = days.iter().map(|f| f["cells"].to_string()).collect();
    assert_eq!(all.len(), 400, "a field came back");
    for (i, pair) in days.windows(2).enumerate() { assert_ne!(pair[0]["ideas"], pair[1]["ideas"], "day {i}"); }
    let (mut week, mut end) = (Vec::new(), Vec::new());
    for (i, f) in days.iter().enumerate() {
        let weekend = [2, 3].contains(&(i % 7));
        assert_eq!(f["ideas"].as_array().unwrap().len(), if weekend { 3 } else { 2 }, "day {i}");
        if weekend { end.push(int(&f["best"])); } else { week.push(int(&f["best"])); }
    }
    let middle = |all: &[i64]| all.iter().sum::<i64>() as f64 / all.len() as f64;
    assert!(middle(&end) > middle(&week) + 3.0, "{} and {}", middle(&end), middle(&week));
}

#[test]
fn practice_goes_on_and_each_can_be_done() { each((0..40).chain([200, 999]), |done| walk_best(&mut practice(done as usize))); }

#[test]
fn careless_walkers_need_more_steps_and_a_slip_never_leaves_you_stuck() {
    let (mut longer, mut stuck, mut all) = (0, 0, 0);
    for day in FIRST..FIRST + 40 {
        let mut game = on_day(day);
        let state = game.state();
        let field = Field::of(&state);
        let best = int(&state["f"]["best"]) as usize;
        all += 1;
        match field.careless() { Some(steps) => { assert!(steps >= best); if steps >= best + 2 { longer += 1; } } None => stuck += 1 }
        // Walking any which way, however badly it goes, going back gets you all the way to the start, and then it can still be done
        let mut luck = day as u64;
        for _ in 0..40 { luck = luck.wrapping_mul(6_364_136_223_846_793_005).wrapping_add(1_442_695_040_888_963_407); key(&mut game, KEYS[(luck >> 40) as usize % 4]); wait(&mut game, 0.7); if game.state()["screen"] == "end" { break; } }
        if game.state()["screen"] == "end" { continue; }
        for _ in 0..40 { if int(&game.state()["steps"]) == 0 { break; } press_spot(&mut game, "undo"); }
        assert_eq!(Field::at(&game.state()), field.first);
        walk_best(&mut game).unwrap();
    }
    assert_eq!(longer + stuck, all, "the closest parcel first is a best way on {} days", all - longer - stuck);
}

#[test]
fn it_says_when_there_is_no_way_on_and_never_wrongly() {
    let mut told = 0;
    for done in 0..25 {
        let mut game = practice(done);
        let field = Field::of(&game.state());
        for i in 0..30 {
            key(&mut game, KEYS[(i * 7 + done + i / 3) % 4]);
            for _ in 0..200 { game.frame(0.02).unwrap(); common::moment(&game); }
            let state = game.state();
            if state["screen"] == "end" { break; }
            let now = Field { first: Field::at(&state), ..Field::of(&state) };
            assert_eq!(state["stuck"] == true, now.best().is_none(), "field {done} at {}", state["at"]);
            if state["stuck"] == true { told += 1; press_spot(&mut game, "undo"); assert!(game.state()["stuck"] == false); }
        }
        assert_eq!(field.first, Field::of(&game.state()).first);
    }
    assert!(told > 3, "only {told} dead ends were found");
}

#[test]
fn help_leads_all_the_way_and_takes_a_star_and_the_best_way_can_be_seen() {
    for done in [0, 3, 7, 12, 21] {
        let mut game = practice(done);
        for _ in 0..40 {
            if game.state()["screen"] == "end" || num(&game.state()["done"]) > 0.0 { break; }
            press_spot(&mut game, "help");
            let way = int(&game.state()["hint"]) as usize;
            key(&mut game, KEYS[way]);
            wait(&mut game, 1.0);
        }
        wait(&mut game, 2.0);
        let state = game.state();
        assert_eq!((state["screen"].as_str(), int(&state["stars"]), &state["steps"]), (Some("end"), 2, &state["f"]["best"]));
        press_spot(&mut game, "way");
        wait(&mut game, 45.0);
        let state = game.state();
        assert_eq!((state["screen"].as_str(), int(&state["stars"]), &state["steps"]), (Some("end"), 1, &state["f"]["best"]));
        assert_eq!(state["best_of"][done], 2, "being shown the way took a star away");
    }
}

#[test]
fn a_day_counts_once_and_can_be_done_better_and_is_kept() {
    let mut game = on_day(FIRST);
    // Two steps too many, there and back
    let field = Field::of(&game.state());
    let free = (0..4).find(|w| field.step(field.first, *w).is_some_and(|to| field.step(to, (w + 2) % 4) == Some(field.first))).unwrap();
    for way in [free, (free + 2) % 4] { key(&mut game, KEYS[way]); wait(&mut game, 1.0); }
    // Closed and opened again on the way
    let mut game = { let mut again = open(GAME, 0, 5).unwrap(); again.set_today(FIRST); assert!(again.restore(&game.save()).unwrap()); again };
    assert_eq!(int(&game.state()["steps"]), 2);
    for way in field.best().unwrap().0 { key(&mut game, KEYS[way]); wait(&mut game, 1.0); }
    wait(&mut game, 1.7);
    assert_eq!(int(&game.state()["stars"]), 2);
    let words = game.status().unwrap().share;
    assert!(words.starts_with("Daily Path, December 24\n⭐⭐ 2 steps over the best"), "{words}");
    press_spot(&mut game, "again");
    walk_best(&mut game).unwrap();
    let state = game.state();
    assert_eq!((int(&state["results"][0][2]), state["results"].as_array().unwrap().len(), int(&state["diary"]["streak"])), (3, 1, 1));
    // The next day has another field, and a streak that went on
    press_spot(&mut game, "home");
    game.set_today(FIRST + 1);
    wait(&mut game, 0.1);
    grown(&mut game);
    assert_ne!(game.state()["f"], state["f"]);
    press_spot(&mut game, "today");
    set(&mut game, json!({ "talk": [] }));
    walk_best(&mut game).unwrap();
    assert_eq!(int(&game.state()["diary"]["streak"]), 2);
}

/// For `known` in the game's content: `cargo test --release --test daily_path how_many -- --ignored --nocapture`
#[test]
#[ignore = "It only prints how many tries each field takes"]
fn how_many_tries_the_fields_take() {
    let tries = |state: Value| state["f"]["name"].as_str().unwrap().rsplit(' ').next().unwrap().parse::<i64>().unwrap();
    let all = std::sync::Mutex::new((vec![0; 800], vec![0; 150]));
    each(0..950, |i| {
        if i < 800 { let n = tries(on_day(FIRST + i).state()); all.lock().unwrap().0[i as usize] = n; }
        else { let n = tries(practice(i as usize - 800).state()); all.lock().unwrap().1[i as usize - 800] = n; }
        Ok(())
    });
    let (days, more) = all.into_inner().unwrap();
    println!("{}", json!({ "first": FIRST, "days": days, "more": more }));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("daily-path", || {
        walk_best(&mut practice(0)).unwrap();
    });
}
