//! Locked In: hints alone lead out of every room, from its start and from wherever random play leaves it, everything a room
//! needs can be tapped, and what's kept.

mod common;
use common::{open, press, press_spot, read};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};
use std::thread;

const GAME: &str = "locked-in";
const ROOMS: usize = 12;

fn content() -> Value {
    serde_json::from_str::<Value>(&read(GAME, "game.json")).unwrap()["content"].take()
}

fn enter(room: usize, seed: u64) -> Player {
    let mut player = open(GAME, 0, seed).unwrap();
    let best: Value = (1..room).map(|n| (n.to_string(), json!(1))).collect::<serde_json::Map<_, _>>().into();
    let told: Vec<String> = (1..=ROOMS).map(|n| format!("room{n}")).chain(["end".to_string()]).collect();
    player.act(&json!(["set", { "best": best, "told": told }])).unwrap();
    press_spot(&mut player, &format!("door{room}"));
    player.frame(0.1).unwrap(); common::moment(&player);
    player
}

fn screen(player: &Player) -> String {
    player.state()["screen"].as_str().unwrap().to_string()
}

fn has(player: &Player, id: &str) -> bool {
    player.spots().iter().any(|s| s.id == id)
}

/// Opens what was saved, or says what stops the script.
fn reopen(player: &mut Player, saved: &str, state: &Value, at: &str) {
    if !player.restore(saved).unwrap() {
        player.act(&json!(["set", state])).unwrap();
        panic!("{at}: not opened again. {:?}", player.items(false).err());
    }
}

/// Lets the door open, and the goo walk out.
fn leave(player: &mut Player) -> bool {
    for _ in 0..80 {
        if screen(player) != "room" {
            return true;
        }
        if player.state()["leaving"].as_f64().unwrap() == 0.0 {
            return false;
        }
        player.frame(0.1).unwrap(); common::moment(&player);
    }
    panic!("The door opened, and nobody left");
}

/// Presses the hint until the room is done, and says how often.
fn follow_hints(player: &mut Player, from: &str) -> usize {
    for n in 0..120 {
        if leave(player) {
            return n;
        }
        if has(player, "close") {
            press_spot(player, "close");
        }
        press_spot(player, "hint");
    }
    panic!("{from}: the hints don't lead out. At {} with {} and {}", player.state()["place"], player.state()["v"], player.state()["bag"]);
}

/// Taps, carries, and slides whatever comes.
fn play_about(player: &mut Player, random: &mut Random, moves: usize) {
    for _ in 0..moves {
        if screen(player) != "room" || player.state()["leaving"].as_f64().unwrap() > 0.0 {
            return;
        }
        let spots: Vec<_> = player.spots().iter().filter(|s| s.id != "hint" && (s.id != "back" || player.state()["place"] != "")).cloned().collect();
        if spots.is_empty() {
            player.frame(0.1).unwrap(); common::moment(&player);
            continue;
        }
        let one = &spots[random.below(spots.len())];
        let (x, y) = one.middle();
        let (to_x, to_y) = spots[random.below(spots.len())].middle();
        if one.id.starts_with("bag ") && random.below(2) == 0 {
            player.pointer(PointerPhase::Down, x, y).unwrap();
            player.pointer(PointerPhase::Move, to_x, to_y).unwrap();
            player.pointer(PointerPhase::Up, to_x, to_y).unwrap();
        } else {
            press(player, x, y);
        }
        if random.below(9) == 0 {
            player.frame(0.1).unwrap(); common::moment(&player);
            player.items(false).unwrap();
        }
    }
}

fn in_each_room(check: impl Fn(usize) + Sync) {
    thread::scope(|scope| {
        for third in 0..3 {
            let check = &check;
            scope.spawn(move || (1..=ROOMS).filter(|n| n % 3 == third).for_each(check));
        }
    });
}

#[test]
fn hints_alone_lead_out_of_every_room() {
    let content = content();
    in_each_room(|room| {
        let mut player = enter(room, 1);
        let presses = follow_hints(&mut player, &format!("room {room}"));
        // Every step takes three presses, and none is skipped or done twice
        let steps = content[format!("room{room}")]["steps"].as_array().unwrap().len();
        assert!(presses >= 21 && presses <= steps * 3, "room {room} took {presses} presses for {steps} steps");
        assert_eq!(screen(&player), "end");
        assert_eq!(player.state()["best"][room.to_string()], 1, "all hints used in room {room}");
    });
}

