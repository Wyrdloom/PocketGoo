use crate::{
    cards,
    Random,
    data::GameData,
    effects::Effects,
    goo::{Eyes, Face, MOODS, Pose},
    kit::boards,
    scene::{Camera, Form, Scene, Solid},
    shape::{Align, Item, Kind, Shape, Text, color, hex, outer_sides, triangles},
};
use rhai::{AST, Array, CallFnOptions, Dynamic, Engine, EvalAltResult, FLOAT, INT, ImmutableString, Map, Scope};
use serde_json::Value;
use std::{
    cell::{Cell, RefCell},
    collections::{BTreeMap, HashSet},
    rc::Rc,
};

type Failure = Box<EvalAltResult>;
pub type Made<T> = Result<T, Failure>;

/// The most things one drawing may hold.
const MOST_ITEMS: usize = 8000;
/// The most solid things one drawing may hold.
const MOST_SOLIDS: usize = 3000;

/// What scripts can read and add to while they run.
#[derive(Default)]
pub struct World {
    pub items: RefCell<Vec<Item>>,
    pub sounds: RefCell<Vec<String>>,
    pub held: RefCell<HashSet<String>>,
    pub drag: RefCell<Dynamic>,
    /// The grid's box, then its rows and columns.
    pub grid: Cell<([f32; 4], usize, usize)>,
    pub random: RefCell<Option<Random>>,
    pub effects: RefCell<Effects>,
    pub solids: RefCell<Vec<Solid>>,
    pub camera: Cell<Option<Camera>>,
    /// How tall the view is.
    pub height: f32,
    /// How far above the board what's drawn next is.
    pub lift: Cell<f32>,
    /// Cards on their way somewhere, drawn over the rest.
    pub flying: RefCell<Vec<(INT, [f32; 4])>>,
    colors: BTreeMap<String, [f32; 4]>,
    pictures: BTreeMap<String, Vec<Drawn>>,
    words: HashSet<String>,
    /// The grid's line color, and after how many rows and columns there's a thick one.
    lines: (String, usize, usize),
}

/// A picture's shape, ready to draw.
struct Drawn {
    shape: Shape,
    /// Taken from the script when it draws the picture.
    tint: bool,
}

/// A game's script. It can only draw and change its own state: it has no files, network, or page access, and limits on
/// its steps and memory stop one that never ends.
pub struct Script {
    engine: Engine,
    ast: AST,
    pub world: Rc<World>,
}

/// Whole numbers and ones with a point are the same to every function here.
fn num(value: &Dynamic) -> Made<f32> {
    if let Ok(v) = value.as_float() {
        return if v.is_finite() { Ok(v as f32) } else { Err("A place or size isn't a number".into()) };
    }
    value.as_int().map(|v| v as f32).map_err(|kind| format!("A number was expected, not {kind}").into())
}

fn nums<const N: usize>(values: [Dynamic; N]) -> Made<[f32; N]> {
    let mut out = [0.0; N];
    for (to, from) in out.iter_mut().zip(&values) {
        *to = num(from)?;
    }
    Ok(out)
}

impl World {
    fn new(data: &GameData, words: &str) -> Self {
        let colors: BTreeMap<_, _> = data.colors.iter().filter_map(|(name, value)| Some((name.clone(), color(value)?))).collect();
        let named = |name: &str| colors.get(name).copied().or_else(|| color(name)).unwrap_or([0.0, 0.0, 0.0, 1.0]);
        let pictures = data
            .pictures
            .iter()
            .map(|(name, parts)| {
                let mut drawn = Vec::new();
                for part in parts {
                    let shape = Shape {
                        kind: match part.kind.as_str() {
                            "oval" => Kind::Oval,
                            "triangle" => Kind::Triangle,
                            _ => Kind::Rect,
                        },
                        x: part.x,
                        y: part.y,
                        w: part.w,
                        h: part.h,
                        round: part.round,
                        angle: part.angle.to_radians(),
                        line: part.line,
                        color: named(&part.color),
                        plain: part.plain,
                        ..Shape::default()
                    };
                    let tint = part.color == "tint";
                    if part.kind == "polygon" {
                        for [a, b, c] in triangles(&part.points) {
                            drawn.push(Drawn { tint, shape: Shape { kind: Kind::Corners, x: a[0], y: a[1], w: b[0], h: b[1], third: c, outer: outer_sides(&part.points, [a, b, c]), plain: true, ..shape } });
                        }
                    } else {
                        drawn.push(Drawn { tint, shape });
                    }
                }
                (name.clone(), drawn)
            })
            .collect();
        let words = words.lines().map(|w| w.trim().to_lowercase()).filter(|w| !w.is_empty()).collect();
        let lines = data.grid().map(|g| (g.line.clone(), g.thick_rows, g.thick_cols)).unwrap_or_default();
        Self { colors, pictures, words, lines, height: data.height, ..Self::default() }
    }

