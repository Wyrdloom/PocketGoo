//! How hollow things fill up.

use fabric_engine_web::vessel::{Strip, Vessel};

fn boxed(walls: Vec<[f32; 5]>, mouth: f32) -> Vec<Strip> {
    Vessel { outline: vec![[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 1.0]], walls, mouth, fine: 40 }.fills()
}

fn much(strips: &[Strip]) -> f32 {
    strips.iter().map(|s| s[2] * s[3]).sum()
}

#[test]
fn a_box_fills_from_the_bottom_to_the_top() {
    let all = boxed(vec![], 0.5);
    assert_eq!(all.len(), 40);
    assert!((much(&all) - 1.0).abs() < 0.01);
    assert!(all.windows(2).all(|two| two[1][1] < two[0][1]));
}

#[test]
fn a_wall_is_spilled_over_once_its_side_is_full() {
    let all = boxed(vec![[0.5, 0.5, 0.5, 1.1, 0.04]], 0.2);
    let right = all.iter().position(|s| s[0] > 0.45).unwrap();
    assert!(all[..right].iter().all(|s| s[0] + s[2] < 0.55), "the left side first");
    assert!((much(&all[..right]) - 0.25).abs() < 0.03, "{}", much(&all[..right]));
    let above = all.iter().position(|s| s[2] > 0.9).unwrap();
    assert!((much(&all[..above]) - 0.48).abs() < 0.04, "then the right, before it rises over both");
}

#[test]
fn goo_that_can_go_under_a_wall_rises_on_both_sides() {
    let all = boxed(vec![[0.5, 0.2, 0.5, 0.85, 0.04]], 0.2);
    let half = all.iter().scan(0.0, |sum, s| { *sum += s[2] * s[3]; Some(*sum) }).position(|sum| sum > 0.5).unwrap();
    let top = |left: bool| all[..half].iter().filter(|s| (s[0] < 0.45) == left && s[2] < 0.6).map(|s| s[1]).fold(1.0, f32::min);
    assert!((top(true) - top(false)).abs() < 0.03, "{} and {}", top(true), top(false));
}

#[test]
fn a_closed_part_stays_empty() {
    let all = boxed(vec![[0.0, 0.5, 1.0, 0.5, 0.05]], 0.5);
    assert!((much(&all) - 0.475).abs() < 0.03);
    assert!(boxed(vec![[0.0, 0.0, 1.0, 0.0, 0.1], [0.5, 0.0, 0.5, 1.0, 1.5]], 0.5).is_empty());
}
