//! Goo Fleet: boats hide where they fit, throws are told truly, no rival looks at what's hidden, and each finds boats
//! sooner than the one below.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

const GAME: &str = "goo-fleet";
const FRIEND: usize = 3;

type Table = Vec<Vec<i64>>;

fn table(player: &Player, side: usize) -> Table {
    serde_json::from_value(player.state()["tries"][side - 1].clone()).unwrap()
}

/// The squares of each of a side's boats, in this test's own words.
fn boats(player: &Player, side: usize) -> Vec<Vec<(usize, usize)>> {
    let state = player.state();
    let number = |boat: &Value, key: &str| boat[key].as_u64().unwrap() as usize;
    let squares = |boat: &Value| {
        let down = boat["down"] == true;
        (0..number(boat, "len")).map(|i| (number(boat, "row") + if down { i } else { 0 }, number(boat, "col") + if down { 0 } else { i })).collect()
    };
    state["fleets"][side - 1].as_array().unwrap().iter().map(squares).collect()
}

fn check_hidden(player: &Player, side: usize) {
    let fleet = boats(player, side);
    let mut lengths: Vec<usize> = fleet.iter().map(Vec::len).collect();
    lengths.sort_unstable();
    assert_eq!(lengths, [2, 2, 3, 3, 4]);
    let mut all: Vec<_> = fleet.concat();
    assert!(all.iter().all(|(row, col)| *row < 8 && *col < 8));
    all.sort_unstable();
    all.dedup();
    assert_eq!(all.len(), 14, "boats lie over each other");
}

/// Goes on until somebody has something to do, or the game ends.
fn settle(player: &mut Player) {
    for _ in 0..2000 {
        if player.is_finished() || (!player.spots().is_empty() && player.state()["over"] != true) {
            return;
        }
        player.frame(0.1).unwrap();
    }
    panic!("it never settles");
}

/// What a sea shows of itself after a throw, from the boats in it.
fn throw(sea: &mut Table, fleet: &[Vec<(usize, usize)>], at: (usize, usize)) {
    assert_eq!(sea[at.0][at.1], 0);
    sea[at.0][at.1] = 1;
    if let Some(boat) = fleet.iter().find(|boat| boat.contains(&at)) {
        sea[at.0][at.1] = 2;
        if boat.iter().all(|(row, col)| sea[*row][*col] != 0) {
            for (row, col) in boat {
                sea[*row][*col] = 3;
            }
        }
    }
}

#[test]
fn boats_hide_where_they_fit_and_move_where_they_are_dragged() {
    let mut random = Random::new(3);
    for seed in 0..40 {
        let mut player = open(GAME, 0, seed).unwrap();
        check_hidden(&player, 1);
        check_hidden(&player, 2);
        for _ in 0..8 {
            match random.below(3) {
                0 => press_spot(&mut player, "mix"),
                1 => press_spot(&mut player, &format!("boat{}", random.below(5))),
                _ => {
                    let id = format!("boat{}", random.below(5));
                    let spot = player.spots().into_iter().find(|spot| spot.id == id).unwrap();
                    let (x, y) = (spot.x + spot.w / 2.0, spot.y + spot.h / 2.0);
                    let to = (0.08 + random.below(80) as f32 / 95.0, 0.36 + random.below(60) as f32 / 95.0);
                    player.pointer(PointerPhase::Down, x, y).unwrap();
                    player.pointer(PointerPhase::Move, to.0, to.1).unwrap();
                    player.pointer(PointerPhase::Up, to.0, to.1).unwrap();
                }
            }
            check_hidden(&player, 1);
        }
    }
}

#[test]
fn a_tapped_boat_goes_to_the_next_square_tapped() {
    let mut player = open(GAME, 0, 2).unwrap();
    let boat = |row: usize, down: bool| json!({ "len": if row == 0 { 4 } else if row < 3 { 3 } else { 2 }, "row": row, "col": 0, "down": down });
    let fleet: Vec<Value> = (0..5).map(|row| boat(row, false)).collect();
    player.act(&json!(["set", { "fleets": [fleet, fleet] }])).unwrap();
    press_spot(&mut player, "at76");
    assert_eq!(boats(&player, 1)[4], [(4, 0), (4, 1)], "nothing was picked yet");
    press_spot(&mut player, "boat4");
    assert_eq!(boats(&player, 1)[4], [(4, 0), (5, 0)]);
    press_spot(&mut player, "at66");
    assert_eq!(boats(&player, 1)[4], [(6, 6), (7, 6)]);
}

