//! Five Letters: a bot that only reads what the goos say, today's word and its streak, and what's kept.

mod common;
use common::{open, press_spot, read};
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};
use std::collections::HashSet;

const GAME: &str = "five-letters";

fn content(name: &str) -> Vec<String> {
    let data: Value = serde_json::from_str(&read(GAME, "game.json")).unwrap();
    data["content"][name].as_array().unwrap().iter().flat_map(|row| row.as_str().unwrap().split(' ').map(str::to_uppercase).collect::<Vec<_>>()).collect()
}

/// How close a try is, worked out here in another way than the game does: a letter elsewhere is pointed out as often as
/// the word has it beyond the ones already in place.
fn marks(guess: &str, word: &str) -> String {
    let (g, w): (Vec<char>, Vec<char>) = (guess.chars().collect(), word.chars().collect());
    (0..5)
        .map(|i| {
            if g[i] == w[i] {
                return '★';
            }
            let there = (0..5).filter(|&k| w[k] == g[i] && g[k] != w[k]).count();
            let before = (0..i).filter(|&k| g[k] == g[i] && g[k] != w[k]).count();
            if before < there { '◆' } else { '·' }
        })
        .collect()
}

fn game(seed: u64, day: i64) -> Player {
    let mut player = open(GAME, 0, seed).unwrap();
    player.set_today(day);
    player
}

fn wait(player: &mut Player) {
    while player.frame(0.05).unwrap() {}
    player.items(false).unwrap();
}

/// Types a word and enters it, and says whether the game took it.
fn guess(player: &mut Player, word: &str) -> bool {
    let mode = player.state()["mode"].as_str().unwrap().to_string();
    let tries = |player: &Player| player.state()[&mode]["tries"].as_array().unwrap().len();
    let before = tries(player);
    for letter in word.to_lowercase().chars() {
        player.key(&letter.to_string()).unwrap();
    }
    player.key("Enter").unwrap();
    wait(player);
    let taken = tries(player) > before;
    if !taken {
        for _ in 0..word.len() {
            player.key("Backspace").unwrap();
        }
    }
    taken
}

fn is_over(player: &Player) -> bool {
    player.spots().iter().any(|spot| spot.id == "again")
}

/// Plays the word that's open. A careful player only tries words that fit all the goos said, and a careless one any word.
fn play(player: &mut Player, pool: &[String], random: &mut Random, careful: bool) -> bool {
    let mode = player.state()["mode"].as_str().unwrap().to_string();
    let word = player.state()[&mode]["word"].as_str().unwrap().to_string();
    let mut fits: Vec<&String> = pool.iter().collect();
    while !is_over(player) {
        let next = (*random.pick(&fits).unwrap()).clone();
        assert!(guess(player, &next), "{next} was refused");
        let said = marks(&next, &word);
        fits.retain(|w| **w != next && (!careful || marks(&next, w) == said));
    }
    player.state()[&mode]["tries"].as_array().unwrap().last().unwrap() == word.as_str()
}

#[test]
fn every_hidden_word_can_be_typed_and_comes_once() {
    let words = std::fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/../webapp/root_files/game-data/words.txt")).unwrap();
    let known: HashSet<String> = words.lines().map(str::to_uppercase).collect();
    let (pool, never) = (content("pool"), content("never"));
    assert!(pool.len() > 700);
    assert_eq!(pool.iter().collect::<HashSet<_>>().len(), pool.len());
    for word in &pool {
        assert!(word.len() == 5 && known.contains(word) && !never.contains(word), "{word}");
    }
    assert!(known.iter().filter(|w| w.len() == 5).count() > 5000, "guesses need a wide list");
}

