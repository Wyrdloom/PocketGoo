//! Goo Tug: whole matches on the beat, in every place.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

const PLACES: usize = 8;
const KEYS: [[&str; 3]; 2] = [["ArrowLeft", "ArrowDown", "ArrowRight"], ["a", "s", "d"]];

fn num(value: &Value) -> f64 { value.as_f64().unwrap() }

/// A match in a place, against a goo, or between two people (`foe` is None).
fn begin(place: usize, foe: Option<usize>, seed: u64) -> Player {
    let mut game = open("goo-tug", 0, seed).unwrap();
    press_spot(&mut game, if foe.is_some() { "solo" } else { "two" });
    let mut vs = game.state()["vs"].clone();
    vs["arena"] = place.into();
    vs["foe"] = foe.unwrap_or(0).into();
    game.act(&json!(["set", { "vs": vs }])).unwrap();
    press_spot(&mut game, "play");
    game
}

/// How long a beat of a place is, and how many there are before the call.
fn beat_of(state: &Value, places: &Value) -> (f64, usize) {
    let place = &places[state["vs"]["arena"].as_u64().unwrap() as usize];
    let falls = num(&state["falls"][0]) + num(&state["falls"][1]);
    (60.0 / (num(&place["pace"]) * if place["faster"] == true { 1.0 + 0.13 * falls } else { 1.0 }), place["build"].as_u64().unwrap() as usize)
}
fn places() -> Value { serde_json::from_str::<Value>(&read("goo-tug", "game.json")).unwrap()["content"]["arenas"].clone() }

#[derive(Clone, Copy, PartialEq)]
enum Way {
    /// On the beat within so many seconds, calling whatever beats how the other side stands.
    Reads(f64),
    /// On the beat within so many seconds, calling anything.
    Guesses(f64),
    /// As fast as it can, seven times a second.
    Fast,
    /// Any time, any pad.
    Careless,
}

/// One side's hands.
struct Hand { side: usize, way: Way, random: Random, next: usize, zero: f64, off: f64, until: f64, taps: usize }

impl Hand {
    fn new(side: usize, way: Way, seed: u64) -> Self { Self { side, way, random: Random::new(seed), next: 0, zero: -1.0, off: 0.0, until: 0.0, taps: 0 } }
    fn any(&mut self) -> usize { (self.random.part() * 3.0) as usize % 3 }
    fn tap(&mut self, game: &mut Player, pad: usize) {
        let key = KEYS[self.side][pad];
        game.key(key).unwrap();
        game.key_up(key);
        self.taps += 1;
    }
    fn play(&mut self, game: &mut Player, state: &Value, places: &Value) {
        if state["phase"] != "play" { return; }
        let time = num(&state["time"]);
        let within = match self.way {
            Way::Fast | Way::Careless => {
                if time >= self.until {
                    self.until = time + if self.way == Way::Fast { 0.14 } else { 0.2 + self.random.part() * 1.6 };
                    let pad = self.any();
                    self.tap(game, pad);
                }
                return;
            }
            Way::Reads(within) | Way::Guesses(within) => within,
        };
        let (long, build) = beat_of(state, places);
        let zero = num(&state["zero"]);
        if zero != self.zero { (self.zero, self.next) = (zero, 0); self.off = (self.random.part() - 0.5) * 2.0 * within; }
        if self.next > build || time < zero + self.next as f64 * long + self.off { return; }
        let stands = state["taps"][1 - self.side].as_array().unwrap()[..build].iter().rev().find_map(|t| t[0].as_u64());
        let pad = match (self.way, stands) { (Way::Reads(_), Some(k)) if self.next == build => (k as usize + 2) % 3, _ => self.any() };
        self.tap(game, pad);
        self.next += 1;
        self.off = (self.random.part() - 0.5) * 2.0 * within;
    }
}

