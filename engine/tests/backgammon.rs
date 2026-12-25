//! Backgammon: every move allowed or not beside this test's own rules, dice that are fair and that nobody looks at, and
//! rivals that each beat the one below.

mod common;
use common::{enough, open, press_spot};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};
use std::collections::BTreeSet;

const GAME: &str = "backgammon";
const FRIEND: usize = 3;

/// Goos on each place as their own side counts them: 0 is off, and 25 out in the clouds.
type Side = [usize; 26];
type Step = (usize, usize, usize);

#[derive(Clone, Debug, PartialEq)]
struct Board {
    sides: [Side; 2],
    turn: usize,
    dice: Vec<usize>,
}

impl Board {
    fn start() -> Self {
        let mut side = [0; 26];
        (side[24], side[13], side[8], side[6]) = (2, 5, 3, 5);
        Self { sides: [side; 2], turn: 0, dice: Vec::new() }
    }
    fn of(player: &Player) -> Self {
        let state = player.state();
        let places: Vec<Vec<usize>> = serde_json::from_value(state["places"].clone()).unwrap();
        let mut sides = [[0; 26]; 2];
        for (place, goos) in places.iter().enumerate() {
            for goo in goos {
                if *goo < 15 { sides[0][place] += 1 } else { sides[1][25 - place] += 1 }
            }
        }
        for side in 0..2 {
            sides[side][0] = state["off"][side].as_array().unwrap().len();
            assert_eq!(sides[side].iter().sum::<usize>(), 15);
        }
        // Nobody shares a place
        assert!((1..25).all(|place| sides[0][place] == 0 || sides[1][25 - place] == 0));
        Self { sides, turn: state["turn"].as_u64().unwrap().max(1) as usize - 1, dice: serde_json::from_value(state["dice"].clone()).unwrap() }
    }
    /// This board as the game keeps it, with the side to move as side `as_side`.
    fn state(&self, as_side: usize) -> Value {
        let mut places = vec![Vec::new(); 26];
        let mut off = [Vec::new(), Vec::new()];
        for side in 0..2 {
            let theirs = &self.sides[if as_side == 0 { side ^ self.turn } else { side ^ self.turn ^ 1 }];
            let mut goo = side * 15;
            for (place, many) in theirs.iter().enumerate() {
                for _ in 0..*many {
                    if place == 0 { off[side].push(goo) } else { places[if side == 0 { place } else { 25 - place }].push(goo) }
                    goo += 1;
                }
            }
        }
        json!({ "places": places, "off": off, "turn": as_side + 1, "dice": self.dice, "rolled": [self.dice[0], self.dice[self.dice.len() - 1]], "wait": 0.0, "stuck": false, "met": true, "picked": -1, "over": false, "won": 0 })
    }
    fn walk(&mut self, (from, to, die): Step) {
        let (me, foe) = (self.turn, 1 - self.turn);
        self.sides[me][from] -= 1;
        self.sides[me][to] += 1;
        if to > 0 && self.sides[foe][25 - to] == 1 {
            self.sides[foe][25 - to] = 0;
            self.sides[foe][25] += 1;
        }
        let at = self.dice.iter().position(|other| *other == die).unwrap();
        self.dice.remove(at);
    }
    /// What one die can do, whatever the other does.
    fn single(&self) -> Vec<Step> {
        let (me, foe) = (&self.sides[self.turn], &self.sides[1 - self.turn]);
        let dice: BTreeSet<usize> = self.dice.iter().copied().collect();
        let mut all = Vec::new();
        for die in dice {
            for from in 1..=25 {
                if me[from] == 0 || (me[25] > 0 && from < 25) {
                    continue;
                }
                if from > die {
                    if foe[25 - (from - die)] < 2 {
                        all.push((from, from - die, die));
                    }
                } else if me[7..].iter().all(|many| *many == 0) && (from == die || me[from + 1..].iter().all(|many| *many == 0)) {
                    all.push((from, 0, die));
                }
            }
        }
        all
    }
    fn most(&self) -> usize {
        self.single().into_iter().map(|step| { let mut next = self.clone(); next.walk(step); 1 + next.most() }).max().unwrap_or(0)
    }
    /// What the rules allow: as many dice as can be, and the larger when only one can.
    fn allowed(&self) -> BTreeSet<Step> {
        let most = self.most();
        let steps: BTreeSet<Step> = self.single().into_iter().filter(|step| { let mut next = self.clone(); next.walk(*step); next.most() + 1 == most }).collect();
        if self.dice.len() == 2 && most == 1 {
            let large = *self.dice.iter().max().unwrap();
            if steps.iter().any(|step| step.2 == large) {
                return steps.into_iter().filter(|step| step.2 == large).collect();
            }
        }
        steps
    }
}

