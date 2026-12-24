//! Maps of hexagons: places, steps, ways around what's closed, and borders.

use fabric_engine_web::hexes::Hexes;

const MAP: Hexes = Hexes { wide: 7, high: 6 };

#[test]
fn places_and_steps_agree() {
    for c in 0..MAP.count() {
        let [x, z] = MAP.place(c);
        assert_eq!(MAP.at(x + 0.2, z - 0.2), Some(c));
        for to in MAP.beside(c) {
            assert_eq!(MAP.apart(c, to), 1);
            assert!(MAP.beside(to).any(|back| back == c));
            let [tx, tz] = MAP.place(to);
            assert!(((tx - x).hypot(tz - z) - 1.0).abs() < 0.001, "every one beside it is as far away");
        }
        // Steps over open ground are the same as the distance
        let steps = MAP.reach(&vec![1.0; MAP.count()], &[c], 100.0);
        for to in 0..MAP.count() {
            assert_eq!(steps[to] as i32, MAP.apart(c, to));
            assert_eq!(MAP.around(c, 2).contains(&to), MAP.apart(c, to) <= 2);
        }
    }
    assert_eq!(MAP.at(-3.0, 0.0), None);
}

#[test]
fn ways_go_around_what_is_closed() {
    // A wall down the fourth column with a gap at the bottom, and mud in the gap
    let mut costs = vec![1.0; MAP.count()];
    for row in 0..5 {
        costs[row * 7 + 3] = 0.0;
    }
    costs[5 * 7 + 3] = 3.0;
    let way = MAP.route(&costs, 0, &[6]);
    assert_eq!(way.last(), Some(&6));
    assert!(way.contains(&(5 * 7 + 3)));
    let mut at = 0;
    for &c in &way {
        assert_eq!(MAP.apart(at, c), 1);
        at = c;
    }
    // A closed one can be gone to, though not through
    assert_eq!(MAP.route(&costs, 2, &[3]), [3]);
    // The last step can take more than is left, and nobody gets further
    let reach = MAP.reach(&costs, &[5 * 7], 3.0);
    assert_eq!((reach[5 * 7 + 2], reach[5 * 7 + 3], reach[5 * 7 + 4]), (2.0, 5.0, -1.0));
}

#[test]
fn borders_go_all_the_way_around() {
    let mut owners = vec![-1; MAP.count()];
    owners[16] = 0;
    assert_eq!(MAP.borders(&owners).len(), 6);
    owners[17] = 0;
    assert_eq!(MAP.borders(&owners).len(), 10);
    owners[17] = 1;
    assert_eq!(MAP.borders(&owners).len(), 12, "each has its own side of the one they share");
    let best = MAP.best(&owners.iter().map(|o| (*o + 1) as f32).collect::<Vec<_>>(), 1, 1);
    assert_eq!((best[16], best[17], best[0]), (2.0, 1.0, 0.0));
}
