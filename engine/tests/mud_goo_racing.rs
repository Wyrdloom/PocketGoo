//! Mud & Goo Racing: bots race every drive on every track, play a season from the first race with what they win, and check
//! that a setback never leaves anybody stuck.

mod common;
use common::{open, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};

const TRACKS: i64 = 8;
const DRIVES: [&str; 4] = ["road", "big", "tracks", "hover"];

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}

fn race_day(seed: u64) -> Player {
    let mut game = open("mud-goo-racing", 0, seed).unwrap();
    set(&mut game, json!({ "talk": [], "reached": TRACKS + 1, "stars": vec![0; TRACKS as usize] }));
    game
}

fn number(state: &Value, name: &str) -> i64 {
    state[name].as_i64().unwrap()
}

fn begin(game: &mut Player, track: i64) {
    press_spot(game, &format!("track{track}"));
    press_spot(game, "race");
    set(game, json!({ "talk": [] }));
}

fn build(drive: &str, engine: &str) -> Value {
    json!({ "frame": "standard", "body": "pickup", "drive": drive, "engine": engine, "springs": "soft", "front": "blob", "back": "puddle", "color": "sky", "stripe": 1, "hood": 1 })
}

/// How long each of two builds takes over a track, both driven as a rival drives and with nobody else there.
fn laps_of(track: i64, laps: i64, builds: [&Value; 2], seed: u64) -> [f64; 2] {
    let mut game = race_day(seed);
    press_spot(&mut game, "two");
    press_spot(&mut game, "rivals");
    let mut shops = game.state()["shops"].clone();
    for (shop, build) in builds.iter().enumerate() {
        shops[shop]["build"] = (*build).clone();
    }
    set(&mut game, json!({ "shops": shops, "auto": true }));
    begin(&mut game, track);
    // (Nothing to fire or drop, so it's only about the driving)
    let state = game.state();
    let (mut cars, mut kits) = (state["cars"].clone(), state["kits"].clone());
    for car in 0..2 {
        cars[car]["shots"] = json!([0, 0, 2]);
        kits[car]["shots"] = json!([0, 0, 2]);
    }
    set(&mut game, json!({ "laps": laps, "cars": cars, "kits": kits }));
    let mut done = [0.0; 2];
    for step in 0..9000 {
        game.frame(0.03).unwrap(); common::moment(&game);
        if step % 3 != 0 {
            continue;
        }
        let state = game.state();
        for (car, time) in done.iter_mut().enumerate() {
            if *time == 0.0 && state["cars"][car]["done"].as_i64().unwrap() > 0 {
                *time = state["race"].as_f64().unwrap();
            }
        }
        if done.iter().all(|time| *time > 0.0) {
            return done;
        }
    }
    panic!("nobody finished track {track}: {done:?}");
}

#[test]
#[ignore = "It only prints times, for balancing the drives after a change"]
fn how_quick_each_drive_is() {
    for track in 1..=TRACKS {
        let mut line = format!("{track}:");
        for drive in DRIVES {
            let own = build(drive, "medium");
            let own = &own;
            let all: f64 = std::thread::scope(|scope| {
                let runs: Vec<_> = (1..=6).map(|seed| scope.spawn(move || laps_of(track, 4, [own, own], seed).iter().sum::<f64>() / 2.0)).collect();
                runs.into_iter().map(|run| run.join().unwrap()).sum::<f64>() / 6.0
            });
            line += &format!("  {drive} {all:.1}");
        }
        println!("{line}");
    }
    let mut game = race_day(1);
    begin(&mut game, 1);
    let began = std::time::Instant::now();
    for _ in 0..1000 { game.frame(0.03).unwrap(); common::moment(&game); }
    println!("a step takes {:?}", began.elapsed() / 1000);
    let began = std::time::Instant::now();
    for _ in 0..300 { game.items(false).unwrap(); game.scene(); }
    println!("a drawing takes {:?}", began.elapsed() / 300);
}

/// How somebody drives with the keys: they look ahead every eighth of a second, hold an arrow key, and fire at whoever is in
/// front.
#[derive(Clone, Copy, PartialEq)]
enum Hands {
    Careful,
    /// Nothing is ever pressed
    None,
    /// An arrow is held from start to end
    Stuck,
}

fn hold(game: &mut Player, held: &mut Option<&'static str>, key: Option<&'static str>) {
    if *held == key {
        return;
    }
    if let Some(old) = held.take() {
        game.key_up(old);
    }
    if let Some(new) = key {
        game.key(new).unwrap();
    }
    *held = key;
}

