//! A game saved while a finger was down opens again with no finger on it. Nothing that was held then may go on by itself:
//! it plays on just as if the finger had been lifted.

mod common;
use common::{games, many, open, read, spot_at};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};

/// Where a game's guide has its pictures taken, saved: places well into the game, each of another kind.
fn moments(id: &str) -> Vec<(usize, u64, String)> {
    let guide: Value = serde_json::from_str(&read(id, "guide.json")).unwrap_or_default();
    let level = guide["level"].as_u64().unwrap_or(0) as usize;
    let seed = guide["seed"].as_u64().unwrap_or(1);
    let new = || {
        let mut player = open(id, level, seed).unwrap();
        player.set_today(20_800);
        player
    };
    let mut all = vec![(level, seed, new().save())];
    let mut player = new();
    let preview = json!({ "fresh": true, "do": guide["preview"] });
    for step in guide["steps"].as_array().into_iter().flatten().chain([&preview]) {
        if step["fresh"] == true {
            player = new();
        }
        let play = |player: &mut Player, part: &Value| part.as_array().into_iter().flatten().all(|action| player.act(action).is_ok());
        if play(&mut player, &step["do"]) && !player.is_finished() {
            // (Aimed at for a picture, a finger is still down)
            player.pointer(PointerPhase::Cancel, 0.0, 0.0).unwrap();
            player.let_go();
            let saved = player.save();
            // (A step with nothing to do before its picture stands where the one before it did)
            if all.iter().all(|(_, _, other)| *other != saved) {
                all.push((level, seed, saved));
            }
        }
        play(&mut player, &step["show"]);
    }
    all
}

/// The same, whether a number was saved as 3 or 3.0, and whether something is off, empty, or not there yet.
fn same(a: &Value, b: &Value) -> bool {
    let none = |v: &Value| v.is_null() || *v == false || *v == "" || v.as_f64() == Some(0.0);
    match (a, b) {
        (Value::Number(a), Value::Number(b)) => (a.as_f64().unwrap() - b.as_f64().unwrap()).abs() < 1e-6,
        (Value::Array(a), Value::Array(b)) => a.len() == b.len() && a.iter().zip(b).all(|(a, b)| same(a, b)),
        (Value::Object(a), Value::Object(b)) => a.keys().chain(b.keys()).all(|key| same(a.get(key).unwrap_or(&Value::Null), b.get(key).unwrap_or(&Value::Null))),
        _ => a == b || none(a) && none(b),
    }
}

fn changed(a: &Value, b: &Value) -> Vec<String> {
    let (a, b) = (a.as_object().unwrap(), b.as_object().unwrap());
    let mut keys: Vec<&String> = a.keys().chain(b.keys()).collect();
    keys.sort();
    keys.dedup();
    keys.into_iter().filter(|key| !same(a.get(*key).unwrap_or(&Value::Null), b.get(*key).unwrap_or(&Value::Null))).cloned().collect()
}

