//! Spider: its rules, and that every deal it offers can be won. The deals in its `content` were found by `find_deals` below, each
//! with a way that wins it, which the game's hints follow and `every_deal_can_be_won` plays to its end.

mod common;
use common::{open, press_spot, read};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};
use std::collections::HashSet;

/* ---- A solver, for finding deals. It knows every card, as no player does ---- */

#[derive(Clone, Default)]
struct Table {
    /// Each column's cards, last on top, as suit times 13 and rank, and how many of them are face down.
    columns: [Vec<u8>; 10],
    down: [u8; 10],
    /// How many rows of ten are still to be dealt.
    rows: u8,
    done: u8,
}

/// The cards of a deal in the order they're dealt, as the game's script makes them.
fn cards(number: u64, suits: usize) -> Vec<u8> {
    let mut order: Vec<usize> = (0..104).collect();
    Random::new(number).shuffle(&mut order);
    order.into_iter().map(|c| ((c / 13 % suits) * 13 + c % 13) as u8).collect()
}

const DEAL: [u8; 3] = [99, 0, 0];

impl Table {
    fn new(cards: &[u8]) -> Self {
        let mut table = Self { rows: 5, ..Self::default() };
        for (i, card) in cards[..54].iter().enumerate() {
            table.columns[i % 10].push(*card);
        }
        for i in 0..10 {
            table.down[i] = table.columns[i].len() as u8 - 1;
        }
        table
    }

    fn tidy(&mut self, i: usize) {
        let column = &mut self.columns[i];
        if column.len() - self.down[i] as usize >= 13 {
            let run = &column[column.len() - 13..];
            if run[12] % 13 == 0 && run.windows(2).all(|pair| pair[0] == pair[1] + 1 && pair[0] / 13 == pair[1] / 13) {
                column.truncate(column.len() - 13);
                self.done += 1;
            }
        }
        if !column.is_empty() && self.down[i] as usize == column.len() {
            self.down[i] -= 1;
        }
    }

    fn play(&mut self, step: [u8; 3], cards: &[u8]) {
        if step == DEAL {
            let from = 54 + (5 - self.rows as usize) * 10;
            self.rows -= 1;
            for i in 0..10 {
                self.columns[i].push(cards[from + i]);
                self.tidy(i);
            }
            return;
        }
        let [from, count, to] = step.map(usize::from);
        let at = self.columns[from].len() - count;
        let held = self.columns[from].split_off(at);
        self.columns[to].extend(held);
        self.tidy(from);
        self.tidy(to);
    }

    fn steps(&self) -> Vec<[u8; 3]> {
        let mut all = Vec::new();
        let empty = self.columns.iter().position(Vec::is_empty);
        for (i, column) in self.columns.iter().enumerate() {
            let up = column.len() - self.down[i] as usize;
            let mut count = 0;
            while count < up {
                let at = column.len() - count - 1;
                if count > 0 && !(column[at] == column[at + 1] + 1 && column[at] / 13 == column[at + 1] / 13) {
                    break;
                }
                count += 1;
                let card = column[at];
                let whole = count == up || column[at - 1] != card + 1 || column[at - 1] / 13 != card / 13;
                for (j, other) in self.columns.iter().enumerate() {
                    if let Some(on) = other.last() {
                        // (A run is only split to go on its own suit)
                        if i != j && on % 13 == card % 13 + 1 && (whole || on / 13 == card / 13) {
                            all.push([i as u8, count as u8, j as u8]);
                        }
                    } else if Some(j) == empty && count < column.len() && whole {
                        all.push([i as u8, count as u8, j as u8]);
                    }
                }
            }
        }
        all
    }

    fn worth(&self, by: &[f32; 6]) -> f32 {
        let mut sum = f32::from(self.done) * by[5];
        for (i, column) in self.columns.iter().enumerate() {
            let down = self.down[i] as usize;
            if column.is_empty() {
                sum += by[0];
                continue;
            }
            sum -= by[1] * down as f32 + if down > 0 { 4.0 } else { 0.0 };
            for pair in column[down..].windows(2) {
                sum += if pair[0] % 13 != pair[1] % 13 + 1 { -by[2] } else if pair[0] / 13 == pair[1] / 13 { by[3] } else { by[4] };
            }
        }
        sum
    }

