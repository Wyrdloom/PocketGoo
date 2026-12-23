use crate::shape::{Kind, Shape, color};
use rhai::{AST, CallFnOptions, Dynamic, Engine, EvalAltResult, FuncArgs, Scope};
use std::{cell::RefCell, rc::Rc};

type Shapes = Rc<RefCell<Vec<Shape>>>;
type Failure = Box<EvalAltResult>;

/// A game's script. It can only draw and change its own state: it has no files, network, or page access, and limits on
/// its steps and memory stop one that never ends.
pub struct Script {
    engine: Engine,
    ast: AST,
    shapes: Shapes,
}

/// The most shapes one drawing may hold.
const MOST_SHAPES: usize = 4000;

fn add(shapes: &Shapes, kind: Kind, plain: bool, place: [f64; 5], fill: &str) -> Result<(), Failure> {
    let color = color(fill).ok_or_else(|| Failure::from(format!("{fill} isn't a color such as #ff8800")))?;
    let mut shapes = shapes.borrow_mut();
    if shapes.len() == MOST_SHAPES {
        return Err(format!("A game can draw {MOST_SHAPES} shapes at most").into());
    }
    let [x, y, w, h, round] = place.map(|v| v as f32);
    shapes.push(Shape { kind, x, y, w, h, round, color, plain });
    Ok(())
}

impl Script {
    pub fn new(source: &str) -> Result<Self, String> {
        let mut engine = Engine::new();
        engine
            .set_max_operations(2_000_000)
            .set_max_call_levels(32)
            .set_max_expr_depths(64, 32)
            .set_max_string_size(10_000)
            .set_max_array_size(10_000)
            .set_max_map_size(10_000);
        engine.disable_symbol("eval");
        engine.on_print(|_| {});
        engine.on_debug(|_, _, _| {});
        let shapes = Shapes::default();
        let out = shapes.clone();
        engine.register_fn("rect", move |x: f64, y: f64, w: f64, h: f64, round: f64, fill: &str| {
            add(&out, Kind::Rect, false, [x, y, w, h, round], fill)
        });
        let out = shapes.clone();
        engine.register_fn("oval", move |x: f64, y: f64, w: f64, h: f64, fill: &str| {
            add(&out, Kind::Oval, false, [x, y, w, h, 0.0], fill)
        });
        let out = shapes.clone();
        engine.register_fn("plain_rect", move |x: f64, y: f64, w: f64, h: f64, fill: &str| {
            add(&out, Kind::Rect, true, [x, y, w, h, 0.0], fill)
        });
        let out = shapes.clone();
        engine.register_fn("plain_oval", move |x: f64, y: f64, w: f64, h: f64, fill: &str| {
            add(&out, Kind::Oval, true, [x, y, w, h, 0.0], fill)
        });
        let ast = engine.compile(source).map_err(|e| e.to_string())?;
        Ok(Self { engine, ast, shapes })
    }

    pub fn has(&self, function: &str) -> bool {
        self.ast.iter_functions().any(|f| f.name == function)
    }

    /// Calls one of the script's functions, whose `this` is the game's state.
    pub fn call(&self, function: &str, state: &mut Dynamic, args: impl FuncArgs) -> Result<Dynamic, String> {
        let options = CallFnOptions::new().eval_ast(false).bind_this_ptr(state);
        self.engine
            .call_fn_with_options(options, &mut Scope::new(), &self.ast, function, args)
            .map_err(|e| e.to_string())
    }

    /// The shapes the script's `draw` makes.
    pub fn draw(&self, state: &mut Dynamic, focus: Dynamic) -> Result<Vec<Shape>, String> {
        self.shapes.borrow_mut().clear();
        drop(self.call("draw", state, (focus,))?);
        Ok(self.shapes.take())
    }

    pub fn parse(&self, json: &str) -> Result<Dynamic, String> {
        self.engine.parse_json(json, true).map(Dynamic::from).map_err(|e| e.to_string())
    }
}
