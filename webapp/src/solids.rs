use crate::ground::Ground;
use crate::skins::Skins;
use crate::paint;
use crate::{renderer::{Program, program}, shaders::FACE};
use fabric_engine_web::dark::{BRIGHTEST, Dark, LIGHTS};
use fabric_engine_web::shade::{DOTS, Shade};
use fabric_engine_web::sea::TINTS;
use fabric_engine_web::{Air, Camera, Form, Look, Scene, Tints};
use std::{collections::HashSet, hash::{BuildHasherDefault, Hasher}, rc::Rc};
use wasm_bindgen::{JsCast, JsValue};
use web_sys::{WebGl2RenderingContext as Gl, WebGlBuffer, WebGlFramebuffer, WebGlRenderbuffer, WebGlTexture, WebGlVertexArrayObject};

/// Numbers sent for each solid: its place, size, color, turns, shape, and face.
const EACH: usize = 24;
/// How many fours of them there are.
const PARTS: u32 = EACH as u32 / 4;
/// How finely curves are cut, for each quarter turn, near and far away.
const FINE: usize = 7;
const COARSE: usize = 3;
/// Which form is the leaves of a tree that's small in the view. It gets every other layer.
const FAR_CROWN: usize = 9;
/// Which form is a planet, a ball cut finely enough for its edge to look round when it fills the view.
const WORLD: usize = 14;
/// Fish and stalks, near and far away.
const FISH: usize = 10;
const STALK: usize = 12;
/// A post with six sides: near, far away, and with sharp edges.
const HEX: usize = 15;
/// A sheet of falling water.
const FALL: usize = 19;
const MESHES: usize = 20;
/// Soft shapes come after the forms, one for each in the scene.
const SHAPES: usize = MESHES;
const SHADOW: i32 = 2048;
/// The most layers grass is drawn in.
pub const SHELLS: u32 = 14;

const VERTEX: &str = r"#version 300 es
layout(location = 0) in vec3 a_way;  // which way the surface faces
layout(location = 1) in vec3 a_corner; // which corner it's part of
layout(location = 2) in vec4 a_at; // its form and look share the last number
layout(location = 3) in vec4 a_size;
layout(location = 4) in vec4 a_color;
layout(location = 5) in vec4 a_turn;
layout(location = 6) in vec4 a_goo; // lean, eyes (or -1 for no face), brow
layout(location = 7) in vec4 a_face; // lids and mouth together, look, curve
uniform mat4 u_seen;
uniform mat4 u_lit;
uniform vec3 u_from; // the camera
uniform vec3 u_right;
uniform vec3 u_ahead;
uniform vec2 u_bend;
uniform float u_time;
uniform float u_small;
uniform float u_shell; // which layer of grass or leaves this is: 0 for the ground, up to 1 for the tips, and -1 to draw it flat
out vec3 v_way;
out vec3 v_place;
out vec4 v_shade;
flat out vec4 v_color;
out vec3 v_from; // the way from a goo's middle, in its own turn
flat out vec4 v_goo;
flat out vec4 v_face;
flat out vec2 v_look; // what it's made of, and how far that has flowed
out vec3 v_grain; // the place on it, for wood the long way first
flat out float v_own; // over 0 when its pattern is its own, for a thing that moves. For a goo, its marks and glow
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
// A place on a waterfall, from how far across (-1 to 1) and along it (0 to 1) it is: it runs to the edge, falls, and spreads out.
// `on` gets how far along that is, and which part: under 0 before the edge, up to 1 falling, and up to 2 on the water below
vec3 falling(vec2 p, out vec2 on) {
    float swell = 1.0 - p.x * p.x * p.x * p.x, half_wide = a_size.x * 0.5, reach = a_goo.x;
    if (p.y < 0.2) {
        float k = p.y / 0.2;
        on = vec2(a_size.z * k, k - 1.0);
        return vec3(p.x * half_wide, a_size.y - 0.07 + 0.14 * swell, a_size.z * (k - 1.0));
    }
    if (p.y < 0.76) {
        float k = (p.y - 0.2) / 0.56;
        on = vec2(a_size.z + a_size.y * k, k);
        float wave = (sin(p.x * 5.0 + a_at.x + u_time * 1.3 - k * 3.0) + sin(p.x * 11.0 - u_time * 0.9)) * 0.035 * k;
        return vec3(p.x * half_wide * (1.0 + 0.14 * k * k), (a_size.y - 0.07) * (1.0 - k * k) + 0.14 * swell * (1.0 - k), reach * k + (0.2 * swell + wave) * smoothstep(0.0, 0.35, k));
    }
    float k = (p.y - 0.76) / 0.24;
    on = vec2(a_size.z + a_size.y + k * 1.4, 1.0 + k);
    return vec3(p.x * half_wide * (1.14 + 0.6 * k), 0.04 + 0.10 * (1.0 - k) * swell, reach + 0.2 * swell + k * half_wide * 0.9);
}
void main() {
    float form = mod(a_at.w, 8.0);
    v_look = vec2(floor(a_at.w / 8.0), a_goo.x);
    v_from = a_way;
    bool goo_like = form > 2.5 && form < 3.5;
    v_goo = goo_like ? a_goo : vec4(form, 0.0, -2.0, a_at.y + a_size.y * 0.5); // (its form and how high its top is, when it's no goo)
    v_face = a_face;
    bool counted = form < 0.5 && a_turn.w > 7.5;
    if (counted) v_goo.y = a_turn.w;
    bool fish = form > 5.5 && form < 6.5, stalk = form > 6.5;
    vec3 half_size = max(a_size.xyz * 0.5, 0.00001);
    float edge = min(a_size.w, min(half_size.x, min(half_size.y, half_size.z)));
    vec3 at, way = a_way;
    bool crown = form > 4.5 && form < 5.5;
    if (crown) { // leaves in clumps, narrower at the top for a pine
        v_from = a_corner;
        at = a_corner * half_size;
        way = a_way / half_size;
        float part = a_corner.y * 0.5 + 0.5;
        at.xz *= mix(1.0, a_turn.w, part);
        way.y += (1.0 - a_turn.w) * length(a_way.xz) * half_size.x / (half_size.y * 2.0) / half_size.x;
        way = normalize(way);
    } else if (form > 0.5 && form < 1.5) { // a ball
        at = a_way * half_size;
        way = a_way / half_size;
    } else if (goo_like) {
        at = goo(a_way) * half_size;
        // (Its shape has no simple slope, so look a little to each side)
        vec3 side = normalize(cross(a_way, abs(a_way.y) > 0.9 ? vec3(1, 0, 0) : vec3(0, 1, 0)));
        vec3 other = cross(a_way, side);
        way = cross(goo(normalize(a_way + side * 0.04)) * half_size - at, goo(normalize(a_way + other * 0.04)) * half_size - at);
        if (dot(way, a_way) < 0.0) way = -way;
    } else if (fish) { // its tail swings after its nose, further the nearer the end
        v_from = a_corner;
        v_goo.y = a_size.y / max(a_size.z, 0.00001);
        v_goo.w = a_turn.w;
        at = a_corner * half_size;
        way = a_way / half_size;
        float back = 0.62 - a_corner.z * 0.5;
        at.x += sin(a_face.y + a_corner.z * 2.1) * half_size.z * 0.24 * back * back;
        way.z += cos(a_face.y + a_corner.z * 2.1) * way.x * 0.5 * back * back;
    } else if (v_look.x > 10.5) {
        vec2 on, no;
        at = falling(a_corner.xy, on);
        v_from = vec3(a_corner.x, on);
        vec2 e = vec2(0.03, 0.0);
        way = cross(falling(a_corner.xy + e.yx, no) - falling(a_corner.xy - e.yx, no), falling(a_corner.xy + e, no) - falling(a_corner.xy - e, no));
        v_goo.y = a_size.x * 0.5;
    } else if (stalk) { // it stands on its place, and bends more the higher it goes
        v_from = a_corner;
        float part = a_corner.y * 0.5 + 0.5;
        at = vec3(a_corner.x * half_size.x, part * a_size.y, a_corner.z * half_size.z);
        at.xz *= mix(1.0, a_turn.w, part);
        at.xz += a_face.xy * part * part * a_size.y;
        at.x += sin(part * 8.0 + a_at.x * 5.0 + a_at.z * 3.0) * part * a_goo.w * half_size.x;
        way = a_way / vec3(half_size.x, a_size.y, half_size.z);
        way.y -= dot(way.xz, a_face.xy) * part * 2.0;
    } else {
        at = a_corner * (half_size - edge) + a_way * edge;
        if (form < 0.5) { // a block, fanned out and rising towards its far end
            float along = at.z / half_size.z;
            way.z += way.y * a_face.y / a_size.z;
            at.y -= along * a_face.y * 0.5;
            // (On the inside of the turn it stops where its two ends meet)
            float most = half_size.z / max(abs(a_face.x), 0.00001);
            if (at.x * a_face.x > 0.0) at.x = clamp(at.x, -most, most);
            at.z -= along * at.x * a_face.x;
            if (counted) v_from = at / half_size;
        }
        if (form > 1.5 && form < 2.5) { // a can, narrower or wider at the top
            float part = at.y / (half_size.y * 2.0) + 0.5;
            at.xz *= mix(1.0, a_turn.w, part);
            if (abs(way.y) < 0.999) way.y += (1.0 - a_turn.w) * half_size.x / (half_size.y * 2.0);
        }
    }
    vec3 size = a_size.xyz;
    // The crown of a tree or a bush in the wind. (Not a hill or an island, which stay put under what stands on them)
    if (v_look.x > 2.5 && v_look.x < 3.5 && (crown || (form > 0.5 && form < 1.5 && half_size.x * u_small < 3.0 && half_size.y > half_size.x * 0.6))) {
        float gust = sin(u_time * 1.1 - a_at.x * 0.7 + a_at.z * 0.5) + 0.4 * sin(u_time * 2.3 - a_at.x * 1.9);
        at.x += half_size.y * 0.05 * gust * (1.0 + at.y / half_size.y);
        at.y += half_size.y * 0.025 * sin(u_time * 1.7 + a_at.x + at.x * 2.0 / half_size.x);
    }
    if (v_look.x > 2.5 && v_look.x < 3.5) {
        // Grass and leaves stand on what they grow from, which lies lower, so the tips are where the surface would be
        float least = min(half_size.x, min(half_size.y, half_size.z));
        if (crown || (form > 0.5 && form < 1.5)) {
            at += normalize(way) * min(least * 0.3, 0.32 / u_small) * (max(u_shell, 0.0) - 0.6);
            v_goo.y = max(half_size.x, half_size.z);
        } else if (u_shell >= 0.0) {
            float tall = min(min(0.26 / u_small, half_size.y), a_goo.w);
            if (at.y > 0.0) at.y += tall * (u_shell - 1.0);
            // (At its edges it hangs over)
            float aside = length(way.xz);
            if (aside > 0.01) at.xz += way.xz / aside * smoothstep(0.0, 0.7, aside / length(way)) * tall * 0.55 * u_shell;
        }
    }
    v_own = goo_like ? a_size.w : v_goo.z < -1.5 && (v_look.x < 2.5 || v_look.x > 7.5) ? a_goo.w : 0.0;
    float laid = v_own - 2048.0; // (Stone in a model has its place there, in eighths)
    v_grain = laid > -0.5 && !goo_like ? at.xyz + floor(mod(vec3(laid, laid / 256.0, laid / 65536.0), 256.0)) / 8.0 : (v_look.x > 1.5 || (size.x >= size.y && size.x >= size.z) ? at.xyz : size.y >= size.z ? at.yzx : at.zxy) + fract((v_own > 0.5 ? vec3(v_own) : a_at.xyz) * vec3(0.37, 0.71, 0.53)) * 17.0;
    mat3 turn = turned(a_turn.xyz);
    v_place = a_at.xyz + turn * at;
    // Swinging in the water or the wind, more the higher it is over what it stands on
    if (!goo_like && a_face.z != 0.0) {
        float high = max(v_place.y - a_face.w, 0.0);
        high *= high / (high + 0.4) * a_face.z;
        v_place.x += high * (sin(u_time * 0.95 - v_place.x * 0.5 + v_place.z * 0.35) + 0.35 * sin(u_time * 2.1 - a_at.x * 1.7 + v_place.y * 1.5));
        v_place.z += high * 0.45 * sin(u_time * 0.75 + v_place.x * 0.4 + a_at.z);
    }
    v_way = turn * way;
    v_color = a_color;
    v_shade = u_lit * vec4(v_place, 1.0);
    float far = max(dot(v_place - u_from, u_ahead), 0.0);
    gl_Position = u_seen * vec4(v_place + (u_right * u_bend.x + vec3(0.0, u_bend.y, 0.0)) * far * far, 1.0);
}";

/// How far the ground of a grassy block or can may sink for its blades to stand on, before what it lies on would show through.
fn room_under(grass: &fabric_engine_web::Solid, floors: &[Floor]) -> f32 {
    let Floor { top, sides: wanted } = Floor::of(grass);
    floors.iter()
        .filter(|floor| floor.top < top && floor.top > top - 0.25)
        // (Only what lies under a good part of it, not a stone that's sunk in it here and there)
        .filter(|floor| floor.sides.iter().zip(wanted).all(|(&(a, b), (c, d))| b.min(d) - a.max(c) > (d - c) * 0.5))
        .map(|floor| (top - floor.top) * 0.85)
        .fold(1.0, f32::min)
}

/// How high the top of something is, and where it begins and ends, across and deep.
struct Floor {
    top: f32,
    sides: [(f32, f32); 2],
}

impl Floor {
    fn of(s: &fabric_engine_web::Solid) -> Self {
        Self { top: s.at[1] + s.size[1] / 2.0, sides: [0, 2].map(|i| (s.at[i] - s.size[i] / 2.0, s.at[i] + s.size[i] / 2.0)) }
    }
}

