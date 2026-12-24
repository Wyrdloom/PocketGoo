//! Domino Day: a bot draws each room's line with a finger, as a player does, and the dominoes fall for real.

mod common;
use common::{open, press_spot};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};

const HAND: i64 = 32;
const ID: &str = "domino-day";

fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn told() -> Value {
    let game: Value = serde_json::from_str(&common::read(ID, "game.json")).unwrap();
    game["content"]["tale"].as_object().unwrap().keys().cloned().collect::<Vec<_>>().into()
}
fn fresh() -> Player {
    let mut game = open(ID, 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told() }));
    game
}
fn at_room(n: i64) -> Player {
    let mut game = fresh();
    set(&mut game, json!({ "trek": common::map_of(n, 0) }));
    press_spot(&mut game, "play");
    // (Until the view has come to rest)
    game.act(&json!(["wait", 1.5])).unwrap();
    game
}
fn number(v: &Value) -> f64 {
    v.as_f64().unwrap_or_else(|| panic!("{v} isn't a number"))
}
fn count(game: &Player) -> usize {
    game.state()["at"].as_array().unwrap().len()
}
/// Where a place on the floor is on the screen.
fn seen(game: &mut Player, x: f64, z: f64) -> (f32, f32) {
    game.items(false).unwrap();
    let state = game.state();
    let h = state["hs"][(z.floor() as usize).min(state["hs"].as_array().unwrap().len() - 1)][x.floor().max(0.0) as usize].as_f64().unwrap_or(0.0);
    let y = if h > 6.0 { 0.0 } else { h * 0.25 };
    let tall = game.height();
    let [sx, sy, _] = game.scene().unwrap().camera.place([x as f32, y as f32, z as f32], tall).unwrap();
    (sx, sy)
}
/// Drags a finger over the floor through some places, as fast as a careful player.
fn draw_line(game: &mut Player, points: &[(f64, f64)]) {
    let from = seen(game, points[0].0, points[0].1);
    game.pointer(PointerPhase::Down, from.0, from.1).unwrap();
    for pair in points.windows(2) {
        let long = (pair[1].0 - pair[0].0).hypot(pair[1].1 - pair[0].1);
        let steps = (long / 0.25).ceil() as usize;
        for i in 1..=steps {
            let u = i as f64 / steps as f64;
            let at = seen(game, pair[0].0 + (pair[1].0 - pair[0].0) * u, pair[0].1 + (pair[1].1 - pair[0].1) * u);
            game.pointer(PointerPhase::Move, at.0, at.1).unwrap();
        }
    }
    let last = points[points.len() - 1];
    let to = seen(game, last.0, last.1);
    game.pointer(PointerPhase::Up, to.0, to.1).unwrap();
}
fn way(game: &Player) -> Vec<Vec<(f64, f64)>> {
    game.state()["way"].as_array().unwrap().iter().map(|w| w.as_array().unwrap().iter().map(|p| (number(&p[0]), number(&p[1]))).collect()).collect()
}
/// Pushes the first domino, and gives the stars once they've all come to rest.
fn push(game: &mut Player) -> i64 {
    press_spot(game, "push");
    for _ in 0..60 * 30 {
        game.frame(1.0 / 30.0).unwrap();
        common::moment(game);
        let state = game.state();
        if state["trek"]["screen"] == "end" {
            return state["won"].as_i64().unwrap();
        }
        if state["run"].is_null() {
            return 0;
        }
    }
    panic!("they never come to rest");
}
fn solve(n: i64) -> (Player, i64) {
    let mut game = at_room(n);
    for line in way(&game) {
        draw_line(&mut game, &line);
    }
    let stars = push(&mut game);
    (game, stars)
}

