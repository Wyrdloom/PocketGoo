//! Goods on belts: they keep in line, take turns where belts meet, and end up where they should, with none lost or made up.

use fabric_engine_web::belts::{Does, Events, Lane, Pace, Thing, run};

const PACE: Pace = Pace { belts: 2.0, makes: 1.0, gives: 1.0 };

fn thing(does: Does, row: i32, col: i32, to: u8) -> Thing {
    Thing { row, col, does, to, from: to, every: 1.0, most: 20, ..Thing::default() }
}
fn spring(row: i32, col: i32, good: &str) -> Thing {
    Thing { good: good.into(), ..thing(Does::Gives, row, col, 0) }
}
fn shop(row: i32, col: i32) -> Thing {
    Thing { any: true, ..thing(Does::Takes, row, col, 0) }
}
fn line(row: i32, cols: std::ops::Range<i32>) -> Vec<Thing> {
    cols.map(|c| thing(Does::Belt, row, c, 1)).collect()
}
fn go(things: &mut [Thing], seconds: f32) -> Events {
    let mut all = Events::default();
    for _ in 0..(seconds * 20.0) as usize {
        let now = run(things, 0.05, &PACE);
        all.took.extend(now.took);
        all.made.extend(now.made);
    }
    all
}
fn took(events: &Events, good: &str) -> usize {
    events.took.iter().filter(|(_, g, _)| g == good).count()
}

#[test]
fn a_spring_fills_a_shop_at_its_own_pace() {
    let mut all = vec![spring(0, 0, "a"), shop(0, 6)];
    all.extend(line(0, 1..6));
    // Five squares at two a second, then one every second
    assert_eq!(took(&go(&mut all, 2.0), "a"), 0);
    let n = took(&go(&mut all, 20.0), "a");
    assert!((18..=20).contains(&n), "{n}");
}

#[test]
fn a_full_line_waits_a_square_apart_and_goes_on_as_one() {
    let mut all = vec![spring(0, 0, "a")];
    all.extend(line(0, 1..6));
    go(&mut all, 20.0);
    assert!(all[1..].iter().all(|t| t.lane.has == "a" && t.lane.at > 0.95), "{all:?}");
    assert_eq!((all[5].lacks.as_str(), all[1].lacks.as_str()), ("end", ""));
    assert!(all[5].held > 5.0);
    all.push(shop(0, 6));
    assert!(took(&go(&mut all, 2.6), "a") >= 5);
    assert_eq!(all[5].held, 0.0);
}

#[test]
fn a_maker_needs_everything_and_says_what_it_lacks() {
    let mut mixer = thing(Does::Makes, 1, 2, 1);
    (mixer.good, mixer.needs) = ("c".into(), vec![("a".into(), 1), ("b".into(), 2)]);
    let mut all = vec![mixer, spring(1, 0, "a"), thing(Does::Belt, 1, 1, 1), thing(Does::Belt, 1, 3, 1), shop(1, 4)];
    let done = go(&mut all, 10.0);
    assert!(done.made.is_empty() && done.took.is_empty());
    assert_eq!(all[0].lacks, "b");
    assert!(all[0].held > 5.0);
    // Never more than two rounds of one thing, so it doesn't fill up with it
    assert_eq!(all[0].bag, [("a".into(), 2)]);
    all.push(spring(3, 2, "b"));
    all.push(thing(Does::Belt, 2, 2, 0));
    let done = go(&mut all, 20.0);
    assert!(took(&done, "c") >= 8, "{done:?}");
    assert_eq!(took(&done, "a") + took(&done, "b"), 0);
}

#[test]
fn what_nobody_takes_is_held_up_until_its_cleared() {
    let mut press = thing(Does::Makes, 0, 2, 1);
    (press.good, press.needs) = ("p".into(), vec![("b".into(), 1)]);
    let mut all = vec![press, spring(0, 0, "a"), thing(Does::Belt, 0, 1, 1)];
    go(&mut all, 6.0);
    assert_eq!(all[2].lacks, "refused");
    all[1].good = "b".into();
    all[2].lane = Lane::default();
    assert!(!go(&mut all, 6.0).made.is_empty());
}

#[test]
fn belts_that_meet_take_turns() {
    // Two full lines into one square
    let mut all = vec![spring(0, 0, "a"), thing(Does::Belt, 0, 1, 1), spring(2, 2, "b"), thing(Does::Belt, 1, 2, 0), thing(Does::Belt, 0, 2, 1), shop(0, 3)];
    (all[0].every, all[2].every) = (0.2, 0.2);
    let done = go(&mut all, 40.0);
    let (a, b) = (took(&done, "a") as i32, took(&done, "b") as i32);
    assert!((a - b).abs() <= 2 && a > 25, "{a} {b}");
}

