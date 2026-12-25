//! Goo Post: no round is shorter than the one each level says is the best, by trying every order here, hints lead to it from
//! anywhere, doors and slides are drawn the way they work, and the village keeps what it remembers.

mod common;
use common::{map_of, moment, open, press_spot, read};
use fabric_engine_web::{Form, Player, Random};
use serde_json::{Value, json};
use std::collections::VecDeque;

/// Up, right, down, left: how the row and the column change.
const WAYS: [(i32, i32); 4] = [(-1, 0), (0, 1), (1, 0), (0, -1)];
const HOME: usize = 12;

fn data() -> Value { serde_json::from_str(&read("goo-post", "game.json")).unwrap() }

struct Village { rows: Vec<Vec<char>> }
impl Village {
    fn of(at: usize) -> Village { Village { rows: data()["content"]["villages"][at]["rows"].as_array().unwrap().iter().map(|r| r.as_str().unwrap().chars().collect()).collect() } }
    fn tile(&self, (r, c): (i32, i32)) -> char { if r < 0 || c < 0 { return ' '; } self.rows.get(r as usize).and_then(|row| row.get(c as usize)).copied().unwrap_or(' ') }
    fn house(&self, house: usize) -> (i32, i32) {
        let letter = "ABCDEFGHIJKLP".chars().nth(house).unwrap();
        (0..9).flat_map(|r| (0..7).map(move |c| (r, c))).find(|&at| self.tile(at) == letter).unwrap()
    }
    fn door(&self, house: usize) -> usize { let (r, c) = self.house(house); [2, 1, 3, 0].into_iter().find(|&w| self.tile((r + WAYS[w].0, c + WAYS[w].1)) == '#').unwrap() }
    fn step(&self, house: usize) -> (i32, i32) { let (r, c) = self.house(house); let w = self.door(house); (r + WAYS[w].0, c + WAYS[w].1) }
    fn may(&self, from: (i32, i32), way: usize) -> bool {
        let slide = |t: char| "^>v<".chars().position(|s| s == t);
        let (a, b) = (self.tile(from), self.tile((from.0 + WAYS[way].0, from.1 + WAYS[way].1)));
        (b == '#' || b == '=' || slide(b) == Some(way)) && slide(a).is_none_or(|s| s == way)
    }
    /// The minutes from every house to every other.
    fn minutes(&self) -> Vec<Vec<i64>> {
        (0..13).map(|a| {
            let mut far = vec![vec![-1; 7]; 9];
            let from = self.step(a);
            far[from.0 as usize][from.1 as usize] = 0;
            let mut line = VecDeque::from([from]);
            while let Some(at) = line.pop_front() {
                for way in 0..4 { if self.may(at, way) {
                    let to = (at.0 + WAYS[way].0, at.1 + WAYS[way].1);
                    if far[to.0 as usize][to.1 as usize] < 0 { far[to.0 as usize][to.1 as usize] = far[at.0 as usize][at.1 as usize] + 1; line.push_back(to); }
                } }
            }
            (0..13).map(|b| { let to = self.step(b); far[to.0 as usize][to.1 as usize] }).collect()
        }).collect()
    }
}

struct Round { far: Vec<Vec<i64>>, mail: Vec<usize>, pairs: Vec<(usize, usize)>, asleep: Vec<(usize, i64)>, best: i64 }
fn round(game: &Player) -> Round {
    let p = game.state()["plan"].clone();
    let n = |v: &Value| v.as_i64().unwrap();
    let mut village = Village::of(n(&p["village"]) as usize);
    if let Ok(shut) = usize::try_from(n(&p["shut"])) { village.rows[shut / 7][shut % 7] = 'x'; }
    Round {
        far: village.minutes(),
        mail: p["mail"].as_array().unwrap().iter().map(|v| n(v) as usize).collect(),
        pairs: p["pairs"].as_array().unwrap().iter().map(|v| (n(&v[0]) as usize, n(&v[1]) as usize)).collect(),
        asleep: p["asleep"].as_array().unwrap().iter().map(|v| (n(&v[0]) as usize, n(&v[1]))).collect(),
        best: n(&p["best"]),
    }
}
impl Round {
    /// Tries every order there is, and gives up on one only once it's no shorter than the best so far.
    fn try_all(&self, at: usize, minute: i64, done: &mut Vec<usize>, best: &mut (i64, Vec<usize>)) {
        if minute >= best.0 { return; }
        if done.len() == self.mail.len() {
            let whole = minute + self.far[at][HOME];
            if whole < best.0 { *best = (whole, done.clone()); }
            return;
        }
        for &house in &self.mail {
            if done.contains(&house) || self.pairs.iter().any(|p| p.1 == house && !done.contains(&p.0)) { continue; }
            let then = minute + self.far[at][house];
            if self.asleep.iter().any(|a| a.0 == house && then > a.1) { continue; }
            done.push(house);
            self.try_all(house, then, done, best);
            done.pop();
        }
    }
    fn best(&self) -> (i64, Vec<usize>) { let mut best = (i64::MAX, Vec::new()); self.try_all(HOME, 0, &mut Vec::new(), &mut best); best }
    fn minutes(&self, order: &[usize]) -> i64 { let mut at = HOME; let mut t = 0; for &h in order.iter().chain([&HOME]) { t += self.far[at][h]; at = h; } t }
}