fn around(angle: f64) -> f64 {
    angle.sin().atan2(angle.cos())
}

/// Races until the results are up, and gives the place and what was won.
fn race(game: &mut Player, hands: Hands) -> (i64, i64) {
    let path: Vec<Vec<f64>> = game.state()["path"].as_array().unwrap().iter().map(|p| (0..5).map(|k| p[k].as_f64().unwrap()).collect()).collect();
    let mut held = None;
    for step in 0..12000 {
        game.frame(0.03).unwrap(); common::moment(&game);
        if step % 4 != 0 {
            continue;
        }
        let state = game.state();
        if state["screen"] == "end" {
            hold(game, &mut held, None);
            let pay = &state["pay"][0];
            return (number(pay, "place"), number(pay, "prize") + number(pay, "found"));
        }
        if hands == Hands::Stuck {
            hold(game, &mut held, Some("ArrowLeft"));
        }
        if hands != Hands::Careful {
            continue;
        }
        let me = &state["cars"][0];
        let f = |name: &str| me[name].as_f64().unwrap();
        let ahead = &path[(number(me, "i") as usize + 4 + (f("vx").hypot(f("vz")) * 0.3) as usize) % path.len()];
        let off = around((f("x") - ahead[0]).atan2(f("z") - ahead[2]) - f("h") - f("spin") * 0.15);
        hold(game, &mut held, if off > 0.14 { Some("ArrowLeft") } else if off < -0.14 { Some("ArrowRight") } else { None });
        let near = |low: f64, high: f64, wide: f64| {
            state["cars"].as_array().unwrap()[1..].iter().any(|o| {
                let (x, z) = (o["x"].as_f64().unwrap() - f("x"), o["z"].as_f64().unwrap() - f("z"));
                let (on, side) = (-x * f("h").sin() - z * f("h").cos(), (x * f("h").cos() - z * f("h").sin()).abs());
                on > low && on < high && side < wide
            })
        };
        let mut tap = |key: &str| {
            game.key(key).unwrap();
            game.key_up(key);
        };
        if step % 16 == 0 && near(1.0, 7.0, 0.9) { tap("/"); }
        if step % 40 == 0 && near(-6.0, -1.0, 1.5) { tap("."); }
        if step % 60 == 20 && off.abs() < 0.1 { tap(" "); }
    }
    panic!("the race never ended");
}

#[test]
fn every_drive_wins_somewhere_and_none_wins_everywhere() {
    let times: Vec<Vec<f64>> = std::thread::scope(|scope| {
        let runs: Vec<Vec<_>> = (1..=TRACKS)
            .map(|track| DRIVES.iter().map(|drive| scope.spawn(move || {
                let own = build(drive, "medium");
                (1..=2).map(|seed| laps_of(track, 2, [&own, &own], seed).iter().sum::<f64>()).sum::<f64>() / 4.0
            })).collect())
            .collect();
        runs.into_iter().map(|track| track.into_iter().map(|run| run.join().unwrap()).collect()).collect()
    });
    let mut wins = [0; 4];
    for track in &times {
        let best = (0..4).min_by(|a, b| track[*a].total_cmp(&track[*b])).unwrap();
        wins[best] += 1;
        // (The wrong wheels are slower, not hopeless)
        let worst = track.iter().copied().fold(0.0, f64::max);
        assert!(worst < track[best] * 1.25, "{times:?}");
    }
    assert!(wins.iter().all(|n| (1..=4).contains(n)), "{DRIVES:?} won {wins:?} of the tracks: {times:?}");
}

/// Buys the first of these it can, and puts it on.
fn shop(game: &mut Player) {
    press_spot(game, "garage");
    set(game, json!({ "talk": [] }));
    for (slot, part) in [(4, 1), (3, 1), (5, 1), (1, 1), (2, 1), (4, 2), (6, 1), (2, 2)] {
        press_spot(game, &format!("slot{slot}"));
        let offer = game.state()["some"][part].clone();
        if offer[4] == true { continue; }
        if offer[2].as_i64().unwrap() <= number(&game.state()["shops"][0], "coins") { press_spot(game, &format!("part{part}")); }
        break;
    }
}

