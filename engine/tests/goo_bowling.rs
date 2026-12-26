//! Goo Bowling: its scores are those of real ten-pin bowling, every trick lane can be cleared, and rolling with care beats rolling
//! without.

mod common;
use common::{open, press_spot, read};
use fabric_engine_web::{Player, PointerPhase::{Down, Move, Up}};
use serde_json::{Value, json};

fn content(name: &str) -> Value {
    let game: Value = serde_json::from_str(&read("goo-bowling", "game.json")).unwrap();
    game["content"][name].clone()
}
fn number(of: &Value, name: &str) -> f64 {
    of[name].as_f64().unwrap_or_else(|| panic!("{name} is {}", of[name]))
}
fn quiet(seed: u64) -> Player {
    set_up(open("goo-bowling", 0, seed).unwrap())
}
fn set_up(mut game: Player) -> Player {
    let told: Vec<String> = content("tale").as_object().unwrap().keys().cloned().collect();
    game.act(&json!(["set", { "told": told, "reached": 60 }])).unwrap();
    game
}
fn lane(n: usize, seed: u64) -> Player {
    lane_in(quiet(seed), n)
}
fn lane_in(mut game: Player, n: usize) -> Player {
    press_spot(&mut game, "lanes");
    if n > 12 {
        game.act(&json!(["set", { "reached": n }])).unwrap();
        press_spot(&mut game, "play");
    } else {
        if n < 7 { press_spot(&mut game, "before"); }
        press_spot(&mut game, &format!("stop{n}"));
    }
    assert_eq!(game.state()["lane"], n);
    game
}

struct Luck(u64);
impl Luck {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        (self.0 >> 33) as f64 / (1u64 << 31) as f64
    }
    /// From -1 to 1, mostly near 0.
    fn off(&mut self) -> f64 {
        self.next() + self.next() - 1.0
    }
}

/// Rolls from a place, a way in radians, and how hard, with a trick or none, and waits until it's time for the next.
fn roll(game: &mut Player, x: f64, aim: f64, power: f64, trick: &str, lean: Option<(f64, f64, f64)>) {
    if game.state()["trick"] != trick {
        game.act(&json!(["set", { "trick": trick }])).unwrap();
    }
    game.act(&json!(["set", { "x": x, "aim": aim, "power": power, "charging": true }])).unwrap();
    game.key(" ").unwrap();
    game.key_up(" ");
    let mut seconds = 0.0;
    while game.state()["screen"] == "play" && game.state()["phase"] != "aim" {
        // It leans toward where it should get to, once it's past what's in the way
        let state = game.state();
        let mut hold = "";
        if let (Some((to, from, past)), "roll", [goo, ..]) = (lean, state["phase"].as_str().unwrap(), &state["goos"].as_array().unwrap()[..]) && number(goo, "z") < past && number(goo, "vz") < -2.0 && number(goo, "z") > from {
            let there = number(goo, "x") + number(goo, "vx") * (number(goo, "z") - from) / -number(goo, "vz");
            hold = if there > to + 0.08 { "ArrowLeft" } else if there < to - 0.08 { "ArrowRight" } else { "" };
        }
        if !hold.is_empty() { game.key(hold).unwrap(); }
        for _ in 0..if hold.is_empty() { 3 } else { 1 } { game.frame(0.033).unwrap(); common::moment(game); }
        seconds += if hold.is_empty() { 0.1 } else { 0.033 };
        if !hold.is_empty() { game.key_up(hold); }
        assert!(seconds < 16.0, "a roll never ends: {}", game.state());
    }
}

fn pins(state: &Value) -> Vec<(f64, f64)> {
    state["things"].as_array().unwrap().iter().filter(|t| t["show"] == "pin" && number(t, "up") > 0.75).map(|t| (number(t, "x"), number(t, "z"))).collect()
}

