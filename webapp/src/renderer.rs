use crate::{
    letters::{LINE, Letters},
    shaders::{FRAGMENT, VERTEX},
};
use fabric_engine_web::{Align, Item, Style, Text};
use wasm_bindgen::{JsCast, JsValue};
use web_sys::{OffscreenCanvas, WebGl2RenderingContext as Gl, WebGlBuffer, WebGlContextAttributes, WebGlProgram, WebGlVertexArrayObject};

/// Numbers sent for each shape or letter: its box, its color, how it's drawn, and more on that.
const EACH: usize = 16;
const LETTER: f32 = 4.0;

/// Draws a game on a canvas with WebGL2, all in one draw call.
pub struct Renderer {
    canvas: OffscreenCanvas,
    gl: Gl,
    program: WebGlProgram,
    layout: WebGlVertexArrayObject,
    buffer: WebGlBuffer,
    letters: Letters,
    data: Vec<f32>,
}

impl Renderer {
    pub fn new(canvas: OffscreenCanvas) -> Result<Self, JsValue> {
        let options = WebGlContextAttributes::new();
        options.set_antialias(false);
        options.set_depth(false);
        options.set_alpha(false);
        let gl: Gl = canvas
            .get_context_with_context_options("webgl2", &options)?
            .ok_or("This browser can't draw games: it has no WebGL2")?
            .dyn_into()?;
        let program = gl.create_program().ok_or("WebGL2 has no program to give")?;
        for (kind, source) in [(Gl::VERTEX_SHADER, VERTEX), (Gl::FRAGMENT_SHADER, FRAGMENT)] {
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
        let layout = gl.create_vertex_array().ok_or("WebGL2 has no vertex array to give")?;
        let buffer = gl.create_buffer().ok_or("WebGL2 has no buffer to give")?;
        gl.bind_vertex_array(Some(&layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&buffer));
        for part in 0..4 {
            gl.enable_vertex_attrib_array(part);
            gl.vertex_attrib_pointer_with_i32(part, 4, Gl::FLOAT, false, EACH as i32 * 4, part as i32 * 16);
            gl.vertex_attrib_divisor(part, 1);
        }
        gl.enable(Gl::BLEND);
        gl.blend_func(Gl::ONE, Gl::ONE_MINUS_SRC_ALPHA);
        let letters = Letters::new(&gl)?;
        Ok(Self { canvas, gl, program, layout, buffer, letters, data: Vec::new() })
    }

    /// How many pixels the canvas has.
    pub fn resize(&self, width: u32, height: u32) {
        if self.canvas.width() != width || self.canvas.height() != height {
            self.canvas.set_width(width);
            self.canvas.set_height(height);
        }
    }

    /// `height` is the view's, which is 1 wide.
    pub fn draw(&mut self, items: &[Item], style: Style, background: [f32; 4], height: f32) -> Result<(), JsValue> {
        self.data.clear();
        for (i, item) in items.iter().enumerate() {
            match item {
                Item::Shape(s) => {
                    self.data.extend([s.x, s.y, s.w, s.h]);
                    self.data.extend(s.color);
                    self.data.extend([s.round, s.kind as u32 as f32, f32::from(u8::from(s.plain)), (i % 97) as f32]);
                    self.data.extend([s.angle, s.line, s.third[0], s.third[1]]);
                }
                Item::Text(text) => self.write(text)?,
            }
        }
        let gl = &self.gl;
        let size = self.canvas.width().max(1);
        gl.viewport(0, 0, size as i32, self.canvas.height() as i32);
        let [r, g, b, _] = background;
        gl.clear_color(r, g, b, 1.0);
        gl.clear(Gl::COLOR_BUFFER_BIT);
        gl.use_program(Some(&self.program));
        let at = |name: &str| gl.get_uniform_location(&self.program, name);
        gl.uniform1i(at("u_style").as_ref(), style as i32);
        gl.uniform1f(at("u_pixel").as_ref(), 1.0 / size as f32);
        gl.uniform1f(at("u_height").as_ref(), height);
        gl.uniform1f(at("u_square").as_ref(), Letters::SQUARE);
        gl.uniform3f(at("u_paper").as_ref(), r, g, b);
        self.letters.bind(gl);
        gl.bind_vertex_array(Some(&self.layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&self.buffer));
        // (from(slice) copies the numbers, so nothing holds a view of memory that may move)
        let numbers = js_sys::Float32Array::from(self.data.as_slice());
        gl.buffer_data_with_array_buffer_view(Gl::ARRAY_BUFFER, &numbers, Gl::DYNAMIC_DRAW);
        gl.draw_arrays_instanced(Gl::TRIANGLE_STRIP, 0, 4, (self.data.len() / EACH) as i32);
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
