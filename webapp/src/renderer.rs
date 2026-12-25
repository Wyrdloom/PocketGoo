use crate::{
    letters::{LINE, Letters},
    shaders::{FRAGMENT, VERTEX},
    solids::{SHELLS, Solids, noise},
};
use fabric_engine_web::{Align, Earth, Item, Kind, Scene, Shape, Text};
use std::{cell::RefCell, collections::HashMap, ops::Deref};
use wasm_bindgen::{JsCast, JsValue};
use web_sys::{OffscreenCanvas, WebGl2RenderingContext as Gl, WebGlBuffer, WebGlContextAttributes, WebGlFramebuffer, WebGlProgram, WebGlTexture, WebGlUniformLocation, WebGlVertexArrayObject};

/// Numbers sent for each shape or letter: its box, its color, how it's drawn, and more on that.
const EACH: usize = 16;
const LETTER: f32 = 4.0;
/// The paper, felt, or sky behind everything.
const BACKDROP: f32 = 5.0;
/// A goo's face, with its eyes' kind added.
const FACE: f32 = 8.0;
/// Ground made of small squares.
const EARTH: f32 = 55.0;

/// How many pixels across the game's own painting is.
const ART: i32 = 1024;

/// How the whole view is drawn.
pub struct Look {
    pub background: [f32; 4],
    /// Which of the engine's `BACKDROPS`, and how much of it shows past the view's sides, and past its top and bottom, as parts of the view.
    pub backdrop: usize,
    pub margin: [f32; 2],
    /// The view's, which is 1 wide.
    pub height: f32,
    /// How far in the board is, and how far to move the whole view.
    pub view: (f32, [f32; 2]),
    /// How long wind, water, and light have moved for, in seconds.
    pub time: f32,
}

/// A program that remembers where its numbers go, since asking WebGL by name every frame is slow.
pub struct Program {
    made: WebGlProgram,
    places: RefCell<HashMap<String, Option<WebGlUniformLocation>>>,
}

impl Program {
    pub fn at(&self, gl: &Gl, name: &str) -> Option<WebGlUniformLocation> {
        if let Some(place) = self.places.borrow().get(name) {
            return place.clone();
        }
        let place = gl.get_uniform_location(&self.made, name);
        self.places.borrow_mut().insert(name.into(), place.clone());
        place
    }
}

impl Deref for Program {
    type Target = WebGlProgram;
    fn deref(&self) -> &WebGlProgram {
        &self.made
    }
}

pub fn program(gl: &Gl, vertex: &str, fragment: &str) -> Result<Program, JsValue> {
    let program = gl.create_program().ok_or("WebGL2 has no program to give")?;
    for (kind, source) in [(Gl::VERTEX_SHADER, vertex), (Gl::FRAGMENT_SHADER, fragment)] {
        let shader = gl.create_shader(kind).ok_or("WebGL2 has no shader to give")?;
        gl.shader_source(&shader, source);
        gl.compile_shader(&shader);
        if !gl.get_shader_parameter(&shader, Gl::COMPILE_STATUS).is_truthy() {
            return Err(gl.get_shader_info_log(&shader).unwrap_or_default().into());
        }
        gl.attach_shader(&program, &shader);
    }
    gl.link_program(&program);
    if !gl.get_program_parameter(&program, Gl::LINK_STATUS).is_truthy() {
        return Err(gl.get_program_info_log(&program).unwrap_or_default().into());
    }
    Ok(Program { made: program, places: RefCell::default() })
}

/// Draws a game on a canvas with WebGL2: everything flat in one draw call, over any solid things.
pub struct Renderer {
    canvas: OffscreenCanvas,
    gl: Gl,
    program: Program,
    layout: WebGlVertexArrayObject,
    buffer: WebGlBuffer,
    letters: Letters,
    noise: WebGlTexture,
    data: Vec<f32>,
    solids: Option<Solids>,
    /// How many layers grass has, kept here since the graphics can be set up again.
    shells: u32,
    keep_for: Option<f32>,
    step: usize,
    /// The game's own painting, and what it's painted through.
    art: Option<(WebGlTexture, WebGlFramebuffer)>,
    /// The ground in this drawing, and the squares its texture has now.
    earth: Option<Box<Earth>>,
    ground: Option<WebGlTexture>,
    laid: Vec<i8>,
}

