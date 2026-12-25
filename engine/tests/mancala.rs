//! Mancala: sowing, going again, catching, and the end, against rules worked out here, and that each rival beats the one below.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};

const GAME: &str = "mancala";
const FRIEND: usize = 3;

fn counts(player: &Player) -> Vec<usize> {
    player.state()["bowls"].as_array().unwrap().iter().map(|b| b.as_array().unwrap().len()).collect()
}

/// Lets goos hop until somebody has to choose by hand, or it's over.
fn settle(player: &mut Player, computer: bool) {
    for _ in 0..6000 {
        let state = player.state();
        let still = state["hand"].as_array().unwrap().is_empty();
        if player.is_finished() || still && state["over"] != true && !(computer && state["turn"] == 2) {
            return;
        }
        player.frame(0.05).unwrap();
    }
    panic!("it never settles");
}

/// The rules again, in this test's own words. Gives whose turn is next, or 0 at the end.
fn sow(b: &mut [usize], side: usize, from: usize) -> usize {
    let (home, skip) = if side == 1 { (6, 13) } else { (13, 6) };
    let mut left = std::mem::take(&mut b[from]);
    let mut at = from;
    while left > 0 {
        at = (at + 1) % 14;
        if at != skip {
            b[at] += 1;
            left -= 1;
        }
    }
    let own = if side == 1 { 0..6 } else { 7..13 };
    if own.contains(&at) && b[at] == 1 && b[12 - at] > 0 {
        b[home] += 1 + std::mem::take(&mut b[12 - at]);
        b[at] = 0;
    }
    if b[..6].iter().sum::<usize>() == 0 || b[7..13].iter().sum::<usize>() == 0 {
        for i in 0..13 {
            if i != 6 {
                let to = if i < 6 { 6 } else { 13 };
                b[to] += std::mem::take(&mut b[i]);
            }
        }
        return 0;
    }
    if at == home { side } else { 3 - side }
}

/// A position with so many goos in each bowl, and whose turn it is.
fn set(player: &mut Player, counts: &[usize], turn: i64) {
    let mut n = 0..;
    let bowls: Vec<Vec<i32>> = counts.iter().map(|c| n.by_ref().take(*c).collect()).collect();
    player.act(&json!(["set", { "bowls": bowls, "turn": turn, "met": true, "hand": [], "wait": 0.0 }])).unwrap();
}

#[test]
fn every_scoop_goes_as_the_rules_say_and_every_game_ends() {
    let mut random = Random::new(3);
    for seed in 0..25 {
        let mut player = open(GAME, FRIEND, seed).unwrap();
        let (mut b, mut turn) = (counts(&player), 1);
        assert_eq!(b, [4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0]);
        let mut turns = 0;
        while turn != 0 {
            let open: Vec<usize> = (0..6).map(|i| i + (turn - 1) * 7).filter(|i| b[*i] > 0).collect();
            // (Only one's own bowls with goos in them can be scooped)
            let mut spots: Vec<String> = player.spots().iter().map(|s| s.id.clone()).collect();
            spots.sort_by_key(|id| id[1..].parse::<usize>().unwrap());
            assert_eq!(spots, open.iter().map(|i| format!("b{i}")).collect::<Vec<_>>());
            let from = open[random.below(open.len())];
            press_spot(&mut player, &format!("b{from}"));
            settle(&mut player, false);
            turn = sow(&mut b, turn, from);
            assert_eq!(counts(&player), b);
            assert_eq!(b.iter().sum::<usize>(), 48);
            turns += 1;
            assert!(turns < 300);
        }
        assert_eq!((b[6] + b[13], player.state()["over"].clone()), (48, json!(true)));
        let won = player.state()["won"].as_i64().unwrap();
        assert_eq!(won, match b[6].cmp(&b[13]) { std::cmp::Ordering::Greater => 1, std::cmp::Ordering::Less => 2, _ => 0 });
        assert!(player.status().unwrap().finished);
    }
}

