//! Dominoes: rounds played beside this test's own rules, what everybody knows of a hand, that no rival looks at what's
//! hidden, and that each plays better than the one below.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

const GAME: &str = "dominoes";
const TABLE: usize = 3;
const FRIEND: usize = 4;

/// A tile's halves, in the order the game numbers them.
fn tile(id: usize) -> (usize, usize) {
    let mut left = id;
    for high in 0..7 {
        if left <= high {
            return (left, high);
        }
        left -= high + 1;
    }
    panic!("no tile {id}");
}

#[derive(Clone, Debug, PartialEq)]
struct Round {
    hands: Vec<Vec<usize>>,
    pile: Vec<usize>,
    line: Vec<Value>,
    ends: Option<[usize; 2]>,
    lacks: Vec<Vec<usize>>,
    turn: usize,
    passes: usize,
}

impl Round {
    fn deal(random: &mut Random, seats: usize) -> Self {
        let mut all: Vec<usize> = (0..28).collect();
        random.shuffle(&mut all);
        let hands = (0..seats).map(|_| all.split_off(all.len() - if seats == 2 { 7 } else { 5 })).collect();
        Self { hands, pile: all, line: Vec::new(), ends: None, lacks: vec![Vec::new(); seats], turn: 0, passes: 0 }
    }
    fn of(player: &Player) -> Self {
        let state = player.state();
        let list = |value: &Value| serde_json::from_value(value.clone()).unwrap();
        let ends: Vec<i64> = serde_json::from_value(state["ends"].clone()).unwrap();
        Self {
            hands: serde_json::from_value(state["hands"].clone()).unwrap(),
            pile: list(&state["pile"]),
            line: state["line"].as_array().unwrap().clone(),
            ends: (ends[0] >= 0).then(|| [ends[0] as usize, ends[1] as usize]),
            lacks: serde_json::from_value(state["lacks"].clone()).unwrap(),
            turn: state["turn"].as_u64().unwrap() as usize - 1,
            passes: state["passes"].as_u64().unwrap() as usize,
        }
    }
    fn fits(&self, id: usize, end: usize) -> bool {
        let (a, b) = tile(id);
        self.ends.is_none_or(|ends| a == ends[end] || b == ends[end])
    }
    fn can(&self, side: usize) -> bool {
        self.hands[side].iter().any(|id| self.fits(*id, 0) || self.fits(*id, 1))
    }
    fn put(&mut self, id: usize, end: usize) {
        assert!(self.fits(id, end), "{id} at {end} of {:?}", self.ends);
        let (a, b) = tile(id);
        self.ends = Some(self.ends.map_or([a, b], |mut ends| {
            ends[end] = if a == ends[end] { b } else { a };
            ends
        }));
        self.line.push(json!({ "id": id, "end": end, "by": self.turn + 1 }));
        self.hands[self.turn].retain(|other| *other != id);
        self.passes = 0;
        if !self.hands[self.turn].is_empty() {
            self.turn = (self.turn + 1) % self.hands.len();
        }
    }
    fn learn(&mut self, only: bool) {
        let ends = self.ends.unwrap();
        let known = &mut self.lacks[self.turn];
        if only {
            known.clear();
        }
        known.extend(ends);
        known.sort_unstable();
        known.dedup();
    }
    /// Draws one tile, or passes with none left.
    fn draw(&mut self) {
        assert!(!self.can(self.turn));
        match self.pile.pop() {
            Some(id) => {
                self.hands[self.turn].push(id);
                self.learn(!self.can(self.turn));
            }
            None => {
                self.learn(false);
                self.passes += 1;
                if self.passes < self.hands.len() {
                    self.turn = (self.turn + 1) % self.hands.len();
                }
            }
        }
    }
    fn over(&self) -> bool {
        self.hands[self.turn].is_empty() || self.passes >= self.hands.len()
    }
    /// Who wins a finished round, and how many points they get.
    fn result(&self) -> Option<(usize, usize)> {
        let weights: Vec<usize> = self.hands.iter().map(|hand| hand.iter().map(|id| tile(*id).0 + tile(*id).1).sum()).collect();
        let sum: usize = weights.iter().sum();
        if self.hands[self.turn].is_empty() {
            return Some((self.turn, sum));
        }
        let least = *weights.iter().min().unwrap();
        let lightest: Vec<usize> = (0..weights.len()).filter(|side| weights[*side] == least).collect();
        (lightest.len() == 1).then(|| (lightest[0], sum - least))
    }
    fn check(&self) {
        let mut all: Vec<usize> = self.hands.concat();
        all.extend(&self.pile);
        all.extend(self.line.iter().map(|put| put["id"].as_u64().unwrap() as usize));
        all.sort_unstable();
        assert_eq!(all, (0..28).collect::<Vec<_>>());
        for (hand, lacks) in self.hands.iter().zip(&self.lacks) {
            // (Whoever just drew a tile that fits has it in hand until it's played)
            let wrong = hand.iter().filter(|id| lacks.contains(&tile(**id).0) || lacks.contains(&tile(**id).1)).count();
            assert!(wrong <= 1, "{hand:?} lacks {lacks:?}");
        }
    }
}

