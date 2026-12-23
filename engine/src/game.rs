use crate::{
    grid::{CellEvent, Grid, PointerPhase},
    script::Script,
    shape::{Shape, Style, color},
};
use rhai::{Dynamic, INT, Map};
use serde::Deserialize;

/// A game's own data, apart from its script and puzzle.
#[derive(Clone, Debug, Deserialize)]
pub struct GameData {
    pub name: String,
    pub style: String,
    pub background: String,
    pub grid: Grid,
}

/// The most steps Undo goes back.
const MOST_UNDO: usize = 500;

/// A game being played. The script holds the rules; this holds everything every game shares: input, undo, reset, and
/// knowing when to draw again.
pub struct Player {
    data: GameData,
    script: Script,
    start: Dynamic,
    state: Dynamic,
    undo: Vec<Dynamic>,
    /// The state when the current drag began, until the drag changes something.
    before_drag: Option<Dynamic>,
    finished: bool,
}

impl Player {
    /// `data` and `puzzle` are JSON. The script's `start(puzzle)` gives the first state.
    pub fn new(data: &str, script: &str, puzzle: &str) -> Result<Self, String> {
        let data: GameData = serde_json::from_str(data).map_err(|e| e.to_string())?;
        if !(1..=32).contains(&data.grid.size) {
            return Err(String::from("A grid has from 1 to 32 cells a side"));
        }
        Style::named(&data.style).ok_or_else(|| format!("There is no art style named {}", data.style))?;
        color(&data.background).ok_or_else(|| format!("{} isn't a color", data.background))?;
        let script = Script::new(script)?;
        for needed in ["start", "draw", "on_tap", "finished"] {
            if !script.has(needed) {
                return Err(format!("The script needs a function named {needed}"));
            }
        }
        let puzzle = script.parse(puzzle)?;
        let start = script.call("start", &mut Dynamic::from(()), (puzzle,))?;
        Ok(Self { data, script, state: start.clone(), start, undo: Vec::new(), before_drag: None, finished: false })
    }

    pub fn style(&self) -> Style {
        Style::named(&self.data.style).unwrap_or_default()
    }

    pub fn background(&self) -> [f32; 4] {
        color(&self.data.background).unwrap_or([1.0; 4])
    }

    pub fn is_finished(&self) -> bool {
        self.finished
    }

    pub fn can_undo(&self) -> bool {
        !self.undo.is_empty()
    }

    /// What to draw now. `focused` shows the cell the keyboard is on.
    pub fn shapes(&mut self, focused: bool) -> Result<Vec<Shape>, String> {
        let focus = if focused { self.cursor_map() } else { Dynamic::UNIT };
        self.script.draw(&mut self.state, focus)
    }

    /// The cell the keyboard is on, in words, for screen readers.
    pub fn describe(&mut self) -> Result<String, String> {
        let (row, col) = self.data.grid.cursor;
        let place = format!("Row {}, column {}", row + 1, col + 1);
        if !self.script.has("describe") {
            return Ok(place);
        }
        let says = self.script.call("describe", &mut self.state, (row as INT, col as INT))?;
        Ok(format!("{place}. {says}"))
    }

    /// Passes a touch or mouse press in, with its place from 0 to 1 across the view. True when the game changed.
    pub fn pointer(&mut self, phase: PointerPhase, x: f32, y: f32) -> Result<bool, String> {
        if self.finished {
            return Ok(false);
        }
        let events = self.data.grid.pointer(phase, x, y);
        self.run(events)
    }

    /// Passes a key in, named as the browser names it. `None` when the game has no use for it.
    pub fn key(&mut self, key: &str) -> Result<Option<bool>, String> {
        if self.finished {
            return Ok(None);
        }
        match self.data.grid.key(key) {
            Some(events) => self.run(events).map(Some),
            None => Ok(None),
        }
    }

    pub fn undo(&mut self) -> bool {
        let Some(state) = self.undo.pop() else { return false };
        self.state = state;
        self.finished = false;
        self.before_drag = None;
        true
    }

    pub fn reset(&mut self) {
        self.state = self.start.clone();
        self.undo.clear();
        self.finished = false;
        self.before_drag = None;
    }

    fn cursor_map(&self) -> Dynamic {
        let (row, col) = self.data.grid.cursor;
        let mut map = Map::new();
        map.insert("row".into(), (row as INT).into());
        map.insert("col".into(), (col as INT).into());
        map.into()
    }

    /// Runs the script for each event. A script's handler says whether it changed the game, and a whole drag is one
    /// step to undo.
    fn run(&mut self, events: Vec<CellEvent>) -> Result<bool, String> {
        let mut changed = false;
        for event in events {
            let before = self.state.clone();
            let (function, row, col, first) = match event {
                CellEvent::Tap(row, col) => ("on_tap", row, col, None),
                CellEvent::Drag { row, col, first } => ("on_drag", row, col, Some(first)),
            };
            if !self.script.has(function) {
                continue;
            }
            if first == Some(true) {
                self.before_drag = Some(before.clone());
            }
            let (row, col) = (row as INT, col as INT);
            let result = match first {
                None => self.script.call(function, &mut self.state, (row, col)),
                Some(first) => self.script.call(function, &mut self.state, (row, col, first)),
            };
            match result {
                Ok(answer) if answer.as_bool() == Ok(true) => {
                    let step = if first.is_some() { self.before_drag.take() } else { Some(before) };
                    if let Some(step) = step {
                        if self.undo.len() == MOST_UNDO {
                            drop(self.undo.remove(0));
                        }
                        self.undo.push(step);
                    }
                    changed = true;
                }
                Ok(_) => self.state = before,
                Err(error) => {
                    // A handler that failed part way leaves nothing half done.
                    self.state = before;
                    return Err(error);
                }
            }
        }
        if changed {
            self.finished = self.script.call("finished", &mut self.state, ())?.as_bool() == Ok(true);
        }
        Ok(changed)
    }
}
