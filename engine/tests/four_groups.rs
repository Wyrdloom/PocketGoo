//! Four Groups: every puzzle can be sorted in one way only, a bot sorts them, and what's kept.

mod common;
use common::{open, press_spot, read};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet};

const GAME: &str = "four-groups";
const DAY: i64 = 20_811;

type Group = (String, Vec<String>);

fn group(line: &str) -> Group {
    let (title, words) = line.split_once(": ").unwrap();
    (title.to_string(), words.split(' ').map(str::to_string).collect())
}

fn puzzles() -> Vec<Vec<Group>> {
    let data: Value = serde_json::from_str(&read(GAME, "game.json")).unwrap();
    data["content"]["puzzles"].as_array().unwrap().iter().map(|p| p.as_array().unwrap().iter().map(|line| group(line.as_str().unwrap())).collect()).collect()
}

#[test]
fn no_word_fits_two_groups_of_its_puzzle() {
    // Far more words than the puzzles use, for each thing words can share: its own, and those somebody could mistake for
    // them. A puzzle may never have one that isn't in the group itself.
    let kinds: HashMap<String, Vec<String>> = include_str!("common/four_groups.txt").lines().map(group).collect();
    let words = std::fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/../webapp/root_files/game-data/words.txt")).unwrap();
    let known: HashSet<String> = words.lines().map(str::to_uppercase).collect();
    let numbers = ["ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN"];
    let body = ["HAIR", "ARM", "HEEL", "HIP", "EAR", "LIP", "CHIN", "LEG", "SHIN", "TOE", "RIB", "EYE", "HAND", "FOOT", "KNEE", "BUTT", "HEAD", "NOSE", "BROW", "PALM"];
    let all = puzzles();
    assert!(all.len() >= 60);
    for (n, puzzle) in all.iter().enumerate() {
        assert_eq!(puzzle.iter().flat_map(|(_, words)| words).collect::<HashSet<_>>().len(), 16, "puzzle {n}");
        for (title, words) in puzzle {
            assert_eq!(words.len(), 4, "{title}");
            let fits = kinds.get(title).unwrap_or_else(|| panic!("nothing is known about {title}"));
            let says = title.split(' ').next_back().unwrap();
            let shares = |word: &str| match title.as_str() {
                "Hide a number" => numbers.iter().any(|number| word.contains(number)),
                "Hide a part of the body" => body.iter().any(|part| word.contains(part)),
                "Have a double O" => word.contains("OO"),
                "Same forward and backward" => word.chars().rev().eq(word.chars()),
                _ if title.starts_with("Go after ") => fits.iter().any(|w| w == word) || known.contains(&format!("{says}{word}")),
                _ if title.starts_with("Go before ") => fits.iter().any(|w| w == word) || known.contains(&format!("{word}{says}")),
                _ => fits.iter().any(|w| w == word),
            };
            for word in words {
                assert!(shares(word) && word.len() <= 10, "{word} in {title}");
            }
            for (other, others) in puzzle.iter().filter(|(other, _)| other != title) {
                for word in others {
                    assert!(!shares(word), "puzzle {n}: {word} is in {other}, and fits {title}");
                }
            }
        }
    }
}

fn game(seed: u64) -> Player {
    let mut player = open(GAME, 0, seed).unwrap();
    player.set_today(DAY);
    player
}

fn now(player: &Player) -> Value {
    let state = player.state();
    state[state["mode"].as_str().unwrap()].clone()
}

fn is_over(player: &Player) -> bool {
    player.spots().iter().any(|spot| spot.id == "again")
}

fn choose(player: &mut Player, words: &[String]) {
    if player.state()["chosen"].as_array().is_some_and(|all| !all.is_empty()) {
        press_spot(player, "clear");
    }
    for word in words {
        press_spot(player, word);
    }
    press_spot(player, "check");
    player.items(false).unwrap();
}

/// Sorts the open puzzle, knowing its groups.
fn sort(player: &mut Player) {
    for (_, words) in &puzzles()[now(player)["n"].as_u64().unwrap() as usize] {
        if !is_over(player) && player.spots().iter().any(|spot| spot.id == words[0]) {
            choose(player, words);
        }
    }
    assert!(is_over(player));
}

#[test]
fn every_puzzle_can_be_sorted_and_each_day_has_another() {
    let mut player = game(1);
    let total = puzzles().len();
    press_spot(&mut player, "today");
    let mut seen = HashSet::from([now(&player)["n"].as_u64().unwrap()]);
    sort(&mut player);
    for _ in 1..total {
        press_spot(&mut player, "again");
        assert!(seen.insert(now(&player)["n"].as_u64().unwrap()), "one came twice before all had come");
        sort(&mut player);
    }
    assert_eq!(player.state()["done"].as_object().unwrap().len(), total);
    // With all of them done there's still another to play
    press_spot(&mut player, "again");
    sort(&mut player);
    // The same day is the same puzzle for everybody
    let mut other = game(77);
    press_spot(&mut other, "today");
    assert_eq!(now(&other)["n"], player.state()["today"]["n"]);
}