/// The same with `lacks` in order, to compare.
fn sorted(mut round: Round) -> Round {
    for lacks in &mut round.lacks {
        lacks.sort_unstable();
    }
    round
}

fn settle(player: &mut Player) {
    for _ in 0..4000 {
        if player.is_finished() || !player.spots().is_empty() {
            return;
        }
        player.frame(0.2).unwrap();
    }
    panic!("it never settles: {}", player.state());
}

/// Plays whole games, and checks every round of a friend's game beside this test's rules.
#[test]
fn rounds_follow_the_rules_with_two_people() {
    let mut random = Random::new(3);
    for seed in 0..6 {
        let mut player = open(GAME, FRIEND, seed).unwrap();
        // The highest double starts, by itself
        settle(&mut player);
        let first = player.state()["line"][0]["id"].as_u64().unwrap() as usize;
        let mut dealt = Round::of(&player);
        dealt.hands[1 - dealt.turn].push(first);
        let highest = dealt.hands.concat().into_iter().max_by_key(|id| { let (a, b) = tile(*id); a + b + if a == b { 100 } else { 0 } });
        assert_eq!(highest, Some(first));
        let mut scores = [0, 0];
        let mut round = sorted(Round::of(&player));
        loop {
            settle(&mut player);
            if player.is_finished() {
                break;
            }
            let phase = player.state()["phase"].clone();
            if phase == "pass" {
                assert_eq!(player.spots().len(), 1, "nothing of a hand shows while the phone is passed");
                press_spot(&mut player, "ready");
                continue;
            }
            if phase == "end" {
                assert!(round.over());
                if let Some((side, points)) = round.result() {
                    scores[side] += points;
                }
                assert_eq!(player.state()["scores"], json!(scores));
                press_spot(&mut player, "ready");
                settle(&mut player);
                round = sorted(Round::of(&player));
                round.check();
                continue;
            }
            assert_eq!(sorted(Round::of(&player)), round);
            if round.can(round.turn) {
                let id = *round.hands[round.turn].iter().filter(|id| round.fits(**id, 0) || round.fits(**id, 1)).nth(0).unwrap();
                press_spot(&mut player, &format!("t{id}"));
                if player.state()["picked"] == id {
                    let end = random.below(2);
                    press_spot(&mut player, &format!("end{end}"));
                    round.put(id, end);
                } else {
                    let end = player.state()["line"].as_array().unwrap().last().unwrap()["end"].as_u64().unwrap() as usize;
                    round.put(id, end);
                }
            } else {
                press_spot(&mut player, "draw");
                round.draw();
            }
            round.check();
        }
        if let Some((side, points)) = round.result() {
            scores[side] += points;
        }
        let won = usize::from(scores[1] >= 50);
        assert!(scores[won] >= 50 && scores[1 - won] < 50);
        assert_eq!((&player.state()["scores"], &player.state()["won"]), (&json!(scores), &json!(won + 1)));
    }
}