    pub fn color(&self, name: &str) -> Made<[f32; 4]> {
        self.colors.get(name).copied().or_else(|| color(name)).ok_or_else(|| format!("{name} isn't one of the game's colors, or a color such as #ff8800").into())
    }

    pub fn add(&self, mut item: Item) -> Made<()> {
        if let Item::Shape(shape) = &mut item {
            if !shape.plain && !shape.sunk {
                shape.lift = shape.lift.max(self.lift.get());
            }
        }
        let mut items = self.items.borrow_mut();
        if items.len() >= MOST_ITEMS {
            return Err(format!("A game can draw {MOST_ITEMS} things at most").into());
        }
        items.push(item);
        Ok(())
    }

    pub fn shape(&self, kind: Kind, plain: bool, place: [f32; 5], line: f32, fill: &str) -> Made<()> {
        let [x, y, w, h, round] = place;
        self.add(Item::Shape(Shape { kind, x, y, w, h, round, line, plain, color: self.color(fill)?, ..Shape::default() }))
    }

    pub fn text(&self, text: &str, at: [f32; 3], align: Align, limit: [f32; 2], fill: &str) -> Made<()> {
        let [x, y, size] = at;
        let color = self.color(fill)?;
        self.add(Item::Text(Text { text: text.to_string(), x, y, size, align, color, max_w: limit[0], max_h: limit[1] }))
    }

    pub fn picture(&self, name: &str, place: [f32; 4], tint: &str, degrees: f32) -> Made<()> {
        let parts = self.pictures.get(name).ok_or_else(|| Failure::from(format!("There is no picture named {name}")))?;
        let tint = self.color(tint)?;
        let [x, y, w, h] = place;
        let turn = degrees.to_radians();
        let (sin, cos) = turn.sin_cos();
        // A point of the picture's box, turned about its middle.
        let spin = |px: f32, py: f32| {
            let (dx, dy) = ((px - 0.5) * w, (py - 0.5) * h);
            [x + w / 2.0 + dx * cos - dy * sin, y + h / 2.0 + dx * sin + dy * cos]
        };
        for part in parts {
            let mut shape = part.shape;
            if part.tint {
                shape.color = [tint[0], tint[1], tint[2], tint[3]];
            }
            if shape.kind == Kind::Corners {
                [shape.x, shape.y] = spin(part.shape.x, part.shape.y);
                [shape.w, shape.h] = spin(part.shape.w, part.shape.h);
                shape.third = spin(part.shape.third[0], part.shape.third[1]);
            } else {
                let middle = spin(shape.x + shape.w / 2.0, shape.y + shape.h / 2.0);
                shape.w *= w;
                shape.h *= h;
                shape.x = middle[0] - shape.w / 2.0;
                shape.y = middle[1] - shape.h / 2.0;
                shape.round *= w.min(h);
                shape.line *= w.min(h);
                shape.angle += turn;
            }
            self.add(Item::Shape(shape))?;
        }
        Ok(())
    }

    /// The grid piece's lines, thin ones first.
    pub fn grid_lines(&self) -> Made<()> {
        let ([x, y, w, h], rows, cols) = self.grid.get();
        let (cw, ch) = (w / cols.max(1) as f32, h / rows.max(1) as f32);
        let (color, thick_rows, thick_cols) = &self.lines;
        if color.is_empty() {
            return Ok(());
        }
        for thick in [false, true] {
            let wide = if thick { 0.009 } else { 0.003 };
            for row in 0..=rows {
                if (row == 0 || row == rows || (*thick_rows > 0 && row % thick_rows == 0)) == thick {
                    self.shape(Kind::Rect, true, [x - wide / 2.0, y + row as f32 * ch - wide / 2.0, w + wide, wide, 0.0], 0.0, color)?;
                }
            }
            for col in 0..=cols {
                if (col == 0 || col == cols || (*thick_cols > 0 && col % thick_cols == 0)) == thick {
                    self.shape(Kind::Rect, true, [x + col as f32 * cw - wide / 2.0, y - wide / 2.0, wide, h + wide, 0.0], 0.0, color)?;
                }
            }
        }
        Ok(())
    }

