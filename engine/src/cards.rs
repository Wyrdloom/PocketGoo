//! Playing cards for scripts. A card is a number from 0 to 51: 13 spades, hearts, clubs, and then diamonds, each from the
//! ace to the king. Those from 52 on are the same cards of a second deck, and so on up to eight, so games with several decks can
//! tell two of the same card apart.

use crate::script::{Made, World};
use crate::shape::{Align, Item, Kind, Shape};
use rhai::Map;

const RANKS: [&str; 13] = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"];
const NAMES: [&str; 13] = ["Ace", "2", "3", "4", "5", "6", "7", "8", "9", "10", "Jack", "Queen", "King"];
const SUITS: [&str; 4] = ["spades", "hearts", "clubs", "diamonds"];
/// The most decks a game can have.
const DECKS: usize = 8;
const RED: &str = "#c4202c";
const BLACK: &str = "#2b2433";

pub fn name(card: i64) -> Made<String> {
    let card = check(card)?;
    Ok(format!("{} of {}", NAMES[card % 13], SUITS[card / 13]))
}

fn check(card: i64) -> Made<usize> {
    usize::try_from(card).ok().filter(|c| *c < 52 * DECKS).map(|c| c % 52).ok_or_else(|| format!("{card} isn't a card, which is a number from 0 to 51, or 52 more for each deck after the first").into())
}

/// A suit's sign, filling a square.
fn sign(world: &World, suit: usize, plain: bool, x: f32, y: f32, size: f32) -> Made<()> {
    let (name, ink) = [("spade", BLACK), ("heart", RED), ("club", BLACK), ("diamond", RED)][suit];
    world.sign(name, plain, [x, y, size, size, 0.0], ink)
}

/// A goo in a box. One with a name blinks and glances about by itself, and all of them breathe a little.
fn goo(world: &World, name: &str, [x, y, w, h]: [f32; 4], color: &str, mood: &str) -> Made<()> {
    let mut map = Map::new();
    for (name, value) in [("x", x), ("y", y), ("w", w), ("h", h), ("loose", 0.6), ("clear", 0.5)] {
        map.insert(name.into(), f64::from(value).into());
    }
    if !name.is_empty() {
        map.insert("name".into(), name.into());
    }
    map.insert("color".into(), color.into());
    map.insert("mood".into(), mood.into());
    world.goo(&map)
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
    sign(world, suit, true, x + w * 0.57, y + w * 0.09, w * 0.32)?;
    let big = (w * 0.6).min((h - w * 0.5) * 0.85);
    let (left, top) = (x + (w - big) / 2.0, y + w * 0.46 + (h - w * 0.5 - big) / 2.0);
    if rank < 10 {
        return sign(world, suit, false, left, top, big);
    }
    // The jack, the queen, and the king are goos, told apart by what they wear.
    goo(world, &format!("card {card}"), [left, top + big * 0.14, big, big * 0.86], if suit % 2 == 1 { "#f0655c" } else { "#7d74a0" }, ["happy", "joy", ""][rank - 10])?;
    match rank {
        10 => world.sign("leaf", false, [left + big * 0.46, top - big * 0.16, big * 0.24, big * 0.42, 28.0], "#5cb85c"),
        11 => {
            world.sign("flower", false, [left + big * 0.56, top - big * 0.06, big * 0.4, big * 0.4, 0.0], "#ff9ccb")?;
            world.shape(Kind::Oval, false, [left + big * 0.69, top + big * 0.07, big * 0.14, big * 0.14, 0.0], 0.0, "#ffd45c")
        }
        _ => world.sign("crown", false, [left + big * 0.2, top - big * 0.2, big * 0.6, big * 0.44, 0.0], "#f7b916"),
    }
}

/// How far above the table a card on its way is.
const FLYING: f32 = 0.022;

/// A card that glides to its place whenever that changes. One not seen before comes from `from`.
pub fn go(world: &World, card: i64, own: [f32; 4], from: [f32; 2]) -> Made<()> {
    // (With the view's parts side by side, it goes straight across the screen)
    let (place, from) = world.fold.borrow().as_ref().map_or((own, from), |fold| {
        let [left, top, ..] = fold.out([from[0], from[1], own[2], own[3]]);
        (fold.out(own), [left, top])
    });
    let [x, y, w, h] = place;
    let mut effects = world.effects.borrow_mut();
    let at = [effects.glide_new(&format!("card {card} x"), from[0], x), effects.glide_new(&format!("card {card} y"), from[1], y)];
    drop(effects);
    if (at[0] - x).hypot(at[1] - y) < 0.003 {
        return face(world, card, own);
    }
    check(card)?;
    world.flying.borrow_mut().push((card, [at[0], at[1], w, h]));
    Ok(())
}

/// A card held by the player, which glides on from here once it's let go.
pub fn hold(world: &World, card: i64, place: [f32; 4]) -> Made<()> {
    let place = world.fold.borrow().as_ref().map_or(place, |fold| fold.box_of(world.carrier.get(), place));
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
    let start = world.items.borrow().len();
    for (card, place) in world.flying.take() {
        face(world, card, place)?;
    }
    // (They're where they show already)
    world.runs.borrow_mut().push((start, world.items.borrow().len(), None));
    world.lift.set(0.0);
    Ok(())
}

pub fn back(world: &World, [x, y, w, h]: [f32; 4]) -> Made<()> {
    let edge = w * 0.02;
    paper(world, [x, y, w, h])?;
    for (inset, color) in [(edge, "#fffdf7"), (w * 0.08, "#b3323f"), (w * 0.15, "#e58a90"), (w * 0.175, "#c23c49")] {
        world.shape(Kind::Rect, true, [x + inset, y + inset, w - inset * 2.0, h - inset * 2.0, (w * 0.1 - inset * 0.3).max(w * 0.03)], 0.0, color)?;
    }
    let size = w * 0.5;
    goo(world, "", [x + (w - size) / 2.0, y + (h - size) / 2.0, size, size], "#ee8d90", "sleepy")
}
