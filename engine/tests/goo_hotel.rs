//! Goo Hotel: every night has exactly one answer by the wishes as they're worked out here on their own, hints get there from
//! anywhere without a guess, and handing out keys at random earns little.

mod common;
use common::{map_of, moment, open, press, press_spot, read};
use fabric_engine_web::{Player, PointerPhase, Random};
use serde_json::{Value, json};
use std::collections::BTreeSet;

struct Clue { what: String, who: usize, x: usize }
struct Hotel { cols: usize, feats: Vec<i64>, guests: Vec<usize>, clues: Vec<Clue>, answer: Vec<usize> }

fn hotel(game: &Player) -> Hotel {
    let plan = &game.state()["plan"];
    let list = |name: &str| plan[name].as_array().unwrap().iter().map(|v| v.as_u64().unwrap() as usize).collect();
    Hotel {
        cols: plan["c"].as_u64().unwrap() as usize,
        feats: plan["feats"].as_array().unwrap().iter().map(|v| v.as_i64().unwrap()).collect(),
        guests: list("cast"),
        answer: list("answer"),
        clues: plan["clues"].as_array().unwrap().iter().map(|c| Clue { what: c[0].as_str().unwrap().into(), who: c[1].as_u64().unwrap() as usize, x: c[2].as_u64().unwrap() as usize }).collect(),
    }
}

impl Hotel {
    /// Whether a wish is met, or None while somebody it's about has no room.
    fn met(&self, clue: &Clue, at: &[Option<usize>]) -> Option<bool> {
        let room = at[clue.who]?;
        let (floor, col) = (room / self.cols, room % self.cols);
        let end = col == 0 || col + 1 == self.cols;
        Some(match clue.what.as_str() {
            "floor" => floor == clue.x,
            "nofloor" => floor != clue.x,
            "end" => end,
            "noend" => !end,
            "has" => self.feats[room] == clue.x as i64,
            "hasnt" => self.feats[room] != clue.x as i64,
            "by" => (col > 0 && self.feats[room - 1] == clue.x as i64) || (col + 1 < self.cols && self.feats[room + 1] == clue.x as i64),
            what => {
                let other = at[clue.x]?;
                let (up, over) = (other / self.cols, other % self.cols);
                let beside = up == floor && over.abs_diff(col) == 1;
                match what {
                    "next" => beside,
                    "gap" => up == floor && over.abs_diff(col) == 2,
                    "apart" => !beside,
                    "over" => over == col && floor == up + 1,
                    "higher" => floor > up,
                    "same" => floor == up,
                    "other" => floor != up,
                    _ => panic!("what's {what}?"),
                }
            }
        })
    }
    fn fine(&self, at: &[Option<usize>]) -> bool { self.clues.iter().all(|c| self.met(c, at) != Some(false)) }
    /// Every way to give everybody a room, up to two.
    fn ways(&self, at: &mut Vec<Option<usize>>, found: &mut Vec<Vec<usize>>) {
        // The guest with the fewest rooms left goes first
        let mut best: Option<(usize, Vec<usize>)> = None;
        for guest in 0..at.len() {
            if at[guest].is_some() { continue; }
            let mut rooms = Vec::new();
            for room in 0..self.feats.len() {
                if self.feats[room] == -2 || at.contains(&Some(room)) { continue; }
                at[guest] = Some(room);
                if self.fine(at) { rooms.push(room); }
                at[guest] = None;
            }
            if best.as_ref().is_none_or(|b| rooms.len() < b.1.len()) { best = Some((guest, rooms)); }
        }
        let Some((guest, rooms)) = best else { found.push(at.iter().map(|r| r.unwrap()).collect()); return };
        for room in rooms {
            if found.len() < 2 { at[guest] = Some(room); self.ways(at, found); at[guest] = None; }
        }
    }
}

