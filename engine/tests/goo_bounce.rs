//! Goo Bounce: every night can be done by a hand that's a little off, nets at random do far worse, and made nights work too.

mod common;
use common::{open, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn told() -> Value {
    json!(["start", "page1", "page2", "page3", "end"])
}
fn at_night(night: i64) -> Player {
    let mut game = open("goo-bounce", 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(night, 0) }));
    press_spot(&mut game, "play");
    game.frame(0.02).unwrap();
    game
}

/// Finds nets for the nights made by hand, for their `answer`. It's only here, since it takes far too long for a game.
const SOLVE: &str = r#"
// One goo after another, a few of the best ways so far are followed at a time: one way each time this is called
fn solve_on(wide) {
    if this.sv == () { this.sv = #{ t: 0, step: 0, ways: [#{ nets: [], far: 0.0, home: 0 }], next: [], w: 0 }; }
    let night = this.night; let sv = this.sv; let t = sv.t * 0.5;
    if sv.w >= sv.ways.len() {
        let next = sv.next;
        next.sort(|a, b| if a.home != b.home { b.home - a.home } else if a.far < b.far { -1 } else if a.far > b.far { 1 } else { 0 });
        sv.ways = if next.len() > wide { next.extract(0, wide) } else { next };
        sv.next = []; sv.w = 0; sv.step += 1;
        if sv.ways.len() == 0 || sv.step > night.nets + night.goos.len() {
            sv.t += 1; sv.step = 0; sv.ways = [#{ nets: [], far: 0.0, home: 0 }];
            if sv.t > 7 { this.found = false; }
        }
        this.sv = sv; return;
    }
    let way = sv.ways[sv.w]; sv.w += 1;
    let i = way.home;
    let r = trial(night, way.nets, i, t);
    if r.bed {
        way.home += 1; way.far = 0.0;
        if way.home == night.goos.len() { if all_home(night, way.nets, t) && steady(night, way.nets, t, 10) >= 5 { this.found = #{ answer: way.nets, at: t, lights: lights_on(night, way.nets, t) }; } }
        else { sv.next.push(way); }
    } else if way.nets.len() < night.nets {
        let bed = night.beds[i]; let k = 5;
        while k < r.points.len() {
            let at = r.points[k]; k += 4; if at[1] > 9.8 { continue; }
            for angle in [-48, -36, -24, -12, 0, 12, 24, 36, 48] { for long in [1.4, 2.1, 3.0] {
                let n = tidy(net_from(at, angle, long));
                if !is_free(night, n) { continue; }
                let nets = way.nets; nets.push(n);
                let q = trial(night, nets, i, t);
                if q.points.len() < k - 2 { continue; }
                let far = 99.0;
                if q.bed { far = -5.0; } else { for p in q.points { let d = distance(p[0], p[1], bed[0], bed[1] + 0.8) + max(bed[1] + 1.0 - p[1], 0.0) * 0.5; if d < far { far = d; } } }
                if q.bed || random(3) > 0 { sv.next.push(#{ nets: nets, far: far + random() * 0.8, home: i }); }
            } }
        }
    }
    this.sv = sv;
}
"#;

#[test]
#[ignore = "It finds the answers of the nights made by hand, for game.json"]
fn find_answers() {
    let only = std::env::var("NIGHT").unwrap_or_default();
    let data = common::read("goo-bounce", "game.json");
    let script = common::read("goo-bounce", "script.rhai").replace("\"m\" => {", "\"z\" => { this.solve_on(10); return true; }\n\"m\" => {") + SOLVE;
    let names: Vec<String> = serde_json::from_str::<Value>(&data).unwrap()["content"]["nights"].as_array().unwrap().iter().map(|n| n["name"].as_str().unwrap().into()).collect();
    let list: Vec<(i64, String)> = names.into_iter().enumerate().map(|(i, n)| (i as i64 + 1, n)).filter(|(i, _)| only.is_empty() || only.split(',').any(|o| o == i.to_string())).collect();
    std::thread::scope(|scope| {
        for n in 0..4 {
            let (list, data, script) = (&list, &data, &script);
            scope.spawn(move || for (i, name) in list.iter().skip(n).step_by(4) {
                let mut game = Player::new(data, script, 0, 5, "").unwrap();
                set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(*i, 0) }));
                press_spot(&mut game, "play");
                while game.state()["found"].is_null() { game.key("z").unwrap(); }
                println!("FOUND {}", json!([name, game.state()["found"]]));
            });
        }
    });
}

/// Small numbers by chance, from -1 to 1, the same each time.
struct Luck(u64);
impl Luck {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 33) as f64 / (1u64 << 31) as f64) * 2.0 - 1.0
    }
}

