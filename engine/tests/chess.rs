//! Chess: the rules in the engine, the players it has, and the game itself.

mod common;

use common::*;
use fabric_engine_web::{
    Player, PointerPhase, Random,
    kit::chess::{End, Game, Judge, Mind, Position, START, Taste, Thought},
};
use serde_json::{Value, json};
use std::{collections::HashSet, thread};

const DAY: i64 = 20_811;

fn data() -> Value {
    serde_json::from_str(&read("chess", "game.json")).unwrap()
}

fn mind(foe: usize) -> Mind {
    let data = data();
    let m = &data["content"]["foes"][foe - 1]["mind"];
    let one = |name: &str, or: i64| m[name].as_i64().unwrap_or(or) as i32;
    Mind { most: one("most", 0) as u64, deep: one("deep", 0), loose: one("loose", 0), slips: one("slips", 0) as u32, taste: Taste { attack: one("attack", 100), pawns: one("pawns", 100), safety: one("safety", 100) } }
}

/* ---- The rules ---- */

#[test]
fn every_move_there_is_and_no_other() {
    // Known counts of all the games of some length, which come out wrong when any rule is
    for (from, deep, count) in [
        (START, 4, 197_281),
        ("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 3, 97_862),
        ("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 5, 674_624),
        ("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 4, 422_333),
        ("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 3, 62_379),
        ("r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10", 3, 89_890),
    ] {
        assert_eq!(Position::read(from).unwrap().count(deep), count, "{from}");
    }
}

#[test]
fn a_game_ends_when_it_should() {
    let end = |from: &str, moves: &str| Game::read(from, moves).unwrap().end();
    assert_eq!(end("", "f2f3 e7e5 g2g4 d8h4"), Some(End::Mate));
    assert_eq!(end("7k/8/8/8/6Q1/8/8/K7 b - - 0 1", ""), None);
    assert_eq!(end("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1", ""), Some(End::Stalemate));
    let around = "g1f3 g8f6 f3g1 f6g8";
    assert_eq!(end("", around), None);
    assert_eq!(end("", &format!("{around} {around}")), Some(End::Three));
    // (The same places with other rights to castle aren't the same position)
    let rooks = "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1";
    assert_eq!(end(rooks, "h1g1 h8g8 g1h1 g8h8 h1g1 h8g8 g1h1 g8h8 h1g1"), None);
    assert_eq!(end(rooks, "h1g1 h8g8 g1h1 g8h8 h1g1 h8g8 g1h1 g8h8 h1g1 h8g8"), Some(End::Three));
    assert_eq!(end("4k3/8/8/8/8/8/4P3/R3K3 w - - 98 80", "a1a2"), None);
    assert_eq!(end("4k3/8/8/8/8/8/4P3/R3K3 w - - 98 80", "a1a2 e8e7"), Some(End::Fifty));
    assert_eq!(end("4k3/8/8/8/8/8/4P3/R3K3 w - - 98 80", "e2e4 e8e7"), None);
    for (few, over) in [("4k3/8/8/8/8/8/8/4K3", true), ("4k3/8/8/8/8/8/8/4KB2", true), ("4k1n1/8/8/8/8/8/8/4K3", true), ("4kb2/8/8/8/8/8/8/2B1K3", true), ("4kb2/8/8/8/8/8/8/4KB2", false), ("4k3/7p/8/8/8/8/8/4K3", false), ("4k3/8/8/8/8/8/8/R3K3", false), ("4kn2/8/8/8/8/8/8/4KN2", false)] {
        assert_eq!(end(&format!("{few} w - - 0 1"), "") == Some(End::Few), over, "{few}");
    }
}

/* ---- The players ---- */

#[test]
fn thinking_in_slices_finds_the_same() {
    let game = Game::read("", "e2e4 e7e5 g1f3 b8c6 f1b5 g8f6 e1g1 f6e4").unwrap();
    let think = |slice: u64| {
        let mut thought = Thought::new(&game, Mind { most: 9_000, deep: 40, loose: 0, slips: 0, taste: Taste { attack: 100, pawns: 100, safety: 100 } });
        let mut slices = 1;
        while !thought.go(slice) {
            slices += 1;
        }
        (thought.choose(|_| 0).map(|(step, worth)| (step.to_string(), worth)), slices)
    };
    let (whole, one) = think(1_000_000);
    let (parts, many) = think(700);
    assert_eq!(whole, parts);
    assert!(one == 1 && many > 9, "{many} slices");
}

/// How a game between two players went for the first of them, in half points, and how many moves it had.
fn match_of(minds: [Mind; 2], random: &mut Random) -> (u32, usize) {
    let mut game = Game::read("", "").unwrap();
    // (Two moves by chance, so that no two games are the same)
    for _ in 0..2 {
        let all = game.now.moves();
        game.play(all[random.below(all.len())]);
    }
    loop {
        if let Some(end) = game.end() {
            return (if end != End::Mate { 1 } else if game.now.turn() == 0 { 0 } else { 2 }, game.moves.len());
        }
        assert!(game.moves.len() < 700, "a game that doesn't end");
        let mut thought = Thought::new(&game, minds[game.now.turn()]);
        thought.go(u64::MAX / 2);
        game.play(thought.choose(|below| random.below(below)).unwrap().0);
    }
}

#[test]
fn each_goo_plays_better_than_the_one_before() {
    let pairs: Vec<_> = (2..=6)
        .map(|foe| {
            thread::spawn(move || {
                // (The best two take a while, so both get a tenth of their time here)
                let few = |mut m: Mind| { if foe == 6 { m.most /= 10; } m };
                let (better, worse) = (few(mind(foe)), few(mind(foe - 1)));
                let mut random = Random::new(foe as u64);
                let games = if foe < 5 { 16 } else { 6 };
                let points: u32 = (0..games).map(|i| if i % 2 == 0 { match_of([better, worse], &mut random).0 } else { 2 - match_of([worse, better], &mut random).0 }).sum();
                println!("player {foe}: {points} of {}", games * 2);
                assert!(points >= games * 2 * 3 / 4, "player {foe} got {points} of {} against the one before", games * 2);
            })
        })
        .collect();
    for pair in pairs {
        pair.join().unwrap();
    }
}

#[test]
fn the_judge_finds_the_mistake() {
    // Plum leaves its queen where a bishop can take it, on its fourth move
    let game = Game::read("", "e2e4 e7e5 g1f3 b8c6 f1c4 d8g5 f3g5 g8f6").unwrap();
    let from = Position::read(START).unwrap();
    let mut judge = Judge::new(game);
    while !judge.go(5_000, &from) {}
    let moves = judge.moves();
    assert_eq!(moves.len(), 8);
    let worst = (0..8).max_by_key(|i| moves[*i].0).unwrap();
    assert_eq!(worst, 5, "{moves:?}");
    assert!(moves[5].0 > 500);
}

/* ---- The puzzles ---- */

fn puzzles(kind: &str) -> Vec<(String, String)> {
    let all = data()["content"][kind].as_array().unwrap().iter().flat_map(|l| l.as_array().unwrap().clone()).collect::<Vec<_>>();
    all.iter().map(|p| p.as_str().unwrap().split_once(' ').map(|(a, b)| (format!("{a} w - - 0 1"), b.to_string())).unwrap()).collect()
}

#[test]
fn every_puzzle_has_one_first_move() {
    let (days, more) = (puzzles("days"), puzzles("more"));
    assert!(days.len() >= 364 && days.len() % 7 == 0 && more.len() >= 100);
    let all: Vec<_> = days.into_iter().chain(more).collect();
    assert_eq!(all.iter().map(|p| &p.0).collect::<HashSet<_>>().len(), all.len());
    thread::scope(|scope| {
        for some in all.chunks(all.len() / 4 + 1) {
            scope.spawn(move || {
                for (board, key) in some {
                    let at = Position::read(board).unwrap();
                    assert!(at.mate_in_one().is_none(), "{board} is won in one move");
                    assert!(!at.is_check(), "{board} begins in check");
                    assert_eq!(at.mates_in_two().iter().map(ToString::to_string).collect::<Vec<_>>(), [key.clone()], "{board}");
                }
            });
        }
    });
}

/* ---- The game ---- */

fn begin() -> Player {
    let mut player = open("chess", 0, 3).unwrap();
    player.set_today(DAY);
    player.set_clock(DAY * 86_400);
    settle(&mut player);
    assert!(player.spots().iter().any(|s| s.id == "skip"), "the story begins");
    press_spot(&mut player, "skip");
    player
}

/// Lets a moment pass.
fn settle(player: &mut Player) {
    for _ in 0..30 {
        player.frame(0.02).unwrap();
    }
}

/// Lets time pass until something is so.
fn until(player: &mut Player, what: &str, so: impl Fn(&Value) -> bool) -> Value {
    for _ in 0..3_000 {
        let state = player.state();
        if so(&state) {
            return state;
        }
        player.frame(0.02).unwrap();
        player.animate(0.02);
    }
    panic!("never {what}: {}", player.state());
}

fn my_turn(state: &Value) -> bool {
    state["slide"].as_f64() == Some(0.0) && state["back_in"].as_f64().unwrap() <= 0.0 && (state["over"] == true || state["solved"] == true || state["now"]["turn"] == state["mine"] || state["mode"] == "two")
}

fn move_piece(player: &mut Player, step: &str) {
    press_spot(player, &step[..2]);
    assert_eq!(player.state()["from"], step[..2], "{step}");
    press_spot(player, &step[2..4]);
    if step.len() > 4 {
        press_spot(player, &format!("become_{}", &step[4..]));
    }
}

/// Plays a game to its end by pressing squares. True when it was won.
fn play_out(player: &mut Player, mut choose: impl FnMut(&Game) -> String) -> (bool, usize) {
    for _ in 0..300 {
        let state = until(player, "my turn", my_turn);
        if state["over"] == true {
            return (state["now"]["end"] == "mate" && state["now"]["turn"] != state["mine"], state["now"]["played"].as_u64().unwrap() as usize);
        }
        let game = Game::read("", state["moves"].as_str().unwrap()).unwrap();
        move_piece(player, &choose(&game));
        // (Saved and opened again now and then, as a phone does)
        if game.moves.len() % 14 < 2 {
            let saved = player.save();
            assert!(saved.len() < 60_000, "{} letters to save", saved.len());
            let mut next = open("chess", 0, 3).unwrap();
            next.set_today(DAY);
            assert!(next.restore(&saved).unwrap());
            *player = next;
        }
    }
    panic!("a game without end");
}

fn good_move(game: &Game) -> String {
    let mut thought = Thought::new(game, Mind { most: 8_000, deep: 30, loose: 0, slips: 0, taste: Taste { attack: 100, pawns: 100, safety: 100 } });
    thought.go(1_000_000);
    thought.choose(|_| 0).unwrap().0.to_string()
}

#[test]
fn care_wins_and_carelessness_loses() {
    let mut player = begin();
    press_spot(&mut player, "foe1");
    press_spot(&mut player, "gold");
    assert!(play_out(&mut player, good_move).0, "Pip can be beaten");
    assert_eq!(player.state()["record"]["g1"], json!([1, 0, 0]));
    press_spot(&mut player, "home");
    press_spot(&mut player, "foe2");
    press_spot(&mut player, "plum");
    assert!(play_out(&mut player, good_move).0, "Dither can be beaten, playing plum");
    press_spot(&mut player, "home");
    press_spot(&mut player, "foe3");
    press_spot(&mut player, "gold");
    let mut random = Random::new(5);
    let (won, _) = play_out(&mut player, |game| { let all = game.now.moves(); all[random.below(all.len())].to_string() });
    assert!(!won, "moves by chance don't beat Boing");
    // A lost game can go on from before the last mistake
    let state = player.state();
    if state["now"]["end"] == "mate" {
        press_spot(&mut player, "undo");
        let state = player.state();
        assert_eq!((&state["over"], &state["now"]["turn"]), (&json!(false), &state["mine"]));
    }
}

fn set_up(player: &mut Player, foe: usize, moves: &str, mine: usize) {
    let mut games = serde_json::Map::new();
    games.insert(format!("g{foe}"), json!({ "moves": moves, "mine": mine }));
    player.act(&json!(["set", { "games": games }])).unwrap();
    press_spot(player, &format!("foe{foe}"));
    press_spot(player, "go_on");
}

/// With a piece picked, a finger that comes down on the wrong square slides to the right one before it lets go.
#[test]
fn a_finger_slides_to_the_square_it_means() {
    let mut player = begin();
    press_spot(&mut player, "foe1");
    press_spot(&mut player, "gold");
    settle(&mut player);
    press_spot(&mut player, "g1");
    let at = |id: &str| player.spots().iter().find(|s| s.id == id).unwrap().middle();
    let (wrong, right) = (at("e4"), at("f3"));
    player.pointer(PointerPhase::Down, wrong.0, wrong.1).unwrap();
    player.pointer(PointerPhase::Move, right.0, right.1).unwrap();
    player.items(true).unwrap();
    assert_eq!((&player.state()["from"], &player.state()["moves"]), (&json!("g1"), &json!("")));
    player.pointer(PointerPhase::Up, right.0, right.1).unwrap();
    assert_eq!(player.state()["moves"], "g1f3");
}

#[test]
fn moves_can_be_taken_back_and_hints_asked() {
    let mut player = begin();
    press_spot(&mut player, "foe2");
    press_spot(&mut player, "gold");
    for _ in 0..3 {
        until(&mut player, "my turn", my_turn);
        press_spot(&mut player, "hint");
        let state = until(&mut player, "a hint", |s| s["hinted"].is_string());
        let hint = state["hinted"].as_str().unwrap().to_string();
        move_piece(&mut player, &hint);
    }
    let state = until(&mut player, "my turn", my_turn);
    assert_eq!(state["now"]["played"], 6);
    for left in [4, 2, 0] {
        press_spot(&mut player, "undo");
        assert_eq!(player.state()["now"]["played"], left);
    }
    assert!(!player.key("u").unwrap(), "there's nothing left to take back");
    // While the other side thinks, only the player's own move comes back
    move_piece(&mut player, "e2e4");
    until(&mut player, "landed", |s| s["slide"].as_f64() == Some(0.0));
    assert!(player.key("u").unwrap());
    assert_eq!(player.state()["moves"], "");
    until(&mut player, "my turn", my_turn);
    // Playing plum, gold's first move stays
    press_spot(&mut player, "home");
    press_spot(&mut player, "foe1");
    press_spot(&mut player, "plum");
    until(&mut player, "my turn", my_turn);
    assert!(!player.key("u").unwrap());
}

#[test]
fn a_pawn_can_become_any_piece_and_a_king_castles() {
    let mut player = begin();
    set_up(&mut player, 1, "e2e4 d7d5 e4d5 c7c6 d5c6 g8f6 c6b7 h7h6 g1f3 h6h5 f1e2 h5h4", 1);
    move_piece(&mut player, "e1g1");
    let men = player.state()["now"]["men"].clone();
    assert!(men.as_array().unwrap().iter().any(|m| m[1] == "R" && m[2] == 5 && m[3] == 0));
    until(&mut player, "landed", |s| s["slide"].as_f64() == Some(0.0));
    press_spot(&mut player, "undo");
    press_spot(&mut player, "b7");
    press_spot(&mut player, "a8");
    press_spot(&mut player, "never");
    assert_eq!(player.state()["moves"].as_str().unwrap().split(' ').count(), 12);
    move_piece(&mut player, "b7a8n");
    assert!(player.state()["now"]["men"].as_array().unwrap().iter().any(|m| m[1] == "N" && m[2] == 0 && m[3] == 7));
    // A piece in the way of a check stays there
    press_spot(&mut player, "home");
    set_up(&mut player, 2, "e2e4 e7e5 d2d4 f8b4", 1);
    press_spot(&mut player, "a2");
    assert_eq!(player.state()["from"], "", "check has to be answered first");
}

#[test]
fn pieces_can_be_dragged_and_played_by_keys() {
    let mut player = begin();
    press_spot(&mut player, "foe1");
    press_spot(&mut player, "gold");
    settle(&mut player);
    player.act(&json!(["carry", "g1", "g4"])).unwrap();
    assert_eq!(player.state()["moves"], "", "a knight doesn't go there");
    player.act(&json!(["carry", "g1", "f3"])).unwrap();
    assert_eq!(player.state()["moves"], "g1f3");
    until(&mut player, "my turn", my_turn);
    let go_to = |player: &mut Player, id: &str| {
        for _ in 0..40 {
            let Some(now) = player.focused_spot() else { player.key("ArrowRight").unwrap(); continue };
            if now == id {
                return;
            }
            let middle = |id: &str| player.spots().iter().find(|s| s.id == id).unwrap().middle();
            let (from, to) = (middle(&now), middle(id));
            let (dx, dy) = (to.0 - from.0, to.1 - from.1);
            let key = if dy.abs() > 0.04 { if dy < 0.0 { "ArrowUp" } else { "ArrowDown" } } else if dx < 0.0 { "ArrowLeft" } else { "ArrowRight" };
            player.key(key).unwrap();
        }
        panic!("the arrow keys never got to {id}");
    };
    go_to(&mut player, "b1");
    player.key("Enter").unwrap();
    assert_eq!(player.state()["from"], "b1");
    go_to(&mut player, "c3");
    player.key("Enter").unwrap();
    assert!(player.state()["moves"].as_str().unwrap().ends_with("b1c3"));
    player.key("Escape").unwrap();
    assert_eq!(player.state()["screen"], "home");
}

#[test]
fn two_friends_share_the_board() {
    let mut player = begin();
    press_spot(&mut player, "two");
    press_spot(&mut player, "turns");
    let place = |player: &Player, id: &str| player.spots().iter().find(|s| s.id == id).unwrap().middle();
    let first = place(&player, "e2");
    for step in ["f2f3", "e7e5", "g2g4"] {
        move_piece(&mut player, step);
        until(&mut player, "landed", |s| s["slide"].as_f64() == Some(0.0));
    }
    // Plum plays now, with its own side near
    assert!((place(&player, "d7").1 - first.1).abs() < 0.02);
    let saved = player.save();
    player.restore(&saved).unwrap();
    press_spot(&mut player, "home");
    press_spot(&mut player, "two");
    press_spot(&mut player, "go_on");
    move_piece(&mut player, "d8h4");
    let state = until(&mut player, "over", |s| s["over"] == true);
    assert_eq!(state["now"]["end"], "mate");
    assert!(player.status().unwrap().status.starts_with("Plum wins!"));
    // And back over it: gold's last move turned it
    press_spot(&mut player, "back_over");
    let state = until(&mut player, "judged", |s| s["judging"] == false);
    assert_eq!((&state["point"], &state["view"]), (&json!(2), &json!(2)));
    press_spot(&mut player, "next_move");
    assert_eq!(player.state()["now"]["played"], 3);
    press_spot(&mut player, "home");
    press_spot(&mut player, "again");
    assert_eq!(player.state()["moves"], "");
}

#[test]
fn the_puzzle_of_the_day_keeps_a_streak() {
    let mut player = begin();
    for (at, day) in [DAY, DAY + 1, DAY + 3].into_iter().enumerate() {
        player.set_today(day);
        settle(&mut player);
        press_spot(&mut player, "today");
        let (board, key) = puzzles("days")[day as usize % puzzles("days").len()].clone();
        assert_eq!(player.state()["first"], board);
        let from = Position::read(&board).unwrap();
        if at == 1 {
            // A wrong move shows why, and steps back
            let wrong = from.moves().into_iter().map(|m| m.to_string()).find(|m| *m != key && m.len() == 4).unwrap();
            move_piece(&mut player, &wrong);
            until(&mut player, "a miss", |s| s["tries"] == 1);
            assert_eq!(until(&mut player, "back", my_turn)["moves"], "");
        }
        move_piece(&mut player, &key);
        let state = until(&mut player, "an answer", |s| my_turn(s) && s["now"]["played"] == 2);
        let win = Position::read(state["now"]["at"].as_str().unwrap()).unwrap().mate_in_one().unwrap().to_string();
        move_piece(&mut player, &win);
        until(&mut player, "solved", |s| s["solved"] == true);
        assert!(player.status().unwrap().share.contains("Streak"));
        press_spot(&mut player, "home");
    }
    let state = player.state();
    assert_eq!(state["diary"]["streak"], 3, "one missed day is forgiven");
    assert_eq!(state["diary"]["days"], json!([[DAY, 2], [DAY + 1, 1], [DAY + 3, 2]]));
}

#[test]
fn practice_puzzles_give_hints_to_the_end() {
    let mut player = begin();
    press_spot(&mut player, "more");
    for _ in 0..3 {
        for _ in 0..2 {
            until(&mut player, "my turn", my_turn);
            press_spot(&mut player, "hint");
            while player.state()["hinted"].as_str().is_none_or(|h| h.len() < 4) {
                press_spot(&mut player, "hint");
            }
            let hint = player.state()["hinted"].as_str().unwrap().to_string();
            move_piece(&mut player, &hint);
        }
        until(&mut player, "solved", |s| s["solved"] == true);
        press_spot(&mut player, "next");
    }
    let state = player.state();
    assert_eq!((state["solved_list"].as_array().unwrap().len(), &state["puzzle"]), (3, &json!(3)));
}

#[test]
#[ignore = "It only prints times"]
fn how_long_a_frame_takes() {
    let mut player = begin();
    press_spot(&mut player, "foe6");
    press_spot(&mut player, "gold");
    settle(&mut player);
    player.items(false).unwrap();
    for _ in 0..90 {
        player.frame(0.02).unwrap();
    }
    let time = |what: &str, f: &mut dyn FnMut()| {
        let best = (0..200).map(|_| { let t = std::time::Instant::now(); f(); t.elapsed() }).min().unwrap();
        println!("{what} {best:?}");
    };
    time("draw", &mut || { player.items(false).unwrap(); player.scene(); });
    time("frame", &mut || { player.frame(0.016).unwrap(); });
}

#[test]
fn flat_pieces_are_a_switch_that_stays_and_plays_the_same() {
    let mut player = begin();
    let look = |player: &mut Player| { player.items(false).unwrap(); player.scene().unwrap().shapes.len() };
    press_spot(&mut player, "flat");
    assert_eq!(player.state()["flat"], true);
    set_up(&mut player, 1, "e2e4 e7e5", 1);
    assert_eq!(look(&mut player), 0, "no soft pieces");
    let men = |player: &Player| player.state()["now"]["men"].clone();
    let before = men(&player);
    move_piece(&mut player, "g1f3");
    assert_ne!(men(&player), before);
    let mut again = open("chess", 0, 3).unwrap();
    assert!(again.restore(&player.save()).unwrap());
    assert_eq!(again.state()["flat"], true, "it stays after coming back");
    press_spot(&mut player, "home");
    press_spot(&mut player, "flat");
    assert_eq!(player.state()["flat"], false);
    press_spot(&mut player, "foe1");
    press_spot(&mut player, "go_on");
    assert_eq!(look(&mut player), 12, "all six kinds are soft again, for both sides");
}

#[test]
fn a_demo_plays_by_itself() {
    let mut player = open("chess", 0, 2).unwrap();
    // The player would open the sixth of the other puzzles next
    player.act(&json!(["set", { "next_puzzle": 5 }])).unwrap();
    player.set_demo(true);
    let mut frames = 0;
    let (mut solved, mut hinted, mut took, mut looked, mut flat, mut turned, mut cut) = (Vec::new(), false, false, false, false, false, false);
    let mut was = player.state();
    let mut missed = false;
    let (mut lit, mut shortest) = (0.0_f64, f64::MAX);
    // Round to the start again: a puzzle, a game with Boing looked back over, another puzzle, and two friends
    while was["demo_act"].as_i64().unwrap_or(0) < 4 || was["screen"] != "play" {
        player.frame(0.05).unwrap();
        if frames % 10 == 0 { common::calls_nobody_you(&mut player); }
        frames += 1;
        assert!(frames < 60_000 && !player.is_finished(), "the demo is stuck: {}", player.state());
        let mut state = player.state();
        if state["screen"] == "play" {
            assert_ne!(state["mode"], "today", "it showed today's puzzle");
            assert!(state["mode"] != "more" || state["puzzle"] != 5, "it showed the player's next puzzle");
        }
        if state["from"].as_str().is_some_and(|from| !from.is_empty()) { lit += 0.05; }
        if was["from"].as_str().is_some_and(|from| !from.is_empty()) && state["moves"] != was["moves"] { shortest = shortest.min(lit); lit = 0.0; }
        if state["solved"] == true && was["solved"] != true { solved.push(state["mode"].as_str().unwrap().to_string()); }
        hinted |= state["mode"] == "foe" && !state["hinted"].is_null();
        took |= state["demo_took"] == true;
        looked |= state["screen"] == "look" && state["judging"] == false;
        flat |= state["mode"] == "two" && state["flat"] == true && state["screen"] == "play";
        turned |= state["plum_up"] == true && state["mode"] == "two";
        if state["mode"] == "foe" && state["screen"] != "home" { assert_eq!(state["foe"], 3, "it isn't the goo in the middle"); }
        missed |= state["mode"] == "more" && state["tries"].as_i64() > Some(0);
        assert!(!player.key("u").unwrap());
        // (A whole game takes a long while, so the one with Boing is brought to its end after some moves)
        if !cut && state["mode"] == "foe" && state["screen"] == "play" && state["hinted"].is_null() && state["demo_took"] == true && state["demo_hinted"] == true && state["slide"] == 0.0 && state["moves"].as_str().unwrap().split(' ').count() >= 14 {
            cut = true;
            player.act(&json!(["set", { "over": true, "from": "", "demo_move": "" }])).unwrap();
            state = player.state();
        }
        was = state;
    }
    println!("a puzzle was tried wrong first: {missed}");
    println!("solved {solved:?}, a piece was lit at least {shortest:.2}s");
    assert_eq!(solved, ["more", "more"]);
    assert!(hinted && took && looked && flat && turned, "hint {hinted}, take back {took}, look back {looked}, flat {flat}, board turned {turned}");
    assert!(shortest > 0.9);
}

#[test]
fn a_game_after_a_solved_puzzle_can_be_played() {
    let mut player = open("chess", 0, 1).unwrap();
    player.act(&json!(["set", { "solved": true, "told": ["start", "champion"], "talk": [] }])).unwrap();
    press_spot(&mut player, "foe1");
    press_spot(&mut player, "gold");
    assert_eq!(player.state()["solved"], false);
    press_spot(&mut player, "e2");
    assert_eq!(player.state()["from"], "e2");
}
