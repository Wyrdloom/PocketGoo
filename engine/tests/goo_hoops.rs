//! Goo Hoops: a hand that's a little off finishes every show, tossing without a look does far worse, and shows are saved.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn told() -> Value {
    json!(["start", "page1", "page2", "page3", "end"])
}
fn at_show(show: i64) -> Player {
    let mut game = open("goo-hoops", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(show, 0) }));
    press_spot(&mut game, "play");
    tick(&mut game);
    game
}
fn tick(game: &mut Player) {
    game.frame(0.02).unwrap();
    common::moment(game);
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
    /// Knows a good toss, and is off by up to 1.2 degrees, 2% of the strength, and 0.08 seconds
    Steady,
    /// Off by twice as much
    Ordinary,
    /// Tosses somewhere ahead
    Careless,
}

/// Tosses until the show is over, or gives up after so many. How many tosses it took, and the stars.
fn play(game: &mut Player, hands: Hands, seed: u64, most: i64) -> Option<(i64, i64)> {
    let mut luck = Luck(seed * 7717 + 3);
    let mut waited = 0;
    loop {
        let state = game.state();
        let tosses = state["tosses"].as_i64().unwrap();
        if state["trek"]["screen"] == "end" { return Some((tosses, state["won"].as_i64().unwrap())); }
        if state["phase"] == "aim" {
            if tosses >= most { return None; }
            if hands == Hands::Careless {
                set(game, json!({ "yaw": luck.next() * 0.4, "power": 0.5 + luck.next() * 0.4, "spin": 0, "keys": true }));
                game.key(" ").unwrap();
            } else if state["tip"].is_null() {
                if state["think"].is_null() { game.key("h").unwrap(); waited += 1; }
                if waited > 25 { return None; }
            } else {
                waited = 0;
                let off = if hands == Hands::Steady { 1.0 } else { 2.0 };
                let tip = &state["tip"];
                let one = |name: &str| tip[name].as_f64().unwrap();
                let when = one("at") + luck.next() * 0.08 * off;
                while game.state()["time"].as_f64().unwrap() < when { tick(game); }
                set(game, json!({ "yaw": one("yaw") + luck.next() * 0.021 * off, "power": (one("power") + luck.next() * 0.02 * off).clamp(0.0, 1.0), "spin": tip["spin"], "keys": true }));
                game.key(" ").unwrap();
            }
        }
        tick(game);
    }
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
fn every_show_can_be_done_and_careless_tosses_do_far_worse() {
    let went = each_of(24, |i| {
        let show = i as i64 + 1;
        let steady = play(&mut at_show(show), Hands::Steady, show as u64, 30);
        let ordinary = play(&mut at_show(show), Hands::Ordinary, show as u64, 40);
        let careless = play(&mut at_show(show), Hands::Careless, show as u64, 25).map_or(25, |went| went.0);
        (show, steady, ordinary, careless)
    });
    for line in &went { println!("{line:?}"); }
    assert!(went.iter().all(|w| w.1.is_some() && w.2.is_some()), "some shows can't be done");
    let best = went.iter().filter(|w| w.1.unwrap().1 == 3).count();
    assert!(best >= 18, "a steady hand gets three stars in only {best}");
    let ordinary: i64 = went.iter().map(|w| w.2.unwrap().0).sum();
    let careless: i64 = went.iter().map(|w| w.3).sum();
    assert!(careless > ordinary * 3, "careless took {careless}, and an ordinary hand {ordinary}");
}

#[test]
fn made_shows_and_todays_can_be_done() {
    let went = each_of(5, |i| {
        let mut game = if i == 0 {
            let mut game = open("goo-hoops", 0, 5).unwrap();
            set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(2, 0) }));
            press_spot(&mut game, "today");
            tick(&mut game);
            game
        } else { at_show(24 + i as i64 * 3) };
        let went = play(&mut game, Hands::Steady, i as u64 + 1, 30);
        if i == 0 {
            assert_eq!(game.state()["diary"]["streak"], 1);
            // The main button of today's card is Map, and so is Space
            game.key(" ").unwrap();
            assert_eq!(game.state()["trek"]["screen"], "map");
        }
        went
    });
    assert!(went.iter().all(Option::is_some), "{went:?}");
}