#[test]
#[ignore = "It only prints how each room goes, for making them"]
fn how_each_room_goes() {
    let only: Vec<i64> = std::env::var("ROOM").map_or((1..=HAND).collect(), |v| v.split(',').map(|v| v.parse().unwrap()).collect());
    for n in only {
        let mut game = at_room(n);
        let state = game.state(); if n > HAND { println!("way {} {}", state["way"], state["trek"]["level"]); }
        let state = game.state();
        let (need, most, bigs) = (state["need"].clone(), state["most"].clone(), state["bigs"].clone());
        for line in way(&game) { draw_line(&mut game, &line); }
        let laid = count(&game);
        press_spot(&mut game, "push");
        let mut last = Value::Null;
        let mut won = 0;
        let mut time = 0.0;
        for _ in 0..1800 {
            game.frame(1.0 / 30.0).unwrap(); time += 1.0 / 30.0;
            let state = game.state();
            if state["trek"]["screen"] == "end" { won = state["won"].as_i64().unwrap(); break; }
            if state["run"].is_null() { break; }
            last = state["run"].clone();
        }
        println!("{n} {}: {won} stars, laid {laid}, needs {need} of {most}, bigs {bigs}, {time:.1} s, fell {}", state["name"], last["fell"]);
        if won < 3 {
            println!("   front {} hits {} things {}", last["front"], last["hits"], state["things"]);
            for r in state["rows"].as_array().unwrap() { println!("   {}", r.as_str().unwrap()); }
            println!("   lines {}", game.state()["at"].as_array().unwrap().iter().map(|q| format!("{:.1},{:.1}{}", number(&q[0]), number(&q[1]), if q[4] == 1 { "B" } else { "" })).collect::<Vec<_>>().join(" "));
        }
    }
}
/// Opens an empty room of one's own, with this floor and these things.
fn free_room(rows: &[&str], things: Value, land: i64, paint: i64) -> Player {
    let mut game = fresh();
    press_spot(&mut game, "build");
    press_spot(&mut game, "slot0");
    let hs: Vec<Vec<i64>> = rows.iter().map(|r| r.chars().map(|c| match c { '#' => 7, '~' => 8, c => i64::from(c.to_digit(10).unwrap()) }).collect()).collect();
    assert!(hs.len() == 13 && hs.iter().all(|r| r.len() == 10));
    set(&mut game, json!({ "rows": rows, "hs": hs, "things": things, "land": land, "paint": paint, "lines": [], "at": [] }));
    game.act(&json!(["wait", 1.5])).unwrap();
    game
}
#[test]
#[ignore = "It only prints the codes of the ideas and of the first view, for game.json"]
fn the_codes_of_the_ideas() {
    let flat = ["0000000000"; 13];
    let mut spiral = vec![];
    for i in 0..=110 {
        let u = f64::from(i) / 110.0;
        let a = 2.4 - u * 5.1 * std::f64::consts::PI;
        let r = 4.5 - 3.3 * u;
        spiral.push((5.0 + r * a.sin(), 6.6 + r * 1.12 * a.cos()));
    }
    let start = spiral[0];
    let ideas: Vec<(&str, Vec<&str>, Value, i64, Vec<(i64, Vec<(f64, f64)>)>)> = vec![
        ("Spiral", flat.to_vec(), json!([[1, 4, 6, 0]]), 0, vec![(0, { let mut s = vec![(start.0 - 0.5, start.1 + 0.6)]; s.clear(); s.extend(spiral); s })]),
        ("Staircase", vec!["3333333333", "3333333333", "3333333333", "2222233333", "2222200000", "2222200000", "1111100000", "1111100000", "0000000000", "0000000000", "0000000000", "0000000000", "0000000000"],
            json!([[0, 8, 12, 3], [6, 8, 1, 0], [8, 8, 6, 0], [5, 7, 9, 0]]), 1, vec![(2, vec![(7.8, 12.5), (4.0, 12.3), (1.6, 11.4), (1.4, 9.5), (2.4, 8.4), (2.4, 2.4), (3.4, 1.4), (7.4, 1.5)]), (1, vec![(5.2, 12.4), (6.4, 11.2), (6.9, 10.4)])]),
        ("Fan", flat.to_vec(), json!([[0, 4, 12, 0], [1, 4, 1, 0], [5, 0, 3, 0], [7, 9, 3, 0]]), 2, vec![(0, vec![(4.5, 11.9), (4.5, 2.5)]), (3, vec![(4.5, 10.2), (2.2, 8.4), (0.8, 6.0), (0.6, 4.6)]), (4, vec![(4.5, 9.3), (7.0, 7.6), (9.0, 5.6), (9.4, 4.6)]), (1, vec![(4.5, 7.6), (3.0, 6.0), (2.2, 3.0), (2.0, 1.0)]), (2, vec![(4.5, 6.6), (6.0, 5.2), (7.0, 3.0), (7.2, 1.0)])]),
        ("Machines", vec!["0000000000", "0000000000", "0000000000", "####0#####", "0000000000", "0000000000", "~~~~~~~~~~", "~~~~~~~~~~", "~~~~~~~~~~", "0000000000", "0000000000", "0000000000", "0000000000"],
            json!([[0, 0, 12, 1], [4, 8, 9, 0], [3, 4, 3, 0], [6, 0, 0, 0], [7, 9, 0, 0], [8, 0, 4, 0], [8, 9, 11, 0]]), 3, vec![(2, vec![(1.1, 12.5), (6.0, 12.3), (8.2, 11.6), (8.5, 10.6)]), (4, vec![(8.5, 5.5), (8.0, 4.9), (6.0, 4.6), (5.4, 4.6)]), (0, vec![(4.5, 2.6), (4.0, 1.6), (2.4, 0.8), (1.6, 0.7)]), (3, vec![(4.5, 2.4), (5.4, 1.4), (7.4, 0.8), (8.5, 0.7)])]),
        ("Show", vec!["0000000000", "0111111110", "0122222210", "0122222210", "0111111110", "0000000000", "0000000000", "~~~~~~~~~~", "0000000000", "0000000000", "0000000000", "0000000000", "0000000000"],
            json!([[0, 0, 12, 1], [5, 4, 11, 0], [7, 5, 10, 0], [7, 1, 0, 0], [1, 9, 5, 0]]), 0, vec![(0, vec![(1.1, 12.5), (7.6, 12.4), (8.8, 11.6), (8.8, 9.6), (7.6, 9.5), (3.0, 9.7), (1.7, 9.2), (1.5, 8.2), (1.5, 6.0), (1.5, 3.4), (2.6, 2.5), (6.6, 2.5), (7.6, 3.2), (8.3, 4.2), (8.7, 5.0)])]),
    ];
    for (name, rows, things, land, lines) in ideas {
        let mut game = free_room(&rows, things, land, 0);
        for (paint, line) in lines {
            set(&mut game, json!({ "paint": paint }));
            draw_line(&mut game, &line);
        }
        let code = game.state()["code"].clone();
        let laid = count(&game);
        press_spot(&mut game, "push");
        for _ in 0..1200 { game.frame(1.0 / 30.0).unwrap(); if game.state()["run"]["told"] == true { break; } }
        let state = game.state();
        println!("{name}|{}|{} of {laid}, hits {}", code.as_str().unwrap(), state["run"]["fell"], state["run"]["hits"]);
        if state["run"]["fell"] != laid { println!("   {}", state["at"].as_array().unwrap().iter().enumerate().map(|(i, q)| format!("{:.1},{:.1}{}{}", number(&q[0]), number(&q[1]), if q[4] == 1 { "B" } else { "" }, if state["run"]["st"][i] == 2 { "" } else { "!" })).collect::<Vec<_>>().join(" ")); }
    }
}
/// Each room's own way, drawn with a finger, falls to its end past both stars.
fn all_can_be_won(rooms: std::ops::RangeInclusive<i64>) {
    for n in rooms {
        let (game, stars) = solve(n);
        assert_eq!(stars, 3, "room {n}, {}", game.state()["name"]);
        assert_eq!(game.state()["trek"]["stars"][n as usize - 1], 3);
    }
}
#[test]
fn the_toy_room_can_be_won_with_three_stars() {
    all_can_be_won(1..=8);
}
#[test]
fn the_glass_stairs_can_be_won_with_three_stars() {
    all_can_be_won(9..=16);
}
#[test]
fn the_goo_garden_can_be_won_with_three_stars() {
    all_can_be_won(17..=24);
}
#[test]
fn the_night_works_can_be_won_with_three_stars() {
    all_can_be_won(25..=HAND);
}