/// What goes on by itself after a press from one place to another was saved halfway, if anything does.
/// `before` is how the game stands in what was `saved`, and `idle` how it does a moment later with no finger there. `player` has the game open, to press on, and `other`
/// has it open to go on with what was saved: opening it, and drawing it for the first time, takes longer than all the rest.
fn goes_on(player: &mut Player, other: &mut Player, (saved, before): (&str, &Value), idle: &Value, from: (f32, f32), to: (f32, f32)) -> Result<Option<String>, String> {
    player.pointer(PointerPhase::Cancel, 0.0, 0.0)?;
    player.let_go();
    // (Put back as it was, which draws nothing, as opening a save does. Only what wasn't there before needs that)
    if player.state() != *before && (player.act(&json!(["set", before])).is_err() || player.state() != *before) {
        player.restore(saved)?;
    }
    player.pointer(PointerPhase::Down, from.0, from.1)?;
    for part in 1..=4 {
        let part = part as f32 / 4.0;
        player.pointer(PointerPhase::Move, from.0 + (to.0 - from.0) * part, from.1 + (to.1 - from.1) * part)?;
        player.frame(0.02)?;
    }
    let half = player.save();
    let held = player.state();
    player.pointer(PointerPhase::Up, to.0, to.1)?;
    let after = player.state();
    // What holds: it's there while the finger is down, and as it was before once it's lifted
    let lifted = changed(before, &after);
    // (What changes with no finger there at all only happened to come back)
    let moves = changed(before, idle);
    let holds: Vec<String> = changed(before, &held).into_iter().filter(|key| !lifted.contains(key) && !moves.contains(key)).collect();
    if holds.is_empty() {
        return Ok(None);
    }
    let up = player.save();
    let mut let_go: Value = serde_json::from_str(&half).unwrap();
    for key in &holds {
        let_go["state"][key] = before.get(key).cloned().unwrap_or(Value::Null);
    }
    let mut on = |saved: &str| -> Result<Value, String> {
        other.restore(saved)?;
        for _ in 0..20 {
            other.frame(0.05)?;
        }
        Ok(other.state())
    };
    let (kept, free) = (on(&half)?, on(&let_go.to_string())?);
    let other: Vec<String> = changed(&kept, &free).into_iter().filter(|key| !holds.contains(key)).collect();
    // (A game may also let go for the finger, just as if it had been lifted there. Few get this far, and playing on takes time)
    if other.is_empty() || changed(&kept, &on(&up)?).is_empty() {
        return Ok(None);
    }
    Ok(Some(format!("{} held on, and changed {}", holds.join(", "), other.join(", "))))
}

#[test]
fn nothing_held_when_a_game_was_saved_goes_on_by_itself() {
    let all = games();
    let wrong = many(all.len(), |i| {
        let id = &all[i].0;
        if !read(id, "script.rhai").contains("fn on_frame") {
            return Vec::new();
        }
        let mut random = Random::new(7);
        let mut seen = std::collections::BTreeMap::new();
        let moments = moments(id);
        let new = || {
            let mut player = open(id, moments[0].0, moments[0].1).unwrap();
            player.set_today(20_800);
            player
        };
        let (mut player, mut other) = (new(), new());
        for (n, (_, _, saved)) in moments.iter().enumerate() {
            if player.is_finished() {
                player = new();
            }
            player.restore(saved).unwrap();
            let before = player.state();
            let high = player.height();
            let spots: Vec<(f32, f32)> = (0..player.spots().len()).map(|i| spot_at(&player, i)).collect();
            for _ in 0..4 {
                player.frame(0.02).unwrap();
            }
            let idle = player.state();
            // (Every kind of hold that 14 presses find in some game, 8 find too)
            for press in 0..8 {
                // (A game that a press finished takes no more of them)
                if player.is_finished() {
                    player = new();
                }
                let from = if press % 3 == 0 && !spots.is_empty() { spots[random.below(spots.len())] } else { (random.part() as f32, random.part() as f32 * high) };
                // (Some to the edge, where a drag takes the view along)
                let to = if press % 5 == 4 { (0.97, from.1) } else if press % 2 == 0 { (from.0 + 0.3 * (random.part() as f32 - 0.5), from.1 + 0.3 * (random.part() as f32 - 0.5)) } else { from };
                match goes_on(&mut player, &mut other, (saved, &before), &idle, from, to) {
                    Ok(None) => {}
                    Ok(Some(what)) | Err(what) => {
                        seen.insert(what, (n, from, to));
                    }
                }
            }
        }
        seen.into_iter().map(|(what, (n, from, to))| format!("{id}, moment {n}, {from:.2?} to {to:.2?}: {what}")).collect()
    });
    let wrong: Vec<String> = wrong.into_iter().flatten().collect();
    assert!(wrong.is_empty(), "\n{}", wrong.join("\n"));
}
