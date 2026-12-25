//! Goo Shuffle: bots that know only what's drawn follow the cups with their eyes, quick ones and slow ones.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Form, Player};
use serde_json::{Value, json};
use std::collections::HashMap;

const TRICKS: [&str; 6] = ["circle", "hop", "pair", "feint", "leap", "turn"];
type Place = [f32; 3];

/// At the start of a show, with everything said and every trick seen already. Show 0 is today's.
fn at(show: i64, today: i64) -> Player {
    let mut game = open("goo-shuffle", 0, 5).unwrap();
    game.set_today(today);
    game.act(&json!(["set", { "talk": [], "told": ["start", "land1", "land2", "end"], "seen": TRICKS, "tries": today,
        "trek": { "screen": "map", "page": 0, "level": 1, "reached": show.max(1), "stars": [], "day": 0 } }])).unwrap();
    press_spot(&mut game, if show == 0 { "today" } else { "play" });
    assert_eq!(game.state()["trek"]["level"], show);
    game
}
fn phase(game: &Player) -> String {
    game.state()["phase"].as_str().unwrap().to_string()
}
fn apart(a: Place, b: Place) -> f32 {
    ((a[0] - b[0]).powi(2) + (a[1] - b[1]).powi(2) + (a[2] - b[2]).powi(2)).sqrt()
}

/// Where the cups are drawn, and the goos that can be seen, by their color.
fn seen(game: &mut Player) -> (Vec<Place>, Vec<(u32, Place)>) {
    // (Red ones, and those that turn to glass to show what's under them)
    let is = |color: [f32; 4], rgb: [u8; 3]| (0..3).all(|i| (color[i] - f32::from(rgb[i]) / 255.0).abs() < 0.02);
    game.items(false).unwrap();
    let scene = game.scene().unwrap();
    let cups = scene.solids.iter().filter(|s| s.form == Form::Can && (is(s.color, [0xe8, 0x41, 0x5f]) || is(s.color, [0xbf, 0xe6, 0xff]))).map(|s| s.at).collect();
    // (Fumble is far larger, and those who watch sit behind the table)
    let goos = scene.solids.iter().filter(|s| s.form == Form::Goo && s.face.is_some() && s.size[0] < 1.0 && s.at[2] > -3.5).map(|s| ((s.color[0] * 255.0) as u32, s.at)).collect();
    (cups, goos)
}

/// Somebody who looks at the cups so many times a second, and thinks each goes on the way it was going.
struct Eye {
    pause: f32,
    since: f32,
    /// Each goo's cup: where it was, and how far it went between the last two looks.
    kept: HashMap<u32, (Place, Place)>,
}
impl Eye {
    fn new(looks: f32) -> Self {
        Self { pause: 1.0 / looks, since: 9.0, kept: HashMap::new() }
    }
    fn look(&mut self, game: &mut Player, seconds: f32) {
        self.since += seconds;
        if self.since < self.pause { return; }
        self.since = 0.0;
        let (cups, goos) = seen(game);
        for (at, went) in self.kept.values_mut() {
            let guess = [at[0] + went[0], at[1] + went[1], at[2] + went[2]];
            let next = cups.iter().copied().min_by(|a, b| apart(*a, guess).total_cmp(&apart(*b, guess))).unwrap();
            *went = [0, 1, 2].map(|i| next[i] - at[i]);
            *at = next;
        }
        for (color, goo) in goos {
            // (The cup over it, or the one it came out of)
            let flat = |cup: Place| (cup[0] - goo[0]).hypot(cup[2] - goo[2]);
            let cup = cups.iter().copied().min_by(|a, b| flat(*a).total_cmp(&flat(*b))).unwrap();
            self.kept.insert(color, (cup, [0.0; 3]));
        }
    }
}

/// Plays a round until it's asked where the goos are, and picks. Whether every pick was right.
fn follow(game: &mut Player, looks: f32) -> bool {
    let mut eye = Eye::new(looks);
    let mut waited = 0.0;
    while phase(game) != "ask" {
        eye.look(game, 0.04);
        game.frame(0.04).unwrap(); common::moment(&game);
        waited += 0.04;
        assert!(waited < 60.0, "the cups never stop");
    }
    eye.since = 9.0;
    eye.look(game, 0.0);
    let picks: Vec<Place> = eye.kept.values().map(|k| k.0).collect();
    for pick in picks {
        // The spot whose middle is nearest to where that cup is on the screen
        game.items(false).unwrap();
        let camera = game.scene().unwrap().camera;
        let on = camera.place(pick, game.height()).unwrap();
        let spot = game.spots().iter().filter(|s| s.id.starts_with("cup")).min_by(|a, b| {
            let far = |s: &fabric_engine_web::Spot| (s.x + s.w / 2.0 - on[0]).hypot(s.y + s.h / 2.0 - on[1]);
            far(a).total_cmp(&far(b))
        }).unwrap().id.clone();
        press_spot(game, &spot);
        if game.state()["right"] != true { return false; }
        for _ in 0..200 { game.frame(0.02).unwrap(); common::moment(&game); if phase(game) != "lift" { break; } }
        game.items(false).unwrap();
    }
    true
}