fn at_round(level: i64) -> Player {
    let mut game = open("goo-post", 0, 5).unwrap();
    let told: Vec<_> = data()["content"]["tale"].as_object().unwrap().keys().cloned().collect();
    let mut trek = map_of(level.max(1), 0);
    trek["stars"] = json!(vec![1; level.max(1) as usize - 1]);
    game.act(&json!(["set", { "talk": [], "told": told, "trek": trek }])).unwrap();
    press_spot(&mut game, if level == 0 { "today" } else { "play" });
    assert_eq!(game.state()["trek"]["level"], level);
    game
}
fn number(game: &Player, name: &str) -> i64 { game.state()[name].as_i64().unwrap() }
fn order(game: &Player) -> Vec<usize> { game.state()["order"].as_array().unwrap().iter().map(|h| h.as_u64().unwrap() as usize).collect() }
fn plan(game: &mut Player, order: &[usize]) { for h in order { press_spot(game, &format!("h{h}")); } }
fn home(game: &mut Player) {
    press_spot(game, "go");
    for _ in 0..3000 { if game.state()["trek"]["screen"] == "end" { return; } game.frame(0.05).unwrap(); moment(game); }
    panic!("the round never ends");
}
fn each(levels: impl Iterator<Item = i64>, check: impl Fn(i64) + Sync) {
    let all: Vec<_> = levels.collect();
    std::thread::scope(|scope| for k in 0..4 { let (check, all) = (&check, &all); scope.spawn(move || all.iter().skip(k).step_by(4).for_each(|&n| check(n))); });
}

#[test]
fn no_order_is_shorter_than_the_best() {
    each(0..=60, |level| {
        let game = at_round(level);
        let round = round(&game);
        assert_eq!(round.best().0, round.best, "round {level}");
        assert_eq!(json!(round.far), game.state()["far"], "round {level}: the ways differ");
        assert!(round.far.iter().flatten().all(|&d| d >= 0), "round {level}: a house can't be reached");
    });
}

#[test]
fn the_best_round_earns_three_stars_and_the_nearest_house_next_doesnt() {
    let few = std::sync::Mutex::new(0);
    each(1..=40, |level| {
        let mut game = at_round(level);
        let round = round(&game);
        plan(&mut game, &round.best().1);
        assert_eq!(number(&game, "minutes"), round.best, "round {level}");
        home(&mut game);
        assert_eq!((number(&game, "won"), game.state()["trek"]["stars"][level as usize - 1].as_i64()), (3, Some(3)), "round {level}");
        // Always to the nearest house that can be next
        let mut game = at_round(level);
        let (mut at, mut left, mut done) = (HOME, round.mail.clone(), Vec::new());
        while !left.is_empty() {
            let next = *left.iter().filter(|&&h| round.pairs.iter().all(|p| p.1 != h || done.contains(&p.0))).min_by_key(|&&h| round.far[at][h]).unwrap();
            left.retain(|&h| h != next); done.push(next); at = next;
        }
        plan(&mut game, &done);
        assert_eq!(number(&game, "minutes"), round.minutes(&done));
        home(&mut game);
        let won = number(&game, "won");
        assert!(level == 1 || won < 3, "round {level}: the nearest house next is just as good");
        assert!(won > 0, "round {level}: a poor round is still a round");
        *few.lock().unwrap() += won;
    });
    let few = *few.lock().unwrap();
    println!("the nearest house next earns {few} of 120");
    assert!(few < 80);
}

