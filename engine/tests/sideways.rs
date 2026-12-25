//! Games whose parts stand side by side on a phone held sideways (`sideways` in the script, and `fold.rs`): whatever shows, all
//! that can be pressed is on the screen, apart from the rest, and is pressed where it's seen.

mod common;
use common::*;
use fabric_engine_web::{Item, Kind, Player, PointerPhase};

/// How much shows beside a view on three phones: a narrow, a usual, and a long one.
fn phones(high: f32) -> [f32; 3] {
    [1.6, 1.9, 2.15].map(|across| (across * high - 1.0) / 2.0)
}

fn overlap([x, y, w, h]: [f32; 4], [x2, y2, w2, h2]: [f32; 4]) -> bool {
    (x + w).min(x2 + w2) - x.max(x2) > 0.002 && (y + h).min(y2 + h2) - y.max(y2) > 0.002
}

/// Checks what shows now. True when its parts are side by side.
fn check(id: &str, player: &Player, beside: f32) -> bool {
    let spots: Vec<_> = player.spots().iter().map(|s| (s.id.clone(), [s.x, s.y, s.w, s.h])).collect();
    let board = player.board().map(|b| [b.x, b.y, b.w, b.h]);
    let places: Vec<_> = spots.into_iter().chain(board.map(|b| ("the grid".to_string(), b))).collect();
    for (i, (name, own)) in places.iter().enumerate() {
        let seen = player.shown_at(*own);
        let [x, y, w, h] = seen;
        assert!(x > -beside - 0.001 && x + w < 1.001 + beside && y > -0.001 && y + h < player.height() + 0.001, "{id}: {name} leaves the screen at {seen:?}, with {beside} beside");
        let (middle, back) = ([own[0] + own[2] / 2.0, own[1] + own[3] / 2.0], player.under([x + w / 2.0, y + h / 2.0]));
        assert!((middle[0] - back[0]).hypot(middle[1] - back[1]) < 0.001, "{id}: a press on {name} lands at {back:?} rather than {middle:?}");
        for (other, theirs) in &places[..i] {
            assert!(overlap(*own, *theirs) || !overlap(seen, player.shown_at(*theirs)), "{id}: {name} covers {other}, with {beside} beside");
        }
    }
    player.is_sideways()
}

#[test]
fn parts_side_by_side_stay_on_the_screen_apart_and_can_be_pressed() {
    let games: Vec<String> = games().into_iter().map(|g| g.0).filter(|id| read(id, "script.rhai").contains("fn sideways()")).collect();
    assert!(games.len() > 5);
    many(games.len(), |i| {
        let id = &games[i];
        let mut player = open(id, 0, 5).unwrap();
        let phones = phones(player.height());
        player.set_demo(true);
        let mut apart = [false; 3];
        for step in 0..240 {
            player.frame(0.05).unwrap();
            // (Each moment on one phone, so all three see the whole of it)
            if step % 5 == 0 {
                let k = step / 5 % 3;
                player.set_spare([phones[k], 0.0]).unwrap();
                apart[k] |= check(id, &player, phones[k]);
                player.items(false).unwrap();
            }
        }
        // (A nearly square screen may not have the room)
        assert_eq!(apart[1..], [true; 2], "{id} is never side by side on one of the phones");
        player.set_spare([0.0, 0.3]).unwrap();
        assert!(!player.is_sideways(), "{id} changes on a phone held upright");
    });
}

