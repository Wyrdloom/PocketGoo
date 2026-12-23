/// A quad for each shape, with room around it for soft edges and wobble.
pub const VERTEX: &str = r"#version 300 es
layout(location = 0) in vec4 a_box;
layout(location = 1) in vec4 a_color;
layout(location = 2) in vec4 a_how;
layout(location = 3) in vec4 a_more;
uniform float u_height;
uniform float u_square;
uniform float u_enter; // how far in the board is
uniform vec2 u_shift;
out vec2 v_at;
out vec2 v_from; // the shape's middle, before it's turned
flat out vec4 v_box;
flat out vec4 v_color;
flat out vec4 v_how;
flat out vec4 v_more;
void main() {
    vec2 corner = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    vec2 at;
    v_box = a_box;
    v_color = a_color;
    v_how = a_how;
    v_more = a_more;
    vec2 middle = a_box.xy + a_box.zw * 0.5;
    if (a_how.y > 4.5 && a_how.y < 5.5) { // the backdrop
        at = a_box.xy + corner * a_box.zw;
        v_from = corner;
    } else if (a_how.y > 3.5 && a_how.y < 4.5) { // a letter: v_from is its place in the texture
        at = a_box.xy + corner * a_box.zw;
        v_from = a_more.zw + corner * u_square;
    } else if (a_how.y > 2.5 && a_how.y < 3.5) { // three corners of any kind
        middle = (a_box.xy + a_box.zw + a_more.zw) / 3.0;
        at = gl_VertexID == 0 ? a_box.xy : gl_VertexID == 1 ? a_box.zw : a_more.zw;
        v_from = corner;
    } else {
        v_from = (corner - 0.5) * (a_box.zw * (a_how.y > 6.5 ? 1.0 + abs(a_how.x) * 0.9 : 1.0) + 0.024 + (a_how.y < 7.5 ? a_more.z * 2.0 : 0.0));
        float s = sin(a_more.x), c = cos(a_more.x);
        at = a_box.xy + a_box.zw * 0.5 + vec2(v_from.x * c - v_from.y * s, v_from.x * s + v_from.y * c);
    }
    v_at = at;
    // The board comes in from the top, each piece growing into place. Big ones are there from the start.
    if (u_enter < 1.0 && (a_how.y < 4.5 || a_how.y > 5.5) && max(a_box.z, a_box.w) < 0.45) {
        float t = clamp(u_enter * 1.8 - middle.y / u_height * 0.7 - middle.x * 0.1, 0.0, 1.0) - 1.0;
        at = middle + (at - middle) * (1.0 + 2.2 * t * t * t + 1.2 * t * t);
    }
    at += u_shift;
    gl_Position = vec4(at.x * 2.0 - 1.0, 1.0 - at.y / u_height * 2.0, 0.0, 1.0);
}";

/// Every art style in one pass over each shape, which costs a phone far less than passes over the whole screen.
pub const FRAGMENT: [&str; 3] = [r"#version 300 es
precision highp float;
in vec2 v_at;
in vec2 v_from;
flat in vec4 v_box;
flat in vec4 v_color;
flat in vec4 v_how; // roundness, kind, plain, seed
flat in vec4 v_more; // angle, outline
uniform sampler2D u_letters;
uniform int u_style;
uniform float u_pixel;
uniform vec3 u_paper;
out vec4 o_color;

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cloud(vec2 p) {
    return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 3.0) * 0.15;
}

