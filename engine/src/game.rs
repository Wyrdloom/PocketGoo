use crate::{
    PointerPhase, Random, cards,
    data::{BACKDROPS, ButtonPiece, GameData, GridPiece, Piece},
    fold::Fold,
    input::{Board, Event, Focus, Input, Spot},
    scene::Scene,
    script::{Script, from_json, to_json},
    shape::{Align, Item, Kind},
};
use rhai::{Dynamic, INT, Map};
use serde::Serialize;
use serde_json::{Value, json};
use std::collections::BTreeMap;

mod watch;

/// The longest `link` a game's address can have.
const MOST_LINK: usize = 2000;

/// The most steps Undo goes back.
const MOST_UNDO: usize = 500;

/// What the page shows around the game.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Status {
    /// What the Share buttons say about how it went, when the game has words of its own for that.
    pub share: String,
    /// What was made, as letters and digits, for the Share buttons to send in the game's address.
    pub link: String,
    pub undo: bool,
    pub finished: bool,
    pub won: bool,
    /// Today's challenge has just been finished, in a game that goes on after it.
    pub today_over: bool,
    /// What the script says about how it ended, or nothing to use the game's own words.
    pub result: String,
    pub status: String,
    pub score: Option<i64>,
    /// Frames are wanted, since something moves.
    pub moving: bool,
    pub sounds: Vec<String>,
    /// Notes to play on their moments, when there are any.
    pub music: Option<crate::notes::Music>,
    /// What the moment is like, each from 0 to 1, for the game's song to follow, when that has changed.
    pub moment: Option<BTreeMap<String, f32>>,
    /// Where a touch belongs to the game, as `[x, y, w, h]`. The page can be scrolled from anywhere else on the board.
    pub grabs: Vec<[f32; 4]>,
}

/// A game being played. The script holds the rules; this holds everything every game shares: input, undo, reset, saving,
/// and knowing when to draw again.
pub struct Player {
    data: GameData,
    script: Script,
    puzzle: Value,
    seed: u64,
    start: Dynamic,
    /// `start` is where a later stage began, rather than the game itself.
    stage: bool,
    state: Dynamic,
    undo: Vec<Dynamic>,
    /// The state when the current drag began, until the drag changes something.
    before_drag: Option<Dynamic>,
    input: Input,
    /// The grid, which a script can take away for a while with `has_grid`, such as while a map of levels shows.
    grid: Option<Board>,
    spots: Vec<Spot>,
    finished: bool,
    won: bool,
    result: String,
    moving: bool,
    /// The demo that's playing, when the script leaves its presses to the engine, and whether it's pressing right now.
    watch: Option<watch::Watch>,
    hand: bool,
    /// Which part of the view each finger came down on, while they're side by side.
    folded: Vec<(u32, usize)>,
}

fn is_link(link: &str) -> bool {
    link.len() <= MOST_LINK && link.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
}

/// What a script's handler says it did.
enum Answer {
    /// `true`: a step the player can undo.
    Changed,
    /// `"keep"`: remember it, but it's no step of its own, such as choosing a number to place. `"fresh"` is the same, and
    /// nothing before it can be undone, such as when a new stage begins.
    Keep,
    /// Anything else: as if it never happened.
    Nothing,
}

impl Player {
    /// Opens a game at one of its levels. The seed picks the puzzle, so the same one always gives the same game.
    pub fn new(data: &str, script: &str, level: usize, seed: u64, words: &str) -> Result<Self, String> {
        let data = GameData::read(data)?;
        let level = data.levels.get(level).cloned().map_or_else(|| json!({}), Value::Object);
        let puzzle = Self::make_puzzle(&data, &level, words, seed)?;
        let script = Script::new(script, &data, &level, words)?;
        for needed in ["start", "draw", "finished"] {
            if !script.has(needed) {
                return Err(format!("The script needs a function named {needed}"));
            }
        }
        let board = Self::board_of(&data, &puzzle, &level);
        if let Some(b) = board {
            script.world.grid.set(([b.x, b.y, b.w, b.h], b.rows, b.cols));
        }
        *script.world.random.borrow_mut() = Some(Random::new(seed ^ 0x5CA1_AB1E));
        *script.world.puzzle.borrow_mut() = from_json(&puzzle);
        let mut this = Dynamic::from(Map::new());
        let start = script.call("start", &mut this, vec![from_json(&puzzle)])?;
        let mut player = Self {
            data,
            script,
            puzzle,
            seed,
            state: start.clone(),
            start,
            stage: false,
            undo: Vec::new(),
            before_drag: None,
            input: Input::new(board),
            grid: board,
            spots: Vec::new(),
            finished: false,
            won: false,
            result: String::new(),
            moving: false,
            watch: None,
            hand: false,
            folded: Vec::new(),
        };
        player.moving = player.script.has("on_frame");
        player.look()?;
        Ok(player)
    }

    /// A puzzle maker can choose the board's size, then the level, then the grid piece.
    pub(crate) fn board_of(data: &GameData, puzzle: &Value, level: &Value) -> Option<Board> {
        let size = |name: &str, own: usize| [puzzle, level].iter().find_map(|from| from.get(name)?.as_u64()).map_or(own, |v| (v as usize).clamp(1, 40));
        data.grid().map(|g| Board { x: g.x, y: g.y, w: g.w, h: g.h, rows: size("rows", g.rows), cols: size("cols", g.cols), near: g.near, aim: g.aim, holds: false })
    }