#[test]
fn hints_lead_out_from_wherever_random_play_ends() {
    in_each_room(|room| {
        for seed in 0..14 {
            let mut random = Random::new(seed * 100 + room as u64);
            let mut player = enter(room, seed);
            play_about(&mut player, &mut random, 30 + seed as usize * 25);
            let at = format!("room {room}, seed {seed}");
            {
                let saved = player.save();
                let mut again = open(GAME, 0, seed).unwrap();
                reopen(&mut again, &saved, &player.state().clone(), &at);
                assert_eq!(again.state(), player.state(), "{at}");
                player = again;
            }
            follow_hints(&mut player, &at);
        }
    });
}

/// What a hint does by itself, done by hand instead: turn the room, step up to the place, and tap or carry.
fn by_hand(player: &mut Player, room: &Value, act: &str) {
    let words: Vec<&str> = act.split(' ').collect();
    let part = |id: &str| room["parts"].as_array().unwrap().iter().find(|p| p["id"] == id).unwrap_or_else(|| panic!("no part {id}")).clone();
    let id = words[words.len() - 1];
    if has(player, "close") {
        press_spot(player, "close");
    }
    let see = part(id)["see"].as_str().unwrap().to_string();
    if player.state()["place"] != see.as_str() {
        if player.state()["place"] != "" {
            press_spot(player, "back");
        }
        // (A place must be under its own ring from some side)
        for turn in 0.. {
            assert!(turn < 8, "{see} can't be reached");
            if has(player, &see) {
                press_spot(player, &see);
                if player.state()["place"] == see.as_str() {
                    break;
                }
                if player.state()["place"] != "" {
                    press_spot(player, "back");
                }
            }
            press_spot(player, "right");
        }
    }
    let holds = |player: &Player, when: &str| {
        let v = &player.state()["v"];
        let value = |k: &str| v[k].as_i64().unwrap_or(0);
        match when.split_once('=') {
            Some((k, n)) => value(k) == n.parse::<i64>().unwrap(),
            None => when.strip_prefix('!').map_or_else(|| value(when) != 0, |k| value(k) == 0),
        }
    };
    let tap = |player: &mut Player, id: &str| {
        if has(player, "close") {
            press_spot(player, "close");
        }
        press_spot(player, id);
    };
    match (words[0], words.get(2).copied()) {
        ("use", _) => {
            tap(player, &format!("bag {}", words[1]));
            tap(player, id);
        }
        ("till", Some("crane")) => {
            let to: i64 = words[1][3..].parse().unwrap();
            while player.state()["v"]["cx"].as_i64().unwrap_or(0) != to {
                let right = player.state()["v"]["cx"].as_i64().unwrap_or(0) < to;
                tap(player, if right { "cright" } else { "cleft" });
            }
        }
        ("till", Some("arrows")) => ["padl", "padu", "padu", "padl"].iter().for_each(|id| tap(player, id)),
        ("till", _) => {
            for _ in 0..14 {
                if holds(player, words[1]) || player.state()["leaving"].as_f64().unwrap() > 0.0 {
                    return;
                }
                tap(player, id);
            }
            assert!(holds(player, words[1]), "{act}");
        }
        ("maze", _) => ["kright", "kdown", "kright", "kup", "kright", "kdown"].iter().for_each(|id| tap(player, id)),
        _ => tap(player, id),
    }
}

#[test]
fn every_room_can_be_done_by_tapping_without_a_hint() {
    let content = content();
    in_each_room(|n| {
        let room = &content[format!("room{n}")];
        let mut player = enter(n, 3);
        for _ in 0..60 {
            if leave(&mut player) {
                break;
            }
            // The step that's next, as the game has it, without telling the player
            let mut peek = open(GAME, 0, 3).unwrap();
            reopen(&mut peek, &player.save(), &player.state().clone(), &format!("room {n}"));
            if has(&peek, "close") {
                press_spot(&mut peek, "close");
            }
            press_spot(&mut peek, "hint");
            let step = peek.state()["step"].as_u64().unwrap() as usize;
            for act in room["steps"][step][3].as_str().unwrap().split("; ") {
                by_hand(&mut player, room, act);
            }
        }
        assert_eq!(screen(&player), "end", "room {n} stopped at {} with {} and {}, saying {}", player.state()["place"], player.state()["v"], player.state()["bag"], player.state()["says"]);
        assert_eq!(player.state()["best"][n.to_string()], 3, "no hints used in room {n}");
        assert_eq!(player.state()["bag"].as_array().unwrap().iter().filter(|i| !["ladle", "mold", "magnet", "shovel", "cloth"].contains(&i.as_str().unwrap())).count(), 0, "everything found in room {n} was of use: {}", player.state()["bag"]);
    });
}