#[test]
fn known_positions() {
    // [before, whose turn, bowl, after, whose turn next (0 for the end)]
    let all: [([usize; 14], usize, usize, [usize; 14], i64); 5] = [
        // The third bowl's four end at home
        ([4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0], 1, 2, [4, 4, 0, 5, 5, 5, 1, 4, 4, 4, 4, 4, 4, 0], 1),
        // One into an empty bowl catches the five across, and itself
        ([0, 1, 0, 2, 0, 0, 7, 1, 1, 1, 5, 1, 1, 9], 1, 1, [0, 0, 0, 2, 0, 0, 13, 1, 1, 1, 0, 1, 1, 9], 2),
        // Nothing across: nothing is caught
        ([0, 1, 0, 2, 0, 0, 7, 1, 1, 1, 0, 1, 1, 9], 1, 1, [0, 0, 1, 2, 0, 0, 7, 1, 1, 1, 0, 1, 1, 9], 2),
        // Thirteen go all the way around, past the other home, into the bowl they came from, and catch what's across
        ([0, 0, 13, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 3], 1, 2, [1, 1, 0, 1, 1, 1, 4, 2, 2, 2, 0, 2, 2, 3], 2),
        // The last one leaves, and the other side keeps what it has
        ([0, 0, 0, 0, 0, 1, 20, 3, 0, 0, 0, 0, 2, 22], 1, 5, [0, 0, 0, 0, 0, 0, 21, 0, 0, 0, 0, 0, 0, 27], 0),
    ];
    for (before, turn, from, after, next) in all {
        let mut player = open(GAME, FRIEND, 1).unwrap();
        set(&mut player, &before, turn as i64);
        press_spot(&mut player, &format!("b{from}"));
        settle(&mut player, false);
        assert_eq!(counts(&player), after);
        let state = player.state();
        assert_eq!(if state["over"] == true { json!(0) } else { state["turn"].clone() }, next);
        let mut b = before;
        assert_eq!((sow(&mut b, turn, from) as i64, b), (next, after), "this test's own rules");
    }
}

/// The bowl a rival scoops from a position, counted from its own side.
fn choose(player: &mut Player, b: &[usize]) -> usize {
    set(player, b, 2);
    for _ in 0..4000 {
        player.frame(0.05).unwrap();
        let state = player.state();
        if !state["hand"].as_array().unwrap().is_empty() {
            return state["over_at"].as_u64().unwrap() as usize - 7;
        }
    }
    panic!("it never scoops");
}

/// Two rivals against each other. The levels' points at the end.
fn duel(first: usize, second: usize, seed: u64) -> (usize, usize) {
    let mut players = [open(GAME, first, seed).unwrap(), open(GAME, second, seed + 100).unwrap()];
    let (mut b, mut turn) = (vec![4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0], 1);
    // (A chance opening, so games differ)
    let opening = Random::new(seed).below(6);
    turn = sow(&mut b, turn, if opening == 2 { 3 } else { opening });
    while turn != 0 {
        // Each rival plays side 2 of its own game, so the first one sees the board turned around
        let from = if turn == 2 { choose(&mut players[1], &b) + 7 } else { let turned: Vec<usize> = (0..14).map(|i| b[(i + 7) % 14]).collect(); choose(&mut players[0], &turned) };
        turn = sow(&mut b, turn, from);
    }
    (b[6], b[13])
}

#[test]
fn each_rival_beats_the_one_below() {
    let games = std::env::var("GAMES").map_or(12, |n| n.parse().unwrap());
    for (low, high) in [(0, 1), (1, 2)] {
        let (mut won, mut lost) = (0, 0);
        for seed in 0..games {
            let (a, b) = if seed % 2 == 0 { duel(high, low, seed) } else { let (a, b) = duel(low, high, seed); (b, a) };
            if a > b { won += 1 } else if a < b { lost += 1 }
        }
        println!("level {high} against {low}: {won} won, {lost} lost");
        assert!(won * 4 >= games * 3, "level {high} won {won} and lost {lost} of {games} against {low}");
    }
}

