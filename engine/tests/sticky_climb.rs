//! Sticky Climb: a climber with an unsteady hand gets up every part and floor, a careless one takes far longer, and nobody is
//! ever stuck.

mod common;
use common::{open, press, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn number(state: &Value, name: &str) -> f64 {
    state[name].as_f64().unwrap_or_else(|| panic!("{name} is {}", state[name]))
}
/// All that anybody would say has been said.
fn told() -> Value {
    let game: Value = serde_json::from_str(&common::read("sticky-climb", "game.json")).unwrap();
    game["content"]["tale"].as_object().unwrap().keys().cloned().collect::<Vec<_>>().into()
}
fn at_floor(floor: i64) -> Player {
    let mut game = open("sticky-climb", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(floor, 0) }));
    press_spot(&mut game, "play");
    game.frame(0.02).unwrap(); common::moment(&game);
    game
}

/// Small numbers by chance, from -1 to 1, the same each time.
struct Luck(u64);
impl Luck {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 33) as f64 / (1u64 << 31) as f64) * 2.0 - 1.0
    }
}

#[derive(Clone, Copy, PartialEq)]
enum Hands {
    /// Looks for the spark too, and is off by up to 2 degrees, 3% of the strength, and a tenth of a second
    Careful,
    /// Goes for the lantern, off by up to 5 degrees, 6%, and a quarter of a second
    Ordinary,
    /// Flings upward without looking
    Careless,
}

struct Went {
    flings: i64,
    falls: i64,
    stars: i64,
    #[allow(dead_code)]
    seconds: f64,
}

/// Climbs until the lantern `lamps` further up is lit or the floor is done, or gives up after so many flings.
fn climb(game: &mut Player, hands: Hands, seed: u64, most: i64) -> Option<Went> {
    let mut luck = Luck(seed * 7717 + 3);
    let level = game.state()["trek"]["level"].clone();
    let (mut seconds, mut asked) = (0.0, false);
    loop {
        let state = game.state();
        let flings = state["flings"].as_i64().unwrap();
        if state["trek"]["screen"] == "end" || state["trek"]["level"] != level {
            return Some(Went { flings, falls: state["falls"].as_i64().unwrap(), stars: state["won"].as_i64().unwrap(), seconds });
        }
        if flings >= most || seconds > 240.0 {
            return None;
        }
        if state["phase"] == "stick" && state["think"].is_null() {
            let since = number(&state, "since");
            if hands == Hands::Careless {
                if since > 0.3 {
                    set(game, json!({ "aim": luck.next() * 60.0, "power": 0.65 + luck.next() * 0.35, "keys": true }));
                    game.key(" ").unwrap();
                }
            } else if asked {
                asked = false;
                let (turn, much) = if hands == Hands::Careful { (2.0, 0.03) } else { (5.0, 0.06) };
                set(game, json!({ "aim": number(&state, "aim") + luck.next() * turn, "power": (number(&state, "power") + luck.next() * much).clamp(0.05, 1.0), "keys": true }));
                // The way was found for a moment from now, and the hand is a little early or late
                let late = if hands == Hands::Careful { 0.1 } else { 0.25 } * (luck.next() * 0.5 + 0.5);
                for _ in 0..(late / 0.02) as i32 { game.frame(0.02).unwrap(); common::moment(&game); seconds += 0.02; }
                if game.state()["phase"] == "stick" { game.key(" ").unwrap(); }
            } else if since > 0.25 {
                game.act(&json!(["set", { "failed": false }])).ok();
                ask(game, hands == Hands::Careful);
                asked = true;
            }
        }
        if state["phase"] != "stick" { asked = false; }
        game.frame(0.02).unwrap(); common::moment(&game);
        seconds += 0.02;
    }
}
fn ask(game: &mut Player, spark: bool) {
    // (The bulb only looks for the way up. The other key is for somebody who wants the spark as well)
    game.key(if spark { "g" } else { "h" }).unwrap();
}