    /// The game's own colors that aren't near white, black, or gray, for a win.
    pub fn bright(&self) -> Vec<[f32; 4]> {
        let strong = |c: &[f32; 4]| c[0].max(c[1]).max(c[2]) - c[0].min(c[1]).min(c[2]) > 0.35 && c[3] > 0.9;
        self.colors.values().copied().filter(strong).collect()
    }

    fn solid(&self, form: Form, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let size = one("size", 1.0)?;
        let mut solids = self.solids.borrow_mut();
        if solids.len() >= MOST_SOLIDS {
            return Err(format!("A game can draw {MOST_SOLIDS} solid things at most").into());
        }
        solids.push(Solid {
            form,
            at: [one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?],
            size: [one("w", size)?, one("h", size)?, one("d", one("w", size)?)?].map(|v| v.max(0.0)),
            round: one("round", 0.0)?.max(0.0),
            top: one("top", 1.0)?.clamp(0.0, 4.0),
            turn: one("turn", 0.0)?.to_radians(),
            tilt: one("tilt", 0.0)?.to_radians(),
            roll: one("roll", 0.0)?.to_radians(),
            color: self.color(&map.get("color").map_or_else(|| "#cccccc".to_string(), Dynamic::to_string))?,
            lean: [0.0; 2],
            face: None,
        });
        Ok(())
    }

    /// How a goo is now, from its map: its name, mood, and where it looks. `at` is where it stands and `size` how big it is.
    fn pose(&self, map: &Map, at: [f32; 3], size: f32) -> Made<Pose> {
        let mut effects = self.effects.borrow_mut();
        let said = map.get("mood").map_or_else(String::new, Dynamic::to_string);
        let mood = if !said.is_empty() { said.as_str() } else if effects.won { "joy" } else { "happy" };
        if !MOODS.contains(&mood) {
            return Err(format!("There is no mood named {mood}. The moods are {}", MOODS.join(", ")).into());
        }
        let mut face = Face::of(mood);
        if let Some(face) = &mut face
            && face.eyes == Eyes::Round
        {
            match map.get("eyes").map_or_else(String::new, Dynamic::to_string).as_str() {
                "" | "round" => {}
                "one" => face.eyes = Eyes::One,
                "slits" => face.eyes = Eyes::Slits,
                other => return Err(format!("There are no eyes named {other}. They can be round, one, or slits").into()),
            }
        }
        let look = match (map.get("look_x"), map.get("look_y")) {
            (None, None) => None,
            (x, y) => Some([x.map_or(Ok(0.0), num)?, y.map_or(Ok(0.0), num)?].map(|v| v.clamp(-1.0, 1.0))),
        };
        let size = size.max(0.0001);
        let loose = map.get("loose").map_or(Ok(1.0), num)?.clamp(0.0, 2.0);
        Ok(match map.get("name") {
            Some(name) => {
                let pose = effects.goo(&name.to_string(), at, size, face, look);
                Pose { stretch: (pose.stretch * loose).clamp(-0.6, 0.8), lean: pose.lean.map(|v| v * loose), ..pose }
            }
            None => Pose { stretch: 0.0, lean: [0.0; 2], face: face.map(|f| Face { look: look.unwrap_or_default(), ..f }) },
        })
    }

    /// A flat goo in a box, as a picture is.
    fn goo(&self, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let size = one("size", 0.1)?;
        let (x, y, w, h) = (one("x", 0.0)?, one("y", 0.0)?, one("w", size)?, one("h", size)?);
        let turn = one("turn", 0.0)?.to_radians();
        let pose = self.pose(map, [x + w / 2.0, -(y + h), 0.0], h)?;
        // It gives way sideways as much as it stretches, and its foot stays where it is.
        let (wide, tall) = (w * (1.0 - pose.stretch * 0.7), h * (1.0 + pose.stretch));
        let color = self.color(&map.get("color").map_or_else(|| "#e2574c".to_string(), Dynamic::to_string))?;
        // (Turned, a stretched goo keeps its middle instead, as it has no foot to stand on)
        let top = if turn == 0.0 { y + h - tall } else { y + (h - tall) / 2.0 };
        let body = Shape { kind: Kind::Goo, x: x + (w - wide) / 2.0, y: top, w: wide, h: tall, angle: turn, round: pose.lean[0], third: [one("foot", 1.0)?.clamp(0.0, 1.0), seed(map)], color, ..Shape::default() };
        self.add(Item::Shape(body))?;
        if let Some(face) = pose.face {
            // A smaller face goes at the top, and leaves the belly for a number or a mark.
            let part = one("face", 1.0)?.clamp(0.3, 1.0);
            let (w, h) = (body.w * part, body.h * part);
            let up = if part < 1.0 { body.h * 0.48 - h / 2.0 } else { 0.0 };
            let (x, y) = (body.x + body.w / 2.0 + turn.sin() * up, body.y + body.h / 2.0 - turn.cos() * up);
            self.add(Item::Face(Shape { x: x - w / 2.0, y: y - h / 2.0, w, h, round: body.round / part, ..body }, face))?;
        }
        Ok(())
    }

