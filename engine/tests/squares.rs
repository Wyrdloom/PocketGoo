//! Deliveries across a map of squares: who gets what they need, how busy the way there is, and what reaches each square.

use fabric_engine_web::squares::{Place, Rules, around, trips};

fn open(rows: &[&str]) -> Vec<Vec<bool>> {
    rows.iter().map(|row| row.chars().map(|c| c == '.').collect()).collect()
}
fn at(row: i32, col: i32, many: f32) -> Place {
    Place { row, col, many, reach: 1 }
}
fn rules() -> Rules {
    Rules { far: 100.0, whole: false, slow: vec![] }
}

#[test]
fn everyone_goes_to_the_closest_place_with_room() {
    // Two homes at the left, and a shop at each end of the road
    let map = open(&["#######", ".......", "#######"]);
    let done = trips(&map, &[at(0, 1, 4.0), at(0, 2, 4.0)], &[at(2, 0, 5.0), at(2, 6, 50.0)], &rules());
    assert_eq!(done.got, [4.0, 4.0]);
    assert_eq!(done.used, [5.0, 3.0]);
    assert_eq!(done.to, [Some(0), Some(0)]);
    // The road is busiest where both go, and only those who went on are further along
    assert_eq!(done.busy[7 + 5], 3.0);
    assert!(done.far[1] > done.far[0]);
}

#[test]
fn no_road_or_no_room_means_nothing_arrives() {
    let map = open(&["###.###", "...#...", "#######"]);
    let done = trips(&map, &[at(2, 0, 1.0), at(2, 5, 1.0)], &[at(0, 0, 1.0)], &rules());
    assert_eq!((done.got, done.to, done.far[1]), (vec![1.0, 0.0], vec![Some(0), None], -1.0));
    let whole = trips(&map, &[at(2, 0, 3.0)], &[at(0, 0, 2.0)], &Rules { whole: true, ..rules() });
    assert_eq!(whole.got, [0.0]);
    let near = trips(&map, &[at(2, 6, 1.0)], &[at(0, 4, 1.0)], &Rules { far: 1.0, ..rules() });
    assert_eq!(near.got, [0.0]);
}

#[test]
fn a_slow_road_sends_them_around() {
    let map = open(&[".....", ".###.", "....."]);
    let mut slow = vec![0.0; 15];
    slow[2] = 9.0;
    let ask = |slow: Vec<f32>| trips(&map, &[Place { reach: 0, ..at(0, 0, 1.0) }], &[Place { reach: 0, ..at(0, 4, 1.0) }], &Rules { slow, ..rules() });
    assert_eq!(ask(vec![]).busy[2], 1.0);
    assert_eq!((ask(slow.clone()).busy[2], ask(slow).busy[12]), (0.0, 1.0));
}

#[test]
fn what_is_around_adds_up_and_fades_with_distance() {
    let map = around(5, 5, &[[2.0, 2.0, 2.0, 9.0], [2.0, 4.0, 1.0, -4.0]]);
    let close = |(r, c): (usize, usize), want: f32| assert!((map[r][c] - want).abs() < 0.001, "{r}, {c}: {}", map[r][c]);
    for (at, want) in [((2, 2), 9.0), ((2, 1), 6.0), ((2, 0), 3.0), ((0, 0), 0.0), ((2, 4), -1.0)] {
        close(at, want);
    }
}