/// Aims at one of the pins that stand, a little to the side the others are on.
fn careful(game: &mut Player, luck: &mut Luck, tried: usize) {
    let state = game.state();
    let left = pins(&state);
    let tricks: Vec<String> = if state["mode"] == "ten" { state["players"][0]["tricks"].clone() } else { state["now"]["tricks"].clone() }.as_array().unwrap().iter().map(|t| t.as_str().unwrap().to_string()).collect();
    let middle = left.iter().map(|p| p.0).sum::<f64>() / left.len() as f64;
    let wide = left.iter().map(|p| (p.0 - middle).abs()).fold(0.0, f64::max);
    let front = left.iter().copied().max_by(|a, b| (a.1 - a.0.abs() * 0.1).total_cmp(&(b.1 - b.0.abs() * 0.1))).unwrap();
    let has = |name: &str| tricks.iter().any(|t| t == name);
    let trick = if left.len() < 10 && left.len() > 1 && wide > 1.0 && has("split") { "split" } else if left.len() > 1 && has("big") { "big" } else if left.len() > 2 && has("sticky") && state["mode"] != "ten" { "sticky" } else { "" };
    // Each miss tries another place to stand
    let x = if tried == 0 && left.len() >= 9 { 0.75 } else { luck.off() * 1.2 };
    let to = if trick == "split" { middle } else { front.0 + (middle - front.0).clamp(-0.3, 0.3) * 0.7 + luck.off() * 0.12 };
    let mut aim = (to - x).atan2(7.6 - front.1 - 0.4).clamp(-0.3, 0.3);
    // Around what stands in the way: past it on the open side first, then over to the pin
    let mut past = 7.0;
    let mut stand = x;
    for s in state["solids"].as_array().unwrap().iter().filter(|s| s["show"] == "wall" || s["show"] == "post") {
        let (at, z, half) = (number(s, "x"), number(s, "z"), number(s, "w") / 2.0 + 0.5);
        let there = stand + aim.tan() * (7.6 - z);
        if z > front.1 && (there - at).abs() < half {
            let side = if at.abs() < 0.2 { if luck.next() < 0.5 { 1.0 } else { -1.0 } } else { -at.signum() };
            let by = (at + side * (half + 0.12)).clamp(-1.7, 1.7);
            stand = by.clamp(-1.35, 1.35);
            aim = (by - stand).atan2(7.6 - z);
            past = z + 0.2;
        }
    }
    let power = if past < 7.0 { 0.45 } else { 0.75 } + luck.off() * 0.2;
    // Through a door that slides, once it will be out of the way
    let pace = 9.0 + power * 10.0;
    for _ in 0..120 {
        let time = number(&game.state(), "time");
        let open = state["doors"].as_array().unwrap().iter().all(|d| {
            let solid = &state["solids"][d[0].as_u64().unwrap() as usize];
            let far = 7.6 - number(solid, "z");
            let part = 0.5 - 0.5 * ((time + far / pace) / d[3].as_f64().unwrap() * std::f64::consts::TAU).cos();
            let at = d[1].as_f64().unwrap() + (d[2].as_f64().unwrap() - d[1].as_f64().unwrap()) * part;
            (stand + aim.tan() * far - at).abs() > number(solid, "w") / 2.0 + 0.55
        });
        if open { break; }
        game.frame(0.05).unwrap();
    }
    roll(game, stand, aim, power, trick, Some((to, front.1 + 0.4, past)));
}
/// Any way at all.
fn careless(game: &mut Player, luck: &mut Luck, _: usize) {
    roll(game, luck.off() * 1.35, luck.off() * 0.3, luck.next(), "", None);
}

type Hands = fn(&mut Player, &mut Luck, usize);
/// How many goos a lane takes, up to so many.
fn goos(n: usize, seed: u64, hands: Hands, most: usize) -> usize {
    goos_in(lane(n, seed), Luck(seed * 7919 + n as u64), hands, most)
}
fn goos_in(mut game: Player, mut luck: Luck, hands: Hands, most: usize) -> usize {
    for i in 0..most {
        hands(&mut game, &mut luck, i);
        if game.state()["screen"] == "end" { return i + 1; }
    }
    most + 1
}
fn at_once<T: Send>(jobs: usize, job: impl Fn(usize) -> T + Sync) -> Vec<T> {
    let job = &job;
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..6).map(|k| scope.spawn(move || (k..jobs).step_by(6).map(|i| (i, job(i))).collect::<Vec<_>>())).collect();
        let mut all: Vec<(usize, T)> = runs.into_iter().flat_map(|run| run.join().unwrap()).collect();
        all.sort_by_key(|(i, _)| *i);
        all.into_iter().map(|(_, t)| t).collect()
    })
}