    /// A solid goo, whose `y` is where its foot is.
    fn solid_goo(&self, map: &Map) -> Made<()> {
        let one = |name: &str, or: f32| map.get(name).map_or(Ok(or), num);
        let size = one("size", 1.0)?;
        let (x, y, z, w, h) = (one("x", 0.0)?, one("y", 0.0)?, one("z", 0.0)?, one("w", size)?, one("h", size)?);
        let turn = one("turn", 0.0)?;
        let pose = self.pose(map, [x, y, z], h)?;
        let (wide, tall) = (w * (1.0 - pose.stretch * 0.5), h * (1.0 + pose.stretch));
        // (It leans the way the scene goes, however it's turned)
        let (sin, cos) = turn.to_radians().sin_cos();
        let lean = [pose.lean[0] * cos - pose.lean[1] * sin, pose.lean[0] * sin + pose.lean[1] * cos];
        let mut map = map.clone();
        for (name, value) in [("w", wide), ("d", wide), ("h", tall), ("y", y + tall / 2.0)] {
            map.insert(name.into(), Dynamic::from_float(value.into()));
        }
        self.solid(Form::Goo, &map)?;
        if let Some(solid) = self.solids.borrow_mut().last_mut() {
            (solid.lean, solid.face, solid.top) = (lean, pose.face, seed(&map));
        }
        Ok(())
    }

    fn seen_by(&self) -> Made<Camera> {
        self.camera.get().ok_or_else(|| "Set the camera first".into())
    }

    /// The solid things drawn, if there are any.
    pub fn scene(&self) -> Option<Scene> {
        let solids = self.solids.take();
        self.camera.get().filter(|_| !solids.is_empty()).map(|camera| Scene { camera, solids })
    }

    fn cell(&self, row: f32, col: f32) -> [f32; 4] {
        let ([x, y, w, h], rows, cols) = self.grid.get();
        let (cw, ch) = (w / cols.max(1) as f32, h / rows.max(1) as f32);
        [x + col * cw, y + row * ch, cw, ch]
    }
}

/// What makes one goo's edges a little unlike another's.
fn seed(map: &Map) -> f32 {
    map.get("name").map_or(0, |name| name.to_string().bytes().fold(0u32, |sum, b| (sum * 31 + u32::from(b)) % 97)) as f32
}

pub fn place_map(place: [f32; 4]) -> Map {
    ["x", "y", "w", "h"].into_iter().zip(place).map(|(name, v)| (name.into(), Dynamic::from_float(FLOAT::from(v)))).collect()
}

/// JSON as a script's value.
pub fn from_json(value: &Value) -> Dynamic {
    match value {
        Value::Null => Dynamic::UNIT,
        Value::Bool(v) => (*v).into(),
        Value::Number(v) => v.as_i64().map_or_else(|| Dynamic::from_float(v.as_f64().unwrap_or(0.0)), Dynamic::from_int),
        Value::String(v) => v.clone().into(),
        Value::Array(v) => v.iter().map(from_json).collect::<Array>().into(),
        Value::Object(v) => v.iter().map(|(k, v)| (k.as_str().into(), from_json(v))).collect::<Map>().into(),
    }
}

