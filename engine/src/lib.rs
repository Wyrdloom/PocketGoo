//! Fabric Engine Web: runs a game made of data (its pieces, colors, pictures, levels, and a script) and says what to draw.
//!
//! Nothing here touches the browser, so all of it is tested with `cargo test`. The site draws [`Item`]s with WebGL2
//! (`webapp/src/renderer.rs`) and passes touch, mouse, and keyboard input in.

mod cards;
pub mod data;
mod effects;
mod game;
mod goo;
mod guide;
mod input;
pub mod kit;
pub mod physics;
mod random;
pub mod recipe;
mod scene;
mod script;
mod shape;
mod wear;

pub use data::{BACKDROPS, GameData};
pub use game::{Player, Status};
pub use goo::{Eyes, Face, MOODS};
pub use input::{Board, PointerPhase, Spot};
pub use random::Random;
pub use recipe::Recipe;
pub use scene::{Air, Camera, Form, Look, Scene, Solid, cross};
pub use wear::WEARS;
pub use shape::{Align, Item, Kind, Shape, Text, outer_sides, triangles};