/// Plays a whole game as side 1, with `choose` picking among the tiles that fit. Whether it won.
fn whole_game(level: usize, seed: u64, choose: &mut dyn FnMut(&[usize]) -> usize) -> bool {
    let mut player = open(GAME, level, seed).unwrap();
    for _ in 0..3000 {
        settle(&mut player);
        if player.is_finished() {
            return player.status().unwrap().won;
        }
        let spots: Vec<String> = player.spots().iter().map(|spot| spot.id.clone()).collect();
        let tiles: Vec<usize> = spots.iter().filter_map(|id| id.strip_prefix('t').and_then(|id| id.parse().ok())).collect();
        if spots.iter().any(|id| id == "end0") {
            press_spot(&mut player, "end0");
        } else if tiles.is_empty() {
            press_spot(&mut player, &spots[0]);
        } else {
            press_spot(&mut player, &format!("t{}", choose(&tiles)));
        }
        Round::of(&player).check();
    }
    panic!("a game never ends");
}

#[test]
fn every_game_ends_and_a_child_can_beat_sprig() {
    let mut random = Random::new(5);
    let mut any = |tiles: &[usize]| tiles[random.below(tiles.len())];
    whole_game(TABLE, 1, &mut any);
    whole_game(TABLE, 2, &mut any);
    let heavy = &mut |tiles: &[usize]| *tiles.iter().max_by_key(|id| tile(**id).0 + tile(**id).1).unwrap();
    let won = (0..12).filter(|seed| whole_game(0, *seed, heavy)).count();
    println!("heaviest first beat Sprig {won} of 12");
    assert!(won >= 5, "{won} of 12");
}

fn show(player: &mut Player, round: &Round, me: usize) {
    // The rival is side 2 of its own game
    let hands = [&round.hands[1 - me], &round.hands[me]];
    let lacks = [&round.lacks[1 - me], &round.lacks[me]];
    let ends = round.ends.map_or([-1, -1], |ends| [ends[0] as i64, ends[1] as i64]);
    player.act(&json!(["set", { "hands": hands, "lacks": lacks, "ends": ends, "line": round.line, "pile": round.pile, "turn": 2, "phase": "play", "first": -1, "picked": -1, "passes": 0, "wait": 0.0, "met": true, "over": false }])).unwrap();
}

/// The tile and the end a rival plays.
fn choose(player: &mut Player, round: &Round, me: usize) -> (usize, usize) {
    show(player, round, me);
    for _ in 0..2000 {
        player.frame(0.2).unwrap();
        let state = player.state();
        let line = state["line"].as_array().unwrap();
        if line.len() > round.line.len() {
            let put = line.last().unwrap();
            return (put["id"].as_u64().unwrap() as usize, put["end"].as_u64().unwrap() as usize);
        }
    }
    panic!("it never plays");
}

/// What side 0 gains over side 1 in many rounds, each deal played twice with the hands changed over.
fn margin(high: usize, low: usize, deals: u64) -> (f64, f64) {
    let mut players = [open(GAME, high, 1).unwrap(), open(GAME, low, 2).unwrap()];
    let mut random = Random::new(7);
    let (mut points, mut wins, mut played) = (0.0, 0.0, 0.0);
    for _ in 0..deals {
        let dealt = Round::deal(&mut random, 2);
        for swapped in [false, true] {
            let mut round = dealt.clone();
            round.turn = usize::from(swapped);
            if swapped {
                round.hands.swap(0, 1);
            }
            while !round.over() {
                if round.can(round.turn) {
                    let turn = round.turn;
                    let (id, end) = choose(&mut players[turn], &round, turn);
                    round.put(id, end);
                } else {
                    round.draw();
                }
            }
            played += 1.0;
            if let Some((side, gained)) = round.result() {
                points += if side == 0 { gained as f64 } else { -(gained as f64) };
                wins += if side == 0 { 1.0 } else { 0.0 };
            } else {
                wins += 0.5;
            }
        }
    }
    (points / played, wins / played)
}

#[test]
fn each_rival_plays_better_than_the_one_below() {
    let deals = std::env::var("GAMES").map_or(40, |games| games.parse().unwrap());
    for (high, low) in [(1, 0), (2, 1)] {
        let (points, wins) = margin(high, low, deals);
        println!("level {high} gains {points:.2} a round on {low}, and wins {wins:.2}");
        assert!(std::env::var("GAMES").is_ok() || points > 0.8, "level {high} gains {points} a round on {low}");
    }
}