#[test]
fn a_careful_driver_wins_the_cup_with_what_the_races_pay() {
    let mut game = open("mud-goo-racing", 0, 3).unwrap();
    set(&mut game, json!({ "talk": [] }));
    let mut raced = Vec::new();
    while number(&game.state(), "reached") <= TRACKS {
        assert!(raced.len() < 24, "still not through the season: {raced:?}");
        let track = number(&game.state(), "reached");
        shop(&mut game);
        press_spot(&mut game, "map");
        begin(&mut game, track);
        raced.push((track, race(&mut game, Hands::Careful)));
        set(&mut game, json!({ "talk": [] }));
    }
    println!("{raced:?} {}", game.state()["shops"][0]);
    // The next season starts over with the same garage
    let before = game.state()["shops"].clone();
    press_spot(&mut game, "season");
    let state = game.state();
    assert!(number(&state, "season") == 2 && number(&state, "reached") == 1 && state["shops"] == before);
}

#[test]
fn careless_driving_does_worse_but_still_gets_there() {
    let places = |hands: Hands| -> Vec<(i64, i64)> {
        std::thread::scope(|scope| {
            let runs: Vec<_> = (1..=4).map(|seed| scope.spawn(move || {
                let mut game = race_day(seed);
                begin(&mut game, 1);
                race(&mut game, hands)
            })).collect();
            runs.into_iter().map(|run| run.join().unwrap()).collect()
        })
    };
    let (careful, idle, stuck) = (places(Hands::Careful), places(Hands::None), places(Hands::Stuck));
    println!("careful {careful:?} idle {idle:?} stuck {stuck:?}");
    let sum = |all: &[(i64, i64)]| all.iter().map(|(place, _)| place).sum::<i64>();
    assert!(sum(&careful) + 4 <= sum(&idle) && sum(&careful) + 4 <= sum(&stuck), "careful {careful:?} idle {idle:?} stuck {stuck:?}");
    // Even last place pays enough to get somewhere
    assert!(idle.iter().chain(&stuck).all(|(_, won)| *won >= 90));
}

#[test]
fn coming_last_leaves_the_race_open_and_the_rivals_go_easier() {
    let mut game = race_day(2);
    set(&mut game, json!({ "reached": 1 }));
    begin(&mut game, 1);
    let skill = |game: &Player| game.state()["cars"][1]["skill"].as_f64().unwrap();
    let before = skill(&game);
    // (Everybody else is home already)
    let mut cars = game.state()["cars"].clone();
    cars[0]["laps"] = json!(number(&game.state(), "laps"));
    for car in 0..4 { cars[car]["done"] = json!(if car == 0 { 4 } else { car }); }
    set(&mut game, json!({ "cars": cars, "order": [1, 2, 3, 0], "wait": 0.0 }));
    for _ in 0..100 { game.frame(0.03).unwrap(); common::moment(&game); }
    let state = game.state();
    assert_eq!((state["screen"].as_str(), number(&state, "reached"), number(&state["pay"][0], "place")), (Some("end"), 1, 4), "{}", state["pay"]);
    assert!(number(&state["shops"][0], "coins") >= 90);
    press_spot(&mut game, "again");
    assert_eq!(game.state()["screen"], "race");
    assert!(skill(&game) < before);
}

fn turning(game: &Player, car: usize) -> f64 {
    game.state()["cars"][car]["steer"].as_f64().unwrap()
}

#[test]
fn two_players_have_keys_of_their_own() {
    let start = |players: &str| {
        let mut game = race_day(1);
        press_spot(&mut game, players);
        begin(&mut game, 1);
        set(&mut game, json!({ "wait": 0.0 }));
        game
    };
    // (Which vehicle each key steers all the way to one side. The road's own help never steers that far)
    let steers = |players: &str, key: &str| -> Vec<usize> {
        let mut game = start(players);
        game.key(key).unwrap();
        for _ in 0..8 { game.frame(0.03).unwrap(); common::moment(&game); }
        (0..if players == "two" { 2 } else { 1 }).filter(|car| turning(&game, *car) > 0.9).collect()
    };
    for (key, two) in [("ArrowLeft", 0), ("a", 1), ("2:ArrowLeft", 1)] {
        assert_eq!(steers("two", key), [two], "{key} with two players");
        assert_eq!(steers("one", key), [0], "{key} with one player");
    }
    for (key, car) in [("/", 0), ("Enter", 0), ("q", 1), ("2:/", 1)] {
        let mut game = start("two");
        set(&mut game, json!({ "race": 1.0 }));
        game.key(key).unwrap();
        game.key_up(key);
        for _ in 0..3 { game.frame(0.03).unwrap(); common::moment(&game); }
        let state = game.state();
        let left: Vec<i64> = (0..2).map(|k| state["cars"][k]["shots"][0].as_i64().unwrap()).collect();
        assert!(left[car] == 2 && left[1 - car] == 3, "{key} fires: {left:?}");
    }
}

