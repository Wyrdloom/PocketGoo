use crate::{renderer::program, shaders::FACE};
use fabric_engine_web::{Camera, Form, Look, Scene};
use wasm_bindgen::JsValue;
use web_sys::{WebGl2RenderingContext as Gl, WebGlBuffer, WebGlFramebuffer, WebGlProgram, WebGlRenderbuffer, WebGlTexture, WebGlVertexArrayObject};

/// Numbers sent for each solid: its place, size, color, turns, shape, and face.
const EACH: usize = 24;
/// How many fours of them there are.
const PARTS: u32 = EACH as u32 / 4;
/// How finely curves are cut, for each quarter turn, near and far away.
const FINE: usize = 7;
const COARSE: usize = 3;
const SHADOW: i32 = 2048;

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
out vec3 v_way;
out vec3 v_place;
out vec4 v_shade;
flat out vec4 v_color;
out vec3 v_from; // the way from a goo's middle, in its own turn
flat out vec4 v_goo;
flat out vec4 v_face;
flat out vec2 v_look; // what it's made of, and how far that has flowed
out vec3 v_grain; // the place on it, the long way first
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
    float form = mod(a_at.w, 8.0);
    v_look = vec2(floor(a_at.w / 8.0), a_goo.x);
    v_from = a_way;
    bool goo_like = form > 2.5 && form < 3.5;
    v_goo = goo_like ? a_goo : vec4(form, 0.0, -2.0, 0.0); // (its form, when it's no goo)
    v_face = a_face;
    vec3 half_size = max(a_size.xyz * 0.5, 0.00001);
    float edge = min(a_size.w, min(half_size.x, min(half_size.y, half_size.z)));
    vec3 at, way = a_way;
    if (form > 0.5 && form < 1.5) { // a ball
        at = a_way * half_size;
        way = a_way / half_size;
    } else if (goo_like) {
        at = goo(a_way) * half_size;
        // (Its shape has no simple slope, so look a little to each side)
        vec3 side = normalize(cross(a_way, abs(a_way.y) > 0.9 ? vec3(1, 0, 0) : vec3(0, 1, 0)));
        vec3 other = cross(a_way, side);
        way = cross(goo(normalize(a_way + side * 0.04)) * half_size - at, goo(normalize(a_way + other * 0.04)) * half_size - at);
        if (dot(way, a_way) < 0.0) way = -way;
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
        }
        if (form > 1.5 && form < 2.5) { // a can, narrower or wider at the top
            float part = at.y / (half_size.y * 2.0) + 0.5;
            at.xz *= mix(1.0, a_turn.w, part);
            if (abs(way.y) < 0.999) way.y += (1.0 - a_turn.w) * half_size.x / (half_size.y * 2.0);
        }
    }
    vec3 size = a_size.xyz;
    if (v_look.x > 2.5 && v_look.x < 3.5 && form > 0.5) { // the crown of a tree or a bush, in the wind
        float gust = sin(u_time * 1.1 - a_at.x * 0.7 + a_at.z * 0.5) + 0.4 * sin(u_time * 2.3 - a_at.x * 1.9);
        at.x += half_size.y * 0.05 * gust * (1.0 + at.y / half_size.y);
        at.y += half_size.y * 0.025 * sin(u_time * 1.7 + a_at.x + at.x * 2.0 / half_size.x);
    }
    v_grain = (size.x >= size.y && size.x >= size.z ? at.xyz : size.y >= size.z ? at.yzx : at.zxy) + fract(a_at.xyz * vec3(0.37, 0.71, 0.53)) * 17.0;
    mat3 turn = turned(a_turn.xyz);
    v_place = a_at.xyz + turn * at;
    v_way = turn * way;
    v_color = a_color;
    v_shade = u_lit * vec4(v_place, 1.0);
    float far = max(dot(v_place - u_from, u_ahead), 0.0);
    gl_Position = u_seen * vec4(v_place + (u_right * u_bend.x + vec3(0.0, u_bend.y, 0.0)) * far * far, 1.0);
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
flat in vec2 v_look;
in vec3 v_grain;
uniform vec4 u_haze; // its color, and 1 when there is some
uniform vec2 u_hazy; // where it starts, and where it hides everything
uniform float u_time;
uniform sampler2D u_noise;
uniform sampler2DShadow u_shadow;
uniform vec3 u_sun;
uniform vec4 u_eye; // the camera, or the way to it when w is 0
out vec4 o_color;
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
// (From a picture made once, since a phone is slow to work it out for every dot)
float noise(vec2 p) { return texture(u_noise, p / 64.0).r; }
float rough(vec2 at) { return noise(at * 1.7) * 0.5 + noise(at * 4.9) * 0.3 + noise(at * 13.0) * 0.2; }
// What it's made of, drawn on its color. It also tips the way the surface faces, so light picks out its grain and joints.
vec3 made_of(vec3 color, inout vec3 way) {
    vec3 side = abs(way);
    bool top = side.y > side.x && side.y > side.z, across = side.x > side.z;
    vec2 tip = vec2(0.0), at = top ? v_place.xz : across ? v_place.zy : v_place.xy;
    const vec2 STEP = vec2(0.03, 0.0);
    if (v_look.x > 6.5) { // a road, with fine grit in it
        float grit = noise(at * 46.0) * 0.6 + noise(at * 97.0) * 0.4;
        float near = smoothstep(0.03, 0.008, fwidth(at.x) + fwidth(at.y));
        way = normalize(way + vec3(grit - 0.5, 0.0, 0.5 - grit) * 0.4 * near);
        return color * (0.84 + 0.26 * rough(at * 0.7)) * mix(1.0, 0.72 + 0.56 * grit, near);
    }
    if (v_look.x < 1.5) { // boards of wood, with their grain the long way
        vec2 long_way = vec2(v_grain.x, v_grain.y + v_grain.z);
        float bend = noise(long_way * vec2(0.9, 2.0)) * 2.0;
        float grain = noise(vec2(long_way.x * 1.4, long_way.y * 17.0 + bend)) * 0.6 + noise(vec2(long_way.x * 4.0, long_way.y * 48.0 + bend * 2.0)) * 0.4;
        float ring = smoothstep(0.35, 0.75, noise(vec2(long_way.x * 0.6, long_way.y * 5.0 + bend)));
        way = normalize(way + (grain - 0.5) * 0.22);
        return color * (0.66 + 0.5 * grain) * mix(vec3(1.06), vec3(0.8, 0.74, 0.7), ring * 0.6);
    }
    if (v_look.x < 2.5) {
        float wide = rough(at);
        tip = vec2(rough(at + STEP) - wide, rough(at + STEP.yx) - wide) * 5.0;
        if (v_goo.x < 0.5) { // cut stones, laid in rows
            vec2 cell = at / vec2(1.05, 0.52);
            cell.x += 0.5 * mod(floor(cell.y), 2.0) + 0.1 * noise(vec2(floor(cell.y) * 5.0, 1.0));
            vec2 part = fract(cell) - 0.5, size = vec2(1.05, 0.52);
            vec2 near = (0.5 - abs(part)) * size;
            float joint = min(near.x, near.y) + (wide - 0.5) * 0.03;
            float soft = max(fwidth(at.x) + fwidth(at.y), 0.004);
            float seen = smoothstep(0.35, 0.08, soft);
            vec2 out_way = near.x < near.y ? vec2(sign(part.x), 0.0) : vec2(0.0, sign(part.y));
            tip -= out_way * 0.75 * seen * smoothstep(0.07, 0.02, joint) * -1.0;
            float tone = 0.86 + 0.3 * hash(floor(cell));
            color *= mix(1.0, tone * mix(0.5, 1.0, smoothstep(0.004, 0.022 + soft, joint)), seen);
            wide = mix(wide, 0.5, 0.35);
        } else { // rock, in layers
            float layer = noise(vec2(at.x * 0.9, at.y * 4.5));
            wide = mix(wide, layer, 0.45);
            tip.y += (noise(vec2(at.x * 0.9, (at.y + 0.03) * 4.5)) - layer) * 3.0;
        }
        color *= (0.72 + 0.58 * wide) * mix(vec3(0.93, 0.93, 1.04), vec3(1.06, 1.03, 0.95), wide);
    } else if (v_look.x < 3.5) { // grass, in tufts, with blades that catch the light
        float patches = noise(at * 0.8) * 0.6 + noise(at * 2.3) * 0.4;
        // (Wind bends it in gusts that run over the ground)
        float gust = noise(at * 0.45 + vec2(-u_time * 0.5, u_time * 0.18));
        vec2 leaning = at + (noise(at * 3.0) - 0.5) * 0.35 + vec2(1.0, 0.3) * (0.05 * sin(u_time * 1.6 - at.x * 1.4 + at.y * 0.6) + gust * 0.12);
        float blades = noise(leaning * vec2(34.0, 15.0)) * 0.6 + noise(leaning * vec2(17.0, 38.0) + 5.0) * 0.4;
        float near = smoothstep(0.09, 0.02, fwidth(at.x) + fwidth(at.y));
        tip = vec2(noise((leaning + STEP) * vec2(34.0, 15.0)) - noise(leaning * vec2(34.0, 15.0)), blades - 0.5) * 0.9 * near;
        color *= mix(vec3(0.7, 0.83, 0.62), vec3(1.2, 1.12, 0.82), patches);
        color *= mix(1.0, 0.66 + 0.72 * blades, near);
        color *= 0.96 + 0.14 * smoothstep(0.5, 0.8, gust);
        color += vec3(0.16, 0.17, 0.02) * smoothstep(0.66, 0.9, blades) * near;
    } else { // water, in ripples that run the way it flows
        at = side.y > 0.6 ? v_place.xz : vec2(across ? v_place.z : v_place.x, -v_place.y);
        at.x += 0.12 * sin(u_time * 0.8 + at.y * 1.7);
        float run = v_look.y + u_time * 0.12;
        vec2 slow = vec2(at.x * 1.6, at.y * 0.55 - run), fast = vec2(at.x * 4.6, at.y * 1.5 - run * 1.8);
        float ripple = noise(slow) * 0.6 + noise(fast) * 0.4;
        tip = vec2(noise(slow + vec2(0.3, 0.0)) - noise(slow) + (noise(fast + vec2(0.3, 0.0)) - noise(fast)) * 0.7, ripple - 0.5) * 1.1;
        float lines = 1.0 - abs(noise(slow * 1.6 + ripple) * 2.0 - 1.0);
        color = mix(color * vec3(0.55, 0.72, 0.86), color * 1.15 + 0.06, ripple);
        color = mix(color, vec3(0.93, 0.99, 1.0), 0.55 * smoothstep(0.9, 0.99, lines) + 0.35 * smoothstep(0.7, 0.85, ripple));
    }
    way = normalize(way - (top ? vec3(tip.x, 0.0, tip.y) : across ? vec3(0.0, tip.y, tip.x) : vec3(tip, 0.0)));
    return color;
}
float lit_by_sun() {
    vec3 at = v_shade.xyz * 0.5 + 0.5;
    if (any(greaterThan(abs(at - 0.5), vec3(0.499)))) return 1.0;
    float sum = 0.0;
    for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) sum += texture(u_shadow, vec3(at.xy + vec2(x, y) * 1.7 / 2048.0, at.z - 0.002));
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
    // (See-through things show only their near side, so what's inside them doesn't)
    if (v_color.a < 0.99 && dot(way, eye) < 0.0) discard;
    float solid = v_color.a;
    vec3 color = v_color.rgb;
    bool jelly = goo || (v_look.x > 4.5 && v_look.x < 5.5);
    float shadow = lit_by_sun();
    if (v_look.x > 6.5 || (v_look.x > 0.5 && v_look.x < 4.5)) color = made_of(color, way);
    float facing = max(dot(way, u_sun), 0.0);
    float sun = facing * mix(1.0, shadow, smoothstep(0.0, 0.15, facing));
    if (v_look.x > 5.5 && v_look.x < 6.5) {
        color = color * 1.12 + 0.35 * pow(max(dot(way, eye), 0.0), 3.0) * color;
    } else {
        // Sky from above, warmth from the ground, sun, and shine.
        vec3 around = mix(vec3(0.42, 0.37, 0.42), vec3(0.60, 0.66, 0.80), way.y * 0.5 + 0.5);
        float shine = pow(max(dot(way, normalize(u_sun + eye)), 0.0), 48.0) * min(sun * 2.0, 1.0);
        float rim = pow(1.0 - max(dot(way, eye), 0.0), 3.0);
        if (jelly) {
            // Light goes some way into goo, so its shaded side glows, most of all near its foot, and its skin is wet.
            float through = pow(max(dot(-eye, normalize(u_sun * -0.6 + way * 0.8)) * 0.5 + 0.5, 0.0), 2.0);
            float low = smoothstep(0.35, -0.9, v_from.y);
            if (!goo) low *= 0.6;
            vec3 deep = color * mix(vec3(1.0), color, 0.35);
            vec3 back = reflect(-eye, way);
            color = deep * (around * 0.92 + vec3(0.50, 0.45, 0.38) * sun) + v_color.rgb * (0.13 * through + 0.17 * low);
            // (The sky in its skin, and a window of light on its shoulder)
            color += (1.0 - min(color, 1.0)) * (0.16 * smoothstep(0.1, 0.9, back.y) + 0.5 * smoothstep(0.84, 0.93, dot(back, normalize(u_sun + vec3(0.1, 0.0, 0.35)))));
            float wet = pow(max(dot(way, normalize(u_sun + eye)), 0.0), 140.0);
            color += (1.0 - color) * (0.85 * smoothstep(0.25, 0.7, wet) + 0.12 * shine) + (v_color.rgb * 0.5 + 0.25) * rim * 0.55;
            solid = mix(solid, 1.0, clamp(rim * 1.2 + 0.85 * smoothstep(0.25, 0.7, wet), 0.0, 1.0));
        } else {
            color = color * (around + vec3(0.72, 0.65, 0.52) * sun);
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
    if (v_goo.z > -0.5) {
        // Its face is a little above its middle, so it looks up at a camera that looks down.
        vec3 from = normalize(v_from);
        vec3 at = vec3(from.x, from.y * 0.93 - from.z * 0.37, from.z * 0.93 + from.y * 0.37);
        if (at.z > 0.0) {
            vec2 place = vec2(at.x, -at.y) * 1.12;
            vec4 seen = face(place, v_face.w, v_goo.z, fract(v_face.x) * 1.25, v_goo.w, floor(v_face.x) / 64.0, v_face.yz, clamp(fine * 0.9, 0.004, 0.1));
            color = mix(color, seen.rgb * (0.78 + 0.22 * sun), seen.a);
            solid = max(solid, seen.a);
        }
    }
    if (u_haze.a > 0.5 && u_eye.w > 0.5) color = mix(min(color, 1.0), u_haze.rgb, smoothstep(u_hazy.x, u_hazy.y, distance(u_eye.xyz, v_place)));
    // (Light held in goo adds to what's seen through it, so two colors don't turn to mud)
    o_color = vec4(min(color, 1.0) * (goo ? mix(solid, 1.0, 0.6) : solid), solid);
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
precision highp float;
in vec2 v_at;
uniform sampler2D u_from;
out vec4 o_color;
void main() {
    vec4 seen = textureLod(u_from, v_at, 0.0);
    // Light spills a little from what's brightest, and colors are deepened, like a picture developed well.
    vec3 glow = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        float level = 3.0 + float(i), far = exp2(level) * 0.5;
        vec2 step = far / vec2(textureSize(u_from, 0));
        vec3 soft = (textureLod(u_from, v_at + step, level).rgb + textureLod(u_from, v_at - step, level).rgb + textureLod(u_from, v_at + step * vec2(1, -1), level).rgb + textureLod(u_from, v_at + step * vec2(-1, 1), level).rgb) * 0.25;
        glow += max(soft - 0.68, 0.0) * 0.2;
    }
    vec3 color = seen.a > 0.0 ? min(seen.rgb / seen.a, 1.0) : vec3(0.0);
    color = mix(color, color * color * (3.0 - 2.0 * color), 0.32);
    float gray = dot(color, vec3(0.3, 0.59, 0.11));
    color = clamp(mix(vec3(gray), color, 1.14), 0.0, 1.0);
    vec2 off = v_at - 0.5;
    color *= 1.0 - 0.28 * dot(off, off);
    color += glow * (1.0 - color);
    o_color = vec4(color * seen.a, seen.a);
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
out vec4 o_color;
// (From a picture made once, since a phone is slow to work it out for every dot)
float noise(vec2 p) { return texture(u_noise, p / 64.0).r; }
void main() {
    vec2 at = v_at * 2.0 - 1.0;
    vec3 way = normalize(u_ahead + u_side * at.x + u_up * at.y);
    float up = max(way.y, 0.0);
    vec3 color = mix(u_low, u_top, 1.0 - exp(-up * 4.5));
    vec2 over = way.xz / (up + 0.16) * 1.1 + vec2(-u_time * 0.02, u_time * 0.006);
    float cloud = noise(over) * 0.5 + noise(over * 2.1 + 7.0) * 0.28 + noise(over * 4.3 + 3.0) * 0.15 + noise(over * 9.0) * 0.07;
    float thick = smoothstep(0.48, 0.7, cloud) * smoothstep(0.02, 0.16, up);
    // (Clouds are bright on the side the sun is on, and shaded on the other)
    vec2 sunward = over + vec2(-0.35, 0.3);
    float behind = noise(sunward) * 0.5 + noise(sunward * 2.1 + 7.0) * 0.28;
    color = mix(color, mix(mix(u_top, u_low, 0.6) * 0.92, vec3(1.0), smoothstep(0.12, -0.1, behind - cloud * 0.78 + 0.02) * 0.5 + 0.5), thick * 0.92);
    color += vec3(0.28, 0.22, 0.12) * exp(-length(way - normalize(vec3(-0.45, 0.42, -0.7))) * 2.6);
    o_color = vec4(color, 1.0);
}";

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
    sky: WebGlProgram,
    layout: WebGlVertexArrayObject,
    plain: WebGlVertexArrayObject,
    each: WebGlBuffer,
    /// Where each form's corners start, and how many there are.
    forms: [(i32, i32); 7],
    shadow: (WebGlFramebuffer, WebGlTexture),
    noise: WebGlTexture,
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
        let mut forms = [(0, 0); 7];
        for (i, form) in forms.iter_mut().enumerate() {
            let start = points.len() as i32 / 6;
            match i {
                0 => block(&mut points, FINE),
                1 => block(&mut points, COARSE),
                2 => can(&mut points, FINE),
                3 => can(&mut points, COARSE),
                4 => sharp(&mut points),
                5 => star(&mut points),
                _ => sharp_can(&mut points),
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
            sky: program(gl, COPY_VERTEX, SKY)?,
            layout,
            plain,
            each,
            forms,
            shadow: (frame, texture),
            noise: noise(gl)?,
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
        // (With smaller copies, for the glow around what's bright)
        gl.tex_storage_2d(Gl::TEXTURE_2D, wide.max(high).ilog2() as i32 + 1, Gl::RGBA8, wide, high);
        for (name, value) in [(Gl::TEXTURE_MIN_FILTER, Gl::LINEAR_MIPMAP_LINEAR), (Gl::TEXTURE_MAG_FILTER, Gl::LINEAR), (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE), (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE)] {
            gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
        }
        gl.framebuffer_texture_2d(Gl::FRAMEBUFFER, Gl::COLOR_ATTACHMENT0, Gl::TEXTURE_2D, Some(&texture), 0);
        self.sheet = Some(Sheet { size, many, one, color, depth, texture });
        Ok(())
    }

    /// Draws what `camera` sees of the scene over what's on the canvas, which is `size` pixels.
    pub fn draw(&mut self, gl: &Gl, scene: &Scene, camera: Camera, size: (i32, i32), height: f32, time: f32) -> Result<(), JsValue> {
        self.sheet(gl, size)?;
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
        let mut order: Vec<(usize, u8, f32, &fabric_engine_web::Solid)> = scene.solids.iter().filter(|s| in_sight(s)).map(|s| {
            let away = far(s.at);
            let across = if camera.angle > 0.0 { away.max(0.1) } else { camera.wide };
            let small = s.size[0].max(s.size[1]).max(s.size[2]) / across < if s.form == Form::Goo { 0.05 } else if camera.angle > 0.0 { 0.32 } else { 0.11 };
            let mesh = match s.form {
                Form::Can if s.round <= 0.0 => 6,
                Form::Can => 2 + usize::from(small),
                Form::Star => 5,
                Form::Block if s.round <= 0.0 => 4,
                _ => usize::from(small),
            };
            (mesh, if s.color[3] >= 0.99 { 0 } else if s.color[3] >= 0.5 { 1 } else { 2 }, away, s)
        }).collect();
        order.sort_by(|a, b| {
            let clear = (a.1 > 0).cmp(&(b.1 > 0));
            clear.then_with(|| if a.1 > 0 { b.2.total_cmp(&a.2) } else { a.0.cmp(&b.0).then(a.2.total_cmp(&b.2)) })
        });
        // (Nothing farther than this has a shadow in the part of the scene that shows them)
        let shaded = if camera.angle > 0.0 { far(camera.to) + shadow_reach(&camera) * 1.7 } else { f32::MAX };
        let mut numbers: Vec<f32> = Vec::with_capacity(order.len() * EACH);
        // Each run of things with the same corners: which, how see-through, where it starts, how many, and how many have shadows.
        let mut runs: Vec<(usize, u8, usize, usize, usize)> = Vec::new();
        for (i, &(mesh, clear, away, s)) in order.iter().enumerate() {
            match runs.last_mut() {
                Some(run) if (run.0, run.1) == (mesh, clear) => run.3 += 1,
                _ => runs.push((mesh, clear, i, 1, 0)),
            }
            // (Solid ones are nearest first, so those with shadows come first. See-through ones all have them)
            if (clear > 0 || away < shaded) && let Some(run) = runs.last_mut() {
                run.4 += 1;
            }
            numbers.extend([s.at[0], s.at[1], s.at[2], (s.form as u32 + s.look as u32 * 8) as f32]);
            numbers.extend([s.size[0], s.size[1], s.size[2], s.round]);
            numbers.extend(s.color);
            numbers.extend([s.turn, s.tilt, s.roll, s.top]);
            // (Lids and mouth share a number: whole 64ths of the lids, with the mouth after the point)
            numbers.extend(match s.face {
                Some(f) => [s.lean[0], s.lean[1], f.eyes as u32 as f32, f.brow, (f.lids.max(0.0) * 64.0).floor() + (f.mouth / 1.25).clamp(0.0, 0.99), f.look[0], f.look[1], f.curve],
                None => [if s.look == Look::Water { s.flow } else { s.lean[0] }, s.lean[1], -1.0, 0.0, s.lean[0], s.lean[1], 0.0, 0.0],
            });
        }
        gl.bind_vertex_array(Some(&self.layout));
        gl.bind_buffer(Gl::ARRAY_BUFFER, Some(&self.each));
        gl.buffer_data_with_array_buffer_view(Gl::ARRAY_BUFFER, &js_sys::Float32Array::from(numbers.as_slice()), Gl::DYNAMIC_DRAW);
        let run = |program: &WebGlProgram, wanted: &dyn Fn(u8) -> bool, shadows: bool| {
            gl.use_program(Some(program));
            for &(mesh, _, first, all, shaded) in runs.iter().filter(|run| wanted(run.1)) {
                let (start, count) = self.forms[mesh];
                let many = if shadows { shaded } else { all };
                if many == 0 {
                    continue;
                }
                for part in 0..PARTS {
                    gl.vertex_attrib_pointer_with_i32(part + 2, 4, Gl::FLOAT, false, EACH as i32 * 4, (first * EACH * 4) as i32 + part as i32 * 16);
                }
                gl.draw_arrays_instanced(Gl::TRIANGLES, start, count, many as i32);
            }
        };
        let sun = light();
        let lit = self.sunlight(scene, sun);
        let seen = camera.matrix(height, scene.air.haze.map_or(0.0, |(_, _, far)| far * 1.05));
        let matrices = |program: &WebGlProgram, seen: &[f32; 16]| {
            gl.use_program(Some(program));
            gl.uniform_matrix4fv_with_f32_array(gl.get_uniform_location(program, "u_seen").as_ref(), false, seen);
            gl.uniform1f(gl.get_uniform_location(program, "u_time").as_ref(), time);
            gl.uniform_matrix4fv_with_f32_array(gl.get_uniform_location(program, "u_lit").as_ref(), false, &lit);
        };
        gl.enable(Gl::DEPTH_TEST);
        gl.depth_mask(true);
        gl.active_texture(Gl::TEXTURE1);
        gl.bind_texture(Gl::TEXTURE_2D, Some(&self.noise));
        gl.active_texture(Gl::TEXTURE0);

        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&self.shadow.0));
        gl.viewport(0, 0, SHADOW, SHADOW);
        gl.clear(Gl::DEPTH_BUFFER_BIT);
        matrices(&self.dark, &lit);
        run(&self.dark, &|clear| clear < 2, true);

        gl.bind_framebuffer(Gl::FRAMEBUFFER, Some(&sheet.many));
        gl.viewport(0, 0, size.0, size.1);
        gl.clear_color(0.0, 0.0, 0.0, 0.0);
        gl.clear(Gl::COLOR_BUFFER_BIT | Gl::DEPTH_BUFFER_BIT);
        if let Some((top, low)) = scene.air.sky {
            gl.disable(Gl::DEPTH_TEST);
            gl.use_program(Some(&self.sky));
            gl.bind_vertex_array(Some(&self.plain));
            gl.uniform1i(gl.get_uniform_location(&self.sky, "u_noise").as_ref(), 1);
            gl.uniform1f(gl.get_uniform_location(&self.sky, "u_time").as_ref(), time);
            let [side, up, ahead] = camera.rays(height);
            for (name, v) in [("u_side", side), ("u_up", up), ("u_ahead", ahead), ("u_top", [top[0], top[1], top[2]]), ("u_low", [low[0], low[1], low[2]])] {
                gl.uniform3f(gl.get_uniform_location(&self.sky, name).as_ref(), v[0], v[1], v[2]);
            }
            gl.draw_arrays(Gl::TRIANGLE_STRIP, 0, 4);
            gl.bind_vertex_array(Some(&self.layout));
            gl.enable(Gl::DEPTH_TEST);
        }
        matrices(&self.program, &seen);
        let at = |name: &str| gl.get_uniform_location(&self.program, name);
        gl.active_texture(Gl::TEXTURE0);
        gl.bind_texture(Gl::TEXTURE_2D, Some(&self.shadow.1));
        gl.uniform1i(at("u_shadow").as_ref(), 0);
        gl.uniform1i(at("u_noise").as_ref(), 1);
        gl.uniform3f(at("u_sun").as_ref(), sun[0], sun[1], sun[2]);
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
        run(&self.program, &|_| true, false);
        gl.disable(Gl::DEPTH_TEST);

        gl.bind_framebuffer(Gl::READ_FRAMEBUFFER, Some(&sheet.many));
        gl.bind_framebuffer(Gl::DRAW_FRAMEBUFFER, Some(&sheet.one));
        gl.blit_framebuffer(0, 0, size.0, size.1, 0, 0, size.0, size.1, Gl::COLOR_BUFFER_BIT, Gl::NEAREST);
        gl.bind_framebuffer(Gl::FRAMEBUFFER, None);
        gl.use_program(Some(&self.copy));
        gl.bind_vertex_array(Some(&self.plain));
        gl.bind_texture(Gl::TEXTURE_2D, Some(&sheet.texture));
        gl.generate_mipmap(Gl::TEXTURE_2D);
        gl.uniform1i(gl.get_uniform_location(&self.copy, "u_from").as_ref(), 0);
        gl.draw_arrays(Gl::TRIANGLE_STRIP, 0, 4);
        Ok(())
    }

    /// The scene as the sun sees it: what's around where the camera looks.
    fn sunlight(&self, scene: &Scene, sun: [f32; 3]) -> [f32; 16] {
        let camera = scene.camera;
        let reach = shadow_reach(&camera);
        let far = reach * 2.0;
        let from = std::array::from_fn(|i| camera.to[i] + sun[i] * far);
        // (A camera sees from 0 to 6 times as far as what it looks at, so this one looks further than it needs)
        Camera { from, to: camera.to, angle: 0.0, wide: reach * 2.0 }.matrix(1.0, 0.0)
    }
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

/// A post with sharp edges.
fn sharp_can(out: &mut Vec<f32>) {
    const AROUND: usize = 24;
    let point = |i: usize| {
        let (sin, cos) = (std::f32::consts::TAU * i as f32 / AROUND as f32).sin_cos();
        [cos, sin]
    };
    for i in 0..AROUND {
        let ([ax, az], [bx, bz]) = (point(i), point(i + 1));
        let side = |[x, z]: [f32; 2], y: f32| ([x, 0.0, z], [x, y, z]);
        square(out, [side([ax, az], -1.0), side([bx, bz], -1.0), side([ax, az], 1.0), side([bx, bz], 1.0)]);
        for y in [-1.0, 1.0] {
            for corner in [[0.0, y, 0.0], [ax, y, az], [bx, y, bz]] {
                out.extend([0.0, y, 0.0]);
                out.extend(corner);
            }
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

/// A round post with rounded ends.
fn can(out: &mut Vec<f32>, cuts: usize) {
    let around = cuts * 8;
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
        let (sin, cos) = (std::f32::consts::TAU * i as f32 / around as f32).sin_cos();
        ([cos * out, up, sin * out], [cos * far, end, sin * far])
    };
    for i in 0..around {
        for part in profile.windows(2) {
            square(out, [point(i, part[0]), point(i + 1, part[0]), point(i, part[1]), point(i + 1, part[1])]);
        }
    }
}