#[test]
fn careful_play_finds_words_and_careless_play_seldom_does() {
    let pool = content("pool");
    let mut random = Random::new(3);
    let mut found = [0, 0];
    for (i, careful) in [true, false].into_iter().enumerate() {
        let mut player = game(5, 20_811);
        press_spot(&mut player, "more");
        for _ in 0..30 {
            found[i] += usize::from(play(&mut player, &pool, &mut random, careful));
            press_spot(&mut player, "again");
        }
        let state = player.state();
        assert_eq!((state["played"].as_u64(), state["found"].as_u64()), (Some(30), Some(found[i] as u64)));
    }
    assert!(found[0] >= 26 && found[1] <= 6, "{found:?}");
}

#[test]
fn todays_word_is_the_same_for_everybody_and_new_each_day() {
    let today = |seed: u64, day: i64| {
        let mut player = game(seed, day);
        press_spot(&mut player, "today");
        player.state()["today"]["word"].as_str().unwrap().to_string()
    };
    let days: Vec<String> = (20_811..20_851).map(|day| today(1, day)).collect();
    assert_eq!(days.iter().collect::<HashSet<_>>().len(), days.len());
    assert_eq!(days[3], today(99, 20_814));
    // Practice never gives away a word of the days around it
    let mut player = game(4, 20_831);
    for _ in 0..60 {
        player.act(&json!(["set", { "more": { "word": "", "tries": [] }, "screen": "home" }])).unwrap();
        press_spot(&mut player, "more");
        let word = player.state()["more"]["word"].as_str().unwrap().to_string();
        assert!(!days.contains(&word), "{word}");
    }
}

#[test]
fn a_missed_word_ends_nothing_and_sharing_never_tells_it() {
    let pool = content("pool");
    let mut player = game(8, 20_811);
    press_spot(&mut player, "today");
    let word = player.state()["today"]["word"].as_str().unwrap().to_string();
    let wrong: Vec<&String> = pool.iter().filter(|w| **w != word).take(6).collect();
    assert_eq!(player.status().unwrap().share, "", "nothing to tell before it's over");
    for w in &wrong {
        assert!(guess(&mut player, w));
    }
    assert!(is_over(&player));
    assert_eq!(player.state()["diary"]["streak"], 1, "the day counts");
    let share = player.status().unwrap().share;
    let lines: Vec<&str> = share.lines().collect();
    assert_eq!(lines[0], "Five Letters, December 24: X of 6");
    for (line, w) in lines[1..].iter().zip(&wrong) {
        assert_eq!(*line, marks(w, &word));
    }
    assert!(!share.to_uppercase().contains(&word));
    // It can't be played again for a better day, only looked at
    press_spot(&mut player, "home");
    press_spot(&mut player, "today");
    assert!(is_over(&player));
    // Two days later the streak goes on
    player.set_today(20_813);
    press_spot(&mut player, "home");
    press_spot(&mut player, "today");
    assert!(play(&mut player, &pool, &mut Random::new(2), true) || is_over(&player));
    assert_eq!(player.state()["diary"]["streak"], 2);
}

#[test]
fn letters_a_word_has_once_are_pointed_out_once() {
    for (word, tries) in [("ABBEY", ["KEBAB", "BABES", "ABBOT"]), ("SPEED", ["ERASE", "GEESE", "EERIE"]), ("LEVEL", ["HELLO", "ALLEY", "EXCEL"])] {
        let mut player = game(1, 20_811);
        press_spot(&mut player, "more");
        player.act(&json!(["set", { "more": { "word": word, "tries": [] } }])).unwrap();
        for w in tries {
            assert!(guess(&mut player, w), "{w}");
        }
        assert!(guess(&mut player, word));
        let share = player.status().unwrap().share;
        let said: Vec<String> = share.lines().skip(1).map(str::to_string).collect();
        let should: Vec<String> = tries.iter().chain([&word]).map(|w| marks(w, word)).collect();
        assert_eq!(said, should, "{word}");
    }
}

