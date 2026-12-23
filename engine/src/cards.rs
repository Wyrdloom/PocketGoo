//! Playing cards for scripts. A card is a number from 0 to 51: 13 spades, hearts, clubs, and then diamonds, each from the
//! ace to the king.

use crate::script::{Made, World};
use crate::shape::{Align, Item, Kind, Shape};

const RANKS: [&str; 13] = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"];
const NAMES: [&str; 13] = ["Ace", "2", "3", "4", "5", "6", "7", "8", "9", "10", "Jack", "Queen", "King"];
const SUITS: [&str; 4] = ["spades", "hearts", "clubs", "diamonds"];
const RED: &str = "#c4202c";
const BLACK: &str = "#2b2433";

pub fn name(card: i64) -> Made<String> {
    let card = check(card)?;
    Ok(format!("{} of {}", NAMES[card % 13], SUITS[card / 13]))
}

fn check(card: i64) -> Made<usize> {
    usize::try_from(card).ok().filter(|c| *c < 52).ok_or_else(|| format!("{card} isn't a card, which is a number from 0 to 51").into())
}

/// A suit's sign, filling a square.
fn sign(world: &World, suit: usize, x: f32, y: f32, size: f32) -> Made<()> {
    let ink = if suit % 2 == 1 { RED } else { BLACK };
    let oval = |px: f32, py: f32, side: f32| world.shape(Kind::Oval, true, [x + px * size, y + py * size, side * size, side * size, 0.0], 0.0, ink);
    let corners = |points: [[f32; 2]; 3], outer: u8| -> Made<()> {
        let [a, b, c] = points.map(|[px, py]| [x + px * size, y + py * size]);
        world.add(Item::Shape(Shape { kind: Kind::Corners, x: a[0], y: a[1], w: b[0], h: b[1], third: c, outer, plain: true, color: world.color(ink)?, ..Shape::default() }))
    };
    match suit {
        0 => {
            corners([[0.5, 0.0], [0.97, 0.52], [0.03, 0.52]], 7)?;
            oval(0.0, 0.32, 0.52)?;
            oval(0.48, 0.32, 0.52)?;
            corners([[0.5, 0.5], [0.74, 1.0], [0.26, 1.0]], 7)
        }
        1 => {
            oval(0.0, 0.05, 0.54)?;
            oval(0.46, 0.05, 0.54)?;
            corners([[0.05, 0.47], [0.95, 0.47], [0.5, 1.0]], 7)
        }
        2 => {
            oval(0.26, 0.0, 0.48)?;
            oval(0.0, 0.36, 0.48)?;
            oval(0.52, 0.36, 0.48)?;
            corners([[0.5, 0.4], [0.74, 1.0], [0.26, 1.0]], 7)
        }
        _ => {
            corners([[0.5, 0.0], [0.9, 0.5], [0.1, 0.5]], 6)?;
            corners([[0.1, 0.5], [0.9, 0.5], [0.5, 1.0]], 3)
        }
    }
}

/// A card's edge, and the shadow it casts on what's under it.
fn paper(world: &World, [x, y, w, h]: [f32; 4]) -> Made<()> {
    let lift = world.lift.get().max(w * 0.02);
    world.add(Item::Shape(Shape { x, y, w, h, round: w * 0.1, plain: true, lift, color: world.color("#8d8296")?, ..Shape::default() }))
}

/// A card's face. Its corner still says what it is when another card covers the rest.
pub fn face(world: &World, card: i64, [x, y, w, h]: [f32; 4]) -> Made<()> {
    let card = check(card)?;
    let (rank, suit) = (card % 13, card / 13);
    let edge = w * 0.02;
    paper(world, [x, y, w, h])?;
    world.shape(Kind::Rect, true, [x + edge, y + edge, w - edge * 2.0, h - edge * 2.0, w * 0.08], 0.0, "#fffdf7")?;
    let ink = if suit % 2 == 1 { RED } else { BLACK };
    world.text(RANKS[rank], [x + w * 0.29, y + w * 0.24, w * 0.4], Align::Center, [0.0; 2], ink)?;
    sign(world, suit, x + w * 0.58, y + w * 0.09, w * 0.3)?;
    let big = (w * 0.56).min((h - w * 0.5) * 0.85);
    sign(world, suit, x + (w - big) / 2.0, y + w * 0.46 + (h - w * 0.5 - big) / 2.0, big)
}

/// How far above the table a card on its way is.
const FLYING: f32 = 0.022;

/// A card that glides to its place whenever that changes. One not seen before comes from `from`.
pub fn go(world: &World, card: i64, [x, y, w, h]: [f32; 4], from: [f32; 2]) -> Made<()> {
    let mut effects = world.effects.borrow_mut();
    let at = [effects.glide_new(&format!("card {card} x"), from[0], x), effects.glide_new(&format!("card {card} y"), from[1], y)];
    drop(effects);
    if (at[0] - x).hypot(at[1] - y) < 0.003 {
        return face(world, card, [x, y, w, h]);
    }
    check(card)?;
    world.flying.borrow_mut().push((card, [at[0], at[1], w, h]));
    Ok(())
}

/// A card held by the player, which glides on from here once it's let go.
pub fn hold(world: &World, card: i64, place: [f32; 4]) -> Made<()> {
    let mut effects = world.effects.borrow_mut();
    effects.place(&format!("card {card} x"), place[0]);
    effects.place(&format!("card {card} y"), place[1]);
    drop(effects);
    world.flying.borrow_mut().push((card, place));
    Ok(())
}

/// Draws the cards on their way, over everything else.
pub fn fly(world: &World) -> Made<()> {
    world.lift.set(FLYING);
    for (card, place) in world.flying.take() {
        face(world, card, place)?;
    }
    world.lift.set(0.0);
    Ok(())
}

pub fn back(world: &World, [x, y, w, h]: [f32; 4]) -> Made<()> {
    let edge = w * 0.02;
    paper(world, [x, y, w, h])?;
    for (inset, color) in [(edge, "#fffdf7"), (w * 0.09, "#b3323f"), (w * 0.2, "#d9606c"), (w * 0.3, "#b3323f")] {
        world.shape(Kind::Rect, true, [x + inset, y + inset, w - inset * 2.0, h - inset * 2.0, (w * 0.1 - inset * 0.3).max(w * 0.03)], 0.0, color)?;
    }
    Ok(())
}