/// What could lie right under some grass: a lawn can be made of hundreds of squares, and a scene of thousands of things.
fn floors(all: &[fabric_engine_web::Solid]) -> Vec<Floor> {
    let tops = all.iter().filter(|s| s.look == Look::Grass).map(|s| Floor::of(s).top);
    let (low, high) = tops.fold((f32::MAX, f32::MIN), |(low, high), top| (low.min(top), high.max(top)));
    all.iter().filter(|s| s.look != Look::Grass && matches!(s.form, Form::Block | Form::Can)).map(Floor::of).filter(|floor| floor.top < high && floor.top > low - 0.25).collect()
}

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
flat in vec2 v_look;
in vec3 v_grain;
flat in float v_own;
uniform vec4 u_haze; // its color, and 1 when there is some
uniform vec2 u_hazy; // where it starts, and where it hides everything
uniform float u_time;
uniform sampler2D u_noise;
uniform sampler2D u_tufts;
uniform sampler2D u_stones;
uniform sampler2D u_rock;
uniform sampler2D u_boards;
uniform float u_shell;
uniform vec3 u_right;
uniform sampler2D u_behind; // what's drawn so far, when see-through things are drawn
uniform float u_soft; // 1 when there is such a picture
uniform float u_small; // how much finer things are where everything is small
uniform sampler2D u_water;
uniform sampler2DShadow u_shadow;
uniform float u_dim; // 1 to draw everything as if in shadow
uniform vec3 u_sun;
uniform float u_bright; // how bright the sun is
uniform vec4 u_eye; // the camera, or the way to it when w is 0
uniform vec4 u_pools[4]; // clear water: its middle, and half its width and depth
uniform vec4 u_deeps[4]; // its color, and how high its top is
uniform int u_pooled; // how many there are
uniform vec3 u_pits[8]; // round holes in the ground, open also where water would cover them: where, and how wide from the middle
uniform int u_pitted;
bool in_pit() {
    for (int i = 0; i < u_pitted; i++) if (distance(v_place.xz, u_pits[i].xy) < u_pits[i].z) return true;
    return false;
}
uniform vec4 u_sea; // the color of the water all of it is under, and 1 when it is
uniform vec4 u_tank; // the middle of the only water there is, X and Z, and half its width and depth, or 0 when it's everywhere
uniform vec3 u_seas; // how high its top is, how much light is lost on the way down, and how strong the net of light is
uniform sampler2D u_tints; // how much color there is
uniform sampler2D u_lamps; // the light of the lamps on the ground
uniform vec4 u_dark; // what's left of colors away from them, and 1 when it's dark
uniform vec4 u_lamped; // the left and far edges of what that covers, and one over how wide and deep it is
uniform vec2 u_wet; // how much stone shines in their light, and how bright they can be
uniform sampler2D u_digits; // how far each dot is from a digit's edge, 0 to 9 side by side
uniform sampler2D u_shades; // how far each dot of two walls is from the edge of its shadow and its outline, 0.5 at the edge
uniform int u_beams; // how many walls have lamplight on them
uniform vec4 u_beam_at[2]; // the middle of each, and how wide it is
uniform vec4 u_beam_way[2]; // the way to its right and its front, across the ground
uniform vec4 u_beam_light[2]; // the light's color, and how far it reaches
uniform vec4 u_beam_ink[2]; // what fills the shadow
uniform vec4 u_beam_line[2]; // the outline's color
uniform vec2 u_beam_edge[2]; // how soft the shadow's edge is, and how thick the outline
uniform vec4 u_tinted; // the left and far edges of what that covers, one over how wide it is, and 1 when there is one
uniform vec3 u_gray;
out vec4 o_color;
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
// (From a picture made once, since a phone is slow to work it out for every dot)
float noise(vec2 p) { return texture(u_noise, p / 64.0).r; }
float rough(vec2 at) { return noise(at * 1.7) * 0.5 + noise(at * 4.9) * 0.3 + noise(at * 13.0) * 0.2; }
// The net of light that waves throw, at a place on what's under them
float net(vec2 at, float run) {
    vec2 bent = at + (texture(u_water, at * 0.11 + vec2(u_time * 0.011, -run * 0.35)).gb - 0.5) * 0.9;
    return min(texture(u_water, bent * 0.23 + vec2(u_time * 0.013, -run * 0.6)).r, texture(u_water, vec2(bent.y, -bent.x) * 0.31 + vec2(run * 0.5 + 0.4, u_time * 0.017)).r);
}
// Where this is seen to be. What's under water wavers.
vec3 place;
// Tips the way a surface faces by a slope from a picture laid on it at `at`, however the surface is turned.
vec3 tipped(vec3 way, vec2 at, vec2 slope) {
    vec3 right = dFdx(v_place), up = dFdy(v_place), a = cross(up, way), b = cross(way, right);
    vec2 over = dFdx(at), under = dFdy(at);
    vec3 across = a * over.x + b * under.x, along = a * over.y + b * under.y;
    return normalize(way - (across * slope.x + along * slope.y) * inversesqrt(max(max(dot(across, across), dot(along, along)), 1e-20)));
}
// The numbers on the sides of a block, each over one, two, or three bars for the groups it's in
vec3 counted(vec3 color) {
    float packed = v_goo.y - 8.0, cracked = mod(packed, 2.0);
    packed = floor(packed / 2.0);
    vec3 far = abs(v_from);
    bool x = far.x > far.y && far.x > far.z, y = !x && far.y > far.z;
    float side = x ? floor(packed / 4356.0) : y ? mod(floor(packed / 66.0), 66.0) : mod(packed, 66.0);
    vec2 at = x ? vec2(-v_from.z * sign(v_from.x), v_from.y) : y ? vec2(v_from.x, -v_from.z * sign(v_from.y)) : vec2(v_from.x * sign(v_from.z), v_from.y);
    float number = floor(side / 6.0) - 1.0, groups = floor(mod(side, 6.0) / 2.0) + 1.0, faint = mod(side, 2.0);
    vec2 across = dFdx(at), down = dFdy(at);
    float fine = max(length(vec2(across.x, down.x)), length(vec2(across.y, down.y)));
    if (cracked > 0.5) {
        vec2 lie = at * 1.3 + fract(v_goo.y * 0.37) * 9.0;
        float split = abs(noise(lie * 2.0) - 0.5) + 0.35 * abs(noise(lie * 5.0 + 9.0) - 0.5);
        color *= mix(0.3, 1.0, smoothstep(0.03, 0.07 + fine * 0.3, split));
    }
    // (Beside an edge, the next dot is on another side, and tells nothing of how fine this one is)
    if (number < -0.5 || fine > 0.4 || max(abs(at.x), abs(at.y)) > 0.93) return color;
    // (Whichever way the block lies, its numbers are turned to be read)
    if (abs(down.x) > abs(down.y)) at = down.x > 0.0 ? vec2(-at.y, at.x) : vec2(at.y, -at.x);
    else if (down.y < 0.0) at = -at;
    vec2 on = vec2(at.x / 1.28, (at.y - (groups > 1.5 ? 0.16 : 0.0)) / 1.6) + 0.5;
    float ink = 0.0;
    if (all(lessThan(abs(on - 0.5), vec2(0.5)))) ink = smoothstep(0.5 - fine * 1.2, 0.5 + fine * 1.2, texture(u_digits, vec2((number + clamp(on.x, 0.02, 0.98)) / 10.0, 1.0 - on.y)).r);
    if (groups > 1.5) {
        bool two = groups < 2.5;
        float where = two ? abs(abs(at.x) - 0.32) - 0.21 : min(abs(at.x), abs(abs(at.x) - 0.42)) - 0.13;
        ink = max(ink, smoothstep(fine, -fine, max(where, abs(at.y + 0.68) - 0.085)));
    }
    float light = dot(color, vec3(0.3, 0.59, 0.11));
    return mix(color, light > 0.42 ? color * 0.14 + vec3(0.02, 0.0, 0.06) : vec3(1.0, 0.98, 0.94), ink * (faint > 0.5 ? 0.2 : 1.0));
}
// What it's made of, drawn on its color. It also tips the way the surface faces, so light picks out its grain and joints.
vec3 made_of(vec3 color, inout vec3 way, vec3 eye) {
    vec3 side = abs(way), spot = place;
    // (Its own pattern turns with it, so which side this is has to as well)
    if (v_look.x > 7.5 || (v_own > 0.5 && v_look.x > 1.5)) {
        spot = v_grain;
        side = v_goo.x > 0.5 && v_goo.x < 1.5 ? abs(normalize(v_from)) : abs(normalize(cross(dFdx(v_grain), dFdy(v_grain)) + 1e-12));
    }
#ifdef LAND
    bool top = true, across = false;
#else
    bool top = side.y > side.x && side.y > side.z, across = side.x > side.z;
#endif
    vec2 tip = vec2(0.0), at = top ? spot.xz : across ? spot.zy : spot.xy;
    const vec2 STEP = vec2(0.03, 0.0);
    if (v_look.x > 8.5) { // sand, with ripples that wander, and grit in it
        vec2 bent = at + (vec2(noise(at * 0.5), noise(at * 0.5 + 21.0)) - 0.5) * 2.4;
        float wave = bent.y * 7.0 + bent.x * 1.6, fade = smoothstep(0.55, 0.1, fwidth(wave) * 0.3) * (0.35 + 0.65 * smoothstep(0.3, 0.6, noise(at * 0.33 + 5.0)));
        float grit = noise(at * 31.0) * 0.5 + noise(at * 67.0) * 0.5, crest = sin(wave) + 0.3 * sin(wave * 2.0 + 0.8);
        tip = vec2(0.2, 1.0) * cos(wave) * 0.42 * fade + (grit - 0.5) * 0.16;
        way = normalize(way - (top ? vec3(tip.x, 0.0, tip.y) : vec3(0.0, tip.y, 0.0)));
        return color * (0.86 + 0.24 * rough(at * 0.4)) * (1.0 + 0.16 * crest * fade) * (0.93 + 0.14 * grit);
    }
    if (v_look.x > 6.5 && v_look.x < 7.5) { // a road, with fine grit in it
        float grit = noise(at * 46.0) * 0.6 + noise(at * 97.0) * 0.4;
        float near = smoothstep(0.03, 0.008, fwidth(at.x) + fwidth(at.y));
        way = normalize(way + vec3(grit - 0.5, 0.0, 0.5 - grit) * 0.4 * near);
        return color * (0.84 + 0.26 * rough(at * 0.7)) * mix(1.0, 0.72 + 0.56 * grit, near);
    }
    if (v_look.x < 1.5) { // boards of wood, with their grain the long way
        vec2 long_way = vec2(v_grain.x * 0.30, (v_grain.y + v_grain.z) * 0.72);
        vec4 grain = texture(u_boards, long_way);
        way = tipped(way, long_way, (grain.rg - 0.5) * 1.5);
        return color * mix(vec3(0.46, 0.40, 0.38), vec3(1.16, 1.14, 1.08), smoothstep(0.1, 0.85, grain.b)) * (0.35 + 0.8 * grain.a) * (0.92 + 0.16 * noise(v_grain.xy * 0.7));
    }
    if (v_look.x < 2.5 || v_look.x > 7.5) {
        if (v_goo.x < 0.5 && v_look.x < 2.5) { // cut stones, laid in rows
            vec2 lie = at / vec2(2.1, 2.08);
            vec4 stone = texture(u_stones, lie);
            way = tipped(way, lie, (stone.rg - 0.5) * 2.1);
            // (The same eight stones come around again, so each has a tone of its own)
            vec2 cell = vec2(at.x / 1.05, floor(at.y / 0.52));
            float own = hash(vec2(floor(cell.x + 0.5 * mod(cell.y, 2.0)), cell.y)) - 0.5;
            color *= (0.34 + 0.92 * stone.b + 0.14 * own) * (0.30 + 0.86 * stone.a);
            return color * mix(vec3(0.90, 0.92, 1.05), vec3(1.07, 1.04, 0.96), stone.b);
        }
        // Rock, from three sides at once, so it has no seams
        vec3 part = side * side * side * side;
        part /= part.x + part.y + part.z;
        // (Pieces of rock that move keep the same face, and no two next to each other are alike)
        vec3 lie = spot * 0.42;
        vec4 x = texture(u_rock, lie.zy), y = texture(u_rock, lie.xz), z = texture(u_rock, lie.xy);
        vec4 rock = x * part.x + y * part.y + z * part.z;
        x.rg -= 0.5; y.rg -= 0.5; z.rg -= 0.5;
        way = normalize(way - (vec3(0.0, x.g, x.r) * part.x + vec3(y.r, 0.0, y.g) * part.y + vec3(z.rg, 0.0) * part.z) * 1.9);
        color *= (0.42 + 0.95 * rock.b) * (0.34 + 0.82 * rock.a);
        return color * mix(vec3(0.90, 0.92, 1.06), vec3(1.07, 1.04, 0.95), rock.b);
    } else if (v_look.x < 3.5) { // grass and leaves, in layers, each with only the blades that reach it
        bool crown = v_goo.x > 4.5, ball = crown || (v_goo.x > 0.5 && v_goo.x < 1.5), leaves = crown || (ball && v_goo.y * u_small < 3.0);
        // (Wind bends it in gusts that run over the ground)
        float gust = noise(v_place.xz * 0.45 + vec2(-u_time * 0.5, u_time * 0.18));
        vec2 lie = at * u_small;
        if (ball) {
            // Round things are seen from whichever side a leaf grows on
            vec3 from = v_from * v_goo.y, out_way = abs(v_from);
            lie = out_way.y > out_way.x && out_way.y > out_way.z ? from.xz : out_way.x > out_way.z ? from.zy + 3.7 : from.xy + 7.9;
            lie *= leaves ? 1.5 / clamp(v_goo.y, 0.25, 1.2) : 0.8 * u_small;
        }
        // (From the place, not from `lie`, which jumps where a side meets the top)
        float fine = ball ? dot(fwidth(v_from), vec3(0.8)) * v_goo.y * (leaves ? 1.5 / clamp(v_goo.y, 0.25, 1.2) : 0.8 * u_small) : dot(fwidth(v_place), vec3(0.8)) * u_small / (top ? 1.0 : max(eye.y, 0.08));
        float away = u_shell < 0.0 ? 1.0 : smoothstep(0.09, 0.26, fine), high = max(u_shell, 0.0);
        vec2 lean = vec2(0.10 + 0.10 * sin(u_time * 1.6 - at.x * 1.4 + at.y * 0.6) * gust + gust * 0.12, 0.05) + (vec2(noise(lie * 1.3), noise(lie * 1.3 + 31.0)) - 0.5) * 0.4;
        vec2 root = lie - lean * high * high * (leaves ? 0.2 : 0.6);
        float wide = leaves ? 0.36 : 0.31;
        vec4 field = texture(u_tufts, root * wide);
        vec2 blade = leaves ? field.ba : field.rg;
        float patches = noise(lie * 0.55) * 0.55 + noise(lie * 0.21 + 9.0) * 0.45;
        // (In clumps, some higher than others)
        float clump = leaves ? 0.72 + 0.5 * patches : 0.62 + 0.34 * patches + 0.36 * smoothstep(0.2, 0.8, noise(lie * 2.3 + 5.0));
        // (Down a side, only a ragged fringe that hangs from the top)
        if (!ball && !top) clump *= 1.0 - smoothstep(0.3, 1.0, (v_goo.w - v_place.y) * u_small / (0.30 + 0.45 * noise(lie * 3.1)));
        blade.x *= clump;
        if (high > 0.0 && (blade.x < high || high > 1.02 - away)) discard;
        // Dark and cool where it grows, warm and bright at the tips, and brighter on the side of each blade that faces the sun
        vec2 sunward = (ball ? vec2(-0.5, 0.8) : vec2(-0.7, 0.65)) * 0.02;
        vec4 beside = texture(u_tufts, (root + sunward) * wide);
        float slope = clamp((blade.x - (leaves ? beside.b : beside.r) * clump) * 2.2, -1.0, 1.0);
        // (Too far off to tell blades apart, it's drawn flat, with coarser tufts)
        float coarse = away > 0.0 ? texture(u_tufts, lie * wide * 0.33).r : 0.0;
        float lit = mix(high > 0.0 ? high : blade.x * 0.25, 0.42 + 0.55 * coarse, away);
        if (!ball && !top && u_shell >= 0.0) lit = max(lit, 0.34 + 0.2 * noise(lie * 6.0));
        // (Strong greens and yellows are calmed a little, or a lawn is louder than what stands on it)
        color = mix(vec3(dot(color, vec3(0.3, 0.59, 0.11))), color, 0.89) * 0.96;
        vec3 low = color * (leaves ? vec3(0.30, 0.46, 0.44) : mix(vec3(0.34, 0.50, 0.46), vec3(0.24, 0.39, 0.38), ball ? 0.0 : clamp(u_small - 1.0, 0.0, 1.0))), tips = min(color * vec3(1.15, 1.15, 0.98) + vec3(0.05, 0.06, 0.03), 1.0);
        color = mix(low, tips, smoothstep(0.0, leaves ? 0.85 : 0.74, lit)) * (1.0 + 0.24 * slope * (1.0 - away));
        color *= mix(vec3(0.80, 0.90, 0.86), vec3(1.10, 1.04, 0.94), smoothstep(0.25, 0.75, patches + (blade.y - 0.5) * 0.7 * (1.0 - away)));
        color *= 0.95 + 0.14 * smoothstep(0.5, 0.8, gust);
        // (Less light gets in between the clumps of a tree, and under it)
        if (crown) color *= mix(vec3(0.42, 0.52, 0.56), vec3(1.10, 1.08, 1.0), smoothstep(0.66, 0.96, length(v_from))) * mix(0.72, 1.06, smoothstep(-0.8, 0.5, v_from.y));
        return color;
    } else if (side.y > 0.6) { // still water: you see down through it to a bed of rock, with a net of light moving over it
        float run = v_look.y + u_time * 0.05;
        vec4 swell = texture(u_water, at * 0.11 + vec2(u_time * 0.011, -run * 0.35));
        vec4 one = texture(u_water, (at + (swell.gb - 0.5) * 0.9) * 0.23 + vec2(u_time * 0.013, -run * 0.6));
        vec2 slope = (swell.gb - 0.5) * 0.5 + (one.gb - 0.5) * 0.45;
        tip = slope * 0.7;
        // (The bed isn't there, so it's looked up where the eye would meet it, bent by the waves)
        float deep = 0.55 + 0.9 * smoothstep(0.25, 0.75, noise(at * 0.35 + 4.0));
        vec2 bed = at - eye.xz / max(eye.y, 0.35) * deep * 0.75 + slope * 0.35;
        vec4 rock = texture(u_rock, bed * 0.27);
        float light = smoothstep(0.24, 0.62, net(bed, run));
        vec3 below = mix(vec3(0.62, 0.60, 0.52), color, 0.35) * (0.35 + 0.95 * rock.b) * (0.4 + 0.7 * rock.a) * (0.85 + 0.9 * light);
        float seen = exp(-deep * (0.75 + 0.5 / max(eye.y, 0.35)));
        color = mix(color * mix(vec3(0.85, 1.05, 1.05), vec3(0.42, 0.66, 0.86), smoothstep(0.6, 1.4, deep)), below, seen);
        color += vec3(0.10, 0.15, 0.14) * light * (1.0 - seen) + vec3(0.05, 0.07, 0.07) * (swell.a - 0.5);
    } else { // falling water, in streaks
        at = vec2(across ? v_place.z : v_place.x, -v_place.y);
        at.x += 0.05 * sin(u_time * 0.8 + at.y * 1.7);
        float run = v_look.y + u_time * 0.3;
        float slow = noise(vec2(at.x * 5.0, at.y * 0.7 - run)), fast = noise(vec2(at.x * 13.0, at.y * 1.6 - run * 2.2));
        tip = vec2(noise(vec2(at.x * 5.0 + 0.3, at.y * 0.7 - run)) - slow, 0.0) * 0.8;
        float ripple = slow * 0.55 + fast * 0.45;
        color = mix(color * vec3(0.6, 0.78, 0.9), color * 1.12 + 0.05, smoothstep(0.25, 0.7, ripple));
        color = mix(color, vec3(0.93, 0.99, 1.0), 0.6 * smoothstep(0.62, 0.8, ripple));
    }
    way = normalize(way - (top ? vec3(tip.x, 0.0, tip.y) : across ? vec3(0.0, tip.y, tip.x) : vec3(tip, 0.0)));
    return color;
}
// How much of a goo's marks there is at a place on it, which leaves its face clear.
float marks(float kind, vec3 from) {
    float soft = 0.03 + dot(fwidth(from), vec3(0.6)), clear = 1.0 - smoothstep(0.62, 0.86, dot(from, vec3(0.0, 0.287, 0.958)));
    if (kind < 1.5 || (kind > 3.5 && kind < 4.5)) { // spots, or many small ones
        float many = kind < 1.5 ? 2.3 : 4.7;
        vec3 at = from * many + 0.37, cell = floor(at);
        float most = 0.0;
        for (int i = 0; i < 8; i++) {
            vec3 c = cell + vec3(i & 1, i >> 1 & 1, i >> 2) ;
            float own = hash(c.xy * 1.7 + c.z * 5.3 + 11.0);
            float wide = (kind < 1.5 ? 0.38 : 0.26) + 0.14 * own;
            most = max(most, smoothstep(wide, wide - soft * many, length(at - c - (own - 0.5) * 0.3)));
        }
        return most * clear;
    }
    if (kind < 2.5) return smoothstep(-soft * 6.0, soft * 6.0, sin(from.y * 11.0 + 0.5 * sin(atan(from.x, from.z) * 4.0)) - 0.15) * clear; // stripes
    if (kind < 3.5) return smoothstep(0.62, 0.62 - soft * 1.5, length(vec2(from.x, from.y + 0.52))) * step(0.0, from.z); // a belly
    if (kind < 5.5) return smoothstep(soft, -soft, from.y + 0.12 + 0.09 * sin(atan(from.x, from.z) * 6.0)); // dipped in it
    if (kind < 6.5) return smoothstep(-soft * 5.0, soft * 5.0, sin(atan(from.x, from.z) * 3.0 + from.y * 6.0) - 0.1) * clear * smoothstep(1.0, 0.9, abs(from.y)); // a swirl
    return smoothstep(0.52, 0.52 + soft, noise(from.xy * 2.3 + from.zz * vec2(1.9, -1.3) + 20.0)) * clear; // patches
}
// A place on a ball, seen from three sides at once so it has no seams
float over(vec3 d, float fine, float own) { // (`fine` is how many patches there are across it)
    vec3 part = d * d * d * d;
    part /= part.x + part.y + part.z;
    vec3 at = d * fine;
    return dot(part, vec3(noise(at.yz + own), noise(at.zx + own + 17.3), noise(at.xy + own + 31.7)));
}
// A world from space: its seas, land, ice, clouds, and the lights of its night side
vec4 planet(vec3 way, vec3 eye) {
    float day = smoothstep(-0.14, 0.34, dot(way, u_sun)) * mix(0.55, 1.0, u_bright), facing = max(dot(way, eye), 0.0);
    if (v_color.a < 0.99) { // the glow of its air, brightest just past its edge
        float much = smoothstep(0.0, 0.27, facing) * (0.10 + 0.72 * smoothstep(0.62, 0.22, facing)) * (0.16 + 0.84 * day);
        return vec4(mix(v_color.rgb, vec3(1.0), 0.25 * much) * much, much);
    }
    float own = v_own, kind = floor(v_face.y), cover = v_face.y - kind, close = max(floor(kind / 4.0), 1.0);
    bool bands = mod(kind, 2.0) > 0.5, lights = mod(floor(kind / 2.0), 2.0) > 0.5;
    vec3 d = normalize(v_from), sea = v_color.rgb, land = vec3(floor(v_look.y / 65536.0), mod(floor(v_look.y / 256.0), 256.0), mod(v_look.y, 256.0)) / 255.0;
    vec3 color;
    float ground = 0.0, wet = 0.0;
    if (bands) {
        float curl = over(d, 3.1 * close, own) - 0.5, fine = over(vec3(d.x, d.y * 5.0, d.z) * 0.45, 9.0 * close, own) - 0.5;
        float band = sin(d.y * 13.0 * close + curl * 4.2 + own) * 0.5 + 0.5, thin = sin(d.y * 37.0 * close + curl * 7.0 + fine * 5.0) * 0.5 + 0.5;
        color = mix(sea, land, smoothstep(0.15, 0.85, band * 0.72 + thin * 0.28));
        color *= 0.82 + 0.5 * fine + 0.22 * thin;
        color = mix(color, vec3(1.0), 0.5 * smoothstep(0.62, 0.8, band * 0.5 + fine + 0.25));
    } else {
        float fine = over(d, 31.0 * close, own), mid = over(d, 13.0 * close, own);
        float high = over(d, 2.7 * close, own) * 0.5 + over(d, 6.1 * close, own) * 0.27 + mid * 0.15 + fine * 0.08;
        ground = smoothstep(0.497, 0.512, high);
        wet = 1.0 - ground;
        vec3 shallow = mix(sea, vec3(0.55, 0.95, 0.95), 0.42);
        vec3 water = mix(sea * 0.62, shallow, smoothstep(0.40, 0.505, high));
        vec3 hills = mix(land * vec3(1.15, 1.08, 0.86), land * vec3(0.52, 0.62, 0.62), smoothstep(0.52, 0.66, high + (mid - 0.5) * 0.16)) * (0.78 + 0.46 * fine);
        color = mix(water, hills, ground);
        float ice = smoothstep(0.86, 0.90, abs(d.y) + (mid - 0.5) * 0.22);
        color = mix(color, vec3(0.93, 0.97, 1.0), ice);
        wet *= 1.0 - ice;
    }
    vec3 skin = color;
    // Clouds drift over it, a little faster than it turns, with their shadow under them
    float a = u_time * 0.004;
    vec3 c = vec3(d.x * cos(a) - d.z * sin(a), d.y, d.x * sin(a) + d.z * cos(a));
    vec3 bent = c + (over(c, 4.0 * close, own + 5.0) - 0.5) * 0.35 / close;
    float cloud = over(vec3(bent.x, bent.y * 1.7, bent.z), 4.3 * close, own + 9.0) * 0.55 + over(bent, 11.0 * close, own + 3.0) * 0.28 + over(c, 27.0 * close, own) * 0.17;
    cloud = smoothstep(0.62 - cover * 0.20, 0.74 - cover * 0.20, cloud) * step(0.01, cover);
    color = mix(color * (1.0 - 0.35 * cloud), vec3(0.97, 0.98, 1.0), cloud * 0.9);
    vec3 back = reflect(-eye, way);
    float glint = pow(max(dot(back, u_sun), 0.0), 24.0) * wet * (1.0 - cloud);
    vec3 lit = color * (0.10 + 1.02 * day) + vec3(1.0, 0.86, 0.6) * glint * 0.55 * day;
    // (The line between day and night is warm)
    lit *= mix(vec3(1.0), vec3(1.25, 0.86, 0.66), smoothstep(0.0, 0.35, day) * smoothstep(0.8, 0.35, day) * 0.8);
    if (lights) {
        float town = smoothstep(0.55, 0.72, over(d, 47.0 * close, own + 2.0)) * smoothstep(0.45, 0.62, over(d, 9.0 * close, own + 7.0)) * (bands ? 0.0 : ground);
        lit += vec3(1.0, 0.74, 0.36) * town * (1.0 - smoothstep(0.05, 0.4, day)) * (1.0 - cloud * 0.8) * 1.1;
    }
    float rim = pow(1.0 - facing, 2.6);
    lit += mix(sea, vec3(0.66, 0.86, 1.0), 0.6) * rim * (0.12 + 0.75 * day) * 0.8;
    return vec4(min(lit, 1.0), 1.0);
}
float lit_by_sun() {
    if (u_dim > 0.5) return 0.0;
    vec3 at = v_shade.xyz * 0.5 + 0.5;
    if (any(greaterThan(abs(at - 0.5), vec3(0.499)))) return 1.0;
    float sum = 0.0;
    if (u_shell > 0.0) { // (Blades hide how smooth its edge is, so four looks do)
        for (int i = 0; i < 4; i++) sum += texture(u_shadow, vec3(at.xy + (vec2(i & 1, i >> 1) - 0.5) * 2.6 / 2048.0, at.z - 0.002));
        return sum / 4.0;
    }
    // (Its corners first. Most places are all in the sun or all in the shade, and need no more looks)
    for (int i = 0; i < 4; i++) sum += textureLod(u_shadow, vec3(at.xy + (vec2(i & 1, i >> 1) * 2.0 - 1.0) * 1.7 / 2048.0, at.z - 0.002), 0.0);
    if (sum <= 0.0 || sum >= 4.0) return sum / 4.0;
    for (int i = -1; i <= 1; i++) sum += textureLod(u_shadow, vec3(at.xy + vec2(i, 0) * 1.7 / 2048.0, at.z - 0.002), 0.0);
    for (int i = -1; i <= 1; i += 2) sum += textureLod(u_shadow, vec3(at.xy + vec2(0, i) * 1.7 / 2048.0, at.z - 0.002), 0.0);
    return sum / 9.0;
}
// Water that falls: in streaks, white where it breaks, thin at its edges, and in rings of foam where it lands
vec4 fallen(vec3 way) {
    float along = v_from.y, part = v_from.z, run = v_look.y * 1.5, m = v_from.x * v_goo.y;
    float down = clamp(part, 0.0, 1.0), after = clamp(part - 1.0, 0.0, 1.0), aside = abs(v_from.x);
    m += 0.06 * sin(along * 1.7 + u_time * 0.8);
    float slow = noise(vec2(m * 3.6 + 3.0, along * 0.55 - run)), fast = noise(vec2(m * 9.5, along * 1.1 - run * 1.9));
    float ripple = slow * 0.55 + fast * 0.45;
    vec3 color = mix(v_color.rgb * vec3(0.50, 0.74, 0.90), v_color.rgb * 1.08 + 0.05, smoothstep(0.28, 0.66, ripple + 0.12 * down));
    // (It breaks up more the farther it has fallen)
    float white = 0.75 * smoothstep(0.60, 0.74, ripple + 0.20 * down) + 0.35 * smoothstep(0.10, 0.0, abs(part - 0.07)) * smoothstep(0.3, 0.6, slow) + 0.75 * smoothstep(0.72, 1.0, part);
    color = mix(color, vec3(0.95, 0.99, 1.0), clamp(white, 0.0, 1.0));
    float ragged = (noise(vec2(along * 1.6 - run * 1.3, sign(v_from.x) * 7.0 + 20.0)) - 0.5) * 0.34 * smoothstep(-0.1, 0.4, part);
    float solid = smoothstep(1.0, 0.80, aside + ragged) * mix(0.80, 0.94, down);
    solid *= mix(smoothstep(-1.0, -0.6, part), 1.0, step(0.0, part));
    if (part > 1.0) {
        float from = length(vec2(v_from.x * 0.75, after)), rings = noise(vec2(v_from.x * v_goo.y * 2.2, after * 3.2 - run * 0.35) + 9.0) * 0.6 + noise(vec2(m * 6.0, after * 7.0 - run * 0.5)) * 0.4;
        solid = smoothstep(0.42, 0.62, rings + 0.62 * (1.0 - from)) * smoothstep(1.0, 0.6, from) * 0.9;
        color = vec3(0.95, 0.99, 1.0);
    }
    float sun = max(dot(way, u_sun), 0.0) * mix(0.5, 1.0, lit_by_sun()) * u_bright;
    color *= 0.70 + 0.34 * sun;
    if (u_dark.a > 0.5) color *= min(u_dark.rgb * 1.15 + texture(u_lamps, (v_place.xz - u_lamped.xy) * u_lamped.zw).rgb * u_wet.y, vec3(1.3));
    return vec4(min(color, 1.0), 1.0) * clamp(solid, 0.0, 1.0);
}
",
FACE,
r"
void main() {
    bool goo = v_goo.z > -1.5;
    float fine = fwidth(v_from.y);
    vec3 way = normalize(v_way);
    vec3 eye = normalize(u_eye.w > 0.5 ? u_eye.xyz - v_place : u_eye.xyz);
    // (See-through things show only their near side, so what's inside them doesn't)
    if (v_color.a < 0.99 && dot(way, eye) < 0.0) discard;
    if (v_look.x > 10.5) { o_color = fallen(way); return; }
    if (v_look.x > 9.5) { o_color = planet(way, eye); return; }
    if (v_look.x > 3.5 && v_look.x < 4.5 && in_pit()) discard;
    float solid = v_color.a;
    vec3 color = v_color.rgb;
    place = v_place;
    // What's in a pool, seen through its water
    int pool = -1;
    bool clear = v_look.x > 3.5 && v_look.x < 4.5 && v_color.a < 0.99;
    for (int i = 0; i < u_pooled; i++) {
        vec2 off = abs(v_place.xz - u_pools[i].xy) - u_pools[i].zw;
        if (max(off.x, off.y) < 0.02 && v_place.y < u_deeps[i].a + 0.001) pool = i;
    }
    if (clear) {
        // The top of the water: nearly nothing, but for the sky in it, the glint of the sun, and foam where it meets its sides
        if (way.y < 0.6) discard;
        vec4 swell = texture(u_water, v_place.xz * 0.13 + vec2(u_time * 0.013, -u_time * 0.02)), small = texture(u_water, v_place.zx * 0.37 + vec2(-u_time * 0.02, u_time * 0.025));
        vec2 slope = (swell.gb - 0.5) * 0.55 + (small.gb - 0.5) * 0.4;
        way = normalize(vec3(-slope.x, 1.0, -slope.y));
        vec3 back = reflect(-eye, way);
        float bare = 1.0 - max(dot(way, eye), 0.0);
        float sky = 0.05 + 0.75 * bare * bare * bare + 0.30 * smoothstep(0.02, 0.26, slope.x * 0.5 - slope.y);
        float glint = smoothstep(0.90, 0.985, dot(back, normalize(u_sun + vec3(0.1, 0.0, 0.25)))) * lit_by_sun() * min(u_bright * 1.2, 1.0);
        float shore = 1.0;
        for (int i = 0; i < u_pooled; i++) {
            vec2 off = u_pools[i].zw - abs(v_place.xz - u_pools[i].xy);
            if (abs(u_deeps[i].a - v_place.y) < 0.01 && min(off.x, off.y) > -0.02) shore = min(off.x, off.y);
        }
        float foam = smoothstep(0.085, 0.02, shore + (small.a - 0.5) * 0.09) * 0.55;
        solid = clamp(sky + glint * 0.8 + foam, 0.0, 0.95);
        o_color = vec4(mix(mix(v_color.rgb, vec3(0.78, 0.92, 1.0), 0.75), vec3(1.0), clamp(glint + foam, 0.0, 1.0)) * solid, solid);
        return;
    }
    float under = pool < 0 ? 0.0 : u_deeps[pool].a - v_place.y;
    if (pool >= 0) place.xz += (texture(u_water, v_place.xz * 0.16 + vec2(u_time * 0.02, -u_time * 0.03)).gb - 0.5) * min(under, 0.5) * 0.5;
    bool jelly = goo || (v_look.x > 4.5 && v_look.x < 5.5);
    if (v_look.x > 6.5 || (v_look.x > 0.5 && v_look.x < 4.5)) color = made_of(color, way, eye);
    // (After that, since most dots of grass's layers have gone by now)
    float shadow = lit_by_sun();
    if (v_goo.y > 7.5 && v_goo.x < 0.5 && v_goo.z < -1.5) color = counted(color);
    float glows = 0.0;
    if (goo && v_own > 0.5) { // what's on its skin
        float kind = mod(v_own, 8.0), rest = floor(v_own / 8.0), ink = floor(rest / 4.0);
        glows = mod(rest, 4.0) / 3.0;
        if (kind > 0.5) {
            float much = marks(kind, normalize(v_from));
            color = mix(color, vec3(mod(ink, 64.0), mod(floor(ink / 64.0), 64.0), floor(ink / 4096.0)) / 63.0, much);
            solid = mix(solid, 1.0, much * 0.6);
        }
    }
#ifdef SHAPE
    if (v_paint.z > 0.5) {
        vec4 drawn = texture(u_drawings, v_paint.xy);
        color *= drawn.rgb;
        solid = mix(solid, 1.0, drawn.a);
    }
#endif
    vec3 skin = color;
    bool fish = v_goo.z < -1.5 && v_goo.x > 5.5 && v_goo.x < 6.5;
    if (fish) {
        // Its pattern, its fins with their rays, and a paler belly
        vec3 q = v_from, mark = vec3(floor(v_face.x / 65536.0), floor(mod(v_face.x, 65536.0) / 256.0), mod(v_face.x, 256.0)) / 255.0;
        float has = v_goo.w < 0.5 ? 0.0 : v_goo.w < 1.5 ? smoothstep(0.26, 0.20, abs(fract(q.z * 1.45 + 0.15) - 0.5)) : v_goo.w < 2.5 ? smoothstep(0.30, 0.24, length(fract(vec2(q.z * 3.0, q.y * 1.7 + 0.5 * floor(q.z * 3.0))) - 0.5)) : v_goo.w < 3.5 ? smoothstep(0.0, -0.08, q.z) : smoothstep(0.17, 0.11, abs(q.y - 0.06));
        bool fin = q.z < -0.56 || abs(q.y) > 0.77;
        color = mix(color, vec3(1.0), 0.34 * smoothstep(-0.05, -0.65, q.y) * float(!fin));
        color = mix(color, mark, fin ? 0.3 : has);
        if (fin) color *= 0.86 + 0.24 * sin((q.z < -0.56 ? q.y / (0.35 - q.z) : q.z * 2.0) * 26.0);
    } else if (v_goo.z < -1.5 && v_goo.x > 6.5) color *= mix(0.66, 1.18, v_from.y * 0.5 + 0.5);
    float facing = max(dot(way, u_sun), 0.0);
    float sun = facing * mix(1.0, shadow, smoothstep(0.0, 0.15, facing)) * u_bright;
    if (v_look.x > 5.5 && v_look.x < 6.5) {
        color = color * 1.12 + 0.35 * pow(max(dot(way, eye), 0.0), 3.0) * color;
    } else {
        // Sky from above, warmth from the ground, sun, and shine.
        vec3 around = mix(vec3(0.42, 0.37, 0.42), vec3(0.60, 0.66, 0.80), way.y * 0.5 + 0.5) * mix(0.62, 1.0, u_bright);
        float shine = pow(max(dot(way, normalize(u_sun + eye)), 0.0), 48.0) * min(sun * 2.0, 1.0);
        float rim = pow(1.0 - max(dot(way, eye), 0.0), 3.0);
        if (jelly) {
            // Light goes some way into goo, so its shaded side glows, most of all near its foot, and its skin is wet.
            float through = pow(max(dot(-eye, normalize(u_sun * -0.6 + way * 0.8)) * 0.5 + 0.5, 0.0), 2.0);
            float low = smoothstep(0.35, -0.9, v_from.y);
            if (!goo) low *= 0.6;
            vec3 deep = color * mix(vec3(1.0), color, 0.35);
            vec3 back = reflect(-eye, way);
            color = deep * (around * 0.92 + vec3(0.50, 0.45, 0.38) * sun) + skin * (0.13 * through + 0.17 * low);
            // (The sky in its skin, and a window of light on its shoulder)
            color += (1.0 - min(color, 1.0)) * (0.16 * smoothstep(0.1, 0.9, back.y) + 0.5 * smoothstep(0.84, 0.93, dot(back, normalize(u_sun + vec3(0.1, 0.0, 0.35)))));
            float wet = pow(max(dot(way, normalize(u_sun + eye)), 0.0), 140.0);
            color += (1.0 - color) * (0.85 * smoothstep(0.25, 0.7, wet) + 0.12 * shine) + (v_color.rgb * 0.5 + 0.25) * rim * 0.55;
            solid = mix(solid, 1.0, clamp(rim * 1.2 + 0.85 * smoothstep(0.25, 0.7, wet), 0.0, 1.0));
        } else {
            color = color * (around + vec3(0.72, 0.65, 0.52) * sun);
            // (A wide pool of light on anything smooth, so a bare floor or wall is never one flat color from side to side)
            if (v_look.x < 0.5) color *= 0.90 + 0.30 * pow(max(dot(way, normalize(u_sun + eye)), 0.0), 9.0) * (0.35 + 0.65 * shadow);
            // What's around it shows in its shine: the sky, the ground, and a bright window of light by the sun.
            vec3 back = reflect(-eye, way);
            float gloss = v_look.x < 0.5 ? 1.0 : v_look.x > 6.5 ? 0.1 : v_look.x > 3.5 ? 1.5 : v_look.x < 1.5 ? 0.35 : 0.12;
            vec3 sky = mix(vec3(0.42, 0.36, 0.38), vec3(0.80, 0.90, 1.05), smoothstep(-0.25, 0.5, back.y));
            float bare = 1.0 - max(dot(way, eye), 0.0);
            color += (sky - color * 0.5) * gloss * (0.05 + 0.42 * bare * bare * bare * bare);
            float window = smoothstep(0.86, 0.95, dot(back, normalize(u_sun + vec3(0.1, 0.0, 0.25))));
            color += (1.0 - min(color, 1.0)) * gloss * (0.24 * window * (0.4 + 0.6 * shadow) + 0.4 * shine) + color * rim * 0.18;
        }
    }
    if (glows > 0.0) {
        color = mix(color, skin * 1.1 + 0.16 + 0.3 * pow(max(dot(way, eye), 0.0), 2.0) * skin, glows * 0.8);
        solid = mix(solid, 1.0, glows * 0.5);
    }
    if (v_goo.z > -0.5) {
        // Its face is a little above its middle, so it looks up at a camera that looks down.
        vec3 from = normalize(v_from);
#ifdef SHAPE
        vec3 at = vec3(0.0, 0.0, v_spot.w > 0.12 && v_spot.z > -1.2 ? 1.0 : -1.0);
        fine = fwidth(v_spot.y);
#else
        vec3 at = vec3(from.x, from.y * 0.93 - from.z * 0.37, from.z * 0.93 + from.y * 0.37);
#endif
        if (at.z > 0.0) {
#ifdef SHAPE
            vec2 place = vec2(v_spot.x, -v_spot.y);
#else
            vec2 place = vec2(at.x, -at.y) * 1.12;
#endif
            vec4 seen = face(place, v_face.w, v_goo.z, fract(v_face.x) * 1.25, v_goo.w, floor(v_face.x) / 64.0, v_face.yz, clamp(fine * 0.9, 0.004, 0.1));
            color = mix(color, seen.rgb * (0.78 + 0.22 * sun), seen.a);
            solid = max(solid, seen.a);
        }
    }
    if (fish) {
        vec2 q = (v_from.zy - vec2(0.60, 0.16)) * vec2(1.0, v_goo.y);
        if (abs(v_from.x) > 0.12 && v_from.z > 0.2) {
            float r = 0.155 * sqrt(max(v_goo.y, 0.3) * 1.6), soft = clamp(fwidth(q.x) + fwidth(q.y), 0.004, 0.1);
            color = mix(color, vec3(0.13, 0.10, 0.2), smoothstep(r * 1.16 + soft, r * 1.16 - soft, length(q)));
            color = mix(color, vec3(1.0), smoothstep(r + soft, r - soft, length(q)));
            color = mix(color, vec3(0.13, 0.10, 0.2), smoothstep(r * 0.66 + soft, r * 0.66 - soft, length(q - vec2(r * 0.16, 0.0))));
            color = mix(color, vec3(1.0), smoothstep(r * 0.24 + soft, r * 0.24 - soft, length(q - r * vec2(0.36, 0.3))));
        }
    }
    bool shining = v_look.x > 5.5 && v_look.x < 6.5;
    // (Gray where there's no color yet, with a bright, wandering edge)
    bool dull = u_tinted.w > 0.5 && !goo && !fish && !shining;
    float has = dull ? texture(u_tints, (v_place.xz - u_tinted.xy) * u_tinted.z).r + (noise(v_place.xz * 1.3 + u_time * 0.08) - 0.5) * 0.11 + v_place.y * 0.012 : 1.0, full = smoothstep(0.46, 0.56, has);
    if (u_dark.a > 0.5 && !shining) {
        // The side that looks toward a lamp has more of its light, since it's taken from a little way off
        vec2 at = (v_place.xz + way.xz * 0.42 - u_lamped.xy) * u_lamped.zw;
        vec3 lamps = texture(u_lamps, at).rgb * u_wet.y;
        float high = 1.0 - 0.25 * smoothstep(1.0, 2.6, v_place.y);
        vec3 plain = color;
        // (Goo keeps some of its own light, so nobody is lost in the dark)
        float own = goo || fish ? 0.42 : jelly ? 0.5 : 0.0;
        color *= min(u_dark.rgb * (1.0 - own) + own + lamps * high * (1.0 - own * 0.5), vec3(1.7));
        if (u_wet.x > 0.0 && ((v_look.x > 1.5 && v_look.x < 2.5) || (v_look.x > 6.5 && v_look.x < 8.5))) {
            const float OFF = 0.55;
            vec3 all = vec3(0.4, 0.4, 0.2);
            float here = dot(lamps, all), right = dot(texture(u_lamps, at + vec2(OFF * u_lamped.z, 0.0)).rgb, all) * u_wet.y, near = dot(texture(u_lamps, at + vec2(0.0, OFF * u_lamped.w)).rgb, all) * u_wet.y;
            vec3 to = normalize(vec3((right - here) * 4.0, 0.62, (near - here) * 4.0));
            float wet = pow(max(dot(reflect(-eye, way), to), 0.0), 14.0);
            color += lamps * wet * u_wet.x * (0.35 + 0.65 * plain);
        }
    }
    for (int i = 0; i < u_beams; i++) {
        // Lamplight falls on whatever faces the lamp, and on the wall it has a shadow in it
        vec3 off = v_place - u_beam_at[i].xyz, front = vec3(u_beam_way[i].z, 0.0, u_beam_way[i].w);
        vec2 on = vec2(dot(off.xz, u_beam_way[i].xy), off.y);
        float deep = dot(off, front), far = length(on), reach = u_beam_light[i].a;
        if (deep < -0.2) continue;
        float facing = max(dot(way, front), 0.0), pool = smoothstep(reach, reach * 0.8, far);
        if (deep < 0.2 && facing > 0.5) {
            vec2 at = on / u_beam_at[i].w + 0.5;
            vec4 dots = all(lessThan(abs(at - 0.5), vec2(0.499))) ? texture(u_shades, at) : vec4(0.0);
            vec2 edge = ((i == 0 ? dots.rg : dots.ba) - 0.50196) * 2.008 * 0.1 * u_beam_at[i].w;
            float fine = max(fwidth(on.y), 0.001), soft = max(u_beam_edge[i].x, fine), dark = smoothstep(-soft, soft, edge.r);
            // (A lamp is brightest in the middle, with a brighter ring near the edge of what it lights)
            float bright = pool * (0.62 + 0.38 * smoothstep(reach, 0.0, far) + 0.12 * smoothstep(0.12, 0.0, abs(far / reach - 0.8)));
            color += skin * u_beam_light[i].rgb * facing * bright * (1.0 - dark);
            color = mix(color, u_beam_ink[i].rgb * (0.8 + 0.3 * noise(on * 2.0 + u_time * 0.15)), dark * u_beam_ink[i].a);
            float line = smoothstep(u_beam_edge[i].y + fine, max(u_beam_edge[i].y - fine, 0.0), abs(edge.g)) * step(0.02, i == 0 ? dots.g : dots.a);
            color = mix(color, u_beam_line[i].rgb, line * u_beam_line[i].a * smoothstep(0.18, 0.5, noise(on * 9.0) * 0.6 + noise(on * 31.0) * 0.4));
        } else if (deep > 0.2) color += skin * u_beam_light[i].rgb * facing * pool * 0.75;
    }
    if (u_sea.a > 0.5 && (u_tank.z == 0.0 || (all(lessThan(abs(v_place.xz - u_tank.xy), u_tank.zw)) && v_place.y < u_seas.x))) {
        // Down here light comes through the waves, and less of it the deeper it is
        float down = max(u_seas.x - v_place.y, 0.0), left = exp(-down * u_seas.y);
        if (!shining) {
            float light = smoothstep(0.26, 0.80, net((v_place.xz - u_sun.xz / u_sun.y * v_place.y) * 1.25 + 0.12 * sin(v_place.zx * 1.3 + u_time * 0.4), u_time * 0.05));
            color *= 0.90 + u_seas.z * (light * 0.70 - 0.12) * (0.35 + 0.65 * full) * (0.3 + 0.7 * max(way.y, 0.0)) * mix(0.3, 1.0, shadow) * left;
        }
        color = mix(color, u_sea.rgb * (0.7 + 0.3 * shadow), (1.0 - left) * (shining ? 0.4 : 1.0));
    }
    if (dull) {
        float gray = dot(min(color, 1.0), vec3(0.3, 0.59, 0.11));
        color = mix(mix(vec3(gray), u_gray * (0.22 + 0.85 * gray), 0.6) * 0.88, color, full);
        color += vec3(0.55, 0.85, 0.8) * 0.26 * smoothstep(0.42, 0.50, has) * (1.0 - smoothstep(0.50, 0.60, has)) * step(0.02, has);
    }
    if (pool >= 0) {
        // Light reaches it through the waves, and water keeps more of its color the farther down it is
        float light = smoothstep(0.22, 0.62, net(v_place.xz + u_sun.xz / max(u_sun.y, 0.2) * under, u_time * 0.05));
        color *= 0.86 + 0.75 * light * mix(0.35, 1.0, shadow) * smoothstep(0.0, 0.12, under);
        float far = under * (1.0 + 1.0 / max(eye.y, 0.3));
        color = mix(color, u_deeps[pool].rgb * (0.72 + 0.28 * shadow), 1.0 - exp(-far * 0.62));
        // (A bright line where the water touches it)
        color += (1.0 - color) * 0.45 * smoothstep(0.035, 0.0, under) * (1.0 - smoothstep(0.7, 0.9, way.y));
    }
    // (Light past the brightest a color can be spills into the rest of it, so it pales as it does in life)
    color += max(max(color.r, max(color.g, color.b)) - 1.0, 0.0) * 0.16;
    //SHORE
    if (u_haze.a > 0.5 && u_eye.w > 0.5) color = mix(min(color, 1.0), u_haze.rgb, smoothstep(u_hazy.x, u_hazy.y, distance(u_eye.xyz, v_place)));
    // (Light held in goo adds to what's seen through it, so two colors don't turn to mud)
    o_color = vec4(min(color, 1.0) * (goo ? mix(solid, 1.0, 0.6) : solid), solid);
    if (jelly && u_soft > 0.0 && solid < 0.995) {
        // What's behind it is bent and blurred, as jelly does, rather than showing every blade of grass
        vec2 wide = vec2(textureSize(u_behind, 0));
        vec2 bent = vec2(dot(way, u_right), dot(way, cross(eye, u_right))) * 0.03 * wide.x / wide;
        vec4 back = textureLod(u_behind, gl_FragCoord.xy / wide - bent, log2(wide.x * 0.014)) * (1.0 - solid) * 0.86;
        o_color += back;
    }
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

/// How far away a dot is, in views.
const AWAY: &str = r"#version 300 es
precision highp float;
uniform highp sampler2D u_depth;
uniform vec4 u_lens; // as the shade has it
float away(ivec2 dot_at) {
    float deep = texelFetch(u_depth, clamp(dot_at, ivec2(0), textureSize(u_depth, 0) - 1), 0).r;
    return (u_lens.y != 0.0 ? u_lens.y / (deep * 2.0 - 1.0 - u_lens.x) : deep * 2.0 * u_lens.x) / u_lens.w;
}
";

/// What's soft in the picture, at half its size: the light that spills from what's brightest, four times as strong, and
/// how much light reaches each place, with the pattern it was worked out in smoothed away.
const SOFT: &str = r"
in vec2 v_at;
uniform sampler2D u_from;
uniform sampler2D u_nooks;
uniform float u_shaded; // 1 when there is such a picture
out vec4 o_color;
void main() {
    vec3 glow = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        float level = 3.0 + float(i), far = exp2(level) * 0.5;
        vec2 step = far / vec2(textureSize(u_from, 0));
        vec3 soft = (textureLod(u_from, v_at + step, level).rgb + textureLod(u_from, v_at - step, level).rgb + textureLod(u_from, v_at + step * vec2(1, -1), level).rgb + textureLod(u_from, v_at + step * vec2(-1, 1), level).rgb) * 0.25;
        glow += max(soft - 0.68, 0.0) * 0.8;
    }
    float open = 1.0;
    if (u_shaded > 0.5) {
        // (Four looks, each between four dots, cover just the four by four that its pattern takes. What's much nearer or
        // farther has a shade of its own, which would leave a pale rim)
        ivec2 cell = ivec2(gl_FragCoord.xy);
        vec2 many = vec2(textureSize(u_nooks, 0));
        float here = away(cell * 2), all = 0.0;
        open = 0.0;
        for (int i = 0; i < 4; i++) {
            ivec2 off = ivec2(i & 1, i >> 1) * 2;
            float part = max(1.0 - abs(away((cell + off) * 2 - 1) - here) * 40.0, 0.001);
            open += textureLod(u_nooks, vec2(cell + off) / many, 0.0).r * part;
            all += part;
        }
        open /= all;
    }
    o_color = vec4(min(glow, 1.0), open);
}";