    fn set_board(&mut self, board: Option<Board>) {
        if let Some(b) = board {
            self.script.world.grid.set(([b.x, b.y, b.w, b.h], b.rows, b.cols));
        }
        self.input = Input::new(board);
        self.grid = board;
    }

    /// The puzzle being played, with its solution when its maker gives one.
    pub fn puzzle(&self) -> &Value {
        &self.puzzle
    }

    /// The level its script makes of a number, or what's wrong with it, for tests and Fabric Creator Web.
    pub fn made_level(&self, number: u64) -> Result<Value, String> {
        let make = |plan: Map| {
            let mut this = Dynamic::from(Map::new());
            Ok(self.script.call("make", &mut this, vec![plan.into()])?)
        };
        self.script.world.make(number, None, make).map(|level| to_json(&level)).map_err(|e| format!("Level {number}: {e}"))
    }

    /// The seed of the level its maker made last, if it had one, and at which try, for finding a recipe's `known`.
    pub fn tried(&self) -> Option<(Option<u64>, u64)> {
        self.script.world.tried()
    }

    /// How many levels made by hand come before its level maker's.
    pub fn levels_by_hand(&self) -> u64 {
        self.script.world.by_hand()
    }

    /// What its level maker asks of level `number`, or nothing for one made by hand and for a game without a level maker.
    pub fn level_plan(&self, number: u64) -> Option<Value> {
        self.script.world.level_plan(number).map(Value::Object)
    }

    pub fn data(&self) -> &GameData {
        &self.data
    }

    /// The script's state as JSON, for tests and saving.
    pub fn state(&self) -> Value {
        to_json(&self.state)
    }

    pub fn background(&self) -> [f32; 4] {
        self.script.world.color(&self.data.background).unwrap_or([1.0; 4])
    }

    /// Which of `BACKDROPS` is behind the game.
    pub fn backdrop(&self) -> usize {
        BACKDROPS.iter().position(|name| *name == self.data.backdrop).unwrap_or(0)
    }

    /// How much of the backdrop shows past each side of the view, as a part of the view.
    pub fn margin(&self) -> f32 {
        // (A camera fills the view itself. Once a game has drawn with one, it's there)
        if self.backdrop() > 0 && self.script.world.camera.get().is_none() { 0.04 } else { 0.0 }
    }

    /// Tells the game how much shows past each side of its view, and above and below it, in view widths, for its `spare`.
    pub fn set_spare(&mut self, spare: [f32; 2]) -> Result<(), String> {
        if self.script.world.spare.replace(spare) != spare {
            self.look()?;
        }
        Ok(())
    }

    /// Where a box of the view shows, when its parts are side by side (`sideways` in the script). See `fold.rs`.
    pub fn shown_at(&self, place: [f32; 4]) -> [f32; 4] {
        self.script.world.fold.borrow().as_ref().map_or(place, |fold| fold.out(place))
    }

    /// Whether its parts are side by side now.
    pub fn is_sideways(&self) -> bool {
        self.script.world.fold.borrow().is_some()
    }

    /// What of the view is at a place on the screen, for a finger that comes down there.
    pub fn under(&self, at: [f32; 2]) -> [f32; 2] {
        self.script.world.fold.borrow().as_ref().map_or(at, |fold| fold.back(fold.part_under(at), at))
    }

    /// Asks the script for its view's parts, when there's room to set them side by side.
    fn set_fold(&mut self) -> Result<(), String> {
        let beside = self.script.world.spare.get()[0];
        let mut fold = None;
        if beside > 0.1 && self.script.has("sideways") {
            let parts = to_json(&self.script.call("sideways", &mut self.state, vec![])?);
            if !parts.is_null() {
                let parts: Vec<[f32; 4]> = serde_json::from_value(parts).map_err(|_| "sideways gives a list of [x, y, w, h], or nothing")?;
                fold = Fold::new(&parts, beside, self.height());
            }
        }
        *self.script.world.fold.borrow_mut() = fold;
        Ok(())
    }

    pub fn height(&self) -> f32 {
        self.data.height
    }

    pub fn is_finished(&self) -> bool {
        self.finished && self.watch.is_none()
    }

    pub fn has_won(&self) -> bool {
        self.won
    }

    pub fn can_undo(&self) -> bool {
        !self.undo.is_empty()
    }

    pub fn is_moving(&self) -> bool {
        self.moving
    }

    /// The button or spot the keyboard is at.
    pub fn focused_spot(&self) -> Option<String> {
        match &self.input.focus {
            Some(Focus::Spot(id)) => Some(id.clone()),
            _ => None,
        }
    }

    pub fn spots(&self) -> &[Spot] {
        &self.spots
    }

    pub fn board(&self) -> Option<Board> {
        self.input.board
    }

    /// What the page shows now. Takes the sounds made since it was last asked.
    pub fn status(&mut self) -> Result<Status, String> {
        let status = if self.script.has("status") { self.words("status")? } else { String::new() };
        // (Nobody shares how a demo went)
        let share = if self.script.has("share") && !self.script.world.demo.get() { self.words("share")? } else { String::new() };
        let link = if self.script.has("link") { self.words("link")? } else { String::new() };
        if !is_link(&link) {
            return Err(format!("link gives letters, digits, - and _ only, and {MOST_LINK} of them at most"));
        }
        let score = if self.script.has("score") { self.script.call("score", &mut self.state, vec![])?.as_int().ok() } else { None };
        let today_over = self.data.one_a_day && self.watch.is_none() && self.script.call("today_over", &mut self.state, vec![])?.as_bool() == Ok(true);
        Ok(Status {
            undo: self.can_undo(),
            // (A demo goes on by itself, so it never ends for the page)
            finished: self.is_finished(),
            won: self.won && self.watch.is_none(),
            today_over,
            result: self.result.clone(),
            status,
            share,
            link,
            score,
            moving: self.moving,
            sounds: self.script.world.sounds.take(),
            music: self.script.world.music.take(),
            moment: self.script.world.moment_news(self.is_talking()),
            grabs: self.grabs(),
        })
    }