/// Plays until the end card. Gives the falls, and how many taps each hand made in how many seconds.
fn play(game: &mut Player, hands: &mut [Hand]) -> ([i64; 2], f64) {
    let places = places();
    for i in 0..20_000 {
        let state = game.state();
        if state["vs"]["screen"] == "over" { return ([0, 1].map(|s| state["falls"][s].as_i64().unwrap()), f64::from(i) * 0.02); }
        for hand in hands.iter_mut() { hand.play(game, &state, &places); }
        game.frame(0.02).unwrap();
        moment(game);
    }
    panic!("the match never ends");
}

/// How many of these matches the first side won, and the falls of both.
fn sums(all: &[([i64; 2], f64)]) -> (usize, i64) { (all.iter().filter(|m| m.0[0] > m.0[1]).count(), all.iter().map(|m| m.0[0] - m.0[1]).sum()) }

#[test]
fn neither_side_has_an_advantage() {
    // The same taps from the other side, with the wind the other way, pull just as far the other way
    let all = many(PLACES * 2, |i| {
        let places = places();
        let (mut one, mut other) = (begin(i % PLACES, None, i as u64), begin(i % PLACES, None, i as u64));
        one.act(&json!(["set", { "bar": 4 }])).unwrap();
        other.act(&json!(["set", { "bar": 5 }])).unwrap();
        let ways = [Way::Guesses(0.05), Way::Guesses(0.16)];
        let mut hands = [Hand::new(0, ways[0], 5 + i as u64), Hand::new(1, ways[1], 90 + i as u64)];
        let mut swapped = [Hand::new(1, ways[0], 5 + i as u64), Hand::new(0, ways[1], 90 + i as u64)];
        let mut furthest: f64 = 0.0;
        for _ in 0..1500 {
            let (a, b) = (one.state(), other.state());
            assert!((num(&a["pull"]) + num(&b["pull"])).abs() < 1e-9, "place {}: {} {}", i % PLACES, a["pull"], b["pull"]);
            furthest = furthest.max(num(&a["pull"]).abs());
            for hand in &mut hands { hand.play(&mut one, &a, &places); }
            for hand in &mut swapped { hand.play(&mut other, &b, &places); }
            one.frame(0.02).unwrap();
            other.frame(0.02).unwrap();
        }
        furthest
    });
    assert!(all.iter().all(|far| *far > 0.1), "the rope hardly moved: {all:?}");
}

#[test]
fn each_goo_is_clearly_harder_than_the_one_before() {
    let went = [0, 1, 2].map(|foe| {
        let all = many(PLACES * 2, |i| play(&mut begin(i % PLACES, Some(foe), i as u64 * 7 + 3), &mut [Hand::new(0, Way::Reads(0.1), i as u64 + 9)]));
        let (won, lead) = sums(&all);
        println!("against goo {foe}: won {won} of {}, {lead} falls ahead, {:.0} s", all.len(), all.iter().map(|m| m.1).sum::<f64>() / all.len() as f64);
        (won, lead)
    });
    assert!(went[0].1 > went[1].1 + 2 && went[1].1 > went[2].1 + 6, "{went:?}");
    assert!(went[0].0 >= 14, "the easy goo is too hard: {went:?}");
    assert!(went[2].0 >= 3, "the hard goo can't be beaten: {went:?}");
}

#[test]
fn tapping_fast_never_helps() {
    // Against somebody on the beat who only guesses, whoever taps as fast as they can does worse, and so does whoever taps at any time
    for way in [Way::Fast, Way::Careless] {
        let all = many(PLACES * 2, |i| {
            let mut hands = [Hand::new(0, Way::Guesses(0.1), i as u64 + 1), Hand::new(1, way, i as u64 + 60)];
            let end = play(&mut begin(i % PLACES, None, i as u64), &mut hands);
            (end, hands[0].taps as f64 / end.1)
        });
        let (won, lead) = sums(&all.iter().map(|one| one.0).collect::<Vec<_>>());
        let pace = all.iter().map(|one| one.1).fold(0.0, f64::max);
        println!("on the beat won {won} of {}, {lead} falls ahead, with {pace:.2} taps a second at most", all.len());
        assert!(won >= 11 && lead > 8, "{won} {lead}");
        assert!(pace < 1.5, "a hand would hurt: {pace}");
    }
}

