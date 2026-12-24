//! Goo Pinball: bots play every table, with care and without, and see that nobody is ever stuck.

mod common;
use common::{open, press_spot, read};
use fabric_engine_web::Player;
use serde_json::{Value, json};

fn told() -> Value {
    let game: Value = serde_json::from_str(&read("goo-pinball", "game.json")).unwrap();
    game["content"]["tale"].as_object().unwrap().keys().cloned().collect::<Vec<_>>().into()
}

fn at_table(table: usize, party: bool, seed: u64) -> Player {
    let mut game = open("goo-pinball", 0, seed).unwrap();
    game.act(&json!(["set", { "told": told(), "talk": [], "reached": 5, "stars": [1, 1, 1, 1] }])).unwrap();
    press_spot(&mut game, &if party { format!("party{table}") } else { format!("stop{}", table + 1) });
    game
}

fn number(of: &Value, name: &str) -> f64 {
    of[name].as_f64().unwrap_or_else(|| panic!("{name} is {}", of[name]))
}

#[derive(Clone, Copy, PartialEq, Debug)]
enum Hands {
    /// Flips when a goo is over a flipper and coming down
    Ordinary,
    /// Flips both all the time
    Mashing,
    /// Only sends the goos off
    Idle,
}

struct Went {
    seconds: f64,
    lost: i64,
    stars: i64,
    score: i64,
    /// When each task was done
    tasks: Vec<f64>,
}

fn play(table: usize, party: bool, hands: Hands, seed: u64, most: f64) -> Went {
    let mut game = at_table(table, party, seed);
    let mut seconds = 0.0;
    let mut tasks = Vec::new();
    let mut down = [false; 2];
    let (mut luck, mut spot) = (seed * 7919 + table as u64, 1.2);
    let (mut same, mut last) = (0.0, (0.0, 0.0));
    loop {
        let state = game.state();
        let lost = if party { 3 - state["left"].as_i64().unwrap() } else { state["lost"].as_i64().unwrap() };
        if state["screen"] == "end" || seconds > most {
            let stars = if state["screen"] == "end" { state["won"].as_i64().unwrap() } else { -1 };
            return Went { seconds, lost, stars, score: state["score"].as_i64().unwrap(), tasks };
        }
        let done = if party { state["level"].as_i64() } else { state["mission"].as_i64() }.unwrap() as usize;
        while tasks.len() < done { tasks.push(seconds); }
        let balls = state["balls"].as_array().unwrap();
        for ball in balls {
            let (x, z) = (number(ball, "x"), number(ball, "z"));
            assert!(x.abs() < 5.3 && (-9.3..9.4).contains(&z), "table {table}: a goo is out of the table at {x}, {z}: {ball}");
        }
        if let [ball] = &balls[..] {
            let at = (number(ball, "x"), number(ball, "z"));
            same = if (at.0 - last.0).hypot(at.1 - last.1) < 0.3 { same + 0.0167 } else { 0.0 };
            if same == 0.0 { last = at; }
            assert!(same < 12.0, "table {table}: a goo is stuck at {at:?}: {ball}");
        }
        let waits = balls.iter().any(|b| b["mode"] == "lane");
        let mut want = [false; 2];
        if balls.iter().all(|b| number(b, "z") < 4.0) {
            // Nobody flips at quite the same moment twice
            luck = luck.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
            spot = (luck >> 33) as f64 / (1u64 << 31) as f64 * 0.75 + 0.8;
        }
        if waits && balls.iter().all(|b| b["mode"] == "lane") {
            want[1] = state["ready"] == true && number(&state, "power") < 0.3 + 0.13 * (seed % 5) as f64;
        } else if hands == Hands::Mashing {
            want = [(seconds * 3.0) as i64 % 2 == 0; 2];
        } else if hands == Hands::Ordinary {
            for ball in balls.iter().filter(|b| b["mode"] == "play") {
                let (x, z, vz) = (number(ball, "x") + 0.425, number(ball, "z"), number(ball, "vz"));
                // How far down the flipper lies there, and when to hit a goo that rolls along it, or falls on it
                let lies = 6.62 + (2.3 - x.abs()).max(0.0) * 0.53 - 0.5;
                let there = z + vz * 0.04 > lies - 0.2 && z < lies + 0.5 && vz > -1.0;
                if there && x.abs() < (if vz > 6.0 { 1.9 } else { spot }) { want[usize::from(x > 0.0)] = true; }
            }
        }
        for (i, key) in ["ArrowLeft", "ArrowRight"].iter().enumerate() {
            if want[i] && !down[i] { game.key(key).unwrap(); }
            if !want[i] && down[i] { game.key_up(key); }
            down[i] = want[i];
        }
        game.frame(0.0167).unwrap(); common::moment(&game);
        seconds += 0.0167;
    }
}