    /// Whether somebody is talking, as `shared/story.rhai` has it: `talk` in the state holds the lines.
    fn is_talking(&self) -> bool {
        self.state.read_lock::<Map>().and_then(|state| state.get("talk")?.read_lock::<rhai::Array>().map(|lines| !lines.is_empty())).unwrap_or(false)
    }

    /// What one of the script's functions that give words says.
    fn words(&mut self, name: &str) -> Result<String, String> {
        let said = self.script.call(name, &mut self.state, vec![])?;
        if said.is_map() || said.is_array() {
            return Err(format!("{name}() gives words, not a list or a map"));
        }
        Ok(said.to_string())
    }

    /// Where a touch is the game's: all of a board things move freely on, a grid that's dragged over, and what can be
    /// picked up.
    fn grabs(&self) -> Vec<[f32; 4]> {
        if self.finished {
            return Vec::new();
        }
        if ["on_press", "on_move", "on_release"].iter().any(|f| self.script.has(f)) {
            return vec![[0.0, 0.0, 1.0, self.height()]];
        }
        let grid = self.input.board.filter(|board| board.aim || self.script.has("on_drag")).map(|b| [b.x, b.y, b.w, b.h]);
        // (Between spots that are aimed at, the nearest counts, so it's everything around them all)
        let around = |all: Option<[f32; 4]>, s: &Spot| {
            let [x, y, right, low] = all.unwrap_or([s.x, s.y, s.x, s.y]);
            Some([x.min(s.x), y.min(s.y), right.max(s.x + s.w), low.max(s.y + s.h)])
        };
        let aimed = self.spots.iter().filter(|s| s.aim).fold(None, around).map(|[x, y, right, low]| [x, y, right - x, low - y]);
        grid.into_iter().chain(aimed).chain(self.spots.iter().filter(|s| s.drag || s.hold).map(|s| [s.x, s.y, s.w, s.h])).collect()
    }

    /// Everything needed to carry on later from here.
    pub fn save(&self) -> String {
        let random = self.script.world.random.borrow().as_ref().map_or(0, |r| r.0);
        let mut saved = json!({ "state": to_json(&self.state), "random": random.to_string(), "seed": self.seed.to_string() });
        if self.stage {
            saved["start"] = to_json(&self.start);
        }
        saved.to_string()
    }

    /// Carries on from `save`. False when it was saved from another puzzle.
    pub fn restore(&mut self, saved: &str) -> Result<bool, String> {
        let saved: Value = serde_json::from_str(saved).map_err(|e| e.to_string())?;
        if saved["seed"].as_str() != Some(self.seed.to_string().as_str()) {
            return Ok(false);
        }
        let before = std::mem::replace(&mut self.state, from_json(&saved["state"]));
        self.script.world.start_over();
        if let Some(random) = saved["random"].as_str().and_then(|v| v.parse().ok()) {
            *self.script.world.random.borrow_mut() = Some(Random(random));
        }
        self.undo.clear();
        // (What was saved may be in the middle of something, though the game was at rest until now)
        self.moving = self.script.has("on_frame");
        // (One with stages, saved before it kept where its stage began, is reset to here and never to the game's very start)
        let began = if saved["start"].is_object() { Some(from_json(&saved["start"])) } else { self.has_stages().then(|| self.state.clone()) };
        // (A game changed since then may not understand what it saved)
        if self.look().and_then(|()| self.items(false)).is_err() {
            self.state = before;
            self.look()?;
            return Ok(false);
        }
        if let Some(start) = began {
            (self.start, self.stage) = (start, true);
        }
        Ok(true)
    }

    /// Shows what somebody else made, from the `link` in a game's address. False when the game has no use for it. Anyone can
    /// change an address, so only plain letters and digits ever reach the script.
    pub fn open_link(&mut self, link: &str) -> Result<bool, String> {
        if link.is_empty() || !is_link(link) || !self.script.has("open_link") {
            return Ok(false);
        }
        let answer = self.step("open_link", vec![link.to_string().into()])?;
        self.after(&answer)?;
        Ok(!matches!(answer, Answer::Nothing))
    }

    /// Opens the game's challenge of the day, in place of its first screen. False for a game that has none of its own.
    pub fn open_today(&mut self) -> Result<bool, String> {
        if !self.data.one_a_day {
            return Ok(false);
        }
        let spot = self.words("to_today")?;
        self.moving = self.script.has("on_frame");
        self.look()?;
        if !spot.is_empty() {
            self.run(vec![Event::Spot(spot)])?;
        }
        Ok(true)
    }

    /// Whether its script begins one stage after another (`"fresh"`), each of which Reset goes back to the start of.
    fn has_stages(&self) -> bool {
        self.data.undo && self.script.stages
    }

    /// Whether something is moving only for show, such as a piece on its way to its new place.
    pub fn is_animating(&self) -> bool {
        self.script.world.effects.borrow().is_moving()
    }