#[test]
fn throws_are_told_truly_and_every_game_ends() {
    let mut random = Random::new(6);
    for seed in 0..9 {
        let mut player = open(GAME, seed as usize % 3, seed).unwrap();
        settle(&mut player);
        press_spot(&mut player, "ready");
        let (mine, theirs) = (boats(&player, 1), boats(&player, 2));
        let mut sea = table(&player, 1);
        loop {
            settle(&mut player);
            if player.is_finished() {
                break;
            }
            let free: Vec<_> = (0..64).map(|i| (i / 8, i % 8)).filter(|(row, col)| sea[*row][*col] == 0).collect();
            let at = free[random.below(free.len())];
            press_spot(&mut player, &format!("at{}{}", at.0, at.1));
            throw(&mut sea, &theirs, at);
            settle(&mut player);
            assert_eq!(table(&player, 1), sea);
        }
        let found = |sea: &Table, fleet: &[Vec<(usize, usize)>]| fleet.iter().flatten().all(|(row, col)| sea[*row][*col] == 3);
        let (won, lost) = (found(&sea, &theirs), found(&table(&player, 2), &mine));
        assert!(won != lost);
        assert_eq!(player.status().unwrap().won, won);
        // What the rival knows is what its throws showed
        for (row, line) in table(&player, 2).iter().enumerate() {
            for (col, value) in line.iter().enumerate() {
                assert_eq!(*value >= 2, mine.iter().any(|boat| boat.contains(&(row, col))) && *value != 0);
            }
        }
    }
}

/// Puts a sea before a rival and gives the square it throws at.
fn aim(player: &mut Player, sea: &Table) -> (usize, usize) {
    player.act(&json!(["set", { "tries": [vec![vec![0; 8]; 8], sea], "turn": 2, "phase": "play", "met": true, "wait": 0.0 }])).unwrap();
    for _ in 0..200 {
        player.frame(0.1).unwrap();
        let ball = &player.state()["ball"];
        if ball.is_object() {
            return (ball["row"].as_u64().unwrap() as usize, ball["col"].as_u64().unwrap() as usize);
        }
    }
    panic!("it never throws");
}

/// How many throws a rival needs for a whole fleet.
fn throws(level: usize, seed: u64) -> usize {
    let mut player = open(GAME, level, seed).unwrap();
    let fleet = boats(&player, 1);
    let mut sea = table(&player, 2);
    for count in 1..=64 {
        let at = aim(&mut player, &sea);
        throw(&mut sea, &fleet, at);
        player.act(&json!(["set", { "tries": [sea, sea] }])).unwrap();
        // (The ball in the air lands in the game's own sea, which is put back before the next)
        while player.state()["ball"].is_object() {
            player.frame(0.1).unwrap();
        }
        if fleet.iter().flatten().all(|(row, col)| sea[*row][*col] == 3) {
            return count;
        }
        player.act(&json!(["set", { "over": false, "won": 0 }])).unwrap();
    }
    panic!("a fleet is never found");
}

#[test]
fn each_rival_finds_boats_sooner_than_the_one_below() {
    let games = std::env::var("GAMES").map_or(36, |games| games.parse().unwrap());
    let needed: Vec<Vec<usize>> = (0..3).map(|level| (0..games).map(|seed| throws(level, seed)).collect()).collect();
    let mean = |level: usize| needed[level].iter().sum::<usize>() as f64 / games as f64;
    println!("throws for a fleet: {:.1}, {:.1}, {:.1}", mean(0), mean(1), mean(2));
    assert!(mean(0) > mean(1) + 3.0 && mean(1) > mean(2) + 2.0, "{} {} {}", mean(0), mean(1), mean(2));
}

#[test]
fn no_rival_looks_at_what_is_hidden() {
    let mut sea = vec![vec![0; 8]; 8];
    sea[2][2] = 1;
    sea[5][5] = 2;
    for level in 0..3 {
        for seed in 0..6 {
            // The same sea seen, with the boats somewhere else: the same throw
            let place = |spare: usize| {
                let boat = |len: usize, row: usize, col: usize| json!({ "len": len, "row": row, "col": col, "down": false });
                json!([boat(4, 0, spare), boat(3, 1, spare), boat(3, 5, 3 + spare), boat(2, 7, spare * 2), boat(2, 3, spare)])
            };
            let aims: Vec<_> = (0..3)
                .map(|spare| {
                    let mut player = open(GAME, level, seed).unwrap();
                    player.act(&json!(["set", { "fleets": [place(spare), player.state()["fleets"][1]] }])).unwrap();
                    aim(&mut player, &sea)
                })
                .collect();
            assert!(aims.iter().all(|at| *at == aims[0]), "level {level}: {aims:?}");
        }
    }
}

#[test]
fn the_captain_and_the_skipper_follow_a_line_of_hits() {
    let mut sea = vec![vec![0; 8]; 8];
    sea[4][3] = 2;
    sea[4][4] = 2;
    for level in [1, 2] {
        for seed in 0..8 {
            assert!([(4, 2), (4, 5)].contains(&aim(&mut open(GAME, level, seed).unwrap(), &sea)));
        }
    }
    // And with one end known to be water, only the other
    sea[4][5] = 1;
    assert_eq!(aim(&mut open(GAME, 2, 1).unwrap(), &sea), (4, 2));
}

