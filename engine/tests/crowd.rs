//! Crowds that find their way, notice each other, and uncover a map (`src/crowd.rs`), as scripts use them.

use fabric_engine_web::{Kind, Item, Player, PointerPhase, crowd::{Ground, Walker, in_loop, uncover, walk}};
use serde_json::{Value, json};

fn ground(rows: &[&str]) -> Ground {
    let mut ground = Ground::default();
    ground.update(&rows.iter().map(|row| row.chars().map(|c| c != '.').collect()).collect::<Vec<_>>());
    ground
}

fn walker(at: [f64; 2], to: [f64; 2]) -> Walker {
    Walker { at, to: Some(to), near: 0.2, pace: 2.5, half: 0.35, thin: false, firm: false, turn: 0.0, held_up: 0.0 }
}

/// Walks until everyone has arrived, checking that nobody goes through a wall, and gives the seconds it took.
fn until_there(ground: &mut Ground, all: &mut [Walker], most: f64) -> f64 {
    let mut time = 0.0;
    while all.iter().any(|w| w.to.is_some()) {
        walk(ground, all, 0.033);
        time += 0.033;
        assert!(all.iter().all(|w| ground.is_open(w.at)), "someone is in a wall");
        assert!(time < most, "still walking after {most} seconds: {:?}", all.iter().filter(|w| w.to.is_some()).collect::<Vec<_>>());
    }
    time
}

const GATE: [&str; 9] = [
    "....................",
    "....................",
    ".........##.........",
    ".........##.........",
    ".........##.........",
    "....................",
    ".........##.........",
    ".........##.........",
    ".........##.........",
];

#[test]
fn a_crowd_goes_through_a_narrow_gap_and_everyone_arrives() {
    let mut map = ground(&GATE[2..]);
    let mut all: Vec<_> = (0..40).map(|i| walker([0.6 + f64::from(i % 8) * 0.8, 0.6 + f64::from(i / 8) * 0.8], [15.0, 4.0])).collect();
    let places = map.places([15.0, 4.0], 40, 0.8);
    assert_eq!(places.len(), 40);
    for (w, to) in all.iter_mut().zip(places) {
        w.to = Some(to);
    }
    until_there(&mut map, &mut all, 40.0);
}

#[test]
fn two_crowds_get_past_each_other_in_a_corridor_as_wide_as_one() {
    let mut map = ground(&["....########....", "................", "....########...."]);
    let mut all: Vec<_> = (0..6).map(|i| walker([0.5 + f64::from(i % 3), 0.5 + f64::from(i / 3)], [14.5, 1.5])).collect();
    all.extend((0..6).map(|i| walker([13.5 + f64::from(i % 3), 0.5 + f64::from(i / 3)], [1.5, 1.5])));
    until_there(&mut map, &mut all, 40.0);
}

#[test]
fn walkers_go_as_close_as_they_can_when_theres_no_way() {
    let mut map = ground(&["......#...", "......#...", "......#..."]);
    let mut all = [walker([0.5, 1.5], [8.5, 1.5])];
    until_there(&mut map, &mut all, 10.0);
    assert!((all[0].at[0] - 5.5).abs() < 0.6, "{:?}", all[0].at);
    // To the edge of something solid, such as a house
    let mut map = ground(&["........", "...##...", "...##...", "........"]);
    let mut all = [Walker { near: 1.6, ..walker([0.5, 0.5], [4.0, 2.0]) }];
    until_there(&mut map, &mut all, 10.0);
}

#[test]
fn whoever_a_house_was_built_on_gets_out() {
    let mut map = ground(&[".......", ".###...", ".###...", ".###...", "......."]);
    let mut all = [walker([2.5, 2.5], [6.0, 2.5])];
    for _ in 0..200 {
        walk(&mut map, &mut all, 0.033);
    }
    assert!(all[0].to.is_none() && map.is_open(all[0].at));
}

#[test]
fn a_crowd_that_stands_still_makes_room() {
    let mut map = ground(&["........"; 8]);
    let mut all: Vec<_> = (0..20).map(|_| Walker { to: None, ..walker([4.0, 4.0], [0.0, 0.0]) }).collect();
    for _ in 0..200 {
        walk(&mut map, &mut all, 0.033);
    }
    for (i, a) in all.iter().enumerate() {
        for b in &all[i + 1..] {
            assert!((a.at[0] - b.at[0]).hypot(a.at[1] - b.at[1]) > 0.5, "two are in one place");
        }
    }
}

