//! Every game's guide.json, which the pictures on its page are taken from, plays as it's written: no move in it does
//! nothing, and there's a step for each line of how to play.

mod common;
use common::{games, many, open, read};
use fabric_engine_web::Player;
use serde_json::Value;

fn play(player: &mut Player, moves: &Value) -> Result<(), String> {
    for action in moves.as_array().into_iter().flatten() {
        // (Asked for first, as the picture is taken before the move)
        player.mark(action)?;
        player.act(action)?;
        player.items(false)?;
    }
    Ok(())
}

fn check(id: &str) -> Result<(), String> {
    let guide: Value = serde_json::from_str(&read(id, "guide.json")).map_err(|error| error.to_string())?;
    let data: Value = serde_json::from_str(&read(id, "game.json")).map_err(|error| error.to_string())?;
    let steps = guide["steps"].as_array().ok_or("it has no steps")?;
    let lines = data["how"].as_array().map_or(0, Vec::len);
    if steps.len() != lines {
        return Err(format!("it has {} steps for {lines} lines of how to play", steps.len()));
    }
    // (Daily games look back at the days before, so it can't be the first day there is)
    let new = || {
        let mut player = open(id, guide["level"].as_u64().unwrap_or(0) as usize, guide["seed"].as_u64().unwrap_or(1)).unwrap();
        player.set_today(20_800);
        player
    };
    let mut player = new();
    for (i, step) in steps.iter().enumerate() {
        // (Each goes on from the one before, unless it asks for a fresh game)
        if step["fresh"] == true {
            player = new();
        }
        for part in ["do", "show"] {
            // (The picture points out all its moves before any of them is made)
            for action in step[part].as_array().into_iter().flatten().filter(|_| part == "show") {
                player.mark(action).map_err(|error| format!("step {}: {error}", i + 1))?;
            }
            play(&mut player, &step[part]).map_err(|error| format!("step {}: {error}", i + 1))?;
        }
    }
    // (Pictures for the longer guides, each from a board of its own)
    for (name, topic) in guide["topics"].as_object().into_iter().flatten() {
        let mut player = open(id, topic["level"].as_u64().unwrap_or(0) as usize, topic["seed"].as_u64().unwrap_or(1)).unwrap();
        play(&mut player, &topic["do"]).map_err(|error| format!("{name}: {error}"))?;
        // (Only pointed out, not played)
        for action in topic["show"].as_array().into_iter().flatten() {
            player.mark(action).map_err(|error| format!("{name}: {error}"))?;
        }
    }
    play(&mut new(), &guide["preview"]).map_err(|error| format!("preview: {error}"))
}

#[test]
fn every_games_guide_can_be_played() {
    let all = games();
    let wrong: Vec<String> = many(all.len(), |i| check(&all[i].0).err().map(|error| format!("{}, {error}", all[i].0))).into_iter().flatten().collect();
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

#[test]
fn a_move_that_does_nothing_is_a_mistake() {
    let mut player = open("gloop", 0, 7).unwrap();
    let error = player.act(&serde_json::json!(["spot", "nothing like it"])).unwrap_err();
    assert!(!error.is_empty());
}