const COPY: &str = r"
in vec2 v_at;
uniform sampler2D u_from;
uniform sampler2D u_soft; // the light that spills, and how much reaches each place
uniform float u_shaded;
out vec4 o_color;
void main() {
    vec4 seen = textureLod(u_from, v_at, 0.0);
    // Light spills a little from what's brightest, and colors are deepened, like a picture developed well.
    vec3 glow = textureLod(u_soft, v_at, 0.0).rgb * 0.25;
    vec3 color = seen.a > 0.0 ? min(seen.rgb / seen.a, 1.0) : vec3(0.0);
    if (u_shaded > 0.5) {
        // (From the four around it, but not from what's much nearer or farther)
        vec2 at = gl_FragCoord.xy * 0.5 - 0.25, part = fract(at);
        ivec2 cell = ivec2(at), most = textureSize(u_soft, 0) - 1;
        float here = away(ivec2(gl_FragCoord.xy)), open = 0.0, all = 0.0;
        for (int i = 0; i < 4; i++) {
            ivec2 off = ivec2(i & 1, i >> 1), one = min(cell + off, most);
            vec2 share = mix(1.0 - part, part, vec2(off));
            float much = (share.x * share.y + 0.01) * max(1.0 - abs(away(one * 2) - here) * 40.0, 0.001);
            open += texelFetch(u_soft, one, 0).a * much;
            all += much;
        }
        color *= mix(vec3(0.26, 0.20, 0.36), vec3(1.0), open / all);
    }
    color = mix(color, color * color * (3.0 - 2.0 * color), 0.32);
    // (Dull colors are deepened, and strong ones left as they are, or they'd run together at their brightest)
    float gray = dot(color, vec3(0.3, 0.59, 0.11)), strong = max(color.r, max(color.g, color.b)) - min(color.r, min(color.g, color.b));
    color = clamp(mix(vec3(gray), color, 1.16 - 0.18 * strong), 0.0, 1.0);
    vec2 off = v_at - 0.5;
    color *= 1.0 - 0.28 * dot(off, off);
    color += glow * (1.0 - color);
    o_color = vec4(color * seen.a, seen.a);
}";