fn all<T: Send>(list: Vec<T>, each: impl Fn(&T) -> String + Sync) -> Vec<String> where T: Sync {
    let list = &list;
    let each = &each;
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..4).map(|n| scope.spawn(move || (n..list.len()).step_by(4).map(|i| (i, each(&list[i]))).collect::<Vec<_>>())).collect();
        let mut out: Vec<(usize, String)> = runs.into_iter().flat_map(|run| run.join().unwrap()).collect();
        out.sort();
        out.into_iter().map(|(_, s)| s).collect()
    })
}

/// A floor of one part.
fn at_part(name: &str) -> Player {
    let read = |file: &str| common::read("sticky-climb", file);
    let mut data: Value = serde_json::from_str(&read("game.json")).unwrap();
    data["content"]["floors"][0]["parts"] = json!([name]);
    let mut game = Player::new(&data.to_string(), &read("script.rhai"), 0, 5, "").unwrap();
    set(&mut game, json!({ "talk": [], "told": told() }));
    press_spot(&mut game, "play");
    game.frame(0.02).unwrap(); common::moment(&game);
    game
}
fn parts() -> Vec<String> {
    let game: Value = serde_json::from_str(&common::read("sticky-climb", "game.json")).unwrap();
    game["content"]["parts"].as_object().unwrap().keys().cloned().collect()
}

#[test]
#[ignore = "It only prints how each part goes, for setting how many flings earn a star"]
fn how_each_part_goes() {
    let only = std::env::var("PART").unwrap_or_default();
    let names: Vec<_> = parts().into_iter().filter(|p| only.is_empty() || only.split(',').any(|o| o == p)).collect();
    for line in all(names, |name| {
        let (began, mut line) = (std::time::Instant::now(), format!("{name}:"));
        for (hands, seeds) in [(Hands::Careful, 3), (Hands::Ordinary, 2), (Hands::Careless, 2)] {
            line += " |";
            for seed in 1..=seeds {
                line += &climb(&mut at_part(name), hands, seed, 60).map_or(" never".into(), |w| format!(" {}/{}/{}*", w.flings, w.falls, w.stars));
            }
        }
        println!("{line} {:?}", began.elapsed());
        line
    }) { let _ = line; }
}

#[test]
fn an_unsteady_hand_gets_up_every_part_and_a_careless_one_takes_far_longer() {
    let went: Vec<String> = all(parts(), |name| {
        let careful = climb(&mut at_part(name), Hands::Careful, 1, 60).unwrap_or_else(|| panic!("{name} can't be done with its spark"));
        assert_eq!(careful.stars, 3, "{name} took {} flings, too many for its star", careful.flings);
        let ordinary = climb(&mut at_part(name), Hands::Ordinary, 2, 60).unwrap_or_else(|| panic!("{name} is too much for an ordinary hand"));
        format!("{} {}", ordinary.flings, ordinary.stars)
    });
    let ordinary: i64 = went.iter().map(|w| w.split(' ').next().unwrap().parse::<i64>().unwrap()).sum();
    // (Without looking, a part takes at most 40 flings here, or it's given up)
    let some: Vec<String> = parts().into_iter().step_by(4).collect();
    let much = some.len() as i64;
    let careless: i64 = all(some, |name| climb(&mut at_part(name), Hands::Careless, 1, 40).map_or(40, |w| w.flings).to_string()).iter().map(|n| n.parse::<i64>().unwrap()).sum();
    assert!(careless * went.len() as i64 > ordinary * much * 3, "careless took {careless} flings for {much} parts, and an ordinary hand {ordinary} for {}", went.len());
}

