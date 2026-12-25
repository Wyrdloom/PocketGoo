//! How big things are for a finger on a phone.

mod common;
use common::{games, many, open, press, spot_at};
use fabric_engine_web::Random;
use std::collections::BTreeMap;

/// Lists what a finger has to hit that's under 36 px on a phone 412 px wide. GAME=id limits it.
#[test]
#[ignore = "A list to read"]
fn small_things_to_press() {
    let all: Vec<_> = games().into_iter().flat_map(|(id, levels)| (0..levels).map(move |level| (id.clone(), level))).collect();
    let lists = many(all.len(), |i| {
        let (id, level) = &all[i];
        let mut small: BTreeMap<String, (i32, i32, usize)> = BTreeMap::new();
        for seed in 1..4 {
            let Ok(mut game) = open(id, *level, seed) else { continue };
            let mut random = Random::new(seed);
            for _ in 0..60 {
                let tall = game.height();
                let px = 412.0 * (1.55 / tall).min(1.0);
                for spot in game.spots() {
                    let least = (spot.w.min(spot.h) * px) as i32;
                    if least < 36 {
                        let kind: String = spot.id.chars().filter(|c| !c.is_ascii_digit()).collect();
                        let one = small.entry(kind + if spot.aim { " (aim)" } else { "" }).or_insert((999, 0, 0));
                        if least < one.0 { *one = (least, (spot.w.max(spot.h) * px) as i32, one.2); }
                        one.2 += 1;
                    }
                }
                if let Some(b) = game.board() {
                    let least = ((b.w / b.cols as f32).min(b.h / b.rows as f32) * px) as i32;
                    if least < 36 { let one = small.entry(format!("CELLS{}", if b.aim { " (aim)" } else { "" })).or_insert((999, b.cols as i32, 0)); one.0 = one.0.min(least); one.2 += 1; }
                }
                if !game.spots().is_empty() { let (x, y) = spot_at(&game, random.below(game.spots().len())); press(&mut game, x, y); }
                for _ in 0..8 { if game.frame(0.05).is_err() { break; } }
                if game.items(false).is_err() { break; }
            }
        }
        small.iter().map(|(what, (least, most, times))| format!("{least:3} x {most:3}  {id} {level}: {what} ({times})")).collect::<Vec<_>>()
    });
    let mut lines: Vec<_> = lists.into_iter().flatten().collect();
    lines.sort();
    println!("{}", lines.join("\n"));
}