/// How much light gets into each place: less where things meet, under what overhangs, and in corners, so everything sits on
/// what it stands on. It looks at places in pairs, one on each side. On a flat surface the two are as far in front as behind,
/// however it's tilted, and in a corner both are nearer.
const NOOKS: &str = r"#version 300 es
precision highp float;
uniform highp sampler2D u_depth;
uniform vec4 u_lens; // from depth to distance: its two numbers, or how far it sees and 0 with no perspective. Then how far away what the camera looks at is, and how wide the view is there
uniform vec2 u_hazy;
out vec4 o_color;
const float REACH = 0.05; // how far around it looks, in views
const int ORDER[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
void main() {
    ivec2 most = textureSize(u_depth, 0) - 1, here = min(ivec2(gl_FragCoord.xy) * 2, most);
    float deep = texelFetch(u_depth, here, 0).r;
    o_color = vec4(1.0);
    if (deep >= 1.0) return;
    bool lens = u_lens.y != 0.0;
    float away = lens ? u_lens.y / (deep * 2.0 - 1.0 - u_lens.x) : u_lens.z;
    // What a step in depth is here, and how far to look, both in the scene and in dots
    float unit = lens ? 2.0 * away * away / -u_lens.y : 2.0 * u_lens.x, wide = REACH * u_lens.w;
    float near = lens ? u_lens.z / away : 1.0, dots = min(REACH * near, 0.09) * float(most.x);
    wide *= min(1.0, 0.09 / (REACH * near));
    ivec2 cell = ivec2(gl_FragCoord.xy) & 3;
    float turn = float(ORDER[cell.y * 4 + cell.x]) / 16.0, shut = 0.0;
    for (int i = 0; i < 5; i++) {
        float part = (float(i) + 0.35 + 0.6 * turn) / 5.0, angle = (float(i) * 0.618 + turn) * 3.14159;
        ivec2 off = ivec2(vec2(cos(angle), sin(angle)) * max(part * dots, 1.5));
        float one = (deep - texelFetch(u_depth, clamp(here + off, ivec2(0), most), 0).r) * unit, two = (deep - texelFetch(u_depth, clamp(here - off, ivec2(0), most), 0).r) * unit;
        // (What's far in front of it is something else, and takes no light from it)
        float held = smoothstep(wide * 3.0, wide * 1.2, max(one, two));
        shut += clamp((one + two) / (2.0 * part * wide) - 0.06, 0.0, 1.0) * held * (1.2 - 0.5 * part);
    }
    shut = min(shut / 5.0 * 1.1, 0.8) * (1.0 - smoothstep(u_hazy.x, u_hazy.y, away));
    o_color = vec4(vec3(1.0 - shut), 1.0);
}";

/// What doesn't move, drawn before and kept, with how far away each dot of it is, so what moves goes behind and in front
/// of it. Only the shadows of what moves are new.
const KEPT: &str = r"#version 300 es
precision highp float;
precision highp sampler2DShadow;
in vec2 v_at;
uniform sampler2D u_from;
uniform highp sampler2D u_depth;
uniform sampler2DShadow u_shadow;
uniform sampler2D u_shade; // the same, with no sun on any of it
uniform mat4 u_back; // from the view back to the scene
uniform mat4 u_lit;
out vec4 o_color;
void main() {
    ivec2 dot_at = ivec2(gl_FragCoord.xy);
    float deep = texelFetch(u_depth, dot_at, 0).r, lit = 1.0;
    if (deep < 1.0) {
        vec4 place = u_back * vec4(vec3(v_at, deep) * 2.0 - 1.0, 1.0);
        vec3 at = (u_lit * vec4(place.xyz / place.w, 1.0)).xyz * 0.5 + 0.5;
        if (all(lessThan(abs(at - 0.5), vec3(0.499)))) {
            lit = 0.0;
            for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) lit += texture(u_shadow, vec3(at.xy + vec2(x, y) * 1.7 / 2048.0, at.z - 0.003)) / 9.0;
        }
    }
    o_color = mix(texelFetch(u_shade, dot_at, 0), texelFetch(u_from, dot_at, 0), lit);
    gl_FragDepth = deep;
}";