impl Renderer {
    pub fn new(canvas: OffscreenCanvas) -> Result<Self, JsValue> {
        let options = WebGlContextAttributes::new();
        // (Every shape smooths its own edges, which costs a phone far less)
        options.set_antialias(false);
        options.set_depth(false);
        options.set_alpha(false);
        let gl: Gl = canvas
            .get_context_with_context_options("webgl2", &options)?
            .ok_or("This browser can't draw games: it has no WebGL2")?
            .dyn_into()?;
        let program = program(&gl, VERTEX, &FRAGMENT.concat())?;
        let layout = gl.create_vertex_array().ok_or("WebGL2 has no vertex array to give")?;
        let buffer = gl.create_buffer().ok_or("WebGL2 has no buffer to give")?;
        gl.bind_vertex_array(Some(&layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&buffer));
        for part in 0..4 {
            gl.enable_vertex_attrib_array(part);
            gl.vertex_attrib_divisor(part, 1);
        }
        point_at(&gl, 0);
        gl.enable(Gl::BLEND);
        gl.blend_func(Gl::ONE, Gl::ONE_MINUS_SRC_ALPHA);
        let letters = Letters::new(&gl)?;
        let noise = noise(&gl)?;
        Ok(Self { canvas, gl, program, layout, buffer, letters, noise, data: Vec::new(), solids: None, shells: SHELLS, keep_for: None, step: 0, art: None, earth: None, ground: None, laid: Vec::new() })
    }

    /// How many pixels the canvas has.
    pub fn resize(&self, width: u32, height: u32) {
        if self.canvas.width() != width || self.canvas.height() != height {
            self.canvas.set_width(width);
            self.canvas.set_height(height);
        }
    }

    /// How much is drawn on a slow device, from 0 for everything. First what doesn't move is drawn 10 times a second, then
    /// only once, all in full detail. Only after that do grass and leaves get thinner, and at last flat.
    pub fn detail(&mut self, step: usize) {
        const STEPS: [(Option<f32>, u32); 6] = [(None, SHELLS), (Some(0.1), SHELLS), (Some(f32::INFINITY), SHELLS), (Some(f32::INFINITY), 9), (Some(f32::INFINITY), 5), (Some(f32::INFINITY), 0)];
        self.step = step.min(STEPS.len() - 1);
        (self.keep_for, self.shells) = STEPS[self.step];
    }

    pub fn step(&self) -> usize {
        self.step
    }

    /// The game has solid things, and the camera on them isn't moving.
    pub fn is_settled(&self) -> bool {
        self.solids.as_ref().is_some_and(|solids| solids.settled > 10)
    }

    pub fn is_solid(&self) -> bool {
        self.solids.is_some()
    }

    pub fn letters_in_nunito(&mut self) {
        self.letters.in_nunito();
    }

    fn shape(&mut self, s: &Shape) {
        self.data.extend([s.x, s.y, s.w, s.h]);
        self.data.extend(s.color);
        let round = if matches!(s.kind, Kind::Corners | Kind::Tube) { f32::from(s.outer) } else { s.round };
        let kind = s.kind as u32 as f32 + if s.kind == Kind::Sign { f32::from(s.outer) } else { 0.0 };
        if s.kind == Kind::Goo {
            self.data.extend([s.round, Kind::Goo as u32 as f32, s.third[0], s.third[1], s.angle, 0.0, s.soft, f32::from(s.outer) / 100.0]);
            return;
        }
        // Tells one plank's grain from another's. (Never by its place in the list, which changes when something before it goes. A
        // pool's lumps go by where it is)
        let seed = if let Some(top) = s.earthy { top } else if s.kind == Kind::Pool { 0.0 } else { ((s.w * 7.3 + s.h * 13.1) * 31.0) % 97.0 };
        self.data.extend([round, kind, if s.earthy.is_some() { 3.0 } else if s.sunk { 2.0 } else { f32::from(u8::from(s.plain)) }, seed]);
        let more = if s.soft > 0.0 { [s.soft, 0.0] } else { s.third };
        self.data.extend([s.angle, s.line, more[0], more[1]]);
    }