fn at_night(night: i64) -> Player {
    let mut game = open("goo-hotel", 0, 5).unwrap();
    let data: Value = serde_json::from_str(&read("goo-hotel", "game.json")).unwrap();
    let told: Vec<_> = data["content"]["tale"].as_object().unwrap().keys().cloned().collect();
    let mut trek = map_of(night.max(1), 0);
    trek["level"] = json!(night.max(1));
    trek["stars"] = json!(vec![1; night.max(1) as usize - 1]);
    game.act(&json!(["set", { "talk": [], "told": told, "trek": trek }])).unwrap();
    press_spot(&mut game, if night == 0 { "today" } else { "play" });
    assert_eq!(game.state()["trek"]["level"], night);
    game
}
fn frames(game: &mut Player, many: usize) { for _ in 0..many { game.frame(0.05).unwrap(); moment(game); } }
fn at(game: &Player) -> Vec<Option<usize>> { game.state()["at"].as_array().unwrap().iter().map(|r| r.as_u64().map(|r| r as usize)).collect() }
fn put(game: &mut Player, guest: usize, room: usize) {
    let id = match at(game)[guest] { Some(now) => format!("r{now}"), None => format!("g{guest}") };
    if game.state()["chosen"] != guest { press_spot(game, &id); }
    press_spot(game, &format!("r{room}"));
}
fn stars(game: &Player) -> i64 { game.state()["won"].as_i64().unwrap() }

fn each(nights: impl Iterator<Item = i64>, check: impl Fn(i64) + Sync) {
    let all: Vec<_> = nights.collect();
    std::thread::scope(|scope| for part in all.chunks(all.len().div_ceil(4)) { let check = &check; scope.spawn(move || part.iter().for_each(|&n| check(n))); });
}

#[test]
fn every_night_has_exactly_one_answer() {
    each((1..=100).chain([0]), |night| {
        let game = at_night(night);
        let hotel = hotel(&game);
        let mut found = Vec::new();
        hotel.ways(&mut vec![None; hotel.guests.len()], &mut found);
        assert_eq!(found, [hotel.answer.clone()], "night {night}");
        let once: BTreeSet<_> = hotel.guests.iter().collect();
        assert_eq!(once.len(), hotel.guests.len(), "night {night} has a guest twice");
        assert_eq!(hotel.guests.len(), hotel.feats.iter().filter(|&&f| f != -2).count(), "night {night} has a room for each");
    });
}

#[test]
fn frosty_never_sleeps_beside_fiery_and_each_hotel_brings_new_wishes() {
    let mut seen: Vec<BTreeSet<String>> = vec![BTreeSet::new(); 4];
    let mut most = [0; 4];
    for night in 1..=40 {
        let hotel = hotel(&at_night(night));
        let place = |id: usize| hotel.guests.iter().position(|&g| g == id);
        if let (Some(brr), Some(ember)) = (place(0), place(1)) {
            assert!(hotel.clues.iter().any(|c| c.what == "apart" && ((c.who, c.x) == (brr, ember) || (c.who, c.x) == (ember, brr))), "night {night}");
        }
        let land = (night as usize - 1) / 10;
        most[land] = most[land].max(hotel.guests.len());
        seen[land].extend(hotel.clues.iter().map(|c| c.what.clone()));
    }
    let news = [vec!["has", "hasnt", "apart", "end", "floor"], vec!["next", "nofloor", "by"], vec!["over", "higher", "gap"], vec!["same", "other"]];
    for (land, news) in news.iter().enumerate() {
        for what in news {
            assert!(seen[land].contains(*what), "hotel {land} never has {what}");
            assert!(seen[..land].iter().all(|s| !s.contains(*what)), "{what} comes before hotel {land}");
        }
    }
    assert!(most[0] < most[1] && most[3] > most[2], "{most:?}");
}