    /// Whether something on the board moves by itself all the time, such as a goo's breath. The board has to be drawn again
    /// for it. When only the backdrop moves, what `items` gave last will do.
    pub fn is_alive(&self) -> bool {
        self.script.world.effects.borrow().alive
    }

    /// The player asked their device for less motion.
    pub fn is_calm(&self) -> bool {
        self.script.world.effects.borrow().calm
    }

    /// How long wind, water, and breath have gone on for, in seconds.
    pub fn time(&self) -> f32 {
        self.script.world.effects.borrow().time
    }

    /// Moves what's only for show on by some seconds.
    pub fn animate(&mut self, seconds: f32) {
        self.script.world.effects.borrow_mut().step(seconds);
    }

    /// The seconds until a goo does something by itself, when there is one.
    pub fn rest(&self) -> Option<f32> {
        self.script.world.effects.borrow().rest()
    }

    /// Has some goo do something by itself, such as blink.
    pub fn stir(&mut self) {
        self.script.world.effects.borrow_mut().stir();
    }

    /// Brings the board in, once the player can see it.
    pub fn enter(&mut self) {
        self.script.world.effects.borrow_mut().enter();
    }

    /// Skips movement that's only for show, for players who asked their device for less.
    pub fn set_calm(&mut self, calm: bool) {
        self.script.world.effects.borrow_mut().calm = calm;
    }

    /// How far in the board is, from 0 to 1, and how far to move the whole view.
    pub fn view(&self) -> (f32, [f32; 2]) {
        let effects = self.script.world.effects.borrow();
        (effects.entered(), effects.shift())
    }

    /// The solid things in what `items` last drew, which go behind the rest.
    pub fn scene(&mut self) -> Option<Scene> {
        self.script.world.scene()
    }

    /// The game's own painting, a square 1 wide, when its script has an `art` to draw one. It's painted once, and `art_piece`
    /// shows parts of it.
    pub fn art(&mut self) -> Result<Vec<Item>, String> {
        if !self.script.has("art") {
            return Ok(Vec::new());
        }
        let world = self.script.world.clone();
        world.items.borrow_mut().clear();
        world.lift.set(0.0);
        drop(self.script.call("art", &mut self.state, vec![])?);
        Ok(world.items.take())
    }

    /// How many times the game was started over, each of which needs its painting made again.
    pub fn round(&self) -> i64 {
        self.script.world.round.get()
    }

    /// What to draw now, in order. `focused` shows where the keyboard is.
    pub fn items(&mut self, focused: bool) -> Result<Vec<Item>, String> {
        let world = self.script.world.clone();
        world.items.borrow_mut().clear();
        world.solids.borrow_mut().clear();
        world.flying.borrow_mut().clear();
        world.lift.set(0.0);
        world.runs.borrow_mut().clear();
        world.effects.borrow_mut().alive = false;
        world.air.set(Default::default());
        world.tints.take();
        world.dark.take();
        world.beams.borrow_mut().clear();
        world.land.take();
        *world.drag.borrow_mut() = self.drag_map();
        self.draw_grid()?;
        for piece in &self.data.pieces {
            if let Piece::Picture(p) = piece {
                world.picture(&p.picture, [p.x, p.y, p.w, p.h], "#000000", 0.0).map_err(|e| e.to_string())?;
            }
        }
        drop(self.script.call("draw", &mut self.state, vec![])?);
        cards::fly(&world).map_err(|e| e.to_string())?;
        self.draw_controls()?;
        if focused && self.input.by_keys {
            let place = match &self.input.focus {
                Some(Focus::Cell(row, col)) => self.input.board.map(|b| {
                    let (w, h) = (b.w / b.cols as f32, b.h / b.rows as f32);
                    [b.x + *col as f32 * w, b.y + *row as f32 * h, w, h]
                }),
                Some(Focus::Spot(id)) => self.spots.iter().find(|spot| spot.id == *id).map(|s| [s.x, s.y, s.w, s.h]),
                None => None,
            };
            if let Some([x, y, w, h]) = place {
                // (Two colors, so it shows on any other)
                for (out, line, color) in [(0.0, 0.012, "#ffffff"), (0.0, 0.008, "#1546c0")] {
                    world.shape(Kind::Rect, true, [x - out, y - out, w + out * 2.0, h + out * 2.0, 0.008], line, color).map_err(|e| e.to_string())?;
                }
            }
        }
        self.draw_watch()?;
        let mut items = world.items.take();
        let mut effects = world.effects.borrow_mut();
        effects.settle();
        effects.items(&mut items);
        let runs = world.runs.take();
        if let Some(fold) = &*world.fold.borrow() {
            fold.items(&mut items, self.data.height, &runs);
        }
        Ok(items)
    }

    fn draw_grid(&self) -> Result<(), String> {
        let (Some(grid), Some(board)) = (self.data.grid(), self.input.board) else { return Ok(()) };
        // (A demo may be at another level, with a board of another size)
        let (_, rows, cols) = self.script.world.grid.get();
        self.grid_shapes(grid, Board { rows, cols, ..board }).map_err(|e| e.to_string())
    }

    fn grid_shapes(&self, grid: &GridPiece, b: Board) -> Result<(), Box<rhai::EvalAltResult>> {
        let world = &self.script.world;
        let (w, h) = (b.w / b.cols as f32, b.h / b.rows as f32);
        if !grid.frame.is_empty() {
            world.floor([b.x, b.y, b.w, b.h], if grid.floor.is_empty() { &self.data.background } else { &grid.floor })?;
        }
        if !grid.fill.is_empty() {
            for row in 0..b.rows {
                for col in 0..b.cols {
                    let fill = if (row + col) % 2 == 1 && !grid.fill2.is_empty() { &grid.fill2 } else { &grid.fill };
                    world.shape(Kind::Rect, false, [b.x + col as f32 * w, b.y + row as f32 * h, w, h, 0.0], 0.0, fill)?;
                }
            }
        }
        world.grid_lines()?;
        if !grid.frame.is_empty() {
            world.rim([b.x, b.y, b.w, b.h], &grid.frame)?;
        }
        Ok(())
    }