/// The sky, from its color overhead to where it meets the ground, with soft clouds.
const SKY: &str = r"#version 300 es
precision highp float;
in vec2 v_at;
uniform vec3 u_side;
uniform vec3 u_up;
uniform vec3 u_ahead;
uniform vec3 u_top;
uniform vec3 u_low;
uniform float u_time;
uniform sampler2D u_noise;
uniform vec3 u_sun;
uniform float u_space;
out vec4 o_color;
// (From a picture made once, since a phone is slow to work it out for every dot)
float noise(vec2 p) { return texture(u_noise, p / 64.0).r; }
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
// Stars all around, one to a square of each side of a box, some larger, all twinkling
float stars(vec2 at, float many, float wide) {
    vec2 g = at * many, cell = floor(g);
    float own = hash(cell + many), far = length(g - cell - 0.2 - 0.6 * vec2(hash(cell + 1.7), hash(cell + 9.1)));
    return smoothstep(wide * (0.5 + own), 0.0, far) * step(0.45, own) * (0.75 + 0.25 * sin(u_time * (1.0 + own) + own * 60.0));
}
vec3 deep_space(vec3 way) {
    vec3 side = abs(way);
    vec2 at = side.x > side.y && side.x > side.z ? way.yz / way.x + 3.0 : side.y > side.z ? way.zx / way.y + 17.0 : way.xy / way.z + 31.0;
    vec3 part = side * side * side * side;
    part /= part.x + part.y + part.z;
    vec3 a = way * 2.3, b = way * 6.1;
    float dust = dot(part, vec3(noise(a.yz + 5.0), noise(a.zx + 19.0), noise(a.xy + 41.0))) * 0.66 + dot(part, vec3(noise(b.yz + 5.0), noise(b.zx + 19.0), noise(b.xy + 41.0))) * 0.34;
    // (Most of it lies in one band across the sky)
    float band = exp(-pow(dot(way, normalize(vec3(0.35, 0.86, 0.36))) * 2.1, 2.0));
    float thick = smoothstep(0.34, 0.78, dust) * (0.28 + 0.72 * band);
    vec3 color = u_top + u_low * thick * 0.72;
    color += vec3(0.96, 0.97, 1.0) * (stars(at, 15.0, 0.075) + 0.7 * stars(at + 0.37, 34.0, 0.09) * (0.4 + band));
    float near = dot(way, u_sun);
    return color + vec3(1.0, 0.95, 0.84) * smoothstep(0.9982, 0.9990, near) + vec3(1.0, 0.80, 0.52) * (0.55 * exp((near - 1.0) * 90.0) + 0.22 * exp((near - 1.0) * 9.0));
}
void main() {
    vec2 at = v_at * 2.0 - 1.0;
    vec3 way = normalize(u_ahead + u_side * at.x + u_up * at.y);
    if (u_space > 0.5) { o_color = vec4(min(deep_space(way), 1.0), 1.0); return; }
    float up = max(way.y, 0.0);
    vec3 color = mix(u_low, u_top, 1.0 - exp(-up * 4.5));
    if (up > 0.02) {
        vec2 over = way.xz / (up + 0.16) * 1.1 + vec2(-u_time * 0.02, u_time * 0.006);
        float cloud = noise(over) * 0.5 + noise(over * 2.1 + 7.0) * 0.28 + noise(over * 4.3 + 3.0) * 0.15 + noise(over * 9.0) * 0.07;
        float thick = smoothstep(0.48, 0.7, cloud) * smoothstep(0.02, 0.16, up);
        // (Clouds are bright on the side the sun is on, and shaded on the other)
        vec2 sunward = over + vec2(-0.35, 0.3);
        float behind = noise(sunward) * 0.5 + noise(sunward * 2.1 + 7.0) * 0.28;
        color = mix(color, mix(mix(u_top, u_low, 0.6) * 0.92, vec3(1.0), smoothstep(0.12, -0.1, behind - cloud * 0.78 + 0.02) * 0.5 + 0.5), thick * 0.92);
    }
    // Far below, banks of mist drift by, so a scene that hangs in the air, seen from above, isn't on one flat color
    float down = max(-way.y, 0.0);
    if (down > 0.1) {
        vec2 under = way.xz / (down + 0.12) * 1.9 + vec2(u_time * 0.012, -u_time * 0.008);
        float bank = noise(under) * 0.55 + noise(under * 2.3 + 5.0) * 0.3 + noise(under * 5.1 + 11.0) * 0.15;
        vec3 dim = mix(u_low, u_top, 0.45) * 0.86, bright = min(u_low * 1.14 + 0.05, 1.0);
        color = mix(color, mix(dim, bright, smoothstep(0.34, 0.66, bank)), 0.75 * smoothstep(0.1, 0.5, down));
    }
    color += vec3(0.28, 0.22, 0.12) * exp(-length(way - u_sun) * 2.6);
    o_color = vec4(color, 1.0);
}";

/// What's in the water between the scene and the eye: beams of light from above, specks that drift, and more of its own
/// color toward the far end of the view.
const WATER: &str = r"#version 300 es
precision highp float;
in vec2 v_at;
uniform sampler2D u_noise;
uniform vec4 u_sea; // its color, and how strong the light is
uniform vec4 u_where; // how far the camera has gone right and up, in views, how high the view is, and how much drifts
uniform float u_time;
out vec4 o_color;
float noise(vec2 p) { return texture(u_noise, p / 64.0).r; }
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
void main() {
    vec2 at = vec2(v_at.x, v_at.y * u_where.z);
    float down = 1.0 - v_at.y, haze = 0.30 * smoothstep(0.55, 1.05, v_at.y);
    // (The beams fan out from somewhere above on the left, where the sun is)
    float side = (at.x + 0.6) / (down * u_where.z + 1.5) + u_where.x * 0.12;
    float ray = noise(vec2(side * 17.0 + u_time * 0.045, u_time * 0.09)) * 0.6 + noise(vec2(side * 41.0 - u_time * 0.07, 9.0 + u_time * 0.06)) * 0.4;
    float beam = smoothstep(0.50, 0.80, ray) * (1.0 - 0.8 * down) * u_sea.a * 0.36;
    float speck = 0.0;
    for (int i = 0; i < 2; i++) {
        float n = 9.0 + float(i) * 6.0, near = 1.15 - float(i) * 0.3;
        vec2 p = (at + u_where.xy * near + vec2(u_time * 0.006, -u_time * 0.009) * near) * n, cell = floor(p);
        float luck = hash(cell + float(i) * 37.0);
        vec2 spot = 0.5 + 0.32 * vec2(sin(u_time * 0.5 + luck * 40.0), cos(u_time * 0.37 + luck * 71.0));
        speck += smoothstep(0.055, 0.015, length(fract(p) - spot)) * step(0.62, luck) * (0.25 + 0.3 * sin(u_time * 0.8 + luck * 90.0));
    }
    speck = max(speck, 0.0) * u_where.w;
    vec3 color = u_sea.rgb * haze + vec3(0.80, 0.97, 1.0) * beam + vec3(0.95, 1.0, 0.95) * speck * 0.7;
    o_color = vec4(min(color, 1.0), clamp(haze + beam * 0.55 + speck * 0.6, 0.0, 1.0));
}";

/// Where the scene is drawn before it goes on the canvas, so its edges come out smooth.
struct Sheet {
    size: (i32, i32),
    many: WebGlFramebuffer,
    one: WebGlFramebuffer,
    color: WebGlRenderbuffer,
    depth: WebGlRenderbuffer,
    texture: WebGlTexture,
    /// How far each dot is, and how much light gets there.
    deep: WebGlTexture,
    nooks: (WebGlFramebuffer, WebGlTexture),
    /// The light that spills, and the shade, smoothed.
    soft: (WebGlFramebuffer, WebGlTexture),
}

/// All that says how a solid thing looks, but for a goo's face, to tell whether it changed.
type Key = u64;

/// Everything that shows of a solid thing, mixed into one number. There can be thousands to do in every drawing, on the very
/// devices that are slow at it, so it's a few sums each.
fn key(s: &fabric_engine_web::Solid) -> Key {
    let numbers = [s.at[0], s.at[1], s.at[2], s.size[0], s.size[1], s.size[2], s.round, s.top, s.turn, s.tilt, s.roll, s.color[0], s.color[1], s.color[2], s.color[3], s.lean[0], s.lean[1], s.flow, s.sway[0], s.sway[1]];
    let mut mixed = u64::from(s.form as u32 + s.look as u32 * 8);
    for pair in numbers.chunks_exact(2) {
        let two = u64::from(pair[0].to_bits()) << 32 | u64::from(pair[1].to_bits());
        mixed = (mixed.rotate_left(29) ^ two).wrapping_mul(0x9E37_79B9_7F4A_7C15);
        mixed ^= mixed >> 32;
    }
    mixed
}

/// A key is mixed well enough to be found by as it is.
#[derive(Default)]
struct AsItIs(u64);

impl Hasher for AsItIs {
    fn finish(&self) -> u64 {
        self.0
    }

    fn write(&mut self, bytes: &[u8]) {
        for byte in bytes {
            self.0 = self.0.rotate_left(8) ^ u64::from(*byte);
        }
    }

    fn write_u64(&mut self, key: u64) {
        self.0 = key;
    }
}

type Keys = HashSet<Key, BuildHasherDefault<AsItIs>>;

/// The picture of what doesn't move.
struct Kept {
    size: (i32, i32),
    frame: WebGlFramebuffer,
    color: WebGlTexture,
    depth: WebGlTexture,
    /// The same with no sun on any of it, for where what moves is in the way of the sun.
    shade: (WebGlFramebuffer, WebGlTexture),
    /// What's in it, and what it was seen with. Nothing, when it has to be drawn anew.
    things: Keys,
    seen: Option<(Camera, Air, usize, Option<Rc<Tints>>, Option<Rc<Dark>>)>,
    /// When it was drawn.
    at: f32,
    /// One dot of it is read into here, only so that it's there.
    dot: WebGlBuffer,
}

/// Things drawn together: they're made from the same corners.
struct Run {
    mesh: usize,
    clear: u8,
    /// It's in the picture of what doesn't move.
    kept: bool,
    casts: bool,
    first: usize,
    all: usize,
    shaded: usize,
}

/// Draws solid things with a sun and its shadows. Made only for games that have some.
pub struct Solids {
    program: Program,
    dark: Program,
    copy: Program,
    soft: Program,
    sky: Program,
    layout: WebGlVertexArrayObject,
    plain: WebGlVertexArrayObject,
    each: WebGlBuffer,
    /// Where each form's corners start, and how many there are.
    forms: [(i32, i32); MESHES],
    shadow: (WebGlFramebuffer, WebGlTexture),
    noise: WebGlTexture,
    /// What things look made of: turf, water, cut stones, bare rock, and boards. The last three are normal maps, which make
    /// light catch every edge. Each is painted when a game first shows something made of it, since painting takes a moment.
    pictures: [Option<WebGlTexture>; 5],
    /// How many layers of grass there are. Fewer on a device that's slow to draw.
    pub shells: u32,
    sheet: Option<Sheet>,
    /// On a device that's slow to draw, what doesn't move is kept as a picture. This is how many seconds go by before the
    /// wind moves its grass, leaves, and clouds again.
    pub keep_for: Option<f32>,
    kept: Option<Kept>,
    /// What was drawn last, to tell what moves.
    before: (Option<Camera>, Keys),
    /// How many drawings in a row the camera has been where it is.
    pub settled: u32,
    keep: Program,
    nooks: Program,
    water: Program,
    /// How much color each part of the scene has, and what that was made from.
    tints: (WebGlTexture, Option<Rc<Tints>>),
    /// The light of its lamps, and what that was made from.
    lamps: (WebGlTexture, Option<Rc<Dark>>),
    /// The shadows and outlines on walls with lamplight, two to a wall.
    shades: (WebGlTexture, Vec<Option<Rc<Shade>>>),
    /// The digits for the sides of blocks, painted when a scene first has some.
    digits: Option<WebGlTexture>,
    /// What draws a land, made when a scene first has one.
    ground: Option<Ground>,
    /// What draws soft shapes, made when a scene first has some.
    skins: Option<Skins>,
}