#[test]
#[ignore = "It only prints how many goos each lane takes, for setting its stars"]
fn how_each_lane_goes() {
    let to: usize = std::env::var("LANES").ok().and_then(|v| v.parse().ok()).unwrap_or(12);
    let from: usize = std::env::var("FROM").ok().and_then(|v| v.parse().ok()).unwrap_or(1);
    for n in from..=to {
        let began = std::time::Instant::now();
        let mut well = at_once(8, |i| goos(n, 1 + i as u64, careful, 8));
        let mut badly = at_once(4, |i| goos(n, 1 + i as u64, careless, 8));
        well.sort();
        badly.sort();
        let level = lane(n, 1).state()["now"].clone();
        println!("  {} {}", level["parts"], level["tricks"]);
        println!("{n} {} {} careful {well:?} careless {badly:?} {:?}", level["name"], level["stars"], began.elapsed());
    }
    for (name, hands) in [("careful", careful as Hands), ("careless", careless)] {
        println!("ten {name}: {:?}", at_once(8, |i| ten(1 + i as u64, hands)));
    }
}

/// The score of ten frames alone.
fn ten(seed: u64, hands: Hands) -> i64 {
    let mut game = quiet(seed);
    press_spot(&mut game, "alone");
    let mut luck = Luck(seed);
    let mut frame = (-1, 0);
    for _ in 0..22 {
        let state = game.state();
        if state["screen"] == "end" { return state["best"].as_i64().unwrap(); }
        let now = state["frame"].as_i64().unwrap();
        frame = if now == frame.0 { (now, frame.1 + 1) } else { (now, 0) };
        hands(&mut game, &mut luck, frame.1);
    }
    let state = game.state();
    assert_eq!(state["screen"], "end", "ten frames never end");
    state["best"].as_i64().unwrap()
}

#[test]
#[ignore = "It only prints one lane, roll by roll"]
fn one_lane() {
    let n: usize = std::env::var("LANE").unwrap().parse().unwrap();
    let mut game = lane(n, 1);
    let mut luck = Luck(3);
    for i in 0..4 {
        careful(&mut game, &mut luck, i);
        let state = game.state();
        println!("{} {}", state["note"], pins(&state).len());
        for t in state["things"].as_array().unwrap() { println!("  {} {:.2},{:.2},{:.2} up {:.2} home {}", t["show"], number(t, "x"), number(t, "y"), number(t, "z"), number(t, "up"), t["home"]); }
    }
}

#[test]
fn every_lane_can_be_cleared_and_care_takes_fewer_goos() {
    let most = 9;
    let hand = content("lanes").as_array().unwrap().clone();
    // Every lane made by hand, and the first six without end
    let all = at_once(18, |i| {
        // Up to three tries, until one is worth two stars
        let enough = hand.get(i).map_or(most, |lane| lane["stars"][1].as_u64().unwrap() as usize);
        let mut well = Vec::new();
        while well.len() < 3 && well.last().is_none_or(|n| *n > enough) { well.push(goos(i + 1, 1 + well.len() as u64, careful, most)); }
        (well, goos(i + 1, 1, careless, most))
    });
    let (mut well, mut badly) = (0, 0);
    for (i, (care, none)) in all.iter().enumerate() {
        assert!(*care.iter().min().unwrap() <= most, "nobody clears lane {}: {care:?}", i + 1);
        if let Some(lane) = hand.get(i) {
            assert!(*care.iter().min().unwrap() <= lane["stars"][1].as_u64().unwrap() as usize, "lane {} takes {care:?}, and two stars {}", i + 1, lane["stars"]);
        }
        well += care.iter().sum::<usize>() / care.len();
        badly += none;
    }
    println!("goos: careful {well}, careless {badly}");
    assert!(badly > well * 2, "careful {well}, careless {badly}");
}