#[test]
fn a_finger_chooses_squares_and_digits_where_they_show() {
    let mut player = open("sudoku", 0, 3).unwrap();
    player.set_spare([phones(player.height())[1], 0.0]).unwrap();
    let press = |player: &mut Player, [x, y, w, h]: [f32; 4]| {
        let [x, y, w, h] = player.shown_at([x, y, w, h]);
        player.touch(0, PointerPhase::Down, x + w / 2.0, y + h / 2.0).unwrap();
        player.touch(0, PointerPhase::Up, x + w / 2.0, y + h / 2.0).unwrap();
    };
    let givens = player.state()["givens"].clone();
    let (row, col) = (0..81).map(|i| (i / 9, i % 9)).find(|&(r, c)| r > 4 && givens[r][c] == 0).unwrap();
    let grid = player.board().unwrap();
    let (x, y) = grid.middle(row, col);
    press(&mut player, [x, y, 0.0, 0.0]);
    assert_eq!((player.state()["row"].as_u64(), player.state()["col"].as_u64()), (Some(row as u64), Some(col as u64)));
    for digit in ["9", "2"] {
        let key = player.spots().iter().find(|s| s.id == digit).map(|s| [s.x, s.y, s.w, s.h]).unwrap();
        press(&mut player, key);
        assert_eq!(player.state()["digits"][row][col].to_string(), digit);
    }
}

#[test]
fn a_card_is_carried_from_one_part_to_another_under_the_finger() {
    let mut player = open("freecell", 0, 3).unwrap();
    player.set_spare([phones(player.height())[1], 0.0]).unwrap();
    player.items(false).unwrap();
    let place = |player: &Player, id: &str| player.spots().iter().find(|s| s.id == id).map(|s| player.shown_at([s.x, s.y, s.w, s.h])).unwrap();
    let last = player.spots().iter().rev().find(|s| s.id.starts_with("c0-")).unwrap().id.clone();
    let (from, cell) = (place(&player, &last), place(&player, "f2"));
    let middle = |[x, y, w, h]: [f32; 4]| [x + w / 2.0, y + h / 2.0];
    let (start, end) = (middle(from), middle(cell));
    player.touch(0, PointerPhase::Down, start[0], start[1]).unwrap();
    for step in 1..=20 {
        let part = step as f32 / 20.0;
        let at = [start[0] + (end[0] - start[0]) * part, start[1] + (end[1] - start[1]) * part];
        player.touch(0, PointerPhase::Move, at[0], at[1]).unwrap();
        // The card's edge is drawn last, over all else, and never leaves the finger
        let items = player.items(false).unwrap();
        let near = items.iter().rev().take(20).any(|item| matches!(item, Item::Shape(s) if s.kind == Kind::Rect && (s.x + s.w / 2.0 - at[0]).abs() < 0.03 && (s.y + s.h / 2.0 - at[1]).abs() < 0.03));
        assert!(near, "The card isn't under the finger {part} of the way");
    }
    player.touch(0, PointerPhase::Up, end[0], end[1]).unwrap();
    assert!(player.state()["cells"][2].as_i64().unwrap() >= 0, "It isn't in the cell it was dropped on");
}

#[test]
fn what_stands_in_the_scene_is_pressed_where_it_shows() {
    let mut player = open("goo-dice", 0, 3).unwrap();
    let phone = phones(player.height())[1];
    player.set_spare([phone, 0.0]).unwrap();
    let press = |player: &mut Player, id: &str| {
        let [x, y, w, h] = player.spots().iter().find(|s| s.id == id).map(|s| player.shown_at([s.x, s.y, s.w, s.h])).unwrap();
        player.touch(0, PointerPhase::Down, x + w / 2.0, y + h / 2.0).unwrap();
        player.touch(0, PointerPhase::Up, x + w / 2.0, y + h / 2.0).unwrap();
        x + w / 2.0
    };
    press(&mut player, "roll");
    for _ in 0..40 {
        player.frame(0.05).unwrap();
    }
    let sheet = player.spots().iter().find(|s| s.id == "roll").map(|s| player.shown_at([s.x, s.y, s.w, s.h])).unwrap();
    let across = press(&mut player, "die3");
    assert!(across > sheet[0] + sheet[2] && across < 1.0 + phone, "The die shows at {across}, not beside the sheet");
    let kept: Vec<bool> = (0..5).map(|i| player.state()["dice"][i]["kept"].as_bool().unwrap()).collect();
    assert_eq!(kept, [false, false, true, false, false]);
}
