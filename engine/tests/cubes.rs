//! Things made of small cubes: finding the one under a finger, however they're turned, and the numbers on their sides.

use fabric_engine_web::{Player, cubes::{Rows, first}};
use serde_json::Value;

fn player(pressed: &str) -> Player {
    let data = r##"{ "name": "Test", "background": "#ffffff", "height": 1.4, "colors": {}, "levels": [], "pieces": [] }"##;
    let script = format!("fn start(puzzle) {{ #{{ out: [] }} }}\nfn finished() {{ false }}\nfn draw() {{ solid_block(#{{ numbers: [3, (), 0], groups: [2, 1, 1], faint: [false, false, true] }}); camera(0, 0, 9, 0, 0, 0, 40); }}\nfn on_key(key) {{ {pressed} true }}");
    Player::new(data, &script, 0, 1, "").unwrap()
}

#[test]
fn a_line_meets_the_first_full_cube() {
    let size = [3, 3, 3];
    let all = |_: [usize; 3]| true;
    assert_eq!(first(all, size, [1.5, 1.5, 9.0], [0.0, 0.0, -1.0]), Some(([1, 1, 2], 2, 1)));
    assert_eq!(first(all, size, [1.5, 1.5, -9.0], [0.0, 0.0, 1.0]), Some(([1, 1, 0], 2, -1)));
    assert_eq!(first(all, size, [-5.0, 0.5, 2.5], [1.0, 0.0, 0.0]), Some(([0, 0, 2], 0, -1)));
    assert_eq!(first(all, size, [1.5, 5.0, 9.0], [0.0, 0.0, -1.0]), None);
    // Past what was taken away
    assert_eq!(first(|at| at == [1, 1, 0], size, [1.5, 1.5, 9.0], [0.0, 0.0, -1.0]), Some(([1, 1, 0], 2, 1)));
    assert_eq!(first(|_| false, size, [1.5, 1.5, 9.0], [0.1, 0.1, -1.0]), None);
}

#[test]
fn the_cube_seen_under_a_finger_is_the_one_found() {
    // The middle of the side it says was pressed is seen near the press, and faces the camera
    for camera in ["camera(0, 2, 12, 0, 0, 0, 40)", "camera_flat(0, 2, 12, 0, 0, 0, 8)"] {
        for turned in ["turn: 0, tilt: 0, roll: 0", "turn: 35, tilt: 25, roll: 0", "turn: -120, tilt: -30, roll: 15"] {
            let flat = camera.starts_with("camera_flat");
            let mut game = player(&format!(
                "{camera}; let cubes = []; for i in 0..60 {{ cubes.push(1); }}
                 let how = #{{ x: 0.4, y: 0.2, z: -0.3, {turned}, size: 0.8, wide: 3, high: 4, deep: 5 }};
                 for x in 0..41 {{ for y in 0..41 {{
                     let c = cube_at(cubes, how, x / 40.0, y / 40.0 * 1.4);
                     if c == () {{ continue; }}
                     let mid = [c.x - 1.0, c.y - 1.5, c.z - 2.0];
                     mid[c.side] += c.out * 0.5;
                     let at = place_on(how, mid[0], mid[1], mid[2]);
                     let seen = on_screen(at[0], at[1], at[2]);
                     this.out.push(distance(seen.x, seen.y, x / 40.0, y / 40.0 * 1.4));
                     // (A little way out from that side is nearer to the camera, or it would be a side that faces away)
                     mid[c.side] += c.out * 0.01;
                     let out = place_on(how, mid[0], mid[1], mid[2]);
                     let off = |p| if {flat} {{ on_screen(p[0], p[1], p[2]).far }} else {{ p[0] * p[0] + (p[1] - 2.0) * (p[1] - 2.0) + (p[2] - 12.0) * (p[2] - 12.0) }};
                     if off.call(out) >= off.call(at) {{ this.out.push(9.0); }}
                 }} }}"
            ));
            game.key("x").unwrap();
            let out: Vec<f64> = game.state()["out"].as_array().unwrap().iter().map(|v: &Value| v.as_f64().unwrap()).collect();
            assert!(out.len() > 60, "{camera} {turned}: only {} places hit it", out.len());
            // (Half of a side from corner to corner, as large as it's seen)
            let far = out.iter().copied().fold(0.0, f64::max);
            assert!(far < 0.087, "{camera} {turned}: {far} off");
        }
    }
}