#[test]
fn hints_lead_to_the_best_round_from_any_plan() {
    each((0..=40).step_by(3).chain(41..=48), |level| {
        let mut game = at_round(level);
        let round = round(&game);
        let mut random = Random::new(level as u64 + 3);
        for _ in 0..3 { let h = round.mail[random.below(round.mail.len() as _) as usize]; if !order(&game).contains(&h) { press_spot(&mut game, &format!("h{h}")); } }
        for _ in 0..round.mail.len() * 2 + 4 {
            if order(&game).len() == round.mail.len() && number(&game, "minutes") == round.best { break; }
            press_spot(&mut game, "hint");
            assert!(game.state()["tip"].is_object(), "round {level} has no hint");
            press_spot(&mut game, "hint");
        }
        assert_eq!((order(&game).len(), number(&game, "minutes")), (round.mail.len(), round.best), "round {level}");
        home(&mut game);
        assert!(number(&game, "won") >= 1);
    });
}

/// On some days a place of the road is dug up. It's never at a door, nobody is cut off, and it makes the round longer.
#[test]
fn a_dug_up_road_makes_another_round_best() {
    each([15, 19, 25, 29, 35, 39, 44].into_iter(), |level| {
        let game = at_round(level);
        let p = game.state()["plan"].clone();
        let shut = usize::try_from(p["shut"].as_i64().unwrap()).unwrap_or_else(|_| panic!("round {level} has nothing dug up"));
        let village = Village::of(p["village"].as_u64().unwrap() as usize);
        assert!((0..13).all(|h| village.step(h) != ((shut / 7) as i32, (shut % 7) as i32)), "round {level}");
        let dug = round(&game);
        assert!(dug.far.iter().flatten().all(|&far| far >= 0), "round {level} cuts somebody off");
        let open = Round { far: village.minutes(), ..round(&game) };
        assert!(dug.best().0 > open.best().0, "round {level}");
    });
    for level in [1, 5, 14, 28] { assert_eq!(at_round(level).state()["plan"]["shut"], -1, "round {level}"); }
}

#[test]
fn what_has_to_come_first_comes_first() {
    let mut game = at_round(29);
    let round = round(&game);
    let (first, then) = round.pairs[0];
    press_spot(&mut game, &format!("h{then}"));
    assert!(order(&game).is_empty(), "nothing's fetched yet");
    plan(&mut game, &[first, then]);
    assert_eq!(order(&game), [first, then]);
    // Taking out where it's fetched takes out where it goes too
    press_spot(&mut game, &format!("h{first}"));
    assert!(order(&game).is_empty());
}

/// Doors look at the road they're reached by, and a slide's arrows point the way it goes: in every direction there is.
#[test]
fn doors_and_slides_are_drawn_the_way_they_work() {
    let mut looked = std::collections::BTreeSet::new();
    for (at, level) in [1, 11, 21, 31].into_iter().enumerate() {
        let village = Village::of(at);
        let mut game = at_round(level);
        game.items(false).unwrap();
        let solids = game.scene().unwrap().solids;
        let near = |s: &fabric_engine_web::Solid, x: f32, z: f32| (s.at[0] - x).abs() < 0.03 && (s.at[2] - z).abs() < 0.03;
        for house in 0..13 {
            let (r, c) = village.house(house);
            let way = village.door(house);
            let out = if house == HOME { 0.5 } else { 0.44 };
            let place = |w: usize| (c as f32 - 3.0 + WAYS[w].1 as f32 * out, r as f32 - 4.0 + WAYS[w].0 as f32 * out);
            // The flat stone at its door
            let stones: Vec<_> = (0..4).filter(|&w| { let (x, z) = place(w); solids.iter().any(|s| s.form == Form::Block && (s.size[1] - 0.05).abs() < 0.001 && near(s, x, z)) }).collect();
            assert_eq!(stones, [way], "village {at}, house {house}");
            looked.insert(way);
        }
        for r in 0..9 { for c in 0..7 { if let Some(way) = "^>v<".chars().position(|s| s == village.tile((r, c))) {
            // Each arrow is two bars that meet at its point: their far ends are closer together than their near ones
            let (x, z) = (c as f32 - 3.0, r as f32 - 4.0);
            let bars: Vec<_> = solids.iter().filter(|s| s.form == Form::Block && (s.size[2] - 0.3).abs() < 0.001 && (s.size[1] - 0.04).abs() < 0.001 && (s.at[0] - x).abs() < 0.45 && (s.at[2] - z).abs() < 0.45).collect();
            assert_eq!(bars.len(), 4, "village {at}, slide at {r} {c}");
            let along = |p: (f32, f32)| p.0 * WAYS[way].1 as f32 + p.1 * WAYS[way].0 as f32;
            let across = |p: (f32, f32)| ((p.0 - x) * WAYS[way].0 as f32).abs() + ((p.1 - z) * WAYS[way].1 as f32).abs();
            for bar in bars {
                let ends = [-0.15, 0.15].map(|e| (bar.at[0] + bar.turn.sin() * e, bar.at[2] + bar.turn.cos() * e));
                let (tip, tail) = if along(ends[0]) > along(ends[1]) { (ends[0], ends[1]) } else { (ends[1], ends[0]) };
                assert!(across(tip) < across(tail), "village {at}: the arrow at {r} {c} points back");
            }
        } } }
    }
    assert_eq!(looked.into_iter().collect::<Vec<_>>(), [0, 1, 2, 3], "some way has no door to look at");
}