fn settle(player: &mut Player) {
    for _ in 0..4000 {
        if player.is_finished() || !player.spots().is_empty() {
            return;
        }
        player.frame(0.1).unwrap();
    }
    panic!("it never settles: {}", player.state());
}

/// Everything the game lets the side to move do, as from and to, by picking each goo.
fn offered(player: &mut Player) -> BTreeSet<(usize, usize)> {
    let froms: Vec<usize> = player.spots().iter().filter_map(|spot| spot.id.strip_prefix('p').and_then(|id| id.parse().ok())).collect();
    let mut all = BTreeSet::new();
    for from in froms {
        player.act(&json!(["set", { "picked": from }])).unwrap();
        all.extend(player.spots().iter().filter_map(|spot| spot.id.strip_prefix("to").and_then(|id| id.parse().ok())).map(|to| (from, to)));
    }
    player.act(&json!(["set", { "picked": -1 }])).unwrap();
    all
}

#[test]
fn whole_games_allow_just_what_the_rules_do() {
    let mut random = Random::new(2);
    for seed in 0..2 {
        let mut player = open(GAME, FRIEND, seed).unwrap();
        assert_eq!(Board::of(&player).sides, Board::start().sides);
        let mut turns = 0;
        loop {
            settle(&mut player);
            if player.is_finished() {
                break;
            }
            let mut board = Board::of(&player);
            let allowed = board.allowed();
            let ways: BTreeSet<(usize, usize)> = allowed.iter().map(|step| (step.0, step.1)).collect();
            assert_eq!(offered(&mut player), ways, "{board:?}");
            let all: Vec<Step> = allowed.into_iter().collect();
            // (The game goes off with the smaller die that does it)
            let (from, to, _) = all[random.below(all.len())];
            let step = *all.iter().filter(|step| (step.0, step.1) == (from, to)).min_by_key(|step| step.2).unwrap();
            player.act(&json!(["set", { "picked": from }])).unwrap();
            press_spot(&mut player, &format!("to{to}"));
            board.walk(step);
            assert_eq!(Board::of(&player).sides, board.sides);
            turns += 1;
            assert!(turns < 2000);
        }
        let won = player.state()["won"].as_u64().unwrap() as usize - 1;
        assert_eq!(Board::of(&player).sides[won][0], 15);
    }
}

fn set(player: &mut Player, me: &[(usize, usize)], foe: &[(usize, usize)], dice: &[usize]) -> Board {
    let side = |parts: &[(usize, usize)]| {
        let mut side = [0; 26];
        for (place, many) in parts {
            side[*place] = *many;
        }
        side[0] = 15 - side[1..].iter().sum::<usize>();
        side
    };
    let board = Board { sides: [side(me), side(foe)], turn: 0, dice: dice.to_vec() };
    player.act(&json!(["set", board.state(0)])).unwrap();
    board
}

#[test]
fn known_positions_are_played_as_the_rules_say() {
    let mut player = open(GAME, FRIEND, 1).unwrap();
    // Either die can go, but not both: the larger must
    set(&mut player, &[(10, 1), (1, 2)], &[(25 - 2, 2), (13, 2)], &[3, 5]);
    assert_eq!(offered(&mut player), BTreeSet::from([(10, 5)]));
    // Somebody in the clouds goes first, and can't land on two
    set(&mut player, &[(25, 1), (6, 3)], &[(4, 2), (20, 1)], &[4, 2]);
    assert_eq!(offered(&mut player), BTreeSet::from([(25, 23)]));
    // From the farthest place with a number that's too large, and not from nearer ones
    set(&mut player, &[(4, 1), (2, 2)], &[(6, 2)], &[6, 5]);
    assert_eq!(offered(&mut player), BTreeSet::from([(4, 0)]));
    // A hit sends one to the clouds
    set(&mut player, &[(8, 2)], &[(25 - 5, 1), (3, 2)], &[3, 1]);
    player.act(&json!(["set", { "picked": 8 }])).unwrap();
    press_spot(&mut player, "to5");
    assert_eq!(Board::of(&player).sides[1][25], 1);
    // A wall of six can't be passed, so the turn goes on to the other side
    set(&mut player, &[(24, 2)], &[(2, 2), (3, 2), (4, 2), (5, 2), (6, 2), (7, 2)], &[6, 1]);
    player.act(&json!(["set", { "stuck": true }])).unwrap();
    assert!(player.spots().is_empty());
    settle(&mut player);
    assert_eq!(player.state()["turn"], 2);
}

