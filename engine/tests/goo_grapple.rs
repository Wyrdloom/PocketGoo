//! Goo Grapple: an unsteady hand swings through every stretch and cave, one that never looks falls far more, and nobody is
//! ever stuck.

mod common;
use common::{moment, open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

const FRAME: f32 = 0.025;

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn number(state: &Value, name: &str) -> f64 {
    state[name].as_f64().unwrap_or_else(|| panic!("{name} is {}", state[name]))
}
fn data() -> Value {
    serde_json::from_str(&common::read("goo-grapple", "game.json")).unwrap()
}
/// All that anybody would say has been said.
fn told() -> Value {
    data()["content"]["tale"].as_object().unwrap().keys().cloned().collect::<Vec<_>>().into()
}
/// A cave with its number, or today's with 0.
fn at_cave(cave: i64) -> Player {
    let mut game = open("goo-grapple", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(cave.max(1), 0) }));
    press_spot(&mut game, if cave == 0 { "today" } else { "play" });
    game.frame(FRAME).unwrap();
    assert_eq!(game.state()["trek"]["level"], cave);
    game
}
/// A cave of one stretch.
fn at_part(name: &str) -> Player {
    let mut data = data();
    data["content"]["caves"][0]["parts"] = json!([name]);
    let mut game = Player::new(&data.to_string(), &common::read("goo-grapple", "script.rhai"), 0, 5, "").unwrap();
    set(&mut game, json!({ "talk": [], "told": told() }));
    press_spot(&mut game, "play");
    game.frame(FRAME).unwrap();
    game
}
fn parts() -> Vec<String> {
    let only = std::env::var("PART").unwrap_or_default();
    data()["content"]["parts"].as_object().unwrap().keys().filter(|p| only.is_empty() || only.split(',').any(|o| o == *p)).cloned().collect()
}

/// Small numbers by chance, from -1 to 1, the same each time.
struct Luck(u64);
impl Luck {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 33) as f64 / (1u64 << 31) as f64) * 2.0 - 1.0
    }
}

#[derive(Clone, Copy, PartialEq, Debug)]
enum Hands {
    /// Watches the ring, and lets go on the way up, off by up to 12 degrees and a sixth of a second
    Careful,
    /// The same, but at one swing it lets go early, and at the next late, to go high or low for a note
    Curious,
    /// Holds and lets go at any time
    Careless,
}
struct Went {
    falls: i64,
    notes: i64,
    stars: i64,
    seconds: f64,
}

/// Whether it comes down on a ledge, going on as it does.
fn lands(state: &Value) -> bool {
    let ball = &state["ball"];
    let (mut x, mut y, vx, mut vy) = (number(ball, "x"), number(ball, "y"), number(ball, "vx"), number(ball, "vy"));
    let data = data();
    while y > 0.0 {
        x += vx * 0.03; y += vy * 0.03; vy -= 20.0 * 0.03;
        for part in state["parts"].as_array().unwrap() {
            let (from, wide) = (number(part, "x"), number(part, "w"));
            if x < from || x >= from + wide || !(0.4..12.3).contains(&(y - 0.4)) { continue; }
            if part["name"] == "end" { return y > 4.0; }
            let row = data["content"]["parts"][part["name"].as_str().unwrap()]["rows"][11 - (y - 0.4) as usize].as_str().unwrap();
            match row.as_bytes()[(x - from) as usize] { b'=' | b'b' => return true, b'#' | b't' => return false, _ => {} }
        }
    }
    false
}

/// Whether a ball of thorns would be in the way, going on as it does for a moment.
fn meets(state: &Value) -> bool {
    let ball = &state["ball"];
    let (x, y, vx, vy, now) = (number(ball, "x"), number(ball, "y"), number(ball, "vx"), number(ball, "vy"), number(state, "time"));
    (1..25).map(|n| n as f64 * 0.03).any(|t| state["balls"].as_array().unwrap().iter().any(|b| {
        let b: Vec<f64> = b.as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect();
        let angle = b[3].to_radians() * ((now + t) / b[4] * std::f64::consts::TAU).sin();
        (b[0] + angle.sin() * b[2] - x - vx * t).hypot(b[1] - angle.cos() * b[2] - y - vy * t + 10.0 * t * t) < 1.25
    }))
}