/// How often a way to play wins against a rival, of 12 games. `care` goes again when it can, and else brings home the most.
fn wins(level: usize, care: bool) -> usize {
    let mut random = Random::new(8);
    (0..12)
        .filter(|seed| {
            let mut player = open(GAME, level, *seed).unwrap();
            settle(&mut player, true);
            let mut first = true;
            while !player.is_finished() {
                let b = counts(&player);
                let open: Vec<usize> = (0..6).filter(|i| b[*i] > 0).collect();
                let gain = |i: usize| { let mut next = b.clone(); let again = sow(&mut next, 1, i) == 1; (next[6] - b[6]) * 2 + usize::from(again) * 3 };
                // (Begun by chance, so no two games are alike)
                let from = if care && !std::mem::take(&mut first) { *open.iter().max_by_key(|i| gain(**i)).unwrap() } else { open[random.below(open.len())] };
                press_spot(&mut player, &format!("b{from}"));
                settle(&mut player, true);
            }
            player.state()["won"] == 1
        })
        .count()
}

#[test]
fn a_child_can_beat_sprig_and_careless_play_does_worse() {
    let (child, careless, king) = (wins(0, true), wins(0, false), wins(2, true));
    println!("{} against Granny Marl", wins(1, true));
    println!("of 12: {child} against Sprig with a little care, {careless} without, {king} against the King");
    assert!(child >= 8 && careless + 3 <= child && king <= 3, "{child}, {careless}, {king}");
}

#[test]
fn undo_and_a_saved_game_go_back_to_where_they_were() {
    let mut player = open(GAME, 1, 5).unwrap();
    settle(&mut player, true);
    let before: Value = player.state()["bowls"].clone();
    press_spot(&mut player, "b0");
    for _ in 0..8 { player.frame(0.05).unwrap(); }
    // Closed with goos in the air
    let mut again = open(GAME, 1, 5).unwrap();
    assert!(again.restore(&player.save()).unwrap());
    settle(&mut again, true);
    settle(&mut player, true);
    assert_eq!(counts(&again).iter().sum::<usize>(), 48);
    assert!(player.undo().unwrap());
    assert_eq!(player.state()["bowls"], before);
    assert_eq!(player.state()["turn"], 1);
}

#[test]
fn a_demo_plays_by_itself() {
    let mut player = open(GAME, 0, 9).unwrap();
    player.set_demo(true);
    let (mut frames, mut games, mut again, mut caught, mut scoops) = (0, 0, false, false, [0, 0]);
    let mut was = player.state();
    let mut shown = 0.0_f64;
    let mut shortest = f64::MAX;
    while games < 3 {
        player.frame(0.05).unwrap();
        if frames % 10 == 0 { common::calls_nobody_you(&mut player); }
        frames += 1;
        assert!(frames < 100_000 && !player.is_finished(), "the demo is stuck: {}", player.state());
        let state = player.state();
        if !state["demo_bowl"].is_null() { shown += 0.05; }
        if !was["demo_bowl"].is_null() && state["demo_bowl"].is_null() && state["over"] != true {
            shortest = shortest.min(shown);
            shown = 0.0;
            let bowl = was["demo_bowl"].as_u64().unwrap() as usize;
            scoops[bowl / 7] += 1;
        }
        let says = state["says"].as_str().unwrap();
        again |= says.contains("again");
        caught |= says.contains("Caught");
        if was["over"] == true && state["over"] == false { games += 1; }
        assert!(!player.key("1").unwrap());
        was = state;
    }
    println!("scoops {scoops:?}, a bowl showed at least {shortest:.2}s");
    assert!(scoops[0] > 5 && scoops[1] > 5 && again && caught);
    assert!(shortest > 0.9);
}