    fn draw_controls(&mut self) -> Result<(), String> {
        let world = self.script.world.clone();
        for piece in &self.data.pieces {
            match piece {
                Piece::Button(b) => {
                    let Some([left, top, wide, high]) = shown(&self.script, &mut self.state, b)? else { continue };
                    let lit = self.script.has("lit") && self.script.call("lit", &mut self.state, vec![b.id.clone().into()])?.as_bool() == Ok(true);
                    let pressing = self.input.is_pressing(&b.id);
                    let fill = if b.fill.is_empty() { "#0b78ce" } else { &b.fill };
                    let ink = if b.color.is_empty() { "#ffffff" } else { &b.color };
                    let (fill, ink) = if lit { (ink, fill) } else { (fill, ink) };
                    let small = world.effects.borrow_mut().glide(&format!("button {}", b.id), if pressing { 0.9 } else { 1.0 });
                    let (w, h) = (wide * small, high * small);
                    let (x, y) = (left + (wide - w) / 2.0, top + (high - h) / 2.0);
                    let draw = || {
                        world.shape(Kind::Rect, false, [x, y, w, h, h.min(w) * 0.2], 0.0, fill)?;
                        if lit {
                            world.shape(Kind::Rect, true, [x, y, w, h, h.min(w) * 0.2], 0.008, ink)?;
                        }
                        let text = fill_in(&b.text, &self.state);
                        let mut room = [x + w / 2.0, w * 0.9];
                        if !b.picture.is_empty() {
                            // Before the text, both in the middle together, or alone and larger
                            let side = h.min(w) * if text.is_empty() { 0.7 } else { 0.5 };
                            let mut left = x + (w - side) / 2.0;
                            if !text.is_empty() {
                                let gap = side * 0.35;
                                let wide = (text.chars().count() as f32 * h * 0.31).min(w * 0.9 - side - gap);
                                left = x + (w - side - gap - wide) / 2.0;
                                room = [left + side + gap + wide / 2.0, wide];
                            }
                            let place = [left, y + (h - side) / 2.0 - h * 0.02, side, side];
                            if self.data.pictures.contains_key(&b.picture) {
                                world.picture(&b.picture, place, ink, 0.0)?;
                            } else {
                                world.sign(&b.picture, true, [place[0], place[1], side, side, 0.0], ink)?;
                            }
                        }
                        if !text.is_empty() {
                            world.text(&text, [room[0], y + h / 2.0, h * 0.5], Align::Center, [room[1], h], ink)?;
                        }
                        Ok::<_, Box<rhai::EvalAltResult>>(())
                    };
                    draw().map_err(|e| e.to_string())?;
                }
                Piece::Text(t) => {
                    let align = match t.align.as_str() {
                        "left" => Align::Left,
                        "right" => Align::Right,
                        _ => Align::Center,
                    };
                    let color = if t.color.is_empty() { "#000000" } else { &t.color };
                    world.text(&fill_in(&t.text, &self.state), [t.x, t.y, t.size], align, [0.0; 2], color).map_err(|e| e.to_string())?;
                }
                _ => {}
            }
        }
        Ok(())
    }

    /// Where the keyboard is, in words, for screen readers.
    pub fn describe(&mut self) -> Result<String, String> {
        match self.input.focus.clone() {
            Some(Focus::Cell(row, col)) => {
                let place = format!("Row {}, column {}", row + 1, col + 1);
                if !self.script.has("describe") {
                    return Ok(place);
                }
                let says = self.script.call("describe", &mut self.state, vec![(row as INT).into(), (col as INT).into()])?;
                Ok(format!("{place}. {says}"))
            }
            Some(Focus::Spot(id)) => Ok(self.spots.iter().find(|spot| spot.id == id).map(|spot| spot.label.clone()).unwrap_or_default()),
            None => Ok(String::new()),
        }
    }

    /// Passes a touch or mouse press in, with its place in the view as the script has it. True when there's something new to draw.
    pub fn pointer(&mut self, phase: PointerPhase, x: f32, y: f32) -> Result<bool, String> {
        let part = self.script.world.fold.borrow().as_ref().map_or(0, |fold| fold.part_at([x, y]));
        self.script.world.carrier.set(part);
        self.pressed_at(0, phase, x, y)
    }

    /// The same for one of several fingers, each with its own number, at a place on the screen: that's another than in the view
    /// while its parts are side by side.
    pub fn touch(&mut self, finger: u32, phase: PointerPhase, x: f32, y: f32) -> Result<bool, String> {
        let known = self.folded.iter().find(|f| f.0 == finger).map(|f| f.1).filter(|_| phase != PointerPhase::Down);
        let [x, y] = match &*self.script.world.fold.borrow() {
            Some(fold) => {
                // (What's carried is over the part it shows on. Any other finger stays on the part it came down on)
                let carries = self.input.carrier() == Some(finger);
                let part = known.filter(|_| !carries).unwrap_or_else(|| fold.part_under([x, y]));
                if carries || self.input.dragged().is_none() {
                    self.script.world.carrier.set(part);
                }
                if phase == PointerPhase::Down {
                    self.folded.retain(|f| f.0 != finger);
                    self.folded.push((finger, part));
                }
                // (Between two parts it goes on past the side of one, but isn't dropped on anything there)
                if carries && phase == PointerPhase::Move { fold.past(part, [x, y]) } else { fold.back(part, [x, y]) }
            }
            None => [x, y],
        };
        if matches!(phase, PointerPhase::Up | PointerPhase::Cancel) {
            self.folded.retain(|f| f.0 != finger);
        }
        self.pressed_at(finger, phase, x, y)
    }