#[test]
fn a_slide_aims_and_its_curve_spins() {
    let mut game = at_show(1);
    // A tap is no toss
    common::press(&mut game, 0.5, 0.9);
    assert_eq!(game.state()["tosses"], 0);
    let toss = |path: &[(f32, f32)]| {
        let mut game = at_show(1);
        let mut pull = vec![json!("pull")];
        for (x, y) in path { pull.extend([json!(x), json!(y)]); }
        game.act(&Value::Array(pull)).unwrap();
        let state = game.state();
        assert_eq!(state["tosses"], 1);
        let one = |name: &str| state["ball"][name].as_f64().unwrap();
        (one("vx"), one("vy"), one("curve"))
    };
    let straight = toss(&[(0.5, 1.2), (0.5, 1.0), (0.5, 0.8)]);
    assert!(straight.0.abs() < 0.01 && straight.2 == 0.0, "{straight:?}");
    assert!(toss(&[(0.5, 1.2), (0.5, 0.9), (0.5, 0.65)]).1 > straight.1 + 0.5, "a longer slide goes harder");
    assert!(toss(&[(0.5, 1.2), (0.58, 1.0), (0.66, 0.8)]).0 > 1.0, "and one to the right goes there");
    // Out to the left and back again bends to the right
    assert!(toss(&[(0.5, 1.2), (0.42, 1.0), (0.5, 0.8)]).2 > 1.0);
    assert!(toss(&[(0.5, 1.2), (0.58, 1.0), (0.5, 0.8)]).2 < -1.0);
}

#[test]
fn lit_hoops_and_tosses_are_saved() {
    let mut game = at_show(6);
    let mut luck = 0;
    while !game.state()["lit"].as_array().unwrap().iter().any(|l| l == 1) {
        luck += 1;
        assert!(luck < 4000);
        let state = game.state();
        if state["phase"] == "aim" {
            if !state["tip"].is_null() && state["time"].as_f64() >= state["tip"]["at"].as_f64() { game.key(" ").unwrap(); }
            else if state["tip"].is_null() && state["think"].is_null() { game.key("h").unwrap(); }
        }
        tick(&mut game);
    }
    let (state, saved) = (game.state(), game.save());
    let mut again = open("goo-hoops", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    tick(&mut again);
    assert_eq!((&again.state()["lit"], &again.state()["tosses"], &again.state()["trek"]["level"]), (&state["lit"], &state["tosses"], &json!(6)));
    assert!(play(&mut again, Hands::Steady, 3, 30).is_some(), "and the show goes on");
}

#[test]
fn two_take_turns_and_the_better_one_wins() {
    let mut game = open("goo-hoops", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told() }));
    press_spot(&mut game, "two");
    tick(&mut game);
    let mut turns = Vec::new();
    for _ in 0..40000 {
        let state = game.state();
        if state["trek"]["screen"] == "duel" { break; }
        if state["phase"] == "aim" {
            let turn = state["turn"].as_i64().unwrap();
            // Blue aims, and Red tosses straight up the side
            if turn == 2 {
                set(&mut game, json!({ "yaw": 0.7, "power": 0.0, "spin": 0, "keys": true }));
                turns.push(turn);
                game.key("2: ").unwrap();
            } else if state["tip"].is_null() {
                if state["think"].is_null() { game.key("h").unwrap(); }
            } else if state["time"].as_f64() >= state["tip"]["at"].as_f64() {
                turns.push(turn);
                game.key(" ").unwrap();
            }
        }
        tick(&mut game);
    }
    assert_eq!(turns, [1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2]);
    let state = game.state();
    assert_eq!(state["trek"]["screen"], "duel");
    assert!(state["points"][0].as_i64().unwrap() >= 4 && state["points"][1] == 0, "{}", state["points"]);
    press_spot(&mut game, "two");
    assert_eq!(game.state()["points"], json!([0, 0]));
}

