use crate::renderer::program;
use fabric_engine_web::{doodle::DOTS, soft::{EACH, Soft}};
use std::{collections::HashMap, rc::Rc};
use wasm_bindgen::JsValue;
use web_sys::{WebGl2RenderingContext as Gl, WebGlBuffer, WebGlProgram, WebGlTexture, WebGlVertexArrayObject};

/// How many drawings go side by side in the picture that holds them all, and how many of those there are.
const ACROSS: usize = 6;
const DRAWINGS: usize = ACROSS * ACROSS;

/// It shares the numbers of every solid thing, though some mean something else here (see `World::solid_shape`).
const VERTEX: &str = r"#version 300 es
layout(location = 0) in vec3 a_corner;
layout(location = 1) in vec3 a_way;
layout(location = 2) in vec4 a_at; // how much its legs and wings move are with its look
layout(location = 3) in vec4 a_size;
layout(location = 4) in vec4 a_color;
layout(location = 5) in vec4 a_turn; // how far it has gone is last
layout(location = 6) in vec4 a_goo; // lean, eyes (or -1 for no face), brow
layout(location = 7) in vec4 a_face; // lids and mouth together, look, curve
layout(location = 8) in vec4 a_limb; // its place on the drawing, and how much of a leg and of a wing it is
layout(location = 9) in vec4 a_paint;
uniform mat4 u_seen;
uniform mat4 u_lit;
uniform vec3 u_from;
uniform vec3 u_right;
uniform vec3 u_ahead;
uniform vec2 u_bend;
uniform float u_time;
uniform vec3 u_low; // the shape's own box
uniform vec3 u_high;
uniform vec4 u_spot; // where its face is, and how large
uniform vec2 u_facing; // and which way that looks
uniform vec4 u_tile; // where its drawing is, and how large, or 0 for none
out vec3 v_way;
out vec3 v_place;
out vec4 v_shade;
out vec4 v_color;
out vec3 v_from;
flat out vec4 v_goo;
flat out vec4 v_face;
flat out vec2 v_look;
out vec3 v_grain;
flat out float v_own;
out vec4 v_spot;
out vec3 v_paint;
mat3 turned(vec3 a) {
    vec3 s = sin(a), c = cos(a);
    return mat3(c.x, 0, -s.x, 0, 1, 0, s.x, 0, c.x) * mat3(1, 0, 0, 0, c.y, s.y, 0, -s.y, c.y) * mat3(c.z, -s.z, 0, s.z, c.z, 0, 0, 0, 1);
}
void main() {
    float moves = mod(a_at.w, 256.0), gait = floor(moves / 16.0) / 15.0, flap = mod(moves, 16.0) / 15.0;
    v_look = vec2(floor(a_at.w / 256.0), 0.0);
    vec3 at = a_corner, way = a_way;
    // Legs swing one after the other, from where they join the body
    float leg = abs(a_limb.z);
    if (leg > 0.0 && gait > 0.0) {
        float swing = sin(a_turn.w * 3.14159 * 2.0 + (a_limb.z > 0.0 ? 0.0 : 3.14159)) * 0.75 * gait * leg;
        at.z += swing * u_high.y * 0.22;
        at.y += max(cos(a_turn.w * 3.14159 * 2.0 + (a_limb.z > 0.0 ? 0.0 : 3.14159)), 0.0) * 0.05 * u_high.y * gait * leg;
    }
    float wing = abs(a_limb.w);
    if (wing > 0.0 && flap > 0.0) {
        float beat = sin(u_time * 13.0 + a_at.x) * flap * wing;
        at.y += beat * u_high.y * 0.20;
        at.z -= (1.0 - cos(beat)) * u_high.y * 0.3;
        at.x -= sign(a_limb.w) * abs(beat) * wing * (u_high.x - u_low.x) * 0.06;
    }
    // (Its face is a flat picture laid on it, seen from where it looks)
    float s = sin(u_facing.x), c = cos(u_facing.x), t = sin(u_facing.y), d = cos(u_facing.y);
    vec3 off = (a_corner - u_spot.xyz) / u_spot.w * 2.0, front = vec3(s * d, t, c * d), side = vec3(c, 0.0, -s);
    v_spot = vec4(dot(off, side), dot(off, cross(front, side)), dot(off, front), dot(a_way, front));
    v_from = vec3(a_corner.x, a_corner.y - u_high.y * 0.5, a_corner.z) / max(vec3(max(u_high.x, -u_low.x), u_high.y * 0.5, max(u_high.z, -u_low.z)), 0.0001);
    v_goo = a_goo;
    v_face = a_face;
    at *= a_size.xyz;
    way /= max(a_size.xyz, 0.0001);
    float up = clamp(a_corner.y / u_high.y, 0.0, 1.0);
    at.xz += a_goo.xy * up * up * u_high.y * a_size.y * 0.8;
    v_own = a_size.w;
    v_grain = at;
    mat3 turn = turned(a_turn.xyz);
    v_place = a_at.xyz + turn * at;
    v_way = turn * way;
    v_color = vec4(a_color.rgb * a_paint.rgb, a_color.a);
    v_paint = u_tile.z > 0.0 ? vec3(u_tile.xy + a_limb.xy * u_tile.z, 1.0) : vec3(0.0);
    v_shade = u_lit * vec4(v_place, 1.0);
    float far = max(dot(v_place - u_from, u_ahead), 0.0);
    gl_Position = u_seen * vec4(v_place + (u_right * u_bend.x + vec3(0.0, u_bend.y, 0.0)) * far * far, 1.0);
}";