    fn pressed_at(&mut self, finger: u32, phase: PointerPhase, x: f32, y: f32) -> Result<bool, String> {
        if (self.finished || (self.script.world.demo.get() && !self.hand)) && phase != PointerPhase::Cancel {
            return Ok(false);
        }
        let was = (self.input.dragged().is_some(), self.input.focus.clone());
        let events = self.input.touch(finger, phase, x, y, &self.spots);
        let pressing = self.input.pressing();
        // (A game that had come to rest goes on, since it may ask what's pressed)
        self.moving |= pressing != *self.script.world.pressing.borrow() && self.script.has("on_frame");
        *self.script.world.pressing.borrow_mut() = pressing;
        *self.script.world.aimed.borrow_mut() = self.input.aimed();
        *self.script.world.fingers.borrow_mut() = self.input.fingers();
        // (Something let go of is where the finger was last, whether that was ever drawn or not)
        if self.input.dragged().is_some() {
            *self.script.world.drag.borrow_mut() = self.drag_map();
        }
        let changed = self.run(events)?;
        // (After that nothing is held any more, also before the next picture)
        *self.script.world.drag.borrow_mut() = self.drag_map();
        // (Where something can be dropped may only be there to press while it's held)
        if was.0 != self.input.dragged().is_some() {
            self.look()?;
        }
        Ok(changed || was.0 || self.input.dragged().is_some() || was.1 != self.input.focus || matches!(phase, PointerPhase::Down | PointerPhase::Up))
    }

    /// Passes a key in, named as the browser names it, or `Jump`, which goes between the board and its buttons. False when the game has no use for it.
    pub fn key(&mut self, key: &str) -> Result<bool, String> {
        if self.finished || (self.script.world.demo.get() && !self.hand) {
            return Ok(false);
        }
        if key == "Jump" {
            return Ok(self.input.jump(&self.spots));
        }
        let fresh = self.script.world.held.borrow_mut().insert(key.to_string());
        let choosing = self.input.jumped.is_some() && (key.starts_with("Arrow") || key == "Enter" || key == " ");
        if choosing && !key.starts_with("Arrow") && let Some(Focus::Spot(id)) = self.input.focus.clone() {
            let button = self.spots.iter().find(|spot| spot.id == id).is_some_and(|spot| spot.button);
            self.input.by_keys = true;
            self.run(vec![if button { Event::Button(id) } else { Event::Spot(id) }])?;
            return Ok(true);
        }
        if self.script.has("on_key") && !choosing {
            let answer = self.step("on_key", vec![key.to_string().into()])?;
            if !matches!(answer, Answer::Nothing) {
                self.after(&answer)?;
                return Ok(true);
            }
        }
        match self.input.key(key, &self.spots) {
            Some(events) => {
                self.run(events)?;
                Ok(true)
            }
            // A game that asks which keys are held uses the ones that move things.
            None => Ok(self.script.has("on_frame") && (key.starts_with("Arrow") || key == " ") && (fresh || !key.is_empty())),
        }
    }

    pub fn key_up(&mut self, key: &str) {
        self.script.world.held.borrow_mut().remove(key);
    }

    /// Lets go of every key, when they'd no longer be heard. Fingers and the mouse are still followed.
    pub fn let_go_keys(&mut self) {
        self.script.world.held.borrow_mut().clear();
    }

    /// Lets go of every key and finger, such as when the game is paused.
    pub fn let_go(&mut self) {
        self.script.world.held.borrow_mut().clear();
        self.script.world.pressing.borrow_mut().clear();
        self.script.world.aimed.take();
        *self.script.world.drag.borrow_mut() = Dynamic::UNIT;
        self.script.world.fingers.borrow_mut().clear();
        self.input.let_go();
    }

    /// Tells the game what time it is where the player is, in seconds since the start of 1970.
    pub fn set_clock(&mut self, seconds: i64) {
        self.script.world.clock.set(seconds);
    }

    /// Tells the game what day it is where the player is, counted from the start of 1970.
    pub fn set_today(&mut self, day: i64) {
        self.script.world.today.set(day);
    }

    /// Moves the game on by some seconds. True when there's something new to draw.
    pub fn frame(&mut self, seconds: f32) -> Result<bool, String> {
        if !self.moving {
            return Ok(false);
        }
        // (Only now: a browser asks for no more frames once a game has come to rest)
        let passed = &self.script.world.passed;
        passed.set(passed.get() + f64::from(seconds.clamp(0.0, 0.05)));
        // (A long gap, such as after the page was hidden, would carry things through walls)
        let step = f64::from(seconds.clamp(0.0, 0.05));
        if self.script.has("on_frame") {
            let more = self.script.call("on_frame", &mut self.state, vec![step.into()])?;
            // (A demo never comes to rest, even where the game waits for the player)
            // (Nor does a game where somebody has just begun to talk, since a line can't be tapped away in its first moment)
            let world = &self.script.world;
            let new_line = world.line.get().is_some_and(|began| world.passed.get() - began < 0.5);
            self.moving = more.as_bool() == Ok(true) || world.demo.get() || new_line;
            // (With no on_frame, only a press changes what can be pressed, and each one looks for itself)
            self.look()?;
        }
        if self.watch.is_some() {
            self.watch(step as f32)?;
        }
        if !self.finished {
            self.check()?;
        }
        Ok(true)
    }