#[test]
fn driving_the_gas_yourself_waits_for_it() {
    let mut game = race_day(1);
    press_spot(&mut game, "gas");
    begin(&mut game, 1);
    set(&mut game, json!({ "wait": 0.0 }));
    let speed = |game: &Player| { let car = &game.state()["cars"][0]; car["vx"].as_f64().unwrap().hypot(car["vz"].as_f64().unwrap()) };
    set(&mut game, json!({ "race": 1.0 }));
    game.key("ArrowUp").unwrap();
    for _ in 0..30 { game.frame(0.03).unwrap(); common::moment(&game); }
    let fast = speed(&game);
    assert!(fast > 2.0 && game.state()["cars"][0]["shots"][2] == 2, "the up arrow is the gas, at {fast}, and spends no boost");
    game.key_up("ArrowUp");
    for _ in 0..80 { game.frame(0.03).unwrap(); common::moment(&game); }
    assert!(speed(&game) < fast * 0.6);
}

#[test]
fn a_saved_garage_opens_again_and_a_race_goes_on() {
    let mut game = race_day(5);
    let mut shops = game.state()["shops"].clone();
    shops[0]["coins"] = json!(700);
    set(&mut game, json!({ "shops": shops }));
    press_spot(&mut game, "garage");
    set(&mut game, json!({ "talk": [] }));
    press_spot(&mut game, "slot3");
    press_spot(&mut game, "part3");
    press_spot(&mut game, "race");
    set(&mut game, json!({ "talk": [] }));
    for _ in 0..200 { game.frame(0.03).unwrap(); common::moment(&game); }
    let saved = game.save();
    let mut other = open("mud-goo-racing", 0, 5).unwrap();
    assert!(other.restore(&saved).unwrap());
    assert_eq!(other.state()["shops"], game.state()["shops"]);
    assert_eq!((other.state()["shops"][0]["build"]["drive"].as_str(), number(&other.state()["shops"][0], "coins")), (Some("hover"), 100));
    race(&mut other, Hands::Careful);
    // One from before the tracks or parts changed starts its race again from the line
    let mut older: Value = serde_json::from_str(&saved).unwrap();
    older["state"]["made"] = json!(0);
    older["state"].as_object_mut().unwrap().remove("own_gas");
    let mut other = open("mud-goo-racing", 0, 5).unwrap();
    assert!(other.restore(&older.to_string()).unwrap());
    other.frame(0.03).unwrap();
    assert!(other.state()["wait"].as_f64().unwrap() > 3.0);
    assert_eq!(other.state()["shops"], game.state()["shops"]);
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins_from("mud-goo-racing", |state| state["over"].as_f64().is_some_and(|over| over > 0.0), || {
        let mut game = race_day(3);
        shop(&mut game);
        press_spot(&mut game, "map");
        begin(&mut game, 1);
        race(&mut game, Hands::Careful);
    });
}

#[test]
fn a_demo_plays_race_after_race_by_itself() {
    let mut game = open("mud-goo-racing", 0, 3).unwrap();
    game.set_demo(true);
    let (mut places, mut shopped, mut told, mut frames) = (Vec::new(), false, false, 0);
    let mut last = String::new();
    // (The whole cup, and on into the next season)
    while !(game.state()["season"] == 5 && game.state()["screen"] == "race") {
        game.frame(0.05).unwrap();
        if frames % 10 == 0 { common::calls_nobody_you(&mut game); }
        frames += 1;
        if frames % 10 != 0 { continue; }
        let state = game.state();
        let screen = state["screen"].as_str().unwrap().to_string();
        shopped |= screen == "garage";
        told |= !state["talk"].as_array().unwrap().is_empty();
        if screen == "end" && last != "end" { places.push((state["track"].as_i64().unwrap(), state["pay"][0]["place"].as_i64().unwrap(), state["shops"][0]["build"]["drive"].as_str().unwrap().to_string())); }
        last = screen;
        assert!(frames < 80_000, "it stopped: {places:?} {state}");
        assert!(!game.pointer(fabric_engine_web::PointerPhase::Down, 0.5, 0.95).unwrap());
    }
    println!("{places:?}");
    assert!(shopped && told);
    assert_eq!(places.len(), TRACKS as usize, "{places:?}");
    assert!(places.iter().filter(|one| one.1 <= 3).count() >= 6, "it doesn't race like somebody good: {places:?}");
    for drive in DRIVES { assert!(places.iter().any(|one| one.2 == drive), "{drive} was never used: {places:?}"); }
}
