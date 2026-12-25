//! Goo Curling: whole matches between goos and people, on every rink.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

const RINKS: usize = 8;

fn num(value: &Value) -> f64 { value.as_f64().unwrap() }

/// A match on a rink, against a goo, or between two people (`foe` is None).
fn begin(rink: usize, foe: Option<usize>, seed: u64) -> Player {
    let mut game = open("goo-curling", 0, seed).unwrap();
    press_spot(&mut game, if foe.is_some() { "solo" } else { "two" });
    let mut vs = game.state()["vs"].clone();
    vs["arena"] = rink.into();
    vs["foe"] = foe.unwrap_or(0).into();
    game.act(&json!(["set", { "vs": vs }])).unwrap();
    press_spot(&mut game, "play");
    game
}

/// A hand on the phone: how far off its aim is at the target, and how much too hard or soft it pulls, on average.
#[derive(Clone, Copy)]
struct Hand { off: f64, pace: f64 }
const STEADY: Hand = Hand { off: 0.16, pace: 0.015 };

fn bell(random: &mut Random) -> f64 { ((0..4).map(|_| random.part()).sum::<f64>() - 2.0) * 1.7 }

/// The speed that stops a goo that far away: it loses 0.75 a second and 0.12 of its speed.
fn speed_for(far: f64) -> f64 {
    let (mut low, mut high) = (2.0, 9.0);
    for _ in 0..30 {
        let v = (low + high) / 2.0;
        if v / 0.12 - 0.75 / 0.0144 * f64::ln(1.0 + 0.16 * v) < far { low = v } else { high = v }
    }
    low
}

/// Pulls back and lets go, as a finger does.
fn pull(game: &mut Player, aim: f64, speed: f64) {
    let power = ((speed - 3.4) / 5.0).clamp(0.05, 1.0);
    let to = ((0.5 - aim / 0.42) as f32, (0.95 + 0.04 + power * 0.42) as f32);
    game.pointer(PointerPhase::Down, 0.5, 0.95).unwrap();
    game.pointer(PointerPhase::Move, to.0, to.1).unwrap();
    game.pointer(PointerPhase::Up, to.0, to.1).unwrap();
    assert_eq!(game.state()["phase"], "slide", "it didn't let go");
}

/// Slides at the middle of the target, or straight at the other side's goo when that's close to it.
fn slide(game: &mut Player, about: &Value, hand: Hand, random: &mut Random) {
    let state = game.state();
    let step = state["step"].as_u64().unwrap() as usize;
    let place = |at: &Value| (num(&at[0]), num(&at[1]));
    let (tx, tz) = match (about["moves"].as_array(), about["targets"].as_array()) {
        (Some(all), _) => place(&all[(step + 1) % all.len()]),
        (_, Some(all)) => place(&all[step % 2]),
        _ => (0.0, -15.0),
    };
    let near = |g: &Value| (num(&g["x"]) - tx).hypot(num(&g["z"]) - tz);
    let closest = state["goos"].as_array().unwrap().iter().min_by(|a, b| near(a).total_cmp(&near(b))).cloned();
    let (x, z, more) = match closest {
        Some(g) if g["side"] != state["turn"] && near(&g) < 1.2 => (num(&g["x"]), num(&g["z"]), 1.4),
        _ => (tx, tz, 0.0),
    };
    // (A person looks at the flags, and allows for the wind)
    let x = x - num(&state["wind"]) * 12.0;
    pull(game, (x / -z).atan() + bell(random) * hand.off / 15.0, (speed_for(x.hypot(z)) + more) * (1.0 + bell(random) * hand.pace));
}