    /// Puts parts of the state as they should be, for a guide's pictures.
    pub(crate) fn put(&mut self, parts: &Value) -> Result<(), String> {
        let mut state = self.state();
        for (name, value) in parts.as_object().ok_or("There's nothing to set")? {
            if state.get(name).is_none() {
                return Err(format!("The game has no {name} to set"));
            }
            state[name] = value.clone();
        }
        self.state = from_json(&state);
        self.moving = self.script.has("on_frame");
        self.look()?;
        self.check()
    }

    pub fn undo(&mut self) -> Result<bool, String> {
        let Some(state) = self.undo.pop() else { return Ok(false) };
        self.state = state;
        self.set_back()?;
        Ok(true)
    }

    pub fn reset(&mut self) -> Result<(), String> {
        self.state = self.start.clone();
        self.script.world.start_over();
        self.undo.clear();
        self.set_back()
    }

    fn set_back(&mut self) -> Result<(), String> {
        self.finished = false;
        self.won = false;
        self.script.world.effects.borrow_mut().won = false;
        self.result.clear();
        self.before_drag = None;
        self.moving = self.script.has("on_frame");
        self.look()
    }

    fn drag_map(&self) -> Dynamic {
        let Some((id, dx, dy)) = self.input.dragged() else { return Dynamic::UNIT };
        let over = self.input.dragged_at().and_then(|at| Input::dropped_on(id, (dx, dy), at, &self.spots));
        let mut map = Map::new();
        map.insert("over".into(), over.map(|spot| spot.id.clone()).unwrap_or_default().into());
        map.insert("id".into(), id.to_string().into());
        map.insert("dx".into(), f64::from(dx).into());
        map.insert("dy".into(), f64::from(dy).into());
        map.into()
    }

    /// Finds what can be pressed now.
    fn look(&mut self) -> Result<(), String> {
        // (First, since where things are can depend on it)
        self.set_fold()?;
        let mut spots = Vec::new();
        if self.script.has("spots") {
            let list = self.script.call("spots", &mut self.state, vec![])?;
            for item in list.into_array().map_err(|_| String::from("spots gives a list"))? {
                let Some(map) = item.try_cast::<Map>() else { return Err(String::from("Each of spots is a map with id, x, y, w, and h")) };
                let text = |name: &str| map.get(name).map(Dynamic::to_string).unwrap_or_default();
                let number = |name: &str| map.get(name).and_then(|v| v.as_float().ok().or_else(|| v.as_int().ok().map(|v| v as f64))).unwrap_or(0.0) as f32;
                spots.push(Spot {
                    id: text("id"),
                    x: number("x"),
                    y: number("y"),
                    w: number("w"),
                    h: number("h"),
                    label: text("label"),
                    drag: map.get("drag").is_some_and(|v| v.as_bool() == Ok(true)),
                    hold: map.get("hold").is_some_and(|v| v.as_bool() == Ok(true)),
                    aim: map.get("aim").is_some_and(|v| v.as_bool() == Ok(true)),
                    button: false,
                    key: String::new(),
                });
            }
        }
        for piece in &self.data.pieces {
            if let Piece::Button(b) = piece
                && let Some([x, y, w, h]) = shown(&self.script, &mut self.state, b)?
            {
                let label = if b.label.is_empty() { fill_in(&b.text, &self.state) } else { b.label.clone() };
                spots.push(Spot { id: b.id.clone(), x, y, w, h, label, drag: false, hold: false, aim: false, button: true, key: b.key.clone() });
            }
        }
        if self.grid.is_some() && self.script.has("has_grid") {
            let there = self.script.call("has_grid", &mut self.state, vec![])?.as_bool() != Ok(false);
            self.input.board = self.grid.filter(|_| there);
        }
        self.input.reaches = !["on_press", "on_move", "on_release"].iter().any(|f| self.script.has(f));
        let holds = self.script.has("on_long");
        if let Some(board) = &mut self.input.board { board.holds = holds; }
        self.spots = spots;
        self.input.settle(&self.spots);
        Ok(())
    }

    /// Runs one handler. Its changes stay only when it says it made some.
    fn step(&mut self, function: &str, args: Vec<Dynamic>) -> Result<Answer, String> {
        if !self.script.has(function) {
            return Ok(Answer::Nothing);
        }
        if !self.data.undo {
            let answer = self.script.call(function, &mut self.state, args)?;
            return Ok(if answer.as_bool() == Ok(false) || answer.is_unit() { Answer::Nothing } else { Answer::Keep });
        }
        let before = self.state.clone();
        match self.script.call(function, &mut self.state, args) {
            Ok(answer) if answer.as_bool() == Ok(true) => {
                let step = if function == "on_drag" || function == "on_drag_end" { self.before_drag.take() } else { Some(before) };
                if let Some(step) = step {
                    if self.undo.len() == MOST_UNDO {
                        drop(self.undo.remove(0));
                    }
                    self.undo.push(step);
                }
                Ok(Answer::Changed)
            }
            Ok(answer) if answer.is_string() => {
                // (A new stage: Undo must not go back into the one before, and take what was won there with it)
                if answer.to_string() == "fresh" {
                    self.undo.clear();
                    // (Reset goes back to here too, or it would take every stage won so far with it)
                    self.start = self.state.clone();
                    self.stage = true;
                }
                Ok(Answer::Keep)
            }
            Ok(_) => {
                self.state = before;
                Ok(Answer::Nothing)
            }
            Err(error) => {
                // A handler that failed part way leaves nothing half done.
                self.state = before;
                Err(error)
            }
        }
    }