#[test]
#[ignore = "It only prints how each table goes, for setting its stars"]
fn how_each_table_goes() {
    let env = |name: &str, or: &str| std::env::var(name).unwrap_or(or.into());
    let (seeds, most) = (env("SEEDS", "3").parse().unwrap(), env("LONG", "600").parse().unwrap());
    for table in 0..4 {
        for (name, hands) in [("o", Hands::Ordinary), ("m", Hands::Mashing), ("i", Hands::Idle)] {
            for (kind, party) in [("t", false), ("p", true)] {
                if !env("ONLY", "omitp0123").contains(name) || !env("ONLY", "omitp0123").contains(kind) || !env("ONLY", "omitp0123").contains(&table.to_string()) { continue; }
                let began = std::time::Instant::now();
                let all: Vec<Went> = std::thread::scope(|s| (1..=seeds).map(|seed| s.spawn(move || play(table, party, hands, seed, most))).collect::<Vec<_>>().into_iter().map(|t| t.join().unwrap()).collect());
                println!("{table} {hands:?} {party} {:?}", began.elapsed());
                for w in &all { println!("   {:.0} s, lost {}, stars {}, score {}, tasks {:?}", w.seconds, w.lost, w.stars, w.score, w.tasks.iter().map(|t| t.round()).collect::<Vec<_>>()); }
            }
        }
    }
}

/// Several games at once.
fn play_all(jobs: Vec<(usize, bool, Hands, u64, f64)>) -> Vec<Went> {
    let n = jobs.len();
    let jobs = &jobs;
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..6).map(|k| scope.spawn(move || (k..n).step_by(6).map(|i| (i, play(jobs[i].0, jobs[i].1, jobs[i].2, jobs[i].3, jobs[i].4))).collect::<Vec<_>>())).collect();
        let mut all: Vec<(usize, Went)> = runs.into_iter().flat_map(|run| run.join().unwrap()).collect();
        all.sort_by_key(|(i, _)| *i);
        all.into_iter().map(|(_, went)| went).collect()
    })
}

/// For each table, a seed whose game is a short one.
const SHORT: [u64; 4] = [6, 9, 8, 14];

#[test]
#[ignore = "It takes minutes: many games on every table, most of them in the castle, whose door must never shut the throne in"]
fn every_tale_ends_whatever_the_luck() {
    let jobs: Vec<_> = (0..4).flat_map(|table| (1..=if table == 3 { 40 } else { 16 }).map(move |seed| (table, false, Hands::Ordinary, seed, 900.0))).collect();
    let all = play_all(jobs.clone());
    let never: Vec<_> = jobs.iter().zip(&all).filter(|(_, went)| went.stars < 1).map(|(job, went)| (job.0, job.3, &went.tasks)).collect();
    println!("{} of {} tales are told, the longest in {:.0} s", all.len() - never.len(), all.len(), all.iter().map(|w| w.seconds).fold(0.0, f64::max));
    assert!(never.is_empty(), "table, seed, and tasks: {never:?}");
}

