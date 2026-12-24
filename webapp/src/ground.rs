use crate::renderer::program;
use fabric_engine_web::land::{KINDS, Land};
use wasm_bindgen::JsValue;
use web_sys::{WebGl2RenderingContext as Gl, WebGlBuffer, WebGlProgram, WebGlTexture, WebGlVertexArrayObject};

/// How many squares of a land are drawn together, each way.
const TOGETHER: usize = 16;

const VERTEX: &str = r"#version 300 es
layout(location = 0) in vec3 a_place;
layout(location = 1) in vec4 a_way; // which way it faces, and how much grass there is
uniform mat4 u_seen;
uniform mat4 u_lit;
uniform vec3 u_from;
uniform vec3 u_right;
uniform vec3 u_ahead;
uniform vec2 u_bend;
uniform float u_small;
uniform float u_shell;
out vec3 v_way;
out vec3 v_place;
out vec4 v_shade;
void main() {
    v_way = a_way.xyz;
    v_place = a_place;
    v_place.y += max(u_shell, 0.0) * a_way.w * 0.24 / u_small;
    v_shade = u_lit * vec4(v_place, 1.0);
    float far = max(dot(v_place - u_from, u_ahead), 0.0);
    gl_Position = u_seen * vec4(v_place + (u_right * u_bend.x + vec3(0.0, u_bend.y, 0.0)) * far * far, 1.0);
}";

/// What the ground is made of at each dot. It goes in front of `main` of the shader that every solid thing uses.
const MADE: &str = r"
uniform sampler2D u_ground; // the kind of each point
uniform float u_step;
uniform vec4 u_kinds[12]; // color, and what it looks made of
uniform vec4 u_cliffs[12];
void ground() {
    vec2 at = v_place.xz / u_step + (vec2(noise(v_place.xz * 0.9), noise(v_place.zx * 0.9 + 13.0)) - 0.5) * 1.5 + (vec2(noise(v_place.xz * 4.1), noise(v_place.zx * 4.1 + 7.0)) - 0.5) * 0.5;
    ivec2 most = textureSize(u_ground, 0) - 1, low = clamp(ivec2(floor(at)), ivec2(0), most);
    vec2 part = fract(at);
    float best = -1.0, next = -1.0;
    int first = 0, second = 0;
    for (int i = 0; i < 4; i++) {
        ivec2 to = ivec2(i & 1, i >> 1);
        int kind = int(texelFetch(u_ground, min(low + to, most), 0).r * 255.0 + 0.5);
        float much = 0.0;
        for (int j = 0; j < 4; j++) {
            ivec2 other = ivec2(j & 1, j >> 1);
            if (int(texelFetch(u_ground, min(low + other, most), 0).r * 255.0 + 0.5) == kind) much += (other.x == 1 ? part.x : 1.0 - part.x) * (other.y == 1 ? part.y : 1.0 - part.y);
        }
        if (much > best && kind != first) { next = best; second = first; best = much; first = kind; }
        else if (much > best) { best = much; first = kind; }
        else if (kind != first && much > next) { next = much; second = kind; }
    }
    vec3 color = u_kinds[first].rgb;
    if (next > 0.0 && best > 0.0) color = mix(color, u_kinds[second].rgb, 0.5 * smoothstep(0.25, 0.0, best - next));
    float look = u_kinds[first].a, steep = normalize(v_way).y + (noise(v_place.xz * 1.1 + v_place.y * 0.7) - 0.5) * 0.16;
    if (steep < 0.74 && look != 6.0) { look = 8.0; color = u_cliffs[first].rgb; }
    if (u_shell > 0.0 && look != 3.0) discard;
    if (look == 6.0) { // hot, with a crust that drifts on it
        vec2 lie = v_place.xz * 0.6 + vec2(u_time * 0.03, u_time * 0.05);
        float crust = smoothstep(0.42, 0.62, noise(lie + noise(lie * 2.3) * 0.9));
        color = mix(color, color * vec3(0.34, 0.16, 0.2), crust);
    }
    if (look == 0.0) color *= 0.9 + 0.2 * rough(v_place.xz * 0.35);
    v_color = vec4(color, 1.0);
    v_look = vec2(look, 0.0);
    v_from = vec3(0.0);
    v_goo = vec4(0.0, 0.0, -2.0, v_place.y);
    v_face = vec4(0.0);
    v_grain = v_place;
    v_own = 0.0;
}
";