#[test]
fn a_map_is_dark_until_its_seen_and_dim_after() {
    let mut seen = vec![vec![0; 9]; 9];
    uncover(&mut seen, &[([2.5, 2.5], 2.0)]);
    assert_eq!((seen[2][2], seen[2][4], seen[2][5], seen[8][8]), (2, 2, 0, 0));
    uncover(&mut seen, &[([6.5, 6.5], 2.0)]);
    assert_eq!((seen[2][2], seen[6][6], seen[0][8]), (1, 2, 0));
}

#[test]
fn a_loop_holds_what_it_goes_around() {
    let ring = [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.6, 1.0], [0.5, 0.2], [0.4, 1.0], [0.0, 1.0]];
    assert!(in_loop(&ring, [0.2, 0.5]) && in_loop(&ring, [0.8, 0.5]) && !in_loop(&ring, [0.5, 0.8]) && !in_loop(&ring, [1.2, 0.5]));
}

#[test]
fn the_closest_square_of_a_kind_can_be_got_at() {
    let rows: Vec<Vec<char>> = ["ttt...", "ttt..c", "ttt..."].iter().map(|r| r.chars().collect()).collect();
    assert_ne!(Ground::closest_of(&rows, "t", [1.5, 1.5]), Some((1, 1)));
    assert_eq!((Ground::closest_of(&rows, "tc", [4.9, 1.5]), Ground::closest_of(&rows, "r", [4.9, 1.5])), (Some((1, 5)), None));
}

