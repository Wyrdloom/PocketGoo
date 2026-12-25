//! Every game whose demo is played by the engine (`next_press()` in its script, see `src/game/watch.rs`) goes on by itself, and
//! does so well. `GAME=name` picks one.

mod common;
use common::{games, many, open, read};
use fabric_engine_web::{Player, PointerPhase};
use serde_json::Value;

/// How many puzzles, or levels of a game with a map, are done.
#[derive(Default)]
struct Done { rounds: u64, level: Option<i64> }

impl Done {
    fn look(&mut self, game: &Player, state: &Value) {
        let Some(level) = state["trek"]["level"].as_i64() else {
            // (A game that never ends goes on to another)
            self.rounds = game.watched().1.max(game.watched().0.saturating_sub(1));
            return;
        };
        self.rounds += u64::from(self.level.is_some_and(|was| was + 1 == level));
        self.level = Some(level);
    }
}

/// Everything in a state but its numbers with a point, which are clocks and places: what's left only changes when something is
/// done, and not when somebody walks against a wall while the time goes by.
fn deeds(state: &Value, out: &mut Vec<String>) {
    match state {
        Value::Array(all) => { out.push(all.len().to_string()); all.iter().for_each(|v| deeds(v, out)); }
        Value::Object(all) => all.values().for_each(|v| deeds(v, out)),
        Value::Number(n) if n.is_f64() => {}
        other => out.push(other.to_string()),
    }
}

fn plays(id: &str) {
    let mut game = open(id, 0, 5).unwrap();
    let own = game.puzzle().clone();
    game.set_demo(true);
    let mut done = Done::default();
    let mut idle = 0;
    let mut was = Value::Null;
    let mut seconds = 0.0;
    let (mut done_last, mut done_at, mut longest) = (Vec::new(), 0.0, 0.0f32);
    let began = std::time::Instant::now();
    for frame in 0.. {
        game.frame(0.05).unwrap_or_else(|e| panic!("{id}: {e}"));
        seconds += 0.05;
        if frame % 10 > 0 { continue; }
        if frame % 40 == 0 { game.items(false).unwrap_or_else(|e| panic!("{id}: {e}")); common::calls_nobody_you(&mut game); }
        let state = game.state();
        done.look(&game, &state);
        if std::env::var("TRACE").is_ok_and(|t| t == id) && frame < 1200 { println!("{seconds:.1} {}", ["at", "steps", "walk", "hint", "says", "screen", "tip", "stuck"].map(|k| format!("{k}={}", state[k])).join(" ")); }
        if frame % 100 == 0 {
            // (Nothing pressed reaches it, and the page never hears of an end, so it saves and sends nothing)
            assert!(!game.pointer(PointerPhase::Down, 0.5, 0.5).unwrap() && !game.key("Enter").unwrap(), "{id}: a press reached it");
            let status = game.status().unwrap();
            assert!(!status.finished && !status.won && status.share.is_empty(), "{id}: the page would think it's the player's");
        }
        idle = if state == was { idle + 1 } else { 0 };
        assert!(idle < 40, "{id}: nothing happens after {seconds:.0} seconds: {state}");
        let mut now = Vec::new();
        deeds(&state, &mut now);
        if now != done_last { (done_last, done_at) = (now, seconds); }
        longest = longest.max(seconds - done_at);
        assert!(longest < 20.0, "{id}: only time goes by after {seconds:.0} seconds: {state}");
        was = state;
        // (One is enough of a long game, as it has gone on to the next by then)
        if done.rounds >= if seconds > 150.0 { 1 } else { 2 } { break; }
        assert!(seconds < 900.0, "{id}: only {} done in {seconds:.0} seconds: {was}", done.rounds);
    }
    assert!(own.as_object().is_none_or(|own| own.len() < 2) || own != *game.puzzle(), "{id}: it showed the player's own puzzle");
    println!("{id}: {seconds:.0} seconds shown, {longest:.1} at most without a deed, {:.2} taken", began.elapsed().as_secs_f32());
    // Let go, it's the player's again
    game.set_demo(false);
    game.frame(0.05).unwrap();
}

#[test]
fn a_demo_plays_by_itself() {
    let all: Vec<_> = games().into_iter().map(|(id, _)| id).filter(|id| read(id, "script.rhai").contains("fn next_press()")).collect();
    many(all.len(), |i| plays(&all[i]));
}

/// A game that never rests: a story is read to its end before the first press, every press reaches it once, and a finger that
/// stays down moves on until another press lets go of it.
#[test]
fn a_story_is_read_and_a_finger_can_stay_down() {
    let script = r##"
        fn start(puzzle) { #{ time: 0.0, talk: [["you", "Hello there!"], ["you", "A much longer line, which takes a while to read to its end."]], said: 0, did: [], n: 0 } }
        fn watch_start() { this.did.push("start"); }
        fn on_frame(seconds) { this.time += seconds; true }
        fn spots() { if this.talk.len() > 0 { [#{ id: "next", x: 0.0, y: 0.0, w: 1.0, h: 1.0, label: "Go on" }] } else { [#{ id: "go", x: 0.4, y: 0.4, w: 0.2, h: 0.2, label: "Go" }] } }
        fn on_spot(id) { if id == "next" { this.said += 1; this.did.push("read"); if this.said >= 2 { this.talk = []; } } else { this.did.push(id); } true }
        fn on_press(x, y) { this.did.push("down"); true }
        fn on_move(x, y) { if this.did[this.did.len() - 1] != "move" { this.did.push("move"); } true }
        fn on_release(x, y) { this.did.push("up"); true }
        fn next_press() {
            this.n += 1;
            switch this.n { 1 => ["wait", 1.0], 2 => ["keep", 0.2, 0.2], 3 => #{ act: ["keep", 0.8, 0.2], aim: 0.0 }, 4 => ["spot", "go"], _ => () }
        }
        fn finished() { false }
        fn draw() { rect(0, 0, 1, 1, 0, "#000000"); }
    "##;
    let mut game = Player::new(r##"{ "name": "Test", "description": "A test", "how": ["Watch"], "background": "#ffffff", "height": 1 }"##, script, 0, 1, "").unwrap();
    game.set_demo(true);
    let mut read = 0.0;
    for frame in 0..400 {
        game.frame(0.05).unwrap();
        game.items(false).unwrap();
        if read == 0.0 && game.state()["said"] == 2 { read = frame as f32 * 0.05; }
    }
    assert!((5.0..8.0).contains(&read), "the story took {read} seconds");
    assert_eq!(game.state()["did"], serde_json::json!(["start", "read", "read", "down", "move", "up", "go"]));
}