struct Made {
    layout: WebGlVertexArrayObject,
    buffers: [WebGlBuffer; 2],
    count: i32,
    /// Where its drawing is among them all.
    tile: Option<usize>,
    /// Drawn since the last time some were thrown away.
    used: bool,
}

/// Draws soft shapes: the ones a script made of parts, or of a drawing.
pub struct Skins {
    pub program: WebGlProgram,
    pub dark: WebGlProgram,
    made: HashMap<usize, Made>,
    drawings: Option<WebGlTexture>,
}

impl Skins {
    /// `solid` is the shader of every solid thing, and `dark` the one for shadows.
    pub fn new(gl: &Gl, solid: &str, dark: &str) -> Result<Self, JsValue> {
        let source = solid.replace("#version 300 es", "#version 300 es\n#define SHAPE").replace("flat in vec4 v_color;", "in vec4 v_color;\nin vec4 v_spot;\nin vec3 v_paint;\nuniform sampler2D u_drawings;");
        Ok(Self { program: program(gl, VERTEX, &source)?, dark: program(gl, VERTEX, dark)?, made: HashMap::new(), drawings: None })
    }

    /// Gets the shapes of a scene ready to draw, if they aren't yet, and forgets those that haven't been seen in a while.
    pub fn ready(&mut self, gl: &Gl, shapes: &[Rc<Soft>], each: &WebGlBuffer, parts: u32) -> Result<(), JsValue> {
        let none = || JsValue::from("WebGL2 has no room for a shape");
        let full = self.made.len() > 90 || (shapes.iter().any(|s| s.picture.is_some() && !self.made.contains_key(&s.id)) && self.free_tile().is_none());
        if full {
            for made in self.made.values_mut() {
                made.used = false;
            }
            for shape in shapes {
                if let Some(made) = self.made.get_mut(&shape.id) {
                    made.used = true;
                }
            }
            let old: Vec<usize> = self.made.iter().filter(|(_, m)| !m.used).map(|(id, _)| *id).collect();
            for id in old {
                if let Some(made) = self.made.remove(&id) {
                    made.free(gl);
                }
            }
        }
        for shape in shapes {
            if self.made.contains_key(&shape.id) {
                continue;
            }
            let tile = match &shape.picture {
                Some(picture) => {
                    let tile = self.free_tile();
                    if let Some(tile) = tile {
                        self.show(gl, tile, &picture.dots)?;
                    }
                    tile
                }
                None => None,
            };
            let layout = gl.create_vertex_array().ok_or_else(none)?;
            let buffers = [gl.create_buffer().ok_or_else(none)?, gl.create_buffer().ok_or_else(none)?];
            gl.bind_vertex_array(Some(&layout));
            gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&buffers[0]));
            gl.buffer_data_with_array_buffer_view(Gl::ARRAY_BUFFER, &js_sys::Float32Array::from(shape.corners.as_slice()), Gl::STATIC_DRAW);
            for (place, size, from) in [(0, 3, 0), (1, 3, 12), (8, 4, 24), (9, 4, 40)] {
                gl.enable_vertex_attrib_array(place);
                gl.vertex_attrib_pointer_with_i32(place, size, Gl::FLOAT, false, EACH as i32 * 4, from);
            }
            gl.bind_buffer(Gl::ELEMENT_ARRAY_BUFFER, Some(&buffers[1]));
            gl.buffer_data_with_array_buffer_view(Gl::ELEMENT_ARRAY_BUFFER, &js_sys::Uint32Array::from(shape.triangles.as_slice()), Gl::STATIC_DRAW);
            gl.bind_buffer(Gl::ARRAY_BUFFER, Some(each));
            for part in 0..parts {
                gl.enable_vertex_attrib_array(part + 2);
                gl.vertex_attrib_divisor(part + 2, 1);
            }
            gl.bind_vertex_array(None);
            self.made.insert(shape.id, Made { layout, buffers, count: shape.triangles.len() as i32, tile, used: true });
        }
        Ok(())
    }

    fn free_tile(&self) -> Option<usize> {
        (0..DRAWINGS).find(|tile| self.made.values().all(|m| m.tile != Some(*tile)))
    }

    /// Puts a drawing with the others.
    fn show(&mut self, gl: &Gl, tile: usize, dots: &[u8]) -> Result<(), JsValue> {
        gl.active_texture(Gl::TEXTURE0);
        if self.drawings.is_none() {
            let texture = gl.create_texture().ok_or("WebGL2 has no room for drawings")?;
            gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
            let side = (ACROSS * DOTS) as i32;
            gl.tex_storage_2d(Gl::TEXTURE_2D, 1, Gl::RGBA8, side, side);
            for (name, value) in [(Gl::TEXTURE_MIN_FILTER, Gl::LINEAR), (Gl::TEXTURE_MAG_FILTER, Gl::LINEAR), (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE), (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE)] {
                gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
            }
            self.drawings = Some(texture);
        }
        gl.bind_texture(Gl::TEXTURE_2D, self.drawings.as_ref());
        gl.pixel_storei(Gl::UNPACK_ALIGNMENT, 1);
        gl.tex_sub_image_2d_with_i32_and_i32_and_u32_and_type_and_opt_u8_array(Gl::TEXTURE_2D, 0, (tile % ACROSS * DOTS) as i32, (tile / ACROSS * DOTS) as i32, DOTS as i32, DOTS as i32, Gl::RGBA, Gl::UNSIGNED_BYTE, Some(dots))
    }

    /// Draws some of one shape. Their numbers begin `first` bytes into the list of every solid thing's, which is bound.
    pub fn draw(&self, gl: &Gl, shape: &Soft, dark: bool, (first, many): (i32, i32), (parts, each): (u32, i32)) {
        let Some(made) = self.made.get(&shape.id) else { return };
        let program = if dark { &self.dark } else { &self.program };
        gl.use_program(Some(program));
        gl.bind_vertex_array(Some(&made.layout));
        let at = |name: &str| gl.get_uniform_location(program, name);
        gl.uniform3f(at("u_low").as_ref(), shape.low[0], shape.low[1], shape.low[2]);
        gl.uniform3f(at("u_high").as_ref(), shape.high[0], shape.high[1], shape.high[2]);
        if !dark {
            let [x, y, z] = shape.face.map_or([0.0; 3], |f| f.at);
            gl.uniform4f(at("u_spot").as_ref(), x, y, z, shape.face.map_or(1.0, |f| f.size));
            gl.uniform2f(at("u_facing").as_ref(), shape.face.map_or(0.0, |f| f.turn), shape.face.map_or(0.0, |f| f.tilt));
            let one = 1.0 / ACROSS as f32;
            let (x, y, size) = made.tile.map_or((0.0, 0.0, 0.0), |t| ((t % ACROSS) as f32 * one, (t / ACROSS) as f32 * one, one));
            gl.uniform4f(at("u_tile").as_ref(), x, y, size, 0.0);
            if made.tile.is_some() {
                gl.uniform1i(at("u_drawings").as_ref(), 14);
                gl.active_texture(Gl::TEXTURE14);
                gl.bind_texture(Gl::TEXTURE_2D, self.drawings.as_ref());
                gl.active_texture(Gl::TEXTURE0);
            } else {
                gl.uniform1i(at("u_drawings").as_ref(), 1);
            }
        }
        for part in 0..parts {
            gl.vertex_attrib_pointer_with_i32(part + 2, 4, Gl::FLOAT, false, each, first + part as i32 * 16);
        }
        gl.draw_elements_instanced_with_i32(Gl::TRIANGLES, made.count, Gl::UNSIGNED_INT, 0, many);
    }

    pub fn free(self, gl: &Gl) {
        gl.delete_program(Some(&self.program));
        gl.delete_program(Some(&self.dark));
        gl.delete_texture(self.drawings.as_ref());
        for made in self.made.into_values() {
            made.free(gl);
        }
    }
}

impl Made {
    fn free(self, gl: &Gl) {
        gl.delete_vertex_array(Some(&self.layout));
        for buffer in &self.buffers {
            gl.delete_buffer(Some(buffer));
        }
    }
}
