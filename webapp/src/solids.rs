use crate::{renderer::program, shaders::FACE};
use fabric_engine_web::{Form, Scene, Style};
use wasm_bindgen::JsValue;
use web_sys::{WebGl2RenderingContext as Gl, WebGlBuffer, WebGlFramebuffer, WebGlProgram, WebGlRenderbuffer, WebGlTexture, WebGlVertexArrayObject};

/// Numbers sent for each solid: its place, size, color, turns, shape, and face.
const EACH: usize = 24;
/// How many fours of them there are.
const PARTS: u32 = EACH as u32 / 4;
/// How finely curves are cut, for each quarter turn.
const CUTS: usize = 7;
const SHADOW: i32 = 1024;

const VERTEX: &str = r"#version 300 es
layout(location = 0) in vec3 a_way;  // which way the surface faces
layout(location = 1) in vec3 a_corner; // which corner it's part of
layout(location = 2) in vec4 a_at;
layout(location = 3) in vec4 a_size;
layout(location = 4) in vec4 a_color;
layout(location = 5) in vec4 a_turn;
layout(location = 6) in vec4 a_goo; // lean, eyes (or -1 for no face), brow
layout(location = 7) in vec4 a_face; // lids and mouth together, look, curve
uniform mat4 u_seen;
uniform mat4 u_lit;
out vec3 v_way;
out vec3 v_place;
out vec4 v_shade;
flat out vec4 v_color;
out vec3 v_from; // the way from a goo's middle, in its own turn
flat out vec4 v_goo;
flat out vec4 v_face;
mat3 turned(vec3 a) {
    vec3 s = sin(a), c = cos(a);
    return mat3(c.x, 0, -s.x, 0, 1, 0, s.x, 0, c.x) * mat3(1, 0, 0, 0, c.y, s.y, 0, -s.y, c.y) * mat3(c.z, -s.z, 0, s.z, c.z, 0, 0, 0, 1);
}
// A goo's surface: a dome that runs down into a wide, uneven foot.
vec3 goo(vec3 way) {
    float foot = smoothstep(0.25, -0.75, way.y);
    float around = atan(way.z, way.x);
    vec3 at = way;
    at.xz *= mix(0.84, 1.24 + 0.09 * sin(around * 5.0 + a_turn.w) + 0.04 * sin(around * 3.0 - a_turn.w), foot);
    float y = way.y < 0.0 ? -0.9 * tanh(-way.y * 2.0) : way.y;
    at.y = (y + 0.868) / 1.868 * 2.0 - 1.0;
    float up = at.y * 0.5 + 0.5;
    at.xz += a_goo.xy * up * up * 1.6;
    return at;
}
void main() {
    v_from = a_way;
    v_goo = a_at.w > 2.5 ? a_goo : vec4(0.0, 0.0, -2.0, 0.0);
    v_face = a_face;
    vec3 half_size = max(a_size.xyz * 0.5, 0.00001);
    float edge = min(a_size.w, min(half_size.x, min(half_size.y, half_size.z)));
    vec3 at, way = a_way;
    if (a_at.w > 0.5 && a_at.w < 1.5) { // a ball
        at = a_way * half_size;
        way = a_way / half_size;
    } else if (a_at.w > 2.5) {
        at = goo(a_way) * half_size;
        // (Its shape has no simple slope, so look a little to each side)
        vec3 side = normalize(cross(a_way, abs(a_way.y) > 0.9 ? vec3(1, 0, 0) : vec3(0, 1, 0)));
        vec3 other = cross(a_way, side);
        way = cross(goo(normalize(a_way + side * 0.04)) * half_size - at, goo(normalize(a_way + other * 0.04)) * half_size - at);
        if (dot(way, a_way) < 0.0) way = -way;
    } else {
        at = a_corner * (half_size - edge) + a_way * edge;
        if (a_at.w > 1.5) { // a can, narrower or wider at the top
            float part = at.y / (half_size.y * 2.0) + 0.5;
            at.xz *= mix(1.0, a_turn.w, part);
            if (abs(way.y) < 0.999) way.y += (1.0 - a_turn.w) * half_size.x / (half_size.y * 2.0);
        }
    }
    mat3 turn = turned(a_turn.xyz);
    v_place = a_at.xyz + turn * at;
    v_way = turn * way;
    v_color = a_color;
    v_shade = u_lit * vec4(v_place, 1.0);
    gl_Position = u_seen * vec4(v_place, 1.0);
}";