#[test]
fn a_goo_never_sees_what_you_call() {
    for (place, foe) in (0..PLACES).flat_map(|place| (0..4).map(move |foe| (place, foe))) {
        // In the first bar, and in one after some calls were played
        for calls in [json!([[], []]), json!([[0, 0, 2, 0], [1, 1, 0, 2]])] {
            let all: Vec<Value> = [Some(0), Some(1), Some(2), None].iter().map(|pad| {
                let places = places();
                let mut game = begin(place, Some(foe), 21);
                game.act(&json!(["set", { "calls": calls, "judged": true, "zero": -99.0 }])).unwrap();
                game.frame(0.02).unwrap();
                let first = game.state();
                let (long, build) = beat_of(&first, &places);
                game.act(&json!(["set", { "zero": num(&first["time"]) + 0.5 }])).unwrap();
                let mut next = 0;
                loop {
                    let state = game.state();
                    if state["judged"] == true { return json!([first["mind"], state["mind"], state["result"]["calls"][1]]); }
                    if let Some(pad) = pad && next <= build && num(&state["time"]) >= num(&state["zero"]) + next as f64 * long { game.key(KEYS[0][*pad]).unwrap(); game.key_up(KEYS[0][*pad]); next += 1; }
                    game.frame(0.02).unwrap();
                }
            }).collect();
            assert_eq!(all[0][0], all[0][1], "place {place}, goo {foe}: it changed its mind");
            assert!(all.iter().all(|one| *one == all[0]), "place {place}, goo {foe}: {all:?}");
        }
    }
}

#[test]
fn two_people_tap_at_their_own_ends() {
    let mut game = begin(0, None, 2);
    let places = places();
    let state = game.state();
    let (long, _) = beat_of(&state, &places);
    while num(&game.state()["time"]) < num(&state["zero"]) - 0.01 { game.frame(0.02).unwrap(); }
    // Two thumbs at once: blue's left pad, and red's, which is on the right as blue sees it
    game.touch(3, PointerPhase::Down, 0.1, 1.45).unwrap();
    game.touch(8, PointerPhase::Down, 0.9, 0.1).unwrap();
    game.frame(0.02).unwrap();
    let taps = game.state()["taps"].clone();
    assert_eq!((taps[0][0][0].clone(), taps[1][0][0].clone()), (json!(0), json!(0)), "{taps}");
    assert!(num(&taps[0][0][1]) > 0.9 && num(&taps[1][0][1]) > 0.9, "{taps}");
    // Lifted and down again on the next beat, and held through the one after
    game.touch(3, PointerPhase::Up, 0.1, 1.45).unwrap();
    game.touch(8, PointerPhase::Up, 0.9, 0.1).unwrap();
    while num(&game.state()["time"]) < num(&state["zero"]) + long { game.frame(0.02).unwrap(); }
    game.touch(8, PointerPhase::Down, 0.1, 0.1).unwrap();
    game.touch(3, PointerPhase::Down, 0.5, 1.45).unwrap();
    while num(&game.state()["time"]) < num(&state["zero"]) + 2.4 * long { game.frame(0.02).unwrap(); }
    let taps = game.state()["taps"].clone();
    assert_eq!((taps[0][1][0].clone(), taps[1][1][0].clone(), taps[0][2].clone()), (json!(1), json!(2), Value::Null), "{taps}");
}

#[test]
fn a_match_goes_on_the_same_after_the_game_is_opened_again() {
    for place in 0..PLACES {
        let mut game = begin(place, Some(1), 4);
        game.act(&json!(["wait", 7.3])).unwrap();
        let mut again = open("goo-tug", 0, 4).unwrap();
        assert!(again.restore(&game.save()).unwrap());
        assert_eq!(game.state(), again.state(), "in place {place}");
        play(&mut again, &mut [Hand::new(0, Way::Reads(0.1), 3)]);
    }
}