/// Where a place in the room is on the screen.
fn on_screen(x: f64, y: f64) -> (f64, f64) {
    (0.5 + (x - 5.0) / 10.7, 0.75 - (y - 7.15) / 10.7)
}
fn draw(game: &mut Player, net: [f64; 4]) {
    let ((ax, ay), (bx, by)) = (on_screen(net[0], net[1]), on_screen(net[2], net[3]));
    game.act(&json!(["pull", ax, ay, bx, by])).unwrap();
}
fn nets(game: &Player) -> Vec<[f64; 4]> {
    serde_json::from_value(game.state()["nets"].clone()).unwrap()
}
/// Drops the goos and waits until they're all in bed, or back on their perches.
fn drop_them(game: &mut Player) -> bool {
    press_spot(game, "drop");
    for _ in 0..900 {
        game.frame(0.04).unwrap();
        common::moment(game);
        let phase = game.state()["phase"].clone();
        if phase == "asleep" {
            for _ in 0..3 { game.frame(0.04).unwrap(); common::moment(game); }
            return true;
        }
        if phase == "plan" { return false; }
    }
    panic!("a drop has to end");
}
/// Waits for a moment of the 4 seconds in which things come round.
fn wait_for(game: &mut Player, at: f64) {
    for _ in 0..200 {
        let now = game.state()["time"].as_f64().unwrap() % 4.0;
        if (now - at.rem_euclid(4.0)).abs() < 0.021 { return; }
        game.frame(0.04).unwrap();
    }
    panic!("the moment never came");
}
/// Somebody who knows the way, but draws a little off and is up to 0.12 seconds early or late. How many drops it took.
fn by_hand(game: &mut Player, seed: u64, most: usize) -> Option<usize> {
    let mut luck = Luck(seed * 977 + 5);
    let night = game.state()["night"].clone();
    let answer: Vec<[f64; 4]> = serde_json::from_value(night["answer"].clone()).unwrap();
    for drops in 1..=most {
        set(game, json!({ "nets": [], "version": 1000 * seed as i64 + drops as i64 }));
        for net in &answer { set_net(game, net.map(|v| v + luck.next() * 0.08)); }
        wait_for(game, night["at"].as_f64().unwrap() + luck.next() * 0.12);
        if drop_them(game) { return Some(drops); }
    }
    None
}
/// Puts a net up where a hand drew it. (Drawing itself has its own test: where nets are close, a press can take hold of the
/// other one, and a person would see that)
fn set_net(game: &mut Player, net: [f64; 4]) {
    let mut all = nets(game);
    all.push(net);
    let version = game.state()["version"].as_i64().unwrap() + 1;
    set(game, json!({ "nets": all, "version": version }));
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
fn every_night_can_be_done_by_a_hand_thats_a_little_off() {
    let went = each_of(24, |i| {
        let mut game = at_night(i as i64 + 1);
        let state = game.state();
        assert!(!state["night"]["answer"].as_array().unwrap().is_empty(), "night {} has no answer", i + 1);
        assert!(!drop_them(&mut game), "night {} needs no trampoline at all", i + 1);
        let drops = by_hand(&mut game, i as u64 + 1, 12).unwrap_or(99);
        (i + 1, drops)
    });
    println!("{went:?}");
    assert!(went.iter().all(|(_, drops)| *drops <= 12), "some nights are out of reach: {went:?}");
    let all: usize = went.iter().map(|(_, drops)| drops).sum();
    assert!(all <= 24 * 3, "it takes too many tries: {went:?}");
}

#[test]
fn trampolines_put_anywhere_do_far_worse() {
    let nights = [1, 4, 8, 12, 15, 18, 20, 22];
    let done: usize = each_of(nights.len(), |i| {
        let mut game = at_night(nights[i]);
        let mut luck = Luck(nights[i] as u64 * 31 + 7);
        let many = game.state()["night"]["nets"].as_u64().unwrap();
        for _ in 0..12 {
            let version = game.state()["version"].as_i64().unwrap() + 1;
            set(&mut game, json!({ "nets": [], "version": version }));
            for _ in 0..many {
                let (x, y, dx, dy) = (5.0 + luck.next() * 3.5, 6.0 + luck.next() * 3.0, 1.0 + luck.next() * 0.4, luck.next() * 0.6);
                set_net(&mut game, [x - dx, y - dy, x + dx, y + dy]);
            }
            if drop_them(&mut game) { return 1; }
        }
        0
    }).into_iter().sum();
    assert!(done <= 3, "{done} of {} nights were done by luck", nights.len());
}

#[test]
fn made_nights_and_todays_can_be_done() {
    let went = each_of(5, |i| {
        let mut game = if i == 0 {
            let mut game = open("goo-bounce", 0, 5).unwrap();
            set(&mut game, json!({ "talk": [], "told": told(), "trek": common::map_of(2, 0) }));
            press_spot(&mut game, "today");
            game.frame(0.02).unwrap();
            game
        } else { at_night(24 + i as i64 * 3) };
        assert!(!drop_them(&mut game), "made night {i} needs no trampoline at all");
        let drops = by_hand(&mut game, i as u64 + 3, 15);
        for _ in 0..60 { game.frame(0.04).unwrap(); }
        assert_eq!(game.state()["trek"]["screen"], "end");
        if i == 0 { assert_eq!(game.state()["diary"]["streak"], 1); }
        drops
    });
    assert!(went.iter().all(Option::is_some), "{went:?}");
}

#[test]
fn a_miss_keeps_every_net_and_a_save_reopens() {
    let mut game = at_night(4);
    draw(&mut game, [7.0, 3.0, 9.0, 3.0]);
    let before = nets(&game);
    assert_eq!(before.len(), 1);
    assert!(!drop_them(&mut game));
    let state = game.state();
    assert_eq!((nets(&game), &state["drops"], &state["phase"]), (before.clone(), &json!(1), &json!("plan")));
    assert!(!state["trace"][0].as_array().unwrap().is_empty(), "its way is shown");
    let saved = game.save();
    let mut again = open("goo-bounce", 0, 5).unwrap();
    assert!(again.restore(&saved).unwrap());
    again.frame(0.02).unwrap();
    assert_eq!((nets(&again), &again.state()["drops"], &again.state()["trek"]["level"]), (before, &json!(1), &json!(4)));
    assert!(by_hand(&mut again, 2, 12).is_some(), "and it can be done from there");
    assert!(again.state()["trek"]["stars"][3].as_i64().unwrap() >= 1);
}

#[test]
fn trampolines_are_drawn_moved_turned_and_tapped_away() {
    let near = |a: [f64; 4], b: [f64; 4]| a.iter().zip(b).all(|(a, b)| (a - b).abs() < 0.2);
    let mut game = at_night(4);
    draw(&mut game, [3.0, 6.0, 5.0, 7.0]);
    assert!(near(nets(&game)[0], [3.0, 6.0, 5.0, 7.0]), "{:?}", nets(&game));
    // By its middle it moves, and by an end it turns
    draw(&mut game, [4.0, 6.5, 6.0, 5.5]);
    assert!(near(nets(&game)[0], [5.0, 5.0, 7.0, 6.0]), "{:?}", nets(&game));
    draw(&mut game, [7.0, 6.0, 7.0, 4.0]);
    assert!(near(nets(&game)[0], [5.0, 5.0, 7.0, 4.0]), "{:?}", nets(&game));
    // There are only so many
    draw(&mut game, [1.0, 3.0, 2.5, 3.0]);
    draw(&mut game, [2.0, 8.0, 3.5, 8.0]);
    assert_eq!(nets(&game).len(), 2);
    let (x, y) = on_screen(6.0, 4.5);
    common::press(&mut game, x as f32, y as f32);
    assert_eq!(nets(&game).len(), 1);
    // Keys: one in hand, put up, taken away, and dropped
    game.key("ArrowLeft").unwrap();
    game.key("Enter").unwrap();
    assert_eq!(nets(&game).len(), 2);
    game.key("Backspace").unwrap();
    assert_eq!(nets(&game).len(), 1);
    game.key(" ").unwrap();
    assert_eq!(game.state()["phase"], "fly");
}

/// Whatever is pressed between the last bed and the end card, the win stays.
#[test]
fn no_press_after_the_last_bed_loses_the_win() {
    common::keeps_its_wins("goo-bounce", || {
        by_hand(&mut at_night(1), 1, 12).unwrap();
    });
}

#[test]
fn a_demo_plays_by_itself() {
    let mut game = open("goo-bounce", 0, 5).unwrap();
    game.set_demo(true);
    // Each night as it's won: [night, stars, drops]
    let mut won: Vec<(i64, i64, i64)> = Vec::new();
    let mut used = std::collections::BTreeSet::new();
    let mut before = game.state();
    for frame in 0..60_000 {
        game.frame(0.05).unwrap();
        if frame % 10 == 0 { common::calls_nobody_you(&mut game); }
        // (Nothing pressed reaches it)
        assert!(!game.pointer(fabric_engine_web::PointerPhase::Down, 0.5, 1.42).unwrap());
        let state = game.state();
        if state["trek"]["screen"] != "map" {
            assert!(state["trek"]["level"].as_i64().unwrap() > 1, "it showed today's night, or the player's next: {}", state["trek"]);
        }
        let (nets, was) = (state["nets"].as_array().unwrap(), before["nets"].as_array().unwrap());
        let same_night = state["trek"]["level"] == before["trek"]["level"];
        if !state["draft"].is_null() {
            used.insert(if state["hold"] == -1 { "drew" } else { "dragged" });
            if state["phase"] == "fly" { used.insert("drew while it fell"); }
        }
        if same_night && nets.len() < was.len() { used.insert("tapped one away"); }
        if !state["clue"].is_null() { used.insert("asked the bulb"); }
        if state["said"] != before["said"] { used.insert("heard the story"); }
        if state["trek"]["page"] != before["trek"]["page"] && state["trek"]["screen"] == "map" { used.insert("turned the map's page"); }
        if state["trek"]["screen"] == "end" && before["trek"]["screen"] != "end" {
            won.push((state["trek"]["level"].as_i64().unwrap(), state["won"].as_i64().unwrap(), state["drops"].as_i64().unwrap()));
        }
        before = state;
        if won.len() == 8 { println!("{won:?} in {} seconds", frame / 20); break; }
    }
    assert_eq!(won.iter().map(|w| w.0).collect::<Vec<_>>(), [2, 3, 4, 5, 6, 7, 8, 9], "{won:?}, stuck at {}", before);
    assert!(won.iter().all(|w| w.1 == 3 && w.2 == 1), "not every night was done at once with all its stars: {won:?}");
    let all = ["asked the bulb", "dragged", "drew", "drew while it fell", "heard the story", "tapped one away", "turned the map's page"];
    assert_eq!(used.into_iter().collect::<Vec<_>>(), all);
}