/// Somebody who aims for the front pin, but not exactly, and doesn't lean.
fn fair(game: &mut Player, luck: &mut Luck, _: usize) {
    let left = pins(&game.state());
    let front = left.iter().copied().max_by(|a, b| a.1.total_cmp(&b.1)).unwrap();
    let x = 0.6 + luck.off() * 0.3;
    let aim = (front.0 - x).atan2(7.6 - front.1) + (luck.off() + luck.off()) * 0.02;
    roll(game, x, aim, 0.7 + luck.off() * 0.2, "", None);
}

#[test]
fn care_scores_much_more_at_ten_pins() {
    let hands: [Hands; 3] = [careful, fair, careless];
    let all = at_once(9, |i| ten(1 + i as u64 / 3, hands[i % 3]));
    let of = |k: usize| all.iter().skip(k).step_by(3).sum::<i64>() / 3;
    println!("careful, fair, careless: {} {} {} from {all:?}", of(0), of(1), of(2));
    // The careful one steers better than anybody can, so it's the fair one that says how hard it is
    assert!(of(0) > of(1) + 20 && of(1) > of(2) + 30, "{} {} {}", of(0), of(1), of(2));
    assert!((90..230).contains(&of(1)), "a fair player scores {}", of(1));
}

#[test]
fn each_of_the_computers_players_is_better_than_the_one_before() {
    let all = at_once(9, |i| {
        let mut game = quiet(1 + i as u64 / 3);
        press_spot(&mut game, &format!("foe{}", i % 3 + 1));
        let mut luck = Luck(5 + i as u64);
        let mut seconds = 0.0;
        while game.state()["screen"] == "play" && seconds < 900.0 {
            if game.state()["turn"] == 0 && game.state()["phase"] == "aim" { careless(&mut game, &mut luck, 0); } else { game.frame(0.05).unwrap(); seconds += 0.05; }
        }
        assert_eq!(game.state()["screen"], "end", "the game never ends");
        let rolls: Vec<i64> = game.state()["players"][1]["rolls"].as_array().unwrap().iter().map(|r| r.as_i64().unwrap()).collect();
        score(&rolls)
    });
    let of = |k: usize| all.iter().skip(k).step_by(3).sum::<i64>() / 3;
    println!("the computer's: {} {} {} from {all:?}", of(0), of(1), of(2));
    assert!(of(0) < of(1) && of(1) < of(2), "{} {} {}", of(0), of(1), of(2));
}

/// The score sheet after some rolls, as a game that's just ending shows it.
fn score(rolls: &[i64]) -> i64 {
    let mut game = quiet(1);
    press_spot(&mut game, "alone");
    let mut player = game.state()["players"][0].clone();
    player["rolls"] = json!(rolls);
    game.act(&json!(["set", { "players": [player] }])).unwrap();
    let status = game.status();
status.unwrap().status.rsplit("Score: ").next().unwrap().trim().parse().unwrap()
}

#[test]
fn it_scores_like_real_bowling() {
    assert_eq!(score(&[10; 12]), 300);
    assert_eq!(score(&[9, 1].repeat(10).into_iter().chain([9]).collect::<Vec<_>>()), 190);
    assert_eq!(score(&[5; 21]), 150);
    assert_eq!(score(&[9, 0].repeat(10)), 90);
    // A game from a rule book, with strikes, spares, and a full last frame
    assert_eq!(score(&[10, 7, 3, 9, 0, 10, 0, 8, 8, 2, 0, 6, 10, 10, 10, 8, 1]), 167);
    assert_eq!(score(&[1, 4, 4, 5, 6, 4, 5, 5, 10, 0, 1, 7, 3, 6, 4, 10, 2, 8, 6]), 133);
}

#[test]
fn friends_take_turns_and_the_computer_rolls_by_itself() {
    let mut game = quiet(4);
    press_spot(&mut game, "friends3");
    let mut luck = Luck(9);
    let mut turns = Vec::new();
    for _ in 0..12 {
        turns.push(game.state()["turn"].as_i64().unwrap());
        careless(&mut game, &mut luck, 0);
    }
    turns.dedup();
    assert!(turns.starts_with(&[0, 1, 2, 0]), "{turns:?}");

    let mut game = quiet(4);
    press_spot(&mut game, "foe2");
    while game.state()["turn"] == 0 { careless(&mut game, &mut luck, 0); }
    let mut seconds = 0.0;
    while game.state()["turn"] == 1 {
        game.frame(0.033).unwrap();
        seconds += 0.033;
        assert!(seconds < 40.0, "the computer never rolls: {}", game.state());
    }
    assert!(!game.state()["players"][1]["rolls"].as_array().unwrap().is_empty() && game.state()["frame"] == 1);
}

