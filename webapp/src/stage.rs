use crate::renderer::{Look, Renderer};
use fabric_engine_web::{GameData, Player, PointerPhase, Style, kit};
use serde_json::json;
use wasm_bindgen::prelude::*;
use web_sys::OffscreenCanvas;

/// Runs and draws one game. It lives in the game's own worker (src-js/game-worker.js), so a game's script never holds up
/// the page.
#[wasm_bindgen]
pub struct Stage {
    canvas: OffscreenCanvas,
    renderer: Renderer,
    player: Option<Player>,
    style: Style,
}

const NO_GAME: &str = "No game is open";

#[wasm_bindgen]
impl Stage {
    #[wasm_bindgen(constructor)]
    pub fn new(canvas: OffscreenCanvas) -> Result<Stage, JsValue> {
        Ok(Self { renderer: Renderer::new(canvas.clone())?, canvas, player: None, style: Style::Flat })
    }

    /// Opens a game's puzzle, and carries on from `saved` when that was the same puzzle. Gives its status.
    pub fn open(&mut self, data: &str, script: &str, level: usize, seed: f64, words: &str, saved: &str) -> Result<String, JsValue> {
        self.player = None;
        let mut player = Player::new(data, script, level, seed as u64, words)?;
        if !saved.is_empty() {
            player.restore(saved)?;
        }
        self.style = player.style();
        self.player = Some(player);
        self.status()
    }

    fn player(&mut self) -> Result<&mut Player, JsValue> {
        self.player.as_mut().ok_or_else(|| NO_GAME.into())
    }

    pub fn status(&mut self) -> Result<String, JsValue> {
        let status = self.player()?.status()?;
        serde_json::to_string(&status).map_err(|e| e.to_string().into())
    }

    /// The puzzle, with its solution when its maker gives one, as JSON.
    pub fn puzzle(&mut self) -> Result<String, JsValue> {
        Ok(self.player()?.puzzle().to_string())
    }

    pub fn draw(&mut self, focused: bool) -> Result<(), JsValue> {
        self.paint(focused, true)
    }

    /// Draws once with the board still out of sight, so the slow first drawing is over before the player starts.
    pub fn prepare(&mut self) -> Result<(), JsValue> {
        self.paint(false, false)
    }

    fn paint(&mut self, focused: bool, shown: bool) -> Result<(), JsValue> {
        let player = self.player.as_mut().ok_or(NO_GAME)?;
        let items = player.items(focused)?;
        let scene = player.scene();
        let look = Look { style: self.style, background: player.background(), height: player.height(), view: if shown { player.view() } else { (0.0, [0.0; 2]) } };
        self.renderer.draw(&items, scene.as_ref(), &look)
    }

    pub fn resize(&self, width: u32, height: u32) {
        self.renderer.resize(width, height);
    }

    /// Set up drawing again after the browser took the graphics away and gave them back.
    pub fn restore_graphics(&mut self) -> Result<(), JsValue> {
        self.renderer = Renderer::new(self.canvas.clone())?;
        Ok(())
    }

    /// Another art style by name. False when there is none of that name.
    pub fn set_style(&mut self, name: &str) -> bool {
        let style = Style::named(name);
        self.style = style.unwrap_or(self.style);
        style.is_some()
    }

    /// `phase` is down, move, up, long, or cancel; `x` and `y` go from 0 to 1 across and down the canvas. True when
    /// there's something new to draw.
    pub fn pointer(&mut self, phase: &str, x: f32, y: f32) -> Result<bool, JsValue> {
        let phase = match phase {
            "down" => PointerPhase::Down,
            "move" => PointerPhase::Move,
            "up" => PointerPhase::Up,
            "long" => PointerPhase::Long,
            _ => PointerPhase::Cancel,
        };
        let player = self.player()?;
        let y = y * player.height();
        Ok(player.pointer(phase, x, y)?)
    }

