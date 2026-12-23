//! Fabric Engine Web: runs a game made of data (its pieces, colors, and a script) and says what to draw.
//!
//! Nothing here touches the browser, so all of it is tested with `cargo test`. The site draws [`Shape`]s with WebGL2
//! (`webapp/src/renderer.rs`) and passes touch, mouse, and keyboard input in.

mod game;
mod grid;
pub mod kit;
mod random;
mod script;
mod shape;

pub use game::{GameData, Player};
pub use grid::PointerPhase;
pub use random::Random;
pub use shape::{Kind, Shape, Style};