#[test]
fn no_rival_looks_at_what_is_hidden() {
    let mut random = Random::new(11);
    for seed in 0..5 {
        let mut round = Round::deal(&mut random, 2);
        round.turn = 0;
        for _ in 0..3 {
            while !round.can(round.turn) {
                round.draw();
            }
            let side = round.turn;
            let (id, end) = round.hands[side].iter().flat_map(|id| [(*id, 0), (*id, 1)]).find(|(id, end)| round.fits(*id, *end)).unwrap();
            round.put(id, end);
        }
        round.lacks = vec![Vec::new(); 2];
        if !round.can(1) {
            continue;
        }
        round.turn = 1;
        for level in 0..3 {
            // The other hand and the pile are changed over, in whatever way: the same tile is played
            let played: Vec<_> = (0..4)
                .map(|_| {
                    let mut other = round.clone();
                    let mut hidden = [other.hands[0].clone(), other.pile.clone()].concat();
                    random.shuffle(&mut hidden);
                    other.pile = hidden.split_off(other.hands[0].len());
                    other.hands[0] = hidden;
                    choose(&mut open(GAME, level, seed).unwrap(), &other, 1)
                })
                .collect();
            assert!(played.iter().all(|put| *put == played[0]), "level {level}: {played:?}");
        }
    }
}

#[test]
fn a_tile_that_fits_both_ends_asks_which_and_undo_brings_it_back() {
    let id = |a: usize, b: usize| (0..28).find(|id| tile(*id) == (a, b)).unwrap();
    let mut random = Random::new(1);
    let mut round = Round::deal(&mut random, 2);
    // The line is 2-5, and side 1 holds 2-5's neighbor 2-2 and a tile with both numbers' partners: 1-2 and 3-5
    let line = id(2, 5);
    let mine = [id(1, 2), id(3, 5), id(0, 0)];
    round.hands = vec![mine.to_vec(), vec![id(1, 1), id(3, 3), id(6, 6)]];
    round.pile = (0..28).filter(|id| *id != line && !round.hands.concat().contains(id)).collect();
    round.line = vec![json!({ "id": line, "end": 1, "by": 2 })];
    round.ends = Some([2, 5]);
    let mut player = open(GAME, 1, 4).unwrap();
    show(&mut player, &round, 1);
    player.act(&json!(["set", { "turn": 1 }])).unwrap();
    // One end only: it goes there at once
    press_spot(&mut player, &format!("t{}", id(3, 5)));
    assert_eq!(player.state()["ends"], json!([2, 3]));
    settle(&mut player);
    assert!(player.undo().unwrap());
    assert_eq!(player.state()["ends"], json!([2, 5]));
    // Both ends: it asks
    player.act(&json!(["set", { "ends": [2, 1], "line": [{ "id": id(1, 2), "end": 1, "by": 2 }], "hands": [[id(1, 2), id(0, 0)], [id(1, 1)]] }])).unwrap();
    press_spot(&mut player, &format!("t{}", id(1, 2)));
    assert_eq!(player.state()["picked"], id(1, 2));
    press_spot(&mut player, "end0");
    assert_eq!(player.state()["ends"], json!([1, 1]));
}

/// `cargo test --release --test dominoes -- --ignored --nocapture how_long` prints how long the King's frames take.
#[test]
#[ignore = "It only prints times"]
fn how_long_the_king_thinks() {
    for (level, seats) in [(2, 2), (TABLE, 4)] {
        let mut longest = std::time::Duration::ZERO;
        let mut player = open(GAME, level, 3).unwrap();
        for _ in 0..3 {
            settle(&mut player);
            let spots = player.spots();
            let spot = spots.iter().find(|spot| spot.id.starts_with("end")).unwrap_or(&spots[0]).id.clone();
            press_spot(&mut player, &spot);
            for _ in 0..200 {
                let one = std::time::Instant::now();
                player.frame(0.016).unwrap();
                longest = longest.max(one.elapsed());
            }
        }
        println!("{seats} at the table: {longest:.1?} at most");
    }
}