    /// True when the game used the key.
    pub fn key(&mut self, key: &str) -> Result<bool, JsValue> {
        Ok(self.player()?.key(key)?)
    }

    pub fn key_up(&mut self, key: &str) -> Result<(), JsValue> {
        self.player()?.key_up(key);
        Ok(())
    }

    pub fn let_go(&mut self) -> Result<(), JsValue> {
        self.player()?.let_go();
        Ok(())
    }

    pub fn frame(&mut self, seconds: f32) -> Result<bool, JsValue> {
        Ok(self.player()?.frame(seconds)?)
    }

    /// Moves what's only for show on, such as a piece gliding to its new place.
    pub fn animate(&mut self, seconds: f32) -> Result<(), JsValue> {
        self.player()?.animate(seconds);
        Ok(())
    }

    pub fn is_animating(&mut self) -> Result<bool, JsValue> {
        Ok(self.player()?.is_animating())
    }

    /// The seconds until something should be done with `stir`, or -1 for never.
    pub fn rest(&mut self) -> Result<f32, JsValue> {
        Ok(self.player()?.rest().unwrap_or(-1.0))
    }

    /// Has a goo do something by itself, such as blink, when nothing has happened for a while.
    pub fn stir(&mut self) -> Result<(), JsValue> {
        self.player()?.stir();
        Ok(())
    }

    /// Brings the board in, when the player first sees it. `calm` is for players who asked for less motion.
    pub fn enter(&mut self, calm: bool) -> Result<(), JsValue> {
        let player = self.player()?;
        player.set_calm(calm);
        player.enter();
        Ok(())
    }

    /// Letters were drawn before their font had come, so draw them again with it.
    pub fn forget_letters(&mut self) {
        self.renderer.forget_letters();
    }

    pub fn undo(&mut self) -> Result<bool, JsValue> {
        Ok(self.player()?.undo()?)
    }

    pub fn reset(&mut self) -> Result<(), JsValue> {
        Ok(self.player()?.reset()?)
    }

    pub fn describe(&mut self) -> Result<String, JsValue> {
        Ok(self.player()?.describe()?)
    }

    /// Plays one move of a guide, such as `["cell", 0, 1]`. The engine's guide.rs lists them.
    pub fn act(&mut self, action: &str) -> Result<(), JsValue> {
        let action = serde_json::from_str(action).map_err(|e| e.to_string())?;
        Ok(self.player()?.act(&action)?)
    }

    /// Where a guide's move is made, as JSON, with places as `x` and `y` in board widths.
    pub fn mark(&mut self, action: &str) -> Result<String, JsValue> {
        let action = serde_json::from_str(action).map_err(|e| e.to_string())?;
        Ok(self.player()?.mark(&action)?.to_string())
    }

    pub fn save(&mut self) -> Result<String, JsValue> {
        Ok(self.player()?.save())
    }
}

/// What's wrong with a game, or nothing when it can be played at every level. For Fabric Creator Web.
/// example
/// ```javascript,ignore
/// let problem = await webui.worker.check_game(data, script, words);
/// ```
#[wasm_bindgen]
pub fn check_game(data: &str, script: &str, words: &str) -> String {
    let levels = match GameData::read(data) {
        Ok(data) => data.levels.len().max(1),
        Err(problem) => return problem,
    };
    for level in 0..levels {
        let tried = Player::new(data, script, level, 1, words).and_then(|mut player| player.items(true).and_then(|_| player.status()));
        if let Err(problem) = tried {
            return if levels > 1 { format!("Level {}: {problem}", level + 1) } else { problem };
        }
    }
    String::new()
}

/// The puzzle makers there are, as JSON, for Fabric Creator Web to list.
#[wasm_bindgen]
pub fn puzzle_makers() -> String {
    json!(kit::MAKERS.map(|(name, about)| json!({ "name": name, "about": about }))).to_string()
}