#[test]
fn every_room_is_written_whole() {
    let content = content();
    let items = content["items"].as_object().unwrap();
    for n in 1..=ROOMS {
        let room = &content[format!("room{n}")];
        let list = |k: &str| room[k].as_array().unwrap();
        let places: Vec<&str> = list("places").iter().map(|p| p["id"].as_str().unwrap()).collect();
        let parts: Vec<&str> = list("parts").iter().map(|p| p["id"].as_str().unwrap()).collect();
        assert!(places.contains(&room["door"].as_str().unwrap()), "room {n}'s door");
        for part in list("parts") {
            assert!(places.contains(&part["see"].as_str().unwrap()), "room {n}: {}", part["id"]);
            for used in part["uses"].as_object().into_iter().flatten() {
                assert!(items.contains_key(used.0), "room {n}: {}", used.0);
            }
        }
        for (i, id) in parts.iter().enumerate() {
            assert!(!parts[..i].contains(id) && !["back", "hint", "left", "right", "close", "turn it"].contains(id), "room {n}: {id}");
        }
        assert!((8..=20).contains(&list("steps").len()), "room {n} has {} steps", list("steps").len());
        for step in list("steps") {
            for act in step[3].as_str().unwrap().split("; ") {
                assert!(parts.contains(&act.split(' ').next_back().unwrap()), "room {n}: {act}");
            }
            assert!(step[1].as_str().unwrap().len() > 10 && step[2].as_str().unwrap().len() > 10);
        }
        // Whatever is given has a name and a use
        let all = room.to_string();
        for bit in all.replace("\"give ", "; give ").split("; give ").skip(1) {
            let id: String = bit.chars().take_while(|c| c.is_alphanumeric() || *c == '-').collect();
            assert!(items.contains_key(&id), "room {n} gives {id}");
        }
    }
}

#[test]
fn a_finished_room_stays_finished() {
    let mut player = enter(2, 5);
    follow_hints(&mut player, "room 2");
    press_spot(&mut player, "again");
    player.frame(0.1).unwrap(); common::moment(&player);
    assert_eq!(screen(&player), "room");
    press_spot(&mut player, "back");
    assert_eq!(screen(&player), "map");
    assert!(has(&player, "door3") && !has(&player, "door4"));
    assert_eq!(player.state()["best"]["2"], 1);
}

/// A demo gives nothing away: only rooms that were finished are shown, and with none yet, how the first begins, again and again.
#[test]
fn a_demo_shows_only_rooms_that_were_finished() {
    let watch = |best: Value, seconds: usize| {
        let mut player = open(GAME, 0, 7).unwrap();
        player.act(&json!(["set", { "best": best, "talk": [] }])).unwrap();
        player.set_demo(true);
        let (mut rooms, mut far) = (std::collections::BTreeSet::new(), 0);
        for _ in 0..seconds * 20 {
            player.frame(0.05).unwrap();
            let state = player.state();
            if player.watched().0 == 0 { continue; }
            rooms.insert(state["n"].as_i64().unwrap());
            far = far.max(state["todo"][0].as_i64().unwrap_or(0));
            assert!(state["n"] != 1 || state["v"]["crank"].is_null(), "too much of the first room: {state}");
        }
        (rooms.into_iter().collect::<Vec<_>>(), player.watched().0, far)
    };
    let (rooms, games, far) = watch(json!({}), 120);
    assert_eq!((rooms, far), (vec![1], 3));
    assert!(games > 2, "only {games} goes at the first room");
    let (rooms, ..) = watch(json!({ "2": 3, "5": 1 }), 900);
    assert_eq!(rooms, [2, 5]);
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("locked-in", || {
        let mut player = enter(1, 1);
        follow_hints(&mut player, "the start");
        leave(&mut player);
    });
}
