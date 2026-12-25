//! Has a game play itself, for somebody to watch. Its script only says what to press next, in `next_press()`, as in a guide:
//! `["cell", 1, 2]`, `["spot", "hint"]`, `["drag", 0, 0, 0, 3]`, and the rest that `guide.rs` lists. This points at the place,
//! presses it as a finger would, lets the end be seen, and opens another puzzle, of another level when there are several.
//!
//! `next_press()` can also give `["wait", seconds]`, `()` when there's nothing to do for now, `"next"` for another puzzle, and
//! `#{ act: [...], aim: 0.8, rest: 0.5 }` for how many seconds to point before the press and to rest after it.
//!
//! `watch_start()` changes a game that was just opened, such as to a land that's well under way. The lines of a story (`talk` in
//! the state, see `shared/story.rhai`) are read at a reader's pace, before anything else is asked. A finger that `["keep", x, y]`
//! or `["aim", ...]` puts down stays there until the next press, and another of these only moves it. `["lift", seconds]` takes it
//! up, and waits.
//!
//! `watch_own()` is asked of the player's own game before a demo opens any, and what it gives goes to `watch_start(own)` each
//! time, such as which rooms were finished already.
//!
//! `watch_key()`, for a game with only so many puzzles, gives what tells one from another, such as the word to guess. A demo then
//! never shows the one the player has open or one of today's, and none twice in a row. A script that has no `next_press`
//! makes the moves itself, while `demo()` is true.

use super::Player;
use crate::{PointerPhase, Random, kit, script::{from_json, to_json}, shape::Kind};
use rhai::{Dynamic, Map};
use serde_json::{Value, json};

/// How many seconds the end of a game is shown.
const END: f32 = 4.0;
/// How far a finger that carries something goes in a second.
const PACE: f32 = 0.85;
/// How many presses in a row may change nothing before another puzzle is opened.
const MOST_IDLE: usize = 6;

#[derive(Clone, Debug, Default)]
enum Part {
    /// Nothing has been opened yet.
    #[default]
    Begin,
    Rest,
    Aim,
    /// A finger is down: how far it has come along its way.
    Down(f32),
    End,
}

#[derive(Debug, Default)]
pub(super) struct Watch {
    part: Part,
    left: f32,
    act: Value,
    aim: f32,
    rest: f32,
    /// Where the move goes on the screen, and the cell or spot it's on in the view.
    way: Vec<(f32, f32)>,
    around: Option<[f32; 4]>,
    /// A finger that stays down between presses.
    held: Option<(f32, f32)>,
    /// The line of a story that's being read, by its place, and how many there are.
    line: Option<(i64, usize)>,
    before: Value,
    idle: usize,
    games: u64,
    won: u64,
    /// The puzzles that aren't to be shown.
    keys: Vec<String>,
    /// What the script's `watch_own()` said of the player's own game, for `watch_start(own)`.
    own: Option<Dynamic>,
}

impl Watch {
    fn along(&self, far: f32) -> (f32, f32) {
        let mut left = far;
        for pair in self.way.windows(2) {
            let long = (pair[1].0 - pair[0].0).hypot(pair[1].1 - pair[0].1);
            if left <= long && long > 0.0 {
                return (pair[0].0 + (pair[1].0 - pair[0].0) * left / long, pair[0].1 + (pair[1].1 - pair[0].1) * left / long);
            }
            left -= long;
        }
        self.way.last().copied().unwrap_or_default()
    }

    fn long(&self) -> f32 {
        self.way.windows(2).map(|pair| (pair[1].0 - pair[0].0).hypot(pair[1].1 - pair[0].1)).sum()
    }
}

impl Player {
    /// Has the game play itself, for somebody to watch: its script asks `demo()` and makes the moves, or says what they are in
    /// `next_press()`. Nothing pressed reaches it then.
    pub fn set_demo(&mut self, on: bool) {
        self.script.world.demo.set(on);
        self.watch = (on && self.script.has("next_press")).then(Watch::default);
        self.moving |= on && (self.watch.is_some() || self.script.has("on_frame"));
    }

    /// How many games a demo has opened and won, for tests.
    pub fn watched(&self) -> (u64, u64) {
        self.watch.as_ref().map_or((0, 0), |watch| (watch.games, watch.won))
    }