#[test]
fn dice_are_fair_and_undo_gives_the_same_roll() {
    let mut counts = [0; 7];
    for seed in 0..8 {
        let mut player = open(GAME, FRIEND, seed).unwrap();
        for _ in 0..60 {
            player.act(&json!(["set", { "dice": [], "wait": 0.0, "met": true }])).unwrap();
            player.frame(0.1).unwrap();
            for die in player.state()["rolled"].as_array().unwrap() {
                counts[die.as_u64().unwrap() as usize] += 1;
            }
        }
    }
    assert!(counts[1..].iter().all(|count| (120..=200).contains(count)), "{counts:?}");

    let mut player = open(GAME, 0, 3).unwrap();
    let mut rolls = Vec::new();
    for _ in 0..2 {
        settle(&mut player);
        let before = Board::of(&player);
        let rolled = player.state()["rolls"].clone();
        // The same first goo each time, until the turn has come round again
        while player.state()["rolls"] == rolled {
            let spots = player.spots();
            let spot = spots.iter().find(|spot| spot.id.starts_with("to")).unwrap_or(&spots[0]).id.clone();
            press_spot(&mut player, &spot);
            settle(&mut player);
        }
        rolls.push(player.state()["chance"].clone());
        while Board::of(&player) != before {
            assert!(player.undo().unwrap());
        }
    }
    assert_eq!(rolls[0], rolls[1]);
}

/// Plays what a rival does with its dice, in the test's board.
fn play(player: &mut Player, board: &mut Board) {
    while !board.dice.is_empty() {
        let allowed = board.allowed();
        if allowed.is_empty() {
            break;
        }
        player.act(&json!(["set", board.state(1)])).unwrap();
        let many = board.dice.len();
        for _ in 0..3000 {
            player.frame(0.5).unwrap();
            if player.state()["dice"].as_array().unwrap().len() < many {
                break;
            }
        }
        // (Its goos are side 2, and the board's side to move)
        let after = Board::of(player);
        let step = allowed
            .into_iter()
            .find(|step| {
                let mut next = board.clone();
                next.walk(*step);
                next.sides[board.turn] == after.sides[1] && next.sides[1 - board.turn] == after.sides[0]
            })
            .expect("a rival only does what the rules allow");
        board.walk(step);
        if board.sides[board.turn][0] == 15 {
            return;
        }
    }
}

/// Whether `high` wins a game against `low`.
fn duel(high: usize, low: usize, seed: u64) -> bool {
    let mut players = [open(GAME, high, seed).unwrap(), open(GAME, low, seed + 50).unwrap()];
    let mut random = Random::new(seed);
    let mut board = Board::start();
    board.turn = seed as usize % 2;
    for _ in 0..400 {
        let (a, b) = (random.below(6) + 1, random.below(6) + 1);
        board.dice = if a == b { vec![a; 4] } else { vec![a, b] };
        let turn = board.turn;
        play(&mut players[turn], &mut board);
        if board.sides[turn][0] == 15 {
            return turn == 0;
        }
        board.turn = 1 - turn;
    }
    panic!("a game never ends");
}

fn wins(high: usize, low: usize) -> (u64, u64) {
    let games = std::env::var("GAMES").map_or(24, |games| games.parse().unwrap());
    let won = (0..games).filter(|seed| duel(high, low, *seed)).count() as u64;
    println!("level {high} against {low}: {won} of {games}");
    (won, games)
}

#[test]
fn granny_marl_beats_sprig() {
    let (won, games) = wins(1, 0);
    assert!(won * 4 >= games * 3);
}

#[test]
fn the_king_beats_granny_marl() {
    let (won, games) = wins(2, 1);
    assert!(won * 9 >= games * 5);
}

/// A child who sends goos back when they can, and else goes with the one farthest behind.
#[test]
fn a_child_can_beat_sprig() {
    let won = enough(6, 10, |seed| {
        let mut player = open(GAME, 0, seed as u64).unwrap();
        loop {
            settle(&mut player);
            if player.is_finished() {
                return player.status().unwrap().won;
            }
            let board = Board::of(&player);
            let (from, to, _) = board.allowed().into_iter().max_by_key(|step| (step.1 > 0 && board.sides[1][25 - step.1] == 1, step.1 > 0 && board.sides[0][step.1] > 0, step.0)).unwrap();
            player.act(&json!(["set", { "picked": from }])).unwrap();
            press_spot(&mut player, &format!("to{to}"));
        }
    });
    assert!(won, "a child beat Sprig less than 6 times of 10");
}