/// Where water meets the ground: wet at its edge, with waves that run up it.
const SHORE: &str = r"
    for (int i = 0; i < u_pooled; i++) {
        vec2 off = abs(v_place.xz - u_pools[i].xy) - u_pools[i].zw;
        float over = v_place.y - u_deeps[i].a;
        if (max(off.x, off.y) > 0.0 || over > 0.5 || over < -1.4) continue;
        color *= 1.0 - 0.3 * smoothstep(0.24, 0.02, over + (noise(v_place.xz * 0.8) - 0.5) * 0.1) * step(0.0, over);
        float ragged = (noise(v_place.xz * 1.6 + u_time * 0.05) - 0.5) * 0.22 + (noise(v_place.xz * 6.0) - 0.5) * 0.07;
        float run = fract(over * 1.1 + ragged - u_time * 0.10);
        float lace = smoothstep(0.80, 0.97, run) * smoothstep(1.0, 0.985, run) * smoothstep(-1.0, -0.15, over) * step(over, 0.0) * (0.45 + 0.55 * smoothstep(0.35, 0.6, noise(v_place.xz * 5.0 + 3.0)));
        float edge = smoothstep(0.06, 0.0, abs(over + ragged * 0.5 + 0.02 * sin(u_time * 1.1)));
        color = mix(color, vec3(0.97, 1.0, 1.0) * (0.45 + 0.55 * u_bright), clamp(lace * 0.75 + edge * 0.7, 0.0, 0.9));
    }
";

/// Squares drawn together: where their corners are in the list, how many, their middle, how far they reach, and whether grass
/// grows on them.
struct Patch {
    first: i32,
    count: i32,
    middle: [f32; 3],
    reach: f32,
    grass: bool,
}

struct Made {
    id: usize,
    layout: WebGlVertexArrayObject,
    buffers: [WebGlBuffer; 2],
    picture: WebGlTexture,
    patches: Vec<Patch>,
    colors: Vec<f32>,
    cliffs: Vec<f32>,
    step: f32,
}

/// Draws a land.
pub struct Ground {
    pub program: WebGlProgram,
    dark: WebGlProgram,
    made: Option<Made>,
}

impl Ground {
    /// `solid` is the shader of every solid thing, and `dark` the one for shadows.
    pub fn new(gl: &Gl, solid: &str, dark: &str) -> Result<Self, JsValue> {
        let mut source = solid.replace("#version 300 es", "#version 300 es\n#define LAND");
        // (What's said once for a solid thing is worked out for each dot here)
        for name in ["vec4 v_color", "vec4 v_goo", "vec4 v_face", "vec2 v_look", "float v_own"] {
            source = source.replace(&format!("flat in {name};"), &format!("{name};"));
        }
        source = source.replace("\nin vec3 v_from;", "\nvec3 v_from;").replace("\nin vec3 v_grain;", "\nvec3 v_grain;");
        source = source.replace("void main() {", &format!("{MADE}void main() {{\n    ground();")).replace("    //SHORE", SHORE);
        Ok(Self { program: program(gl, VERTEX, &source)?, dark: program(gl, VERTEX, dark)?, made: None })
    }

    pub fn free(self, gl: &Gl) {
        gl.delete_program(Some(&self.program));
        gl.delete_program(Some(&self.dark));
        if let Some(made) = self.made {
            made.free(gl);
        }
    }