#[test]
fn the_village_remembers_from_round_to_round() {
    let mut game = at_round(2);
    let best = round(&game).best().1;
    plan(&mut game, &best);
    home(&mut game);
    let known = |game: &Player, house: usize| game.state()["known"][0][house].clone();
    let last = best[best.len() - 1];
    assert_eq!(known(&game, last), json!([1, best.len(), best.len()]));
    let first_words = game.state()["lines"].clone();
    // The other way around: whoever was last is first, and says so
    press_spot(&mut game, "again");
    let back: Vec<_> = best.iter().rev().copied().collect();
    plan(&mut game, &back);
    home(&mut game);
    assert_eq!(known(&game, last), json!([2, 1, best.len()]));
    let words = game.state()["lines"][0].clone();
    assert!(data()["content"]["lines"]["last_first"].as_array().unwrap().contains(&words), "{words}");
    assert_ne!(first_words, game.state()["lines"]);
    // A new game that opens the save knows it all
    let mut later = open("goo-post", 0, 5).unwrap();
    assert!(later.restore(&game.save()).unwrap());
    assert_eq!(later.state()["known"], game.state()["known"]);
}

#[test]
fn a_plan_and_a_walk_go_on_from_a_save() {
    let mut game = at_round(12);
    let best = round(&game).best().1;
    plan(&mut game, &best[..2]);
    let mut later = open("goo-post", 0, 5).unwrap();
    assert!(later.restore(&game.save()).unwrap());
    plan(&mut later, &best[2..]);
    press_spot(&mut later, "go");
    for _ in 0..40 { later.frame(0.05).unwrap(); }
    let mut last = open("goo-post", 0, 5).unwrap();
    assert!(last.restore(&later.save()).unwrap());
    for _ in 0..3000 { if last.state()["trek"]["screen"] == "end" { break; } last.frame(0.05).unwrap(); }
    assert_eq!((&last.state()["trek"]["screen"], number(&last, "won")), (&json!("end"), 3));
}

#[test]
fn keys_alone_plan_and_walk_a_round() {
    let mut game = at_round(1);
    let mail = round(&game).mail.len();
    let key = |game: &mut Player, key: &str| { game.key(key).unwrap(); game.key_up(key); };
    // Around the village with the arrows, choosing whatever house still has mail
    let mut random = Random::new(4);
    for _ in 0..900 {
        if order(&game).len() == mail { break; }
        key(&mut game, ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"][random.below(4) as usize]);
        let Some(on) = game.focused_spot() else { continue };
        let house = on.strip_prefix('h').and_then(|h| h.parse::<usize>().ok());
        if house.is_some_and(|h| round(&game).mail.contains(&h) && !order(&game).contains(&h)) { key(&mut game, "Enter"); }
    }
    assert_eq!(order(&game).len(), mail);
    key(&mut game, "g");
    assert_eq!(game.state()["walking"], true);
}

#[test]
fn todays_round_is_the_same_for_everybody() {
    let mut other = open("goo-post", 0, 99).unwrap();
    while other.spots().iter().any(|s| s.id == "skip") { press_spot(&mut other, "skip"); }
    press_spot(&mut other, "today");
    assert_eq!(at_round(0).state()["plan"], other.state()["plan"]);
}

#[test]
fn no_press_after_setting_off_loses_the_win() {
    common::keeps_its_wins("goo-post", || {
        let mut game = at_round(2);
        moment(&game);
        let best = round(&game).best().1;
        plan(&mut game, &best);
        home(&mut game);
    });
}

/// The plans of some rounds, for writing the guide's moves.
#[test]
#[ignore]
fn show_plans() { for level in [1, 2, 5, 9, 13, 24, 28, 33, 39] { let game = at_round(level); let r = round(&game); println!("{level} best {:?} mail {:?} pairs {:?} asleep {:?}", r.best(), r.mail, r.pairs, r.asleep); } }

/// How long rounds take to make, for looking at by hand.
#[test]
#[ignore]
fn show_times() { for level in [1, 10, 20, 30, 40, 41, 42, 43, 44, 47, 0] { let now = std::time::Instant::now(); at_round(level); println!("time {level} {} ms", now.elapsed().as_millis()); } }