    pub fn draw(&mut self, items: &[Item], scene: Option<&Scene>, look: &Look) -> Result<(), JsValue> {
        self.gather(items, look)?;
        self.paint(scene, look)
    }

    /// The numbers for what to draw.
    fn gather(&mut self, items: &[Item], look: &Look) -> Result<(), JsValue> {
        let Look { background, backdrop, margin, height, .. } = *look;
        self.data.clear();
        self.earth = None;
        // (A little past the view's edges, for when it shakes)
        let [x, y] = [0.05 + margin[0], 0.05 + margin[1] * height];
        self.data.extend([-x, -y, 1.0 + x * 2.0, height + y * 2.0]);
        self.data.extend(background);
        self.data.extend([backdrop as f32, BACKDROP, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0]);
        for item in items {
            match item {
                Item::Shape(s) => {
                    if let Some(shadow) = s.shadow() {
                        self.shape(&shadow);
                    }
                    self.shape(s);
                }
                Item::Face(s, face) => {
                    // It goes along with the top it's on
                    self.data.extend([s.x + s.round * s.w * 0.27, s.y, s.w, s.h]);
                    self.data.extend(s.color);
                    self.data.extend([face.curve, FACE + face.eyes as u32 as f32, face.mouth, face.brow, s.angle, face.lids, face.look[0], face.look[1]]);
                }
                Item::Text(text) => self.write(text)?,
                Item::Earth(earth) => {
                    // (All that's seen, since the ground goes on past its last squares)
                    self.data.extend([-x, -y, 1.0 + x * 2.0, height + y * 2.0]);
                    self.data.extend(earth.soil);
                    self.data.extend([earth.part as u8 as f32, EARTH, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0]);
                    self.earth = Some(earth.clone());
                }
            }
        }
        self.lay()
    }

    /// Sends the ground's squares when some of them have changed.
    fn lay(&mut self) -> Result<(), JsValue> {
        let Some(earth) = &self.earth else { return Ok(()) };
        if self.ground.is_some() && self.laid == earth.cells {
            return Ok(());
        }
        let gl = &self.gl;
        gl.active_texture(Gl::TEXTURE3);
        if self.ground.is_none() {
            self.ground = Some(gl.create_texture().ok_or("WebGL2 has no texture to give")?);
        }
        gl.bind_texture(Gl::TEXTURE_2D, self.ground.as_ref());
        let (wide, high) = (earth.cols as i32, earth.rows() as i32 * 2);
        gl.tex_image_2d_with_i32_and_i32_and_i32_and_format_and_type_and_opt_u8_array(Gl::TEXTURE_2D, 0, Gl::RGBA8 as i32, wide, high, 0, Gl::RGBA, Gl::UNSIGNED_BYTE, Some(&earth.texture()))?;
        for (name, value) in [(Gl::TEXTURE_MIN_FILTER, Gl::LINEAR), (Gl::TEXTURE_MAG_FILTER, Gl::LINEAR), (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE), (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE)] {
            gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
        }
        gl.active_texture(Gl::TEXTURE0);
        self.laid.clone_from(&earth.cells);
        Ok(())
    }