/// The middle of the first thing of a kind that has to be reached.
fn goal(game: &Player) -> (f64, f64) {
    let things = game.state()["things"].as_array().unwrap().clone();
    let t = things.iter().find(|t| t[0] == 1 || t[0].as_i64().unwrap() > 4 && t[0] != 8).unwrap();
    (number(&t[1]) + 0.5, number(&t[2]) + 0.5)
}

#[test]
fn straight_at_the_goal_seldom_wins_and_takes_nothing_away() {
    let (mut won, mut three) = (0, 0);
    for n in 1..=HAND {
        let mut game = at_room(n);
        let first = way(&game)[0][0];
        let to = goal(&game);
        draw_line(&mut game, &[first, to]);
        let lines = game.state()["lines"].clone();
        let stars = push(&mut game);
        won += i64::from(stars > 0);
        three += i64::from(stars == 3);
        if stars == 0 {
            let state = game.state();
            assert_eq!(state["lines"], lines, "room {n} keeps what was built");
            assert!(state["stopped"].is_array(), "room {n} says where it stopped");
            assert_eq!(state["trek"]["reached"], n);
        }
    }
    assert!(won <= 12 && three <= 3, "a straight line wins {won} rooms, {three} of them with three stars");
}

#[test]
fn made_rooms_and_todays_can_be_won() {
    for n in [HAND + 1, HAND + 2, HAND + 5, HAND + 12, HAND + 24, HAND + 90] {
        let (game, stars) = solve(n);
        assert!(stars > 0, "room {n}: {}", game.state()["rows"]);
    }
    let mut game = fresh();
    press_spot(&mut game, "map");
    press_spot(&mut game, "today");
    game.act(&json!(["wait", 1.5])).unwrap();
    for line in way(&game) {
        draw_line(&mut game, &line);
    }
    assert!(push(&mut game) > 0, "today's");
}