const FRAGMENT: [&str; 3] = [r"#version 300 es
precision highp float;
precision highp sampler2DShadow;
in vec3 v_way;
in vec3 v_place;
in vec4 v_shade;
flat in vec4 v_color;
in vec3 v_from;
flat in vec4 v_goo;
flat in vec4 v_face;
uniform sampler2DShadow u_shadow;
uniform vec3 u_sun;
uniform vec4 u_eye; // the camera, or the way to it when w is 0
uniform int u_style;
uniform vec3 u_paper;
out vec4 o_color;
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
float lit_by_sun() {
    vec3 at = v_shade.xyz * 0.5 + 0.5;
    if (any(greaterThan(abs(at - 0.5), vec3(0.499)))) return 1.0;
    float sum = 0.0;
    for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) sum += texture(u_shadow, vec3(at.xy + vec2(x, y) * 1.3 / 1024.0, at.z - 0.0025));
    return sum / 9.0;
}
",
FACE,
r"
void main() {
    bool goo = v_goo.z > -1.5;
    float fine = fwidth(v_from.y);
    vec3 way = normalize(v_way);
    vec3 eye = normalize(u_eye.w > 0.5 ? u_eye.xyz - v_place : u_eye.xyz);
    float facing = max(dot(way, u_sun), 0.0);
    float sun = facing * mix(1.0, lit_by_sun(), smoothstep(0.0, 0.15, facing));
    vec3 color = v_color.rgb;
    if (u_style == 0) {
        color *= 0.72 + 0.34 * sun;
    } else if (u_style == 1) {
        color *= sun > 0.6 ? 1.08 : sun > 0.2 ? 0.88 : 0.66;
        if (dot(way, eye) < 0.22) color = vec3(0.13, 0.09, 0.15);
    } else if (u_style == 2 || u_style == 3) {
        float grain = hash(floor(gl_FragCoord.xy / 1.5));
        float dark = u_style == 3 ? 0.5 + 0.5 * sin((gl_FragCoord.x + gl_FragCoord.y) * 0.7) : 0.5;
        color = mix(u_paper, color * (0.62 + 0.42 * sun), clamp(0.72 + 0.2 * grain - 0.25 * sun * dark, 0.0, 1.0));
    } else {
        // Sky from above, warmth from the ground, sun, and shine.
        vec3 around = mix(vec3(0.50, 0.45, 0.47), vec3(0.70, 0.74, 0.82), way.y * 0.5 + 0.5);
        float shine = pow(max(dot(way, normalize(u_sun + eye)), 0.0), 48.0) * min(sun * 2.0, 1.0);
        float rim = pow(1.0 - max(dot(way, eye), 0.0), 3.0);
        if (goo) {
            // Light goes some way into goo, so its shaded side glows, most of all near its foot, and its skin is wet.
            float through = pow(max(dot(-eye, normalize(u_sun * -0.6 + way * 0.8)) * 0.5 + 0.5, 0.0), 2.0);
            float low = smoothstep(0.35, -0.9, v_from.y);
            vec3 deep = color * mix(vec3(1.0), color, 0.35);
            color = deep * (around * 1.05 + vec3(0.42, 0.38, 0.34) * sun) + v_color.rgb * (0.16 * through + 0.2 * low);
            float wet = pow(max(dot(way, normalize(u_sun + eye)), 0.0), 140.0);
            color += (1.0 - color) * (0.85 * smoothstep(0.25, 0.7, wet) + 0.12 * shine) + (v_color.rgb * 0.5 + 0.25) * rim * 0.55;
        } else {
            color = color * (around + vec3(0.52, 0.48, 0.42) * sun) + 0.28 * shine + color * rim * 0.22;
        }
    }
    if (v_goo.z > -0.5) {
        // Its face is a little above its middle, so it looks up at a camera that looks down.
        vec3 from = normalize(v_from);
        vec3 at = vec3(from.x, from.y * 0.93 - from.z * 0.37, from.z * 0.93 + from.y * 0.37);
        if (at.z > 0.0) {
            vec2 place = vec2(at.x, -at.y) * 1.12;
            vec4 seen = face(place, v_face.w, v_goo.z, fract(v_face.x) * 1.25, v_goo.w, floor(v_face.x) / 64.0, v_face.yz, clamp(fine * 0.9, 0.004, 0.1));
            color = mix(color, seen.rgb * (0.78 + 0.22 * sun), seen.a);
        }
    }
    o_color = vec4(min(color, 1.0) * v_color.a, v_color.a);
}"];