impl Solids {
    pub fn new(gl: &Gl) -> Result<Self, JsValue> {
        let none = || JsValue::from("WebGL2 has no room for solid things");
        let layout = gl.create_vertex_array().ok_or_else(none)?;
        let plain = gl.create_vertex_array().ok_or_else(none)?;
        let mesh = gl.create_buffer().ok_or_else(none)?;
        let each = gl.create_buffer().ok_or_else(none)?;
        let mut points = Vec::new();
        let mut forms = [(0, 0); MESHES];
        for (i, form) in forms.iter_mut().enumerate() {
            let start = points.len() as i32 / 6;
            match i {
                0 => block(&mut points, FINE),
                1 => block(&mut points, COARSE),
                2 => can(&mut points, FINE, FINE * 8),
                3 => can(&mut points, COARSE, COARSE * 8),
                4 => sharp(&mut points),
                5 => star(&mut points),
                7 => crown(&mut points, 9),
                8 => crown(&mut points, 5),
                FAR_CROWN => crown(&mut points, 3),
                WORLD => block(&mut points, 16),
                FISH => fish(&mut points, 10, 10),
                11 => fish(&mut points, 6, 6),
                STALK => stalk(&mut points, 9, 9),
                13 => stalk(&mut points, 5, 6),
                HEX => can(&mut points, 3, 6),
                16 => can(&mut points, 1, 6),
                17 => sharp_can(&mut points, 6),
                FALL => sheet(&mut points, 10, 30),
                _ => sharp_can(&mut points, 24),
            }
            *form = (start, points.len() as i32 / 6 - start);
        }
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
        let shadow = shadow_map(gl)?;
        gl.bind_framebuffer(Gl::FRAMEBUFFER, None);
        Ok(Self {
            program: program(gl, VERTEX, &FRAGMENT.concat())?,
            dark: program(gl, VERTEX, DARK)?,
            copy: program(gl, COPY_VERTEX, &[AWAY, COPY].concat())?,
            soft: program(gl, COPY_VERTEX, &[AWAY, SOFT].concat())?,
            sky: program(gl, COPY_VERTEX, SKY)?,
            keep: program(gl, COPY_VERTEX, KEPT)?,
            nooks: program(gl, COPY_VERTEX, NOOKS)?,
            water: program(gl, COPY_VERTEX, WATER)?,
            tints: (tints(gl, Gl::R8, TINTS)?, None),
            lamps: (tints(gl, Gl::RGBA8, LIGHTS)?, None),
            shades: (tints(gl, Gl::RGBA8, DOTS)?, Vec::new()),
            digits: None,
            ground: None,
            skins: None,
            keep_for: None,
            kept: None,
            before: (None, Keys::default()),
            settled: 0,
            layout,
            plain,
            each,
            forms,
            shadow,
            noise: noise(gl)?,
            pictures: [const { None }; 5],
            shells: SHELLS,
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
            gl.delete_texture(Some(&old.deep));
            for (frame, texture) in [&old.nooks, &old.soft] {
                gl.delete_framebuffer(Some(frame));
                gl.delete_texture(Some(texture));
            }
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
        // (With smaller copies, for the glow around what's bright)
        gl.tex_storage_2d(Gl::TEXTURE_2D, wide.max(high).ilog2() as i32 + 1, Gl::RGBA8, wide, high);
        for (name, value) in [(Gl::TEXTURE_MIN_FILTER, Gl::LINEAR_MIPMAP_LINEAR), (Gl::TEXTURE_MAG_FILTER, Gl::LINEAR), (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE), (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE)] {
            gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
        }
        gl.framebuffer_texture_2d(Gl::FRAMEBUFFER, Gl::COLOR_ATTACHMENT0, Gl::TEXTURE_2D, Some(&texture), 0);
        let plain = |format: u32, (wide, high): (i32, i32), smooth: u32, place: u32| {
            let texture = gl.create_texture().ok_or_else(none)?;
            gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
            gl.tex_storage_2d(Gl::TEXTURE_2D, 1, format, wide, high);
            for (name, value) in [(Gl::TEXTURE_MIN_FILTER, smooth), (Gl::TEXTURE_MAG_FILTER, smooth), (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE), (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE)] {
                gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
            }
            gl.framebuffer_texture_2d(Gl::FRAMEBUFFER, place, Gl::TEXTURE_2D, Some(&texture), 0);
            Ok::<_, JsValue>(texture)
        };
        let deep = plain(Gl::DEPTH_COMPONENT24, size, Gl::NEAREST, Gl::DEPTH_ATTACHMENT)?;
        let nooks = gl.create_framebuffer().ok_or_else(none)?;
        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&nooks));
        let nooks = (nooks, plain(Gl::R8, half(size), Gl::LINEAR, Gl::COLOR_ATTACHMENT0)?);
        let soft = gl.create_framebuffer().ok_or_else(none)?;
        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&soft));
        let soft = (soft, plain(Gl::RGBA8, half(size), Gl::LINEAR, Gl::COLOR_ATTACHMENT0)?);
        self.sheet = Some(Sheet { size, many, one, color, depth, texture, deep, nooks, soft });
        Ok(())
    }

    /// Finds what can be left as it was drawn before: whether each thing is in the picture of what doesn't move, and
    /// whether that picture has to be drawn first, and with other things in it. Nothing while the camera moves.
    fn unmoving(&mut self, gl: &Gl, scene: &Scene, camera: Camera, size: (i32, i32), time: f32) -> Result<Option<(Vec<bool>, bool, bool)>, JsValue> {
        self.settled = if self.before.0 == Some(camera) { self.settled + 1 } else { 0 };
        // (A shadow on a wall is part of the wall, and nearly always moving)
        let Some(keep_for) = self.keep_for.filter(|_| scene.beams.is_empty()) else {
            self.before = (Some(camera), Keys::default());
            self.drop_kept(gl);
            return Ok(None);
        };
        let keys: Vec<Option<Key>> = scene.solids.iter().map(|s| (s.face.is_none() && s.form != Form::Shape && s.color[3] >= 0.99).then(|| key(s))).collect();
        let now: Keys = keys.iter().flatten().copied().collect();
        let (from, last) = std::mem::replace(&mut self.before, (Some(camera), now));
        if from != Some(camera) || last.is_empty() {
            return Ok(None);
        }
        if self.kept.as_ref().is_none_or(|k| k.size != size) {
            self.drop_kept(gl);
            self.kept = Some(Kept::new(gl, size)?);
        }
        let Some(kept) = &mut self.kept else { return Ok(None) };
        let seen = Some((camera, scene.air, scene.solids.iter().filter(|s| s.look == Look::Water && s.color[3] < 0.99).count(), scene.tints.clone(), scene.dark.clone()));
        // (When only what's in it changed, the wind stays where it was, so the grass doesn't jump)
        let due = kept.seen.is_none() || time < kept.at || time - kept.at >= keep_for;
        if due {
            kept.at = time;
        }
        let fresh = due || kept.seen != seen || !kept.things.is_subset(&self.before.1);
        let mut anew = false;
        if fresh {
            let things = self.before.1.intersection(&last).copied().collect();
            anew = kept.seen != seen || kept.things != things;
            (kept.things, kept.seen) = (things, seen);
        }
        Ok(Some((keys.iter().map(|k| k.is_some_and(|k| kept.things.contains(&k))).collect(), fresh, anew)))
    }

    fn drop_kept(&mut self, gl: &Gl) {
        if let Some(old) = self.kept.take() {
            gl.delete_framebuffer(Some(&old.frame));
            gl.delete_texture(Some(&old.color));
            gl.delete_texture(Some(&old.depth));
            gl.delete_framebuffer(Some(&old.shade.0));
            gl.delete_texture(Some(&old.shade.1));
            gl.delete_buffer(Some(&old.dot));
        }
    }

    /// Draws what `camera` sees of the scene over what's on the canvas, which is `size` pixels.
    pub fn draw(&mut self, gl: &Gl, scene: &Scene, camera: Camera, size: (i32, i32), height: f32, time: f32) -> Result<(), JsValue> {
        for solid in &scene.solids {
            let wanted: &[usize] = match solid.look {
                Look::Grass => &[0],
                Look::Water => &[1, 3],
                Look::Stone if solid.form == Form::Block => &[2],
                Look::Stone | Look::Rock => &[3],
                Look::Wood => &[4],
                _ => &[],
            };
            for &i in wanted {
                if self.pictures[i].is_some() {
                    continue;
                }
                self.pictures[i] = Some(painted(gl, i)?);
            }
        }
        if let Some(land) = &scene.land {
            let grass = land.kinds.iter().any(|k| k.look == 2);
            for i in [0, 3] {
                if self.pictures[i].is_none() && (i > 0 || grass) {
                    self.pictures[i] = Some(painted(gl, i)?);
                }
            }
            let mut ground = match self.ground.take() {
                Some(ground) => ground,
                None => Ground::new(gl, &FRAGMENT.concat(), DARK)?,
            };
            ground.ready(gl, land)?;
            self.ground = Some(ground);
        } else if let Some(ground) = self.ground.take() {
            ground.free(gl);
        }
        if !scene.shapes.is_empty() {
            let mut skins = match self.skins.take() {
                Some(skins) => skins,
                None => Skins::new(gl, &FRAGMENT.concat(), DARK)?,
            };
            skins.ready(gl, &scene.shapes, &self.each, PARTS)?;
            self.skins = Some(skins);
        } else if let Some(skins) = self.skins.take() {
            skins.free(gl);
        }
        if scene.air.sea.is_some() && self.pictures[1].is_none() {
            self.pictures[1] = Some(painted(gl, 1)?);
        }
        if let Some(new) = &scene.tints
            && self.tints.1.as_ref() != Some(new)
        {
            gl.active_texture(Gl::TEXTURE0);
            gl.bind_texture(Gl::TEXTURE_2D, Some(&self.tints.0));
            gl.pixel_storei(Gl::UNPACK_ALIGNMENT, 1);
            gl.tex_sub_image_2d_with_i32_and_i32_and_u32_and_type_and_opt_u8_array(Gl::TEXTURE_2D, 0, 0, 0, TINTS as i32, TINTS as i32, Gl::RED, Gl::UNSIGNED_BYTE, Some(&new.cells))?;
            self.tints.1 = Some(new.clone());
        }
        if let Some(new) = &scene.dark
            && self.lamps.1.as_ref().is_none_or(|old| old.cells != new.cells)
        {
            gl.active_texture(Gl::TEXTURE0);
            gl.bind_texture(Gl::TEXTURE_2D, Some(&self.lamps.0));
            gl.pixel_storei(Gl::UNPACK_ALIGNMENT, 1);
            gl.tex_sub_image_2d_with_i32_and_i32_and_u32_and_type_and_opt_u8_array(Gl::TEXTURE_2D, 0, 0, 0, LIGHTS as i32, LIGHTS as i32, Gl::RGBA, Gl::UNSIGNED_BYTE, Some(&new.cells))?;
            self.lamps.1 = Some(new.clone());
        }
        if self.digits.is_none() && scene.solids.iter().any(|s| s.form == Form::Block && s.top > 7.5) {
            let texture = gl.create_texture().ok_or("WebGL2 has no room for solid things")?;
            gl.active_texture(Gl::TEXTURE0);
            gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
            gl.pixel_storei(Gl::UNPACK_ALIGNMENT, 1);
            let (wide, high) = (paint::DIGIT.0 as i32 * 10, paint::DIGIT.1 as i32);
            gl.tex_storage_2d(Gl::TEXTURE_2D, 1, Gl::R8, wide, high);
            gl.tex_sub_image_2d_with_i32_and_i32_and_u32_and_type_and_opt_u8_array(Gl::TEXTURE_2D, 0, 0, 0, wide, high, Gl::RED, Gl::UNSIGNED_BYTE, Some(&paint::digits()))?;
            for (name, value) in [(Gl::TEXTURE_MIN_FILTER, Gl::LINEAR), (Gl::TEXTURE_MAG_FILTER, Gl::LINEAR), (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE), (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE)] {
                gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
            }
            self.digits = Some(texture);
        }
        let shades: Vec<_> = scene.beams.iter().flat_map(|b| [Some(b.shade.clone()), b.outline.clone()]).collect();
        if !shades.is_empty() && self.shades.1 != shades {
            let dots: Vec<u8> = (0..DOTS * DOTS * 4).map(|i| shades.get(i % 4).and_then(Option::as_ref).map_or(0, |s| s.cells[i / 4])).collect();
            gl.active_texture(Gl::TEXTURE0);
            gl.bind_texture(Gl::TEXTURE_2D, Some(&self.shades.0));
            gl.pixel_storei(Gl::UNPACK_ALIGNMENT, 1);
            gl.tex_sub_image_2d_with_i32_and_i32_and_u32_and_type_and_opt_u8_array(Gl::TEXTURE_2D, 0, 0, 0, DOTS as i32, DOTS as i32, Gl::RGBA, Gl::UNSIGNED_BYTE, Some(&dots))?;
            self.shades.1 = shades;
        }
        self.sheet(gl, size)?;
        let still = self.unmoving(gl, scene, camera, size, time)?;
        let (held, fresh, anew) = still.unwrap_or_default();
        let keeping = !held.is_empty();
        let calm = self.kept.as_ref().filter(|_| keeping).map_or(time, |kept| kept.at);
        let Some(sheet) = &self.sheet else { return Ok(()) };
        let ahead = camera.axes()[2];
        let far = |at: [f32; 3]| (0..3).map(|i| (at[i] - camera.from[i]) * ahead[i]).sum::<f32>();
        // (What's behind the camera, or lost in the haze, isn't drawn)
        let last = scene.air.haze.map_or(f32::MAX, |(_, _, end)| end);
        let in_sight = |s: &fabric_engine_web::Solid| {
            let reach = s.size.iter().map(|v| v * v).sum::<f32>().sqrt() / 2.0 + s.size[1] * (s.lean[0].abs() + s.lean[1].abs());
            camera.angle <= 0.0 || (far(s.at) > -reach && far(s.at) < last + reach)
        };
        // Things made from the same corners are drawn together. See-through ones go last, the farthest first.
        let casts = scene.air.held_up.unwrap_or(usize::MAX);
        let order: Vec<(usize, u8, f32, &fabric_engine_web::Solid, bool, bool)> = scene.solids.iter().enumerate().filter(|(_, s)| in_sight(s)).map(|(i, s)| {
            let away = far(s.at);
            let across = if camera.angle > 0.0 { away.max(0.1) } else { camera.wide };
            let small = s.size[0].max(s.size[1]).max(s.size[2]) / across < if s.form == Form::Goo { 0.05 } else if camera.angle > 0.0 { 0.32 } else { 0.11 };
            let mesh = match s.form {
                Form::Shape => SHAPES + s.flow as usize,
                _ if s.look == Look::Planet => WORLD,
                _ if s.look == Look::Fall => FALL,
                Form::Can if s.lean[0] == 6.0 => HEX + if s.round <= 0.0 { 2 } else { usize::from(small) },
                Form::Can if s.round <= 0.0 => 6,
                Form::Can => 2 + usize::from(small),
                Form::Star => 5,
                // (A wood far off is dozens of these, in every layer)
                Form::Crown if s.size[0].max(s.size[1]) / across < if camera.angle > 0.0 { 0.17 } else { 0.05 } => FAR_CROWN,
                Form::Crown => 7 + usize::from(small),
                Form::Block if s.round <= 0.0 => 4,
                Form::Fish => FISH + usize::from(small),
                Form::Stalk => STALK + usize::from(small),
                _ => usize::from(small),
            };
            (mesh * 2 + usize::from(s.look == Look::Grass), if s.color[3] >= 0.99 { 0 } else if s.color[3] >= 0.5 { 1 } else { 2 }, away, s, held.get(i).is_some_and(|held| *held), i < casts)
        }).collect();
        // (All that decides the order goes into one number, with its place among the rest last: there can be thousands)
        let mut places: Vec<u64> = order.iter().enumerate().map(|(i, &(mesh, clear, away, _, kept, casts))| {
            let sign = away.to_bits();
            let near = u64::from(if sign >> 31 == 0 { sign | 1 << 31 } else { !sign });
            let first = if clear > 0 { 1 << 63 | (u64::from(u32::MAX) - near) << 16 } else { u64::from(!kept) << 62 | u64::from(!casts) << 61 | (mesh as u64) << 48 | near << 16 };
            first | i as u64
        }).collect();
        places.sort_unstable();
        let floors = floors(&scene.solids);
        // (Nothing farther than this has a shadow in the part of the scene that shows them)
        let shaded = if camera.angle > 0.0 { far(camera.to) + shadow_reach(&camera) * 1.7 } else { f32::MAX };
        let mut numbers: Vec<f32> = Vec::with_capacity(order.len() * EACH);
        let mut runs: Vec<Run> = Vec::new();
        for (i, place) in places.iter().enumerate() {
            let (mesh, clear, away, s, kept, casts) = order[(place & 0xFFFF) as usize];
            match runs.last_mut() {
                Some(run) if (run.mesh, run.clear, run.kept, run.casts) == (mesh, clear, kept, casts) => run.all += 1,
                _ => runs.push(Run { mesh, clear, kept, casts, first: i, all: 1, shaded: 0 }),
            }
            // (Solid ones are nearest first, so those with shadows come first. See-through ones all have them,
            // but for falling water, which is mostly light)
            if casts && (clear > 0 || away < shaded) && s.look != Look::Fall && let Some(run) = runs.last_mut() {
                run.shaded += 1;
            }
            // (A soft shape is drawn by itself, so how much its legs and wings move takes the place of its form)
            let place = [s.at[0], s.at[1], s.at[2], if s.form == Form::Shape { s.sway[0] + s.look as u32 as f32 * 256.0 } else { (s.form as u32 + s.look as u32 * 8) as f32 }];
            // (Lids and mouth share a number: whole 64ths of the lids, with the mouth after the point)
            let [a, b, c, d, e, f, g, h] = match s.face {
                Some(f) => [s.lean[0], s.lean[1], f.eyes as u32 as f32, f.brow, (f.lids.max(0.0) * 64.0).floor() + (f.mouth / 1.25).clamp(0.0, 0.99), f.look[0], f.look[1], f.curve],
                None => [if s.look == Look::Water { s.flow } else { s.lean[0] }, s.lean[1], -1.0, if s.look == Look::Grass { room_under(s, &floors) } else { s.flow }, s.lean[0], s.lean[1], s.sway[0], s.sway[1]],
            };
            let each: [[f32; 4]; PARTS as usize] = [place, [s.size[0], s.size[1], s.size[2], s.round], s.color, [s.turn, s.tilt, s.roll, s.top], [a, b, c, d], [e, f, g, h]];
            numbers.extend_from_slice(each.as_flattened());
        }
        gl.bind_vertex_array(Some(&self.layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&self.each));
        gl.buffer_data_with_array_buffer_view(Gl::ARRAY_BUFFER, &js_sys::Float32Array::from(numbers.as_slice()), Gl::DYNAMIC_DRAW);
        let run = |program: &Program, wanted: &dyn Fn(&Run) -> bool, shadows: bool| {
            gl.use_program(Some(program));
            for &Run { mesh, first, all, shaded, clear, .. } in runs.iter().filter(|run| wanted(run)) {
                let many = if shadows { shaded } else { all };
                if many == 0 {
                    continue;
                }
                // (What's hardly there, such as a beam of light, doesn't shade what's behind it)
                gl.depth_mask(clear < 2);
                if mesh / 2 >= SHAPES {
                    if let (Some(skins), Some(shape)) = (&self.skins, scene.shapes.get(mesh / 2 - SHAPES)) {
                        skins.draw(gl, shape, shadows, ((first * EACH * 4) as i32, many as i32), (PARTS, EACH as i32 * 4));
                        gl.use_program(Some(program));
                        gl.bind_vertex_array(Some(&self.layout));
                    }
                    continue;
                }
                let (start, count) = self.forms[mesh / 2];
                for part in 0..PARTS {
                    gl.vertex_attrib_pointer_with_i32(part + 2, 4, Gl::FLOAT, false, EACH as i32 * 4, (first * EACH * 4) as i32 + part as i32 * 16);
                }
                gl.draw_arrays_instanced(Gl::TRIANGLES, start, count, many as i32);
            }
            gl.depth_mask(true);
        };
        // (In steps, so nothing swims on the grass when the camera moves in a little)
        let small = match (shadow_reach(&camera), camera.angle > 0.0) {
            (reach, _) if reach < 2.0 => 7.0,
            (reach, _) if reach < 4.0 => 4.0,
            (reach, true) if reach < 6.0 => 2.0,
            (reach, false) if reach < 9.0 => 1.6,
            _ => 1.0,
        };
        let (sun, bright) = scene.air.sun.unwrap_or((light(), 1.0));
        let lit = self.sunlight(scene, sun);
        let seen = camera.matrix(height, scene.air.haze.map_or(0.0, |(_, _, far)| far * 1.05));
        let matrices = |program: &Program, seen: &[f32; 16], time: f32, shells: u32| {
            gl.use_program(Some(program));
            gl.uniform_matrix4fv_with_f32_array(program.at(gl, "u_seen").as_ref(), false, seen);
            gl.uniform1f(program.at(gl, "u_time").as_ref(), time);
            gl.uniform1f(program.at(gl, "u_small").as_ref(), small);
            gl.uniform1f(program.at(gl, "u_shell").as_ref(), if shells == 0 { -1.0 } else { 0.0 });
            gl.uniform_matrix4fv_with_f32_array(program.at(gl, "u_lit").as_ref(), false, &lit);
        };
        // The ground: what's in front of the camera, and what's near enough for its grass or its shadow to be seen
        let ground = self.ground.as_ref();
        let ground_seen = |middle: [f32; 3], reach: f32| camera.angle <= 0.0 || (far(middle) > -reach && far(middle) < last + reach);
        let around = shadow_reach(&camera);
        let ground_near = |middle: [f32; 3], reach: f32| camera.angle <= 0.0 || far(middle) < far(camera.to) + around * 1.7 + reach;
        let ground_lit = |middle: [f32; 3], reach: f32| (0..3).map(|i| (middle[i] - camera.to[i]).powi(2)).sum::<f32>().sqrt() < around * 1.6 + reach;
        gl.enable(Gl::DEPTH_TEST);
        gl.depth_mask(true);
        gl.active_texture(Gl::TEXTURE1);
        gl.bind_texture(Gl::TEXTURE_2D, Some(&self.noise));
        for (i, picture) in self.pictures.iter().enumerate() {
            gl.active_texture(Gl::TEXTURE2 + i as u32);
            gl.bind_texture(Gl::TEXTURE_2D, Some(picture.as_ref().unwrap_or(&self.noise)));
        }
        gl.active_texture(Gl::TEXTURE0);

        // Draws the shadows of some of it, and gets ready to draw on the sheet again
        let shade = |wanted: &dyn Fn(&Run) -> bool, time: f32| {
            gl.bind_vertex_array(Some(&self.layout));
            gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&self.shadow.0));
            gl.viewport(0, 0, SHADOW, SHADOW);
            gl.clear(Gl::DEPTH_BUFFER_BIT);
            for program in [Some(&self.dark), self.skins.as_ref().map(|s| &s.dark)].into_iter().flatten() {
                matrices(program, &lit, time, self.shells);
            }
            run(&self.dark, &|r| r.clear < 2 && wanted(r), true);
            if let Some(ground) = ground {
                ground.shade(gl, &lit, &ground_lit);
                gl.bind_vertex_array(Some(&self.layout));
            }
            gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&sheet.many));
            gl.viewport(0, 0, size.0, size.1);
        };
        let clean = || {
            gl.clear_color(0.0, 0.0, 0.0, 0.0);
            gl.clear(Gl::COLOR_BUFFER_BIT | Gl::DEPTH_BUFFER_BIT);
        };
        let sky = || {
            let Some((top, low)) = scene.air.sky else { return };
            gl.disable(Gl::DEPTH_TEST);
            gl.use_program(Some(&self.sky));
            gl.bind_vertex_array(Some(&self.plain));
            gl.uniform1i(self.sky.at(gl, "u_noise").as_ref(), 1);
            gl.uniform1f(self.sky.at(gl, "u_time").as_ref(), calm);
            let [side, up, ahead] = camera.rays(height);
            for (name, v) in [("u_side", side), ("u_up", up), ("u_ahead", ahead), ("u_top", [top[0], top[1], top[2]]), ("u_low", [low[0], low[1], low[2]]), ("u_sun", scene.air.sun.map_or([-0.485, 0.452, -0.754], |(way, _)| way))] {
                gl.uniform3f(self.sky.at(gl, name).as_ref(), v[0], v[1], v[2]);
            }
            gl.uniform1f(self.sky.at(gl, "u_space").as_ref(), f32::from(u8::from(scene.air.space)));
            gl.draw_arrays(Gl::TRIANGLE_STRIP, 0, 4);
            gl.bind_vertex_array(Some(&self.layout));
            gl.enable(Gl::DEPTH_TEST);
        };
        let sea = scene.air.sea.unwrap_or(fabric_engine_web::Sea { color: [0.0; 4], top: 0.0, deep: 0.0, light: 0.0, specks: 0.0, tank: None });
        // (The ground has a program of its own, which needs to know all the same)
        for program in ground.map(|g| &g.program).into_iter().chain(self.skins.as_ref().map(|s| &s.program)).chain([&self.program]) {
            matrices(program, &seen, time, self.shells);
            let at = |name: &str| program.at(gl, name);
            gl.active_texture(Gl::TEXTURE0);
            gl.bind_texture(Gl::TEXTURE_2D, Some(&self.shadow.1));
            gl.uniform1i(at("u_shadow").as_ref(), 0);
            gl.uniform1i(at("u_noise").as_ref(), 1);
            gl.uniform1i(at("u_tufts").as_ref(), 2);
            gl.uniform1i(at("u_behind").as_ref(), 7);
            gl.uniform1f(at("u_soft").as_ref(), 0.0);
            // Pools of clear water, so what's in them can be drawn as if seen through it
            let (mut places, mut deeps) = (Vec::new(), Vec::new());
            for s in scene.solids.iter().filter(|s| s.look == Look::Water && s.color[3] < 0.99 && s.form == Form::Block).take(4) {
                places.extend([s.at[0], s.at[2], s.size[0] / 2.0, s.size[2] / 2.0]);
                deeps.extend([s.color[0], s.color[1], s.color[2], s.at[1] + s.size[1] / 2.0]);
            }
            gl.uniform1i(at("u_pooled").as_ref(), places.len() as i32 / 4);
            if !places.is_empty() {
                gl.uniform4fv_with_f32_array(at("u_pools").as_ref(), &places);
                gl.uniform4fv_with_f32_array(at("u_deeps").as_ref(), &deeps);
            }
            let pits: Vec<f32> = scene.land.iter().flat_map(|land| land.pits.iter().flatten().copied()).collect();
            gl.uniform1i(at("u_pitted").as_ref(), pits.len() as i32 / 3);
            if !pits.is_empty() {
                gl.uniform3fv_with_f32_array(at("u_pits").as_ref(), &pits);
            }
            for (name, place) in [("u_water", 3), ("u_stones", 4), ("u_rock", 5), ("u_boards", 6)] {
                gl.uniform1i(at(name).as_ref(), place);
            }
            gl.uniform3f(at("u_sun").as_ref(), sun[0], sun[1], sun[2]);
            gl.uniform1f(at("u_bright").as_ref(), bright);
            let (eye, near) = if camera.angle > 0.0 { (camera.from, 1.0) } else { (camera.axes()[2].map(|v| -v), 0.0) };
            gl.uniform4f(at("u_eye").as_ref(), eye[0], eye[1], eye[2], near);
            let [right, _, _] = camera.axes();
            for (name, v) in [("u_from", camera.from), ("u_right", right), ("u_ahead", ahead)] {
                gl.uniform3f(at(name).as_ref(), v[0], v[1], v[2]);
            }
            let bend = if camera.angle > 0.0 { scene.air.bend } else { [0.0; 2] };
            gl.uniform2f(at("u_bend").as_ref(), bend[0], bend[1]);
            let (haze, start, end) = scene.air.haze.unwrap_or(([0.0; 4], 0.0, 1.0));
            gl.uniform4f(at("u_haze").as_ref(), haze[0], haze[1], haze[2], if scene.air.haze.is_some() { 1.0 } else { 0.0 });
            gl.uniform2f(at("u_hazy").as_ref(), start, end);
            gl.uniform1i(at("u_tints").as_ref(), 10);
            gl.active_texture(Gl::TEXTURE10);
            gl.bind_texture(Gl::TEXTURE_2D, Some(&self.tints.0));
            gl.uniform1i(at("u_lamps").as_ref(), 11);
            gl.active_texture(Gl::TEXTURE11);
            gl.bind_texture(Gl::TEXTURE_2D, Some(&self.lamps.0));
            gl.active_texture(Gl::TEXTURE0);
            let ([r, g, b, a], [left, far_edge, wide, deep], wet) = scene.dark.as_ref().map_or(([1.0, 1.0, 1.0, 0.0], [0.0, 0.0, 1.0, 1.0], 0.0), |d| (d.color, d.place, d.wet));
            gl.uniform4f(at("u_dark").as_ref(), r, g, b, a);
            gl.uniform4f(at("u_lamped").as_ref(), left, far_edge, 1.0 / wide, 1.0 / deep);
            gl.uniform2f(at("u_wet").as_ref(), wet, BRIGHTEST);
            gl.uniform1i(at("u_shades").as_ref(), 12);
            gl.active_texture(Gl::TEXTURE12);
            gl.bind_texture(Gl::TEXTURE_2D, Some(&self.shades.0));
            gl.active_texture(Gl::TEXTURE0);
            gl.uniform1i(at("u_digits").as_ref(), 13);
            gl.active_texture(Gl::TEXTURE13);
            gl.bind_texture(Gl::TEXTURE_2D, Some(self.digits.as_ref().unwrap_or(&self.shades.0)));
            gl.active_texture(Gl::TEXTURE0);
            gl.uniform1i(at("u_beams").as_ref(), scene.beams.len() as i32);
            for (i, b) in scene.beams.iter().enumerate() {
                let (sin, cos) = b.turn.sin_cos();
                for (name, v) in [("at", [b.at[0], b.at[1], b.at[2], b.wide]), ("way", [cos, -sin, sin, cos]), ("light", [b.light[0], b.light[1], b.light[2], b.reach]), ("ink", b.ink), ("line", if b.outline.is_some() { b.line } else { [0.0; 4] })] {
                    gl.uniform4fv_with_f32_array(at(&format!("u_beam_{name}[{i}]")).as_ref(), &v);
                }
                gl.uniform2f(at(&format!("u_beam_edge[{i}]")).as_ref(), b.soft, b.thick);
            }
            gl.uniform4f(at("u_sea").as_ref(), sea.color[0], sea.color[1], sea.color[2], if scene.air.sea.is_some() { 1.0 } else { 0.0 });
            gl.uniform3f(at("u_seas").as_ref(), sea.top, sea.deep, sea.light);
            let [x, z, wide, deep] = sea.tank.unwrap_or_default();
            gl.uniform4f(at("u_tank").as_ref(), x, z, wide / 2.0, deep / 2.0);
            match &scene.tints {
                Some(t) => {
                    gl.uniform4f(at("u_tinted").as_ref(), t.place[0], t.place[1], 1.0 / t.place[2], 1.0);
                    gl.uniform3f(at("u_gray").as_ref(), t.gray[0], t.gray[1], t.gray[2]);
                }
                None => gl.uniform4f(at("u_tinted").as_ref(), 0.0, 0.0, 1.0, 0.0),
            }
        }
        let at = |name: &str| self.program.at(gl, name);
        // What's not see-through: all that's kept, or all that isn't
        let solid = |kept: bool, time: f32, shells: u32| {
            matrices(&self.program, &seen, time, shells);
            gl.active_texture(Gl::TEXTURE0);
            gl.bind_texture(Gl::TEXTURE_2D, Some(&self.shadow.1));
            run(&self.program, &|r| r.clear == 0 && r.kept == kept, false);
            if let Some(ground) = ground.filter(|_| !kept) {
                ground.draw(gl, shells, &ground_seen, &ground_near);
                gl.use_program(Some(&self.program));
                gl.bind_vertex_array(Some(&self.layout));
            }
            // Grass and leaves stand up in layers, the tips first, since they hide most of what's under them
            let grown = |r: &Run| r.mesh % 2 == 1 && r.clear == 0 && r.kept == kept;
            if runs.iter().any(grown) {
                for shell in (1..=shells).rev() {
                    gl.uniform1f(at("u_shell").as_ref(), shell as f32 / shells as f32 * 0.95);
                    run(&self.program, &|r| grown(r) && (r.mesh / 2 != FAR_CROWN || (shells - shell).is_multiple_of(2)), false);
                }
                gl.uniform1f(at("u_shell").as_ref(), if shells == 0 { -1.0 } else { 0.0 });
            }
        };
        if let Some(kept) = self.kept.as_ref().filter(|_| keeping) {
            if fresh {
                // (In full detail, since it's drawn so seldom. Its grass can stand still where there's no sun, so that's drawn
                // again only when something else is in it)
                shade(&|r| r.kept, calm);
                for dim in if anew { &[true, false][..] } else { &[false] } {
                    gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&sheet.many));
                    clean();
                    sky();
                    gl.use_program(Some(&self.program));
                    gl.uniform1f(at("u_dim").as_ref(), f32::from(u8::from(*dim)));
                    solid(true, calm, SHELLS);
                    gl.bind_framebuffer(Gl::READ_FRAMEBUFFER, Some(&sheet.many));
                    gl.bind_framebuffer(Gl::DRAW_FRAMEBUFFER, Some(if *dim { &kept.shade.0 } else { &kept.frame }));
                    gl.blit_framebuffer(0, 0, size.0, size.1, 0, 0, size.0, size.1, if *dim { Gl::COLOR_BUFFER_BIT } else { Gl::COLOR_BUFFER_BIT | Gl::DEPTH_BUFFER_BIT }, Gl::NEAREST);
                    kept.finish(gl, if *dim { &kept.shade.0 } else { &kept.frame })?;
                }
            }
            shade(&|r| !r.kept, time);
            clean();
            gl.use_program(Some(&self.keep));
            gl.bind_vertex_array(Some(&self.plain));
            let at = |name: &str| self.keep.at(gl, name);
            for (unit, name, texture) in [(0, "u_shadow", &self.shadow.1), (7, "u_from", &kept.color), (8, "u_depth", &kept.depth), (9, "u_shade", &kept.shade.1)] {
                gl.active_texture(Gl::TEXTURE0 + unit);
                gl.bind_texture(Gl::TEXTURE_2D, Some(texture));
                gl.uniform1i(at(name).as_ref(), unit as i32);
            }
            gl.uniform_matrix4fv_with_f32_array(at("u_back").as_ref(), false, &undone(&seen));
            gl.uniform_matrix4fv_with_f32_array(at("u_lit").as_ref(), false, &lit);
            gl.disable(Gl::BLEND);
            gl.depth_func(Gl::ALWAYS);
            gl.draw_arrays(Gl::TRIANGLE_STRIP, 0, 4);
            gl.depth_func(Gl::LESS);
            gl.enable(Gl::BLEND);
            for unit in [7, 8, 9] {
                gl.active_texture(Gl::TEXTURE0 + unit);
                gl.bind_texture(Gl::TEXTURE_2D, None);
            }
            gl.active_texture(Gl::TEXTURE0);
            shade(&|_| true, time);
        } else {
            shade(&|_| true, time);
            clean();
            sky();
        }
        solid(false, time, self.shells);
        if runs.iter().any(|run| run.clear > 0) {
            // (Not on a device that's slow to draw)
            if self.shells > 0 {
                gl.bind_framebuffer(Gl::READ_FRAMEBUFFER, Some(&sheet.many));
                gl.bind_framebuffer(Gl::DRAW_FRAMEBUFFER, Some(&sheet.one));
                gl.blit_framebuffer(0, 0, size.0, size.1, 0, 0, size.0, size.1, Gl::COLOR_BUFFER_BIT, Gl::NEAREST);
                gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&sheet.many));
                gl.active_texture(Gl::TEXTURE7);
                gl.bind_texture(Gl::TEXTURE_2D, Some(&sheet.texture));
                gl.generate_mipmap(Gl::TEXTURE_2D);
                if let Some(skins) = &self.skins {
                    gl.use_program(Some(&skins.program));
                    gl.uniform1f(skins.program.at(gl, "u_soft").as_ref(), 1.0);
                    gl.use_program(Some(&self.program));
                }
                gl.uniform1f(at("u_soft").as_ref(), 1.0);
            }
            run(&self.program, &|run| run.clear > 0, false);
            gl.active_texture(Gl::TEXTURE7);
            gl.bind_texture(Gl::TEXTURE_2D, None);
            gl.active_texture(Gl::TEXTURE0);
        }
        gl.disable(Gl::DEPTH_TEST);
        if scene.air.sea.is_some() {
            gl.use_program(Some(&self.water));
            gl.bind_vertex_array(Some(&self.plain));
            let at = |name: &str| self.water.at(gl, name);
            let [right, up, _] = camera.axes();
            let across = if camera.angle > 0.0 { shadow_reach(&camera) } else { camera.wide };
            let gone = |way: [f32; 3]| (0..3).map(|i| camera.from[i] * way[i]).sum::<f32>() / across;
            gl.uniform1i(at("u_noise").as_ref(), 1);
            gl.uniform4f(at("u_sea").as_ref(), sea.color[0], sea.color[1], sea.color[2], sea.light);
            gl.uniform4f(at("u_where").as_ref(), gone(right), gone(up), height, sea.specks);
            gl.uniform1f(at("u_time").as_ref(), time);
            // (A tank's light and specks stay behind its front)
            let front = sea.tank.and_then(|[x, z, wide, deep]| Some((camera.place([x - wide / 2.0, 0.0, z + deep / 2.0], height)?, camera.place([x + wide / 2.0, sea.top, z + deep / 2.0], height)?)));
            if let Some((low, high)) = front {
                let dots = |x: f32, y: f32| ((x * size.0 as f32).round() as i32, ((1.0 - y / height) * size.1 as f32).round() as i32);
                let ((left, bottom), (right, top)) = (dots(low[0], low[1]), dots(high[0], high[1]));
                gl.enable(Gl::SCISSOR_TEST);
                gl.scissor(left, bottom, (right - left).max(0), (top - bottom).max(0));
            }
            gl.draw_arrays(Gl::TRIANGLE_STRIP, 0, 4);
            gl.disable(Gl::SCISSOR_TEST);
        }

        gl.bind_framebuffer(Gl::READ_FRAMEBUFFER, Some(&sheet.many));
        gl.bind_framebuffer(Gl::DRAW_FRAMEBUFFER, Some(&sheet.one));
        // (The shade where things meet goes when grass loses its first layers, on a device that's slow to draw)
        let shaded = self.shells >= SHELLS;
        gl.blit_framebuffer(0, 0, size.0, size.1, 0, 0, size.0, size.1, Gl::COLOR_BUFFER_BIT | if shaded { Gl::DEPTH_BUFFER_BIT } else { 0 }, Gl::NEAREST);
        gl.bind_vertex_array(Some(&self.plain));
        let [a, b, looked, across] = camera.lens(scene.air.haze.map_or(0.0, |(_, _, far)| far * 1.05));
        let (wide, high) = half(size);
        gl.viewport(0, 0, wide, high);
        gl.disable(Gl::BLEND);
        if shaded {
            let at = |name: &str| self.nooks.at(gl, name);
            gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&sheet.nooks.0));
            gl.use_program(Some(&self.nooks));
            gl.bind_texture(Gl::TEXTURE_2D, Some(&sheet.deep));
            gl.uniform1i(at("u_depth").as_ref(), 0);
            gl.uniform4f(at("u_lens").as_ref(), a, b, looked, across);
            let (start, end) = scene.air.haze.map_or((1e6, 2e6), |(_, start, end)| (start, end));
            gl.uniform2f(at("u_hazy").as_ref(), start, end);
            gl.draw_arrays(Gl::TRIANGLE_STRIP, 0, 4);
        }
        // Then what's soft, at half the size, and all of it together
        gl.bind_texture(Gl::TEXTURE_2D, Some(&sheet.texture));
        gl.generate_mipmap(Gl::TEXTURE_2D);
        for (program, frame, name, texture) in [(&self.soft, Some(&sheet.soft.0), "u_nooks", &sheet.nooks.1), (&self.copy, None, "u_soft", &sheet.soft.1)] {
            let at = |name: &str| program.at(gl, name);
            if frame.is_none() {
                gl.enable(Gl::BLEND);
                gl.viewport(0, 0, size.0, size.1);
            }
            gl.bind_framebuffer(Gl::FRAMEBUFFER, frame);
            gl.use_program(Some(program));
            for (unit, name, texture) in [(8, "u_depth", &sheet.deep), (7, name, texture), (0, "u_from", &sheet.texture)] {
                gl.active_texture(Gl::TEXTURE0 + unit);
                gl.bind_texture(Gl::TEXTURE_2D, Some(texture));
                gl.uniform1i(at(name).as_ref(), unit as i32);
            }
            gl.uniform4f(at("u_lens").as_ref(), a, b, looked, across);
            gl.uniform1f(at("u_shaded").as_ref(), f32::from(u8::from(shaded)));
            gl.draw_arrays(Gl::TRIANGLE_STRIP, 0, 4);
        }
        // (Or the next frame would draw on what it's still ready to read)
        for unit in [8, 7] {
            gl.active_texture(Gl::TEXTURE0 + unit);
            gl.bind_texture(Gl::TEXTURE_2D, None);
        }
        gl.active_texture(Gl::TEXTURE0);
        Ok(())
    }

    /// The scene as the sun sees it: what's around where the camera looks.
    fn sunlight(&self, scene: &Scene, sun: [f32; 3]) -> [f32; 16] {
        let camera = scene.camera;
        let reach = shadow_reach(&camera);
        let far = reach * 2.0;
        let from = std::array::from_fn(|i| camera.to[i] + sun[i] * far);
        // (A camera sees from 0 to 6 times as far as what it looks at, so this one looks further than it needs)
        Camera { from, to: camera.to, angle: 0.0, wide: reach * 2.0, up: fabric_engine_web::UPRIGHT }.matrix(1.0, 0.0)
    }
}