    fn mark(&self) -> u64 {
        // (The order of the columns matters, since cards are still to be dealt on them)
        let mut hash = 0xCBF2_9CE4_8422_2325_u64;
        for column in &self.columns {
            for card in column.iter().chain(&[200]) {
                hash = (hash ^ u64::from(*card)).wrapping_mul(0x0100_0000_01B3);
            }
        }
        hash
    }
}

/// Looks for a way to win, keeping the `wide` best tables of every number of moves, and then of every row dealt.
fn solve(cards: &[u8], wide: usize, random: &mut Random) -> Option<Vec<[u8; 3]>> {
    let mut near = |by: f32| by * (0.7 + 0.6 * random.part() as f32);
    let by = [near(26.0), near(12.0), near(6.0), near(8.0), near(2.0), 150.0];
    // Every table's step, and the place of the one before it
    let mut ways: Vec<(u32, [u8; 3])> = vec![(0, DEAL)];
    let mut line = vec![(0_u32, Table::new(cards))];
    for row in 0..6 {
        let mut seen = HashSet::new();
        let mut kept: Vec<(f32, u32, Table)> = line.iter().map(|(at, table)| (table.worth(&by), *at, table.clone())).collect();
        for _ in 0..if row == 5 { 260 } else { 70 } {
            let mut next = Vec::new();
            for (at, table) in &line {
                for step in table.steps() {
                    let mut to = table.clone();
                    to.play(step, cards);
                    if !seen.insert(to.mark()) {
                        continue;
                    }
                    ways.push((*at, step));
                    let at = ways.len() as u32 - 1;
                    if to.done == 8 {
                        let (mut way, mut at) = (Vec::new(), at as usize);
                        while at > 0 {
                            way.push(ways[at].1);
                            at = ways[at].0 as usize;
                        }
                        way.reverse();
                        return Some(way);
                    }
                    next.push((to.worth(&by), at, to));
                }
            }
            if next.is_empty() {
                break;
            }
            next.sort_by(|a, b| b.0.total_cmp(&a.0));
            next.truncate(wide);
            if row < 5 {
                kept.extend(next.iter().cloned());
                kept.sort_by(|a, b| b.0.total_cmp(&a.0));
                kept.truncate(wide);
            }
            line = next.into_iter().map(|(_, at, table)| (at, table)).collect();
        }
        if row == 5 {
            break;
        }
        line = kept
            .into_iter()
            .map(|(_, at, mut table)| {
                table.play(DEAL, cards);
                ways.push((at, DEAL));
                (ways.len() as u32 - 1, table)
            })
            .collect();
    }
    None
}

/// `SUITS=4 DEALS=40 cargo test --release --test spider -- --ignored --nocapture find_deals` prints deals and their ways, for
/// the game's `content`.
#[test]
#[ignore = "It finds deals, and checks nothing"]
fn find_deals() {
    let ask = |name: &str, or: u64| std::env::var(name).ok().and_then(|v| v.parse().ok()).unwrap_or(or);
    let (suits, deals, first, wide) = (ask("SUITS", 1) as usize, ask("DEALS", 10), ask("FIRST", 1), ask("WIDE", 60) as usize);
    let (mut found, mut number) = (0, first);
    while found < deals {
        let cards = cards(number, suits);
        let mut random = Random::new(number);
        let way = (0..ask("TRIES", 4)).filter_map(|_| solve(&cards, wide, &mut random)).min_by_key(Vec::len);
        if let Some(way) = way {
            let digit = |n: u8| char::from_digit(u32::from(n), 36).unwrap();
            let words: String = way.iter().map(|step| if *step == DEAL { String::from("---") } else { step.iter().map(|n| digit(*n)).collect() }).collect();
            println!("[{number}, \"{words}\"],");
            found += 1;
        }
        number += 1;
    }
    eprintln!("{found} of {}", number - first);
}

/* ---- The game ---- */

const SUITS: [usize; 3] = [1, 2, 4];

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn carry(game: &mut Player, id: &str, over: &str) -> bool {
    game.act(&json!(["carry", id, over])).is_ok()
}
fn long(value: &Value) -> usize {
    value.as_array().unwrap().len()
}
/// Takes the step a hint shows, and says whether there was one.
fn follow(game: &mut Player, hint: &Value) -> bool {
    let at = |name: &str| hint[name].as_i64().unwrap();
    match at("from") {
        -2 => return false,
        -1 => press_spot(game, "s"),
        from => {
            let up = |i: i64| long(&game.state()["up"][i as usize]) as i64;
            let to = if up(at("to")) == 0 { format!("c{}", at("to")) } else { format!("c{}-{}", at("to"), up(at("to")) - 1) };
            assert!(carry(game, &format!("c{from}-{}", up(from) - at("count")), &to), "a hint that can't be done: {hint}");
        }
    }
    true
}