/// Whatever goes over the end of the lane falls into the pit and stays there, however hard it's rolled.
#[test]
fn a_goo_falls_into_the_pit_and_never_comes_back() {
    // (Past the pins on either side, and through them)
    let rolls = [("", 1.0, 1.55), ("", 0.0, -1.5), ("big", 1.0, 0.0), ("split", 1.0, 0.0), ("sticky", 1.0, 0.3), ("", 0.6, 0.0)];
    at_once(rolls.len(), |i| {
        let (trick, power, x) = rolls[i];
        let mut game = quiet(2);
        press_spot(&mut game, "alone");
        game.act(&json!(["set", { "trick": trick, "x": x, "aim": 0.0, "power": power, "charging": true }])).unwrap();
        game.key(" ").unwrap();
        game.key_up(" ");
        let mut fell = std::collections::BTreeSet::new();
        let mut lowest = f64::MAX;
        while game.state()["phase"] == "roll" {
            game.frame(0.0167).unwrap();
            let state = game.state();
            for (k, goo) in state["goos"].as_array().unwrap().iter().enumerate() {
                if number(goo, "z") < -15.5 { fell.insert(k); }
                assert!(!fell.contains(&k) || number(goo, "z") < -15.0, "{trick:?} at {power} came back out: {goo}");
                if fell.contains(&k) { lowest = lowest.min(number(goo, "y") - number(goo, "size") / 2.0); }
            }
        }
        assert!(!fell.is_empty(), "{trick:?} at {power} never reached the end: {}", game.state()["goos"]);
        // (It may lie on the pins that fell in before it)
        assert!(lowest < -0.5, "{trick:?} at {power} never fell: {lowest}");
    });
}

/// The goos on the benches jump for a strike and not for a miss, and the rest of the time they sit and watch.
#[test]
fn the_crowd_cheers_for_a_strike() {
    let mut game = quiet(1);
    press_spot(&mut game, "alone");
    let glad = |game: &mut Player, parts: Value| {
        game.act(&json!(["set", parts])).unwrap();
        // (How high the goos on the benches are over a while)
        let high = |game: &mut Player| (0..20).map(|_| { game.frame(0.05).unwrap(); common::moment(game); game.animate(0.05); game.items(false).unwrap(); game.scene().unwrap().solids.iter().map(|s| s.at[1]).filter(|y| *y < 3.0).sum::<f32>() }).fold(f32::MIN, f32::max);
        high(game)
    };
    let still = glad(&mut game, json!({ "phase": "after", "hush": 9.0, "note": "0", "note_time": 0.0 }));
    let strike = glad(&mut game, json!({ "phase": "after", "hush": 9.0, "note": "Strike!", "note_time": 9.0 }));
    assert!(strike > still + 10.0, "they don't jump: {still} and then {strike}");
}

// (The wobble from hitting a pin went on into the next turn, and stretched the waiting goo into a spike)
#[test]
fn a_goo_that_hit_a_pin_waits_for_its_next_roll_in_its_own_shape() {
    let mut game = quiet(3);
    press_spot(&mut game, "alone");
    let mut wobbled = false;
    // A little to the side, then up
    game.pointer(Down, 0.5, 1.2).unwrap();
    game.pointer(Move, 0.56, 1.2).unwrap();
    game.pointer(Up, 0.56, 1.2).unwrap();
    assert!(number(&game.state(), "x") > 0.1);
    game.pointer(Down, 0.5, 1.2).unwrap();
    game.pointer(Move, 0.5, 1.0).unwrap();
    game.pointer(Move, 0.5, 0.8).unwrap();
    game.pointer(Up, 0.5, 0.8).unwrap();
    assert_eq!(game.state()["phase"], "roll");
    for _ in 0..1200 {
        game.frame(0.02).unwrap();
        wobbled |= number(&game.state(), "hurt") > 0.0;
        if game.state()["phase"] == "aim" { break; }
    }
    assert!(wobbled, "it never hit a pin");
    assert_eq!((game.state()["phase"].clone(), number(&game.state(), "hurt")), (json!("aim"), 0.0));
    assert_eq!((number(&game.state(), "x"), number(&game.state(), "aim")), (0.0, 0.0), "it waits where the last roll began");
}