/// Plays on until the cave is done, or gives up after so many seconds.
fn swing(game: &mut Player, hands: Hands, seed: u64, most: f64) -> Option<Went> {
    let mut luck = Luck(seed * 7717 + 3);
    let level = game.state()["trek"]["level"].clone();
    let (mut seconds, mut down) = (0.0, false);
    let (mut wait, mut turn, mut falls, mut notes) = (0.2, 45.0, 0, 0);
    let mut held_for = 0.0;
    let show = std::env::var("SHOW").is_ok();
    while seconds < most {
        let state = game.state();
        if state["trek"]["screen"] == "end" || state["trek"]["level"] != level {
            let stars = if state["trek"]["screen"] == "end" { state["won"].as_i64().unwrap() } else { 0 };
            return Some(Went { falls, notes, stars, seconds });
        }
        if show && state["falls"].as_i64().unwrap() > falls { println!("  fell {:.1} {:.1} from bud {} at {seconds:.1}", number(&state["ball"], "x"), number(&state["ball"], "y"), state["last"]); }
        (falls, notes) = (state["falls"].as_i64().unwrap(), state["notes"].as_i64().unwrap());
        let ball = &state["ball"];
        if std::env::var("TRACE").is_ok() { println!("    {seconds:.2} {:.1} {:.1} v {:.1} {:.1} aim {} arm {} held {}", number(ball, "x"), number(ball, "y"), number(ball, "vx"), number(ball, "vy"), state["aim"], state["arm"], ball["held"]); }
        if state["phase"] == "back" && down { game.pointer(PointerPhase::Up, 0.5, 1.2).unwrap(); down = false; }
        let hold = match hands {
            Hands::Careless => { wait -= FRAME as f64; let change = wait <= 0.0; if change { wait = 0.55 + luck.next() * 0.45; } down != change }
            Hands::Careful | Hands::Curious if down => {
                let arm = &state["arm"];
                if arm.is_null() { false } else {
                    let bud = &state["buds"][arm["bud"].as_u64().unwrap() as usize];
                    let part = 0.5 - 0.5 * (number(&state, "time") * std::f64::consts::TAU / bud[6].as_f64().unwrap()).cos();
                    let (dx, dy) = (number(ball, "x") - bud[1].as_f64().unwrap() - bud[4].as_f64().unwrap() * part, bud[2].as_f64().unwrap() + bud[5].as_f64().unwrap() * part - number(ball, "y"));
                    let up = dx.atan2(dy).to_degrees();
                    turn -= FRAME as f64 * 2.5;
                    if held_for < 5.0 && meets(&state) { held_for += FRAME as f64; true } else {
                    !(up > turn && number(ball, "vx") > 0.0 && number(ball, "vy") > 0.0) }
                }
            }
            Hands::Careful | Hands::Curious => {
                // Back to the one it came from only when it's going to miss the ledge
                let again = !state["aim"].is_null() && state["last"] == state["aim"].to_string();
                if again && lands(&state) { false }
                else if state["aim"].is_null() && !(number(&state, "lost") > 0.8) { wait = 0.1 + luck.next() * 0.07; false } else { wait -= FRAME as f64; wait <= 0.0 }
            }
        };
        if hold != down && state["phase"] == "play" {
            down = hold;
            game.pointer(if hold { PointerPhase::Down } else { PointerPhase::Up }, 0.5, 1.2).unwrap();
            moment(game);
            if show { println!("  {} {:.2}s at {:.1} {:.1} v {:.1} {:.1} aim {}", if hold { "hold" } else { "  go" }, seconds, number(ball, "x"), number(ball, "y"), number(ball, "vx"), number(ball, "vy"), state["aim"]); }
            held_for = 0.0;
            if hold { turn = if hands == Hands::Curious { 45.0 + luck.next() * 35.0 } else { 42.0 + luck.next() * 12.0 }; } else if hands != Hands::Careless { wait = 0.1 + luck.next() * 0.07; }
        }
        game.frame(FRAME).unwrap();
        moment(game);
        seconds += FRAME as f64;
    }
    if show { println!("  gave up at {}", game.state()["ball"]); }
    None
}