#[test]
fn a_line_is_one_step_to_undo_and_only_the_box_ends_it() {
    let mut game = at_room(1);
    draw_line(&mut game, &[(3.5, 7.9), (3.5, 5.0)]);
    let first = count(&game);
    assert!(first > 6, "{first}");
    draw_line(&mut game, &[(3.5, 5.0), (1.5, 3.5)]);
    assert!(count(&game) > first);
    game.undo().unwrap();
    assert_eq!(count(&game), first);
    game.undo().unwrap();
    assert_eq!(count(&game), 1);
    // Round and round, until none are left
    draw_line(&mut game, &[(3.5, 7.9), (3.5, 6.0), (1.0, 5.0), (1.0, 1.0), (6.5, 1.0), (6.5, 8.0)]);
    let state = game.state();
    assert_eq!(count(&game) as i64, state["most"].as_i64().unwrap());
    assert_eq!(state["note"], "That's every domino in the box.");
}

#[test]
fn a_big_one_reaches_over_a_pool_and_a_wall_stops_the_line() {
    let mut game = at_room(17);
    draw_line(&mut game, &[(3.5, 7.9), (3.5, 1.6)]);
    let at = game.state()["at"].clone();
    let bigs: Vec<_> = at.as_array().unwrap().iter().filter(|q| q[4] == 1).collect();
    assert_eq!(bigs.len(), 1);
    assert!(number(&bigs[0][1]) > 5.0 && number(&bigs[0][1]) < 6.0);
    assert!(at.as_array().unwrap().iter().all(|q| !(4.0..5.0).contains(&number(&q[1]))), "nothing stands in the pool");
    // Straight into a wall
    let mut game = at_room(5);
    draw_line(&mut game, &[(4.5, 7.9), (4.5, 2.0)]);
    assert!(game.state()["at"].as_array().unwrap().iter().all(|q| q[5] == 0 || number(&q[1]) > 6.0));
}

#[test]
fn rubbing_out_the_middle_leaves_both_ends() {
    let mut game = at_room(1);
    draw_line(&mut game, &[(3.5, 7.9), (3.5, 2.6)]);
    let before = game.state()["at"].as_array().unwrap().clone();
    press_spot(&mut game, "rub");
    draw_line(&mut game, &[(2.0, 5.2), (5.0, 5.2)]);
    let state = game.state();
    let after = state["at"].as_array().unwrap();
    assert!(after.len() < before.len() && after.len() > before.len() - 5, "{} of {}", after.len(), before.len());
    assert_eq!(state["lines"].as_array().unwrap().len(), 2);
    for q in after {
        assert!(before.iter().any(|b| (number(&b[0]) - number(&q[0])).hypot(number(&b[1]) - number(&q[1])) < 0.05), "none of the others moved: {q}");
    }
    // The gap is too wide to fall over, and drawing on from it closes it
    assert_eq!(push(&mut game), 0);
    press_spot(&mut game, "rub");
    let end = game.state()["lines"][0]["s"].as_str().unwrap().len() - 1;
    let q = game.state()["at"][end].clone();
    draw_line(&mut game, &[(number(&q[0]), number(&q[1])), (3.5, number(&q[1]) - 1.2)]);
    assert!(push(&mut game) > 0);
}