const DARK: &str = r"#version 300 es
precision mediump float;
void main() {}";

const COPY_VERTEX: &str = r"#version 300 es
out vec2 v_at;
void main() {
    v_at = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    gl_Position = vec4(v_at * 2.0 - 1.0, 0.0, 1.0);
}";

const COPY: &str = r"#version 300 es
precision mediump float;
in vec2 v_at;
uniform sampler2D u_from;
out vec4 o_color;
void main() { o_color = texture(u_from, v_at); }";

/// Where the scene is drawn before it goes on the canvas, so its edges come out smooth.
struct Sheet {
    size: (i32, i32),
    many: WebGlFramebuffer,
    one: WebGlFramebuffer,
    color: WebGlRenderbuffer,
    depth: WebGlRenderbuffer,
    texture: WebGlTexture,
}

/// Draws solid things with a sun and its shadows. Made only for games that have some.
pub struct Solids {
    program: WebGlProgram,
    dark: WebGlProgram,
    copy: WebGlProgram,
    layout: WebGlVertexArrayObject,
    plain: WebGlVertexArrayObject,
    each: WebGlBuffer,
    /// Where each form's corners start, and how many there are.
    forms: [(i32, i32); 2],
    shadow: (WebGlFramebuffer, WebGlTexture),
    sheet: Option<Sheet>,
}