fn all<T: Sync>(list: &[T], each: impl Fn(&T) -> String + Sync) -> Vec<String> {
    let each = &each;
    std::thread::scope(|scope| {
        let runs: Vec<_> = (0..3).map(|n| scope.spawn(move || (n..list.len()).step_by(3).map(|i| (i, each(&list[i]))).collect::<Vec<_>>())).collect();
        let mut out: Vec<(usize, String)> = runs.into_iter().flat_map(|run| run.join().unwrap()).collect();
        out.sort();
        out.into_iter().map(|(_, s)| s).collect()
    })
}

#[test]
#[ignore = "It only prints how each stretch goes"]
fn how_each_stretch_goes() {
    for line in all(&parts(), |name| {
        let (mut line, show) = (format!("{name}:"), std::env::var("SHOW").is_ok());
        for (hands, seeds) in [(Hands::Careful, 6), (Hands::Careless, 3)] {
            line += " |";
            for seed in 1..=seeds {
                if show && std::env::var("SEED").is_ok_and(|s| s != format!("{hands:?}{seed}")) { continue; }
                line += &swing(&mut at_part(name), hands, seed, if show { 12.0 } else { 60.0 }).map_or(" never".into(), |w| format!(" {}f{}n{:.0}s", w.falls, w.notes, w.seconds));
            }
        }
        line
    }) { println!("{line}"); }
}

#[test]
#[ignore = "It only prints how often each note is found"]
fn how_each_note_is_found() {
    for line in all(&parts(), |name| {
        let went: Vec<_> = (1..=30).filter_map(|seed| swing(&mut at_part(name), Hands::Curious, seed, 14.0)).collect();
        format!("{name}: {} of {} with its note, {} of them with one fall at most", went.iter().filter(|w| w.notes == 1).count(), went.len(), went.iter().filter(|w| w.notes == 1 && w.falls < 2).count())
    }) { println!("{line}"); }
}

#[test]
#[ignore = "It only prints how each cave goes, and some of the deep"]
fn how_each_cave_goes() {
    let only = std::env::var("CAVE").ok().and_then(|c| c.parse().ok());
    let caves: Vec<i64> = only.map_or_else(|| (0..=20).chain([21, 22, 25, 30, 45]).collect(), |c| vec![c]);
    for line in all(&caves, |&cave| {
        let mut line = format!("k{cave}:");
        for hands in [Hands::Careful, Hands::Careless] {
            line += " |";
            for seed in 1..=3 { line += &swing(&mut at_cave(cave), hands, seed, 120.0).map_or(" never".into(), |w| format!(" {}f{}n{}*{:.0}s", w.falls, w.notes, w.stars, w.seconds)); }
        }
        line
    }) { println!("{line}"); }
}

#[test]
fn an_unsteady_hand_gets_through_every_stretch_and_a_careless_one_falls_far_more() {
    let went = all(&parts(), |name| {
        let falls: Vec<i64> = [Hands::Careful, Hands::Careless].map(|hands| match swing(&mut at_part(name), hands, 1, 40.0) {
            Some(went) => went.falls,
            // (One that gives up counts for five falls)
            None if hands == Hands::Careless => 5,
            None => panic!("{name} can't be done"),
        }).to_vec();
        assert!(falls[0] < 4, "{name} is too hard: {} falls", falls[0]);
        format!("{} {}", falls[0], falls[1])
    });
    let sum = |n: usize| went.iter().map(|w| w.split(' ').nth(n).unwrap().parse::<i64>().unwrap()).sum::<i64>();
    assert!(sum(0) * 2 <= went.len() as i64, "watching the ring, it fell {} times", sum(0));
    assert!(sum(1) > (sum(0) + 1) * 5, "without looking it fell only {} times, and {} with", sum(1), sum(0));
}