#[test]
fn a_finger_moves_aims_and_rolls_and_a_game_goes_on_when_its_opened_again() {
    let mut game = quiet(2);
    press_spot(&mut game, "alone");
    game.touch(1, Down, 0.5, 1.1).unwrap();
    game.touch(1, Move, 0.6, 1.1).unwrap();
    let x = number(&game.state(), "x");
    assert!(x > 0.3, "it stands at {x}");
    game.touch(1, Up, 0.6, 1.1).unwrap();
    assert_eq!(game.state()["phase"], "aim", "sideways only moves it");
    game.touch(1, Down, 0.5, 1.2).unwrap();
    for i in 1..8 { game.touch(1, Move, 0.5 - 0.01 * i as f32, 1.2 - 0.05 * i as f32).unwrap(); }
    assert!(number(&game.state(), "aim") < -0.02 && number(&game.state(), "power") > 0.6);
    game.touch(1, Up, 0.43, 0.85).unwrap();
    assert_eq!(game.state()["phase"], "roll");
    let mut seconds = 0.0;
    while game.state()["phase"] != "aim" { game.frame(0.033).unwrap(); seconds += 0.033; assert!(seconds < 16.0); }
    let mut again = open("goo-bowling", 0, 2).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state()["players"], game.state()["players"]);
    roll(&mut again, 0.0, 0.0, 0.7, "", None);
    assert!(again.state()["players"][0]["rolls"].as_array().unwrap().len() > game.state()["players"][0]["rolls"].as_array().unwrap().len());
}

/// Whatever is pressed once the last pin is down, before the end card, a lane's stars and a game's score stay.
#[test]
fn no_press_before_the_end_card_loses_a_lane_or_a_score() {
    // (A goo that's still rolling can be called back)
    let down = |state: &Value| state["things"].as_array().unwrap().iter().filter(|t| t["show"] == "pin").all(|t| number(t, "up") < 0.5);
    common::keeps_its_wins_from("goo-bowling", down, || { assert!(goos(1, 1, careful, 12) <= 12); });
    common::keeps_its_wins_from("goo-bowling", |state| state["phase"] == "after" && state["frame"] == 9, || { ten(1, fair); });
}

/// Whether a made lane is one that anybody who's careful gets through: every try takes a fair number of goos.
fn clears(n: usize, tries: u64) -> Result<Vec<usize>, String> {
    let now = lane(n, 1).state()["now"].clone();
    let all: Vec<usize> = (1..=tries).map(|seed| goos(n, seed, careful, 10)).collect();
    let two_stars = now["stars"][1].as_u64().unwrap() as usize;
    if all.iter().any(|n| *n > 10) || *all.iter().min().unwrap() > two_stars { Err(format!("lane {n} takes {all:?}: {now}")) } else { Ok(all) }
}

#[test]
fn some_made_lanes_can_be_cleared() {
    // (Lane 230 is one of the first ones the other way round)
    let all = at_once(8, |i| clears([19, 24, 45, 55, 90, 150, 212, 230][i], 1));
    assert!(all.iter().all(Result::is_ok), "{all:#?}");
}

#[test]
#[ignore = "It takes a while: every lane of the lane maker's, and as many the other way round"]
fn every_made_lane_can_be_cleared() {
    let all = at_once(400, |i| clears(13 + i, 3));
    let wrong: Vec<_> = all.iter().filter_map(|a| a.as_ref().err()).collect();
    println!("{} of 400 lanes are cleared", 400 - wrong.len());
    assert!(wrong.is_empty(), "{wrong:#?}");
}