impl Solids {
    pub fn new(gl: &Gl) -> Result<Self, JsValue> {
        let none = || JsValue::from("WebGL2 has no room for solid things");
        let layout = gl.create_vertex_array().ok_or_else(none)?;
        let plain = gl.create_vertex_array().ok_or_else(none)?;
        let mesh = gl.create_buffer().ok_or_else(none)?;
        let each = gl.create_buffer().ok_or_else(none)?;
        let mut points = Vec::new();
        block(&mut points);
        let blocks = points.len() as i32 / 6;
        can(&mut points);
        let cans = points.len() as i32 / 6 - blocks;
        gl.bind_vertex_array(Some(&layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&mesh));
        gl.buffer_data_with_array_buffer_view(Gl::ARRAY_BUFFER, &js_sys::Float32Array::from(points.as_slice()), Gl::STATIC_DRAW);
        for part in 0..2 {
            gl.enable_vertex_attrib_array(part);
            gl.vertex_attrib_pointer_with_i32(part, 3, Gl::FLOAT, false, 24, part as i32 * 12);
        }
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&each));
        for part in 0..PARTS {
            gl.enable_vertex_attrib_array(part + 2);
            gl.vertex_attrib_divisor(part + 2, 1);
        }
        let texture = gl.create_texture().ok_or_else(none)?;
        gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
        gl.tex_storage_2d(Gl::TEXTURE_2D, 1, Gl::DEPTH_COMPONENT24, SHADOW, SHADOW);
        for (name, value) in [
            (Gl::TEXTURE_MIN_FILTER, Gl::LINEAR),
            (Gl::TEXTURE_MAG_FILTER, Gl::LINEAR),
            (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE),
            (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE),
            (Gl::TEXTURE_COMPARE_MODE, Gl::COMPARE_REF_TO_TEXTURE),
        ] {
            gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
        }
        let frame = gl.create_framebuffer().ok_or_else(none)?;
        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&frame));
        gl.framebuffer_texture_2d(Gl::FRAMEBUFFER, Gl::DEPTH_ATTACHMENT, Gl::TEXTURE_2D, Some(&texture), 0);
        gl.bind_framebuffer(Gl::FRAMEBUFFER, None);
        Ok(Self {
            program: program(gl, VERTEX, &FRAGMENT.concat())?,
            dark: program(gl, VERTEX, DARK)?,
            copy: program(gl, COPY_VERTEX, COPY)?,
            layout,
            plain,
            each,
            forms: [(0, blocks), (blocks, cans)],
            shadow: (frame, texture),
            sheet: None,
        })
    }

    fn sheet(&mut self, gl: &Gl, size: (i32, i32)) -> Result<(), JsValue> {
        if self.sheet.as_ref().is_some_and(|s| s.size == size) {
            return Ok(());
        }
        if let Some(old) = self.sheet.take() {
            gl.delete_framebuffer(Some(&old.many));
            gl.delete_framebuffer(Some(&old.one));
            gl.delete_renderbuffer(Some(&old.color));
            gl.delete_renderbuffer(Some(&old.depth));
            gl.delete_texture(Some(&old.texture));
        }
        let none = || JsValue::from("WebGL2 has no room to draw on");
        let (wide, high) = size;
        let many = gl.create_framebuffer().ok_or_else(none)?;
        let one = gl.create_framebuffer().ok_or_else(none)?;
        let color = gl.create_renderbuffer().ok_or_else(none)?;
        let depth = gl.create_renderbuffer().ok_or_else(none)?;
        let texture = gl.create_texture().ok_or_else(none)?;
        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&many));
        for (buffer, format, place) in [(&color, Gl::RGBA8, Gl::COLOR_ATTACHMENT0), (&depth, Gl::DEPTH_COMPONENT24, Gl::DEPTH_ATTACHMENT)] {
            gl.bind_renderbuffer(Gl::RENDERBUFFER, Some(buffer));
            gl.renderbuffer_storage_multisample(Gl::RENDERBUFFER, 4, format, wide, high);
            gl.framebuffer_renderbuffer(Gl::FRAMEBUFFER, place, Gl::RENDERBUFFER, Some(buffer));
        }
        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&one));
        gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
        gl.tex_storage_2d(Gl::TEXTURE_2D, 1, Gl::RGBA8, wide, high);
        gl.tex_parameteri(Gl::TEXTURE_2D, Gl::TEXTURE_MIN_FILTER, Gl::NEAREST as i32);
        gl.tex_parameteri(Gl::TEXTURE_2D, Gl::TEXTURE_MAG_FILTER, Gl::NEAREST as i32);
        gl.framebuffer_texture_2d(Gl::FRAMEBUFFER, Gl::COLOR_ATTACHMENT0, Gl::TEXTURE_2D, Some(&texture), 0);
        self.sheet = Some(Sheet { size, many, one, color, depth, texture });
        Ok(())
    }

    /// Draws the scene over what's on the canvas, which is `size` pixels.
    pub fn draw(&mut self, gl: &Gl, scene: &Scene, style: Style, paper: [f32; 4], size: (i32, i32), height: f32) -> Result<(), JsValue> {
        self.sheet(gl, size)?;
        let Some(sheet) = &self.sheet else { return Ok(()) };
        // Blocks and balls share a mesh. See-through things go last, over what's behind them.
        let mut groups: [Vec<f32>; 4] = Default::default();
        for s in &scene.solids {
            let group = usize::from(s.form == Form::Can) + if s.color[3] < 0.99 { 2 } else { 0 };
            groups[group].extend([s.at[0], s.at[1], s.at[2], s.form as u32 as f32]);
            groups[group].extend([s.size[0], s.size[1], s.size[2], s.round]);
            groups[group].extend(s.color);
            groups[group].extend([s.turn, s.tilt, s.roll, s.top]);
            // (Lids and mouth share a number: whole 64ths of the lids, with the mouth after the point)
            groups[group].extend(match s.face {
                Some(f) => [s.lean[0], s.lean[1], f.eyes as u32 as f32, f.brow, (f.lids.max(0.0) * 64.0).floor() + (f.mouth / 1.25).clamp(0.0, 0.99), f.look[0], f.look[1], f.curve],
                None => [s.lean[0], s.lean[1], -1.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            });
        }
        let numbers: Vec<f32> = groups.concat();
        gl.bind_vertex_array(Some(&self.layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&self.each));
        gl.buffer_data_with_array_buffer_view(Gl::ARRAY_BUFFER, &js_sys::Float32Array::from(numbers.as_slice()), Gl::DYNAMIC_DRAW);
        let run = |program: &WebGlProgram, groups_drawn: std::ops::Range<usize>| {
            gl.use_program(Some(program));
            let mut first = groups[..groups_drawn.start].iter().map(Vec::len).sum::<usize>();
            for i in groups_drawn {
                let (start, count) = self.forms[i % 2];
                for part in 0..PARTS {
                    gl.vertex_attrib_pointer_with_i32(part + 2, 4, Gl::FLOAT, false, EACH as i32 * 4, (first * 4) as i32 + part as i32 * 16);
                }
                gl.draw_arrays_instanced(Gl::TRIANGLES, start, count, (groups[i].len() / EACH) as i32);
                first += groups[i].len();
            }
        };
        let sun = light();
        let lit = self.sunlight(scene, sun);
        let seen = scene.camera.matrix(height);
        let matrices = |program: &WebGlProgram, seen: &[f32; 16]| {
            gl.use_program(Some(program));
            gl.uniform_matrix4fv_with_f32_array(gl.get_uniform_location(program, "u_seen").as_ref(), false, seen);
            gl.uniform_matrix4fv_with_f32_array(gl.get_uniform_location(program, "u_lit").as_ref(), false, &lit);
        };
        gl.enable(Gl::DEPTH_TEST);
        gl.depth_mask(true);

        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&self.shadow.0));
        gl.viewport(0, 0, SHADOW, SHADOW);
        gl.clear(Gl::DEPTH_BUFFER_BIT);
        matrices(&self.dark, &lit);
        run(&self.dark, 0..2);

        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&sheet.many));
        gl.viewport(0, 0, size.0, size.1);
        gl.clear_color(0.0, 0.0, 0.0, 0.0);
        gl.clear(Gl::COLOR_BUFFER_BIT | Gl::DEPTH_BUFFER_BIT);
        matrices(&self.program, &seen);
        let at = |name: &str| gl.get_uniform_location(&self.program, name);
        gl.active_texture(Gl::TEXTURE0);
        gl.bind_texture(Gl::TEXTURE_2D, Some(&self.shadow.1));
        gl.uniform1i(at("u_shadow").as_ref(), 0);
        gl.uniform1i(at("u_style").as_ref(), style as i32);
        gl.uniform3f(at("u_sun").as_ref(), sun[0], sun[1], sun[2]);
        gl.uniform3f(at("u_paper").as_ref(), paper[0], paper[1], paper[2]);
        let camera = scene.camera;
        let (eye, near) = if camera.angle > 0.0 { (camera.from, 1.0) } else { (camera.axes()[2].map(|v| -v), 0.0) };
        gl.uniform4f(at("u_eye").as_ref(), eye[0], eye[1], eye[2], near);
        run(&self.program, 0..2);
        gl.depth_mask(false);
        run(&self.program, 2..4);
        gl.depth_mask(true);
        gl.disable(Gl::DEPTH_TEST);

        gl.bind_framebuffer(Gl::READ_FRAMEBUFFER, Some(&sheet.many));
        gl.bind_framebuffer(Gl::DRAW_FRAMEBUFFER, Some(&sheet.one));
        gl.blit_framebuffer(0, 0, size.0, size.1, 0, 0, size.0, size.1, Gl::COLOR_BUFFER_BIT, Gl::NEAREST);
        gl.bind_framebuffer(Gl::FRAMEBUFFER, None);
        gl.use_program(Some(&self.copy));
        gl.bind_vertex_array(Some(&self.plain));
        gl.bind_texture(Gl::TEXTURE_2D, Some(&sheet.texture));
        gl.uniform1i(gl.get_uniform_location(&self.copy, "u_from").as_ref(), 0);
        gl.draw_arrays(Gl::TRIANGLE_STRIP, 0, 4);
        Ok(())
    }

    /// The scene as the sun sees it: what's around where the camera looks.
    fn sunlight(&self, scene: &Scene, sun: [f32; 3]) -> [f32; 16] {
        let camera = scene.camera;
        let away: f32 = (0..3).map(|i| (camera.from[i] - camera.to[i]).powi(2)).sum::<f32>().sqrt();
        let reach = if camera.angle > 0.0 { (camera.angle.to_radians() / 2.0).tan() * away * 2.4 } else { camera.wide * 1.5 };
        let far = reach * 2.0;
        let from = std::array::from_fn(|i| camera.to[i] + sun[i] * far);
        // (A camera sees from 0 to 6 times as far as what it looks at, so this one looks further than it needs)
        fabric_engine_web::Camera { from, to: camera.to, angle: 0.0, wide: reach * 2.0 }.matrix(1.0)
    }
}

