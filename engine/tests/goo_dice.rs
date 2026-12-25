//! Goo Dice: fair dice, points as the rules say, a computer with three strengths that can't see what comes, and games that go on.

mod common;
use common::{open, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};

const GAME: &str = "goo-dice";
const ALONE: usize = 0;
const HARD: usize = 3;
const TWO: usize = 4;

fn values(state: &Value) -> Vec<i64> {
    state["dice"].as_array().unwrap().iter().map(|die| die["v"].as_i64().unwrap()).collect()
}

fn sheet(state: &Value, side: usize) -> Vec<i64> {
    state["sheets"][side].as_array().unwrap().iter().map(|p| p.as_i64().unwrap()).collect()
}

fn total(sheet: &[i64]) -> i64 {
    let numbers: i64 = sheet[..6].iter().map(|p| *p.max(&0)).sum();
    sheet.iter().map(|p| *p.max(&0)).sum::<i64>() + if numbers >= 63 { 35 } else { 0 }
}

/// The rules once more, apart from the game's own.
fn worth(dice: &[i64], line: usize) -> i64 {
    let mut dice = dice.to_vec();
    dice.sort_unstable();
    let sum = dice.iter().sum();
    let count = |v: i64| dice.iter().filter(|d| **d == v).count();
    let most = (1..=6).map(count).max().unwrap();
    let row = |long: i64| (1..=7 - long).any(|from| (from..from + long).all(|v| count(v) > 0));
    let pay = |yes: bool, points: i64| if yes { points } else { 0 };
    match line {
        0..=5 => count(line as i64 + 1) as i64 * (line as i64 + 1),
        6 => pay(most >= 3, sum),
        7 => pay(most >= 4, sum),
        8 => pay(most == 5 || (1..=6).any(|v| count(v) == 3) && (1..=6).any(|v| count(v) == 2), 25),
        9 => pay(row(4), 30),
        10 => pay(row(5), 40),
        11 => pay(most == 5, 50),
        _ => sum,
    }
}

/// Goes on until the dice lie still, and it's somebody's turn who isn't the computer. Every number thrown goes in `seen`.
fn settle(player: &mut Player, computer: bool, seen: &mut Vec<i64>) {
    let mut before = player.state();
    for _ in 0..4000 {
        let state = player.state();
        if state["rolls"] != before["rolls"] && state["toss"].as_f64() > Some(0.0) {
            seen.extend(state["dice"].as_array().unwrap().iter().filter(|die| die["thrown"] == true).map(|die| die["v"].as_i64().unwrap()));
        }
        if state["over"] == true || state["toss"].as_f64() == Some(0.0) && !(computer && state["turn"] == 2) {
            return;
        }
        before = state;
        player.frame(0.1).unwrap();
    }
    panic!("it never came to rest");
}

fn roll(player: &mut Player, computer: bool, seen: &mut Vec<i64>) {
    press_spot(player, "roll");
    let state = player.state();
    seen.extend(state["dice"].as_array().unwrap().iter().filter(|die| die["thrown"] == true).map(|die| die["v"].as_i64().unwrap()));
    settle(player, computer, seen);
}

/// A whole game. `careful` keeps what it has the most of and takes what pays best. Otherwise it takes the first open line.
fn play(level: usize, seed: u64, careful: bool, seen: &mut Vec<i64>) -> Player {
    let mut player = open(GAME, level, seed).unwrap();
    let computer = (1..=HARD).contains(&level);
    while player.state()["over"] != true {
        let side = player.state()["turn"].as_i64().unwrap() as usize - 1;
        roll(&mut player, computer, seen);
        for _ in 0..if careful { 2 } else { 0 } {
            let dice = values(&player.state());
            let most = (1..=6).max_by_key(|v| (dice.iter().filter(|d| *d == v).count(), *v)).unwrap();
            for (i, v) in dice.iter().enumerate() {
                if (*v == most) != (player.state()["dice"][i]["kept"] == true) {
                    press_spot(&mut player, &format!("die{}", i + 1));
                }
            }
            if dice.iter().all(|v| *v == most) {
                break;
            }
            roll(&mut player, computer, seen);
        }
        let (dice, before) = (values(&player.state()), sheet(&player.state(), side));
        let open: Vec<usize> = (0..13).filter(|line| before[*line] < 0).collect();
        let line = if careful { *open.iter().max_by_key(|line| (worth(&dice, **line), 13 - **line)).unwrap() } else { open[0] };
        press_spot(&mut player, &format!("line{line}"));
        assert_eq!(sheet(&player.state(), side)[line], worth(&dice, line), "{dice:?} on line {line}");
        settle(&mut player, computer, seen);
    }
    player
}

