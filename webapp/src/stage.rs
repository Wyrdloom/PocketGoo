use crate::renderer::{Look, Renderer};
use fabric_engine_web::{GameData, Player, PointerPhase, Scene, kit};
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
    /// The solid things last drawn.
    scene: Option<Scene>,
    /// Whether the game's own painting is there for its pieces to show.
    painted: Option<i64>,
}

const NO_GAME: &str = "No game is open";

#[wasm_bindgen]
impl Stage {
    #[wasm_bindgen(constructor)]
    pub fn new(canvas: OffscreenCanvas) -> Result<Stage, JsValue> {
        Ok(Self { renderer: Renderer::new(canvas.clone())?, canvas, player: None, scene: None, painted: None })
    }

    /// Opens a game's puzzle, and carries on from `saved` when that was the same puzzle. Gives its status.
    pub fn open(&mut self, data: &str, script: &str, level: usize, seed: f64, words: &str, saved: &str) -> Result<String, JsValue> {
        self.player = None;
        self.painted = None;
        let mut player = Player::new(data, script, level, seed as u64, words)?;
        if !saved.is_empty() {
            player.restore(saved)?;
        }
        player.set_clock(now());
        player.set_today(today());
        self.player = Some(player);
        self.status()
    }

    /// Has the game play itself, for somebody to watch.
    pub fn demo(&mut self, on: bool) -> Result<(), JsValue> {
        self.player()?.set_demo(on);
        Ok(())
    }

    /// Shows what somebody else made, from the game's address. False when the game has no use for it.
    pub fn open_link(&mut self, link: &str) -> Result<bool, JsValue> {
        Ok(self.player()?.open_link(link)?)
    }

    /// Opens today's challenge, in a game that keeps one of its own.
    pub fn open_today(&mut self) -> Result<bool, JsValue> {
        Ok(self.player()?.open_today()?)
    }

    fn player(&mut self) -> Result<&mut Player, JsValue> {
        self.player.as_mut().ok_or_else(|| NO_GAME.into())
    }