#[test]
fn a_bridge_keeps_two_lines_apart() {
    let mut cross = thing(Does::Cross, 2, 2, 2);
    cross.to2 = 1;
    let mut all = vec![cross, spring(2, 0, "a"), thing(Does::Belt, 2, 1, 1), thing(Does::Belt, 2, 3, 1), shop(2, 4), spring(0, 2, "b"), thing(Does::Belt, 1, 2, 2), thing(Does::Belt, 3, 2, 2), shop(4, 2)];
    let done = go(&mut all, 12.0);
    assert!(took(&done, "a") > 6 && took(&done, "b") > 6);
    assert!(done.took.iter().all(|(i, good, _)| (*i == 4) == (good == "a")));
}

#[test]
fn a_spring_gives_to_a_bridge_that_begins_beside_it() {
    let mut cross = thing(Does::Cross, 1, 1, 0);
    cross.to2 = 1;
    let mut all = vec![cross, spring(1, 0, "a"), thing(Does::Belt, 1, 2, 1), shop(1, 3), thing(Does::Belt, 0, 1, 0)];
    assert!(took(&go(&mut all, 8.0), "a") > 4);
    assert!(all[4].lane.has.is_empty());
}

#[test]
fn a_splitter_shares_evenly_and_goes_around_a_full_line() {
    let split = thing(Does::Splits, 1, 2, 1);
    let mut all = vec![split, spring(1, 0, "a"), thing(Does::Belt, 1, 1, 1), thing(Does::Belt, 0, 2, 0), thing(Does::Belt, 2, 2, 2), shop(3, 2)];
    all[1].every = 0.4;
    // Nothing takes from the upper one, so all but what's on it goes down
    let done = go(&mut all, 20.0);
    assert!(done.took.len() > 25, "{}", done.took.len());
    all.push(shop(-1, 2));
    for t in &mut all {
        t.row += 1;
    }
    let done = go(&mut all, 20.0);
    let up = done.took.iter().filter(|(i, ..)| *i == 6).count() as i32;
    assert!((up * 2 - done.took.len() as i32).abs() <= 3, "{up} of {}", done.took.len());
}

#[test]
fn belts_that_only_pass_a_spring_get_nothing_from_it() {
    let mut all = vec![spring(0, 2, "a"), shop(1, 4)];
    all.extend(line(1, 0..4));
    assert!(go(&mut all, 10.0).took.is_empty());
}

#[test]
fn a_store_fills_up_and_gives_what_its_asked_for() {
    let mut store = Thing { most: 6, only: Some(vec![]), ..thing(Does::Keeps, 0, 2, 1) };
    store.bag = vec![("b".into(), 2)];
    let mut all = vec![store, spring(0, 0, "a"), thing(Does::Belt, 0, 1, 1), thing(Does::Belt, 0, 3, 1), shop(0, 4)];
    assert!(go(&mut all, 12.0).took.is_empty());
    assert_eq!(all[0].bag.iter().map(|(_, n)| n).sum::<i32>(), 6);
    all[0].only = Some(vec!["b".into()]);
    let done = go(&mut all, 5.0);
    assert_eq!((took(&done, "b"), took(&done, "a")), (2, 0));
    all[0].only = None;
    assert!(took(&go(&mut all, 5.0), "a") > 4);
}

#[test]
fn one_who_wants_some_is_full_after_that() {
    let counter = Thing { wants: vec![("a".into(), 3)], ..thing(Does::Takes, 0, 3, 0) };
    let mut all = vec![counter, spring(0, 0, "a"), thing(Does::Belt, 0, 1, 1), thing(Does::Belt, 0, 2, 1)];
    let done = go(&mut all, 12.0);
    assert_eq!(done.took.len(), 3);
    assert!(done.took.iter().all(|(_, _, wanted)| *wanted));
    // (It may want more later, so its line only waits)
    assert_eq!(all[3].lacks, "");
}

#[test]
fn a_great_many_go_quickly() {
    let mut all = Vec::new();
    for row in 0..30 {
        all.push(Thing { every: 0.5, ..spring(row, 0, "a") });
        all.extend(line(row, 1..40));
        all.push(shop(row, 40));
    }
    go(&mut all, 30.0);
    let now = std::time::Instant::now();
    go(&mut all, 5.0);
    let each = now.elapsed().as_secs_f64() * 10.0;
    // (Milliseconds a moment, for 1,170 belts. It's far less, but other programs may be busy)
    assert!(each < 10.0, "{each} ms");
}