    pub(super) fn watch(&mut self, seconds: f32) -> Result<(), String> {
        let Some(mut watch) = self.watch.take() else { return Ok(()) };
        let did = self.watch_on(&mut watch, seconds);
        self.watch = Some(watch);
        self.moving = true;
        did
    }

    fn watch_on(&mut self, watch: &mut Watch, seconds: f32) -> Result<(), String> {
        watch.left -= seconds;
        if self.finished && !matches!(watch.part, Part::Begin | Part::End) {
            self.lift(watch)?;
            watch.won += u64::from(self.won);
            (watch.part, watch.left) = (Part::End, END);
            return Ok(());
        }
        if let Part::Down(far) = watch.part {
            // (Small steps, so no cell on the way is missed)
            let (long, to) = (watch.long(), far + seconds * PACE);
            let mut at = far;
            while at < to.min(long) {
                at = (at + 0.02).min(to).min(long);
                let (x, y) = watch.along(at);
                self.finger(PointerPhase::Move, x, y)?;
            }
            watch.part = Part::Down(to);
            if to < long || watch.left > 0.0 {
                return Ok(());
            }
            self.lift(watch)?;
            return self.rested(watch);
        }
        if watch.left > 0.0 {
            return Ok(());
        }
        match watch.part {
            Part::Begin | Part::End => self.another(watch),
            Part::Aim => self.press(watch),
            _ => self.ask_next(watch),
        }
    }

    /// Reads a story, if there's one: true when there's no more to do for now.
    fn read_on(&mut self, watch: &mut Watch) -> Result<bool, String> {
        let words = {
            let Some(state) = self.state.read_lock::<Map>() else { return Ok(false) };
            let at = state.get("said").and_then(|v| v.as_int().ok()).unwrap_or(0);
            let Some(lines) = state.get("talk").and_then(|v| v.read_lock::<rhai::Array>()) else { return Ok(false) };
            let line = usize::try_from(at).ok().and_then(|at| lines.get(at));
            // (Who says it, and what)
            line.map(|line| ((at, lines.len()), line.read_lock::<rhai::Array>().and_then(|l| l.get(1).map(ToString::to_string)).unwrap_or_default().chars().count()))
        };
        let Some((line, letters)) = words else {
            watch.line = None;
            return Ok(false);
        };
        if watch.line != Some(line) {
            watch.line = Some(line);
            watch.left = 1.2 + letters as f32 * 0.035;
            return Ok(true);
        }
        watch.line = None;
        let Some((x, y)) = self.spots.iter().find(|spot| spot.id == "next").map(|spot| spot.middle()) else { return Ok(false) };
        let [x, y] = self.seen_at([x, y]);
        self.finger(PointerPhase::Down, x, y)?;
        self.finger(PointerPhase::Up, x, y)?;
        watch.left = 0.2;
        Ok(true)
    }

    fn ask_next(&mut self, watch: &mut Watch) -> Result<(), String> {
        if self.read_on(watch)? {
            return Ok(());
        }
        let answer = self.script.call("next_press", &mut self.state, vec![])?;
        self.look()?;
        if answer.is_unit() || answer.is_bool() {
            watch.left = 0.1;
            return Ok(());
        }
        if answer.is_string() {
            return self.another(watch);
        }
        let mut answer = to_json(&answer);
        let number = |v: &Value, own: f32| v.as_f64().map_or(own, |v| v as f32);
        (watch.aim, watch.rest) = (number(&answer["aim"], 0.8), number(&answer["rest"], 0.45));
        if answer.is_object() {
            answer = answer["act"].take();
        }
        if answer[0] == "wait" {
            watch.left = number(&answer[1], 1.0);
            return Ok(());
        }
        if answer[0] == "lift" {
            if let Some((x, y)) = watch.held.take() {
                self.finger(PointerPhase::Up, x, y)?;
            }
            watch.left = number(&answer[1], 0.1);
            return Ok(());
        }
        let mark = self.mark(&answer)?;
        watch.way = mark["at"].as_array().into_iter().flatten().map(|p| self.seen_at([number(&p[0], 0.0), number(&p[1], 0.0)]).into()).collect();
        watch.around = serde_json::from_value(mark["box"].clone()).ok();
        watch.act = answer;
        (watch.part, watch.left) = (Part::Aim, watch.aim);
        Ok(())
    }