/// Once the castle's door was knocked down, it stays down for the throne, whatever is done in between.
#[test]
fn the_castles_door_stays_down_once_its_knocked_on() {
    for seed in 1..=8 {
        let mut game = at_table(3, false, seed);
        send_off(&mut game);
        let drops: Vec<String> = game.state()["now"]["targets"].as_array().unwrap().iter().filter(|t| t["kind"] == "drop").map(|t| t["id"].as_str().unwrap().to_string()).collect();
        assert_eq!(drops.len(), 3);
        let down = |game: &Player| drops.iter().all(|id| game.state()["down"].get(id).is_some());
        // The door is what's to be done, and two of its three parts are down. The goo knocks on the last one
        let parts = game.state()["now"]["targets"].as_array().unwrap().iter().filter(|t| t["kind"] == "drop").cloned().collect::<Vec<_>>();
        let two: serde_json::Map<String, Value> = drops[..2].iter().map(|id| (id.clone(), json!(1.0))).collect();
        let last = &parts[2];
        game.act(&json!(["set", { "mission": 2, "got": 2, "wait": 0.0, "down": two, "balls": [{ "x": number(last, "x"), "y": 0.3, "z": number(last, "z") + 0.9, "vx": 0.0, "vy": 0.0, "vz": -9.0, "size": 0.6, "mode": "play", "n": 9 }] }])).unwrap();
        for _ in 0..40 { if game.state()["mission"] == 3 { break; } game.frame(0.0167).unwrap(); }
        assert_eq!(game.state()["mission"], 3, "seed {seed}: the last knock didn't count: {}", game.state()["balls"]);
        // Through the rest of the tale, with goos lost along the way
        for mission in 3..=5 {
            game.act(&json!(["set", { "mission": mission, "got": 0, "safe": 0.0, "springs": [false, false], "balls": [{ "x": -0.9, "y": 0.3, "z": 8.6, "vx": 0.0, "vy": 0.0, "vz": 9.0, "size": 0.6, "mode": "play", "n": 9 }] }])).unwrap();
            for _ in 0..120 { game.frame(0.0167).unwrap(); assert!(down(&game), "seed {seed}: the door is up again in task {}", mission + 1); }
        }
    }
}

#[test]
fn every_tale_can_be_told_and_careless_play_loses_more() {
    // (`play` fails when a goo is stuck or leaves the table)
    // (With seeds whose games are short. `every_tale_ends_whatever_the_luck` plays many more)
    let all = play_all((0..4).flat_map(|table| [(table, false, Hands::Ordinary, SHORT[table], 600.0), (table, false, Hands::Mashing, 1, 50.0), (table, false, Hands::Idle, 1, 50.0)]).collect());
    for (table, went) in all.iter().step_by(3).enumerate() {
        assert!(went.stars >= 1, "table {table} wasn't done in ten minutes: {:?}", went.tasks);
    }
    let stars: i64 = all.iter().step_by(3).map(|w| w.stars).sum();
    // Stars go by the goos lost in the whole tale, so what counts is how many are lost for each task done
    let sum = |which: usize| all.iter().skip(which).step_by(3).fold((0.0, 0.0), |(lost, tasks), w| (lost + w.lost as f64, tasks + w.tasks.len() as f64));
    let [playing, mashing, idle] = [sum(0), sum(1), sum(2)];
    println!("lost and tasks: playing {playing:?}, mashing {mashing:?}, idle {idle:?}, stars {stars}");
    let each = |(lost, tasks): (f64, f64)| lost / tasks.max(1.0);
    assert!(stars >= 7, "ordinary play got {stars} of 12 stars");
    assert!(each(mashing) > each(playing) * 1.5 && each(idle) > each(playing) * 1.5, "goos lost for each task: playing {playing:?}, mashing {mashing:?}, idle {idle:?}");
    assert!(all.iter().skip(2).step_by(3).all(|w| w.tasks.len() < 4), "a table does itself");
}

#[test]
fn three_goos_end_with_a_score_and_playing_well_scores_more() {
    let all = play_all(vec![(0, true, Hands::Ordinary, 1, 80.0), (0, true, Hands::Idle, 1, 400.0)]);
    assert!(all[1].stars == 0 && all[1].lost == 3, "each ends: {:?}", all.iter().map(|w| w.seconds).collect::<Vec<_>>());
    assert!(all[0].score > all[1].score * 2, "{:?}", all.iter().map(|w| w.score).collect::<Vec<_>>());
}

fn send_off(game: &mut Player) {
    for _ in 0..5 { game.frame(0.02).unwrap(); common::moment(&game); }
    game.key(" ").unwrap();
    for _ in 0..30 { game.frame(0.02).unwrap(); common::moment(&game); }
    game.key_up(" ");
    game.frame(0.02).unwrap(); common::moment(&game);
    assert_eq!(game.state()["balls"][0]["mode"], "play");
}

