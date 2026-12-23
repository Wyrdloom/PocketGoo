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
mod random;
mod scene;
mod script;
mod shape;

pub use data::GameData;
pub use game::{Player, Status};
pub use goo::{Eyes, Face, MOODS};
pub use input::{Board, PointerPhase, Spot};
pub use random::Random;
pub use scene::{Camera, Form, Scene, Solid};
pub use shape::{Align, Item, Kind, Shape, Style, Text, outer_sides, triangles};