    /// Paints the game's own painting, for its pieces to show from then on.
    pub fn paint_art(&mut self, items: &[Item]) -> Result<(), JsValue> {
        let gl = self.gl.clone();
        if self.art.is_none() {
            let texture = gl.create_texture().ok_or("WebGL2 has no texture to give")?;
            gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
            gl.tex_storage_2d(Gl::TEXTURE_2D, ART.ilog2() as i32 + 1, Gl::RGBA8, ART, ART);
            for (name, value) in [(Gl::TEXTURE_MIN_FILTER, Gl::LINEAR_MIPMAP_LINEAR), (Gl::TEXTURE_MAG_FILTER, Gl::LINEAR), (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE), (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE)] {
                gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
            }
            let through = gl.create_framebuffer().ok_or("WebGL2 has no framebuffer to give")?;
            gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&through));
            gl.framebuffer_texture_2d(Gl::FRAMEBUFFER, Gl::COLOR_ATTACHMENT0, Gl::TEXTURE_2D, Some(&texture), 0);
            self.art = Some((texture, through));
        }
        let Some((texture, through)) = self.art.clone() else { return Ok(()) };
        let look = Look { background: [1.0; 4], backdrop: 0, margin: [0.0; 2], height: 1.0, view: (1.0, [0.0; 2]), time: 0.0 };
        self.gather(items, &look)?;
        // (Nothing may read the texture while it's painted on, which `painting` says)
        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&through));
        let painted = self.show(None, &look, (ART, ART), true);
        gl.bind_framebuffer(Gl::FRAMEBUFFER, None);
        gl.active_texture(Gl::TEXTURE2);
        gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
        gl.generate_mipmap(Gl::TEXTURE_2D);
        gl.active_texture(Gl::TEXTURE0);
        painted
    }

    /// Draws what `draw` was last given. `look` can differ, such as when only the backdrop has moved.
    pub fn paint(&mut self, scene: Option<&Scene>, look: &Look) -> Result<(), JsValue> {
        let size = (self.canvas.width().max(1) as i32, self.canvas.height().max(1) as i32);
        self.show(scene, look, size, false)
    }

    fn show(&mut self, scene: Option<&Scene>, look: &Look, size: (i32, i32), painting: bool) -> Result<(), JsValue> {
        let Look { margin, height, view: (entered, shift), time, .. } = *look;
        let numbers = js_sys::Float32Array::from(self.data.as_slice());
        let count = (self.data.len() / EACH) as i32;
        let gl = &self.gl;
        gl.viewport(0, 0, size.0, size.1);
        self.letters.bind(gl);
        gl.bind_vertex_array(Some(&self.layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&self.buffer));
        // (from(slice) copies the numbers, so nothing holds a view of memory that may move)
        gl.buffer_data_with_array_buffer_view(Gl::ARRAY_BUFFER, &numbers, Gl::DYNAMIC_DRAW);
        gl.use_program(Some(&self.program));
        let at = |name: &str| self.program.at(gl, name);
        gl.active_texture(Gl::TEXTURE1);
        gl.bind_texture(Gl::TEXTURE_2D, Some(&self.noise));
        gl.active_texture(Gl::TEXTURE0);
        gl.uniform1i(at("u_noise").as_ref(), 1);
        gl.uniform1i(at("u_art").as_ref(), 2);
        gl.uniform1f(at("u_pixel").as_ref(), (1.0 + margin[0] * 2.0) / size.0 as f32);
        gl.uniform2f(at("u_margin").as_ref(), margin[0], margin[1]);
        gl.uniform1f(at("u_height").as_ref(), height);
        gl.uniform1f(at("u_time").as_ref(), time);
        gl.uniform1f(at("u_square").as_ref(), Letters::SQUARE);
        gl.uniform1f(at("u_enter").as_ref(), entered);
        gl.uniform2f(at("u_shift").as_ref(), shift[0], shift[1]);
        gl.uniform1i(at("u_earth").as_ref(), 3);
        // (Bound again for each drawing, since solid things use the same place)
        let bind_ground = || {
            gl.active_texture(Gl::TEXTURE2);
            gl.bind_texture(Gl::TEXTURE_2D, self.art.as_ref().filter(|_| !painting).map(|(texture, _)| texture));
            gl.active_texture(Gl::TEXTURE3);
            gl.bind_texture(Gl::TEXTURE_2D, self.ground.as_ref().filter(|_| self.earth.is_some()));
            gl.active_texture(Gl::TEXTURE0);
        };
        bind_ground();
        if let Some(earth) = &self.earth {
            gl.uniform4f(at("u_ground").as_ref(), earth.at[0], earth.at[1], earth.cols as f32, earth.rows() as f32);
            gl.uniform4f(at("u_earthy").as_ref(), earth.size, earth.grows as f32, earth.dark, earth.lamps.len() as f32);
            for (name, [r, g, b, a]) in [("u_top", earth.top), ("u_stone", earth.stone), ("u_slime", earth.goo), ("u_wall", earth.wall), ("u_light", earth.light)] {
                gl.uniform4f(at(name).as_ref(), r, g, b, a);
            }
            gl.uniform1i(at("u_layers").as_ref(), earth.layers.len() as i32);
            for (i, layer) in earth.layers.iter().enumerate() {
                gl.uniform1f(at(&format!("u_layer_from[{i}]")).as_ref(), layer.from);
                for (name, [r, g, b, a]) in [("soil", layer.soil), ("wall", layer.wall), ("top", layer.top)] {
                    gl.uniform4f(at(&format!("u_layer_{name}[{i}]")).as_ref(), r, g, b, a);
                }
            }
            let lamps: Vec<f32> = earth.lamps.iter().flatten().copied().collect();
            if !lamps.is_empty() {
                gl.uniform3fv_with_f32_array(at("u_lamps").as_ref(), &lamps);
            }
        }
        let Some(scene) = scene else {
            gl.draw_arrays_instanced(Gl::TRIANGLE_STRIP, 0, 4, count);
            return Ok(());
        };
        // Solid things go between the backdrop and everything flat.
        gl.draw_arrays_instanced(Gl::TRIANGLE_STRIP, 0, 4, 1);
        if self.solids.is_none() {
            self.solids = Some(Solids::new(gl)?);
        }
        if let Some(solids) = &mut self.solids {
            let [across, down] = margin.map(|v| 1.0 + v * 2.0);
            (solids.shells, solids.keep_for) = (self.shells, self.keep_for);
            solids.draw(gl, scene, scene.camera.widened(across), size, height * down / across, time)?;
        }
        self.letters.bind(gl);
        bind_ground();
        gl.bind_vertex_array(Some(&self.layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&self.buffer));
        point_at(gl, 1);
        gl.use_program(Some(&self.program));
        gl.draw_arrays_instanced(Gl::TRIANGLE_STRIP, 0, 4, count - 1);
        point_at(gl, 0);
        Ok(())
    }

    /// Lays text out as a quad for each letter.
    fn write(&mut self, text: &Text) -> Result<(), JsValue> {
        let (lines, size) = if text.max_w > 0.0 {
            self.letters.fit(&self.gl, &text.text, text.size, text.max_w, text.max_h)?
        } else {
            (text.text.split('\n').map(String::from).collect(), text.size)
        };
        let side = size * Letters::BOX;
        let top = text.y - (lines.len() as f32 - 1.0) * size * LINE / 2.0;
        for (i, line) in lines.iter().enumerate() {
            let y = top + i as f32 * size * LINE;
            let wide = self.letters.width(&self.gl, line)? * size;
            let mut x = match text.align {
                Align::Left => text.x,
                Align::Center => text.x - wide / 2.0,
                Align::Right => text.x - wide,
            };
            let (sin, cos) = text.angle.sin_cos();
            for ch in line.chars() {
                let letter = self.letters.get(&self.gl, ch)?;
                let step = letter.step * size;
                if ch != ' ' {
                    let (right, down) = (x + step / 2.0 - text.x, y - text.y);
                    self.data.extend([text.x + right * cos - down * sin - side / 2.0, text.y + right * sin + down * cos - side / 2.0, side, side]);
                    self.data.extend(text.color);
                    self.data.extend([0.0, LETTER, 1.0, 0.0, text.angle, 0.0, letter.u, letter.v]);
                }
                x += step;
            }
        }
        Ok(())
    }
}

/// Which of the shapes sent to start drawing from.
fn point_at(gl: &Gl, first: i32) {
    let each = EACH as i32 * 4;
    for part in 0..4 {
        gl.vertex_attrib_pointer_with_i32(part, 4, Gl::FLOAT, false, each, first * each + part as i32 * 16);
    }
}