#[test]
fn only_real_and_kind_words_are_taken_and_a_refused_one_costs_nothing() {
    let mut player = game(2, 20_811);
    press_spot(&mut player, "more");
    for word in ["ZZZZZ", "ABC", "PIMPS", "STDIO"] {
        assert!(!guess(&mut player, word), "{word}");
    }
    assert!(guess(&mut player, "RAISE") && !guess(&mut player, "RAISE"));
    assert_eq!(player.state()["more"]["tries"].as_array().unwrap().len(), 1);
}

#[test]
fn both_words_go_on_after_closing() {
    let mut player = game(6, 20_811);
    for (mode, word) in [("today", "STONE"), ("more", "RAISE")] {
        press_spot(&mut player, mode);
        guess(&mut player, word);
        press_spot(&mut player, "leave");
    }
    let mut again = game(6, 20_811);
    assert!(again.restore(&player.save()).unwrap());
    press_spot(&mut again, "today");
    assert_eq!(again.state()["today"]["tries"], json!(["STONE"]));
    press_spot(&mut again, "leave");
    press_spot(&mut again, "more");
    assert_eq!(again.state()["more"], player.state()["more"]);
    // One left in the middle of its goos turning over goes on turning
    for letter in "cloud".chars() {
        again.key(&letter.to_string()).unwrap();
    }
    again.key("Enter").unwrap();
    let mut third = game(6, 20_811);
    third.restore(&again.save()).unwrap();
    wait(&mut third);
    assert_eq!(third.state()["shown"], 9.0);
}

#[test]
fn the_next_word_can_be_typed_while_goos_turn_over() {
    let mut player = game(6, 20_811);
    press_spot(&mut player, "today");
    for word in ["crane", "sloth"] {
        for letter in word.chars() {
            player.key(&letter.to_string()).unwrap();
        }
        player.key("Enter").unwrap();
        player.frame(0.05).unwrap();
    }
    wait(&mut player);
    assert_eq!(player.state()["today"]["tries"], json!(["CRANE", "SLOTH"]));
    // Leaving in the middle of the last turn still counts it
    let word = player.state()["today"]["word"].as_str().unwrap().to_lowercase();
    for letter in word.chars() {
        player.key(&letter.to_string()).unwrap();
    }
    player.key("Enter").unwrap();
    press_spot(&mut player, "leave");
    assert_eq!((player.state()["found"].as_i64(), player.state()["diary"]["streak"].as_i64()), (Some(1), Some(1)));
}

/// Practice has two hints a word, each a letter in its place. Today's word has none, and a word with hints stays out of the tally.
#[test]
fn hints_are_for_practice_only() {
    let mut game = open("five-letters", 0, 3).unwrap();
    press_spot(&mut game, "today");
    assert!(game.spots().iter().all(|s| s.id != "hint"));
    game.key("?").unwrap();
    assert!(game.state()["today"].get("shows").is_none());
    press_spot(&mut game, "leave");
    press_spot(&mut game, "more");
    let word = game.state()["more"]["word"].as_str().unwrap().to_string();
    for n in 1..=2 {
        press_spot(&mut game, "hint");
        game.items(false).unwrap();
        let state = game.state();
        let shows = state["more"]["shows"].as_array().unwrap();
        assert_eq!(shows.len(), n);
        let at = shows[n - 1].as_u64().unwrap() as usize;
        assert_eq!(game.status().unwrap().status, format!("Letter {} is {}", at + 1, &word[at..at + 1]));
    }
    assert!(game.spots().iter().all(|s| s.id != "hint"), "two are all there are");
    for letter in word.to_lowercase().chars() { game.key(&letter.to_string()).unwrap(); }
    game.key("Enter").unwrap();
    for _ in 0..60 { game.frame(0.05).unwrap(); }
    let state = game.state();
    assert_eq!((&state["played"], &state["found"], &state["counts"][0]), (&serde_json::json!(0), &serde_json::json!(0), &serde_json::json!(0)));
    press_spot(&mut game, "again");
    assert_eq!(game.state()["more"]["shows"], serde_json::json!([]));
}