    /// Gets a land ready to draw, if it isn't yet.
    pub fn ready(&mut self, gl: &Gl, land: &Land) -> Result<(), JsValue> {
        if self.made.as_ref().is_some_and(|m| m.id == land.id) {
            return Ok(());
        }
        if let Some(old) = self.made.take() {
            old.free(gl);
        }
        let none = || JsValue::from("WebGL2 has no room for the ground");
        let (cols, rows) = (land.cols, land.rows);
        let high = |c: usize, r: usize| land.high[r * cols + c];
        let grassy = |c: usize, r: usize| land.kinds[usize::from(land.made[r * cols + c])].look == 2;
        let mut points = Vec::with_capacity(cols * rows * 7);
        for r in 0..rows {
            for c in 0..cols {
                let (left, right, top, bottom) = (c.saturating_sub(1), (c + 1).min(cols - 1), r.saturating_sub(1), (r + 1).min(rows - 1));
                let dx = (high(right, r) - high(left, r)) / ((right - left) as f32 * land.step);
                let dz = (high(c, bottom) - high(c, top)) / ((bottom - top) as f32 * land.step);
                let long = (dx * dx + dz * dz + 1.0).sqrt();
                // (Grass gets shorter toward its edges, and where it's steep)
                let turf = if grassy(c, r) { if [left, right].iter().all(|&c| grassy(c, r)) && [top, bottom].iter().all(|&r| grassy(c, r)) { 1.0 } else { 0.55 } } else { 0.0 };
                points.extend([c as f32 * land.step, high(c, r), r as f32 * land.step, -dx / long, 1.0 / long, -dz / long, turf * ((1.0 / long - 0.6) * 4.0).clamp(0.0, 1.0)]);
            }
        }
        let mut corners: Vec<u32> = Vec::with_capacity(cols * rows * 6);
        let mut patches = Vec::new();
        for r0 in (0..rows - 1).step_by(TOGETHER) {
            for c0 in (0..cols - 1).step_by(TOGETHER) {
                let first = corners.len();
                let (r1, c1) = ((r0 + TOGETHER).min(rows - 1), (c0 + TOGETHER).min(cols - 1));
                let (mut low, mut top, mut grass) = (f32::MAX, f32::MIN, false);
                for r in r0..r1 {
                    for c in c0..c1 {
                        let i = |c: usize, r: usize| (r * cols + c) as u32;
                        corners.extend([i(c, r), i(c, r + 1), i(c + 1, r), i(c + 1, r), i(c, r + 1), i(c + 1, r + 1)]);
                        (low, top, grass) = (low.min(high(c, r)), top.max(high(c, r)), grass || grassy(c, r));
                    }
                }
                let half = [(c1 - c0) as f32 * land.step / 2.0, (top - low) / 2.0, (r1 - r0) as f32 * land.step / 2.0];
                patches.push(Patch {
                    first: first as i32 * 4,
                    count: (corners.len() - first) as i32,
                    middle: [c0 as f32 * land.step + half[0], low + half[1], r0 as f32 * land.step + half[2]],
                    reach: half.iter().map(|v| v * v).sum::<f32>().sqrt(),
                    grass,
                });
            }
        }
        let layout = gl.create_vertex_array().ok_or_else(none)?;
        let buffers = [gl.create_buffer().ok_or_else(none)?, gl.create_buffer().ok_or_else(none)?];
        gl.bind_vertex_array(Some(&layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&buffers[0]));
        gl.buffer_data_with_array_buffer_view(Gl::ARRAY_BUFFER, &js_sys::Float32Array::from(points.as_slice()), Gl::STATIC_DRAW);
        for (part, size, from) in [(0, 3, 0), (1, 4, 12)] {
            gl.enable_vertex_attrib_array(part);
            gl.vertex_attrib_pointer_with_i32(part, size, Gl::FLOAT, false, 28, from);
        }
        gl.bind_buffer(Gl::ELEMENT_ARRAY_BUFFER, Some(&buffers[1]));
        gl.buffer_data_with_array_buffer_view(Gl::ELEMENT_ARRAY_BUFFER, &js_sys::Uint32Array::from(corners.as_slice()), Gl::STATIC_DRAW);
        gl.bind_vertex_array(None);
        let picture = gl.create_texture().ok_or_else(none)?;
        gl.active_texture(Gl::TEXTURE12);
        gl.bind_texture(Gl::TEXTURE_2D, Some(&picture));
        gl.pixel_storei(Gl::UNPACK_ALIGNMENT, 1);
        gl.tex_image_2d_with_i32_and_i32_and_i32_and_format_and_type_and_opt_u8_array(Gl::TEXTURE_2D, 0, Gl::R8 as i32, cols as i32, rows as i32, 0, Gl::RED, Gl::UNSIGNED_BYTE, Some(&land.made))?;
        for (name, value) in [(Gl::TEXTURE_MIN_FILTER, Gl::NEAREST), (Gl::TEXTURE_MAG_FILTER, Gl::NEAREST), (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE), (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE)] {
            gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
        }
        gl.active_texture(Gl::TEXTURE0);
        let (mut colors, mut cliffs) = (vec![0.0; KINDS * 4], vec![0.0; KINDS * 4]);
        for (i, kind) in land.kinds.iter().enumerate() {
            colors[i * 4..i * 4 + 3].copy_from_slice(&kind.color[..3]);
            // (Their places among the looks of solid things)
            colors[i * 4 + 3] = [0.0, 9.0, 3.0, 8.0, 6.0][usize::from(kind.look)];
            cliffs[i * 4..i * 4 + 3].copy_from_slice(&kind.cliff[..3]);
        }
        self.made = Some(Made { id: land.id, layout, buffers, picture, patches, colors, cliffs, step: land.step });
        Ok(())
    }

