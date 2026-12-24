//! A game saved while a finger was down opens again with no finger on it. Nothing that was held then may go on by itself:
//! it plays on just as if the finger had been lifted.

mod common;
use common::{games, open, read, spot_at};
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
            all.push((level, seed, player.save()));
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
fn goes_on(id: &str, (level, seed, saved): &(usize, u64, String), from: (f32, f32), to: (f32, f32)) -> Result<Option<String>, String> {
    let reopen = |saved: &str| -> Result<Player, String> {
        let mut player = open(id, *level, *seed)?;
        player.set_today(20_800);
        player.restore(saved)?;
        Ok(player)
    };
    let mut player = reopen(saved)?;
    let before = player.state();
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
    let up = player.save();
    // What holds: it's there while the finger is down, and as it was before once it's lifted
    let lifted = changed(&before, &after);
    // (What changes with no finger there at all only happened to come back)
    let mut idle = reopen(saved)?;
    for _ in 0..4 {
        idle.frame(0.02)?;
    }
    let moves = changed(&before, &idle.state());
    let holds: Vec<String> = changed(&before, &held).into_iter().filter(|key| !lifted.contains(key) && !moves.contains(key)).collect();
    if holds.is_empty() {
        return Ok(None);
    }
    let mut let_go: Value = serde_json::from_str(&half).unwrap();
    for key in &holds {
        let_go["state"][key] = before.get(key).cloned().unwrap_or(Value::Null);
    }
    let on = |saved: &str| -> Result<Value, String> {
        let mut player = reopen(saved)?;
        for _ in 0..50 {
            player.frame(0.02)?;
        }
        Ok(player.state())
    };
    let (kept, free) = (on(&half)?, on(&let_go.to_string())?);
    // (A game may also let go for the finger, just as if it had been lifted there)
    if changed(&kept, &on(&up)?).is_empty() {
        return Ok(None);
    }
    let other: Vec<String> = changed(&kept, &free).into_iter().filter(|key| !holds.contains(key)).collect();
    Ok((!other.is_empty()).then(|| format!("{} held on, and changed {}", holds.join(", "), other.join(", "))))
}

#[test]
fn nothing_held_when_a_game_was_saved_goes_on_by_itself() {
    let wrong = std::sync::Mutex::new(Vec::new());
    let all = std::sync::Mutex::new(games());
    std::thread::scope(|scope| {
        for _ in 0..4 {
            scope.spawn(|| {
                loop {
                    let Some((id, _)) = all.lock().unwrap().pop() else { break };
                    if !read(&id, "script.rhai").contains("fn on_frame") {
                        continue;
                    }
                    let mut random = Random::new(7);
                    let mut seen = std::collections::BTreeMap::new();
                    for (n, moment) in moments(&id).iter().enumerate() {
                        let mut player = open(&id, moment.0, moment.1).unwrap();
                        player.restore(&moment.2).unwrap();
                        let high = player.height();
                        for press in 0..14 {
                            let from = if press % 3 == 0 && !player.spots().is_empty() { spot_at(&player, random.below(player.spots().len())) } else { (random.part() as f32, random.part() as f32 * high) };
                            // (Some to the edge, where a drag takes the view along)
                            let to = if press % 5 == 4 { (0.97, from.1) } else if press % 2 == 0 { (from.0 + 0.3 * (random.part() as f32 - 0.5), from.1 + 0.3 * (random.part() as f32 - 0.5)) } else { from };
                            match goes_on(&id, moment, from, to) {
                                Ok(None) => {}
                                Ok(Some(what)) => *seen.entry(what).or_insert((n, from, to, 0)) = (n, from, to, press),
                                Err(error) => {
                                    seen.insert(error, (n, from, to, press));
                                }
                            }
                        }
                    }
                    for (what, (n, from, to, _)) in seen {
                        wrong.lock().unwrap().push(format!("{id}, moment {n}, {from:.2?} to {to:.2?}: {what}"));
                    }
                }
            });
        }
    });
    let mut wrong = wrong.into_inner().unwrap();
    wrong.sort();
    assert!(wrong.is_empty(), "\n{}", wrong.join("\n"));
}