/// A script's value as JSON. Things JSON has no way to say, such as functions, are left as null.
pub fn to_json(value: &Dynamic) -> Value {
    if let Ok(v) = value.as_bool() {
        v.into()
    } else if let Ok(v) = value.as_int() {
        v.into()
    } else if let Ok(v) = value.as_float() {
        serde_json::Number::from_f64(v).map_or(Value::Null, Value::Number)
    } else if let Ok(v) = value.as_char() {
        v.to_string().into()
    } else if let Some(v) = value.read_lock::<ImmutableString>() {
        v.as_str().into()
    } else if let Some(v) = value.read_lock::<Array>() {
        v.iter().map(to_json).collect()
    } else if let Some(v) = value.read_lock::<Map>() {
        Value::Object(v.iter().map(|(k, v)| (k.to_string(), to_json(v))).collect())
    } else {
        Value::Null
    }
}

impl Script {
    /// `level` is what `level()` gives scripts, and `words` has a word on each line for `is_word`.
    pub fn new(source: &str, data: &GameData, level: &Value, words: &str) -> Result<Self, String> {
        let mut engine = Engine::new();
        engine
            .set_max_operations(5_000_000)
            .set_max_call_levels(48)
            .set_max_expr_depths(64, 64)
            .set_max_string_size(20_000)
            .set_max_array_size(20_000)
            .set_max_map_size(10_000);
        engine.disable_symbol("eval");
        engine.on_print(|_| {});
        engine.on_debug(|_, _, _| {});
        let world = Rc::new(World::new(data, words));
        Self::drawing(&mut engine, &world);
        Self::helpers(&mut engine, &world);
        Self::effects(&mut engine, &world);
        Self::solids(&mut engine, &world);
        let level = from_json(level);
        engine.register_fn("level", move || level.clone());
        let settings = from_json(&Value::Object(data.settings.clone())).cast::<Map>();
        engine.register_fn("setting", move |name: &str| {
            settings.get(name).cloned().ok_or_else(|| Failure::from(format!("There is no setting named {name}")))
        });
        let content = from_json(&Value::Object(data.content.clone())).cast::<Map>();
        engine.register_fn("content", move |name: &str| {
            content.get(name).cloned().ok_or_else(|| Failure::from(format!("There is no content named {name}")))
        });
        let ast = engine.compile(source).map_err(|e| format!("The script has a mistake: {e}"))?;
        Ok(Self { engine, ast, world })
    }