#[test]
fn a_floor_and_the_sky_after_it_go_on_to_the_end() {
    let mut game = at_floor(3);
    let went = climb(&mut game, Hands::Careful, 4, 200).expect("floor 3 ends");
    let state = game.state();
    assert_eq!((&state["trek"]["reached"], &state["trek"]["stars"][2]), (&json!(4), &json!(went.stars)));
    // The sky has no end card: the next stretch begins where the last one ended
    let mut game = at_floor(21);
    let mut high = 0.0;
    for sky in 21..24 {
        climb(&mut game, Hands::Careful, sky, 300).unwrap_or_else(|| panic!("sky {sky} can't be done"));
        let state = game.state();
        assert_eq!((&state["trek"]["level"], &state["trek"]["screen"]), (&json!(sky + 1), &json!("play")));
        assert!(number(&state, "sky") > high + 30.0, "it's no higher than before");
        high = number(&state, "sky");
        assert!(number(&state, "best") >= high - 2.0);
    }
}

#[test]
fn todays_floor_is_the_same_for_everybody() {
    let today = || {
        let mut game = open("sticky-climb", 0, 5).unwrap();
        set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(2, 0) }));
        press_spot(&mut game, "today");
        game.frame(0.02).unwrap(); common::moment(&game);
        game
    };
    let mut game = today();
    assert_eq!(game.state()["parts"], today().state()["parts"]);
    climb(&mut game, Hands::Careful, 1, 200).expect("today's floor ends");
    assert_eq!(game.state()["diary"]["streak"], 1);
}

#[test]
fn a_fall_goes_back_to_the_last_lantern_and_saves_reopen() {
    let mut game = at_floor(2);
    // Up to the second part, then straight down past its ledge
    while game.state()["lamp"] == 0 {
        assert!(game.state()["flings"].as_i64().unwrap() < 60);
        ask(&mut game, false);
        while !game.state()["think"].is_null() { game.frame(0.02).unwrap(); common::moment(&game); }
        game.key(" ").unwrap();
        for _ in 0..500 { game.frame(0.02).unwrap(); common::moment(&game); if game.state()["phase"] == "stick" { break; } }
    }
    let state = game.state();
    let floor = number(&state["parts"][1], "y");
    let mut ball = state["ball"].clone();
    for (name, value) in [("x", 2.0), ("y", floor - 1.0), ("vy", -8.0), ("vx", 0.0)] { ball[name] = value.into(); }
    ball["held"] = Value::Null;
    // (Its walls are far enough to fall between)
    set(&mut game, json!({ "ball": ball, "phase": "air" }));
    for _ in 0..200 { game.frame(0.02).unwrap(); common::moment(&game); }
    let state = game.state();
    assert_eq!((&state["phase"], &state["lamp"], &state["falls"]), (&json!("stick"), &json!(1), &json!(1)));
    assert!((number(&state["ball"], "y") - floor - 1.46).abs() < 0.1, "it stands on the ledge of the lit lantern: {}", state["ball"]);

    let saved = game.save();
    let mut again = open("sticky-climb", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    again.frame(0.02).unwrap();
    let now = again.state();
    assert_eq!((&now["lamp"], &now["flings"], &now["trek"]["level"]), (&json!(1), &state["flings"], &json!(2)));
    assert!(climb(&mut again, Hands::Careful, 2, 200).is_some(), "it can be climbed on from there");
}

#[test]
fn a_pull_flings_the_other_way_and_a_tap_does_nothing() {
    let mut game = at_floor(1);
    for _ in 0..20 { game.frame(0.02).unwrap(); common::moment(&game); }
    press(&mut game, 0.5, 0.9);
    assert_eq!(game.state()["flings"], 0);
    game.act(&json!(["pull", 0.5, 0.8, 0.4, 1.0])).unwrap();
    let state = game.state();
    assert_eq!((&state["flings"], &state["phase"]), (&json!(1), &json!("air")));
    assert!(number(&state["ball"], "vx") > 2.0 && number(&state["ball"], "vy") > 5.0);
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("sticky-climb", || {
        climb(&mut at_floor(1), Hands::Careful, 1, 200).unwrap();
    });
}