/// Hints alone: each says something, points at the right room, and gives a reason that's true.
#[test]
fn hints_lead_home_from_anywhere() {
    each((1..=70).chain([0]), |night| {
        let mut game = at_night(night);
        let hotel = hotel(&game);
        let mut random = Random::new(night as u64 + 11);
        // Some guests are anywhere at first
        for guest in 0..hotel.guests.len() / 2 {
            let open: Vec<_> = (0..hotel.feats.len()).filter(|&r| hotel.feats[r] != -2).collect();
            let room = open[random.below(open.len() as i64 as _) as usize];
            if at(&game)[guest] != Some(room) { put(&mut game, guest, room); }
        }
        for _ in 0..hotel.guests.len() * 2 + 2 {
            if stars(&game) > 0 { break; }
            press_spot(&mut game, "hint");
            let tip = game.state()["tip"].clone();
            assert!(tip["lines"].as_array().is_some_and(|l| !l.is_empty() && l.len() <= 6), "night {night} has no hint: {tip}, {:?}", at(&game));
            let (guest, room) = (tip["guest"].as_u64().unwrap() as usize, tip["room"].as_u64().unwrap() as usize);
            assert_eq!(hotel.answer[guest] == room, tip["wrong"] == false, "night {night}");
            press_spot(&mut game, "hint");
            assert_eq!(at(&game)[guest], (tip["wrong"] == false).then_some(room));
        }
        assert!(stars(&game) > 0, "night {night}: hints don't get there");
    });
}

#[test]
fn thinking_earns_three_stars_and_random_keys_earn_few() {
    let (mut careful, mut careless) = (0, 0);
    for night in 1..=40 {
        let mut game = at_night(night);
        let answer = hotel(&game).answer;
        for (guest, &room) in answer.iter().enumerate() { if at(&game)[guest] != Some(room) { put(&mut game, guest, room); } }
        assert_eq!(stars(&game), 3, "night {night}");
        careful += 3;
        frames(&mut game, 60);
        assert_eq!(game.state()["trek"]["screen"], "end");
        // Somebody who tries rooms until nobody complains
        let mut game = at_night(night);
        let mut random = Random::new(night as u64);
        let open: Vec<_> = { let h = hotel(&game); (0..h.feats.len()).filter(|&r| h.feats[r] != -2).collect() };
        for _ in 0..60 {
            if stars(&game) > 0 { break; }
            let guest = random.below(answer.len() as _) as usize;
            let room = open[random.below(open.len() as _) as usize];
            if at(&game)[guest] != Some(room) { put(&mut game, guest, room); }
        }
        careless += stars(&game);
        // Still able to finish
        if stars(&game) == 0 { for (guest, &room) in answer.iter().enumerate() { if stars(&game) == 0 && at(&game)[guest] != Some(room) { put(&mut game, guest, room); } } }
        assert!(stars(&game) > 0, "night {night} is stuck");
    }
    println!("careful {careful}, careless {careless}");
    assert!(careless * 5 < careful, "careless play gets {careless} stars, careful {careful}");
}

/// On mixed-up nights everybody is in bed already, some of them in the right room, and trading rooms sorts it out in the
/// fewest moves the stars count from.
#[test]
fn mixed_up_keys_are_sorted_out_by_trading_rooms() {
    for night in [15, 25, 35, 41, 45] {
        let mut game = at_night(night);
        let answer = hotel(&game).answer;
        let begun: Vec<_> = at(&game).into_iter().map(|r| r.expect("everybody has a room")).collect();
        let wrong = (0..answer.len()).filter(|&g| begun[g] != answer[g]).count();
        assert!(wrong >= 6 && wrong <= answer.len() && begun.iter().collect::<BTreeSet<_>>().len() == answer.len(), "night {night}: {begun:?}");
        for (guest, &room) in answer.iter().enumerate() { if at(&game)[guest] != Some(room) { put(&mut game, guest, room); } }
        assert_eq!((stars(&game), &game.state()["moves"], &game.state()["least"]), (3, &json!(wrong / 3 * 2), &json!(wrong / 3 * 2)), "night {night}");
    }
    assert!(at(&at_night(16)).iter().all(|r| r.is_none()));
}