    fn press(&mut self, watch: &mut Watch) -> Result<(), String> {
        watch.before = self.state();
        let stays = watch.act[0] == "keep" || watch.act[0] == "aim";
        // (A finger that's down goes to its new place, or comes up before the next press)
        if let Some(from) = watch.held.take() {
            if stays {
                watch.way.insert(0, from);
                (watch.part, watch.left) = (Part::Down(0.0), 0.0);
                return Ok(());
            }
            self.finger(PointerPhase::Up, from.0, from.1)?;
        }
        let Some(&(x, y)) = watch.way.first() else {
            let act = watch.act.clone();
            self.hand = true;
            let did = self.act(&act);
            self.hand = false;
            // (One that changes nothing is only idle)
            if let Err(error) = did && !error.ends_with("does nothing") {
                return Err(error);
            }
            return self.rested(watch);
        };
        self.finger(PointerPhase::Down, x, y)?;
        if watch.act[0] == "hold" {
            self.finger(PointerPhase::Long, x, y)?;
        }
        (watch.part, watch.left) = (Part::Down(0.0), 0.12);
        Ok(())
    }

    fn lift(&mut self, watch: &mut Watch) -> Result<(), String> {
        if matches!(watch.part, Part::Down(_)) {
            let (x, y) = watch.way.last().copied().unwrap_or_default();
            if !self.finished && (watch.act[0] == "keep" || watch.act[0] == "aim") {
                watch.held = Some((x, y));
                return Ok(());
            }
            self.finger(PointerPhase::Up, x, y)?;
        }
        Ok(())
    }

    fn rested(&mut self, watch: &mut Watch) -> Result<(), String> {
        (watch.part, watch.left) = (Part::Rest, watch.rest);
        watch.idle = if self.state() == watch.before { watch.idle + 1 } else { 0 };
        if watch.idle >= MOST_IDLE { self.another(watch) } else { Ok(()) }
    }

    /// Where a place in the view shows, when its parts are side by side.
    fn seen_at(&self, at: [f32; 2]) -> [f32; 2] {
        let [x, y, ..] = self.shown_at([at[0], at[1], 0.0, 0.0]);
        [x, y]
    }

    /// Presses a place on the screen.
    fn finger(&mut self, phase: PointerPhase, x: f32, y: f32) -> Result<(), String> {
        self.hand = true;
        let did = self.touch(0, phase, x, y);
        self.hand = false;
        did.map(|_| ())
    }

    /// Opens another puzzle: of a level in the middle first, and then of the hardest and the one before it in turn. Its seed is
    /// made from this game's, and is never one of a day.
    fn another(&mut self, watch: &mut Watch) -> Result<(), String> {
        let levels = self.data.levels.len();
        let keyed = self.script.has("watch_key");
        if watch.games == 0 && self.script.has("watch_own") {
            watch.own = Some(self.script.call("watch_own", &mut self.state, vec![])?);
        }
        if keyed && watch.games == 0 {
            watch.keys.push(self.which()?);
            let day = self.script.world.day();
            for level in 0..levels.max(1) {
                self.open_seed(level, day)?;
                watch.keys.push(self.which()?);
            }
        }
        let level = if watch.games == 0 { levels / 2 } else { levels.saturating_sub(1 + (watch.games as usize - 1) % levels.clamp(1, 2)) };
        watch.games += 1;
        (watch.part, watch.left, watch.idle) = (Part::Rest, 1.2, 0);
        (watch.held, watch.line) = (None, None);
        let mut random = Random::new(self.seed ^ watch.games.wrapping_mul(0x9E37_79B9));
        for _ in 0..12 {
            self.open_seed(level, (1 << 40) + u64::from(random.next() as u32))?;
            if !keyed {
                break;
            }
            let key = self.which()?;
            if !watch.keys.contains(&key) {
                watch.keys.push(key);
                break;
            }
        }
        // (With nearly all of them shown, the first ones may come again, but never the player's)
        if watch.keys.len() > levels.max(1) + 5 {
            watch.keys.remove(levels.max(1) + 1);
        }
        if self.script.has("watch_start") {
            let _ = self.script.call("watch_start", &mut self.state, watch.own.clone().into_iter().collect())?;
        }
        self.start = self.state.clone();
        self.undo.clear();
        self.let_go();
        self.set_back()
    }

    /// What tells the puzzle that's open from the others, in a game that has only so many.
    fn which(&mut self) -> Result<String, String> {
        Ok(self.script.call("watch_key", &mut self.state, vec![])?.to_string())
    }