/// Plays a match out, and gives who won, the points of each side, and how many seconds it took.
fn play(game: &mut Player, hands: [Option<Hand>; 2], seed: u64) -> (i64, [i64; 2], f64) {
    let data: Value = serde_json::from_str(&read("goo-curling", "game.json")).unwrap();
    let about = &data["content"]["arenas"][game.state()["vs"]["arena"].as_u64().unwrap() as usize];
    let mut random = Random::new(seed);
    for i in 0..60_000 {
        if i % 4 == 0 {
            let state = game.state();
            if state["vs"]["screen"] == "over" { return (state["vs"]["winner"].as_i64().unwrap(), [0, 1].map(|s| state["points"][s].as_i64().unwrap()), f64::from(i) * 0.05); }
            let side = state["turn"].as_u64().unwrap() as usize - 1;
            if state["phase"] == "aim" && let Some(hand) = hands[side] { slide(game, about, hand, &mut random); }
        }
        game.frame(0.05).unwrap(); common::moment(&game);
    }
    panic!("a match never ends: {}", game.state());
}

fn sums(all: &[(i64, [i64; 2], f64)]) -> (usize, [i64; 2]) {
    (all.iter().filter(|one| one.0 == 1).count(), [0, 1].map(|s| all.iter().map(|one| one.1[s]).sum()))
}

#[test]
fn neither_side_has_an_advantage() {
    // Two people as good as each other, on every rink
    let all = many(RINKS * 8, |i| play(&mut begin(i % RINKS, None, i as u64 * 13 + 1), [Some(STEADY); 2], i as u64 + 900));
    let (blue, points) = sums(&all);
    println!("blue won {blue} of {}, points {points:?}, {:.0} s on average", all.len(), all.iter().map(|one| one.2).sum::<f64>() / all.len() as f64);
    assert!((all.len() * 37 / 100..=all.len() * 63 / 100).contains(&blue), "blue won {blue} of {}", all.len());
    assert!((0.42..0.58).contains(&(points[0] as f64 / (points[0] + points[1]) as f64)), "{points:?}");
}

#[test]
fn each_goo_is_clearly_harder_than_the_one_before() {
    // (The points tell more than who won, with so few matches)
    let went = [0, 1, 2].map(|foe| {
        let (mine, points) = sums(&many(RINKS * 2, |i| play(&mut begin(i % RINKS, Some(foe), i as u64 * 7 + 3), [Some(STEADY), None], i as u64 + 77)));
        println!("a steady hand won {mine} of 16 against goo {foe}, points {points:?}");
        (mine, points[0] as f64 / (points[0] + points[1]) as f64)
    });
    assert!(went[0].1 > went[1].1 + 0.12 && went[1].1 > went[2].1 + 0.08, "{went:?}");
    assert!(went[0].0 >= 11, "the easy goo is too hard: {went:?}");
    assert!(went[2].0 >= 1, "the hard goo can't be beaten: {went:?}");
}

/// A goo slid straight up the middle of the plain rink, with a finger that sweeps beside it, straight ahead, or not at all.
fn swept(side: Option<f32>) -> (f64, f64) {
    let mut game = begin(0, None, 5);
    while game.state()["phase"] != "aim" { game.frame(0.05).unwrap(); }
    pull(&mut game, 0.0, speed_for(12.0));
    game.act(&json!(["wait", 0.5])).unwrap();
    if let Some(side) = side { game.pointer(PointerPhase::Down, 0.5 + side, 1.1).unwrap(); }
    while game.state()["phase"] == "slide" { game.frame(0.02).unwrap(); }
    let goo = game.state()["goos"][0].clone();
    (num(&goo["x"]), -num(&goo["z"]))
}

#[test]
fn sweeping_takes_a_goo_further_and_to_the_side() {
    let (none, straight, left, right) = (swept(None), swept(Some(0.0)), swept(Some(-0.3)), swept(Some(0.3)));
    assert!((none.1 - 12.0).abs() < 0.2, "it went {none:?}");
    assert!(straight.1 > none.1 + 0.8 && straight.1 < none.1 + 4.0 && straight.0.abs() < 0.05, "{none:?} {straight:?}");
    assert!(left.0 < -0.4 && right.0 > 0.4 && (left.0 + right.0).abs() < 0.05, "{left:?} {right:?}");
}