    /// Runs the script for each event. A whole drag is one step to undo.
    fn run(&mut self, events: Vec<Event>) -> Result<bool, String> {
        let mut changed = false;
        for event in events {
            if self.finished {
                break;
            }
            let float = |v: f32| Dynamic::from_float(f64::from(v));
            let int = |v: usize| Dynamic::from_int(v as INT);
            let pressed = if let Event::Press(x, y) = event { Some((x, y)) } else { None };
            let (function, args) = match event {
                Event::Tap(row, col) => ("on_tap", vec![int(row), int(col)]),
                Event::Long(row, col) => (if self.script.has("on_long") { "on_long" } else { "on_tap" }, vec![int(row), int(col)]),
                Event::Drag { row, col, first } => {
                    if first && self.data.undo {
                        self.before_drag = Some(self.state.clone());
                    }
                    ("on_drag", vec![int(row), int(col), first.into()])
                }
                Event::DragEnd => ("on_drag_end", vec![]),
                Event::Button(id) => ("on_button", vec![id.into()]),
                Event::Spot(id) => ("on_spot", vec![id.into()]),
                Event::Drop { id, over } => ("on_drop", vec![id.into(), over.into()]),
                Event::Focus(row, col) => ("on_focus", vec![int(row), int(col)]),
                Event::Press(x, y) => ("on_press", vec![float(x), float(y)]),
                Event::Hold(x, y) => ("on_hold", vec![float(x), float(y)]),
                Event::Move(x, y) => ("on_move", vec![float(x), float(y)]),
                Event::Release(x, y) => ("on_release", vec![float(x), float(y)]),
            };
            let mut answer = self.step(function, args)?;
            // (A press that did nothing may have been meant for a small spot beside it)
            if let (Some((x, y)), Answer::Nothing) = (pressed, &answer) && let Some(spot) = self.input.beside(x, y, &self.spots).filter(|spot| !spot.hold) {
                let (function, id) = (if spot.button { "on_button" } else { "on_spot" }, spot.id.clone());
                answer = self.step(function, vec![id.into()])?;
            }
            changed |= !matches!(answer, Answer::Nothing);
            self.after(&answer)?;
        }
        Ok(changed)
    }

    fn after(&mut self, answer: &Answer) -> Result<(), String> {
        if matches!(answer, Answer::Nothing) {
            return Ok(());
        }
        self.moving = self.script.has("on_frame");
        self.look()?;
        self.check()
    }

    /// Asks the script whether the game is over: `true` when won, or words about how it ended, or a map with `won` and
    /// `text`.
    fn check(&mut self) -> Result<(), String> {
        self.ask_finished()?;
        if self.won {
            let world = &self.script.world;
            world.effects.borrow_mut().confetti(&world.bright());
        }
        Ok(())
    }

    fn ask_finished(&mut self) -> Result<(), String> {
        let answer = self.script.call("finished", &mut self.state, vec![])?;
        if let Ok(done) = answer.as_bool() {
            self.finished = done;
            self.won = done;
            self.result.clear();
        } else if let Some(map) = answer.read_lock::<Map>() {
            self.finished = true;
            self.won = map.get("won").is_some_and(|v| v.as_bool() == Ok(true));
            self.result = map.get("text").map(Dynamic::to_string).unwrap_or_default();
        } else if answer.is_string() {
            self.finished = true;
            self.won = false;
            self.result = answer.to_string();
        }
        self.script.world.effects.borrow_mut().won = self.won;
        Ok(())
    }
}

/// Where a button is now, or nothing when it isn't there. A script can hide some with `shows(id)`, or give another place.
fn shown(script: &Script, state: &mut Dynamic, button: &ButtonPiece) -> Result<Option<[f32; 4]>, String> {
    let own = [button.x, button.y, button.w, button.h];
    if !script.has("shows") {
        return Ok(Some(own));
    }
    let answer = script.call("shows", state, vec![button.id.clone().into()])?;
    if let Some(place) = answer.read_lock::<Map>() {
        let number = |name: &str, or: f32| place.get(name).and_then(|v| v.as_float().ok().or_else(|| v.as_int().ok().map(|v| v as f64))).map_or(or, |v| v as f32);
        return Ok(Some([number("x", own[0]), number("y", own[1]), number("w", own[2]), number("h", own[3])]));
    }
    Ok((answer.as_bool() != Ok(false)).then_some(own))
}

/// `Score {score}` with that part of the state in its place.
fn fill_in(text: &str, state: &Dynamic) -> String {
    let Some(map) = state.read_lock::<Map>() else { return text.to_string() };
    let mut out = String::new();
    let mut rest = text;
    while let Some((before, after)) = rest.split_once('{') {
        out.push_str(before);
        let Some((name, after)) = after.split_once('}') else {
            out.push('{');
            rest = after;
            continue;
        };
        match map.get(name) {
            Some(value) => out.push_str(&value.to_string()),
            None => out.push_str(&format!("{{{name}}}")),
        }
        rest = after;
    }
    out + rest
}