/// Whatever is pressed between the last toss and the end card, the win stays.
#[test]
fn no_press_after_the_last_toss_loses_the_win() {
    common::keeps_its_wins("goo-hoops", || {
        play(&mut at_show(1), Hands::Steady, 1, 30).unwrap();
    });
}

/// The game with some of its data changed, and one try for each show, on its map.
fn with_seeds(list: &str, k: usize, seed: Option<u64>) -> Player {
    let read = |name: &str| common::read("goo-hoops", name);
    let mut data: Value = serde_json::from_str(&read("game.json")).unwrap();
    data["recipe"]["tries"] = json!(1);
    if let Some(seed) = seed { data["content"][list][k] = json!(seed); }
    let mut game = Player::new(&data.to_string(), &read("script.rhai"), 0, 5, "").unwrap();
    let day = if list == "days" { k as i64 } else { 0 };
    game.set_today(day);
    set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(if list == "days" { 2 } else { 25 + k as i64 }, 0) }));
    game
}
/// Opens a made show, and says how long that took, or nothing when it isn't made at the first try.
fn opened(list: &str, k: usize, seed: Option<u64>) -> Option<std::time::Duration> {
    let mut game = with_seeds(list, k, seed);
    let id = if list == "days" { "today" } else { "play" };
    let (x, y) = game.spots().iter().find(|spot| spot.id == id).unwrap().middle();
    game.pointer(PointerPhase::Down, x, y).unwrap();
    let began = common::worked();
    let went = game.pointer(PointerPhase::Up, x, y);
    let took = common::worked() - began;
    // (When it can't be made, an old show takes its place, which has a name)
    (went.is_ok() && game.state()["trek"]["screen"] == "play" && game.state()["version"] != 1 && !by_hand(&game)).then_some(took)
}
fn by_hand(game: &Player) -> bool {
    let data: Value = serde_json::from_str(&common::read("goo-hoops", "game.json")).unwrap();
    let state = game.state();
    let all: Vec<&Value> = state["hoops"].as_array().unwrap().iter().chain(state["things"].as_array().unwrap()).collect();
    data["content"]["shows"].as_array().unwrap().iter().any(|show| {
        let things = show["things"].as_array().unwrap();
        things.len() == all.len() && things.iter().all(|thing| all.iter().any(|other| same(thing, other)))
    })
}
fn same(a: &Value, b: &Value) -> bool {
    match (a, b) {
        (Value::Array(a), Value::Array(b)) => a.len() == b.len() && a.iter().zip(b).all(|(a, b)| same(a, b)),
        (Value::Number(a), Value::Number(b)) => (a.as_f64().unwrap() - b.as_f64().unwrap()).abs() < 1e-9,
        (a, b) => a == b,
    }
}
fn seeds(list: &str) -> usize {
    let data: Value = serde_json::from_str(&common::read("goo-hoops", "game.json")).unwrap();
    data["content"][list].as_array().unwrap().len()
}

/// Each made show, and each day's, is there at the first try, and `make` only gives a show with a good toss for every hoop.
/// It looks at every tenth, and `find_seeds` has looked at all.
#[test]
fn made_shows_work_at_the_first_try() {
    for list in ["encores", "days"] {
        let bad: Vec<usize> = each_of(seeds(list) / 10, |i| opened(list, i * 10, None).is_none().then_some(i * 10)).into_iter().flatten().collect();
        assert!(bad.is_empty(), "{list} {bad:?} take more than one try: run find_seeds");
    }
}

#[test]
#[ignore = "It opens every made show there is and prints how long they take: run it after changing how shows are made"]
fn hundreds_of_shows_can_be_made() {
    for list in ["encores", "days"] {
        let mut took: Vec<_> = (0..seeds(list)).map(|k| (opened(list, k, None).unwrap_or_else(|| panic!("{list} {k} takes more than one try")), k)).collect();
        took.sort();
        println!("{list}: {:?} on average, the slowest {:?}", took.iter().map(|t| t.0).sum::<std::time::Duration>() / took.len() as u32, &took[took.len() - 5..]);
    }
}