#[test]
fn every_note_can_be_had_with_one_fall_at_most() {
    all(&parts(), |name| {
        assert!((1..=60).any(|seed| swing(&mut at_part(name), Hands::Curious, seed, 12.0).is_some_and(|w| w.notes == 1 && w.falls < 2)), "nobody finds the note in {name}");
        String::new()
    });
}

#[test]
fn caves_todays_and_the_deep_after_them_go_on_to_the_end() {
    all(&[1, 5, 10, 15, 20, 0], |&cave| {
        let mut game = at_cave(cave);
        let went = swing(&mut game, Hands::Careful, 2, 90.0).unwrap_or_else(|| panic!("cave {cave} can't be done"));
        let state = game.state();
        assert_eq!(state["trek"]["screen"], "end");
        assert_eq!(went.stars, 1 + (state["notes"] == state["of"]) as i64 + (went.falls <= 1) as i64);
        if cave > 0 {
            assert_eq!((&state["trek"]["reached"], &state["trek"]["stars"][cave as usize - 1]), (&json!(cave + 1), &json!(went.stars)));
        } else {
            assert_eq!((&state["diary"]["streak"], &state["parts"]), (&json!(1), &{ let mut again = at_cave(0).state()["parts"].clone(); for (a, b) in again.as_array_mut().unwrap().iter_mut().zip(state["parts"].as_array().unwrap()) { a["got"] = b["got"].clone(); } again }));
        }
        String::new()
    });
    // The deep has no end card: the next stretch begins where the last one ended
    let (mut game, mut far) = (at_cave(21), 0.0);
    for deep in 21..24 {
        swing(&mut game, Hands::Careful, 1, 90.0).unwrap_or_else(|| panic!("the deep can't be done at {deep}"));
        let state = game.state();
        assert_eq!((&state["trek"]["level"], &state["trek"]["screen"], &state["trek"]["reached"]), (&json!(deep + 1), &json!("play"), &json!(deep + 1)));
        assert!(number(&state, "far") > far + 60.0, "it's no further than before");
        far = number(&state, "far");
        assert!(number(&state, "best") >= far - 1.0);
    }
}

/// Puts the goo in the air at a place, moving so fast.
fn fling(game: &mut Player, x: f64, y: f64, vx: f64, vy: f64) {
    let mut ball = game.state()["ball"].clone();
    for (name, value) in [("x", x), ("y", y), ("vx", vx), ("vy", vy)] { ball[name] = value.into(); }
    ball["held"] = Value::Null;
    ball["rest"] = false.into();
    set(game, json!({ "ball": ball }));
}