#[test]
fn a_demo_plays_whole_games_by_itself() {
    use fabric_engine_web::PointerPhase;
    // (On the two players' level, where a goo still plays each side)
    let mut player = open(GAME, FRIEND, 3).unwrap();
    player.set_demo(true);
    player.items(false).unwrap();
    let mut seen = std::collections::BTreeSet::new();
    let (mut frames, mut games, mut was_over, mut lifted, mut shortest, mut length) = (0, 0, false, 0.0_f64, f64::MAX, 0);
    let all = ["draw", "carried", "upper end", "lower end", "pass", "next round", "two", "four"];
    while games < 4 || !all.iter().all(|what| seen.contains(what)) {
        player.frame(0.05).unwrap();
        frames += 1;
        assert!(frames < 200_000, "not everything was shown: {seen:?}, {games} games, {}", player.state());
        if frames % 25 == 0 { player.items(false).unwrap(); }
        assert!(!player.pointer(PointerPhase::Down, 0.5, 0.95).unwrap() && !player.key("d").unwrap());
        let state = player.state();
        assert!(!player.is_finished() && state["phase"] != "pass");
        let seats = state["scores"].as_array().unwrap().len();
        assert_eq!(state["hands"].as_array().unwrap().len(), seats);
        seen.insert(if seats == 2 { "two" } else { "four" });
        if state["auto"]["carry"] == true { seen.insert("carried"); }
        if state["auto"]["press"] == true { seen.insert("draw"); }
        if state["auto"]["move"].is_array() { lifted += 0.05; }
        let line = state["line"].as_array().unwrap();
        if line.len() > length && line.len() > 1 {
            shortest = shortest.min(lifted);
            seen.insert(if line.last().unwrap()["end"] == 0 { "upper end" } else { "lower end" });
        }
        if line.len() != length { lifted = 0.0; length = line.len(); }
        if state["passes"].as_u64().unwrap() > 0 { seen.insert("pass"); }
        if state["phase"] == "end" && state["over"] != true { seen.insert("next round"); }
        let over = state["over"] == true;
        if over && !was_over { games += 1; }
        was_over = over;
    }
    println!("{games} games in {frames} frames, shortest {shortest:.2}s");
    assert!(shortest > 0.9, "it played after showing the tile for only {shortest}s");
}

#[test]
fn a_tile_dragged_to_an_end_is_played() {
    // (Also from beside the table, on a phone held sideways)
    for beside in [0.0, 1.0] {
        let mut player = open(GAME, 0, 7).unwrap();
        player.set_spare([beside, 0.0]).unwrap();
        let place = |player: &Player, name: &str| player.spots().iter().find(|s| s.id.starts_with(name)).map(|s| (s.id.clone(), player.shown_at([s.x, s.y, s.w, s.h])));
        // Until it's your turn with a tile that fits
        let mut own = None;
        for _ in 0..2000 {
            own = place(&player, "t");
            if own.is_some() {
                break;
            }
            if place(&player, "draw").is_some() { press_spot(&mut player, "draw"); }
            player.frame(0.05).unwrap();
        }
        let (id, [x, y, w, h]) = own.expect("No tile ever fits");
        let line = player.state()["line"].as_array().unwrap().len();
        player.touch(0, PointerPhase::Down, x + w / 2.0, y + h / 2.0).unwrap();
        player.touch(0, PointerPhase::Move, x + w / 2.0, y - 0.02).unwrap();
        let (_, [x, y, w, h]) = place(&player, "end").expect("There's nowhere to drop it");
        player.touch(0, PointerPhase::Move, x + w / 2.0, y + h / 2.0).unwrap();
        player.touch(0, PointerPhase::Up, x + w / 2.0, y + h / 2.0).unwrap();
        let state = player.state();
        let line = &state["line"].as_array().unwrap()[line..];
        assert_eq!(line.first().map(|tile| format!("t{}", tile["id"])), Some(id), "It isn't played, with {beside} beside");
    }
}