fn half((wide, high): (i32, i32)) -> (i32, i32) {
    ((wide + 1) / 2, (high + 1) / 2)
}

/// Somewhere to draw how far things are from the sun.
fn shadow_map(gl: &Gl) -> Result<(WebGlFramebuffer, WebGlTexture), JsValue> {
    let none = || JsValue::from("WebGL2 has no room for shadows");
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
    Ok((frame, texture))
}

impl Kept {
    fn new(gl: &Gl, size: (i32, i32)) -> Result<Self, JsValue> {
        let none = || JsValue::from("WebGL2 has no room to draw on");
        let frame = gl.create_framebuffer().ok_or_else(none)?;
        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&frame));
        let texture = |format: u32, place: u32| {
            let texture = gl.create_texture().ok_or_else(none)?;
            gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
            gl.tex_storage_2d(Gl::TEXTURE_2D, 1, format, size.0, size.1);
            for name in [Gl::TEXTURE_MIN_FILTER, Gl::TEXTURE_MAG_FILTER] {
                gl.tex_parameteri(Gl::TEXTURE_2D, name, Gl::NEAREST as i32);
            }
            gl.framebuffer_texture_2d(Gl::FRAMEBUFFER, place, Gl::TEXTURE_2D, Some(&texture), 0);
            Ok::<_, JsValue>(texture)
        };
        let (color, depth) = (texture(Gl::RGBA8, Gl::COLOR_ATTACHMENT0)?, texture(Gl::DEPTH_COMPONENT24, Gl::DEPTH_ATTACHMENT)?);
        let dim = gl.create_framebuffer().ok_or_else(none)?;
        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&dim));
        let shade = (dim, texture(Gl::RGBA8, Gl::COLOR_ATTACHMENT0)?);
        let dot = gl.create_buffer().ok_or_else(none)?;
        gl.bind_buffer(Gl::PIXEL_PACK_BUFFER, Some(&dot));
        gl.buffer_data_with_i32(Gl::PIXEL_PACK_BUFFER, 4, Gl::STREAM_READ);
        gl.bind_buffer(Gl::PIXEL_PACK_BUFFER, None);
        Ok(Self { size, frame, color, depth, shade, things: Keys::default(), seen: None, at: 0.0, dot })
    }

    /// Has the copy from the sheet of many samples made before anything else is drawn on that sheet. On Vulkan, Chromium puts
    /// such a copy off until it's done drawing on the sheet. When no shadows are drawn in between, that's after the sheet was
    /// cleared again, so the copy came out empty, and everything that doesn't move was gone until the next one. `flush` and
    /// `finish` are put off the same way, but the copy has to be there to read a dot of it. Nothing waits for that dot.
    fn finish(&self, gl: &Gl, copy: &WebGlFramebuffer) -> Result<(), JsValue> {
        gl.bind_framebuffer(Gl::READ_FRAMEBUFFER, Some(copy));
        gl.bind_buffer(Gl::PIXEL_PACK_BUFFER, Some(&self.dot));
        let read = gl.read_pixels_with_i32(0, 0, 1, 1, Gl::RGBA, Gl::UNSIGNED_BYTE, 0);
        gl.bind_buffer(Gl::PIXEL_PACK_BUFFER, None);
        read
    }
}