#[test]
fn no_rival_looks_at_the_dice_to_come() {
    for level in 0..3 {
        let mut board = Board::start();
        board.turn = 1;
        board.dice = vec![4, 3];
        let steps: Vec<Board> = (0..4)
            .map(|chance| {
                let mut player = open(GAME, level, 5).unwrap();
                let mut state = board.state(1);
                state["chance"] = json!(chance * 7919 + 11);
                player.act(&json!(["set", state])).unwrap();
                while player.state()["dice"].as_array().unwrap().len() == 2 {
                    player.frame(0.1).unwrap();
                }
                Board::of(&player)
            })
            .collect();
        assert!(steps.iter().all(|step| *step == steps[0]));
    }
}

/// `cargo test --release --test backgammon -- --ignored --nocapture how_long` prints how long the King's frames take.
#[test]
#[ignore = "It only prints times"]
fn how_long_the_king_thinks() {
    for dice in [vec![3, 1], vec![6, 5], vec![1; 4], vec![2; 4]] {
        let mut board = Board::start();
        board.turn = 1;
        board.dice = dice.clone();
        let mut player = open(GAME, 2, 5).unwrap();
        player.act(&json!(["set", board.state(1)])).unwrap();
        let (mut frames, mut longest) = (0, std::time::Duration::ZERO);
        while player.state()["dice"].as_array().unwrap().len() == dice.len() {
            let one = std::time::Instant::now();
            player.frame(0.016).unwrap();
            longest = longest.max(one.elapsed());
            frames += 1;
        }
        println!("{dice:?}: {frames} frames, {longest:.1?} at most");
    }
}

#[test]
fn a_demo_plays_by_itself() {
    let mut player = open(GAME, 0, 5).unwrap();
    player.set_demo(true);
    let (mut frames, mut games, mut hit, mut off, mut double, mut steps) = (0, 0, false, [false; 2], false, [0, 0]);
    let mut was = player.state();
    let (mut shown, mut shortest) = (0.0_f64, f64::MAX);
    while games < 2 {
        player.frame(0.05).unwrap();
        if frames % 10 == 0 { common::calls_nobody_you(&mut player); }
        frames += 1;
        assert!(frames < 100_000 && !player.is_finished(), "the demo is stuck: {}", player.state());
        let state = player.state();
        if state["picked"].as_i64().unwrap() >= 0 { shown += 0.05; }
        if was["picked"].as_i64().unwrap() >= 0 && state["picked"] == -1 && was["places"] != state["places"] {
            shortest = shortest.min(shown);
            shown = 0.0;
            steps[state["turn"].as_u64().unwrap() as usize - 1] += 1;
        }
        hit |= !state["places"][0].as_array().unwrap().is_empty() || !state["places"][25].as_array().unwrap().is_empty();
        for side in 0..2 { off[side] |= !state["off"][side].as_array().unwrap().is_empty(); }
        double |= state["dice"].as_array().unwrap().len() == 4;
        if was["over"] == true && state["over"] == false { games += 1; }
        assert!(!player.key("Enter").unwrap());
        was = state;
    }
    println!("steps {steps:?}, a goo was shown picked at least {shortest:.2}s");
    assert!(steps[0] > 20 && steps[1] > 20 && hit && double && (off[0] || off[1]));
    assert!(shortest > 0.8);
}

/// With a goo picked, a finger beside a place it can go to takes the nearest, can slide to another, and does nothing far from both.
#[test]
fn a_finger_slides_to_the_place_it_means() {
    let mut player = open(GAME, FRIEND, 1).unwrap();
    let ready = |player: &mut Player| {
        set(player, &[(12, 1), (1, 2)], &[(20, 2)], &[2, 4]);
        player.act(&json!(["set", { "picked": 12 }])).unwrap();
    };
    ready(&mut player);
    let at = |id: &str| player.spots().iter().find(|s| s.id == id).unwrap().middle();
    let (near, far) = (at("to10"), at("to8"));
    let mut slide = |from: (f32, f32), to: (f32, f32)| {
        ready(&mut player);
        player.pointer(PointerPhase::Down, from.0, from.1).unwrap();
        player.pointer(PointerPhase::Move, to.0, to.1).unwrap();
        player.items(true).unwrap();
        player.pointer(PointerPhase::Up, to.0, to.1).unwrap();
        let me = Board::of(&player).sides[0];
        [12, 10, 8].into_iter().find(|p| me[*p] == 1).unwrap()
    };
    assert_eq!(slide(near, far), 8);
    assert_eq!(slide(far, near), 10);
    assert_eq!(slide((far.0, far.1 + 0.06), (far.0, far.1 + 0.06)), 8);
    assert_eq!(slide(near, (1.0 - near.0, near.1 + 0.5)), 12);
}
