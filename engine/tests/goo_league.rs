//! Goo League: bots coach teams from the first match on, with only the buttons a player has. One that looks at what the other
//! team shouts, and picks and trains with care, climbs quickly. One that presses anything climbs too, far more slowly. No shout
//! is best against everything, matches never stall, and a season comes back as it was saved.

mod common;
use common::*;
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};

struct Coach {
    game: Player,
    careful: bool,
    random: Random,
}

#[derive(Default, Debug)]
struct Career {
    matches: u32,
    won: u32,
    lost: u32,
    goals: [i64; 2],
    flings: i64,
    /// How many matches had been played when each division was left, and when the cup was won.
    up: Vec<u32>,
    /// The longest anybody went without a fling, in seconds of a match.
    quiet: f64,
}

fn n(value: &Value) -> i64 {
    value.as_f64().unwrap_or(0.0) as i64
}
fn f(value: &Value) -> f64 {
    value.as_f64().unwrap_or(0.0)
}
fn answer_to(shout: &Value) -> &'static str {
    match shout.as_str().unwrap() {
        "push" => "hold",
        "hold" => "pass",
        _ => "push",
    }
}

impl Coach {
    fn new(seed: u64, careful: bool) -> Self {
        let mut coach = Self { game: open("goo-league", 0, seed).unwrap(), careful, random: Random::new(seed + 99) };
        coach.hush();
        coach
    }
    fn state(&self) -> Value {
        self.game.state()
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
    fn any_of(&mut self, start: &str) {
        let all: Vec<String> = self.game.spots().iter().filter(|s| s.id.starts_with(start)).map(|s| s.id.clone()).collect();
        let id = all[self.random.below(all.len())].clone();
        self.press(&id);
    }

    /// Chooses five: the best of those who are rested, or anybody.
    fn choose(&mut self) {
        self.press("play");
        if self.careful {
            self.press("auto");
            for id in ["move sling", "move big"] {
                if self.has(id) {
                    self.press(id);
                }
            }
        } else {
            for id in self.state()["five"].as_array().unwrap().clone() {
                self.press(&format!("goo {}", id.as_str().unwrap()));
            }
            while self.state()["five"].as_array().unwrap().len() < 5 {
                self.any_of("goo ");
            }
            self.any_of("move ");
        }
        self.press("go");
    }

    /// One look at the match, about twice a second.
    fn shout(&mut self, state: &Value) {
        if state["play"] == "wait" {
            let what = if self.careful { answer_to(&state["shouts"][1]) } else { ["push", "hold", "pass"][self.random.below(3)] };
            self.press(what);
            self.press("fast");
            return;
        }
        if state["play"] != "on" {
            return;
        }
        if !self.careful {
            match self.random.below(60) {
                0..=3 => {
                    let what = ["push", "hold", "pass"][self.random.below(3)];
                    self.press(what);
                }
                4 if self.has("swap") => {
                    self.press("swap");
                    self.any_of("out ");
                    self.any_of("in ");
                }
                5 | 6 if f(&state["charge"][0]) >= 1.0 => self.press("move"),
                _ => {}
            }
            return;
        }
        let want = answer_to(&state["shouts"][1]);
        if state["shouts"][0] != want && f(&state["breath"]) <= 0.0 {
            self.press(want);
        }
        let has_ball = (0..5).contains(&n(&state["ball"]["at"]));
        if f(&state["charge"][0]) >= 1.0 && has_ball && state["big"].is_null() {
            self.press("move");
        }
        if f(&state["left"]) < 50.0 && self.has("swap") {
            let men = state["men"].as_array().unwrap();
            let tired = (0..5).min_by(|a, b| f(&men[*a]["e"]).total_cmp(&f(&men[*b]["e"]))).unwrap();
            let worth = |id: &str| { let g = &state["goos"][id]; f(&g["f"]) + f(&g["d"]) + f(&g["g"]) + f(&g["fresh"]) * 4.0 };
            let bench: Vec<&str> = state["have"].as_array().unwrap().iter().filter(|id| !state["on_pitch"].as_array().unwrap().contains(id)).map(|id| id.as_str().unwrap()).collect();
            let best = *bench.iter().max_by(|a, b| worth(a).total_cmp(&worth(b))).unwrap();
            self.press("swap");
            self.press(&format!("out {tired}"));
            self.press(&format!("in {best}"));
        }
    }

    /// Plays a match to its end, and says how it went.
    fn play(&mut self, career: &mut Career) {
        self.choose();
        let (mut last, mut quiet, mut frames) = (0, 90.0, 0);
        loop {
            let state = self.state();
            if state["phase"] != "match" {
                break;
            }
            let flings = n(&state["stats"][0]["shots"]) + n(&state["stats"][1]["shots"]);
            let left = f(&state["left"]);
            if flings != last || left > quiet {
                (last, quiet) = (flings, left);
            }
            career.quiet = career.quiet.max(quiet - left);
            self.shout(&state);
            for _ in 0..6 {
                self.game.frame(0.05).unwrap();
            }
            frames += 1;
            assert!(frames < 1500, "a match that never ends: {state}");
        }
        let end = self.state();
        career.matches += 1;
        career.flings += last;
        career.goals[0] += n(&end["last"]["own"]);
        career.goals[1] += n(&end["last"]["other"]);
        career.won += u32::from(end["last"]["won"] == true);
        career.lost += u32::from(end["last"]["won"] != true && end["last"]["drawn"] != true);
    }

    /// Everything between two matches.
    fn between(&mut self) {
        for _ in 0..30 {
            self.hush();
            let state = self.state();
            match state["phase"].as_str().unwrap() {
                "home" => return,
                "train" => {
                    let offers = state["offers"].as_array().unwrap();
                    let five = state["five"].as_array().unwrap();
                    // (What helps the most of those who play)
                    let worth = |o: &Value| { let who = o["who"].as_array().unwrap(); let skill = matches!(o["kind"].as_str(), Some("f" | "d" | "g")); if skill { 1 + who.iter().filter(|w| five.contains(w)).count() * 2 } else { 2 } };
                    let best = if self.careful { (0..offers.len()).max_by_key(|i| worth(&offers[*i])).unwrap() } else { self.random.below(offers.len()) };
                    self.press(&format!("train {best}"));
                }
                "join" => self.press("welcome"),
                "build" => self.any_of("room "),
                _ => self.press("done"),
            }
        }
        panic!("never got home: {}", self.state()["phase"]);
    }

    fn career(&mut self, most: u32) -> Career {
        let mut career = Career::default();
        while career.matches < most && career.up.len() < 4 {
            let before = n(&self.state()["division"]);
            self.play(&mut career);
            self.between();
            if n(&self.state()["division"]) > before {
                career.up.push(career.matches);
            }
        }
        career
    }
}

/// Several careers at once, as one takes a few seconds.
fn careers(careful: bool, seeds: std::ops::Range<u64>, most: u32) -> Vec<Career> {
    std::thread::scope(|scope| {
        let all: Vec<_> = seeds.map(|seed| scope.spawn(move || Coach::new(seed, careful).career(most))).collect();
        all.into_iter().map(|one| one.join().unwrap()).collect()
    })
}

/// A match between two teams as good as each other (or not), each with one shout from start to end and nobody special.
fn plain_match(seed: u64, skills: [f64; 2], shouts: [&str; 2], rested: [f64; 2]) -> [i64; 2] {
    let mut coach = Coach::new(seed, true);
    coach.press("play");
    coach.press("go");
    let mut men = coach.state()["men"].clone();
    for (i, man) in men.as_array_mut().unwrap().iter_mut().enumerate() {
        for skill in ["f", "d", "g"] {
            man[skill] = json!(skills[i / 5]);
        }
        man["q"] = json!("");
        man["e"] = json!(rested[i / 5]);
    }
    // (No big moves either: neither is ever full)
    let set = json!({ "men": men, "bond": vec![1.2; 25], "plan": shouts[1], "plan_in": 9999.0, "shouts": shouts, "play": "on", "fast": true, "charge": [-9.0, -9.0] });
    coach.game.act(&json!(["set", set])).unwrap();
    for _ in 0..150 {
        for _ in 0..20 {
            coach.game.frame(0.05).unwrap();
        }
        let state = coach.state();
        if state["phase"] != "match" {
            return [n(&state["last"]["own"]), n(&state["last"]["other"])];
        }
    }
    panic!("a match that never ends");
}

/// How many points of three the first team gets, over many matches: 1 when they're even.
fn points(count: u64, skills: [f64; 2], shouts: [&'static str; 2], rested: [f64; 2]) -> f64 {
    let each = |seed: u64| match plain_match(seed, skills, shouts, rested) {
        [a, b] if a > b => 1.0,
        [a, b] if a == b => 0.5,
        _ => 0.0,
    };
    let sum: f64 = std::thread::scope(|scope| {
        let all: Vec<_> = (0..4).map(|k| scope.spawn(move || (1..=count).filter(|s| s % 4 == k).map(each).sum::<f64>())).collect();
        all.into_iter().map(|one| one.join().unwrap()).sum()
    });
    sum / count as f64
}

fn share(all: &[Career]) -> f64 {
    f64::from(all.iter().map(|c| c.won).sum::<u32>()) / f64::from(all.iter().map(|c| c.matches).sum::<u32>())
}

fn lively(all: &[Career]) {
    for c in all {
        assert!(c.quiet < 30.0, "there's always somebody about to fling: {c:?}");
        assert!(c.flings / i64::from(c.matches) >= 8, "{c:?}");
    }
}

#[test]
fn careful_coaches_win_far_more_than_careless_ones() {
    let (careful, careless) = std::thread::scope(|scope| {
        let careful = scope.spawn(|| careers(true, 1..3, 14));
        (careful.join().unwrap(), careers(false, 1..3, 14))
    });
    let told = format!("{careful:?}\n{careless:?}");
    assert!(careful.iter().all(|c| !c.up.is_empty()), "a careful coach goes up at once, or a season later: {told}");
    assert!(share(&careful) > share(&careless) + 0.12, "looking pays: {told}");
    lively(&careful);
    lively(&careless);
}

/// Whole careers, up to the Color Cup. It takes minutes, so run it after changing how a match goes:
/// `cargo test --release --test goo_league -- --ignored`
#[test]
#[ignore = "whole careers take minutes"]
fn everybody_wins_the_color_cup_in_time() {
    let careful = careers(true, 1..5, 80);
    let careless = careers(false, 1..5, 130);
    let told = format!("{careful:?}\n{careless:?}");
    println!("{told}");
    assert!(careful.iter().chain(&careless).all(|c| c.up.len() == 4), "{told}");
    assert!(careful.iter().any(|c| c.lost > 0), "it isn't handed over: {told}");
    let matches = |all: &[Career]| all.iter().map(|c| c.matches).sum::<u32>();
    assert!(matches(&careless) * 2 > matches(&careful) * 3, "looking gets there far sooner: {told}");
    lively(&careful);
    lively(&careless);
}

#[test]
fn each_shout_beats_one_and_loses_to_another() {
    for shouts in [["push", "pass"], ["pass", "hold"], ["hold", "push"]] {
        let won = points(24, [5.0, 5.0], shouts, [1.0, 1.0]);
        assert!((0.53..0.85).contains(&won), "{shouts:?}: {won}");
    }
}

#[test]
fn what_a_team_is_like_decides_how_it_goes() {
    let better = points(12, [6.5, 4.5], ["pass", "pass"], [1.0, 1.0]);
    assert!(better > 0.7, "two better at everything: {better}");
    let rested = points(16, [5.0, 5.0], ["pass", "pass"], [1.0, 0.45]);
    assert!(rested > 0.6, "rested against tired: {rested}");
}

#[test]
fn nothing_goes_in_while_the_wall_of_goo_stands() {
    for seed in 1..9 {
        let mut coach = Coach::new(seed, true);
        coach.press("play");
        coach.press("go");
        coach.press("pass");
        coach.game.act(&json!(["set", { "charge": [1.0, 0.0], "moves": ["wall", "wall"] }])).unwrap();
        coach.press("move");
        for _ in 0..155 {
            coach.game.frame(0.05).unwrap();
            assert_eq!(coach.state()["score"][1], 0, "seed {seed}");
        }
    }
}

#[test]
fn a_bad_season_or_a_lost_cup_match_takes_nothing_away() {
    let mut coach = Coach::new(4, false);
    let far_ahead = json!([[18, 6, 0, 0, 20, 2], [15, 5, 0, 1, 20, 2], [12, 4, 0, 2, 9, 9], [9, 3, 0, 3, 9, 9], [6, 2, 0, 4, 5, 9], [3, 1, 0, 5, 5, 9], [3, 1, 0, 5, 5, 9], [0, 0, 0, 6, 1, 20]]);
    coach.game.act(&json!(["set", { "table": far_ahead, "round": 6 }])).unwrap();
    let before = coach.state();
    coach.play(&mut Career::default());
    coach.between();
    let after = coach.state();
    assert_eq!((n(&after["season"]), n(&after["division"]), n(&after["round"])), (2, 0, 0), "another season in the same division");
    for (id, goo) in before["goos"].as_object().unwrap() {
        for skill in ["f", "d", "g"] {
            assert!(n(&after["goos"][id][skill]) >= n(&goo[skill]), "{id} forgot something");
        }
    }
    // A cup match that's lost is played again, against the same team
    coach.game.act(&json!(["set", { "division": 3, "cup": { "round": 1, "foes": ["masters", "glimmer", "royals"], "again": 0 } }])).unwrap();
    let mut career = Career::default();
    for _ in 0..12 {
        coach.play(&mut career);
        let lost = career.lost > 0;
        coach.between();
        if lost {
            break;
        }
        coach.game.act(&json!(["set", { "division": 3, "cup": { "round": 1, "foes": ["masters", "glimmer", "royals"], "again": 0 } }])).unwrap();
    }
    assert_eq!(career.lost, 1, "a new team loses to the Sea League's best sooner or later");
    let state = coach.state();
    assert_eq!((n(&state["cup"]["round"]), n(&state["cup"]["again"])), (1, 1));
    coach.press("play");
    assert!(coach.has("go"));
}

#[test]
fn a_match_is_saved_in_the_middle_and_played_on() {
    let mut coach = Coach::new(8, true);
    coach.choose();
    for _ in 0..40 {
        let state = coach.state();
        coach.shout(&state);
        coach.game.frame(0.05).unwrap();
    }
    assert!(f(&coach.state()["left"]) < 89.0);
    let mut again = Coach::new(8, true);
    assert!(again.game.restore(&coach.game.save()).unwrap());
    assert_eq!(again.state(), coach.state());
    for _ in 0..3000 {
        again.game.frame(0.05).unwrap();
        if again.state()["phase"] == "after" {
            again.between();
            assert_eq!(n(&again.state()["played"]), 1);
            return;
        }
    }
    panic!("it never ended");
}

#[test]
fn a_match_can_be_coached_with_keys_alone() {
    let mut coach = Coach::new(2, true);
    coach.press("play");
    coach.press("go");
    coach.game.key("2").unwrap();
    assert_eq!((coach.state()["play"].clone(), coach.state()["shouts"][0].clone()), (json!("on"), json!("hold")));
    coach.game.key("1").unwrap();
    assert_eq!(coach.state()["shouts"][0], "push");
    let left = coach.state()["left"].clone();
    coach.game.key("q").unwrap();
    for _ in 0..40 {
        coach.game.frame(0.05).unwrap();
    }
    assert_eq!((coach.state()["play"].clone(), coach.state()["left"].clone()), (json!("swap"), left), "time waits while somebody chooses");
    coach.game.key("Backspace").unwrap();
    assert_eq!(coach.state()["play"], "on");
    coach.game.act(&json!(["set", { "charge": [1.0, 0.0] }])).unwrap();
    coach.game.key("e").unwrap();
    assert_eq!(coach.state()["big"]["side"], 0);
}
