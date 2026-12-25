//! Goo Studio: however wide the screen is, everything can be pressed and nothing lies over anything else.

mod common;

use common::*;

#[test]
fn at_any_width_nothing_lies_over_anything_else_or_past_the_screen() {
    for beside in [0.0_f32, 0.4, 0.8, 1.07, 1.6] {
        let mut player = open("goo-studio", 0, 5).unwrap();
        player.set_spare([beside, 0.0]).unwrap();
        press_spot(&mut player, "look 3");
        let groups: Vec<String> = player.spots().iter().filter(|s| s.id.starts_with("group ")).map(|s| s.id.clone()).collect();
        assert!(groups.len() > 5);
        for group in groups {
            press_spot(&mut player, &group);
            let spots: Vec<_> = player.spots().iter().map(|s| (s.id.clone(), s.x, s.y, s.w, s.h)).collect();
            let a = if beside < 0.75 { 0.0 } else { beside };
            for (i, s) in spots.iter().enumerate() {
                assert!(s.1 >= -a && s.1 + s.3 <= 1.0 + a && s.2 >= 0.0 && s.2 + s.4 <= 1.6, "{group} at {beside}: {s:?}");
                for o in &spots[i + 1..] {
                    // (A look is taken off by the corner of its own box)
                    let apart = s.1 + s.3 <= o.1 + 0.001 || o.1 + o.3 <= s.1 + 0.001 || s.2 + s.4 <= o.2 + 0.001 || o.2 + o.4 <= s.2 + 0.001;
                    assert!(apart || (s.0 == "look 3" && o.0 == "clear 3"), "{group} at {beside}: {s:?} over {o:?}");
                }
            }
        }
    }
}