// How far this point is from a side of a triangle.
float from_side(vec2 from, vec2 to) {
    vec2 along = to - from, here = v_at - from;
    return length(here - along * clamp(dot(here, along) / max(dot(along, along), 0.0000001), 0.0, 1.0));
}
// How far outside a goo's body a point is, in halves of its box: a dome that runs down into a dripping foot.
float goo_edge(vec2 at, float lean, float foot, float seed) {
    float up = clamp((1.0 - at.y) * 0.5, 0.0, 1.2);
    at.x -= lean * up * up * 1.6;
    float edge = (length((at - vec2(0.0, mix(-0.02, 0.14, foot))) / vec2(mix(0.96, 0.83, foot), mix(0.98, 1.1, foot))) - 1.0) * 0.88;
    // It's never quite round
    float around = atan(at.y, at.x);
    edge += (1.0 - foot) * (0.03 + 0.032 * sin(around * 3.0 + seed) + 0.022 * sin(around * 5.0 - seed * 2.3));
    if (foot > 0.01) {
        edge = max(edge, at.y - 0.86);
        vec2 q = vec2(max(abs(at.x) - 0.7 * foot, 0.0), at.y - 0.77);
        float drip = 0.205 + 0.04 * sin(at.x * 8.0 + seed);
        float puddle = length(q) - drip;
        float blend = clamp(0.5 + 0.5 * (edge - puddle) / 0.3, 0.0, 1.0);
        edge = mix(edge, puddle, blend) - 0.3 * blend * (1.0 - blend);
    }
    return edge;
}
",
FACE,
r"
void main() {
    if (v_how.y > 7.5) {
        vec2 at = v_from / (v_box.zw * 0.5);
        float open = v_how.z;
        vec4 seen = face(at, v_how.x, v_how.y - 8.0, open, v_how.w, v_more.y, v_more.zw, u_pixel / max(v_box.z, v_box.w) * 2.4);
        if (seen.a <= 0.004) discard;
        seen.a *= v_color.a;
        o_color = vec4(seen.rgb * seen.a, seen.a);
        return;
    }
    bool goo = v_how.y > 6.5;
    if (!goo && v_how.y > 4.5) {
        vec3 fill = v_color.rgb;
        float dark = dot(fill, vec3(0.3, 0.6, 0.1)) < 0.6 ? 1.0 : 0.0;
        if (u_style == 1 || u_style == 4) {
            // Light from the top, a little darker towards the edges, and felt on dark tables.
            vec2 off = v_from - vec2(0.5, 0.35);
            fill *= 1.03 - dot(off, off) * mix(0.16, 0.7, dark);
            if (dark > 0.5) fill *= 1.0 + 0.07 * (hash(floor(v_at * 420.0)) - 0.5);
        } else if (u_style == 2) {
            fill *= 0.965 + 0.05 * noise(v_at * 240.0) + 0.03 * cloud(v_at * 5.0);
        } else if (u_style == 3) {
            fill *= 0.96 + 0.06 * noise(v_at * 300.0);
        }
        o_color = vec4(min(fill, 1.0), 1.0);
        return;
    }
    if (!goo && v_how.y > 3.5) {
        float cover = texture(u_letters, v_from).r * v_color.a;
        if (cover <= 0.004) discard;
        o_color = vec4(v_color.rgb * cover, cover);
        return;
    }
    if (!goo && v_how.y > 2.5) {
        vec3 fill = v_color.rgb;
        if (u_style == 2) fill = mix(fill, u_paper, 0.12 + 0.3 * cloud(v_at * 9.0));
        if (u_style == 3) fill = mix(u_paper, fill, 0.6 + 0.4 * noise(v_at * 300.0));
        // Its outer edges are smoothed, and those it shares with the next triangle aren't, which would leave a seam.
        // (How near the side itself is, not the line it's on, which a thin triangle can follow far past the side's end)
        int outer = int(v_how.x + 0.5);
        vec2 a = v_box.xy, b = v_box.zw, c = v_more.zw;
        float cover = v_color.a;
        if ((outer & 1) != 0) cover *= clamp(from_side(b, c) / u_pixel, 0.0, 1.0);
        if ((outer & 2) != 0) cover *= clamp(from_side(a, c) / u_pixel, 0.0, 1.0);
        if ((outer & 4) != 0) cover *= clamp(from_side(a, b) / u_pixel, 0.0, 1.0);
        o_color = vec4(fill * cover, cover);
        return;
    }
    vec2 half_size = v_box.zw * 0.5;
    vec2 p = v_from;
    float smallest = min(half_size.x, half_size.y);
    bool oval = v_how.y > 0.5 && v_how.y < 1.5;
    bool triangle = v_how.y > 1.5 && !goo;
    bool plain = !goo && v_how.z > 0.5 && v_how.z < 1.5;
    bool sunk = !goo && v_how.z > 1.5;
    float seed = v_how.w * 17.0;
    float edge; // below 0 inside the shape
    if (goo) {
        edge = goo_edge(p / half_size, v_how.x, v_how.z, v_how.w) * smallest;
        oval = true;
    } else if (oval) {
        edge = (length(p / half_size) - 1.0) * smallest;
    } else if (triangle) {
        vec2 side = normalize(vec2(half_size.y * 2.0, -half_size.x));
        edge = max(dot(vec2(abs(p.x), p.y + half_size.y), side), p.y - half_size.y);
    } else {
        vec2 q = abs(p) - half_size + v_how.x;
        edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - v_how.x;
    }
    if (v_more.y > 0.0) edge = abs(edge + v_more.y * 0.5) - v_more.y * 0.5;
    if (v_more.z > 0.0) { // a shadow or a glow
        float part = clamp(0.5 - edge / (v_more.z * 2.0), 0.0, 1.0);
        float cover = part * part * (3.0 - 2.0 * part) * v_color.a;
        if (cover <= 0.002) discard;
        o_color = vec4(v_color.rgb * cover, cover);
        return;
    }
    vec3 color = v_color.rgb;
    float alpha = v_color.a;

    if (u_style == 1 && !plain) {
        // Cartoon: flat bands of light and a dark outline.
        if (oval || triangle) {
            float light = dot(p / half_size, normalize(vec2(-0.5, -0.8)));
            color *= light > 0.45 ? 1.18 : light < -0.45 ? 0.82 : 1.0;
            color = mix(color, vec3(0.13, 0.09, 0.15), smoothstep(-0.006 - u_pixel, -0.006, edge));
        } else if (edge > -0.009) {
            // A lit edge at the top left, and a shaded one at the bottom right.
            color *= p.x / half_size.x + p.y / half_size.y < 0.0 ? 1.14 : 0.9;
        }
    } else if (u_style == 4 && sunk) {
        // A hollow: shaded under its top edge, and lit along its bottom one.
        float tall = p.y / half_size.y;
        color *= 0.97 + 0.05 * tall - 0.2 * smoothstep(-0.014, 0.0, edge) * smoothstep(0.5, -0.9, tall);
        color += (1.0 - color) * 0.35 * smoothstep(-0.004, -0.001, edge) * smoothstep(0.3, 0.9, tall);
    } else if (u_style == 4 && !plain) {
        vec2 at = p / half_size;
        if (oval || triangle) {
            // A shiny ball: darker and richer towards the edge, light from below, and a soft shine at the top left.
            float out_far = clamp(1.0 + edge / smallest, 0.0, 1.0);
            float light = dot(at, vec2(-0.42, -0.72));
            vec3 deep = color * color * 0.82;
            color = mix(color, deep, clamp(0.34 * out_far * out_far - 0.42 * light, 0.0, 0.8));
            color += (1.0 - color) * clamp(light * 0.4, 0.0, 0.34);
            color += v_color.rgb * 0.26 * smoothstep(0.55, 0.95, out_far) * smoothstep(0.1, 0.9, at.y);
            color = mix(color, deep * 0.8, smoothstep(-0.0045 - u_pixel, -0.001, edge) * 0.75);
            if (goo) {
                // Light comes through goo, so it's brightest low down and across from the light, with bubbles held in it.
                color = mix(color, v_color.rgb + (1.0 - v_color.rgb) * 0.3, 0.6 * smoothstep(0.1, 0.85, at.y) * smoothstep(-0.02, -0.4, edge / smallest));
                for (int i = 0; i < 3; i++) {
                    vec2 home = vec2(sin(v_how.w * 1.7 + float(i) * 2.4) * 0.5, 0.5 - float(i) * 0.12);
                    float bubble = length(at - home) - 0.075 + float(i) * 0.015;
                    color += (1.0 - color) * 0.3 * (1.0 - smoothstep(0.0, 0.03, abs(bubble)));
                }
                // A wet streak that follows its shoulder, and a dot below it.
                float around = atan(at.y + 0.05, at.x);
                float streak = abs(length(at + vec2(0.0, 0.05)) - 0.72) / 0.075 + smoothstep(0.32, 0.5, abs(around + 2.35)) * 2.0;
                color += (1.0 - color) * 0.8 * smoothstep(1.0, 0.45, streak);
                color += (1.0 - color) * 0.7 * smoothstep(0.075, 0.035, length(at - vec2(-0.6, 0.02)));
            } else if (oval) {
                vec2 spot = (at - vec2(-0.3, -0.56)) / vec2(0.4, 0.2);
                color += (1.0 - color) * 0.62 * smoothstep(1.0, 0.25, length(spot));
            }
        } else if (v_how.x > 0.0) {
            // A raised piece: light on its face and top edge, and a darker lip under it.
            float lip = clamp(smallest * 0.2, 0.003, 0.012);
            color *= 1.07 - 0.11 * (at.y * 0.5 + 0.5);
            float face; // the same shape, less the lip at its bottom
            vec2 q = abs(p + vec2(0.0, lip * 0.5)) - half_size + vec2(0.0, lip * 0.5) + v_how.x;
            face = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - v_how.x;
            color = mix(color, v_color.rgb * v_color.rgb * 0.45 + v_color.rgb * 0.32, smoothstep(-u_pixel, u_pixel, face));
            float shine = smoothstep(-0.0055 - u_pixel, -0.002, face) * smoothstep(0.15, -0.8, at.y);
            color += (1.0 - color) * 0.5 * shine * (1.0 - smoothstep(-u_pixel, u_pixel, face));
        } else {
            // A board's cell: barely raised, so cells read apart without shouting.
            float side = max(abs(p.x) - half_size.x, abs(p.y) - half_size.y);
            color *= 1.025 - 0.045 * (at.y * 0.5 + 0.5) - 0.07 * smoothstep(-0.0025 - u_pixel, 0.0, side);
        }
    } else if (u_style == 2) {
        // Watercolor: uneven edges, pigment that pools at them, and paper showing through.
        if (!plain) {
            edge += (cloud(v_at * 38.0 + seed) - 0.5) * 0.013 + (oval ? 0.0 : 0.004);
            float pool = smoothstep(-0.016, -0.002, edge);
            float wash = cloud(v_at * 9.0 + seed);
            color = mix(color, u_paper, 0.12 + 0.4 * wash);
            color = mix(color, v_color.rgb * 0.78, pool * 0.6);
        }
        color *= 0.95 + 0.08 * noise(v_at * 240.0);
        if (plain) alpha *= 0.82;
    } else if (u_style == 3) {
        // Colored pencil: slanted strokes over paper.
        edge += (noise(v_at * 60.0 + seed) - 0.5) * (plain ? 0.002 : 0.007);
        float slant = v_at.x * 0.72 + v_at.y + noise(v_at * 14.0 + seed) * 0.012;
        float stroke = 0.5 + 0.5 * sin(slant * 520.0);
        float grain = noise(v_at * 300.0);
        float cover = plain ? 0.8 + 0.2 * grain : 0.42 + 0.33 * stroke + 0.25 * grain;
        if (!plain) cover = max(cover, smoothstep(-0.007, -0.002, edge));
        color = mix(u_paper, color * (plain ? 1.0 : 0.94), cover);
    }
    alpha *= 1.0 - smoothstep(-u_pixel * 0.5, u_pixel * 0.5, edge);
    if (alpha <= 0.0) discard;
    o_color = vec4(min(color, 1.0) * alpha, alpha);
}"];

