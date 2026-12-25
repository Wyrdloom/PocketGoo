use crate::{recipe::Recipe, shape::{SIGNS, color}};
use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};
use std::collections::BTreeMap;

fn yes() -> bool {
    true
}
fn one() -> f32 {
    1.0
}

/// The backdrops there are. The renderer paints them, by their places here.
pub const BACKDROPS: [&str; 6] = ["", "meadow", "table", "felt", "glow", "goo"];

/// Everything about a game apart from its script, as saved in game.json and edited in Fabric Creator Web.
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct GameData {
    pub name: String,
    /// A color, or the name of one of `colors`.
    pub background: String,
    /// What's painted behind the game, in the background's color: one of `BACKDROPS`, or nothing for a plain color. It shows a
    /// little way past the view's edges too, unless there are solid things.
    #[serde(default)]
    pub backdrop: String,
    /// What's said when it's solved, for a script that has no words of its own.
    #[serde(default)]
    pub solved: String,
    /// The view is 1 wide and this high.
    #[serde(default = "one")]
    pub height: f32,
    /// False for games that go on by themselves, where taking a step back makes no sense.
    #[serde(default = "yes")]
    pub undo: bool,
    /// The script keeps a challenge a day of its own, which `to_today` opens and `today_over` says is done.
    #[serde(default)]
    pub one_a_day: bool,
    /// The puzzle maker in `kit` that makes each puzzle, if the game uses one.
    #[serde(default)]
    pub maker: String,
    /// Colors by name, for scripts, pieces, and pictures to use.
    #[serde(default)]
    pub colors: BTreeMap<String, String>,
    /// Numbers, text, and switches scripts read with `setting("name")`.
    #[serde(default)]
    pub settings: Map<String, Value>,
    /// Each has a `name`, and whatever the puzzle maker and script want to know. `rows` and `cols` size the grid.
    #[serde(default)]
    pub levels: Vec<Map<String, Value>>,
    /// How levels without end are made, for scripts that ask for them with `make_level(number)`.
    #[serde(default)]
    pub recipe: Option<Recipe>,
    #[serde(default)]
    pub pieces: Vec<Piece>,
    /// Drawings by name, each made of shapes in a box from 0 to 1.
    #[serde(default)]
    pub pictures: BTreeMap<String, Vec<Part>>,
    #[serde(default)]
    pub sounds: BTreeMap<String, Value>,
    /// Lists of words, questions, pictures to solve, and so on, read with `content("name")`.
    #[serde(default)]
    pub content: Map<String, Value>,
}

/// A ready-made piece of a game. The engine draws it and handles its input.
#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "lowercase")]
pub enum Piece {
    /// The board of cells. A game has one at most.
    Grid(GridPiece),
    /// Something to press, telling the script's `on_button(id)`.
    Button(ButtonPiece),
    /// Words, where `{name}` shows that part of the game's state.
    Text(TextPiece),
    /// A picture that's always there.
    Picture(PicturePiece),
}

#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct GridPiece {
    pub x: f32,
    pub y: f32,
    pub w: f32,
    pub h: f32,
    pub rows: usize,
    pub cols: usize,
    /// The color of cells, or none to leave drawing them to the script.
    #[serde(default)]
    pub fill: String,
    /// The color of every other cell, as on a checkers board.
    #[serde(default)]
    pub fill2: String,
    /// The color under see-through cells, or none for the game's background. Only seen with a frame.
    #[serde(default)]
    pub floor: String,
    /// The color of a raised frame around the board, or none.
    #[serde(default)]
    pub frame: String,
    /// The color of the lines between cells.
    #[serde(default)]
    pub line: String,
    /// A thick line after this many rows and columns, or 0 for none.
    #[serde(default)]
    pub thick_rows: usize,
    #[serde(default)]
    pub thick_cols: usize,
    /// How much of a cell, from its middle out, a drag has to touch to be on it, so it can go between corners. All of it when 0.
    #[serde(default)]
    pub near: f32,
    /// For small cells: a press shows where it is (`aimed`), can slide to another cell, and counts on letting go.
    #[serde(default)]
    pub aim: bool,
}

#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct ButtonPiece {
    pub id: String,
    #[serde(default)]
    pub text: String,
    /// One of the game's pictures, or a sign. It goes before the text, or alone in the middle.
    #[serde(default)]
    pub picture: String,
    pub x: f32,
    pub y: f32,
    pub w: f32,
    pub h: f32,
    #[serde(default)]
    pub fill: String,
    #[serde(default)]
    pub color: String,
    /// A key that presses it, named as the browser names keys.
    #[serde(default)]
    pub key: String,
    /// What screen readers call it, when `text` isn't enough.
    #[serde(default)]
    pub label: String,
}