    pub fn status(&mut self) -> Result<String, JsValue> {
        let player = self.player()?;
        let mut status = player.status()?;
        let (margin, high) = (player.margin(), player.height());
        for [x, y, w, h] in &mut status.grabs {
            (*x, *y) = seen(margin, high, [*x, *y]);
            (*w, *h) = (*w / (1.0 + margin * 2.0), *h / (1.0 + margin * 2.0));
        }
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

    /// The canvas's, in pixels.
    fn size(&self) -> [f32; 2] {
        [self.canvas.width().max(1) as f32, self.canvas.height().max(1) as f32]
    }

    fn paint(&mut self, focused: bool, shown: bool) -> Result<(), JsValue> {
        let size = self.size();
        let player = self.player.as_mut().ok_or(NO_GAME)?;
        // (A demo goes from one game to another, each with a painting of its own)
        if self.painted != Some(player.round()) {
            let art = player.art()?;
            if !art.is_empty() {
                self.renderer.paint_art(&art)?;
            }
            self.painted = Some(player.round());
        }
        let [beside, over] = margin(player, size);
        player.set_spare([beside, over * player.height()])?;
        let items = player.items(focused)?;
        self.scene = player.scene();
        let look = look(player, shown, size);
        self.renderer.draw(&items, self.scene.as_ref(), &look)
    }

    /// Whether something moves all the time: clouds and grass in a backdrop, water, or a goo that breathes.
    pub fn lives(&mut self) -> Result<bool, JsValue> {
        let solid = self.scene.is_some();
        let player = self.player()?;
        Ok(!player.is_calm() && (solid || player.backdrop() > 0 || player.is_alive()))
    }

    /// Moves what lives on by some seconds and draws it. When that's only the backdrop, the script has nothing to do.
    pub fn live(&mut self, seconds: f32, focused: bool) -> Result<(), JsValue> {
        let size = self.size();
        let player = self.player.as_mut().ok_or(NO_GAME)?;
        player.animate(seconds);
        if player.is_alive() || player.is_animating() {
            return self.paint(focused, true);
        }
        let look = look(player, true, size);
        self.renderer.paint(self.scene.as_ref(), &look)
    }

    pub fn resize(&self, width: u32, height: u32) {
        self.renderer.resize(width, height);
    }

    /// How much is drawn, from 0 for everything, for a device that's too slow for it. See `Renderer::detail`.
    pub fn detail(&mut self, step: usize) {
        self.renderer.detail(step);
    }

    /// What sort of scene it is, which says what can be left out: "" when nothing is solid, "still" while the camera is, or
    /// "moving".
    pub fn scene_kind(&self) -> String {
        if !self.renderer.is_solid() { "" } else if self.renderer.is_settled() { "still" } else { "moving" }.to_string()
    }

    /// Set up drawing again after the browser took the graphics away and gave them back.
    pub fn restore_graphics(&mut self) -> Result<(), JsValue> {
        let step = self.renderer.step();
        self.renderer = Renderer::new(self.canvas.clone())?;
        self.renderer.detail(step);
        self.painted = None;
        Ok(())
    }

    /// `finger` is 0 for the first finger or the mouse, and another number for each more. `phase` is down, move, up, long, or cancel; `x` and `y` go from 0 to 1 across and down the canvas. True when
    /// there's something new to draw.
    pub fn pointer(&mut self, finger: u32, phase: &str, x: f32, y: f32) -> Result<bool, JsValue> {
        let phase = match phase {
            "down" => PointerPhase::Down,
            "move" => PointerPhase::Move,
            "up" => PointerPhase::Up,
            "long" => PointerPhase::Long,
            _ => PointerPhase::Cancel,
        };
        let size = self.size();
        let player = self.player()?;
        let ([left, top], high) = (margin(player, size), player.height());
        let (x, y) = (x * (1.0 + left * 2.0) - left, (y * (1.0 + top * 2.0) - top) * high);
        Ok(player.touch(finger, phase, x, y)?)
    }

    /// True when the game used the key.
    pub fn key(&mut self, key: &str) -> Result<bool, JsValue> {
        Ok(self.player()?.key(key)?)
    }

    pub fn key_up(&mut self, key: &str) -> Result<(), JsValue> {
        self.player()?.key_up(key);
        Ok(())
    }

    pub fn let_go_keys(&mut self) -> Result<(), JsValue> {
        self.player()?.let_go_keys();
        Ok(())
    }

    pub fn let_go(&mut self) -> Result<(), JsValue> {
        self.player()?.let_go();
        Ok(())
    }

    pub fn frame(&mut self, seconds: f32) -> Result<bool, JsValue> {
        let player = self.player()?;
        player.set_clock(now());
        player.set_today(today());
        Ok(player.frame(seconds)?)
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

    /// Nunito has come, so every letter is drawn in it from now on.
    pub fn letters_in_nunito(&mut self) {
        self.renderer.letters_in_nunito();
        self.painted = None;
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
        let player = self.player()?;
        let (margin, high) = (player.margin(), player.height());
        let mut mark = player.mark(&action)?;
        // (A wait or a key has no place)
        if mark.is_null() {
            return Ok(mark.to_string());
        }
        let number = |v: &serde_json::Value| v.as_f64().unwrap_or(0.0) as f32;
        for at in mark["at"].as_array_mut().into_iter().flatten() {
            let (x, y) = seen(margin, high, [number(&at[0]), number(&at[1])]);
            *at = json!([x, y]);
        }
        if mark["box"].is_array() {
            let (x, y) = seen(margin, high, [number(&mark["box"][0]), number(&mark["box"][1])]);
            let wide = 1.0 + margin * 2.0;
            mark["box"] = json!([x, y, number(&mark["box"][2]) / wide, number(&mark["box"][3]) / wide]);
        }
        Ok(mark.to_string())
    }

    pub fn save(&mut self) -> Result<String, JsValue> {
        Ok(self.player()?.save())
    }
}

fn look(player: &Player, shown: bool, size: [f32; 2]) -> Look {
    Look {
        background: player.background(),
        backdrop: player.backdrop(),
        margin: margin(player, size),
        height: player.height(),
        view: if shown { player.view() } else { (0.0, [0.0; 2]) },
        time: player.time(),
    }
}

/// How much shows past the view's sides, and past its top and bottom, as parts of the view. A canvas of another shape, as in
/// full screen, shows more of what's around the game.
fn margin(player: &Player, [across, down]: [f32; 2]) -> [f32; 2] {
    let (least, high) = (player.margin(), player.height());
    // How many times too wide the canvas is
    let over = across * high / down;
    // (A pixel or two of rounding is no other shape)
    if (over - 1.0).abs() < 2.5 / across.min(down) {
        return [least; 2];
    }
    [over, 1.0 / over].map(|times| ((1.0 + least * 2.0) * times.max(1.0) - 1.0) / 2.0)
}

/// Where a place in the view is on the canvas, both in canvas widths, when the backdrop shows past the view's edges.
fn seen(margin: f32, high: f32, [x, y]: [f32; 2]) -> (f32, f32) {
    let wide = 1.0 + margin * 2.0;
    ((x + margin) / wide, (y + margin * high) / wide)
}

/// Seconds since the start of 1970, the same everywhere, so a game can go on from a device in another time zone.
fn now() -> i64 {
    (js_sys::Date::now() / 1000.0) as i64
}

/// The day it is where the player is, counted from the start of 1970, for what's new each day.
fn today() -> i64 {
    let date = js_sys::Date::new_0();
    ((date.get_time() - date.get_timezone_offset() * 60_000.0) / 86_400_000.0).floor() as i64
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
        let tried = Player::new(data, script, level, 1, words).and_then(|mut player| player.art().and_then(|_| player.items(true)).and_then(|_| player.status()));
        if let Err(problem) = tried {
            return if levels > 1 { format!("Level {}: {problem}", level + 1) } else { problem };
        }
    }
    // The first level its level maker makes, one halfway, and one of the hardest
    let Ok(player) = Player::new(data, script, 0, 1, words) else { return String::new() };
    let Some(recipe) = &player.data().recipe else { return String::new() };
    let hardest = u64::from(recipe.hardest.max(1));
    [1, hardest / 2 + 1, hardest].into_iter().find_map(|made| player.made_level(player.levels_by_hand() + made).err()).unwrap_or_default()
}

/// Some of the levels a game's level maker gives, as JSON: `number`, the `plan` it's made from, and the `problem` when it can't be
/// made. One made by hand has no plan. For Fabric Creator Web to show what's coming.
#[wasm_bindgen]
pub fn made_levels(data: &str, script: &str, words: &str, from: u32, count: u32) -> String {
    let Ok(player) = Player::new(data, script, 0, 1, words) else { return "[]".into() };
    let level = |number: u64| match player.level_plan(number) {
        Some(plan) => json!({ "number": number, "plan": plan, "problem": player.made_level(number).err() }),
        None => json!({ "number": number }),
    };
    json!((u64::from(from)..u64::from(from) + u64::from(count)).map(level).collect::<Vec<_>>()).to_string()
}

/// The puzzle makers there are, as JSON, for Fabric Creator Web to list.
#[wasm_bindgen]
pub fn puzzle_makers() -> String {
    json!(kit::MAKERS.map(|(name, about)| json!({ "name": name, "about": about }))).to_string()
}
