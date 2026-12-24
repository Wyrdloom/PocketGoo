//! Goo Beat: somebody with human hands does well at every tune and speed, tapping at anything does badly, and the delay and
//! what was won are saved.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn told() -> Value {
    json!(["start", "page1", "page2", "end"])
}
fn at_tune(tune: i64, speed: i64, delay: f64) -> Player {
    let mut game = open("goo-beat", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told(), "speed": speed, "delay": delay, "trek": common::map_of(tune, 0) }));
    press_spot(&mut game, "play");
    game
}

/// Small numbers by chance, from -1 to 1, the same each time.
struct Luck(u64);
impl Luck {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 33) as f64 / (1u64 << 31) as f64) * 2.0 - 1.0
    }
    /// Mostly near 0, and seldom beyond 2, as people miss a beat.
    fn off(&mut self) -> f64 {
        (0..6).map(|_| self.next()).sum::<f64>() / 1.414
    }
}

const KEYS: [&str; 3] = ["ArrowLeft", "ArrowDown", "ArrowRight"];

fn is_over(game: &Player) -> bool {
    game.state()["trek"]["screen"] == "end"
}
/// Taps each of the drops at its moment, off by about so much either way, `late` for whoever hears it late, and leaves some
/// out. The share and the stars.
fn play(game: &mut Player, spread: f64, late: f64, skips: f64, seed: u64) -> (i64, i64) {
    let mut luck = Luck(seed * 7717 + 3);
    let state = game.state();
    let drops: Vec<(f64, usize, i64, String)> = serde_json::from_value(state["drops"].clone()).unwrap();
    let zero = state["zero"].as_f64().unwrap();
    let mut taps: Vec<(f64, usize)> = drops.iter().filter_map(|(at, lane, ..)| {
        let off = luck.off() * spread;
        (luck.next().abs() >= skips).then_some((zero + at + off + late, *lane))
    }).collect();
    taps.sort_by(|a, b| a.0.total_cmp(&b.0));
    let mut time = state["time"].as_f64().unwrap();
    let mut next = 0;
    // (Frames of a sixtieth of a second, some of them slow)
    while next < taps.len() {
        let step = if luck.next() > 0.9 { 0.034 } else { 1.0 / 60.0 };
        game.frame(step).unwrap();
        time += f64::from(step);
        while next < taps.len() && taps[next].0 <= time {
            game.key(KEYS[taps[next].1]).unwrap();
            game.key_up(KEYS[taps[next].1]);
            next += 1;
        }
        common::moment(game);
    }
    finish(game);
    let state = game.state();
    (state["share"].as_i64().unwrap(), state["won"].as_i64().unwrap())
}
fn finish(game: &mut Player) {
    for _ in 0..8000 {
        if is_over(game) { return; }
        game.frame(0.02).unwrap();
        common::moment(game);
    }
    panic!("a tune has to end");
}

fn each_of<T: Send>(count: usize, each: impl Fn(usize) -> T + Sync) -> Vec<T> {
    let each = &each;
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..4).map(|n| scope.spawn(move || (n..count).step_by(4).map(|i| (i, each(i))).collect::<Vec<_>>())).collect();
        let mut all: Vec<_> = runs.into_iter().flat_map(|run| run.join().unwrap()).collect();
        all.sort_by_key(|(i, _)| *i);
        all.into_iter().map(|(_, went)| went).collect()
    })
}

