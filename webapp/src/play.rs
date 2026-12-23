use crate::renderer::Renderer;
use fabric_engine_web::{Player, PointerPhase, Style, kit};
use wasm_bindgen::prelude::*;
use web_sys::HtmlCanvasElement;

/// Make a puzzle, as JSON. It can take a while, so call it in the worker.
/// example
/// ```javascript,ignore
/// let puzzle = await webui.worker.make_puzzle('areas', 7, 20261222);
/// ```
#[wasm_bindgen]
pub fn make_puzzle(maker: &str, size: usize, seed: f64) -> Result<String, JsValue> {
    Ok(kit::make(maker, size, seed as u64)?)
}

/// A game being played on a canvas. app-game uses it on the page, not in the worker, since it needs the canvas.
#[wasm_bindgen]
pub struct GameView {
    player: Player,
    renderer: Renderer,
    style: Style,
}

#[wasm_bindgen]
impl GameView {
    #[wasm_bindgen(constructor)]
    pub fn new(canvas: HtmlCanvasElement, data: &str, script: &str, puzzle: &str) -> Result<GameView, JsValue> {
        let player = Player::new(data, script, puzzle)?;
        Ok(Self { style: player.style(), player, renderer: Renderer::new(canvas)? })
    }

    pub fn draw(&mut self, focused: bool) -> Result<(), JsValue> {
        let shapes = self.player.shapes(focused)?;
        self.renderer.draw(&shapes, self.style, self.player.background());
        Ok(())
    }

    /// Set up drawing again after the browser took the graphics away and gave them back.
    pub fn restore(&mut self, canvas: HtmlCanvasElement) -> Result<(), JsValue> {
        self.renderer = Renderer::new(canvas)?;
        Ok(())
    }

    /// Another art style by name. False when there is none of that name.
    pub fn set_style(&mut self, name: &str) -> bool {
        let style = Style::named(name);
        self.style = style.unwrap_or(self.style);
        style.is_some()
    }

    /// `phase` is down, move, up, or cancel; `x` and `y` go from 0 to 1 across the canvas. True when the game changed.
    pub fn pointer(&mut self, phase: &str, x: f32, y: f32) -> Result<bool, JsValue> {
        let phase = match phase {
            "down" => PointerPhase::Down,
            "move" => PointerPhase::Move,
            "up" => PointerPhase::Up,
            _ => PointerPhase::Cancel,
        };
        Ok(self.player.pointer(phase, x, y)?)
    }

    /// True when the game used the key.
    pub fn key(&mut self, key: &str) -> Result<bool, JsValue> {
        Ok(self.player.key(key)?.is_some())
    }

    pub fn undo(&mut self) -> bool {
        self.player.undo()
    }

    pub fn reset(&mut self) {
        self.player.reset();
    }

    pub fn can_undo(&self) -> bool {
        self.player.can_undo()
    }

    pub fn is_finished(&self) -> bool {
        self.player.is_finished()
    }

    pub fn describe(&mut self) -> Result<String, JsValue> {
        Ok(self.player.describe()?)
    }
}