#[test]
fn the_cup_keeps_what_was_won_and_a_lost_match_takes_nothing() {
    let mut game = open("goo-tug", 0, 9).unwrap();
    let skip = |game: &mut Player| while game.spots().iter().any(|s| s.id == "skip") { press_spot(game, "skip"); };
    for n in 0..PLACES {
        press_spot(&mut game, "cup");
        press_spot(&mut game, &format!("stop{}", n + 1));
        skip(&mut game);
        for won in [false, true] {
            // The last fall of the match has just been
            let time = num(&game.state()["time"]);
            game.act(&json!(["set", { "phase": "fall", "fell": if won { 2 } else { 1 }, "falls": if won { [2, 1] } else { [1, 2] }, "fell_at": time - 1.8 }])).unwrap();
            for _ in 0..400 { if game.state()["vs"]["screen"] == "over" { break; } game.frame(0.05).unwrap(); }
            skip(&mut game);
            for _ in 0..30 { game.frame(0.05).unwrap(); }
            let vs = game.state()["vs"].clone();
            assert_eq!(vs["stars"].as_array().unwrap().len(), n + usize::from(won), "after match {}", n + 1);
            let saved = game.save();
            game = open("goo-tug", 0, 9).unwrap();
            assert!(game.restore(&saved).unwrap());
            assert_eq!(game.state()["vs"], vs);
            press_spot(&mut game, if won { "menu" } else { "again" });
        }
    }
}

/// Each match of the cup plays on to its end after its story.
#[test]
fn every_cup_match_plays_on_after_its_story() {
    many(PLACES, |n| play(&mut cup_at("goo-tug", n, 4), &mut [Hand::new(0, Way::Reads(0.1), n as u64)]));
}

/// A match kept from when a story took its rope away can be played on.
#[test]
fn a_match_without_its_rope_gets_it_back() {
    let mut game = cup_at("goo-tug", 0, 4);
    game.act(&json!(["set", { "pull": [0.0, 0.0] }])).unwrap();
    play(&mut game, &mut [Hand::new(0, Way::Reads(0.1), 6)]);
}

/// Somebody who's off the beat and calls anything wins against the cup's hardest goos in the end, and for others nothing changes.
#[test]
fn nobody_is_stuck_in_the_cup() {
    let tries = many(2, |i| { let n = HARDEST[i]; wins_in_the_end("goo-tug", n, n as u64 + 3, 12, |game, seed| { play(game, &mut [Hand::new(0, Way::Guesses(0.22), seed)]); }) });
    println!("off the beat wins after {tries:?} matches");
    stays_the_same("goo-tug", 7, 5, |game, seed| { play(game, &mut [Hand::new(0, Way::Reads(0.1), seed)]); });
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-tug", || {
        let won = (1..=6).any(|seed| {
            let mut game = begin(0, Some(0), seed);
            let mut vs = game.state()["vs"].clone();
            (vs["mode"], vs["round"]) = ("cup".into(), 0.into());
            game.act(&json!(["set", { "vs": vs }])).unwrap();
            let end = play(&mut game, &mut [Hand::new(0, Way::Reads(0.1), seed)]).0;
            end[0] > end[1]
        });
        assert!(won);
    });
}

#[test]
fn a_demo_plays_match_after_match_by_itself() {
    let mut game = open("goo-tug", 0, 3).unwrap();
    // (Pressed in the middle of somebody's two-player match, which it leaves)
    press_spot(&mut game, "two");
    press_spot(&mut game, "play");
    game.set_demo(true);
    let (mut calls, mut frames) = (std::collections::BTreeSet::new(), 0);
    for place in 0..2 {
        while game.state()["vs"]["screen"] != "over" || game.state()["vs"]["arena"] != place {
            game.frame(0.05).unwrap();
            let state = game.state();
            if state["result"].is_object() { for side in 0..2 { if let Some(call) = state["result"]["calls"][side].as_i64() { calls.insert((side, call)); } } }
            frames += 1;
            assert!(frames < 40_000, "place {place} never ended: {state}");
            assert!(!game.pointer(PointerPhase::Down, 0.5, 0.95).unwrap());
        }
        assert_eq!(game.state()["vs"]["foe"], 3, "it isn't the hardest goo");
        assert_eq!(game.state()["vs"]["mode"], "solo");
    }
    for side in 0..2 { for call in 0..3 { assert!(calls.contains(&(side, call)), "{calls:?}"); } }
}