#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct TextPiece {
    pub text: String,
    pub x: f32,
    pub y: f32,
    pub size: f32,
    #[serde(default)]
    pub color: String,
    /// left, center, or right of `x`.
    #[serde(default)]
    pub align: String,
}

#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct PicturePiece {
    pub picture: String,
    pub x: f32,
    pub y: f32,
    pub w: f32,
    pub h: f32,
}

/// One shape of a picture.
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct Part {
    /// rect, oval, triangle, polygon, or one of `SIGNS`.
    pub kind: String,
    #[serde(default)]
    pub x: f32,
    #[serde(default)]
    pub y: f32,
    #[serde(default)]
    pub w: f32,
    #[serde(default)]
    pub h: f32,
    #[serde(default)]
    pub round: f32,
    /// In degrees, clockwise.
    #[serde(default)]
    pub angle: f32,
    /// The width of an outline, or 0 to fill it.
    #[serde(default)]
    pub line: f32,
    /// A color, the name of one, or `tint` for the color the script draws the picture with.
    pub color: String,
    /// Fine detail, drawn without light or shade.
    #[serde(default)]
    pub plain: bool,
    /// A polygon's corners.
    #[serde(default)]
    pub points: Vec<[f32; 2]>,
}

impl GameData {
    /// Reads a game's data, and says what's wrong with it in words its maker can act on.
    pub fn read(json: &str) -> Result<Self, String> {
        let data: Self = serde_json::from_str(json).map_err(|e| format!("The game's data can't be read: {e}"))?;
        if !(0.25..=3.0).contains(&data.height) {
            return Err(String::from("The view's height is from 0.25 to 3"));
        }
        for (name, value) in &data.colors {
            color(value).ok_or_else(|| format!("The color {name} is {value}, which isn't a color such as #ff8800"))?;
        }
        data.color(&data.background, "background")?;
        if !BACKDROPS.contains(&data.backdrop.as_str()) {
            return Err(format!("There's no backdrop named {}. There are: {}", data.backdrop, BACKDROPS[1..].join(", ")));
        }
        for level in &data.levels {
            for side in ["rows", "cols"] {
                if let Some(count) = level.get(side) {
                    if !count.as_u64().is_some_and(|n| (1..=40).contains(&n)) {
                        return Err(format!("A level's {side} go from 1 to 40"));
                    }
                }
            }
        }
        if let Some(recipe) = &data.recipe {
            recipe.check(&data.content)?;
        }
        let mut grids = 0;
        for piece in &data.pieces {
            match piece {
                Piece::Grid(grid) => {
                    grids += 1;
                    if !(1..=40).contains(&grid.rows) || !(1..=40).contains(&grid.cols) {
                        return Err(String::from("A grid has from 1 to 40 rows and columns"));
                    }
                    for name in [&grid.fill, &grid.fill2, &grid.line, &grid.frame, &grid.floor] {
                        data.color(name, "grid")?;
                    }
                }
                Piece::Button(button) => {
                    data.color(&button.fill, "button")?;
                    data.color(&button.color, "button")?;
                    if !SIGNS.contains(&button.picture.as_str()) {
                        data.has_picture(&button.picture)?;
                    }
                }
                Piece::Text(text) => data.color(&text.color, "text").map(drop)?,
                Piece::Picture(picture) => data.has_picture(&picture.picture)?,
            }
        }
        if grids > 1 {
            return Err(String::from("A game has one grid at most"));
        }
        for (name, parts) in &data.pictures {
            for part in parts {
                if !["rect", "oval", "triangle", "polygon"].contains(&part.kind.as_str()) && !SIGNS.contains(&part.kind.as_str()) {
                    return Err(format!("The picture {name} has a shape of kind {}, which there isn't", part.kind));
                }
                if part.color != "tint" {
                    data.color(&part.color, &format!("picture {name}"))?;
                }
            }
        }
        Ok(data)
    }

    fn has_picture(&self, name: &str) -> Result<(), String> {
        if name.is_empty() || self.pictures.contains_key(name) { Ok(()) } else { Err(format!("There is no picture named {name}")) }
    }

    /// A named color or a hex one. An empty name is black.
    fn color(&self, name: &str, what: &str) -> Result<[f32; 4], String> {
        if name.is_empty() {
            return Ok([0.0, 0.0, 0.0, 1.0]);
        }
        color(self.colors.get(name).map_or(name, String::as_str)).ok_or_else(|| format!("The {what} uses {name}, which isn't a color"))
    }

    pub fn grid(&self) -> Option<&GridPiece> {
        self.pieces.iter().find_map(|piece| if let Piece::Grid(grid) = piece { Some(grid) } else { None })
    }
}
