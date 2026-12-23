//! Every game in the site's game-data, checked the same way: it opens at every level, draws, takes any input without its
//! script stopping, can be undone, and carries on from where it was saved.

mod common;
use common::{games, open, spot_at};
use fabric_engine_web::{Player, PointerPhase, Random};

/// Presses, drags, and keys at random places, as someone who doesn't know the rules would.
fn play_wildly(player: &mut Player, random: &mut Random, steps: usize) -> Result<(), String> {
    let keys = ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", "Enter", " ", "f", "1", "5", "a", "e", "s", "Backspace", "z"];
    for _ in 0..steps {
        let place = |random: &mut Random| {
            // Mostly on something that can be pressed.
            if !player.spots().is_empty() && random.below(3) > 0 { spot_at(player, random.below(player.spots().len())) } else { (random.part() as f32, random.part() as f32 * player.height()) }
        };
        let (from, to) = (place(random), place(random));
        match random.below(8) {
            0..=3 => {
                player.pointer(PointerPhase::Down, from.0, from.1)?;
                player.pointer(PointerPhase::Up, from.0, from.1)?;
            }
            4 | 5 => {
                player.pointer(PointerPhase::Down, from.0, from.1)?;
                for part in 1..=4 {
                    let t = part as f32 / 4.0;
                    player.pointer(PointerPhase::Move, from.0 + (to.0 - from.0) * t, from.1 + (to.1 - from.1) * t)?;
                    player.items(false)?;
                }
                player.pointer(PointerPhase::Up, to.0, to.1)?;
            }
            6 => {
                let key = keys[random.below(keys.len())];
                player.key(key)?;
                player.describe()?;
                player.key_up(key);
            }
            _ => {
                player.pointer(PointerPhase::Long, from.0, from.1)?;
            }
        }
        for _ in 0..3 {
            player.frame(0.03)?;
        }
        player.items(true)?;
        player.status()?;
    }
    Ok(())
}

fn each_game(check: impl Fn(&str, usize) -> Result<(), String> + Sync) {
    let failed = std::sync::Mutex::new(Vec::new());
    std::thread::scope(|scope| {
        for (id, levels) in games() {
            let (check, failed) = (&check, &failed);
            scope.spawn(move || {
                for level in 0..levels {
                    if let Err(error) = check(&id, level) {
                        failed.lock().unwrap().push(format!("{id}, level {level}: {error}"));
                    }
                }
            });
        }
    });
    let failed = failed.into_inner().unwrap();
    assert!(failed.is_empty(), "\n{}", failed.join("\n"));
}

#[test]
fn every_game_opens_and_draws_at_every_level() {
    each_game(|id, level| {
        for seed in [20261222, 20261223, 20270101, 7, 123_456_789] {
            let mut player = open(id, level, seed)?;
            if player.items(false)?.is_empty() && player.scene().is_none() {
                return Err(String::from("It draws nothing"));
            }
            if player.is_finished() {
                return Err(String::from("It's over before it starts"));
            }
        }
        Ok(())
    });
}

#[test]
fn the_same_seed_gives_the_same_game() {
    each_game(|id, level| {
        let (a, b) = (open(id, level, 42)?, open(id, level, 42)?);
        if a.state() == b.state() { Ok(()) } else { Err(String::from("It opened differently the second time")) }
    });
}

#[test]
fn no_input_stops_a_games_script() {
    each_game(|id, level| {
        for seed in 1..4 {
            play_wildly(&mut open(id, level, seed)?, &mut Random::new(seed), 250)?;
        }
        Ok(())
    });
}

#[test]
fn undoing_every_step_goes_back_to_the_start() {
    each_game(|id, level| {
        let mut player = open(id, level, 9)?;
        if !player.data().undo {
            return Ok(());
        }
        let start = player.state();
        play_wildly(&mut player, &mut Random::new(9), 60)?;
        player.reset()?;
        if player.state() == start && !player.can_undo() { Ok(()) } else { Err(String::from("Reset didn't go back to the start")) }
    });
}

#[test]
fn a_saved_game_carries_on_as_it_was() {
    each_game(|id, level| {
        let mut player = open(id, level, 5)?;
        play_wildly(&mut player, &mut Random::new(5), 40)?;
        let saved = player.save();
        let mut again = open(id, level, 5)?;
        if !again.restore(&saved)? {
            return Err(String::from("It wouldn't open what it saved"));
        }
        if again.state() != player.state() {
            return Err(String::from("It came back changed"));
        }
        play_wildly(&mut again, &mut Random::new(6), 40)?;
        if open(id, level, 6)?.restore(&saved)? { Err(String::from("It took another puzzle's save")) } else { Ok(()) }
    });
}

/// `cargo test --release -- --ignored --nocapture how_long` prints each game's slowest opening and drawing.
#[test]
#[ignore = "It only prints times"]
fn how_long_games_take() {
    for (id, levels) in games() {
        let (mut open_time, mut draw_time) = (std::time::Duration::ZERO, std::time::Duration::ZERO);
        for level in 0..levels {
            for seed in 1..6 {
                let began = std::time::Instant::now();
                let mut player = open(&id, level, seed).unwrap();
                open_time = open_time.max(began.elapsed());
                play_wildly(&mut player, &mut Random::new(seed), 30).unwrap();
                let began = std::time::Instant::now();
                player.items(true).unwrap();
                draw_time = draw_time.max(began.elapsed());
            }
        }
        println!("{id}: opens in {open_time:.1?}, draws in {draw_time:.1?}");
    }
}