/// How many rounds of a show somebody gets right, of how many.
fn rounds(show: i64, today: i64, looks: f32) -> (i64, i64) {
    let mut game = at(show, today);
    let all = game.state()["show"]["rounds"].as_i64().unwrap();
    let mut right = 0;
    for round in 0..all {
        if follow(&mut game, looks) { right += 1; continue; }
        // (On to the next round, however this one went)
        game.act(&json!(["set", { "phase": "lift", "right": true, "wait": 5.0, "found": [true], "round": round, "misses": 0, "slow": 1.0 }])).unwrap();
        for _ in 0..3 { game.frame(0.02).unwrap(); common::moment(&game); }
    }
    (right, all)
}

fn each<T: Send>(shows: &[(i64, i64)], check: impl Fn(i64, i64) -> T + Sync) -> Vec<T> {
    let next = std::sync::atomic::AtomicUsize::new(0);
    let all = std::sync::Mutex::new(Vec::new());
    std::thread::scope(|scope| {
        for _ in 0..4 {
            scope.spawn(|| while let Some(&(show, today)) = shows.get(next.fetch_add(1, std::sync::atomic::Ordering::Relaxed)) {
                let one = check(show, today);
                all.lock().unwrap().push((show, today, one));
            });
        }
    });
    let mut all = all.into_inner().unwrap();
    all.sort_by_key(|(show, today, _)| (*show, *today));
    all.into_iter().map(|(_, _, one)| one).collect()
}

#[test]
fn an_eye_that_never_blinks_finds_every_goo() {
    let shows: Vec<_> = (1..=30).map(|n| (n, 3)).chain((31..=70).step_by(3).map(|n| (n, 4))).chain((20_000..20_006).map(|day| (0, day))).collect();
    let wrong: Vec<_> = each(&shows, |show, today| { let (right, all) = rounds(show, today, 25.0); (right < all).then(|| format!("show {show}: {right} of {all}")) }).into_iter().flatten().collect();
    assert!(wrong.is_empty(), "{wrong:?}");
}

#[test]
fn slower_eyes_lose_more_goos_the_further_they_get() {
    let part = |from: i64, to: i64, looks: f32| {
        let shows: Vec<_> = (from..=to).flat_map(|n| [(n, 1)]).collect();
        let (right, all) = each(&shows, |show, today| rounds(show, today, looks)).into_iter().fold((0, 0), |sum, one| (sum.0 + one.0, sum.1 + one.1));
        right as f64 / all as f64
    };
    let parts = [(1, 10), (11, 20), (21, 30)];
    let quick = parts.map(|(from, to)| part(from, to, 8.5));
    let slow = parts.map(|(from, to)| (part(from, to, 3.6) + part(from, to, 5.0)) / 2.0);
    assert!(quick.iter().all(|right| *right > 0.85), "a quick eye keeps up: {quick:?}");
    assert!(slow[0] > slow[1] + 0.05 && slow[1] > slow[2] + 0.05, "each part is harder than the one before: {slow:?}");
}

/// Whether the cups stand side by side, where raised ones aren't made of glass.
fn show_is_row(game: &Player) -> bool {
    game.state()["show"]["shape"] == "row"
}

#[test]
fn no_cup_hides_a_goo_while_they_are_shown() {
    for show in [1, 9, 10, 11, 14, 17, 18, 20, 23, 26, 27, 30] {
        for today in 1..4 {
            let mut game = at(show, today);
            for _ in 0..20 { game.frame(0.05).unwrap(); common::moment(&game); }
            game.items(false).unwrap();
            let camera = game.scene().unwrap().camera;
            let (cups, goos) = seen(&mut game);
            assert_eq!(goos.len() as i64, game.state()["show"]["goos"].as_i64().unwrap());
            for (_, goo) in &goos {
                let on = |x: f32, y: f32, z: f32| camera.place([x, y, z], 1.5).unwrap();
                let middle = on(goo[0], goo[1] + 0.3, goo[2]);
                for cup in cups.iter().filter(|cup| cup[1] < 0.6 || show_is_row(&game)) {
                    let (left, right, top, low) = (on(cup[0] - 0.45, cup[1], cup[2]), on(cup[0] + 0.45, cup[1], cup[2]), on(cup[0], cup[1] + 0.5, cup[2]), on(cup[0], cup[1] - 0.5, cup[2] + 0.4));
                    let over = middle[0] > left[0] && middle[0] < right[0] && middle[1] > top[1] && middle[1] < low[1] && left[2] < middle[2];
                    assert!(!over, "show {show}: a cup is in the way of a goo");
                }
            }
        }
    }
}