#[test]
fn every_tune_goes_well_for_human_hands_and_badly_for_tapping_at_anything() {
    let went = each_of(36, |i| {
        let (tune, speed) = (i as i64 / 3 + 1, i as i64 % 3);
        let drops = at_tune(tune, speed, 0.0).state()["drops"].as_array().unwrap().len();
        // A practiced hand, about 30 milliseconds off, and a new one, 60 off, that misses one in ten
        let good = play(&mut at_tune(tune, speed, 0.0), 0.03, 0.0, 0.02, i as u64 + 1);
        let new = play(&mut at_tune(tune, speed, 0.0), 0.06, 0.0, 0.1, i as u64 + 1);
        // Taps on the right goos, but at no time in particular
        let careless = play(&mut at_tune(tune, speed, 0.0), 0.5, 0.0, 0.0, i as u64 + 1);
        (tune, speed, drops, good, new, careless)
    });
    for line in &went { println!("{line:?}"); }
    for (tune, speed, drops, good, new, careless) in went {
        let name = format!("tune {tune} at speed {speed}");
        assert!(drops >= 24, "{name} has only {drops} drops");
        assert_eq!(good.1, 3, "{name} went {}% for a practiced hand", good.0);
        assert!(new.1 >= 2, "{name} went {}% for a new one", new.0);
        assert!(careless.0 < 50 && careless.1 == 1, "{name} went {}% without listening", careless.0);
    }
}

#[test]
fn faster_speeds_have_more_drops_and_no_goo_is_asked_too_much() {
    for tune in 1..=16 {
        let all: Vec<Vec<(f64, usize, i64, String)>> = (0..3).map(|speed| serde_json::from_value(at_tune(tune, speed, 0.0).state()["drops"].clone()).unwrap()).collect();
        let many: Vec<f64> = all.iter().map(|drops| drops.len() as f64 / drops[drops.len() - 1].0).collect();
        assert!(many[0] < many[1] && many[1] < many[2], "tune {tune}: {many:?} a second");
        for drops in &all {
            assert!(drops.windows(2).all(|pair| pair[0].0 <= pair[1].0));
            for lane in 0..3 {
                let own: Vec<f64> = drops.iter().filter(|d| d.1 == lane).map(|d| d.0).collect();
                assert!(own.len() * 12 > drops.len(), "tune {tune}: goo {lane} has only {} of {}", own.len(), drops.len());
                assert!(own.windows(2).all(|pair| pair[1] - pair[0] > 0.23), "tune {tune} asks goo {lane} twice at once");
            }
        }
    }
}

#[test]
fn the_music_is_handed_over_early_and_on_the_beat() {
    let mut game = at_tune(1, 1, 0.0);
    let (mut late, mut leads, mut clicks) = (0, Vec::new(), 0);
    let state = game.state();
    let zero = state["zero"].as_f64().unwrap();
    let first = state["drops"][0][0].as_f64().unwrap();
    while game.state()["time"].as_f64().unwrap() < zero + 6.0 {
        game.frame(0.03).unwrap();
        let Some(music) = game.status().unwrap().music else { continue };
        for note in music.notes {
            if note.at < music.now { late += 1; }
            match note.sound.as_str() { "plink" => leads.push(note.at - zero), "click" => clicks += 1, _ => {} }
        }
    }
    assert_eq!((late, clicks), (0, 4));
    assert!((leads[0] - first).abs() < 1e-3, "a drop lands as its note is heard: {} and {first}", leads[0]);
}

#[test]
fn who_hears_it_late_can_say_so() {
    // Two tenths late, as with some headphones: hopeless without the delay, and fine with it
    let without = play(&mut at_tune(1, 1, 0.0), 0.03, 0.2, 0.0, 1);
    let with = play(&mut at_tune(1, 1, 0.2), 0.03, 0.2, 0.0, 1);
    assert!(without.1 == 1 && with.1 == 3, "{without:?} and {with:?}");
    // Tapping along with the clicks finds it
    let mut game = open("goo-beat", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told() }));
    press_spot(&mut game, "delay");
    let (mut luck, mut beat) = (Luck(9), 1);
    let mut off = 0.0;
    while game.state()["told_delay"] == "" {
        assert!(beat < 40);
        game.frame(1.0 / 60.0).unwrap();
        let state = game.state();
        if state["time"].as_f64().unwrap() - state["zero"].as_f64().unwrap() >= f64::from(beat) * 0.75 + 0.2 + off {
            common::press(&mut game, 0.5, 0.7);
            beat += 1;
            off = luck.off() * 0.025;
        }
    }
    let delay = game.state()["delay"].as_f64().unwrap();
    assert!((delay - 0.2).abs() < 0.035, "it finds {delay}");
    press_spot(&mut game, "done");
    let mut again = open("goo-beat", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state()["delay"].as_f64().unwrap(), delay);
    press_spot(&mut again, "play");
    assert_eq!(again.state()["phase"], "play");
}

