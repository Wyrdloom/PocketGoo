use crate::{
    letters::{LINE, Letters},
    shaders::{FRAGMENT, VERTEX},
    solids::Solids,
};
use fabric_engine_web::{Align, Item, Kind, Scene, Shape, Style, Text};
use wasm_bindgen::{JsCast, JsValue};
use web_sys::{OffscreenCanvas, WebGl2RenderingContext as Gl, WebGlBuffer, WebGlContextAttributes, WebGlProgram, WebGlVertexArrayObject};

/// Numbers sent for each shape or letter: its box, its color, how it's drawn, and more on that.
const EACH: usize = 16;
const LETTER: f32 = 4.0;
/// The paper, felt, or sky behind everything.
const BACKDROP: f32 = 5.0;
/// A goo's face, with its eyes' kind added.
const FACE: f32 = 8.0;

/// How the whole view is drawn.
pub struct Look {
    pub style: Style,
    pub background: [f32; 4],
    /// The view's, which is 1 wide.
    pub height: f32,
    /// How far in the board is, and how far to move the whole view.
    pub view: (f32, [f32; 2]),
}

pub fn program(gl: &Gl, vertex: &str, fragment: &str) -> Result<WebGlProgram, JsValue> {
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
    Ok(program)
}

/// Draws a game on a canvas with WebGL2: everything flat in one draw call, over any solid things.
pub struct Renderer {
    canvas: OffscreenCanvas,
    gl: Gl,
    program: WebGlProgram,
    layout: WebGlVertexArrayObject,
    buffer: WebGlBuffer,
    letters: Letters,
    data: Vec<f32>,
    solids: Option<Solids>,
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
        Ok(Self { canvas, gl, program, layout, buffer, letters, data: Vec::new(), solids: None })
    }

    /// How many pixels the canvas has.
    pub fn resize(&self, width: u32, height: u32) {
        if self.canvas.width() != width || self.canvas.height() != height {
            self.canvas.set_width(width);
            self.canvas.set_height(height);
        }
    }

    pub fn forget_letters(&mut self) {
        self.letters.forget();
    }

    fn shape(&mut self, s: &Shape, seed: usize) {
        self.data.extend([s.x, s.y, s.w, s.h]);
        self.data.extend(s.color);
        let round = if s.kind == Kind::Corners { f32::from(s.outer) } else { s.round };
        if s.kind == Kind::Goo {
            self.data.extend([s.round, Kind::Goo as u32 as f32, s.third[0], s.third[1], s.angle, 0.0, s.soft, 0.0]);
            return;
        }
        self.data.extend([round, s.kind as u32 as f32, if s.sunk { 2.0 } else { f32::from(u8::from(s.plain)) }, (seed % 97) as f32]);
        let more = if s.soft > 0.0 { [s.soft, 0.0] } else { s.third };
        self.data.extend([s.angle, s.line, more[0], more[1]]);
    }

    pub fn draw(&mut self, items: &[Item], scene: Option<&Scene>, look: &Look) -> Result<(), JsValue> {
        let Look { style, background, height, view: (entered, shift) } = *look;
        self.data.clear();
        // (A little past the view's edges, for when it shakes)
        self.data.extend([-0.05, -0.05, 1.1, height + 0.1]);
        self.data.extend(background);
        self.data.extend([0.0, BACKDROP, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0]);
        for (i, item) in items.iter().enumerate() {
            match item {
                Item::Shape(s) => {
                    if let Some(shadow) = s.shadow(style) {
                        self.shape(&shadow, i);
                    }
                    self.shape(s, i);
                }
                Item::Face(s, face) => {
                    // It goes along with the top it's on
                    self.data.extend([s.x + s.round * s.w * 0.27, s.y, s.w, s.h]);
                    self.data.extend(s.color);
                    self.data.extend([face.curve, FACE + face.eyes as u32 as f32, face.mouth, face.brow, s.angle, face.lids, face.look[0], face.look[1]]);
                }
                Item::Text(text) => self.write(text)?,
            }
        }
        let size = (self.canvas.width().max(1) as i32, self.canvas.height().max(1) as i32);
        let numbers = js_sys::Float32Array::from(self.data.as_slice());
        let count = (self.data.len() / EACH) as i32;
        let gl = &self.gl;
        gl.viewport(0, 0, size.0, size.1);
        self.letters.bind(gl);
        gl.bind_vertex_array(Some(&self.layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&self.buffer));
        // (from(slice) copies the numbers, so nothing holds a view of memory that may move)
        gl.buffer_data_with_array_buffer_view(Gl::ARRAY_BUFFER, &numbers, Gl::DYNAMIC_DRAW);
        let [r, g, b, _] = background;
        gl.use_program(Some(&self.program));
        let at = |name: &str| gl.get_uniform_location(&self.program, name);
        gl.uniform1i(at("u_style").as_ref(), style as i32);
        gl.uniform1f(at("u_pixel").as_ref(), 1.0 / size.0 as f32);
        gl.uniform1f(at("u_height").as_ref(), height);
        gl.uniform1f(at("u_square").as_ref(), Letters::SQUARE);
        gl.uniform1f(at("u_enter").as_ref(), entered);
        gl.uniform2f(at("u_shift").as_ref(), shift[0], shift[1]);
        gl.uniform3f(at("u_paper").as_ref(), r, g, b);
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
            solids.draw(gl, scene, style, background, size, height)?;
        }
        self.letters.bind(gl);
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
            for ch in line.chars() {
                let letter = self.letters.get(&self.gl, ch)?;
                let step = letter.step * size;
                if ch != ' ' {
                    self.data.extend([x + step / 2.0 - side / 2.0, y - side / 2.0, side, side]);
                    self.data.extend(text.color);
                    self.data.extend([0.0, LETTER, 1.0, 0.0, 0.0, 0.0, letter.u, letter.v]);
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