#[test]
fn a_wrong_cup_shows_the_goo_and_costs_one_star() {
    let mut game = at(5, 2);
    let state = |game: &Player, name: &str| game.state()[name].clone();
    while phase(&game) != "ask" { game.frame(0.05).unwrap(); common::moment(&game); }
    let goo = state(&game, "goos")[0].as_i64().unwrap();
    press_spot(&mut game, &format!("cup{}", (goo + 1) % 3));
    assert_eq!(phase(&game), "lift");
    for _ in 0..30 { game.frame(0.05).unwrap(); common::moment(&game); }
    assert_eq!(seen(&mut game).1.len(), 1, "the goo shows where it was");
    for _ in 0..20 { game.frame(0.05).unwrap(); common::moment(&game); }
    assert_eq!((state(&game, "misses"), state(&game, "round")), (json!(1), json!(0)));
    // The same moves again, slower, cost one too
    while phase(&game) != "ask" { game.frame(0.05).unwrap(); common::moment(&game); }
    let (moves, goos, slots) = (state(&game, "moves"), state(&game, "goos"), state(&game, "slots"));
    press_spot(&mut game, "once");
    while phase(&game) != "ask" { game.frame(0.05).unwrap(); common::moment(&game); }
    assert_eq!((moves, goos, slots), (state(&game, "moves"), state(&game, "goos"), state(&game, "slots")));
    // It's won all the same, with a star
    while phase(&game) != "won" {
        if phase(&game) == "ask" { let goo = state(&game, "goos")[0].clone(); press_spot(&mut game, &format!("cup{goo}")); }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    assert_eq!((game.state()["trek"]["stars"][4].clone(), game.state()["trek"]["reached"].clone()), (json!(1), json!(6)));
    press_spot(&mut game, "on");
    assert_eq!(game.state()["trek"]["level"], 6);
}

#[test]
fn a_new_trick_is_shown_first_and_only_once() {
    let mut game = at(4, 1);
    let show = |game: &mut Player, seen: Value| {
        game.act(&json!(["set", { "phase": "won", "seen": seen }])).unwrap();
        press_spot(game, "on");
    };
    show(&mut game, json!(["circle"]));
    assert_eq!((phase(&game), game.state()["trick"].clone()), ("trick".into(), json!("hop")));
    while phase(&game) != "show" { game.frame(0.05).unwrap(); common::moment(&game); }
    assert!(follow(&mut game, 25.0), "the trick left everything where it can be followed");
    game.act(&json!(["set", { "trek": { "screen": "play", "page": 0, "level": 4, "reached": 5, "stars": [], "day": 0 } }])).unwrap();
    let seen = game.state()["seen"].clone();
    show(&mut game, seen);
    assert_eq!(phase(&game), "show");
}

#[test]
fn todays_show_is_the_same_for_everybody_and_a_saved_one_goes_on() {
    let moves = |game: &Player| game.state()["moves"].clone();
    let (one, mut two) = (at(0, 20_100), at(0, 20_100));
    assert_eq!(moves(&one), moves(&two));
    assert_ne!(moves(&one), moves(&at(0, 20_101)));
    for _ in 0..70 { two.frame(0.05).unwrap(); }
    let mut again = open("goo-shuffle", 0, 5).unwrap();
    assert!(again.restore(&two.save()).unwrap());
    again.set_today(20_100);
    for _ in 0..5 {
        while phase(&again) != "ask" { again.frame(0.05).unwrap(); }
        for goo in again.state()["goos"].as_array().unwrap().clone() {
            press_spot(&mut again, &format!("cup{goo}"));
            while phase(&again) == "lift" { again.frame(0.05).unwrap(); }
        }
    }
    assert_eq!(phase(&again), "won");
    assert_eq!(again.state()["diary"]["days"], json!([[20_100, 2]]));
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-shuffle", || {
        rounds(3, 3, 25.0);
    });
}