    fn open_seed(&mut self, level: usize, seed: u64) -> Result<(), String> {
        if let Some(level) = self.data.levels.get(level) {
            *self.script.world.level.borrow_mut() = from_json(&Value::Object(level.clone()));
        }
        let level = to_json(&self.script.world.level.borrow());
        self.puzzle = Self::make_puzzle(&self.data, &level, &crate::script::last_words(), seed)?;
        self.set_board(Self::board_of(&self.data, &self.puzzle, &level));
        self.script.world.start_over();
        *self.script.world.random.borrow_mut() = Some(Random::new(seed ^ 0x5CA1_AB1E));
        *self.script.world.puzzle.borrow_mut() = from_json(&self.puzzle);
        let mut this = Dynamic::from(Map::new());
        self.state = self.script.call("start", &mut this, vec![from_json(&self.puzzle)])?;
        Ok(())
    }

    /// The place a demo is about to press, ringed, the finger that carries something, and how a game ended.
    pub(super) fn draw_watch(&mut self) -> Result<(), String> {
        let Some(watch) = &self.watch else { return Ok(()) };
        let world = &self.script.world;
        let dot = |(x, y): (f32, f32), size: f32, line: f32, color: &str| world.shape(Kind::Oval, true, [x - size / 2.0, y - size / 2.0, size, size, 0.0], line, color);
        // (The finger and its way are in their places on the screen already)
        let start = || world.items.borrow().len();
        let placed = |from: usize| world.runs.borrow_mut().push((from, start(), None));
        let draw = || {
            let from = start();
            if let Some(at) = watch.held {
                dot(at, 0.085, 0.0, "#ffffff70")?;
                dot(at, 0.09, 0.008, "#1b1236")?;
            }
            placed(from);
            match watch.part {
                Part::Aim | Part::Down(_) => {
                    let grown = if matches!(watch.part, Part::Aim) { (1.0 - (watch.left / watch.aim.max(0.01))).clamp(0.0, 1.0) } else { 1.0 };
                    // (It closes in on the place, and is there a while before the press)
                    let out = 0.03 * (1.0 - (grown * 2.5).min(1.0));
                    if let Some([x, y, w, h]) = watch.around {
                        for (line, color) in [(0.016, "#1b1236"), (0.01, "#ffe45c")] {
                            let by = out + line / 2.0;
                            world.shape(Kind::Rect, true, [x - by, y - by, w + by * 2.0, h + by * 2.0, (w.min(h) * 0.22).min(0.05) + by], line, color)?;
                        }
                    }
                    let from = start();
                    if watch.around.is_none() && watch.way.len() == 1 {
                        dot(watch.way[0], 0.1 + out * 2.0, 0.018, "#1b1236")?;
                        dot(watch.way[0], 0.094 + out * 2.0, 0.011, "#ffe45c")?;
                    }
                    if watch.way.len() > 1 {
                        let (long, far) = (watch.long(), if let Part::Down(far) = watch.part { far } else { 0.0 });
                        let many = (long / 0.045).ceil().clamp(1.0, 60.0);
                        for i in 0..=many as usize {
                            let at = i as f32 * long / many;
                            if at >= far && at <= long * grown {
                                dot(watch.along(at), 0.022, 0.0, "#1b1236")?;
                                dot(watch.along(at), 0.014, 0.0, "#ffe45c")?;
                            }
                        }
                        let here = watch.along(far);
                        dot(here, 0.085, 0.0, "#ffffff70")?;
                        dot(here, 0.09, 0.008, "#1b1236")?;
                    }
                    placed(from);
                }
                _ => {}
            }
            Ok::<_, Box<rhai::EvalAltResult>>(())
        };
        draw().map_err(|e| e.to_string())?;
        if matches!(watch.part, Part::End) {
            let words = [self.result.as_str(), self.data.solved.as_str(), "Solved!"].into_iter().find(|words| !words.is_empty()).unwrap_or_default();
            let _ = self.script.call("demo_words", &mut self.state, vec![words.to_string().into(), f64::from(self.data.height / 2.0).into()])?;
        }
        Ok(())
    }
}

impl Player {
    pub(crate) fn make_puzzle(data: &crate::GameData, level: &Value, words: &str, seed: u64) -> Result<Value, String> {
        if data.maker.is_empty() { Ok(json!({ "seed": seed & 0xFFFF_FFFF_FFFF })) } else { kit::make(&data.maker, level, &Value::Object(data.content.clone()), words, seed) }
    }
}