#[test]
fn a_line_splits_in_two_from_its_middle() {
    for (from, to) in [((4.5, 7.5), (8.0, 4.0)), ((4.5, 7.0), (1.0, 4.5)), ((4.6, 9.0), (8.0, 8.0))] {
        let mut game = free_room(&["0000000000"; 13], json!([[0, 4, 12, 0]]), 0, 0);
        draw_line(&mut game, &[(4.5, 11.9), (4.5, 3.0)]);
        let one = count(&game);
        draw_line(&mut game, &[from, to]);
        assert!(count(&game) > one + 4);
        press_spot(&mut game, "push");
        falls(&mut game);
        assert_eq!(game.state()["run"]["fell"], count(&game), "split at {from:?}");
    }
}
/// Goes on until everything in a free room has come to rest.
fn falls(game: &mut Player) {
    for _ in 0..1500 {
        game.frame(1.0 / 30.0).unwrap();
        if game.state()["run"]["told"] == true {
            return;
        }
    }
    panic!("they never come to rest");
}

#[test]
fn the_keys_alone_draw_a_line_and_push_it() {
    let mut game = at_room(1);
    game.key("ArrowUp").unwrap();
    game.key("Enter").unwrap();
    for _ in 0..100 {
        game.frame(0.02).unwrap();
    }
    game.key_up("ArrowUp");
    game.key("Enter").unwrap();
    assert!(count(&game) > 10, "{}", count(&game));
    game.key(" ").unwrap();
    assert!(!game.state()["run"].is_null());
    for _ in 0..600 {
        game.frame(1.0 / 30.0).unwrap();
    }
    assert_eq!(game.state()["won"], 3);
}

#[test]
fn every_tool_changes_a_free_room_and_it_is_kept() {
    let mut game = free_room(&["0000000000"; 13], json!([[0, 4, 12, 0]]), 0, 0);
    for tool in 3..15 {
        while !game.spots().iter().any(|s| s.id == format!("tool{tool}")) {
            press_spot(&mut game, "more");
        }
        press_spot(&mut game, &format!("tool{tool}"));
        let before = game.state()["code"].clone();
        // (What 3 raised, 4 lowers again)
        let at = if tool == 4 { 3 } else { tool };
        let (x, y) = seen(&mut game, (at % 5) as f64 * 2.0 + 0.5, (at / 5) as f64 * 3.0 + 1.5);
        common::press(&mut game, x, y);
        assert_ne!(game.state()["code"], before, "tool {tool}");
        game.items(false).unwrap();
    }
    let state = game.state();
    assert_eq!(state["rooms"][0], state["code"]);
    // The same again after closing it, and from its list
    let mut again = open(ID, 0, 5).unwrap();
    assert!(again.restore(&game.save()).unwrap());
    assert_eq!(again.state(), state);
    press_spot(&mut again, "slots");
    press_spot(&mut again, "slot0");
    assert_eq!((&again.state()["rows"], &again.state()["things"]), (&state["rows"], &state["things"]));
}

#[test]
fn a_room_is_sent_as_a_code_and_opens_as_a_copy() {
    for n in 0..4 {
        let mut game = fresh();
        press_spot(&mut game, "build");
        press_spot(&mut game, &format!("idea{n}"));
        let code = game.status().unwrap().link;
        let sent = game.state()["lines"].clone();
        assert!(code.len() > 80 && code.len() < 600, "{code}");
        press_spot(&mut game, "push");
        falls(&mut game);
        assert_eq!(game.state()["run"]["fell"], count(&game), "all of idea {n} falls");

        let mut other = fresh();
        set(&mut other, json!({ "rooms": ["", code.clone(), "", "", "", ""] }));
        let own = other.state()["rooms"].clone();
        assert!(other.open_link(&code).unwrap());
        let state = other.state();
        assert_eq!((state["mode"].as_str(), &state["lines"], &state["rooms"]), (Some("show"), &sent, &own));
        assert!(!state["run"].is_null(), "it falls by itself");
        press_spot(&mut other, "copy");
        let state = other.state();
        assert_eq!((state["mode"].as_str(), &state["lines"], &state["rooms"][0], &state["rooms"][1]), (Some("free"), &sent, &json!(code), &own[1]));

        // Whatever else is in an address does no harm, and is never shown
        for bad in ["D", "hello-there", "DAAA", "D____________", "DAzzzzzzzzzzzz", &code[..code.len() - 1], &code.replace('G', "_"), "<b>", "a b"] {
            let mut game = fresh();
            let before = game.state()["rows"].clone();
            game.open_link(bad).unwrap();
            game.items(false).unwrap();
            assert_eq!(game.state()["rows"], before, "{bad}");
            assert!(!game.status().unwrap().status.contains(bad));
        }
    }
}