#[test]
fn every_deal_can_be_won() {
    let content = serde_json::from_str::<Value>(&read("spider", "game.json")).unwrap()["content"].clone();
    for suits in SUITS {
        let deals = content[format!("deals{suits}")].as_array().unwrap().clone();
        assert!(deals.len() >= 40);
        for deal in deals {
            let cards = cards(deal[0].as_u64().unwrap(), suits);
            let mut table = Table::new(&cards);
            let way: Vec<u8> = deal[1].as_str().unwrap().bytes().collect();
            for step in way.chunks(3) {
                let step = if step == b"---" { DEAL } else { [0, 1, 2].map(|i| (step[i] as char).to_digit(36).unwrap() as u8) };
                assert!(step == DEAL && table.rows > 0 || table.steps().contains(&step) || step[1] > 0, "{suits} suits, deal {}: {step:?}", deal[0]);
                if step != DEAL {
                    // (Checked by the rules alone, without the solver's own idea of what's worth trying)
                    let [from, count, to] = step.map(usize::from);
                    let held = &table.columns[from][table.columns[from].len() - count..];
                    assert!(held.len() <= table.columns[from].len() - table.down[from] as usize);
                    assert!(held.windows(2).all(|pair| pair[0] == pair[1] + 1 && pair[0] / 13 == pair[1] / 13));
                    assert!(table.columns[to].last().is_none_or(|on| on % 13 == held[0] % 13 + 1));
                }
                table.play(step, &cards);
            }
            assert_eq!(table.done, 8, "{suits} suits, deal {}", deal[0]);
        }
    }
}

/// The game deals the cards that were solved, and its hints lead all the way to the end.
#[test]
fn following_the_hints_wins() {
    std::thread::scope(|scope| {
        for level in 0..3 {
            scope.spawn(move || {
                for seed in [3, 20261224] {
                    let mut game = open("spider", level, seed).unwrap();
                    let mut steps = 0;
                    while !game.is_finished() {
                        press_spot(&mut game, "hint");
                        let hint = game.state()["hint"].clone();
                        assert!(follow(&mut game, &hint));
                        assert_eq!(game.state()["off"], 0, "off the way at step {steps}");
                        steps += 1;
                        if steps == 30 && seed == 3 {
                            // Closed and opened again
                            let saved = game.save();
                            game = open("spider", level, seed).unwrap();
                            assert!(game.restore(&saved).unwrap());
                        }
                        assert!(steps < 400);
                    }
                    assert!(game.has_won());
                    // Undo goes all the way back, as far as when it was opened
                    while game.undo().unwrap() {}
                    assert_eq!(game.state()["steps"], if seed == 3 { 30 } else { 0 });
                }
            });
        }
    });
}

/// How many runs come home when the way that wins isn't used: by what the hints suggest then, or by any move there is.
fn runs_home(level: usize, seed: u64, careful: bool) -> usize {
    let mut game = open("spider", level, seed).unwrap();
    let mut random = Random::new(seed);
    set(&mut game, json!({ "off": 1 }));
    for _ in 0..260 {
        if game.is_finished() {
            break;
        }
        if careful {
            press_spot(&mut game, "hint");
            let hint = game.state()["hint"].clone();
            if !follow(&mut game, &hint) {
                break;
            }
        } else {
            let cards: Vec<String> = game.spots().iter().filter(|spot| spot.id != "hint").map(|spot| spot.id.clone()).collect();
            let id = &cards[random.below(cards.len())];
            if id != "s" || random.below(4) == 0 {
                press_spot(&mut game, id);
            }
        }
    }
    long(&game.state()["home"])
}

#[test]
fn careful_play_beats_careless_play() {
    let all = |careful: bool| -> Vec<usize> {
        std::thread::scope(|scope| {
            let runs: Vec<_> = (1..=4).map(|part| scope.spawn(move || [part, part + 4, part + 8].map(|seed| runs_home(0, seed, careful)).to_vec())).collect();
            runs.into_iter().flat_map(|run| run.join().unwrap()).collect()
        })
    };
    let (good, bad) = (all(true), all(false));
    println!("careful {good:?}, careless {bad:?}");
    assert!(good.iter().sum::<usize>() > bad.iter().sum::<usize>() * 2, "{good:?} {bad:?}");
}