#[test]
fn careful_play_alone_scores_far_more_and_every_game_ends_well() {
    let mut seen = Vec::new();
    let mut sums = [0, 0];
    for seed in 0..12 {
        for (i, careful) in [false, true].into_iter().enumerate() {
            let mut player = play(ALONE, seed, careful, &mut seen);
            let status = player.status().unwrap();
            let points = total(&sheet(&player.state(), 0));
            assert!(status.finished && status.won, "{}", status.status);
            assert_eq!(status.score, Some(points));
            sums[i] += points;
        }
    }
    println!("careless {} careful {}", sums[0] / 12, sums[1] / 12);
    assert!(sums[1] > sums[0] * 2, "{sums:?}");
}

#[test]
fn the_computers_levels_differ_and_the_dice_are_fair() {
    let games = 12;
    let mut seen = Vec::new();
    let mut average = [0.0; 3];
    for (i, level) in (1..=HARD).enumerate() {
        for seed in 0..games {
            let player = play(level, seed, false, &mut seen);
            let theirs = sheet(&player.state(), 1);
            assert!(theirs.iter().all(|p| *p >= 0), "it filled its whole sheet");
            average[i] += total(&theirs) as f64 / games as f64;
        }
    }
    println!("easy, medium, hard: {average:?}");
    assert!(average[0] + 15.0 < average[1] && average[1] + 15.0 < average[2], "{average:?}");
    // Each number comes a sixth of the time: chi squared with 5 degrees of freedom is over 20.5 once in 1,000 fair tries
    let each = seen.len() as f64 / 6.0;
    let off: f64 = (1..=6).map(|v| (seen.iter().filter(|s| **s == v).count() as f64 - each).powi(2) / each).sum();
    println!("{} dice, chi squared {off:.1}", seen.len());
    assert!(seen.len() > 4000 && off < 20.5, "{off}");
}

#[test]
fn the_computer_chooses_without_knowing_the_next_roll() {
    // The same dice with another future ahead: whatever it does, it does in both
    for level in 1..=HARD {
        for dice in [[1, 2, 3, 4, 6], [5, 5, 2, 1, 6], [3, 3, 3, 6, 6], [2, 4, 4, 5, 1]] {
            let choices: Vec<Value> = (1..7)
                .map(|future: u64| {
                    let mut player = open(GAME, level, 9).unwrap();
                    let mut saved: Value = serde_json::from_str(&player.save()).unwrap();
                    let state = &mut saved["state"];
                    (state["turn"], state["rolls"], state["wait"]) = (json!(2), json!(1), json!(0.1));
                    for (i, v) in dice.iter().enumerate() {
                        state["dice"][i]["v"] = json!(v);
                    }
                    saved["random"] = json!((future * 7_919_113).to_string());
                    assert!(player.restore(&saved.to_string()).unwrap());
                    for _ in 0..60 {
                        player.frame(0.05).unwrap();
                        let state = player.state();
                        if state["toss"].as_f64() > Some(0.0) || state["turn"] == 1 {
                            let kept: Vec<Value> = state["dice"].as_array().unwrap().iter().map(|die| die["kept"].clone()).collect();
                            return json!([kept, state["sheets"], state["turn"]]);
                        }
                    }
                    panic!("it never chose");
                })
                .collect();
            assert!(choices.iter().all(|choice| *choice == choices[0]), "level {level} with {dice:?}: {choices:?}");
        }
    }
}

#[test]
fn hard_keeps_what_a_good_player_would() {
    let keep = |dice: [i64; 5], full: &[usize]| {
        let mut player = open(GAME, HARD, 1).unwrap();
        let mut saved: Value = serde_json::from_str(&player.save()).unwrap();
        let state = &mut saved["state"];
        (state["turn"], state["rolls"], state["wait"]) = (json!(2), json!(2), json!(0.1));
        for (i, v) in dice.iter().enumerate() {
            state["dice"][i]["v"] = json!(v);
        }
        for line in full {
            state["sheets"][1][line] = json!(0);
        }
        player.restore(&saved.to_string()).unwrap();
        for _ in 0..60 {
            player.frame(0.05).unwrap();
            let state = player.state();
            if state["toss"].as_f64() > Some(0.0) {
                return state["dice"].as_array().unwrap().iter().zip(dice).filter(|(die, _)| die["kept"] == true).map(|(_, v)| v).collect::<Vec<_>>();
            }
        }
        vec![]
    };
    assert_eq!(keep([6, 6, 6, 6, 1], &[]), [6, 6, 6, 6]);
    assert_eq!(keep([2, 3, 4, 5, 5], &[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12]), [2, 3, 4, 5]);
    assert_eq!(keep([4, 4, 2, 2, 6], &[0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12]), [4, 4, 2, 2]);
}