/// The most that can be built: still small to save, and still falls to its end.
#[test]
fn a_full_room_saves_small() {
    let mut game = free_room(&["0000000000"; 13], json!([[0, 0, 12, 0]]), 0, 0);
    for i in 0..10 {
        let x = 0.5 + f64::from(i);
        draw_line(&mut game, &[(x, 11.8), (x, 0.3)]);
    }
    assert_eq!(count(&game), 240);
    let code = game.state()["code"].clone();
    set(&mut game, json!({ "rooms": [code, code, code, code, code, code] }));
    press_spot(&mut game, "push");
    for _ in 0..60 {
        game.frame(1.0 / 30.0).unwrap();
    }
    let long = game.save().len();
    assert!(long < 70_000, "{long} letters");
    falls(&mut game);
}

#[test]
fn the_map_opens_where_the_player_has_got_to() {
    for (reached, page) in [(1, 0), (8, 0), (9, 1), (30, 3), (60, 3)] {
        let mut game = fresh();
        set(&mut game, json!({ "trek": { "screen": "home", "page": 0, "level": 1, "reached": reached, "stars": [], "day": 0 } }));
        press_spot(&mut game, "map");
        assert_eq!(game.state()["trek"]["page"], page, "at room {reached}");
    }
}

/// Whatever is pressed once the goal is reached, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins_from(ID, |state| state["run"]["won"] == true, || {
        assert!(solve(2).1 > 0);
    });
}

#[test]
#[ignore = "It only prints how long things take"]
fn how_long_it_takes() {
    use std::time::Instant;
    for n in [8, 32] {
        let clock = Instant::now();
        let mut game = at_room(n);
        println!("room {n}: opened in {:.1} ms", clock.elapsed().as_secs_f64() * 1000.0);
        for line in way(&game) {
            draw_line(&mut game, &line);
        }
        let draw = |game: &mut Player, what: &str| {
            let clock = Instant::now();
            for _ in 0..50 { game.items(false).unwrap(); game.scene(); }
            println!("  {what}: drawn in {:.2} ms", clock.elapsed().as_secs_f64() * 20.0);
        };
        draw(&mut game, "standing");
        press_spot(&mut game, "push");
        let (mut most, mut most_drawn) = (0.0_f64, 0.0_f64);
        for i in 0..240 {
            let clock = Instant::now();
            game.frame(1.0 / 60.0).unwrap();
            most = most.max(clock.elapsed().as_secs_f64() * 1000.0);
            let clock = Instant::now();
            game.items(false).unwrap(); game.scene();
            most_drawn = most_drawn.max(clock.elapsed().as_secs_f64() * 1000.0);
            if i == 200 { draw(&mut game, "falling"); }
        }
        println!("  falling: at most {most:.2} ms a frame, drawn in at most {most_drawn:.2} ms");
    }
    let clock = Instant::now();
    let _ = at_room(HAND + 24);
    println!("a made room opens in {:.1} ms", clock.elapsed().as_secs_f64() * 1000.0);
}
#[test]
#[ignore = "It only prints how many made rooms their own way wins"]
fn how_made_rooms_go() {
    let (mut won, mut slow) = (0, 0.0_f64);
    for n in 1..=60 {
        let clock = std::time::Instant::now();
        let mut game = at_room(HAND + n);
        slow = slow.max(clock.elapsed().as_secs_f64());
        for line in way(&game) { draw_line(&mut game, &line); }
        let stars = push(&mut game);
        if stars > 0 { won += 1; } else { println!("{n}: {}\n{}", game.state()["name"], serde_json::to_string_pretty(&game.state()["rows"]).unwrap()); println!("{} {}", game.state()["things"], game.state()["stopped"]); }
    }
    println!("{won} of 60 won, the slowest opened in {slow:.2} s");
}