/// A goo's face, on a flat body or a solid one. `at` goes from -1 to 1 across the body, and down it. Gives its color, and
/// how much it covers.
pub const FACE: &str = r"
vec4 face(vec2 at, float curve, float eyes, float mouth, float brow, float lids, vec2 look, float px) {
    vec4 seen = vec4(0.0);
    const vec3 INK = vec3(0.13, 0.08, 0.15);
    #define PAINT(c, d) { float k = 1.0 - smoothstep(-px, px, d); seen = vec4(mix(seen.rgb, c, seen.a > 0.0 ? k : 1.0), max(seen.a, k)); }
    if (curve > 0.4 && eyes < 3.5) { // rosy cheeks
        float cheek = 0.4 * smoothstep(0.15, 0.03, length(vec2(abs(at.x) - 0.56, at.y - 0.16)));
        if (cheek > 0.0) seen = vec4(1.0, 0.45, 0.5, cheek);
    }
    bool one = eyes > 2.5 && eyes < 3.5;
    float side = one ? 1.0 : at.x < 0.0 ? -1.0 : 1.0;
    vec2 q = at - vec2(one ? 0.0 : side * 0.3, -0.17);
    if (eyes < 0.5 || one) {
        float r = (one ? 0.3 : 0.215) * (1.0 + max(lids - 1.0, 0.0) * 0.8);
        float open = min(lids, 1.0);
        if (open < 0.22) {
            PAINT(INK, max(abs(q.y - 0.06 + q.x * q.x * 1.6) - 0.025, abs(q.x) - r * 0.95))
        } else {
            float eye = max(length(q / vec2(1.0, 1.12)) - r, r * 1.12 * (1.0 - 2.0 * open) - q.y);
            PAINT(INK, eye - 0.022)
            PAINT(vec3(1.0), eye)
            vec2 p = q - look * r * 0.38 - vec2(-side * (one ? 0.0 : 0.015), 0.015);
            PAINT(INK, max(length(p) - r * 0.6, eye))
            PAINT(vec3(1.0), max(length(p + r * vec2(0.2, 0.24)) - r * 0.2, eye))
        }
    } else if (eyes < 1.5) {
        PAINT(INK, max(abs(length(q - vec2(0.0, 0.08)) - 0.16) - 0.038, q.y - 0.07))
    } else if (eyes < 2.5) {
        vec2 t = abs(vec2(q.x + q.y, q.x - q.y) * 0.7071);
        PAINT(INK, min(max(t.x - 0.038, t.y - 0.2), max(t.y - 0.038, t.x - 0.2)))
    } else {
        float inner = -side * q.x;
        PAINT(INK, max(abs(q.y - inner * (0.3 - 0.5 * brow) - (1.0 - min(lids, 1.0)) * 0.05) - 0.055 * clamp(lids, 0.3, 1.3), abs(q.x) - 0.17))
    }
    if (abs(brow) > 0.05 && !one && eyes < 0.5) {
        float inner = -side * q.x;
        PAINT(INK, max(abs(q.y + 0.35 - inner * -brow * 0.55) - 0.035, abs(q.x) - 0.17))
    }
    vec2 m = at - vec2(0.0, one ? 0.4 : 0.3);
    if (mouth > 0.06) {
        float wide = 0.1 + 0.09 * max(curve, 0.0), tall = 0.2 * mouth;
        float lips = (length(m / vec2(wide, tall)) - 1.0) * min(wide, tall);
        if (curve > 0.3) lips = max((length((m + vec2(0.0, tall * 0.5)) / vec2(wide, tall * 1.4)) - 1.0) * min(wide, tall), -m.y - tall * 0.5);
        PAINT(vec3(0.32, 0.06, 0.13), lips)
        PAINT(vec3(0.95, 0.42, 0.45), max(length((m - vec2(0.0, tall * 0.85)) / vec2(1.0, 0.8)) - wide * 0.7, lips + 0.012))
    } else {
        float x = m.x / 0.17;
        PAINT(INK, max(abs(m.y - curve * (0.1 * (1.0 - x * x) - 0.04)) - 0.03, abs(m.x) - 0.17))
    }
    return seen;
}";