#[test]
fn only_dice_let_go_are_rolled_and_there_are_three_rolls() {
    let mut player = open(GAME, ALONE, 5).unwrap();
    assert!(player.spots().iter().all(|spot| spot.id == "roll"), "nothing to keep or score before the first roll");
    roll(&mut player, false, &mut vec![]);
    let first = values(&player.state());
    press_spot(&mut player, "die2");
    player.key("4").unwrap();
    for _ in 0..2 {
        roll(&mut player, false, &mut vec![]);
        let now = values(&player.state());
        assert_eq!((now[1], now[3]), (first[1], first[3]));
    }
    assert!(player.spots().iter().all(|spot| spot.id.starts_with("line")), "three rolls, and then a line");
    assert_eq!(player.spots().len(), 13);
    // All kept leaves nothing to roll
    press_spot(&mut player, "line12");
    roll(&mut player, false, &mut vec![]);
    for die in 1..=5 {
        press_spot(&mut player, &format!("die{die}"));
    }
    assert!(player.spots().iter().all(|spot| spot.id != "roll"));
}

#[test]
fn two_players_take_turns_and_a_game_goes_on_after_closing() {
    let mut player = open(GAME, TWO, 8).unwrap();
    roll(&mut player, false, &mut vec![]);
    press_spot(&mut player, "line12");
    assert_eq!(player.state()["turn"], 2);
    // Closed while the dice still tumble
    press_spot(&mut player, "roll");
    player.frame(0.1).unwrap();
    let mut again = open(GAME, TWO, 8).unwrap();
    assert!(again.restore(&player.save()).unwrap());
    let dice = values(&again.state());
    settle(&mut again, false, &mut vec![]);
    assert_eq!(values(&again.state()), dice);
    press_spot(&mut again, "line12");
    assert_eq!((again.state()["turn"].as_i64(), sheet(&again.state(), 1)[12]), (Some(1), dice.iter().sum()));
    let mut done = play(TWO, 3, true, &mut vec![]);
    let status = done.status().unwrap();
    assert!(status.finished && status.won && (status.result.contains("wins") || status.result.contains("draw")), "{}", status.result);
}

#[test]
fn a_demo_plays_game_after_game_by_itself() {
    // (From the level for one: a demo plays two computers at their hardest)
    let mut player = open(GAME, ALONE, 4).unwrap();
    player.set_demo(true);
    let (mut frames, mut games, mut was_over) = (0, 0, false);
    let (mut kept, mut rolls, mut shown, mut shortest) = ([false; 2], [false; 3], 0.0_f64, f64::MAX);
    while games < 1 || player.state()["over"] == true {
        player.frame(0.05).unwrap();
        frames += 1;
        // (What it shows is drawn without a fault)
        player.items(false).unwrap();
        assert!(frames < 60_000, "the demo is stuck: {}", player.state());
        let state = player.state();
        let turn = state["turn"].as_u64().unwrap() as usize - 1;
        kept[turn] |= state["dice"].as_array().unwrap().iter().any(|d| d["kept"] == true);
        if let Some(n) = state["rolls"].as_u64().filter(|n| *n > 0 && state["toss"].as_f64() > Some(0.0)) {
            rolls[n as usize - 1] = true;
        }
        if state["plan"]["line"].is_i64() && state["plan"]["shown"] == true {
            shown += 0.05;
        } else if shown > 0.0 {
            shortest = shortest.min(shown);
            shown = 0.0;
        }
        let over = state["over"] == true;
        if over && !was_over {
            games += 1;
            println!("{} to {}", total(&sheet(&state, 0)), total(&sheet(&state, 1)));
            assert!(sheet(&state, 0).iter().chain(sheet(&state, 1).iter()).all(|p| *p >= 0), "a line was left");
        }
        was_over = over;
        // (Nothing pressed reaches it, and it never ends for the page)
        assert!(!player.pointer(fabric_engine_web::PointerPhase::Down, 0.7, 0.83).unwrap() && !player.key("r").unwrap());
        assert!(!player.is_finished() && player.spots().is_empty());
    }
    assert_eq!(kept, [true; 2], "a side never kept a die");
    assert_eq!(rolls, [true; 3], "a roll was never used");
    assert!(shortest > 0.9, "it took a line after only {shortest}s");
    assert_eq!(sheet(&player.state(), 0), vec![-1; 13], "no new game began");
}