    fn drawing(engine: &mut Engine, world: &Rc<World>) {
        type D = Dynamic;
        for (name, kind, plain) in
            [("rect", Kind::Rect, false), ("plain_rect", Kind::Rect, true)]
        {
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, w: D, h: D, round: D, fill: &str| w1.shape(kind, plain, nums([x, y, w, h, round])?, 0.0, fill));
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, w: D, h: D, fill: &str| w1.shape(kind, plain, nums([x, y, w, h, D::from_int(0)])?, 0.0, fill));
        }
        for (name, kind, plain) in [
            ("oval", Kind::Oval, false),
            ("plain_oval", Kind::Oval, true),
            ("triangle", Kind::Triangle, false),
            ("plain_triangle", Kind::Triangle, true),
        ] {
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, w: D, h: D, fill: &str| w1.shape(kind, plain, nums([x, y, w, h, D::from_int(0)])?, 0.0, fill));
        }
        let w1 = world.clone();
        engine.register_fn("frame", move |x: D, y: D, w: D, h: D, round: D, line: D, fill: &str| w1.shape(Kind::Rect, true, nums([x, y, w, h, round])?, num(&line)?, fill));
        let w1 = world.clone();
        engine.register_fn("ring", move |x: D, y: D, w: D, h: D, line: D, fill: &str| w1.shape(Kind::Oval, true, nums([x, y, w, h, D::from_int(0)])?, num(&line)?, fill));
        let w1 = world.clone();
        engine.register_fn("line", move |x1: D, y1: D, x2: D, y2: D, wide: D, fill: &str| {
            let [x1, y1, x2, y2, wide] = nums([x1, y1, x2, y2, wide])?;
            let (dx, dy) = (x2 - x1, y2 - y1);
            let w = dx.hypot(dy) + wide;
            let color = w1.color(fill)?;
            w1.add(Item::Shape(Shape {
                x: f32::midpoint(x1, x2) - w / 2.0,
                y: f32::midpoint(y1, y2) - wide / 2.0,
                w,
                h: wide,
                round: wide / 2.0,
                angle: dy.atan2(dx),
                color,
                plain: true,
                ..Shape::default()
            }))
        });
        for (name, align) in [("text", Align::Center), ("text_left", Align::Left), ("text_right", Align::Right)] {
            let w1 = world.clone();
            engine.register_fn(name, move |text: D, x: D, y: D, size: D, fill: &str| w1.text(&text.to_string(), nums([x, y, size])?, align, [0.0; 2], fill));
        }
        let w1 = world.clone();
        engine.register_fn("text_box", move |text: D, x: D, y: D, w: D, h: D, size: D, fill: &str| {
            let [x, y, w, h, size] = nums([x, y, w, h, size])?;
            w1.text(&text.to_string(), [x + w / 2.0, y + h / 2.0, size], Align::Center, [w, h], fill)
        });
        let w1 = world.clone();
        engine.register_fn("picture", move |name: &str, x: D, y: D, w: D, h: D| w1.picture(name, nums([x, y, w, h])?, "#000000", 0.0));
        let w1 = world.clone();
        engine.register_fn("picture", move |name: &str, x: D, y: D, w: D, h: D, tint: &str| w1.picture(name, nums([x, y, w, h])?, tint, 0.0));
        let w1 = world.clone();
        engine.register_fn("picture", move |name: &str, x: D, y: D, w: D, h: D, tint: &str, angle: D| w1.picture(name, nums([x, y, w, h])?, tint, num(&angle)?));
        let w1 = world.clone();
        engine.register_fn("goo", move |map: Map| w1.goo(&map));
        let w1 = world.clone();
        engine.register_fn("playing_card", move |card: INT, x: D, y: D, w: D, h: D| cards::face(&w1, card, nums([x, y, w, h])?));
        let w1 = world.clone();
        engine.register_fn("card_back", move |x: D, y: D, w: D, h: D| cards::back(&w1, nums([x, y, w, h])?));
        let w1 = world.clone();
        engine.register_fn("move_card", move |card: INT, x: D, y: D, w: D, h: D| {
            let [x, y, w, h] = nums([x, y, w, h])?;
            cards::go(&w1, card, [x, y, w, h], [x, y])
        });
        let w1 = world.clone();
        engine.register_fn("move_card", move |card: INT, x: D, y: D, w: D, h: D, from_x: D, from_y: D| cards::go(&w1, card, nums([x, y, w, h])?, nums([from_x, from_y])?));
        let w1 = world.clone();
        engine.register_fn("hold_card", move |card: INT, x: D, y: D, w: D, h: D| cards::hold(&w1, card, nums([x, y, w, h])?));
        for (name, kind) in [("dent", Kind::Rect), ("dent_oval", Kind::Oval)] {
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, w: D, h: D, round: D, fill: &str| {
                let [x, y, w, h, round] = nums([x, y, w, h, round])?;
                w1.add(Item::Shape(Shape { kind, x, y, w, h, round, sunk: true, color: w1.color(fill)?, ..Shape::default() }))
            });
        }
        engine.register_fn("card_name", cards::name);
        let w1 = world.clone();
        engine.register_fn("mix", move |a: &str, b: &str, part: D| {
            let (a, b, t) = (w1.color(a)?, w1.color(b)?, num(&part)?.clamp(0.0, 1.0));
            Made::Ok(hex(std::array::from_fn(|i| a[i] + (b[i] - a[i]) * t)))
        });
        let w1 = world.clone();
        engine.register_fn("fade", move |name: &str, part: D| {
            let [r, g, b, a] = w1.color(name)?;
            Made::Ok(hex([r, g, b, a * num(&part)?]))
        });
    }

    fn effects(engine: &mut Engine, world: &Rc<World>) {
        type D = Dynamic;
        let w1 = world.clone();
        engine.register_fn("glide", move |key: D, to: D| Made::Ok(FLOAT::from(w1.effects.borrow_mut().glide(&key.to_string(), num(&to)?))));
        let w1 = world.clone();
        engine.register_fn("glide_from", move |key: D, at: D| Made::Ok(FLOAT::from(w1.effects.borrow_mut().place(&key.to_string(), num(&at)?))));
        let w1 = world.clone();
        engine.register_fn("changed", move |key: D, value: D| FLOAT::from(w1.effects.borrow_mut().changed(&key.to_string(), value.to_string())));
        let w1 = world.clone();
        engine.register_fn("grow", move |key: D| FLOAT::from(w1.effects.borrow_mut().grow(&key.to_string())));
        let w1 = world.clone();
        engine.register_fn("burst", move |x: D, y: D, fill: &str, count: INT| {
            let ([x, y], color) = (nums([x, y])?, w1.color(fill)?);
            w1.effects.borrow_mut().burst(x, y, color, count.clamp(0, 60) as usize);
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("rise", move |text: D, x: D, y: D, size: D, fill: &str| {
            let ([x, y, size], color) = (nums([x, y, size])?, w1.color(fill)?);
            w1.effects.borrow_mut().rise(Text { text: text.to_string(), x, y, size, align: Align::Center, color, max_w: 0.0, max_h: 0.0 });
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("shake", move |much: D| {
            w1.effects.borrow_mut().shake(num(&much)?);
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("lift", move |far: D| {
            w1.lift.set(num(&far)?.clamp(0.0, 0.1));
            Made::Ok(())
        });
        let w1 = world.clone();
        engine.register_fn("glow", move |x: D, y: D, w: D, h: D, soft: D, fill: &str| {
            let [x, y, w, h, soft] = nums([x, y, w, h, soft])?;
            w1.add(Item::Shape(Shape { x, y, w, h, round: w.min(h) / 2.0, soft: soft.clamp(0.0, 0.3), plain: true, color: w1.color(fill)?, ..Shape::default() }))
        });
    }

    fn solids(engine: &mut Engine, world: &Rc<World>) {
        type D = Dynamic;
        for (name, form) in [("block", Form::Block), ("ball", Form::Ball), ("can", Form::Can)] {
            let w1 = world.clone();
            // (Long names, since games have functions named block and ball)
            engine.register_fn(format!("solid_{name}"), move |map: Map| w1.solid(form, &map));
        }
        let w1 = world.clone();
        engine.register_fn("solid_goo", move |map: Map| w1.solid_goo(&map));
        for (name, flat) in [("camera", false), ("camera_flat", true)] {
            let w1 = world.clone();
            engine.register_fn(name, move |x: D, y: D, z: D, to_x: D, to_y: D, to_z: D, much: D| {
                let [x, y, z, a, b, c, much] = nums([x, y, z, to_x, to_y, to_z, much])?;
                if much <= 0.0 || (x, y, z) == (a, b, c) || (!flat && much > 150.0) {
                    return Err(Failure::from("The camera needs a place, another to look at, and how much it sees"));
                }
                let (angle, wide) = if flat { (0.0, much) } else { (much, 0.0) };
                w1.camera.set(Some(Camera { from: [x, y, z], to: [a, b, c], angle, wide }));
                Ok(())
            });
        }
        let w1 = world.clone();
        engine.register_fn("on_screen", move |x: D, y: D, z: D| {
            let Some([x, y, far]) = w1.seen_by()?.place(nums([x, y, z])?, w1.height) else { return Made::Ok(D::UNIT) };
            Ok([("x", x), ("y", y), ("far", far)].into_iter().map(|(name, v)| (name.into(), D::from_float(v.into()))).collect::<Map>().into())
        });
        let w1 = world.clone();
        engine.register_fn("on_ground", move |x: D, y: D, level: D| {
            let [x, y, level] = nums([x, y, level])?;
            let Some([x, _, z]) = w1.seen_by()?.ground(x, y, w1.height, level) else { return Made::Ok(D::UNIT) };
            Ok([("x", x), ("z", z)].into_iter().map(|(name, v)| (name.into(), D::from_float(v.into()))).collect::<Map>().into())
        });
    }

    fn helpers(engine: &mut Engine, world: &Rc<World>) {
        type D = Dynamic;
        let w1 = world.clone();
        engine.register_fn("sound", move |name: &str| {
            let mut sounds = w1.sounds.borrow_mut();
            if sounds.len() < 8 {
                sounds.push(name.to_string());
            }
        });
        let w1 = world.clone();
        engine.register_fn("held", move |key: &str| w1.held.borrow().contains(key));
        let w1 = world.clone();
        engine.register_fn("drag", move || w1.drag.borrow().clone());
        let w1 = world.clone();
        engine.register_fn("cell", move |row: D, col: D| Made::Ok(place_map(w1.cell(num(&row)?, num(&col)?))));
        let w1 = world.clone();
        engine.register_fn("random", move |below: INT| {
            if below < 1 {
                return Err(Failure::from("random needs a number above 0"));
            }
            Ok(w1.random.borrow_mut().as_mut().map_or(0, |r| r.below(below as usize) as INT))
        });
        let w1 = world.clone();
        engine.register_fn("random", move || w1.random.borrow_mut().as_mut().map_or(0.0, Random::part));
        let w1 = world.clone();
        engine.register_fn("shuffled", move |mut items: Array| {
            if let Some(random) = w1.random.borrow_mut().as_mut() {
                random.shuffle(&mut items);
            }
            items
        });
        let w1 = world.clone();
        engine.register_fn("deck", move || {
            let mut cards: Array = (0..52).map(D::from_int).collect();
            if let Some(random) = w1.random.borrow_mut().as_mut() {
                random.shuffle(&mut cards);
            }
            cards
        });
        let w1 = world.clone();
        engine.register_fn("is_word", move |word: &str| w1.words.contains(&word.to_lowercase()));
        engine.register_fn("table", |rows: INT, cols: INT, value: D| {
            if !(0..=100).contains(&rows) || !(0..=100).contains(&cols) {
                return Err(Failure::from("A table has 100 rows and columns at most"));
            }
            Ok((0..rows).map(|_| D::from(vec![value.clone(); cols as usize])).collect::<Array>())
        });
        let w1 = world.clone();
        engine.register_fn("grid_lines", move || w1.grid_lines());
        engine.register_fn("distance", |x1: D, y1: D, x2: D, y2: D| {
            let [x1, y1, x2, y2] = nums([x1, y1, x2, y2])?;
            Made::Ok(FLOAT::from((x2 - x1).hypot(y2 - y1)))
        });
        // Whether two boxes touch. Each is anything with x, y, w, and h.
        engine.register_fn("overlap", |a: Map, b: Map| {
            let side = |m: &Map, name: &str| m.get(name).map_or_else(|| Err(Failure::from(format!("A box needs {name}"))), num);
            let (ax, ay, aw, ah) = (side(&a, "x")?, side(&a, "y")?, side(&a, "w")?, side(&a, "h")?);
            let (bx, by, bw, bh) = (side(&b, "x")?, side(&b, "y")?, side(&b, "w")?, side(&b, "h")?);
            Made::Ok(ax < bx + bw && bx < ax + aw && ay < by + bh && by < ay + ah)
        });
        engine.register_fn("limit", |v: D, low: D, high: D| -> Made<D> {
            if let (Ok(v), Ok(low), Ok(high)) = (v.as_int(), low.as_int(), high.as_int()) {
                return Ok(v.max(low).min(high).into());
            }
            let float = |v: &D| v.as_float().or_else(|_| v.as_int().map(|v| v as FLOAT)).map_err(|k| Failure::from(format!("A number was expected, not {k}")));
            Ok(float(&v)?.max(float(&low)?).min(float(&high)?).into())
        });
        // Rules for board games, and a computer player that looks ahead.
        engine.register_fn("moves", |rules: &str, board: Array, player: INT| {
            Made::Ok(boards::moves(rules, &boards::read(&board)?, player as i8)?.iter().map(boards::Move::to_map).collect::<Array>())
        });
        engine.register_fn("play_move", |rules: &str, board: Array, step: Map, player: INT| {
            let mut board = boards::read(&board)?;
            boards::play(rules, &mut board, &boards::Move::read(&step)?, player as i8)?;
            Made::Ok(boards::write(&board))
        });
        let w1 = world.clone();
        engine.register_fn("best_move", move |rules: &str, board: Array, player: INT, ahead: INT| {
            let mut random = w1.random.borrow_mut();
            let random = random.get_or_insert_with(|| Random::new(1));
            let best = boards::best(rules, &boards::read(&board)?, player as i8, ahead.clamp(1, 8) as u32, random)?;
            Made::Ok(best.map_or(D::UNIT, |step| step.to_map()))
        });
        engine.register_fn("winning_line", |board: Array, count: INT| {
            let line = boards::winning_line(&boards::read(&board)?, count.clamp(2, 10) as usize);
            Made::Ok(line.map_or_else(Array::new, |cells| cells.into_iter().map(|(r, c)| boards::at_map(r, c)).collect()))
        });
    }

    pub fn has(&self, function: &str) -> bool {
        self.ast.iter_functions().any(|f| f.name == function)
    }

    /// Calls one of the script's functions, whose `this` is the game's state.
    pub fn call(&self, function: &str, state: &mut Dynamic, args: Vec<Dynamic>) -> Result<Dynamic, String> {
        let options = CallFnOptions::new().eval_ast(false).bind_this_ptr(state);
        self.engine
            .call_fn_with_options(options, &mut Scope::new(), &self.ast, function, args)
            .map_err(|e| format!("The script stopped in {function}: {e}"))
    }
}
