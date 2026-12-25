//! Demos of the action games: each plays by itself, from one level or match to the next, and never stops.

mod common;

use common::{calls_nobody_you, open};
use serde_json::Value;

/// Watches a game play itself until it has `won` as many levels as asked, and gives how many seconds each took.
/// `level` is the part of the state that counts them, and `won` says whether one has just been.
fn watch(id: &str, level: &str, levels: usize, won: fn(&Value) -> bool) -> Vec<f32> {
    let mut game = open(id, 0, 5).unwrap();
    game.set_demo(true);
    let (mut done, mut seen, mut time, mut lost) = (Vec::new(), Vec::new(), 0.0, 0);
    while done.len() < levels {
        // (The state is only looked at now and then, since that takes longer than playing)
        for _ in 0..20 { assert!(game.frame(0.05).unwrap(), "{id} came to rest"); }
        time += 1.0;
        calls_nobody_you(&mut game);
        let state = game.state();
        assert!(time < 200.0, "{id} stopped going on after {done:?}: {state}");
        if won(&state) && !seen.contains(&state[level]) { seen.push(state[level].clone()); done.push(time); time = 0.0; }
        lost += i32::from(state["phase"] == "lost");
    }
    println!("{id}: {done:?} seconds, lost for {lost}");
    done
}

fn by_phase(state: &Value) -> bool { state["phase"] == "won" }
fn by_card(state: &Value) -> bool { state["trek"]["screen"] == "end" }

#[test]
fn a_demo_plays_goo_sky_guard() { watch("goo-sky-guard", "wave", 2, by_phase); }

#[test]
fn a_demo_plays_goo_survivor() { watch("goo-survivor", "night", 2, by_phase); }

#[test]
fn a_demo_plays_goo_vacuum() { watch("goo-vacuum", "stage", 2, by_phase); }

#[test]
fn a_demo_plays_goo_bridge() { watch("goo-bridge", "race", 2, by_phase); }

#[test]
fn a_demo_plays_goo_multiplier() { watch("goo-multiplier", "stage", 2, by_phase); }

#[test]
fn a_demo_plays_hold_the_bridge() { watch("hold-the-bridge", "trek", 2, by_phase); }

#[test]
fn a_demo_plays_brick_splat() { watch("brick-splat", "trek", 2, by_card); }

#[test]
fn a_demo_plays_goo_hopper() { watch("goo-hopper", "land", 3, |s| s["land"] != 0); }

#[test]
fn a_demo_plays_goo_tower() { watch("goo-tower", "stage", 2, by_phase); }

#[test]
fn a_demo_plays_goo_evolution() { watch("goo-evolution", "road", 2, by_phase); }

#[test]
fn a_demo_plays_slime_snake() { watch("slime-snake", "field", 3, |s| s["field"] != 1); }

#[test]
fn a_demo_plays_goo_riders() { watch("goo-riders", "goal", 2, |s| s["far"].as_f64() > Some(240.0)); }

#[test]
fn a_demo_plays_goo_beat() { watch("goo-beat", "trek", 2, by_card); }

#[test]
fn a_demo_plays_goo_rescue() { watch("goo-rescue", "level", 2, by_phase); }

#[test]
fn a_demo_plays_goo_escape() { watch("goo-escape", "level", 2, by_phase); }

#[test]
fn a_demo_plays_pull_the_goo() { watch("pull-the-goo", "room", 2, by_phase); }

#[test]
fn a_demo_plays_goo_excavator() { watch("goo-excavator", "site", 2, by_phase); }

#[test]
fn a_demo_plays_one_button_maze() { watch("one-button-maze", "trek", 2, by_card); }

#[test]
fn a_demo_plays_goo_speller() { watch("goo-speller", "trek", 2, by_phase); }

#[test]
fn a_demo_plays_goo_typist() { watch("goo-typist", "trek", 2, by_phase); }

#[test]
fn a_demo_plays_goo_pusher() { watch("goo-pusher", "trek", 2, by_card); }

#[test]
fn a_demo_plays_goo_elevator() { watch("goo-elevator", "trek", 2, by_card); }

#[test]
fn a_demo_plays_goo_airport() { watch("goo-airport", "trek", 2, by_card); }

#[test]
fn a_demo_plays_goo_submarine() { watch("goo-submarine", "trek", 2, by_card); }

#[test]
fn a_demo_plays_goo_grapple() { watch("goo-grapple", "trek", 2, by_card); }

#[test]
fn a_demo_plays_sticky_climb() { watch("sticky-climb", "trek", 2, by_card); }

#[test]
fn a_demo_plays_sneaky_goo() { watch("sneaky-goo", "trek", 2, by_card); }

/// Prints parts of a game's state while it plays itself, to see how a demo does over several seeds:
/// `GAME=goo-tower KEYS=stage,phase,trek.level SECS=200 EVERY=5 SEEDS=3 cargo test --test demos -- --ignored --nocapture look`
#[test]
#[ignore = "Only for looking at a demo"]
fn look() {
    let set = |name: &str, or: u64| std::env::var(name).map_or(or, |s| s.parse().unwrap());
    let (id, keys) = (std::env::var("GAME").unwrap(), std::env::var("KEYS").unwrap());
    for seed in 1..=set("SEEDS", 3) {
        println!("seed {seed}");
        let mut game = open(&id, 0, seed).unwrap();
        game.set_demo(true);
        for second in 0..set("SECS", 100) {
            for _ in 0..set("FR", 20) { game.frame(1.0 / set("FPS", 20) as f32).unwrap(); }
            if second % set("EVERY", 5) != 0 { continue; }
            let state = game.state();
            let says = keys.split(',').map(|key| {
                let value = state.pointer(&format!("/{}", key.replace('.', "/"))).cloned().unwrap_or_default();
                let words = value.as_array().filter(|a| a.len() > 6).map_or(value.to_string(), |a| format!("#{}", a.len()));
                format!("{key}={}", words.chars().take(260).collect::<String>())
            });
            println!("{second}: {}", says.collect::<Vec<_>>().join(" "));
        }
    }
}