#[test]
fn a_lost_goo_only_starts_again() {
    let mut game = at_table(1, false, 4);
    send_off(&mut game);
    let lose = |game: &mut Player, safe: f64| {
        game.act(&json!(["set", { "mission": 3, "got": 2, "safe": safe, "springs": [false, false], "balls": [{ "x": -0.9, "y": 0.3, "z": 8.6, "vx": 0.0, "vy": 0.0, "vz": 9.0, "size": 0.6, "mode": "play", "n": 9 }] }])).unwrap();
        for _ in 0..30 { game.frame(0.02).unwrap(); common::moment(&game); }
    };
    // Just after it was sent, it doesn't count
    lose(&mut game, 5.0);
    assert_eq!((&game.state()["lost"], &game.state()["balls"][0]["mode"]), (&json!(0), &json!("lane")));
    send_off(&mut game);
    lose(&mut game, 0.0);
    let state = game.state();
    assert_eq!((&state["lost"], &state["mission"], &state["got"], &state["balls"][0]["mode"]), (&json!(1), &json!(3), &json!(2), &json!("lane")));
    send_off(&mut game);
}

#[test]
fn both_flippers_work_at_once_by_two_thumbs() {
    let mut game = at_table(0, false, 1);
    send_off(&mut game);
    game.act(&json!(["set", { "balls": [{ "x": 0.0, "y": 0.3, "z": -5.0, "vx": 0.0, "vy": 0.0, "vz": 0.0, "size": 0.6, "mode": "play", "n": 9 }] }])).unwrap();
    use fabric_engine_web::PointerPhase::{Down, Up};
    game.touch(1, Down, 0.2, 1.2).unwrap();
    for _ in 0..3 { game.frame(0.03).unwrap(); common::moment(&game); }
    assert_eq!((number(&game.state(), "left_part"), number(&game.state(), "right_part")), (1.0, 0.0));
    game.touch(2, Down, 0.8, 1.2).unwrap();
    for _ in 0..3 { game.frame(0.03).unwrap(); common::moment(&game); }
    assert_eq!((number(&game.state(), "left_part"), number(&game.state(), "right_part")), (1.0, 1.0));
    game.touch(1, Up, 0.2, 1.2).unwrap();
    for _ in 0..8 { game.frame(0.02).unwrap(); common::moment(&game); }
    assert_eq!((number(&game.state(), "left_part"), number(&game.state(), "right_part")), (0.0, 1.0));
}

#[test]
fn a_table_goes_on_from_where_it_was() {
    let mut game = at_table(2, false, 3);
    send_off(&mut game);
    for _ in 0..40 { game.frame(0.02).unwrap(); common::moment(&game); }
    let mut again = open("goo-pinball", 0, 3).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    for _ in 0..20 { game.frame(0.02).unwrap(); common::moment(&game); again.frame(0.02).unwrap(); }
    let (a, b) = (game.state()["balls"][0].clone(), again.state()["balls"][0].clone());
    assert!((number(&a, "x") - number(&b, "x")).hypot(number(&a, "z") - number(&b, "z")) < 0.2, "{a} {b}");
}

#[test]
#[ignore = "It only prints how long a frame takes"]
fn how_long_a_frame_takes() {
    for table in 0..4 {
        let mut game = at_table(table, false, 3);
        send_off(&mut game);
        let began = std::time::Instant::now();
        for _ in 0..600 { game.frame(0.0167).unwrap(); common::moment(&game); }
        let step = began.elapsed() / 600;
        let began = std::time::Instant::now();
        for _ in 0..200 { game.items(false).unwrap(); }
        let draw = began.elapsed() / 200;
        let began = std::time::Instant::now();
        for _ in 0..200 { game.state(); }
        println!("{table}: step {step:?}, draw {draw:?}, state {:?}", began.elapsed() / 200);
    }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-pinball", || {
        assert!(play(0, false, Hands::Ordinary, SHORT[0], 600.0).stars > 0);
    });
}

/// The map only covers a game, so a goo is where it was when it's closed again.
#[test]
fn the_map_waits_with_the_game() {
    let mut game = at_table(1, false, 4);
    send_off(&mut game);
    let before = game.state()["balls"].clone();
    game.key("Escape").unwrap();
    for _ in 0..20 { game.frame(0.02).unwrap(); }
    assert_eq!(game.state()["screen"], "map");
    press_spot(&mut game, "close");
    assert_eq!((&game.state()["screen"], &game.state()["balls"]), (&json!("play"), &before));
    game.key("Escape").unwrap();
    press_spot(&mut game, "stop1");
    assert_eq!((&game.state()["table"], &game.state()["paused"], &game.state()["mission"]), (&json!(0), &json!(false), &json!(0)));
}