#[test]
fn guessing_costs_stars_but_the_puzzle_always_gets_done() {
    let mut random = Random::new(4);
    let mut stars = 0;
    for seed in 0..4 {
        let mut player = game(seed);
        press_spot(&mut player, "today");
        let mut turns = 0;
        while !is_over(&player) {
            let mut words: Vec<String> = now(&player)["tiles"].as_array().unwrap().iter().map(|w| w.as_str().unwrap().to_string()).collect();
            let four: Vec<String> = (0..4).map(|_| words.remove(random.below(words.len()))).collect();
            choose(&mut player, &four);
            turns += 1;
            // (Pure chance takes about 1,800 tries for the first group, so a player who gives up asks)
            if turns > 12 {
                press_spot(&mut player, "hint");
                sort(&mut player);
            }
        }
        let status = player.status().unwrap();
        assert!(!status.finished && status.status.starts_with("All sorted, with 1 star"), "{}", status.status);
        assert_eq!(player.state()["diary"]["streak"], 1);
        stars += 1;
    }
    assert_eq!(stars, 4);
}

#[test]
fn one_away_is_told_and_the_same_four_cost_nothing_twice() {
    let mut player = game(2);
    press_spot(&mut player, "today");
    let groups = &puzzles()[now(&player)["n"].as_u64().unwrap() as usize];
    let mut four = groups[0].1.clone();
    four[3] = groups[1].1[0].clone();
    choose(&mut player, &four);
    assert_eq!(player.state()["says"], "So close! Only one is wrong");
    choose(&mut player, &[four[2].clone(), four[0].clone(), four[3].clone(), four[1].clone()]);
    assert_eq!((player.state()["says"].as_str(), now(&player)["misses"].as_u64()), (Some("You've tried those four"), Some(1)));
    four[2] = groups[2].1[0].clone();
    choose(&mut player, &four);
    assert_eq!(player.state()["says"], "Not those four. Try others");
    // A hint names two words, then what they share, and that again for nothing until the group is found
    press_spot(&mut player, "hint");
    assert_eq!(player.state()["says"], format!("{} and {} belong together", groups[0].1[0], groups[0].1[1]));
    for _ in 0..2 {
        press_spot(&mut player, "hint");
        assert_eq!(player.state()["says"], format!("Look for: {}", groups[0].0));
    }
    assert_eq!(now(&player)["hints"], json!([0]));
    choose(&mut player, &groups[0].1);
    press_spot(&mut player, "hint");
    assert_eq!(now(&player)["hints"], json!([0, 1]));
    assert_eq!(player.status().unwrap().share, "");
    choose(&mut player, &groups[1].1);
    assert_eq!(player.state()["chosen"], json!([]));
    choose(&mut player, &groups[2].1);
    // The last four only need checking
    assert_eq!(player.state()["chosen"].as_array().unwrap().iter().collect::<HashSet<_>>().len(), 4);
    press_spot(&mut player, "check");
    assert!(is_over(&player));
    let share = player.status().unwrap().share;
    assert_eq!(share.lines().next(), Some("Four Groups, December 24: 1 star"));
    assert_eq!(share.lines().count(), 7);
    assert!(groups.iter().flat_map(|(_, words)| words).all(|w| !share.contains(w.as_str())));
}

#[test]
fn both_puzzles_go_on_after_closing() {
    let mut player = game(3);
    press_spot(&mut player, "today");
    let first = puzzles()[now(&player)["n"].as_u64().unwrap() as usize][2].1.clone();
    choose(&mut player, &first);
    press_spot(&mut player, "leave");
    press_spot(&mut player, "more");
    let mut again = game(3);
    assert!(again.restore(&player.save()).unwrap());
    assert_eq!(now(&again), now(&player));
    press_spot(&mut again, "leave");
    press_spot(&mut again, "today");
    assert_eq!((now(&again)["found"].clone(), now(&again)["tiles"].as_array().unwrap().len()), (json!([2]), 12));
    sort(&mut again);
    // The next day has a new one
    again.set_today(DAY + 1);
    press_spot(&mut again, "home");
    press_spot(&mut again, "today");
    assert_eq!(now(&again)["found"], json!([]));
    sort(&mut again);
    assert_eq!(again.state()["diary"]["streak"], 2);
}