#[test]
#[ignore = "It finds the seeds for `cleared` in game.json: run it after a change to the lane maker or to how a goo rolls"]
fn prints_the_lanes_that_can_be_cleared() {
    let (data, script): (Value, String) = (serde_json::from_str(&read("goo-bowling", "game.json")).unwrap(), read("goo-bowling", "script.rhai"));
    let good = at_once(200, |k| {
        (1..200).find(|seed| {
            let mut data = data.clone();
            data["content"]["cleared"][k] = json!(seed);
            let data = data.to_string();
            // As it is, and the other way round
            [13 + k, 213 + k].into_iter().all(|n| {
                let mut all = Vec::new();
                for luck in 1..=5 {
                    let game = set_up(Player::new(&data, &script, 0, luck, "").unwrap());
                    all.push(goos_in(lane_in(game, n), Luck(luck * 7919 + n as u64), careful, 8));
                    if all.last() == Some(&9) { return false; }
                }
                all.sort();
                all[2] <= 5
            })
        }).unwrap_or(0)
    });
    println!("SEEDS {}", json!(good));
}

#[test]
fn a_demo_plays_by_itself() {
    let mut game = open("goo-bowling", 0, 3).unwrap();
    game.set_demo(true);
    let mut rolled = std::collections::BTreeSet::new();
    let (mut leaned, mut split, mut frames, mut aimed, mut shortest) = ([false; 2], false, 0, 0.0_f64, f64::MAX);
    let step = |game: &mut Player, frames: &mut usize| {
        game.frame(0.05).unwrap();
        *frames += 1;
        assert!(*frames < 60_000, "the demo is stuck: {}", game.state());
        game.state()
    };
    // A whole match of ten pins
    let mut state = step(&mut game, &mut frames);
    while state["screen"] != "end" {
        let was = state["phase"].clone();
        state = step(&mut game, &mut frames);
        let turn = state["turn"].as_u64().unwrap() as usize;
        if state["phase"] == "aim" { aimed += 0.05; }
        if state["phase"] == "roll" {
            if was == "aim" { shortest = shortest.min(aimed); aimed = 0.0; }
            rolled.insert((turn, state["trick"].as_str().unwrap().to_string()));
            leaned[turn] |= number(&state, "lean") != 0.0;
            split |= state["goos"].as_array().unwrap().len() == 2;
        }
        // (Nothing pressed reaches it, and no story waits to be read)
        assert!(!game.pointer(Down, 0.5, 1.2).unwrap() && !game.key(" ").unwrap());
        assert!(state["talk"].as_array().is_none_or(|t| t.is_empty()), "the story shows: {state}");
    }
    let scores: Vec<i64> = state["players"].as_array().unwrap().iter().map(|p| {
        let rolls: Vec<i64> = p["rolls"].as_array().unwrap().iter().map(|r| r.as_i64().unwrap()).collect();
        score(&rolls)
    }).collect();
    println!("the demo scored {scores:?}, rolled {rolled:?}, aimed at least {shortest:.2}s");
    assert_eq!(state["foe"], 2, "it isn't the goo in the middle");
    assert!(scores.iter().all(|s| (50..200).contains(s)), "it doesn't roll like an ordinary player: {scores:?}");
    for turn in 0..2 {
        for trick in ["", "big", "split", "sticky"] { assert!(rolled.contains(&(turn, trick.to_string())), "side {turn} never rolled {trick:?}: {rolled:?}"); }
    }
    assert!(split, "a goo never split");
    assert_eq!(leaned, [true; 2], "a side never curved");
    assert!(shortest > 1.8, "it rolled after only {shortest}s");
    // Then some trick lanes, and another match
    let (mut lanes, mut mapped) = (std::collections::BTreeSet::new(), false);
    while !(state["mode"] == "ten" && state["screen"] == "play") {
        state = step(&mut game, &mut frames);
        mapped |= state["screen"] == "map";
        if state["mode"] == "lane" { lanes.insert(state["lane"].as_i64().unwrap()); }
    }
    assert!(mapped, "the map never showed");
    assert_eq!(lanes.into_iter().collect::<Vec<_>>(), [5, 8, 11]);
    assert_eq!(state["players"][0]["rolls"].as_array().unwrap().len(), 0, "no new match began");
}