#[test]
fn two_fingers_tap_two_goos() {
    let mut game = at_tune(1, 2, 0.0);
    let drops: Vec<(f64, usize, i64, String)> = serde_json::from_value(game.state()["drops"].clone()).unwrap();
    let pair = drops.windows(2).find(|p| p[0].0 == p[1].0).expect("two at once");
    let zero = game.state()["zero"].as_f64().unwrap();
    while game.state()["time"].as_f64().unwrap() < zero + pair[0].0 { game.frame(1.0 / 60.0).unwrap(); }
    let x = |lane: usize| (lane as f32 + 0.5) / 3.0;
    game.touch(1, PointerPhase::Down, x(pair[0].1), 1.1).unwrap();
    game.touch(2, PointerPhase::Down, x(pair[1].1), 1.1).unwrap();
    game.frame(1.0 / 60.0).unwrap();
    game.touch(1, PointerPhase::Up, x(pair[0].1), 1.1).unwrap();
    game.touch(2, PointerPhase::Up, x(pair[1].1), 1.1).unwrap();
    let state = game.state();
    assert_eq!((state["sharp"].as_i64().unwrap(), &state["stray"]), (2, &json!(0)), "both land, and each counts once");
}

#[test]
fn a_rest_and_a_save_lose_nothing() {
    let mut game = at_tune(3, 1, 0.0);
    let start = game.state()["zero"].as_f64().unwrap();
    let first: (f64, usize, i64, String) = serde_json::from_value(game.state()["drops"][0].clone()).unwrap();
    while game.state()["time"].as_f64().unwrap() < start + first.0 { game.frame(1.0 / 60.0).unwrap(); }
    game.key(KEYS[first.1]).unwrap();
    assert_eq!(game.state()["sharp"], 1);
    for _ in 0..200 { game.frame(1.0 / 60.0).unwrap(); }
    press_spot(&mut game, "pause");
    let before = game.state();
    for _ in 0..200 { game.frame(1.0 / 60.0).unwrap(); }
    assert_eq!(game.state()["missed"], before["missed"], "nothing falls while it rests");
    let mut again = open("goo-beat", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    press_spot(&mut again, "pause");
    let state = again.state();
    assert_eq!((&state["paused"], &state["sharp"], &state["missed"]), (&json!(false), &json!(1), &before["missed"]));
    // Four clicks first, and it can be played to its end
    let wait = state["drops"][state["from"].as_u64().unwrap() as usize][0].as_f64().unwrap() + state["zero"].as_f64().unwrap() - state["time"].as_f64().unwrap();
    assert!(wait > 1.5, "there's time to get ready: {wait}");
    finish(&mut again);
    assert_eq!(again.state()["trek"]["reached"], 4);
}

#[test]
fn made_tunes_and_todays_are_played_too() {
    each_of(5, |i| {
        let mut game = if i == 0 {
            let mut game = open("goo-beat", 0, 5).unwrap();
            set(&mut game, json!({ "talk": [], "told": told(), "speed": 1, "trek": common::map_of(2, 0) }));
            press_spot(&mut game, "today");
            game
        } else { at_tune(12 + i as i64 * 4, 1, 0.0) };
        let went = play(&mut game, 0.03, 0.0, 0.02, i as u64 + 1);
        assert_eq!(went.1, 3, "made tune {i} went {}%", went.0);
        if i == 0 { assert_eq!(game.state()["diary"]["streak"], 1); }
    });
}

/// Whatever is pressed between the last drop and the end card, the win stays.
#[test]
fn no_press_after_the_last_drop_loses_the_win() {
    common::keeps_its_wins("goo-beat", || {
        play(&mut at_tune(1, 1, 0.0), 0.02, 0.0, 0.0, 1);
    });
}