const SCRIPT: &str = r##"
fn start(puzzle) {
    #{ rows: ["......", "..#...", "..#...", "......"], seen: ["000000", "000000", "000000", "000000"], held: (), foe: (), at: 0, loop_has: false,
       goos: [#{ id: 7, x: 0.5, z: 1.5, to: [4.5, 1.5], side: "you", sees: 1.5, reach: 9, size: 0.6, pace: 2, load: "wood" }, #{ id: 9, x: 5.5, z: 3.5, side: "foe", size: 0.6 }, #{ id: 11, x: 5.0, z: 0.5, side: "foe", hp: 0 }] }
}
fn on_frame(seconds) { this.goos.walk(this.rows, seconds); this.goos.find_foes(); this.seen = uncover(this.seen, this.goos, "you"); this.at = this.goos.place_of("id", 9); true }
fn on_press(x, y) { true }
fn on_hold(x, y) { this.held = [x, y]; true }
fn draw() { camera_flat(3, 10, 12, 3, 0, 2, 6); solid_ball(#{ size: 1 }); veil(this.seen, 1, "#000000"); }
fn finished() { false }
"##;

fn open() -> Player {
    Player::new(&json!({ "name": "A crowd", "background": "#ffffff", "height": 1.0, "undo": false }).to_string(), SCRIPT, 0, 1, "").unwrap()
}

#[test]
fn a_script_moves_its_crowd_and_sees_whats_around_it() {
    let mut game = open();
    for _ in 0..120 {
        game.frame(0.05).unwrap();
    }
    let state = game.state();
    let goo = &state["goos"][0];
    assert!((goo["x"].as_f64().unwrap() - 4.5).abs() < 0.3 && goo["to"].is_null(), "{goo}");
    // (Whatever else a thing has stays as it was, and one that's gone isn't noticed)
    assert_eq!((&goo["load"], &goo["foe"], &state["at"]), (&json!("wood"), &json!(9), &json!(1)));
    assert_eq!(state["seen"][1].as_str().unwrap().chars().nth(4), Some('2'));
    assert_eq!(state["seen"][1].as_str().unwrap().chars().next(), Some('1'));
    assert_eq!(state["seen"][3].as_str().unwrap().chars().next(), Some('0'));
}

#[test]
fn the_dark_covers_what_hasnt_been_seen() {
    let mut game = open();
    game.set_calm(true);
    let dark = |game: &mut Player| game.items(false).unwrap().iter().filter(|i| matches!(i, Item::Shape(s) if s.kind == Kind::Veil)).count();
    let before = dark(&mut game);
    assert!(before > 0);
    game.frame(0.05).unwrap();
    let after: Vec<_> = game.items(false).unwrap().into_iter().filter_map(|i| if let Item::Shape(s) = i { (s.kind == Kind::Veil).then_some(s) } else { None }).collect();
    assert!(after.iter().any(|s| s.round < 65535.0) && after.iter().any(|s| s.round == 65535.0));
}

#[test]
fn a_press_thats_held_or_made_with_the_right_button_is_told() {
    let mut game = open();
    game.pointer(PointerPhase::Down, 0.3, 0.4).unwrap();
    assert_eq!(game.state()["held"], Value::Null);
    game.pointer(PointerPhase::Long, 0.3, 0.4).unwrap();
    assert!(game.state()["held"].is_array());
    game.pointer(PointerPhase::Up, 0.3, 0.4).unwrap();
    game.pointer(PointerPhase::Long, 0.6, 0.5).unwrap();
    assert!((game.state()["held"][0].as_f64().unwrap() - 0.6).abs() < 0.001);
}

/// `cargo test --release --test crowd -- --ignored --nocapture` prints how long a crowd takes to move.
#[test]
#[ignore = "It only prints times"]
fn how_long_crowds_take() {
    let rows: Vec<String> = (0..48).map(|r| (0..48).map(|c| if (r * 7 + c * 13) % 11 == 0 || (c == 24 && r % 12 != 5) { '#' } else { '.' }).collect()).collect();
    let rows: Vec<&str> = rows.iter().map(String::as_str).collect();
    for count in [30, 60, 120, 240] {
        let mut map = ground(&rows);
        let mut all: Vec<_> = map.places([6.0, 20.0], count, 0.8).into_iter().map(|at| walker(at, [40.0, 30.0])).collect();
        for (w, to) in all.iter_mut().zip(map.places([40.0, 30.0], count, 0.8)) {
            w.to = Some(to);
        }
        let mut times = Vec::new();
        for _ in 0..600 {
            let began = std::time::Instant::now();
            walk(&mut map, &mut all, 0.016);
            times.push(began.elapsed().as_secs_f64() * 1000.0);
        }
        println!("{count}: first {:.2} ms, slowest after {:.2}, usual {:.2}", times[0], times[1..].iter().copied().fold(0.0, f64::max), times.iter().sum::<f64>() / 600.0);
    }
}

#[test]
fn a_script_can_ask_who_is_near_and_who_is_in_the_way() {
    let script = r#"
        fn start(puzzle) {
            let all = [#{ x: 1, z: 1, side: "you" }, #{ x: 4, z: 1.5, side: "foe" }, #{ x: 2, z: 0.8, side: "foe" }, #{ x: 3, z: 1, side: "foe", out: true }, #{ x: 9, z: 9, side: "foe" }];
            #{ near: all.near(1, 1, "foe"), all: all.near(9, 9, ""), way: all.in_way(1, 1, 5, 1, 0.6, "foe"), short: all.in_way(1, 1, 3, 1, 0.6, "foe") }
        }
        fn draw() { rect(0, 0, 1, 1, 0, "ink"); }
        fn finished() { false }
    "#;
    let state = Player::new(r##"{ "name": "Near", "background": "ink", "height": 1, "colors": { "ink": "#000000" } }"##, script, 0, 1, "").unwrap().state();
    let first = |list: &Value| list.as_array().unwrap().iter().map(|one| one[0].as_i64().unwrap()).collect::<Vec<_>>();
    assert_eq!(first(&state["near"]), [2, 1, 4], "the closest first, without the one that's out");
    assert_eq!(first(&state["all"]), [4, 1, 2, 0]);
    assert_eq!(first(&state["way"]), [2, 1], "in the order they're passed");
    assert_eq!(state["way"][0][1], json!(0.25));
    assert_eq!(first(&state["short"]), [2], "nobody past the end of the way");
}

#[test]
fn a_script_can_ask_what_a_turned_box_stands_on() {
    let script = r#"
        fn start(puzzle) {
            let floor = [[0, 0, 1], [0, 0, 1], [8, 0, 1]];
            #{ level: [floor.level_under(1, 1, [0.4, 0.1], [0.1, 0.4]), floor.level_under(1.8, 1, [0.4, 0], [0, 0.2]), floor.level_under(2.5, 1.5, [0.4, 0], [0, 0.2]), floor.level_under(0.2, 0.5, [0.4, 0], [0, 0.2]), floor.level_under(0.5, 2.8, [0.2, 0], [0, 0.4])] }
        }
        fn draw() { rect(0, 0, 1, 1, 0, "ink"); }
        fn finished() { false }
    "#;
    let state = Player::new(r##"{ "name": "Level", "background": "ink", "height": 1, "colors": { "ink": "#000000" } }"##, script, 0, 1, "").unwrap().state();
    assert_eq!(state["level"], json!([0, -1, 1, -1, -1]), "level, on a step, higher up, and over two edges");
}