/// A child throws anywhere, and beside a hit.
#[test]
fn a_child_can_beat_sprig() {
    let mut random = Random::new(9);
    let won = (0..12)
        .filter(|seed| {
            let mut player = open(GAME, 0, *seed).unwrap();
            settle(&mut player);
            press_spot(&mut player, "ready");
            loop {
                settle(&mut player);
                if player.is_finished() {
                    return player.status().unwrap().won;
                }
                let sea = table(&player, 1);
                let mut free: Vec<_> = (0..64).map(|i| (i / 8, i % 8)).filter(|(row, col)| sea[*row][*col] == 0).collect();
                random.shuffle(&mut free);
                let beside = |(row, col): &(usize, usize)| (0..64).any(|i| sea[i / 8][i % 8] == 2 && (i / 8).abs_diff(*row) + (i % 8).abs_diff(*col) == 1);
                let at = *free.iter().find(|at| beside(at)).unwrap_or(&free[0]);
                press_spot(&mut player, &format!("at{}{}", at.0, at.1));
            }
        })
        .count();
    println!("a child won {won} of 12");
    assert!(won >= 6, "{won} of 12");
}

#[test]
fn two_players_pass_the_phone_between_turns() {
    let mut player = open(GAME, FRIEND, 5).unwrap();
    let only_ready = |player: &Player| player.spots().iter().map(|spot| spot.id.clone()).collect::<Vec<_>>() == ["ready"];
    // Blue hides, passes, Red hides, passes, and Blue throws
    let before = boats(&player, 2);
    press_spot(&mut player, "mix");
    assert_eq!(boats(&player, 2), before);
    press_spot(&mut player, "ready");
    assert!(only_ready(&player) && player.state()["turn"] == 2);
    press_spot(&mut player, "ready");
    assert_eq!(player.state()["phase"], "hide");
    press_spot(&mut player, "ready");
    assert!(only_ready(&player) && player.state()["turn"] == 1);
    press_spot(&mut player, "ready");
    for turn in [1, 2, 1, 2] {
        assert_eq!((&player.state()["phase"], &player.state()["turn"]), (&json!("play"), &json!(turn)));
        press_spot(&mut player, "at00");
        settle(&mut player);
        assert!(only_ready(&player) && player.state()["turn"] == 3 - turn);
        press_spot(&mut player, "ready");
        if turn == 2 {
            break;
        }
    }
    // A saved game comes back
    let mut again = open(GAME, FRIEND, 5).unwrap();
    assert!(again.restore(&player.save()).unwrap());
    assert_eq!((boats(&again, 1), boats(&again, 2), table(&again, 1)), (boats(&player, 1), boats(&player, 2), table(&player, 1)));
}

#[test]
fn a_demo_plays_whole_games_by_itself() {
    // (On the two players' level, where it's still Captain Murk, both sides)
    let mut player = open(GAME, FRIEND, 4).unwrap();
    player.set_demo(true);
    player.items(false).unwrap();
    let (mut shuffled, mut turned, mut carried, mut threw, mut sunk, mut won) = (false, false, false, [0; 3], false, Vec::new());
    let (mut frames, mut was_over, mut was_flying, mut marked, mut shortest) = (0, false, false, 0.0_f64, f64::MAX);
    let mut before = player.state()["fleets"][0].clone();
    while won.len() < 2 || player.state()["over"] == true {
        player.frame(0.05).unwrap();
        frames += 1;
        assert!(frames < 40_000, "the demo is stuck: {}", player.state());
        if frames % 20 == 0 { player.items(false).unwrap(); }
        let state = player.state();
        assert!(!player.pointer(PointerPhase::Down, 0.5, 0.95).unwrap() && !player.key("r").unwrap(), "something pressed reached it");
        assert!(!player.is_finished() && state["phase"] != "pass");
        if state["phase"] == "hide" {
            let now = &state["fleets"][0];
            if *now != before {
                match state["auto"]["step"].as_i64().unwrap() { 1 => shuffled = true, 2 => turned = true, 3 => carried = true, _ => {} }
            }
            check_hidden(&player, 1);
        }
        before = state["fleets"][0].clone();
        if state["auto"]["at"].is_array() { marked += 0.05; }
        let flying = state["ball"].is_object();
        if flying && !was_flying { threw[state["turn"].as_u64().unwrap() as usize] += 1; shortest = shortest.min(marked); marked = 0.0; }
        was_flying = flying;
        sunk |= state["says"] == "That's a whole boat!";
        let over = state["over"] == true;
        if over && !was_over { won.push((state["won"].as_i64().unwrap(), threw)); threw = [0; 3]; }
        was_over = over;
    }
    println!("won, with throws: {won:?}");
    assert!(shuffled && turned && carried && sunk, "shuffled {shuffled}, turned {turned}, carried {carried}, sunk {sunk}");
    assert!(shortest > 0.9, "it threw after showing where for only {shortest}s");
    for (_, threw) in &won { assert!(threw[1] > 10 && threw[2] > 10 && threw[1] < 56 && threw[2] < 56, "{threw:?}"); }
}
