//! Goo Duel: secret plans played at the same time, in every court.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

const COURTS: usize = 8;

/// A match in a court, against a goo, or between two people (`foe` is None).
fn begin(court: usize, foe: Option<usize>, seed: u64) -> Player {
    let mut game = open("goo-duel", 0, seed).unwrap();
    press_spot(&mut game, if foe.is_some() { "solo" } else { "two" });
    let mut vs = game.state()["vs"].clone();
    vs["arena"] = court.into();
    vs["foe"] = foe.unwrap_or(0).into();
    game.act(&json!(["set", { "vs": vs }])).unwrap();
    press_spot(&mut game, "play");
    game
}

/// Three moves, each trick at most once.
fn any_plan(random: &mut Random) -> Vec<(&'static str, usize)> {
    let mut left = vec!["leap", "jet", "ring", "shield"];
    (0..3).map(|_| {
        let i = (random.part() * 8.0) as usize;
        let what = if i < left.len() { left.remove(i) } else { "step" };
        (what, (random.part() * 4.0) as usize % 4)
    }).collect()
}
fn half_turned(plan: &[(&'static str, usize)]) -> Vec<(&'static str, usize)> { plan.iter().map(|&(what, way)| (what, (way + 2) % 4)).collect() }
fn as_json(plan: &[(&'static str, usize)]) -> Value { json!(plan.iter().map(|&(what, way)| json!([what, way])).collect::<Vec<_>>()) }

fn frames_until(game: &mut Player, done: impl Fn(&Value) -> bool) -> Value {
    for _ in 0..4000 {
        let state = game.state();
        if done(&state) { return state; }
        game.frame(0.05).unwrap();
    }
    panic!("it never comes to that: {}", game.state()["phase"]);
}
fn over(state: &Value) -> bool { state["vs"]["screen"] == "over" }

/// Goes on to the next move at once, once it has been worked out, rather than watching it.
fn skip_ahead(game: &mut Player) { if game.state()["phase"] == "show" { game.act(&json!(["set", { "t": 1.94, "heard": 3 }])).unwrap(); } }

/// Plays a round between two people with these plans, and gives the world after it.
fn round(game: &mut Player, blue: &[(&'static str, usize)], red: &[(&'static str, usize)]) -> Value {
    game.act(&json!(["set", { "plans": [as_json(blue), as_json(red)], "turn": 2, "phase": "plan" }])).unwrap();
    press_spot(game, "go");
    let before = game.state()["round"].clone();
    loop {
        let state = game.state();
        if over(&state) || state["round"] != before { return state["world"].clone(); }
        skip_ahead(game);
        game.frame(0.05).unwrap();
    }
}

#[test]
fn neither_side_has_an_advantage() {
    // Whatever two plans do, they do the same when the sides change places: the board is turned half around, and so is all that happens
    let games = many(COURTS * 4, |i| {
        let mut random = Random::new(i as u64 + 100);
        let (mut one, mut other) = (begin(i % COURTS, None, 1), begin(i % COURTS, None, 2));
        let mut hits = 0;
        for _ in 0..3 {
            let (a, b) = (any_plan(&mut random), any_plan(&mut random));
            let (w, v) = (round(&mut one, &a, &b), round(&mut other, &half_turned(&b), &half_turned(&a)));
            for side in 0..2 {
                assert_eq!(w["hearts"][side], v["hearts"][1 - side], "court {} {a:?} {b:?}", i % COURTS);
                assert_eq!(w["at"][side][0].as_i64().unwrap() + v["at"][1 - side][0].as_i64().unwrap(), 6, "court {} {a:?} {b:?}", i % COURTS);
                assert_eq!(w["at"][side][1].as_i64().unwrap() + v["at"][1 - side][1].as_i64().unwrap(), 4, "court {} {a:?} {b:?}", i % COURTS);
            }
            hits += 6 - w["hearts"][0].as_i64().unwrap() - w["hearts"][1].as_i64().unwrap();
            if over(&one.state()) { break; }
        }
        hits
    });
    assert!(games.iter().sum::<i64>() > 10, "hardly anything happened: {games:?}");
}

/// What the goo has in mind, once it's done thinking.
fn mind_of(game: &mut Player) -> Value { frames_until(game, |s| s["mind"]["done"] == true)["mind"]["plan"].clone() }

#[test]
fn a_goo_never_reads_what_you_chose() {
    for (court, foe) in (0..COURTS).flat_map(|court| (0..4).map(move |foe| (court, foe))) {
        let plans = [vec![], vec!["5", "4", "ArrowLeft"], vec!["4", "ArrowRight", "5"], vec!["3", "ArrowUp", "ArrowLeft", "ArrowLeft"]];
        let all: Vec<Value> = plans.iter().map(|keys| {
            let mut game = begin(court, Some(foe), 11);
            for key in keys { game.key(key).unwrap(); }
            // What it plays is what it had in mind, whatever was chosen meanwhile, and it isn't told in what's kept beside it
            let mind = mind_of(&mut game);
            assert_eq!(game.state()["plans"][1], json!([]));
            mind
        }).collect();
        assert_eq!(all[0].as_array().unwrap().len(), 3);
        assert!(all.iter().all(|plan| *plan == all[0]), "court {court}, goo {foe}: {all:?}");
    }
}

/// Plays against a goo with plans from `choose`, and gives (your hearts, the goo's, how many rounds).
fn play(game: &mut Player, mut choose: impl FnMut(&Value) -> Value) -> (i64, i64, i64) {
    loop {
        let state = frames_until(game, |s| over(s) || s["phase"] == "plan");
        let heart = |side: usize| state["world"]["hearts"][side].as_i64().unwrap();
        if over(&state) { return (heart(0), heart(1), state["round"].as_i64().unwrap()); }
        let plan = choose(&state);
        game.act(&json!(["set", { "plans": [plan, []] }])).unwrap();
        press_spot(game, "go");
        for _ in 0..200 {
            if game.state()["phase"] == "plan" || over(&game.state()) { break; }
            skip_ahead(game);
            game.frame(0.05).unwrap();
            moment(game);
        }
    }
}

/// A person who thinks as the medium goo does, seen from the other side of the board: its own mind is asked, in a game of its own.
fn thinker(court: usize, foe: usize, seed: u64) -> impl FnMut(&Value) -> Value {
    let mut head = begin(court, Some(foe), seed);
    move |state| {
        let turn = |at: &Value| json!([6 - at[0].as_i64().unwrap(), 4 - at[1].as_i64().unwrap()]);
        let w = &state["world"];
        let round = state["round"].as_i64().unwrap().max(2);
        let world = json!({ "at": [turn(&w["at"][1]), turn(&w["at"][0])], "hearts": [w["hearts"][1], w["hearts"][0]], "gift": w["gift"], "tide": w["tide"] });
        // (A round that begins from this board: the one before it has just been played)
        let resting = json!([["shield", 0], ["rest", 0], ["rest", 0]]);
        head.act(&json!(["set", { "world": world, "round": round - 1, "beat": 2, "t": 1.94, "phase": "show", "heard": 3, "plans": [resting, resting],
            "now": { "world": world, "from": world["at"], "to": world["at"], "push": world["at"], "bump": false, "jets": [null, null], "rings": [false, false], "back": [false, false],
                "shield": [false, false], "hurt": [false, false], "wet": [false, false], "rain": [false, false], "got": 0 } }])).unwrap();
        head.frame(0.05).unwrap();
        json!(mind_of(&mut head).as_array().unwrap().iter().map(|m| json!([m[0], (m[1].as_i64().unwrap() + 2) % 4])).collect::<Vec<_>>())
    }
}

#[test]
fn each_goo_is_clearly_harder_than_the_one_before() {
    let went = [0, 1, 2].map(|foe| {
        let all = many(COURTS * 3, |i| play(&mut begin(i % COURTS, Some(foe), i as u64 * 7 + 3), thinker(i % COURTS, 1, i as u64 + 50)));
        let won = all.iter().filter(|m| m.0 > m.1).count();
        let lead: i64 = all.iter().map(|m| m.0.max(0) - m.1.max(0)).sum();
        println!("against goo {foe}: won {won} and drew {} of {}, {lead} hearts ahead, {:.1} rounds", all.iter().filter(|m| m.0 == m.1).count(), all.len(), all.iter().map(|m| m.2).sum::<i64>() as f64 / all.len() as f64);
        (won, lead)
    });
    assert!(went[0].1 > went[1].1 + 8 && went[1].1 > went[2].1 + 8, "{went:?}");
    assert!(went[0].0 >= 15, "the easy goo is too hard: {went:?}");
    assert!(went[2].0 >= 2, "the hard goo can't be beaten: {went:?}");
}

#[test]
fn careless_plans_do_clearly_worse() {
    let lead = |careless: bool| -> i64 {
        many(COURTS * 2, |i| {
            let mut game = begin(i % COURTS, Some(0), i as u64 + 31);
            let mut random = Random::new(i as u64 + 7);
            let end = if careless { play(&mut game, |_| as_json(&any_plan(&mut random))) } else { play(&mut game, thinker(i % COURTS, 2, i as u64 + 5)) };
            end.0.max(0) - end.1.max(0)
        }).iter().sum()
    };
    let (careless, careful) = (lead(true), lead(false));
    println!("careless is {careless} hearts ahead of the easy goo, careful {careful}");
    assert!(careful > careless + 12);
}

#[test]
fn two_people_choose_in_secret() {
    let mut game = begin(0, None, 2);
    let keys = |game: &mut Player, keys: &[&str]| for key in keys { game.key(key).unwrap(); };
    keys(&mut game, &["ArrowLeft", "4", "5", "Enter"]);
    // Nothing of what blue chose is on the card, or in anything to press, until both have chosen
    let state = game.state();
    assert_eq!((state["phase"].clone(), state["turn"].clone()), (json!("pass"), json!(2)));
    let ids = |game: &Player| game.spots().iter().map(|s| s.id.clone()).collect::<Vec<_>>();
    assert_eq!(ids(&game), ["ready", "hold"]);
    let mut same = begin(0, None, 2);
    keys(&mut same, &["5", "ArrowUp", "ArrowUp", "Enter"]);
    assert_eq!(format!("{:?}", game.items(true).unwrap()), format!("{:?}", same.items(true).unwrap()), "the card tells what blue chose");
    for game in [&mut game, &mut same] { press_spot(game, "ready"); }
    assert_eq!(ids(&game), ids(&same));
    assert_eq!(format!("{:?}", game.items(true).unwrap()), format!("{:?}", same.items(true).unwrap()), "red sees what blue chose");
    keys(&mut game, &["2:ArrowDown", "2:4", "2:5", "2:Enter"]);
    assert_eq!(game.state()["phase"], "show");
    let after = frames_until(&mut game, |s| s["round"] == 2);
    assert_eq!((after["phase"].clone(), after["turn"].clone()), (json!("pass"), json!(1)));
}

#[test]
fn a_duel_goes_on_the_same_after_the_game_is_opened_again() {
    for court in 0..COURTS {
        let mut game = begin(court, Some(2), 4);
        for key in ["4", "5", "ArrowLeft", "ArrowRight", "Enter"] { if game.state()["phase"] == "plan" { game.key(key).unwrap(); } }
        frames_until(&mut game, |s| s["phase"] == "show" && s["beat"] == 1);
        let mut again = open("goo-duel", 0, 4).unwrap();
        assert!(again.restore(&game.save()).unwrap());
        let next = |game: &mut Player| frames_until(game, |s| over(s) || s["round"] == 2)["world"].clone();
        assert_eq!(next(&mut game), next(&mut again), "in court {court}");
        // It's played to its end
        let mut random = Random::new(3);
        play(&mut again, |_| as_json(&any_plan(&mut random)));
    }
}

#[test]
fn the_cup_keeps_what_was_won_and_a_lost_match_takes_nothing() {
    let mut game = open("goo-duel", 0, 9).unwrap();
    let skip = |game: &mut Player| while game.spots().iter().any(|s| s.id == "skip") { press_spot(game, "skip"); };
    for n in 0..COURTS {
        press_spot(&mut game, "cup");
        press_spot(&mut game, &format!("stop{}", n + 1));
        skip(&mut game);
        for won in [false, true] {
            // One heart is left, and its goo stands beside the other, who splashes
            let hearts = if won { [3, 1] } else { [1, 3] };
            mind_of(&mut game);
            let (mine, theirs) = (if won { "ring" } else { "rest" }, if won { "rest" } else { "ring" });
            let mut mind = game.state()["mind"].clone();
            mind["plan"] = json!([[theirs, 0], ["rest", 0], ["rest", 0]]);
            game.act(&json!(["set", { "world": { "at": [[6, 2], [6, 3]], "hearts": hearts, "gift": false }, "mind": mind, "plans": [[[mine, 0], ["rest", 0], ["rest", 0]], []] }])).unwrap();
            press_spot(&mut game, "go");
            frames_until(&mut game, over);
            skip(&mut game);
            for _ in 0..30 { game.frame(0.05).unwrap(); }
            let vs = game.state()["vs"].clone();
            assert_eq!(vs["stars"].as_array().unwrap().len(), n + usize::from(won), "after match {}", n + 1);
            let saved = game.save();
            game = open("goo-duel", 0, 9).unwrap();
            assert!(game.restore(&saved).unwrap());
            assert_eq!(game.state()["vs"], vs);
            press_spot(&mut game, if won { "menu" } else { "again" });
        }
    }
}

/// Each match of the cup plays on to its end after its story.
#[test]
fn every_cup_match_plays_on_after_its_story() {
    many(COURTS, |n| { let mut random = Random::new(n as u64); play(&mut cup_at("goo-duel", n, 4), |_| as_json(&any_plan(&mut random))) });
}

/// Somebody who chooses anything wins against the cup's hardest goos in the end, and for others nothing changes.
#[test]
fn nobody_is_stuck_in_the_cup() {
    let tries = many(2, |i| { let n = HARDEST[i]; wins_in_the_end("goo-duel", n, n as u64 + 3, 16, |game, seed| { let mut random = Random::new(seed); play(game, |_| as_json(&any_plan(&mut random))); }) });
    println!("choosing anything wins after {tries:?} matches");
    stays_the_same("goo-duel", 7, 5, |game, seed| { play(game, thinker(7, 1, seed)); });
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-duel", || {
        let won = (1..=6).any(|seed| {
            let mut game = begin(0, Some(0), seed);
            let mut vs = game.state()["vs"].clone();
            (vs["mode"], vs["round"]) = ("cup".into(), 0.into());
            game.act(&json!(["set", { "vs": vs }])).unwrap();
            let end = play(&mut game, thinker(0, 2, seed));
            end.0 > end.1
        });
        assert!(won);
    });
}

#[test]
fn a_demo_plays_match_after_match_by_itself() {
    let mut game = open("goo-duel", 0, 3).unwrap();
    // (Pressed in the middle of somebody's two-player match, which it leaves)
    press_spot(&mut game, "two");
    press_spot(&mut game, "play");
    game.set_demo(true);
    let (mut used, mut frames, mut planned) = (std::collections::BTreeSet::new(), 0, false);
    for court in 0..2 {
        while game.state()["vs"]["screen"] != "over" || game.state()["vs"]["arena"] != court {
            game.frame(0.05).unwrap();
            let state = game.state();
            planned |= state["phase"] == "plan" && state["plans"][0].as_array().unwrap().len() == 2;
            if state["phase"] == "show" {
                for side in 0..2 { for m in state["plans"][side].as_array().unwrap() { used.insert(format!("{side} {}", m[0].as_str().unwrap())); } }
                skip_ahead(&mut game);
            }
            frames += 1;
            assert!(frames < 20_000, "court {court} never ended: {state}");
            assert!(!game.pointer(PointerPhase::Down, 0.5, 0.95).unwrap());
        }
        assert_eq!(game.state()["vs"]["foe"], 3, "it isn't the hardest goo");
        assert_eq!(game.state()["vs"]["mode"], "solo");
    }
    assert!(planned, "blue's moves weren't put in one at a time");
    for side in 0..2 { for trick in ["step", "leap", "jet", "ring", "shield"] { assert!(used.contains(&format!("{side} {trick}")), "{used:?}"); } }
}