/// The matrix that undoes another.
fn undone(m: &[f32; 16]) -> [f32; 16] {
    // (Its rows beside those of a matrix that does nothing, worked on until the two have changed places)
    let mut rows: [[f64; 8]; 4] = std::array::from_fn(|r| std::array::from_fn(|c| if c < 4 { f64::from(m[c * 4 + r]) } else { f64::from(u8::from(c - 4 == r)) }));
    for i in 0..4 {
        let best = (i..4).max_by(|a, b| rows[*a][i].abs().total_cmp(&rows[*b][i].abs())).unwrap_or(i);
        rows.swap(i, best);
        let by = rows[i][i];
        rows[i] = rows[i].map(|v| v / by);
        for r in (0..4).filter(|r| *r != i) {
            let by = rows[r][i];
            rows[r] = std::array::from_fn(|c| rows[r][c] - by * rows[i][c]);
        }
    }
    std::array::from_fn(|i| rows[i % 4][4 + i / 4] as f32)
}

/// How far around where the camera looks there are shadows.
fn shadow_reach(camera: &fabric_engine_web::Camera) -> f32 {
    let away: f32 = (0..3).map(|i| (camera.from[i] - camera.to[i]).powi(2)).sum::<f32>().sqrt();
    if camera.angle > 0.0 { (camera.angle.to_radians() / 2.0).tan() * away * 2.4 } else { camera.wide * 1.5 }
}

/// Soft random spots, 64 to a side, that join up at the edges.
pub fn noise(gl: &Gl) -> Result<WebGlTexture, JsValue> {
    const SPOTS: usize = 64;
    const EACH_SPOT: usize = 4;
    const SIDE: usize = SPOTS * EACH_SPOT;
    let mut random = fabric_engine_web::Random::new(7);
    let spots: Vec<f32> = (0..SPOTS * SPOTS).map(|_| random.part() as f32).collect();
    let spot = |x: usize, y: usize| spots[y % SPOTS * SPOTS + x % SPOTS];
    let soft = |v: usize| {
        let part = (v % EACH_SPOT) as f32 / EACH_SPOT as f32;
        (v / EACH_SPOT, part * part * (3.0 - 2.0 * part))
    };
    let mix = |a: f32, b: f32, part: f32| a + (b - a) * part;
    let dots: Vec<u8> = (0..SIDE * SIDE).map(|i| {
        let ((x, across), (y, down)) = (soft(i % SIDE), soft(i / SIDE));
        (mix(mix(spot(x, y), spot(x + 1, y), across), mix(spot(x, y + 1), spot(x + 1, y + 1), across), down) * 255.0) as u8
    }).collect();
    let texture = gl.create_texture().ok_or("WebGL2 has no room for solid things")?;
    gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
    gl.pixel_storei(Gl::UNPACK_ALIGNMENT, 1);
    gl.tex_image_2d_with_i32_and_i32_and_i32_and_format_and_type_and_opt_u8_array(Gl::TEXTURE_2D, 0, Gl::R8 as i32, SIDE as i32, SIDE as i32, 0, Gl::RED, Gl::UNSIGNED_BYTE, Some(&dots))?;
    gl.generate_mipmap(Gl::TEXTURE_2D);
    gl.tex_parameteri(Gl::TEXTURE_2D, Gl::TEXTURE_MIN_FILTER, Gl::LINEAR_MIPMAP_LINEAR as i32);
    gl.tex_parameteri(Gl::TEXTURE_2D, Gl::TEXTURE_MAG_FILTER, Gl::LINEAR as i32);
    Ok(texture)
}

/// Room for how much color, or what light, each part of a scene has.
fn tints(gl: &Gl, format: u32, side: usize) -> Result<WebGlTexture, JsValue> {
    let texture = gl.create_texture().ok_or("WebGL2 has no room for solid things")?;
    gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
    gl.tex_storage_2d(Gl::TEXTURE_2D, 1, format, side as i32, side as i32);
    for (name, value) in [(Gl::TEXTURE_MIN_FILTER, Gl::LINEAR), (Gl::TEXTURE_MAG_FILTER, Gl::LINEAR), (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE), (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE)] {
        gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
    }
    Ok(texture)
}

/// The pictures by their place in `Solids::pictures`: a name to keep each by, how it's painted, and how wide it is.
type Paint = (&'static str, fn() -> Vec<u8>, usize);
const PICTURES: [Paint; 5] = [("turf", paint::tufts, paint::TURF), ("water", paint::water, paint::WATER), ("stones", paint::stones, paint::TURF), ("rock", paint::rock, paint::TURF), ("boards", paint::boards, paint::TURF)];

/// A picture that repeats, four numbers to a dot, sharp even where it's seen from the side. Painting one takes a while, and
/// each game has a worker of its own, so the page keeps them: the worker has those painted for games before this one in
/// `pictures`, and gives a new one to `keepPicture` (src-js/game-worker.js).
fn painted(gl: &Gl, which: usize) -> Result<WebGlTexture, JsValue> {
    let (name, paint, side) = PICTURES[which];
    let global = js_sys::global();
    let get = |from: &JsValue, name: &str| js_sys::Reflect::get(from, &name.into()).unwrap_or(JsValue::UNDEFINED);
    let kept = get(&global, "pictures");
    let there = get(&kept, name).dyn_into::<js_sys::Uint8Array>().ok().filter(|dots| dots.length() as usize == side * side * 4);
    let (dots, new) = there.map_or_else(|| (js_sys::Uint8Array::from(paint().as_slice()), true), |dots| (dots, false));
    const SLANTED: u32 = 0x84FE;
    let texture = gl.create_texture().ok_or("WebGL2 has no room for solid things")?;
    gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
    gl.tex_image_2d_with_i32_and_i32_and_i32_and_format_and_type_and_opt_array_buffer_view(Gl::TEXTURE_2D, 0, Gl::RGBA8 as i32, side as i32, side as i32, 0, Gl::RGBA, Gl::UNSIGNED_BYTE, Some(&dots))?;
    gl.generate_mipmap(Gl::TEXTURE_2D);
    gl.tex_parameteri(Gl::TEXTURE_2D, Gl::TEXTURE_MIN_FILTER, Gl::LINEAR_MIPMAP_LINEAR as i32);
    gl.tex_parameteri(Gl::TEXTURE_2D, Gl::TEXTURE_MAG_FILTER, Gl::LINEAR as i32);
    if gl.get_extension("EXT_texture_filter_anisotropic")?.is_some() {
        gl.tex_parameteri(Gl::TEXTURE_2D, SLANTED, 4);
    }
    if !new {
        // (The graphics card has it now)
        js_sys::Reflect::delete_property(kept.unchecked_ref::<js_sys::Object>(), &name.into()).ok();
    } else if let Ok(keep) = get(&global, "keepPicture").dyn_into::<js_sys::Function>() {
        keep.call2(&JsValue::NULL, &name.into(), &dots).ok();
    }
    Ok(texture)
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
fn block(out: &mut Vec<f32>, cuts: usize) {
    // Steps across one side: the first half belongs to one corner, and the rest to the other.
    let steps: Vec<(f32, f32)> = [-1.0, 1.0].iter().flat_map(|&end| (0..=cuts).map(move |i| (if end < 0.0 { i as f32 / cuts as f32 - 1.0 } else { i as f32 / cuts as f32 }, end))).collect();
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

/// The leaves of a tree: a ball that bulges in clumps. Its corner is the place, and its way is how it faces there.
fn crown(out: &mut Vec<f32>, cuts: usize) {
    const CLUMPS: usize = 15;
    // (Spread evenly around, then nudged, some bigger than others)
    let clumps: Vec<([f32; 3], f32, f32)> = (0..CLUMPS).map(|i| {
        let luck = |n: f32| ((i as f32 * 12.99 + n * 78.23).sin() * 43758.547).rem_euclid(1.0);
        let up = 1.0 - (i as f32 + 0.5) * 2.0 / CLUMPS as f32;
        let (sin, cos) = (i as f32 * 2.399_963 + (luck(1.0) - 0.5) * 0.5).sin_cos();
        let out = (1.0 - up * up).sqrt();
        (unit([cos * out, up + (luck(2.0) - 0.5) * 0.2, sin * out]), 0.52 + 0.2 * luck(3.0), 0.9 + 0.12 * luck(4.0))
    }).collect();
    let far = |way: [f32; 3]| {
        clumps.iter().map(|&(at, wide, high)| {
            let off = (0..3).map(|k| at[k] * way[k]).sum::<f32>().clamp(-1.0, 1.0).acos() / wide;
            0.64 + (high - 0.64) * (1.0 - off * off).max(0.0).sqrt()
        }).fold(0.64, f32::max)
    };
    let place = |way: [f32; 3]| { let far = far(way); way.map(|v| v * far) };
    let point = |way: [f32; 3]| {
        // (It faces across the slope a little to each side)
        let side = unit(fabric_engine_web::cross(way, if way[1].abs() > 0.9 { [1.0, 0.0, 0.0] } else { [0.0, 1.0, 0.0] }));
        let other = fabric_engine_web::cross(way, side);
        let near = |to: [f32; 3], much: f32| place(unit(std::array::from_fn(|k| way[k] + to[k] * much)));
        let along = |to: [f32; 3]| { let (a, b) = (near(to, 0.07), near(to, -0.07)); [a[0] - b[0], a[1] - b[1], a[2] - b[2]] };
        let faces = unit(fabric_engine_web::cross(along(side), along(other)));
        let out: f32 = (0..3).map(|k| faces[k] * way[k]).sum();
        (faces.map(|v| if out < 0.0 { -v } else { v }), place(way))
    };
    let steps: Vec<f32> = (0..=cuts * 2).map(|i| ((i as f32 / cuts as f32 - 1.0) * std::f32::consts::FRAC_PI_4).tan()).collect();
    for axis in 0..3 {
        for side in [-1.0, 1.0] {
            let corner = |a: f32, b: f32| {
                let mut way = [0.0; 3];
                (way[axis], way[(axis + 1) % 3], way[(axis + 2) % 3]) = (side, a, b);
                point(unit(way))
            };
            for a in steps.windows(2) {
                for b in steps.windows(2) {
                    square(out, [corner(a[0], b[0]), corner(a[1], b[0]), corner(a[0], b[1]), corner(a[1], b[1])]);
                }
            }
        }
    }
}

/// A box with sharp edges, which takes only twelve triangles.
fn sharp(out: &mut Vec<f32>) {
    for axis in 0..3 {
        for side in [-1.0, 1.0] {
            let point = |a: f32, b: f32| {
                let (mut way, mut corner) = ([0.0; 3], [0.0; 3]);
                (way[axis], corner[axis]) = (side, side);
                (corner[(axis + 1) % 3], corner[(axis + 2) % 3]) = (a, b);
                (way, corner)
            };
            square(out, [point(-1.0, -1.0), point(1.0, -1.0), point(-1.0, 1.0), point(1.0, 1.0)]);
        }
    }
}

/// Which way corner `i` of a post is. One with six sides has a corner toward the player.
fn corner(i: usize, around: usize) -> [f32; 2] {
    let (sin, cos) = (std::f32::consts::TAU * (i as f32 / around as f32 + 0.25)).sin_cos();
    [cos, sin]
}

/// A post with sharp edges.
fn sharp_can(out: &mut Vec<f32>, around: usize) {
    for i in 0..around {
        let ([ax, az], [bx, bz]) = (corner(i, around), corner(i + 1, around));
        // (Six sides are flat, and more are one round one)
        let flat = [(ax + bx) / 2.0, (az + bz) / 2.0].map(|v| v / (std::f32::consts::PI / around as f32).cos());
        let side = |[x, z]: [f32; 2], y: f32| (if around > 6 { [x, 0.0, z] } else { [flat[0], 0.0, flat[1]] }, [x, y, z]);
        square(out, [side([ax, az], -1.0), side([bx, bz], -1.0), side([ax, az], 1.0), side([bx, bz], 1.0)]);
        for y in [-1.0, 1.0] {
            for corner in [[0.0, y, 0.0], [ax, y, az], [bx, y, bz]] {
                out.extend([0.0, y, 0.0]);
                out.extend(corner);
            }
        }
    }
}

/// A fish that looks along Z, in a box from -1 to 1: a round body to its tail, and thin fins.
fn fish(out: &mut Vec<f32>, along: usize, around: usize) {
    const ROOT: f32 = -0.56;
    // How wide the body is at a part of the way from its nose to its tail
    let body = |part: f32| (1.0 - (1.0 - (part * 2.4).min(1.0)).powi(2)).sqrt() * (1.0 - 0.80 * ((part - 0.34).max(0.0) / 0.66).powf(1.35));
    let point = |i: usize, k: usize| {
        let part = i as f32 / along as f32;
        // (Closer together at the nose, which is round)
        let part = part * part * 0.45 + part * 0.55;
        let (sin, cos) = (std::f32::consts::TAU * k as f32 / around as f32).sin_cos();
        let wide = body(part);
        let slope = (body((part + 0.02).min(1.0)) - body((part - 0.02).max(0.0))) / 0.04 / (1.0 - ROOT);
        let way = if i == 0 { [0.0, 0.0, 1.0] } else { unit([sin, cos, slope.clamp(-3.0, 3.0)]) };
        (way, [sin * wide, cos * wide * 0.76, 1.0 - part * (1.0 - ROOT)])
    };
    for i in 0..along {
        for k in 0..around {
            square(out, [point(i, k), point(i + 1, k), point(i, k + 1), point(i + 1, k + 1)]);
        }
    }
    // Fins, a sheet to each side: the tail's two halves, the back, and the belly
    let fins = [
        [[0.13, ROOT + 0.04], [-0.13, ROOT + 0.04], [0.92, -1.0], [0.0, -0.80]],
        [[0.13, ROOT + 0.04], [-0.13, ROOT + 0.04], [0.0, -0.80], [-0.92, -1.0]],
        [[0.70, 0.36], [0.50, -0.30], [1.0, 0.02], [0.84, -0.40]],
        [[-0.70, 0.22], [-0.56, -0.12], [-1.0, -0.12], [-0.90, -0.30]],
    ];
    for fin in fins {
        for side in [-1.0, 1.0] {
            square(out, fin.map(|[y, z]| ([side, 0.0, 0.0], [side * 0.03, y, z])));
        }
    }
}

/// A round stem from the bottom of its box to the top, cut across often enough to bend, with a round tip.
fn stalk(out: &mut Vec<f32>, along: usize, around: usize) {
    let point = |i: usize, k: usize| {
        let (sin, cos) = (std::f32::consts::TAU * k as f32 / around as f32).sin_cos();
        // (The last two cuts make its tip)
        let (y, wide, up) = match along - i {
            0 => (1.0, 0.0, 1.0),
            1 => (0.955, 0.78, 0.6),
            _ => (i as f32 / (along - 2) as f32 * 1.86 - 1.0, 1.0, 0.0),
        };
        let out = if up == 1.0 { 0.0 } else { 1.0 };
        (unit([cos * out, up, sin * out]), [cos * wide, y, sin * wide])
    };
    for i in 0..along {
        for k in 0..around {
            square(out, [point(i, k), point(i, k + 1), point(i + 1, k), point(i + 1, k + 1)]);
        }
    }
}

/// A flat sheet, across from -1 to 1 and along from 0 to 1, which is bent where it's drawn.
fn sheet(out: &mut Vec<f32>, across: usize, along: usize) {
    let point = |i: usize, k: usize| ([0.0, 1.0, 0.0], [i as f32 / across as f32 * 2.0 - 1.0, k as f32 / along as f32, 0.0]);
    for i in 0..across {
        for k in 0..along {
            square(out, [point(i, k), point(i + 1, k), point(i, k + 1), point(i + 1, k + 1)]);
        }
    }
}

/// A star with a raised middle on both sides.
fn star(out: &mut Vec<f32>) {
    const RIM: f32 = 0.3;
    let edge = |i: usize, z: f32| {
        let (sin, cos) = (std::f32::consts::PI * i as f32 / 5.0).sin_cos();
        let far = if i % 2 == 0 { 1.0 } else { 0.52 };
        [sin * far, cos * far, z]
    };
    let mut flat = |a: [f32; 3], b: [f32; 3], c: [f32; 3]| {
        // (Its depth is about a third of its width, which the way each side faces allows for)
        let thin = |p: [f32; 3]| [p[0], p[1], p[2] * 0.35];
        let sub = |p: [f32; 3], q: [f32; 3]| [p[0] - q[0], p[1] - q[1], p[2] - q[2]];
        let mut way = unit(fabric_engine_web::cross(sub(thin(b), thin(a)), sub(thin(c), thin(a))));
        let middle: f32 = (0..3).map(|i| way[i] * (thin(a)[i] + thin(b)[i] + thin(c)[i])).sum();
        if middle < 0.0 {
            way = way.map(|v| -v);
        }
        for corner in [a, b, c] {
            out.extend(way);
            out.extend(corner);
        }
    };
    for i in 0..10 {
        for side in [-1.0, 1.0] {
            flat([0.0, 0.0, side], edge(i, RIM * side), edge(i + 1, RIM * side));
        }
        flat(edge(i, RIM), edge(i + 1, RIM), edge(i, -RIM));
        flat(edge(i + 1, RIM), edge(i + 1, -RIM), edge(i, -RIM));
    }
}

/// A post with rounded ends, round or with six sides.
fn can(out: &mut Vec<f32>, cuts: usize, around: usize) {
    // From the middle of the bottom, up the side, to the middle of the top: how far out, and which way it faces.
    let mut profile = vec![(0.0, -1.0, 0.0, -1.0)];
    for end in [-1.0f32, 1.0] {
        for i in 0..=cuts {
            let angle = std::f32::consts::FRAC_PI_2 * (i as f32 / cuts as f32 - if end < 0.0 { 1.0 } else { 0.0 });
            profile.push((1.0, end, angle.cos(), angle.sin()));
        }
    }
    profile.push((0.0, 1.0, 0.0, 1.0));
    let point = |i: usize, (far, end, out, up): (f32, f32, f32, f32)| {
        let [cos, sin] = corner(i, around);
        ([cos * out, up, sin * out], [cos * far, end, sin * far])
    };
    for i in 0..around {
        for part in profile.windows(2) {
            square(out, [point(i, part[0]), point(i + 1, part[0]), point(i, part[1]), point(i + 1, part[1])]);
        }
    }
}