/// Every goo has sweepers, who are seen at work in nearly all of its slides.
#[test]
fn every_goo_sweeps_its_slides() {
    let all = many(16, |i| {
        let mut game = begin(i % RINKS, Some(i % 4), i as u64 + 40);
        let (mut slides, mut swept, mut long, mut last) = (0, 0, 0, 0.0);
        for _ in 0..6_000 {
            let state = game.state();
            if state["phase"] == "aim" && state["turn"] == 1 { pull(&mut game, 0.12, 4.0); }
            let (was, state) = (state["phase"] == "slide", game.state());
            if state["turn"] == 2 && state["phase"] == "slide" {
                if !was || last == 0.0 { slides += 1; last = 0.0; }
                last += 0.05;
                if state["sweeping"] == true { long += 1; }
            } else if last > 0.0 { swept += usize::from(long >= 6); (long, last) = (0, 0.0); if slides == 3 { break; } }
            game.frame(0.05).unwrap();
        }
        (slides, swept)
    });
    for foe in 0..4 {
        let (slides, swept) = all.iter().skip(foe).step_by(4).fold((0, 0), |sum, one| (sum.0 + one.0, sum.1 + one.1));
        assert!(slides == 12 && swept * 6 >= slides * 5, "goo {foe} swept in {swept} of {slides} slides");
    }
}

#[test]
fn a_match_can_be_played_with_keys_alone() {
    let mut game = open("goo-curling", 0, 3).unwrap();
    press_spot(&mut game, "two");
    press_spot(&mut game, "play");
    let mut swept = 0;
    for i in 0..40_000 {
        let state = game.state();
        if state["vs"]["screen"] == "over" {
            assert!(swept > 8, "it was only swept {swept} times");
            return;
        }
        // (The second player has the other controller)
        let mark = if state["turn"] == 1 { "" } else { "2:" };
        if state["phase"] == "aim" {
            let key = format!("{mark}ArrowUp");
            game.key(&key).unwrap();
            game.frame(0.05).unwrap();
            game.key_up(&key);
            let key = format!("{mark}Enter");
            game.key(&key).unwrap();
            game.key_up(&key);
            assert_eq!(game.state()["phase"], "slide");
        } else if state["phase"] == "slide" && i % 90 == 40 {
            let before = num(&state["breath"]);
            game.key(" ").unwrap();
            game.frame(0.05).unwrap();
            game.key_up(" ");
            swept += usize::from(num(&game.state()["breath"]) < before);
        }
        game.frame(0.05).unwrap();
    }
    panic!("the match never ends");
}

#[test]
fn the_cup_keeps_what_was_won_and_a_lost_match_takes_nothing() {
    let mut game = open("goo-curling", 0, 9).unwrap();
    for n in 0..RINKS {
        press_spot(&mut game, "cup");
        press_spot(&mut game, &format!("stop{}", n + 1));
        while game.spots().iter().any(|s| s.id == "skip") { press_spot(&mut game, "skip"); }
        for won in [false, true] {
            // The last goo of the match has come to rest, close to the middle
            let goo = |side: i64| json!({ "x": 0.0, "y": 0.31, "z": -14.9, "vx": 0, "vy": 0, "vz": 0, "size": 0.62, "side": side, "id": 1, "rest": true, "on": true });
            game.act(&json!(["set", { "goos": [goo(if won { 1 } else { 2 })], "round": 2, "points": [0, 0], "thrown": 7, "phase": "rest", "wait": 0.0, "step": 6 }])).unwrap();
            for _ in 0..400 { if game.state()["vs"]["screen"] == "over" { break; } game.frame(0.05).unwrap(); }
            while game.spots().iter().any(|s| s.id == "skip") { press_spot(&mut game, "skip"); }
            for _ in 0..30 { game.frame(0.05).unwrap(); }
            let vs = game.state()["vs"].clone();
            assert_eq!(vs["stars"].as_array().unwrap().len(), n + usize::from(won), "after match {}", n + 1);
            // It's all there when the game is opened again
            let saved = game.save();
            game = open("goo-curling", 0, 9).unwrap();
            assert!(game.restore(&saved).unwrap());
            assert_eq!(game.state()["vs"], vs);
            press_spot(&mut game, if won { "menu" } else { "again" });
        }
    }
    assert_eq!(game.state()["vs"]["hats"].as_array().unwrap().len(), RINKS + 1);
}