fn light() -> [f32; 3] {
    let way: [f32; 3] = [-0.45, 0.85, 0.42];
    let long = way.iter().map(|v| v * v).sum::<f32>().sqrt();
    way.map(|v| v / long)
}

fn unit(p: [f32; 3]) -> [f32; 3] {
    let long = p.iter().map(|v| v * v).sum::<f32>().sqrt();
    p.map(|v| v / long)
}

/// Two triangles between four corners, each with its way and its corner.
fn square(out: &mut Vec<f32>, corners: [([f32; 3], [f32; 3]); 4]) {
    for i in [0, 1, 2, 2, 1, 3] {
        out.extend(corners[i].0);
        out.extend(corners[i].1);
    }
}

/// A ball in eight parts, which spread out to the corners of a block, with flat sides between them.
fn block(out: &mut Vec<f32>) {
    // Steps across one side: the first half belongs to one corner, and the rest to the other.
    let steps: Vec<(f32, f32)> = [-1.0, 1.0].iter().flat_map(|&end| (0..=CUTS).map(move |i| (if end < 0.0 { i as f32 / CUTS as f32 - 1.0 } else { i as f32 / CUTS as f32 }, end))).collect();
    for axis in 0..3 {
        for side in [-1.0, 1.0] {
            let point = |a: (f32, f32), b: (f32, f32)| {
                let (mut way, mut corner) = ([0.0; 3], [0.0; 3]);
                (way[axis], corner[axis]) = (side, side);
                let angle = std::f32::consts::FRAC_PI_4;
                (way[(axis + 1) % 3], corner[(axis + 1) % 3]) = ((a.0 * angle).tan(), a.1);
                (way[(axis + 2) % 3], corner[(axis + 2) % 3]) = ((b.0 * angle).tan(), b.1);
                (unit(way), corner)
            };
            for a in steps.windows(2) {
                for b in steps.windows(2) {
                    square(out, [point(a[0], b[0]), point(a[1], b[0]), point(a[0], b[1]), point(a[1], b[1])]);
                }
            }
        }
    }
}

/// A round post with rounded ends.
fn can(out: &mut Vec<f32>) {
    let around = CUTS * 8;
    // From the middle of the bottom, up the side, to the middle of the top: how far out, and which way it faces.
    let mut profile = vec![(0.0, -1.0, 0.0, -1.0)];
    for end in [-1.0f32, 1.0] {
        for i in 0..=CUTS {
            let angle = std::f32::consts::FRAC_PI_2 * (i as f32 / CUTS as f32 - if end < 0.0 { 1.0 } else { 0.0 });
            profile.push((1.0, end, angle.cos(), angle.sin()));
        }
    }
    profile.push((0.0, 1.0, 0.0, 1.0));
    let point = |i: usize, (far, end, out, up): (f32, f32, f32, f32)| {
        let (sin, cos) = (std::f32::consts::TAU * i as f32 / around as f32).sin_cos();
        ([cos * out, up, sin * out], [cos * far, end, sin * far])
    };
    for i in 0..around {
        for part in profile.windows(2) {
            square(out, [point(i, part[0]), point(i + 1, part[0]), point(i, part[1]), point(i + 1, part[1])]);
        }
    }
}