/// What's drawn where agrees with the wishes: higher floors are higher up, and rooms beside each other are side by side.
#[test]
fn rooms_are_where_the_wishes_say() {
    for night in [1, 4, 8, 18, 28, 38] {
        let game = at_night(night);
        let hotel = hotel(&game);
        let place = |room: usize| game.spots().iter().find(|s| s.id == format!("r{room}")).map(|s| s.middle());
        for a in 0..hotel.feats.len() { for b in 0..a {
            let (Some(pa), Some(pb)) = (place(a), place(b)) else { continue };
            assert_eq!(pa.1 < pb.1 - 0.05, a / hotel.cols > b / hotel.cols, "night {night}, rooms {a} and {b}");
            assert_eq!(pa.0 > pb.0 + 0.05, a % hotel.cols > b % hotel.cols, "night {night}, rooms {a} and {b}");
        } }
        // Nobody waits under a button, and no two in the same place
        let spots: Vec<_> = game.spots().iter().filter(|s| s.id != "street").collect();
        for a in &spots { for b in &spots { if a.id < b.id { let (p, q) = (a.middle(), b.middle()); assert!((p.0 - q.0).abs() > 0.05 || (p.1 - q.1).abs() > 0.05, "night {night}: {} is on {}", a.id, b.id); } } }
    }
}

#[test]
fn at_any_width_nothing_lies_over_anything_else_or_past_the_screen() {
    for beside in [0.0_f32, 0.4, 0.8, 1.07, 1.6] {
        for night in [2, 8, 38] {
            let mut game = at_night(night);
            game.set_spare([beside, 0.0]).unwrap();
            let answer = hotel(&game).answer;
            put(&mut game, 0, answer[0]);
            press_spot(&mut game, "g1");
            let a = if beside < 0.75 { 0.0 } else { beside };
            // (The street is behind whoever waits in it)
            let spots: Vec<_> = game.spots().iter().filter(|s| s.id != "street").map(|s| (s.id.clone(), s.x, s.y, s.w, s.h)).collect();
            for (i, s) in spots.iter().enumerate() {
                assert!(s.1 >= -a - 0.04 && s.1 + s.3 <= 1.04 + a && s.2 >= 0.0 && s.2 + s.4 <= 1.6, "night {night} at {beside}: {s:?}");
                for o in &spots[i + 1..] {
                    // (Those who wait stand close together, some before others and all of them well in sight)
                    let near = if s.0.starts_with('g') && o.0.starts_with('g') { 0.5 } else { 1.0 };
                    let over = |a: f32, aw: f32, b: f32, bw: f32| (a + aw / 2.0 - b - bw / 2.0).abs() < (aw + bw) / 2.0 * near - 0.001;
                    let door = s.0.starts_with('r') && o.0.starts_with('g') || s.0.starts_with('g') && o.0.starts_with('r');
                    assert!(door || !(over(s.1, s.3, o.1, o.3) && over(s.2, s.4, o.2, o.4)), "night {night} at {beside}: {s:?} over {o:?}");
                }
            }
            // And it's played the same way there
            for (guest, &room) in answer.iter().enumerate() { if at(&game)[guest] != Some(room) { put(&mut game, guest, room); } }
            assert_eq!(stars(&game), 3, "night {night} at {beside}");
        }
    }
}

