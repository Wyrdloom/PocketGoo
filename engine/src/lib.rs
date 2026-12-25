//! Fabric Engine Web: runs a game made of data (its pieces, colors, pictures, levels, and a script) and says what to draw.
//!
//! Nothing here touches the browser, so all of it is tested with `cargo test`. The site draws [`Item`]s with WebGL2
//! (`webapp/src/renderer.rs`) and passes touch, mouse, and keyboard input in.

pub mod ahead;
pub mod belts;
mod cards;
pub mod crates;
pub mod crowd;
pub mod dark;
pub mod cubes;
pub mod data;
pub mod earth;
pub mod doodle;
mod effects;
pub mod fans;
mod fold;
mod game;
mod goo;
mod guide;
pub mod hexes;
mod input;
pub mod kit;
pub mod land;
pub mod letters;
mod notes;
pub mod physics;
mod random;
pub mod recipe;
pub mod roll;
mod scene;
mod script;
pub mod sea;
pub mod search;
mod sets;
pub mod shade;
mod shape;
pub mod soft;
pub mod squares;
pub mod track;
pub mod tumble;
pub mod vessel;
mod ways;
mod wear;

pub use data::{BACKDROPS, GameData};
pub use earth::Earth;
pub use game::{Player, Status};
pub use notes::{Music, Note};
pub use goo::{Eyes, Face, MARKS, MOODS};
pub use input::{Board, PointerPhase, Spot};
pub use random::Random;
pub use recipe::Recipe;
pub use scene::{Air, Camera, Form, Look, Scene, Solid, UPRIGHT, cross};
pub use wear::WEARS;
pub use sea::{Sea, Tints};
pub use shape::{Align, Item, Kind, Shape, Text, cut_to, outer_sides, triangles};
