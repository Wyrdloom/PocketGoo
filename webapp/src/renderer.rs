use crate::shaders::{FRAGMENT, VERTEX};
use fabric_engine_web::{Shape, Style};
use wasm_bindgen::{JsCast, JsValue};
use web_sys::{HtmlCanvasElement, WebGl2RenderingContext as Gl, WebGlBuffer, WebGlContextAttributes, WebGlProgram, WebGlVertexArrayObject};

/// Numbers sent for each shape: its box, its color, and how it's drawn.
const EACH: usize = 12;

/// Draws a game's shapes on a canvas with WebGL2, all in one draw call.
pub struct Renderer {
    canvas: HtmlCanvasElement,
    gl: Gl,
    program: WebGlProgram,
    layout: WebGlVertexArrayObject,
    buffer: WebGlBuffer,
    data: Vec<f32>,
}

impl Renderer {
    pub fn new(canvas: HtmlCanvasElement) -> Result<Self, JsValue> {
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
        for part in 0..3 {
            gl.enable_vertex_attrib_array(part);
            gl.vertex_attrib_pointer_with_i32(part, 4, Gl::FLOAT, false, EACH as i32 * 4, part as i32 * 16);
            gl.vertex_attrib_divisor(part, 1);
        }
        gl.enable(Gl::BLEND);
        gl.blend_func(Gl::ONE, Gl::ONE_MINUS_SRC_ALPHA);
        Ok(Self { canvas, gl, program, layout, buffer, data: Vec::new() })
    }

    pub fn draw(&mut self, shapes: &[Shape], style: Style, background: [f32; 4]) {
        let (gl, size) = (&self.gl, self.canvas.width().max(1));
        self.data.clear();
        for (i, s) in shapes.iter().enumerate() {
            self.data.extend([s.x, s.y, s.w, s.h]);
            self.data.extend(s.color);
            self.data.extend([s.round, s.kind as u32 as f32, f32::from(u8::from(s.plain)), (i % 97) as f32]);
        }
        gl.viewport(0, 0, size as i32, self.canvas.height() as i32);
        let [r, g, b, _] = background;
        gl.clear_color(r, g, b, 1.0);
        gl.clear(Gl::COLOR_BUFFER_BIT);
        gl.use_program(Some(&self.program));
        gl.uniform1i(gl.get_uniform_location(&self.program, "u_style").as_ref(), style as i32);
        gl.uniform1f(gl.get_uniform_location(&self.program, "u_pixel").as_ref(), 1.0 / size as f32);
        gl.uniform3f(gl.get_uniform_location(&self.program, "u_paper").as_ref(), r, g, b);
        gl.bind_vertex_array(Some(&self.layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&self.buffer));
        // (from(slice) copies the numbers, so nothing holds a view of memory that may move)
        let numbers = js_sys::Float32Array::from(self.data.as_slice());
        gl.buffer_data_with_array_buffer_view(Gl::ARRAY_BUFFER, &numbers, Gl::DYNAMIC_DRAW);
        gl.draw_arrays_instanced(Gl::TRIANGLE_STRIP, 0, 4, shapes.len() as i32);
    }
}