/// Upright, and beside the hotel's words on a phone held sideways.
#[test]
fn a_finger_carries_guests_in_and_out() {
    let mut game = at_night(8);
    let middle = |game: &Player, id: &str| game.spots().iter().find(|s| s.id == id).unwrap().middle();
    let mut carry = |from: &str, to: (f32, f32)| {
        let (x, y) = middle(&game, from);
        game.pointer(PointerPhase::Down, x, y).unwrap();
        for i in 1..=6 { game.pointer(PointerPhase::Move, x + (to.0 - x) * i as f32 / 6.0, y + (to.1 - y) * i as f32 / 6.0).unwrap(); game.frame(0.02).unwrap(); }
        game.pointer(PointerPhase::Up, to.0, to.1).unwrap();
        at(&game)
    };
    let game2 = at_night(8);
    let (one, two, street) = (middle(&game2, "r1"), middle(&game2, "r2"), (0.5, 1.12));
    assert_eq!(carry("g0", one)[0], Some(1));
    assert_eq!(carry("g3", two)[3], Some(2));
    // Onto somebody else's room, the two change places
    let now = carry("r1", two);
    assert_eq!((now[0], now[3]), (Some(2), Some(1)));
    assert_eq!(carry("r2", street)[0], None);
    let mut game = at_night(8);
    game.set_spare([1.07, 0.0]).unwrap();
    let (from, to) = (middle(&game, "g0"), middle(&game, "r1"));
    assert!(to.0 < 0.0, "the hotel is at the left");
    game.pointer(PointerPhase::Down, from.0, from.1).unwrap();
    for i in 1..=6 { game.pointer(PointerPhase::Move, from.0 + (to.0 - from.0) * i as f32 / 6.0, from.1 + (to.1 - from.1) * i as f32 / 6.0).unwrap(); game.frame(0.02).unwrap(); }
    game.pointer(PointerPhase::Up, to.0, to.1).unwrap();
    assert_eq!(at(&game)[0], Some(1));
}

#[test]
fn marks_keys_and_saves_work() {
    let mut game = at_night(8);
    press_spot(&mut game, "g1");
    press_spot(&mut game, "maybe");
    press_spot(&mut game, "r0");
    press_spot(&mut game, "r4");
    assert_eq!(game.state()["marks"][1], 17);
    assert_eq!(at(&game)[1], None);
    press_spot(&mut game, "maybe");
    press_spot(&mut game, "r4");
    assert_eq!(at(&game)[1], Some(4));
    let saved = game.save();
    let mut later = open("goo-hotel", 0, 5).unwrap();
    assert!(later.restore(&saved).unwrap());
    assert_eq!(later.state(), game.state());
    let answer = hotel(&later).answer;
    for (guest, &room) in answer.iter().enumerate() { if at(&later)[guest] != Some(room) { put(&mut later, guest, room); } }
    assert!(stars(&later) > 0);
    // The keyboard alone picks a guest and gives it a room
    let mut game = at_night(1);
    for _ in 0..30 { if at(&game).iter().any(|r| r.is_some()) { break; } game.key("Enter").unwrap(); game.key_up("Enter"); game.key("ArrowUp").unwrap(); game.key_up("ArrowUp"); }
    assert!(at(&game).iter().any(|r| r.is_some()), "no guest gets in by keyboard");
}

#[test]
fn todays_night_is_the_same_for_everybody() {
    let (one, two) = (at_night(0), { let mut game = open("goo-hotel", 0, 77).unwrap(); while game.spots().iter().any(|s| s.id == "skip") { press_spot(&mut game, "skip"); } press_spot(&mut game, "today"); game });
    assert_eq!(one.state()["plan"], two.state()["plan"]);
}

#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-hotel", || {
        let mut game = at_night(2);
        let answer = hotel(&game).answer;
        moment(&game);
        for (guest, &room) in answer.iter().enumerate() { put(&mut game, guest, room); }
        frames(&mut game, 70);
        press(&mut game, 0.01, 1.59);
    });
}
#[test]
#[ignore]
fn show_plans() { for n in [3, 5, 8, 28, 38] { let g = at_night(n); println!("{n} {}", g.state()["plan"]); } }

/// How long rounds take to make, for looking at by hand.
#[test]
#[ignore]
fn show_times() { for level in [1, 10, 20, 30, 38, 40, 41, 42, 44, 45, 0] { let now = std::time::Instant::now(); at_night(level); println!("time {level} {} ms", now.elapsed().as_millis()); } }