#[test]
fn a_slide_goes_on_the_same_after_the_game_is_opened_again() {
    for rink in 0..RINKS {
        let mut game = begin(rink, None, 4);
        while game.state()["phase"] != "aim" { game.frame(0.05).unwrap(); }
        pull(&mut game, 0.02, speed_for(15.0));
        game.act(&json!(["wait", 1.0])).unwrap();
        let mut again = open("goo-curling", 0, 4).unwrap();
        assert!(again.restore(&game.save()).unwrap());
        for _ in 0..300 { game.frame(0.02).unwrap(); again.frame(0.02).unwrap(); }
        assert_eq!(game.state()["goos"], again.state()["goos"], "on rink {rink}");
    }
}

/// Each match of the cup plays on to its end after its story.
#[test]
fn every_cup_match_plays_on_after_its_story() { many(RINKS, |n| play(&mut cup_at("goo-curling", n, 4), [Some(STEADY), None], n as u64)); }

/// A shaky hand wins against the cup's hardest goos in the end, and for others nothing changes.
#[test]
fn nobody_is_stuck_in_the_cup() {
    let shaky = Hand { off: 1.0, pace: 0.09 };
    let tries = many(2, |i| { let n = HARDEST[i]; wins_in_the_end("goo-curling", n, n as u64 + 3, 12, |game, seed| { play(game, [Some(shaky), None], seed); }) });
    println!("a shaky hand wins after {tries:?} matches");
    stays_the_same("goo-curling", 7, 5, |game, seed| { play(game, [Some(STEADY), None], seed); });
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-curling", || {
        let won = (1..=6).any(|seed| {
            let mut game = begin(0, Some(0), seed);
            let mut vs = game.state()["vs"].clone();
            (vs["mode"], vs["round"]) = ("cup".into(), 0.into());
            game.act(&json!(["set", { "vs": vs }])).unwrap();
            play(&mut game, [Some(STEADY), None], seed).0 == 1
        });
        assert!(won);
    });
}

#[test]
fn a_demo_plays_a_whole_match_by_itself() {
    let mut game = open("goo-curling", 0, 3).unwrap();
    game.set_demo(true);
    let (mut thrown, mut swept, mut frames) = ([false; 2], false, 0);
    while game.state()["vs"]["screen"] != "over" {
        game.frame(0.05).unwrap();
        let state = game.state();
        if state["phase"] == "slide" { thrown[state["turn"].as_u64().unwrap() as usize - 1] = true; }
        swept |= state["sweeping"] == true;
        frames += 1;
        assert!(frames < 40_000, "the match never ended: {state}");
        // (Nothing pressed reaches it)
        assert!(!game.pointer(PointerPhase::Down, 0.5, 0.95).unwrap());
    }
    assert_eq!(game.state()["vs"]["foe"], 3, "it isn't the hardest goo");
    assert_eq!(thrown, [true; 2], "a side never slid");
    assert!(swept, "the brooms were never used");
    for _ in 0..200 { game.frame(0.05).unwrap(); }
    assert_eq!(game.state()["vs"]["screen"], "play", "no next match began");
    assert_eq!(game.state()["vs"]["arena"], 1);
}

#[test]
fn a_demo_pressed_in_a_match_starts_its_own() {
    let mut game = begin(2, None, 3);
    game.set_demo(true);
    game.frame(0.05).unwrap();
    let vs = game.state()["vs"].clone();
    assert_eq!((vs["mode"].as_str(), vs["foe"].as_u64(), vs["screen"].as_str()), (Some("solo"), Some(3), Some("play")));
}