/// Finds a seed for each made show and each day that works at the first try, and quickly.
#[test]
#[ignore = "It finds the seeds in game.json: run it after changing how shows are made or how a goo flies"]
fn find_seeds() {
    for list in ["encores", "days"] {
        let found = each_of(seeds(list), |k| {
            // (Each day begins somewhere else, or every day would be the same show)
            let from = if list == "days" { 1 + k as u64 * 1000 } else { 1 };
            let seed = (from..from + 1000).find(|seed| opened(list, k, Some(*seed)).is_some_and(|took| took.as_millis() < 45)).unwrap_or_else(|| panic!("{list} {k} has none"));
            println!("{list} {k}: {seed}");
            seed
        });
        println!("SEEDS {list} {}", json!(found));
    }
}

#[test]
fn a_demo_plays_by_itself() {
    let mut game = open("goo-hoops", 0, 3).unwrap();
    // The player would open show 6 next, which the tour starts with
    game.act(&json!(["set", { "trek": common::map_of(6, 0) }])).unwrap();
    game.set_demo(true);
    let (mut won, mut shows, mut seconds) = (Vec::new(), Vec::new(), 0.0_f64);
    let [mut bulb, mut curve, mut double, mut duel, mut story] = [false; 5];
    let (mut tosses, mut misses, mut flying, mut aimed, mut shortest) = (0, 0, false, 0.0_f64, f64::MAX);
    // To the second encore, past every show of the tour
    while !won.contains(&26) {
        game.frame(0.02).unwrap();
        seconds += 0.02;
        assert!(seconds < 900.0, "it got no further than {won:?} {}", game.state());
        // (Nothing pressed reaches it)
        assert!(!game.pointer(PointerPhase::Down, 0.5, 0.95).unwrap());
        assert!(!game.key("m").unwrap());
        let state = game.state();
        let screen = state["trek"]["screen"].as_str().unwrap().to_string();
        let level = state["trek"]["level"].as_i64().unwrap();
        assert!(screen != "play" || state["players"] == 2 || (level != 0 && level != 6), "it showed today's show, or the player's next: {level}");
        story |= state["talk"].as_array().is_some_and(|talk| !talk.is_empty());
        bulb |= !state["tip"].is_null();
        duel |= screen == "duel";
        if screen == "play" && state["players"] == 1 && !shows.contains(&level) { shows.push(level); }
        if screen == "end" && !won.contains(&level) { won.push(level); println!("{level} in {} tosses, at {seconds:.0}s", state["tosses"]); }
        let flies = screen == "play" && state["phase"] == "fly";
        if screen == "play" && state["phase"] == "aim" && !state["dm"]["plan"].is_null() { aimed += 0.02; }
        if flies && !flying {
            tosses += 1;
            curve |= state["ball"]["curve"].as_f64().unwrap() != 0.0;
            if aimed > 0.0 { shortest = shortest.min(aimed); }
            aimed = 0.0;
        }
        if flying && !flies { misses += i32::from(state["through"] == 0); }
        double |= state["through"].as_i64().unwrap() > 1;
        flying = flies;
    }
    println!("{tosses} tosses, {misses} missed, {seconds:.0}s, shortest aim {shortest:.2}s");
    for level in [7, 4, 8, 10, 12, 13, 14, 16, 17, 23, 19, 24, 25, 26] {
        assert!(shows.contains(&level) && won.contains(&level), "show {level} wasn't won: {won:?}");
    }
    assert!(bulb && curve && double && duel && story, "bulb {bulb}, curve {curve}, double {double}, two players {duel}, story {story}");
    assert!(misses * 8 < tosses, "{misses} of {tosses} missed");
    assert!(shortest > 0.9, "an aim showed for only {shortest}s");
}