    /// Draws what's in sight of it: `grass` is only where grass grows.
    fn patches(&self, gl: &Gl, wanted: &dyn Fn([f32; 3], f32) -> bool, grass: bool) {
        let Some(made) = &self.made else { return };
        gl.bind_vertex_array(Some(&made.layout));
        for patch in made.patches.iter().filter(|p| (p.grass || !grass) && wanted(p.middle, p.reach)) {
            gl.draw_elements_with_i32(Gl::TRIANGLES, patch.count, Gl::UNSIGNED_INT, patch.first);
        }
    }

    /// Its shadow, for a sun whose view is `lit`.
    pub fn shade(&self, gl: &Gl, lit: &[f32; 16], wanted: &dyn Fn([f32; 3], f32) -> bool) {
        gl.use_program(Some(&self.dark));
        for name in ["u_seen", "u_lit"] {
            gl.uniform_matrix4fv_with_f32_array(gl.get_uniform_location(&self.dark, name).as_ref(), false, lit);
        }
        gl.uniform1f(gl.get_uniform_location(&self.dark, "u_small").as_ref(), 1.0);
        self.patches(gl, wanted, false);
    }

    /// Draws it. The uniforms it shares with every solid thing are set already.
    pub fn draw(&self, gl: &Gl, shells: u32, wanted: &dyn Fn([f32; 3], f32) -> bool, near: &dyn Fn([f32; 3], f32) -> bool) {
        let Some(made) = &self.made else { return };
        let at = |name: &str| gl.get_uniform_location(&self.program, name);
        gl.use_program(Some(&self.program));
        gl.active_texture(Gl::TEXTURE12);
        gl.bind_texture(Gl::TEXTURE_2D, Some(&made.picture));
        gl.active_texture(Gl::TEXTURE0);
        gl.uniform1i(at("u_ground").as_ref(), 12);
        gl.uniform1f(at("u_step").as_ref(), made.step);
        gl.uniform4fv_with_f32_array(at("u_kinds").as_ref(), &made.colors);
        gl.uniform4fv_with_f32_array(at("u_cliffs").as_ref(), &made.cliffs);
        let shell = at("u_shell");
        gl.uniform1f(shell.as_ref(), if shells == 0 { -1.0 } else { 0.0 });
        self.patches(gl, wanted, false);
        for n in (1..=shells).rev() {
            gl.uniform1f(shell.as_ref(), n as f32 / shells as f32 * 0.95);
            self.patches(gl, &|middle, reach| wanted(middle, reach) && near(middle, reach), true);
        }
    }
}

impl Made {
    fn free(self, gl: &Gl) {
        gl.delete_vertex_array(Some(&self.layout));
        for buffer in &self.buffers {
            gl.delete_buffer(Some(buffer));
        }
        gl.delete_texture(Some(&self.picture));
    }
}
