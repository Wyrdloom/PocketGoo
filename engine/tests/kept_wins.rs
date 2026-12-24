//! Whoever plays a level wins it with the last move, and nothing pressed before the end card may lose that. The games with a
//! bot of their own check it in their own tests, and these are the ones without.

mod common;
use common::{keeps_its_wins, moment, open, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
    moment(game);
}
fn wait(game: &mut Player, seconds: f32) {
    for _ in 0..(seconds / 0.05) as usize {
        game.frame(0.05).unwrap();
        moment(game);
    }
}

#[test]
fn goo_defense_keeps_its_wins() {
    keeps_its_wins("goo-defense", || {
        let mut game = open("goo-defense", 0, 1).unwrap();
        // The last wave is out, and nobody of it is left
        set(&mut game, json!({ "talk": [], "wave": 99, "coming": [], "foes": [] }));
        wait(&mut game, 1.0);
    });
}

#[test]
fn goo_evolution_keeps_its_wins() {
    keeps_its_wins("goo-evolution", || {
        let mut game = open("goo-evolution", 0, 1).unwrap();
        // Strong enough, a little before the guard
        let end = game.state()["end"].as_f64().unwrap();
        set(&mut game, json!({ "talk": [], "power": 9999, "z": end + 6.0, "rows": [] }));
        wait(&mut game, 6.0);
    });
}

#[test]
fn goo_excavator_keeps_its_wins() {
    keeps_its_wins("goo-excavator", || {
        let mut game = open("goo-excavator", 0, 1).unwrap();
        set(&mut game, json!({ "talk": [] }));
        // Down one square and up again, with the treasure of the site
        for key in ["ArrowDown", "ArrowUp"] {
            game.key(key).unwrap();
            wait(&mut game, 2.0);
            game.key_up(key);
            set(&mut game, json!({ "chest": true }));
        }
        wait(&mut game, 1.0);
    });
}

#[test]
fn goo_outpost_keeps_its_wins() {
    keeps_its_wins("goo-outpost", || {
        let mut game = open("goo-outpost", 0, 1).unwrap();
        set(&mut game, json!({ "talk": [] }));
        press_spot(&mut game, "defend");
        set(&mut game, json!({ "coming": [], "foes": [] }));
        wait(&mut game, 1.0);
    });
}

#[test]
fn goo_knight_keeps_its_wins() {
    fn climb(game: &mut Player) -> bool {
        if game.state()["phase"] != "play" {
            return game.state()["phase"] == "won";
        }
        let saved = game.save();
        let rooms: Vec<String> = game.spots().iter().filter(|s| s.id.starts_with("room")).map(|s| s.id.clone()).collect();
        rooms.iter().any(|room| {
            game.restore(&saved).unwrap();
            game.items(false).unwrap();
            press_spot(game, room);
            wait(game, 0.5);
            climb(game)
        })
    }
    keeps_its_wins("goo-knight", || {
        let mut game = open("goo-knight", 0, 1).unwrap();
        set(&mut game, json!({ "talk": [] }));
        assert!(climb(&mut game));
        wait(&mut game, 1.0);
    });
}