#[test]
fn a_block_has_numbers_on_its_sides() {
    let mut game = player("");
    game.items(false).unwrap();
    let packed = game.scene().unwrap().solids[0].top - 8.0;
    let all = (packed / 2.0) as u32;
    assert_eq!([all / 4356, all / 66 % 66, all % 66], [4 * 6 + 2, 0, 6 + 1]);
}

#[test]
fn rows_tell_only_what_is_sure() {
    // One row of five cubes at a time
    let rows = Rows::new([5, 1, 1]).unwrap();
    let told = |count: u8, groups: u8, cubes: [u8; 5]| {
        let mut clues = vec![None; rows.len()];
        clues[0] = Some((count, groups));
        rows.next(&clues, &cubes).map(|t| (t.keep, t.gone, t.why))
    };
    assert_eq!(told(0, 0, [1; 5]), Some((vec![], vec![0, 1, 2, 3, 4], "none")));
    assert_eq!(told(5, 1, [1; 5]), Some((vec![0, 1, 2, 3, 4], vec![], "all")));
    assert_eq!(told(3, 1, [1; 5]), Some((vec![2], vec![], "middle")));
    assert_eq!(told(2, 1, [2, 1, 1, 1, 1]), Some((vec![1], vec![2, 3, 4], "middle")));
    assert_eq!(told(2, 1, [2, 2, 1, 1, 1]), Some((vec![], vec![2, 3, 4], "done")));
    assert_eq!(told(4, 2, [1; 5]), Some((vec![0, 4], vec![], "groups")));
    assert_eq!(told(3, 3, [1; 5]), Some((vec![0, 2, 4], vec![1, 3], "groups")));
    assert_eq!(told(2, 1, [1; 5]), None);
    // A row that can't be right tells nothing, rather than something wrong
    assert_eq!(told(4, 1, [1, 1, 0, 1, 1]), None);
}

#[test]
fn fewer_numbers_still_lead_to_the_answer() {
    let mut luck = 4u64;
    let mut part = || { luck = luck.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407); (luck >> 33) as f64 / (1u64 << 31) as f64 };
    let (mut found, size) = (0u64, [6, 5, 4]);
    let rows = Rows::new(size).unwrap();
    for _ in 0..60 {
        // (A lump of balls, as a statue is)
        let balls: Vec<[f64; 4]> = (0..3).map(|_| [part() * 6.0, part() * 5.0, part() * 4.0, 1.2 + part() * 1.6]).collect();
        let statue: Vec<u8> = (0..120).map(|i| [i % 6, i / 6 % 5, i / 30].map(|v| v as f64 + 0.5)).map(|p| u8::from(balls.iter().any(|b| (0..3).map(|k| (p[k] - b[k]).powi(2)).sum::<f64>() < b[3] * b[3]))).collect();
        let clues = rows.clues(&statue);
        if !rows.solves(&clues) { continue; }
        found += 1;
        let fewer = rows.fewer(&clues, 0.0, found);
        assert!(fewer.iter().flatten().count() < clues.len());
        // Followed one step at a time, every step is true, and they end at the statue
        let mut cubes = vec![1; 120];
        while let Some(told) = rows.next(&fewer, &cubes) {
            for cube in told.keep { assert_eq!(statue[cube], 1); cubes[cube] = 2; }
            for cube in told.gone { assert_eq!(statue[cube], 0); cubes[cube] = 0; }
        }
        assert_eq!(cubes, statue.iter().map(|v| v * 2).collect::<Vec<_>>());
    }
    assert!(found > 30, "only {found} could be told");
}