#[test]
fn a_fall_goes_back_to_the_last_lantern_with_every_note_and_saves_reopen() {
    let mut game = at_cave(2);
    let state = game.state();
    let (second, note) = (number(&state["parts"][1], "x"), state["song"][0].clone());
    fling(&mut game, note[0].as_f64().unwrap(), note[1].as_f64().unwrap(), 0.0, 0.0);
    game.frame(FRAME).unwrap();
    assert_eq!(game.state()["notes"], 1);
    fling(&mut game, second + 1.5, 6.0, 1.0, 0.0);
    for _ in 0..40 { game.frame(FRAME).unwrap(); }
    assert_eq!(game.state()["lamp"], 1);
    fling(&mut game, second + 7.0, 3.0, 0.0, -5.0);
    for _ in 0..80 { game.frame(FRAME).unwrap(); }
    let state = game.state();
    assert_eq!((&state["phase"], &state["lamp"], &state["falls"], &state["notes"]), (&json!("play"), &json!(1), &json!(1), &json!(1)));
    assert!((number(&state["ball"], "x") - second - 2.2).abs() < 0.3 && number(&state["ball"], "y") > 4.0, "it stands by the lit lantern: {}", state["ball"]);

    let mut again = open("goo-grapple", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    again.frame(FRAME).unwrap();
    let now = again.state();
    assert_eq!((&now["lamp"], &now["falls"], &now["notes"], &now["trek"]["level"]), (&json!(1), &json!(1), &json!(1), &json!(2)));
    assert!(swing(&mut again, Hands::Careful, 1, 60.0).is_some(), "it can be played on from there");
}

#[test]
fn a_swing_saved_with_a_finger_down_lets_go_when_its_reopened() {
    let mut game = at_cave(1);
    game.pointer(PointerPhase::Down, 0.5, 1.2).unwrap();
    for _ in 0..20 { game.frame(FRAME).unwrap(); }
    assert!(game.state()["arm"].is_object());
    let mut again = open("goo-grapple", 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    for _ in 0..4 { again.frame(FRAME).unwrap(); }
    assert_eq!((&again.state()["arm"], &again.state()["holding"]), (&Value::Null, &json!(false)));
}

#[test]
fn space_swings_too_and_crystals_snap_and_grow_back() {
    let mut game = at_part("c1");
    game.key(" ").unwrap();
    let hold = |game: &mut Player, seconds: f32| for _ in 0..(seconds / FRAME) as usize { game.frame(FRAME).unwrap(); };
    hold(&mut game, 1.5);
    assert_eq!(game.state()["buds"][game.state()["arm"]["bud"].as_u64().unwrap() as usize][0], "crystal");
    for _ in 0..60 { if game.state()["arm"].is_null() { break; } hold(&mut game, 0.05); }
    assert_eq!(game.state()["snapped"].as_array().unwrap().len(), 1);
    game.key_up(" ");
    hold(&mut game, 3.5);
    assert_eq!(game.state()["snapped"], json!([]));

    let mut game = at_part("a1");
    game.key(" ").unwrap();
    hold(&mut game, 0.5);
    assert!(game.state()["arm"].is_object());
    game.key_up(" ");
    hold(&mut game, 0.05);
    assert!(game.state()["arm"].is_null());
}

#[test]
fn nobody_is_stuck_on_a_ledge_or_a_mushroom() {
    // From anywhere on any ledge there's something to grab, or a tap hops on
    all(&parts(), |name| {
        let rows = data()["content"]["parts"][name]["rows"].clone();
        for (row, line) in rows.as_array().unwrap().iter().enumerate() {
            for (col, _) in line.as_str().unwrap().bytes().enumerate().filter(|(_, l)| *l == b'=' || *l == b'b') {
                let mut game = at_part(name);
                fling(&mut game, col as f64 + 0.5, 12.0 - row as f64 + 0.8, 0.0, 0.0);
                for _ in 0..30 { game.frame(FRAME).unwrap(); }
                let from = number(&game.state()["ball"], "x");
                game.pointer(PointerPhase::Down, 0.5, 1.2).unwrap();
                for _ in 0..12 { game.frame(FRAME).unwrap(); }
                let state = game.state();
                assert!(state["arm"].is_object() || (number(&state["ball"], "x") - from).abs() > 0.3 || state["phase"] != "play", "{name}: nothing can be done at {col}, {row}: {}", state["ball"]);
            }
        }
        String::new()
    });
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins_from("goo-grapple", |state| state["arm"].is_null() && number(&state["ball"], "x") > number(&state["parts"][2], "x") - 0.2, || {
        swing(&mut at_cave(1), Hands::Careful, 1, 60.0).unwrap();
    });
}