// Spades are 0 to 12, hearts 13 to 25, clubs 26 to 38, and diamonds 39 to 51.
#[test]
fn cards_go_on_any_suit_but_only_one_suit_moves_together() {
    let mut game = open("spider", 2, 5).unwrap();
    let row = json!([51, 51, 51, 51, 51, 51, 51, 51, 51, 51]);
    // A 6 of hearts and a 5 of hearts on a 7 of clubs, a 7 and an 8 of spades, an empty column, and two kings
    let table = |last: Value| json!({ "up": [[32, 18, 17], [6], [7], [], [12], [64], [51], [103], [51], last], "down": [[], [1], [], [], [], [], [], [], [], []], "rows": [row.clone()], "home": [], "off": 1 });
    set(&mut game, table(json!([51])));
    assert!(carry(&mut game, "c0-1", "c1-0"), "two of a suit go on a 7 of another");
    assert_eq!(game.state()["up"][1], json!([6, 18, 17]));
    assert!(!carry(&mut game, "c0-0", "c6-0"), "a 7 doesn't go on a king");
    // The run under a pressed card is taken when the card itself can't move
    assert!(carry(&mut game, "c1-0", "c3"));
    assert_eq!((game.state()["up"][3].clone(), game.state()["up"][1].clone()), (json!([18, 17]), json!([6])));
    // Tapped, a card goes to its own suit, and what it covered turns over
    press_spot(&mut game, "c1-0");
    assert_eq!((game.state()["up"][2].clone(), game.state()["up"][1].clone()), (json!([7, 6]), json!([1])));
    // Ten more, also with an empty column
    set(&mut game, table(json!([51])));
    press_spot(&mut game, "s");
    assert_eq!((game.state()["up"][3].clone(), long(&game.state()["rows"])), (json!([51]), 0));
    assert!(!game.spots().iter().any(|spot| spot.id == "s"));
}

#[test]
fn a_whole_run_goes_home_and_the_eighth_wins() {
    let mut game = open("spider", 1, 5).unwrap();
    let run: Vec<i64> = (1..13).rev().collect();
    let table = |home: usize, last: i64| json!({ "up": [run.clone(), [last], [], [], [], [], [], [], [], []], "down": [[20], [], [], [], [], [], [], [], [], []], "rows": [], "home": vec![12; home], "off": 1 });
    // An ace of another suit doesn't finish it
    set(&mut game, table(7, 13));
    press_spot(&mut game, "c1-0");
    assert_eq!((long(&game.state()["home"]), long(&game.state()["up"][0])), (7, 13));
    set(&mut game, table(6, 52));
    press_spot(&mut game, "c1-0");
    assert_eq!((long(&game.state()["home"]), game.state()["up"][0].clone()), (7, json!([20])));
    assert!(!game.is_finished());
    set(&mut game, table(7, 0));
    press_spot(&mut game, "c1-0");
    assert!(game.has_won());
}

#[test]
fn it_says_when_nothing_can_move() {
    let mut game = open("spider", 2, 5).unwrap();
    set(&mut game, json!({ "up": [[51], [12], [25], [38], [51], [12], [25], [38], [51], [12]], "down": [[], [], [], [], [], [], [], [], [], []], "rows": [], "off": 3 }));
    assert!(game.status().unwrap().status.starts_with("Nothing can move"));
    press_spot(&mut game, "hint");
    assert_eq!(game.status().unwrap().status, "Undo 3 steps for a sure way.");
}

/// `LEVEL=1 SEED=7 STEPS=60 cargo test --release --test spider -- --ignored --nocapture a_table_to_show` prints a table on its
/// way, for the pictures in guide.json.
#[test]
#[ignore = "It prints a table, and checks nothing"]
fn a_table_to_show() {
    let ask = |name: &str| std::env::var(name).unwrap_or_default().parse::<usize>().unwrap_or(1);
    let mut game = open("spider", ask("LEVEL"), ask("SEED") as u64).unwrap();
    for _ in 0..ask("STEPS") {
        press_spot(&mut game, "hint");
        let hint = game.state()["hint"].clone();
        follow(&mut game, &hint);
    }
    println!("STATE {}", game.state());
}
