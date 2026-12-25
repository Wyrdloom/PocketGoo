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
uniform vec2 u_margin; // how much of the backdrop shows past each side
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
        vec2 off = (corner - 0.5) * a_box.zw;
        float s = sin(a_more.x), c = cos(a_more.x);
        at = middle + vec2(off.x * c - off.y * s, off.x * s + off.y * c);
        v_from = a_more.zw + corner * u_square;
    } else if (a_how.y > 2.5 && a_how.y < 3.5) { // three corners of any kind
        middle = (a_box.xy + a_box.zw + a_more.zw) / 3.0;
        at = gl_VertexID == 0 ? a_box.xy : gl_VertexID == 1 ? a_box.zw : a_more.zw;
        v_from = corner;
    } else {
        v_from = (corner - 0.5) * (a_box.zw * (a_how.y > 6.5 && a_how.y < 19.5 ? 1.0 + abs(a_how.x) * 0.9 : 1.0) + 0.024 + (a_how.y < 7.5 || a_how.y > 19.5 ? a_more.z * 2.0 : 0.0));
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
    at = (at + u_margin * vec2(1.0, u_height)) / (1.0 + u_margin * 2.0);
    gl_Position = vec4(at.x * 2.0 - 1.0, 1.0 - at.y / u_height * 2.0, 0.0, 1.0);
}";

/// Light, shine, and hollows in one pass over each shape, which costs a phone far less than passes over the whole screen.
pub const FRAGMENT: [&str; 6] = [r"#version 300 es
precision highp float;
in vec2 v_at;
in vec2 v_from;
flat in vec4 v_box;
flat in vec4 v_color;
flat in vec4 v_how; // roundness, kind, plain, seed
flat in vec4 v_more; // angle, outline
uniform sampler2D u_letters;
uniform float u_pixel;
uniform float u_height;
uniform float u_time; // for what never stops, such as wind and water
uniform sampler2D u_noise;
uniform vec2 u_margin; // how much shows past the view, as parts of it
uniform sampler2D u_art; // the game's own painting
out vec4 o_color;

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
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
LIGHT,
SIGNS,
EARTH,
r"
void main() {
    if (v_how.y > 19.5) {
        o_color = v_how.y > 54.5 ? earth(int(v_how.x + 0.5)) : v_how.y > 53.5 ? veil() : v_how.y > 52.5 ? piece() : wet_or_sign();
        if (o_color.a <= 0.003) discard;
        return;
    }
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
    if (v_how.y > 4.5 && v_how.y < 5.5) {
        if (v_how.x > 0.5) {
            o_color = vec4(clamp(backdrop(int(v_how.x + 0.5), v_at, v_color.rgb), 0.0, 1.0), 1.0);
            return;
        }
        vec3 fill = v_color.rgb;
        float dark = dot(fill, vec3(0.3, 0.6, 0.1)) < 0.6 ? 1.0 : 0.0;
        // Light from the top, a little darker towards the edges, and felt on dark tables.
        vec2 off = v_from - vec2(0.5, 0.35);
        fill *= 1.03 - dot(off, off) * mix(0.16, 0.7, dark);
        if (dark > 0.5) fill *= 1.0 + 0.07 * (hash(floor(v_at * 420.0)) - 0.5);
        o_color = vec4(min(fill, 1.0), 1.0);
        return;
    }
    if (v_how.y > 3.5 && v_how.y < 4.5) {
        float cover = texture(u_letters, v_from).r * v_color.a;
        if (cover <= 0.004) discard;
        // Light letters have a shadow, and dark ones a lit lower edge, as if pressed in.
        bool light = dot(v_color.rgb, vec3(0.3, 0.6, 0.1)) > 0.6;
        float under = texture(u_letters, v_from - vec2(0.0, light ? 0.0026 : 0.0013)).r * v_color.a * (light ? 0.38 : 0.28) * (1.0 - cover);
        o_color = vec4(v_color.rgb * cover + (light ? vec3(0.08, 0.04, 0.12) : vec3(1.0)) * under, cover + under);
        return;
    }
    if (!goo && v_how.y > 5.5) {
        // A frame, which also shades what's just inside it
        vec2 half_box = v_box.zw * 0.5;
        float rim = v_more.z, out_far = from_box(v_from, half_box, v_how.x);
        if (out_far > u_pixel) discard;
        if (out_far < -rim) {
            float over = from_box(v_from - vec2(0.004, 0.009), half_box - rim, max(v_how.x - rim, 0.0));
            float shade = (v_color.a < 0.95 ? 0.14 : 0.42) * smoothstep(-0.02, 0.004, over) * v_color.a;
            if (shade <= 0.004) discard;
            o_color = vec4(vec3(0.09, 0.04, 0.12) * shade, shade);
            return;
        }
        vec2 way = box_way(v_from, half_box, v_how.x);
        float across = clamp(1.0 + out_far / rim, 0.0, 1.0);
        float slope = -cos(across * 3.14159) * 0.86;
        slope *= abs(slope);
        if (v_color.a < 0.95) {
            // Colored glass: clear along its middle, deeper where it curves away, with light caught in both its edges
            float thick = abs(across * 2.0 - 1.0);
            vec3 glass = lit(v_color.rgb * mix(1.12, 0.72, thick * thick), vec3(way * slope, sqrt(1.0 - slope * slope)), 1.0);
            float shine = 0.75 * smoothstep(0.10, 0.0, abs(across - 0.30)) * (0.35 + 0.65 * smoothstep(0.2, -0.8, way.x + way.y));
            float back = 0.5 * smoothstep(0.16, 0.0, abs(across - 0.84)) * smoothstep(-0.2, 0.9, way.x + way.y);
            glass += (1.0 - glass) * max(shine, back);
            float held = max(mix(v_color.a * 0.8, min(v_color.a + 0.3, 1.0), thick * thick), max(shine, back));
            held *= 1.0 - smoothstep(-u_pixel * 0.5, u_pixel * 0.5, out_far);
            o_color = vec4(min(glass, 1.0) * held, held);
            return;
        }
        vec2 along = abs(way.x) > abs(way.y) ? v_from.yx : v_from;
        float grain = texture(u_noise, vec2(along.x * 0.05, along.y * 1.1) + v_how.w).r * 0.6 + texture(u_noise, vec2(along.x * 0.12, along.y * 2.9)).r * 0.4;
        vec3 fill = lit(v_color.rgb * (0.8 + 0.36 * grain), vec3(way * slope, sqrt(1.0 - slope * slope)), 0.55);
        fill *= 1.0 - 0.35 * smoothstep(0.12, 0.0, across);
        float cover = v_color.a * (1.0 - smoothstep(-u_pixel * 0.5, u_pixel * 0.5, out_far));
        o_color = vec4(min(fill, 1.0) * cover, cover);
        return;
    }
    if (!goo && v_how.y > 2.5) {
        vec3 fill = v_color.rgb;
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
    bool sunk = !goo && v_how.z > 1.5 && v_how.z < 2.5, earthy = !goo && v_how.z > 2.5;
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
    vec3 deep = color * mix(vec3(0.55), color, 0.6);
    float alpha = v_color.a, glowing = 0.0;

    if (sunk) {
        // A hollow: shaded under its top edge, and lit along its bottom one.
        float tall = p.y / half_size.y;
        color = mix(color, deep, 0.22 - 0.14 * tall);
        float over = oval ? edge + 0.006 * max(-tall, 0.0) : from_box(p - vec2(0.003, 0.007), half_size, v_how.x);
        color = mix(color, deep * 0.55, 0.62 * smoothstep(-0.02, 0.004, over));
        color += (1.0 - color) * 0.45 * smoothstep(-0.0045, -0.001, edge) * smoothstep(0.2, 0.9, tall);
    } else if (earthy) {
        // (Broad soft patches, and a fine grain, both fixed to the ground)
        vec2 there = v_at - vec2(0.0, v_how.w);
        float patches = texture(u_noise, there * vec2(3.0, 4.6) / 64.0).r * 0.6 + texture(u_noise, there * vec2(9.0, 15.0) / 64.0 + 0.3).r * 0.4;
        float grain = texture(u_noise, there * vec2(70.0, 90.0) / 64.0).r;
        color *= 0.86 + 0.20 * patches + 0.08 * grain;
    } else if (!plain) {
        vec2 at = p / half_size;
        if (goo) {
            // A body of jelly: domed, lit through from behind, wet on top, with bubbles held in it.
            const float STEP = 0.03;
            float here = edge / smallest;
            vec2 way = vec2(goo_edge(at + vec2(STEP, 0.0), v_how.x, v_how.z, v_how.w), goo_edge(at + vec2(0.0, STEP), v_how.x, v_how.z, v_how.w)) - here;
            way /= max(length(way), 0.0001);
            float slope = pow(1.0 - clamp(-here / 0.5, 0.0, 1.0), 1.7) * 0.97;
            vec3 facing = vec3(way * slope, sqrt(1.0 - slope * slope));
            float down = clamp(at.y * 0.5 + 0.5, 0.0, 1.0);
            vec3 body = mix(color * 0.94, color + (1.0 - color) * 0.16, down);
            color = lit(body, facing, 0.75);
            color = mix(color, v_color.rgb + (1.0 - v_color.rgb) * 0.34, 0.6 * smoothstep(0.15, 0.85, at.y) * smoothstep(-0.03, -0.4, here));
            for (int i = 0; i < 3; i++) {
                vec2 home = vec2(sin(v_how.w * 1.7 + float(i) * 2.4) * 0.5, 0.5 - float(i) * 0.12);
                // (Bubbles rise through it, and are gone at the top)
                float up = fract(u_time * (0.05 + 0.02 * float(i)) + v_how.w * 0.37 + float(i) * 0.41);
                home.y = 0.62 - up * 1.0;
                float held = smoothstep(0.0, 0.12, up) * smoothstep(1.0, 0.75, up);
                float bubble = length(at - home) - 0.075 + float(i) * 0.015;
                color += (1.0 - color) * 0.36 * held * (1.0 - smoothstep(0.0, 0.03, abs(bubble)));
                color += (1.0 - color) * 0.55 * held * smoothstep(0.03, 0.01, length(at - home + 0.025));
            }
            // It's clearest in the middle, where there's the least of it to see through at a slant
            float thin = v_more.w * smoothstep(0.0, -0.5, here) * (0.85 - 0.3 * smoothstep(0.2, 0.9, at.y));
            alpha *= 1.0 - 0.62 * thin;
            glowing = 0.45 * thin;
            float shine = 0.0;
            // A window's light on its shoulder, and light that comes back through its far edge
            float around = atan(at.y + 0.05, at.x);
            float streak = abs(length(at + vec2(0.0, 0.05)) - 0.7) / 0.095 + smoothstep(0.34, 0.56, abs(around + 2.3)) * 2.0;
            shine = max(0.88 * smoothstep(1.0, 0.5, streak), 0.8 * smoothstep(0.08, 0.04, length(at - vec2(-0.62, 0.02))));
            color += (1.0 - color) * shine;
            alpha = max(alpha, shine * v_color.a);
            color += v_color.rgb * 0.5 * smoothstep(-0.2, -0.05, here) * smoothstep(0.0, 0.7, dot(way, vec2(0.6, 0.6)));
            color = mix(color, deep * 0.72, smoothstep(-0.03 - u_pixel / smallest, -0.005, here) * 0.6);
        } else if (oval) {
            float out_far = clamp(length(at), 0.0, 1.0);
            color = lit(color, vec3(at, sqrt(max(1.0 - out_far * out_far, 0.0))), 1.0);
            color += v_color.rgb * 0.3 * smoothstep(0.6, 0.95, out_far) * smoothstep(0.0, 0.8, dot(at, vec2(0.5, 0.75)));
            color = mix(color, deep * 0.7, smoothstep(-0.004 - u_pixel, -0.0005, edge) * 0.6);
        } else if (triangle) {
            float light = dot(at, vec2(-0.42, -0.72));
            color = mix(color, deep, clamp(0.3 - 0.42 * light, 0.0, 0.8));
            color += (1.0 - color) * clamp(light * 0.4, 0.0, 0.34);
            color = mix(color, deep * 0.8, smoothstep(-0.0045 - u_pixel, -0.001, edge) * 0.75);
        } else if (v_how.x > 0.0) {
            // A raised piece: a glossy face with a rolled edge, on a thick base.
            float lip = clamp(smallest * 0.24, 0.003, 0.014);
            vec2 inner = half_size - vec2(0.0, lip * 0.5), q = p + vec2(0.0, lip * 0.5);
            float face = from_box(q, inner, v_how.x);
            float bevel = clamp(smallest * 0.3, 0.002, 0.012);
            float slope = 1.0 - clamp(-face / bevel, 0.0, 1.0);
            slope *= slope * 0.9;
            vec3 top = color * (1.05 - 0.1 * (at.y * 0.5 + 0.5));
            top = lit(top, vec3(box_way(q, inner, v_how.x) * slope, sqrt(1.0 - slope * slope)), 0.9);
            // (A sheen over the top half of anything the size of a button or a tile)
            float sheen = smoothstep(u_pixel, -u_pixel, q.y + inner.y * (0.06 + 0.16 * at.x * at.x)) * smoothstep(0.0, -bevel * 0.9, face + bevel * 0.35);
            top += (1.0 - top) * 0.15 * sheen * smoothstep(0.2, 0.1, smallest);
            vec3 base = deep * mix(0.98, 0.7, smoothstep(half_size.y - lip * 1.3, half_size.y, p.y));
            color = mix(top, base, smoothstep(-u_pixel, u_pixel, face));
        } else {
            // A board's cell: a shallow tile with a groove around it, or a plain strip when it's long.
            float square = smoothstep(1.7, 1.3, max(half_size.x, half_size.y) / smallest);
            float gap = smallest * 0.035, round = smallest * 0.14;
            float tile = from_box(p, half_size - gap, round);
            if (v_color.a < 0.95 && square > 0.5) {
                // A tile of glass, with light along its edges and across one corner. What's behind shows between them.
                float rim = clamp(1.0 + tile / (smallest * 0.13), 0.0, 1.0);
                vec2 out_way = box_way(p, half_size - gap, round);
                float shine = 0.55 * rim * rim * smoothstep(-0.1, 1.0, dot(out_way, vec2(-0.6, -0.8))) + 0.28 * rim * smoothstep(0.1, 1.0, dot(out_way, vec2(0.6, 0.8)));
                float slant = at.x + at.y;
                shine += 0.13 * smoothstep(-0.62, -0.68, slant) * smoothstep(-1.5, -1.44, slant);
                color *= 1.0 - 0.10 * rim;
                alpha = (alpha + (1.0 - alpha) * min(shine, 1.0)) * (1.0 - smoothstep(-u_pixel * 0.5, u_pixel * 0.5, tile));
                color = mix(color, vec3(1.0), clamp(shine, 0.0, 1.0));
            }
            float slope = 1.0 - clamp(-tile / (smallest * 0.13), 0.0, 1.0);
            slope *= slope * 0.55 * square;
            color *= 1.03 - 0.07 * (at.y * 0.5 + 0.5);
            color = lit(color, vec3(box_way(p, half_size - gap, round) * slope, sqrt(1.0 - slope * slope)), 0.35);
            color = mix(color, deep * 0.85, 0.75 * square * smoothstep(-u_pixel, u_pixel, tile));
        }
    }
    alpha *= 1.0 - smoothstep(-u_pixel * 0.5, u_pixel * 0.5, edge);
    if (alpha <= 0.0) discard;
    // (Light held in goo adds to what's seen through it, so two colors don't turn to mud)
    o_color = vec4(min(color, 1.0) * min(alpha + glowing * (1.0 - alpha) * 2.0, 1.0), alpha);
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


/// How light falls on flat shapes as if they stood out of the board, and the painted backdrops.
pub const LIGHT: &str = r"
float noise(vec2 p) { return texture(u_noise, p / 64.0).r; }
float from_box(vec2 p, vec2 half_box, float round) {
    vec2 q = abs(p) - half_box + round;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - round;
}
// The way out of a box from its nearest edge
vec2 box_way(vec2 p, vec2 half_box, float round) {
    vec2 q = abs(p) - half_box + round;
    vec2 way = q.x > 0.0 && q.y > 0.0 ? normalize(q) : q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
    return way * vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
}
// A color in the light of a lamp at the top left and a wide window above. A surface that faces the player keeps its color.
vec3 lit(vec3 base, vec3 way, float gloss) {
    const vec3 LAMP = vec3(-0.41, -0.66, 0.63);
    float bright = dot(way, LAMP) / LAMP.z;
    vec3 color = mix(base * mix(vec3(0.42), base, 0.55), base, clamp(bright * 0.85 + 0.15, 0.0, 1.0));
    color += (1.0 - color) * 0.42 * clamp(bright - 1.0, 0.0, 1.0);
    vec3 back = vec3(2.0 * way.z * way.xy, 2.0 * way.z * way.z - 1.0);
    float window = smoothstep(0.3, 0.5, -back.y) * smoothstep(1.0, 0.9, -back.y) * smoothstep(0.7, 0.5, abs(back.x + 0.2));
    color += (1.0 - color) * gloss * (0.42 * window + 0.6 * pow(max(dot(back, LAMP), 0.0), 50.0) * smoothstep(0.02, 0.2, 1.0 - way.z));
    color += base * 0.22 * gloss * smoothstep(0.35, 0.95, back.y);
    return color;
}
vec3 backdrop(int kind, vec2 p, vec3 tint) {
    float down = p.y / u_height;
    // (Light falls over all that's seen, which is more than the view in full screen)
    vec2 more = (1.0 + u_margin * 2.0) / 1.08;
    vec2 seen = 0.5 + (vec2(p.x, down) - 0.5) / more;
    vec2 off = (seen - 0.5) * vec2(1.0, 0.9);
    float edge = dot(off, off);
    if (kind == 1) { // hills under a bright sky
        vec3 color = mix(tint * vec3(0.72, 0.86, 1.0), mix(tint, vec3(1.0, 0.98, 0.88), 0.65), smoothstep(-0.05, 0.7, down));
        vec2 over = vec2(p.x * 2.6 - u_time * 0.035, p.y * 6.5);
        float cloud = noise(over + 3.0) * 0.5 + noise(over * 2.1 - u_time * 0.02) * 0.3 + noise(over * 4.7 - u_time * 0.03) * 0.2;
        color = mix(color, vec3(1.0), 0.8 * smoothstep(0.5, 0.72, cloud) * smoothstep(0.62, 0.3, down));
        float sun = length(p - 0.5 - vec2(0.36 * more.x, (0.06 - 0.5 * u_height) * more.y + 0.5 * u_height - 0.5));
        color += vec3(0.5, 0.42, 0.2) * exp(-sun * 4.0) + vec3(0.4) * exp(-sun * 14.0);
        for (int i = 0; i < 4; i++) {
            float n = float(i);
            // (Wind goes over the hills in gusts, and bends what grows there)
            float gust = sin(u_time * 0.9 - p.x * 5.0 + n * 1.3) + 0.5 * sin(u_time * 1.7 - p.x * 11.0 + n);
            float ridge = 0.6 + n * 0.115 + 0.035 * sin(p.x * (3.2 + n * 0.8) + n * 2.3 + 0.6);
            // (Round treetops along the far ones, and tufts of grass on the nearest)
            float tops = p.x * (13.0 + n * 2.0) + n * 1.7 + gust * 0.07;
            float clump = smoothstep(0.0, 0.7, sin(p.x * (5.0 + n) + n * 4.0));
            ridge -= n < 2.5 ? 0.028 * clump * sqrt(abs(sin(tops * 1.6))) : 0.009 * abs(sin(p.x * 150.0 + 3.0 * sin(p.x * 31.0) + gust * 0.9)) * (0.8 + 0.2 * gust);
            float under = down - ridge;
            vec3 green = mix(mix(tint, vec3(0.52, 0.84, 0.62), 0.7), vec3(0.42, 0.76, 0.2), n / 3.0);
            // (Lit along the top, darker where the next hill hides it, with soft tufts on the nearest)
            green *= 0.84 + 0.34 * exp(-max(under, 0.0) * 22.0) + 0.1 * noise(p * vec2(9.0, 13.0) + n * 7.0) + 0.07 * n / 3.0 * (noise(vec2(p.x + gust * 0.0035 * max(0.0, 1.0 - under * 5.0), p.y) * vec2(120.0, 60.0)) - 0.5 + gust * 0.12);
            float blur = 0.004 + 0.006 * (3.0 - n) / 3.0;
            color = mix(color, green, smoothstep(-blur, blur, under));
        }
        return color * (1.0 - 0.3 * edge);
    }
    if (kind == 2) { // planks of wood
        float plank = floor(p.x * 4.2 + 0.35);
        float part = fract(p.x * 4.2 + 0.35);
        float bend = noise(vec2(p.x * 5.0, p.y * 2.2 + plank * 11.0));
        float grain = noise(vec2(p.x * 95.0 + bend * 9.0, p.y * 4.0 + plank * 17.0)) * 0.55 + noise(vec2(p.x * 260.0 + bend * 12.0, p.y * 9.0 + plank * 5.0)) * 0.45;
        vec3 color = tint * (0.76 + 0.34 * grain) * (0.9 + 0.16 * hash(vec2(plank, 3.0)));
        color = mix(color, color * tint, 0.35 * smoothstep(0.45, 0.8, bend));
        color *= 1.0 - 0.5 * smoothstep(0.018, 0.004, min(part, 1.0 - part));
        color += 0.05 * smoothstep(0.018, 0.03, part) * smoothstep(0.05, 0.03, part);
        float lamp = length(seen - vec2(0.3, 0.1));
        // (The shade of leaves outside a window, stirring)
        vec2 leaf = p * 4.5 + vec2(sin(u_time * 0.5 + p.y * 3.0), cos(u_time * 0.37 + p.x * 2.0)) * 0.22;
        color *= 1.0 - 0.13 * smoothstep(0.42, 0.62, noise(leaf) * 0.6 + noise(leaf * 2.3 + 4.0 + u_time * 0.04) * 0.4);
        return color * (1.22 - 0.52 * lamp) * (1.0 - 0.45 * edge);
    }
    if (kind == 3) { // felt
        float fuzz = noise(p * vec2(210.0, 160.0)) * 0.5 + noise(p.yx * vec2(330.0, 270.0)) * 0.5;
        vec3 color = tint * (0.86 + 0.28 * fuzz) * (0.94 + 0.12 * noise(p * 9.0));
        float lamp = length((seen - vec2(0.42 + 0.03 * sin(u_time * 0.5), 0.28 + 0.02 * sin(u_time * 0.7))) / vec2(0.9, 1.0));
        // (Woven in: small leaves in rows, and a large flower where the table is mostly empty, both in the felt's own color)
        vec2 cell = p * 9.0 + vec2(0.0, 0.5 * mod(floor(p.x * 9.0), 2.0));
        vec2 leaf = abs(fract(cell) - 0.5);
        float weave = 0.035 * smoothstep(0.03, -0.03, length(leaf * vec2(1.7, 1.0)) - 0.2);
        vec2 to = p - vec2(0.5, u_height * 0.69);
        float far = length(to), turn = atan(to.y, to.x);
        if (far < 0.36) {
            float wide = 0.0035, petal = 0.2 + 0.055 * abs(cos(turn * 4.0)), inner = 0.095 + 0.03 * abs(sin(turn * 4.0));
            float drawn = smoothstep(wide, 0.0, abs(far - petal)) + smoothstep(wide, 0.0, abs(far - inner)) + smoothstep(wide, 0.0, abs(far - 0.3)) + smoothstep(wide, 0.0, abs(far - 0.315)) * step(0.4, fract(turn * 11.4592));
            weave = weave * smoothstep(0.3, 0.32, far) + 0.05 * smoothstep(petal, petal - 0.004, far) - 0.05 * smoothstep(inner, inner - 0.004, far) + 0.16 * min(drawn, 1.0);
        }
        return color * (1.0 + weave) * (1.45 - 1.05 * lamp);
    }
    if (kind == 5) { // goo that hangs from the top, and drops of it that rise, join, and part
        vec3 color = mix(tint * 1.1 + 0.06, pow(tint, vec3(1.45)) * 0.97, smoothstep(-0.1, 1.15, seen.y * 0.85 + seen.x * 0.2));
        float held = 0.0;
        vec2 slope = vec2(0.0);
        for (int i = 0; i < 13; i++) {
            vec2 seed = vec2(float(i) * 5.3 + 2.0, float(i) * 2.7 + 1.0);
            float rise = fract(hash(seed) + (i % 3 == 0 ? -1.0 : 1.0) * u_time * (0.004 + 0.006 * hash(seed + 3.0)));
            vec2 at = vec2((float(i) + 0.5) / 13.0 * 5.0, 0.0);
            at = vec2(fract(at.x) + 0.10 * sin(u_time * 0.13 + float(i) * 2.0), 1.25 - rise * 1.5);
            vec2 to = (seen - at) * vec2(1.0, u_height * more.y / more.x) * more.x;
            float size = (0.035 + 0.055 * hash(seed + 7.0)) * sqrt(more.x * more.y);
            float near = max(dot(to, to), 0.00001), here = size * size / near;
            held += here;
            slope += -2.0 * here * to / near;
        }
        // (The goo along the top, in slow drips)
        float across = p.x * 6.5;
        float reach = (0.035 + 0.085 * pow(0.5 + 0.5 * sin(across + 1.3 * sin(across * 0.37 + 1.0)), 3.0) * (0.75 + 0.25 * sin(u_time * 0.35 + across * 0.32))) * more.y;
        float top = seen.y * u_height * more.y - reach;
        float hang = 1.7 / (1.0 + exp(min(top * 30.0, 40.0)));
        held += hang;
        slope += vec2(0.0, -30.0 * hang * (1.0 - hang / 1.7));
        float edge_of = max(length(slope), 0.001);
        float inside = smoothstep(-0.0025, 0.0025, (held - 1.0) / edge_of);
        float deep = clamp(1.0 - 1.0 / max(held, 1.0), 0.0, 1.0);
        vec2 way = -slope / edge_of;
        float lean = pow(1.0 - deep, 3.0) * 0.95;
        vec3 goo = lit(mix(tint, vec3(1.0), 0.10 + 0.14 * deep) * mix(vec3(0.88), vec3(1.06), seen.y), vec3(way * lean, sqrt(1.0 - lean * lean)), 0.8);
        goo = mix(goo, goo * tint, 0.38 * (1.0 - deep));
        color *= 1.0 - 0.10 * smoothstep(0.55, 1.0, held) * (1.0 - inside);
        color = mix(color, goo, 0.8 * inside);
        return color * (1.0 - 0.24 * edge);
    }
    // Soft lights out of focus
    vec3 color = mix(tint * 1.12 + 0.05, pow(tint, vec3(1.7)) * 0.92, smoothstep(-0.1, 1.15, seen.y * 0.8 + seen.x * 0.25));
    float turn = atan((seen.x - 0.2) * more.x, seen.y * u_height * more.y + 0.35);
    color += 0.055 * smoothstep(0.35, 0.75, noise(vec2(turn * 16.0 + sin(u_time * 0.12) * 0.5, 2.0 + u_time * 0.12))) * (1.0 - seen.y) * (0.4 + tint);
    for (int i = 0; i < 16; i++) {
        vec2 seed = vec2(float(i) * 3.7 + 1.0, float(i) * 1.9 + 5.0);
        float place = fract(hash(seed + 9.0) - u_time * (0.004 + 0.008 * hash(seed + 2.0)));
        vec2 at = vec2(hash(seed) + 0.02 * sin(u_time * 0.3 + float(i)), place * (u_height + 0.3) - 0.15);
        at = 0.5 * vec2(1.0, u_height) + (at - 0.5 * vec2(1.0, u_height)) * more;
        float size = (0.03 + 0.12 * hash(seed + 4.0)) * sqrt(more.x * more.y);
        float far = length(p - at) / size;
        color += (0.05 + 0.3 * tint) * 0.2 * smoothstep(1.0, 0.9, far) * (0.45 + 0.55 * smoothstep(0.4, 1.0, far));
    }
    return color * (1.0 - 0.4 * edge);
}";


/// Signs, tubes, and pools: smooth shapes with rounded faces, and wet ones that hold light. `v_how.y` is 20 and the sign's place in
/// the engine's `SIGNS`, or the `Kind`.
pub const SIGNS: &str = r"
// How far outside a ball is, drawn out to a point: a drop, or one side of a heart.
float drawn_out(vec2 q, vec2 tip, vec2 ball, float r, float hollow) {
    vec2 to = ball - tip;
    float far = length(to);
    vec2 u = to / far, v = vec2(u.y, -u.x);
    if (v.x < 0.0) v = -v;
    float si = r / far, co = sqrt(1.0 - si * si);
    vec2 along = u * co + v * si, out_way = v * co - u * si;
    float part = dot(q - tip, along) / (far * co);
    if (part > 1.0) return length(q - ball) - r;
    if (part < 0.0) return length(q - tip);
    return dot(q - tip, out_way) + hollow * sin(part * 3.14159);
}
float segment(vec2 q, vec2 a, vec2 b) {
    vec2 to = b - a;
    return length(q - a - to * clamp(dot(q - a, to) / dot(to, to), 0.0, 1.0));
}
float corners(vec2 q, vec2 a[7], int count) {
    float far = 9.0, inside = 1.0;
    for (int i = 0, j = count - 1; i < count; j = i, i++) {
        far = min(far, segment(q, a[i], a[j]));
        bvec3 c = bvec3(q.y >= a[i].y, q.y < a[j].y, (a[j].x - a[i].x) * (q.y - a[i].y) > (a[j].y - a[i].y) * (q.x - a[i].x));
        if (all(c) || all(not(c))) inside = -inside;
    }
    return far * inside;
}
float blend(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}
// Below 0 inside a sign, whose box goes from -1 to 1.
float sign_edge(int kind, vec2 p) {
    vec2 q = vec2(abs(p.x), p.y);
    if (kind == 0) return drawn_out(q, vec2(0.0, -0.94), vec2(0.0, 0.26), 0.68, 0.06) - 0.05;
    if (kind == 1) return drawn_out(q, vec2(0.0, 0.86), vec2(0.45, -0.38), 0.46, 0.0) - 0.08;
    if (kind == 2) { // star
        p.y -= 0.08;
        float turn = mod(atan(p.x, -p.y) + 0.62832, 1.25664) - 0.62832;
        vec2 at = length(p) * vec2(sin(abs(turn)), cos(turn));
        vec2 tip = vec2(0.0, 0.88), dip = 0.44 * vec2(0.58779, 0.80902), side = normalize(vec2(tip.y - dip.y, dip.x));
        float part = clamp(dot(at - tip, dip - tip) / dot(dip - tip, dip - tip), 0.0, 1.0);
        return length(at - tip - (dip - tip) * part) * sign(dot(at - tip, side)) - 0.13;
    }
    if (kind == 3 || kind == 4) { // spade and club
        float stem = max(q.x - mix(0.05, 0.4, smoothstep(0.35, 1.0, p.y)), max(p.y - 0.94, 0.1 - p.y)) - 0.03;
        if (kind == 3) return blend(drawn_out(q, vec2(0.0, -0.95), vec2(0.44, 0.22), 0.44, 0.04) - 0.04, stem, 0.12);
        float leaves = min(length(p - vec2(0.0, -0.5)), length(q - vec2(0.5, 0.2))) - 0.47;
        return blend(min(leaves, length(p) - 0.2), stem, 0.12);
    }
    if (kind == 5) return dot(vec2(q.x, abs(p.y)) - vec2(0.0, 0.95), normalize(vec2(0.95, 0.76))) + 0.05 * q.x * (1.0 - q.x) * 2.0 - 0.02; // diamond
    if (kind == 6) { // moon
        float whole = length(p) - 0.92, bite = 0.74 - length(p - vec2(0.44, -0.26));
        return max(whole, bite) - 0.04;
    }
    if (kind == 7 || kind == 17) { // leaf, and a petal, wider at its far end
        if (kind == 17) return drawn_out(q, vec2(0.0, 0.94), vec2(0.0, -0.36), 0.56, 0.03) - 0.05;
        p.x += 0.1 * p.y * p.y - 0.05;
        q = abs(p);
        return length(q - vec2(-0.52, 0.0)) - 1.08 + 0.06 * smoothstep(0.6, 1.0, q.y);
    }
    if (kind == 8) return corners(p, vec2[7](vec2(0.2, -0.9), vec2(-0.62, 0.12), vec2(-0.1, 0.12), vec2(-0.22, 0.9), vec2(0.62, -0.24), vec2(0.1, -0.24), vec2(0.2, -0.9)), 6) - 0.08;
    if (kind == 9) { // crown
        float body = corners(q, vec2[7](vec2(-0.2, 0.68), vec2(0.7, 0.68), vec2(0.86, -0.4), vec2(0.42, 0.1), vec2(0.0, -0.66), vec2(-0.2, -0.3), vec2(-0.2, 0.0)), 7) - 0.06;
        return min(body, min(length(q - vec2(0.86, -0.46)), length(q - vec2(0.0, -0.76))) - 0.14);
    }
    if (kind == 10) return corners(q, vec2[7](vec2(-0.2, 0.84), vec2(0.0, 0.84), vec2(0.88, -0.2), vec2(0.54, -0.7), vec2(-0.2, -0.7), vec2(0.0), vec2(0.0)), 5) - 0.08;
    if (kind == 11) { // cloud
        float puffs = blend(length(p - vec2(-0.12, -0.16)) - 0.5, length(p - vec2(0.42, 0.06)) - 0.38, 0.1);
        puffs = blend(puffs, length(p - vec2(-0.6, 0.2)) - 0.36, 0.1);
        return max(blend(puffs, from_box(p - vec2(0.0, 0.32), vec2(0.96, 0.24), 0.24), 0.1), p.y - 0.58);
    }
    if (kind == 12) { // flower
        float turn = mod(atan(p.x, -p.y) + 0.62832, 1.25664) - 0.62832;
        vec2 at = length(p) * vec2(sin(turn), cos(turn));
        return blend(length((at - vec2(0.0, 0.58)) * vec2(1.05, 1.0)) - 0.39, length(p) - 0.3, 0.1);
    }
    if (kind == 13) { // shield
        float round = length(q - vec2(-0.72, -0.22)) - 1.5, low = max(round, -0.22 - p.y);
        return max(max(p.y < -0.22 ? q.x - 0.78 : round, -0.82 - p.y - 0.1 * cos(p.x * 4.0)), -9.0) - 0.04;
    }
    if (kind == 14) return min(segment(p, vec2(-0.72, 0.08), vec2(-0.22, 0.58)), segment(p, vec2(-0.22, 0.58), vec2(0.72, -0.56))) - 0.2;
    if (kind == 15) return min(segment(p, vec2(-0.66), vec2(0.66)), segment(p, vec2(-0.66, 0.66), vec2(0.66, -0.66))) - 0.22;
    if (kind == 16) return corners(p, vec2[7](vec2(-0.5, -0.7), vec2(0.74, 0.0), vec2(-0.5, 0.7), vec2(0.0), vec2(0.0), vec2(0.0), vec2(0.0)), 3) - 0.2;
    // sun
    float turn = mod(atan(p.y, p.x) + 0.3927, 0.7854) - 0.3927;
    vec2 at = length(p) * vec2(cos(turn), sin(turn));
    return min(length(p) - 0.5, drawn_out(vec2(abs(at.y), at.x), vec2(0.0, 0.93), vec2(0.0, 0.7), 0.1, 0.0) - 0.05);
}
// How far outside one side of a jigsaw piece a point is. `out_way` is how far past the side it is, and `along` how far along it from
// its middle, both in piece widths. A tab and the hollow it fits are the same line.
float side_edge(float out_way, float along, int kind) {
    if (kind == 0) return out_way;
    float turn = kind == 1 ? 1.0 : -1.0;
    out_way *= turn;
    float tab = blend(out_way, length(vec2(along, (out_way - 0.128) * 1.06)) - 0.116, 0.1);
    return tab * turn;
}
float piece_edge(vec2 p, int sides) {
    float edge = side_edge(-p.y - 0.5, p.x, sides % 3);
    edge = max(edge, side_edge(p.x - 0.5, p.y, sides / 3 % 3));
    edge = max(edge, side_edge(p.y - 0.5, p.x, sides / 9 % 3));
    return max(edge, side_edge(-p.x - 0.5, p.y, sides / 27 % 3));
}
vec4 piece() {
    vec2 size = v_box.zw / 1.5, p = v_from / size;
    int sides = int(v_how.x + 0.5);
    float edge = piece_edge(p, sides) * size.x;
    if (v_more.z > 0.0) {
        float part = clamp(0.5 - edge / (v_more.z * 2.0), 0.0, 1.0);
        float cover = part * part * (3.0 - 2.0 * part) * 0.42;
        return vec4(vec3(0.09, 0.05, 0.14) * cover, cover);
    }
    float cover = 1.0 - smoothstep(-u_pixel * 0.5, u_pixel * 0.5, edge);
    if (cover <= 0.0) return vec4(0.0);
    vec2 at = v_color.xy + (p + 0.5) * v_color.zw;
    float detail = max(log2(float(textureSize(u_art, 0).x) * v_color.z * u_pixel / size.x), 0.0);
    vec3 color = textureLod(u_art, vec2(at.x, 1.0 - at.y), detail).rgb;
    if (v_how.z > 0.5) return vec4(color * cover, cover);
    // Pressed card: a rounded edge that catches the light, and a dark line where it was cut
    const float STEP = 0.01;
    vec2 way = vec2(piece_edge(p + vec2(STEP, 0.0), sides) - piece_edge(p - vec2(STEP, 0.0), sides), piece_edge(p + vec2(0.0, STEP), sides) - piece_edge(p - vec2(0.0, STEP), sides)) / (STEP * 2.0);
    float rim = smoothstep(-0.045, -0.004, edge / size.x), facing = dot(way, normalize(vec2(-0.55, -0.83)));
    color += (1.0 - color) * rim * 0.5 * max(facing, 0.0);
    color *= 1.0 - rim * 0.4 * max(-facing, 0.0);
    color *= 1.0 - 0.45 * smoothstep(-u_pixel * 1.6, 0.0, edge);
    return vec4(color * cover, cover);
}
// Darkness that runs smoothly from corner to corner of a map's square, so a whole map of them has no seams.
vec4 veil() {
    vec2 at = v_from / v_box.zw + 0.5;
    if (at.x < 0.0 || at.y < 0.0 || at.x >= 1.0 || at.y >= 1.0) return vec4(0.0);
    vec4 dark = vec4(mod(v_how.x, 256.0), floor(v_how.x / 256.0), mod(v_more.y, 256.0), floor(v_more.y / 256.0)) / 255.0;
    float here = mix(mix(dark.x, dark.y, at.x), mix(dark.z, dark.w, at.x), at.y) * v_color.a;
    return vec4(v_color.rgb * here, here);
}
vec4 wet_or_sign() {
    vec2 half_size = v_box.zw * 0.5, p = v_from, way;
    float smallest = min(half_size.x, half_size.y), edge, slope;
    float co = cos(v_more.x), si = sin(v_more.x);
    int kind = int(v_how.y + 0.5) - 20;
    bool plain = v_how.z > 0.5;
    vec3 color = v_color.rgb, deep = color * mix(vec3(0.5), color, 0.6);
    if (kind == 32) { // a pool of goo, whose edge is never quite straight
        float bump = noise(v_at * 22.0 + v_how.w * 3.1 + u_time * 0.3) - 0.5;
        edge = from_box(p, half_size - 0.004, v_how.x) + bump * 0.011;
    } else if (kind >= 30) {
        if (kind == 30) {
            int ends = int(v_how.x + 0.5);
            float over = abs(p.x) - (half_size.x - half_size.y);
            if ((ends & (p.x < 0.0 ? 1 : 2)) == 0) {
                if (abs(p.x) > half_size.x) return vec4(0.0);
                over = 0.0;
            }
            way = vec2(sign(p.x) * max(over, 0.0), p.y) / half_size.y;
            edge = (length(way) - 1.0) * half_size.y;
        } else {
            vec2 q = p + half_size;
            if (q.x < 0.0 || q.y < 0.0) return vec4(0.0);
            float r = length(q), wide = v_how.x * 0.5, off = r - half_size.x * 2.0 + wide;
            way = q / max(r, 0.0001) * off / wide;
            edge = abs(off) - wide;
        }
        slope = min(length(way), 1.0);
        smallest = kind == 30 ? half_size.y : v_how.x * 0.5;
    } else {
        edge = sign_edge(kind, p / half_size) * smallest;
    }
    if (v_more.y > 0.0) edge = abs(edge + v_more.y * 0.5) - v_more.y * 0.5;
    if (v_more.z > 0.0) { // a shadow or a glow
        float part = clamp(0.5 - edge / (v_more.z * 2.0), 0.0, 1.0);
        float cover = part * part * (3.0 - 2.0 * part) * v_color.a;
        return vec4(v_color.rgb * cover, cover);
    }
    float cover = v_color.a * (1.0 - smoothstep(-u_pixel * 0.5, u_pixel * 0.5, edge));
    if (cover <= 0.0) return vec4(0.0);
    if (plain) return vec4(color * cover, cover);
    if (kind == 32) {
        // Slime: thick and domed at its edge, with slow lumps in its top, bubbles held in it, and light gathering low
        float inward = clamp(-edge / 0.026, 0.0, 1.0), deepness = smoothstep(0.0, 1.0, inward);
        vec2 drift = vec2(v_how.w * 1.7 + u_time * 0.09, u_time * 0.06 - v_how.w);
        vec2 lie = v_at * 19.0 + drift;
        lie += 0.9 * vec2(sin(lie.y * 1.3 + u_time * 0.21), sin(lie.x * 1.1 - u_time * 0.17));
        vec2 slant = 0.3 * vec2(cos(lie.x) * sin(lie.y * 0.8), sin(lie.x * 0.7) * cos(lie.y));
        slope = pow(1.0 - inward, 1.6) * 0.94;
        way = box_way(p, half_size, v_how.x) * slope + slant * deepness;
        vec3 facing = normalize(vec3(way, sqrt(max(1.0 - dot(way, way), 0.05))));
        vec3 slime = lit(color * 1.02, facing, 0.95);
        slime += (1.0 - slime) * 0.42 * smoothstep(0.95, 1.0, dot(facing, normalize(vec3(-0.3, -0.36, 0.95)))) * deepness;
        slime += v_color.rgb * 0.26 * smoothstep(0.35, 0.85, slope) * smoothstep(0.1, 0.8, dot(way, vec2(0.45, 0.8)));
        for (int i = 0; i < 2; i++) {
            vec2 cell = v_at * (15.0 + float(i) * 12.0) + vec2(v_how.w + 0.12 * sin(u_time * 0.5 + float(i)), 0.0), home = floor(cell) + 0.5;
            vec2 to = cell - home - (vec2(hash(home + v_how.w), hash(home + 7.0)) - 0.5) * 0.5;
            float big = (0.07 + 0.15 * hash(home + 5.0)) * step(0.5, hash(home + 3.0)) * (0.92 + 0.08 * sin(u_time * 1.3 + home.x * 4.0));
            float ring = length(to) - big, seen = step(0.01, big) * deepness;
            slime += (1.0 - slime) * seen * (0.16 * smoothstep(0.03, -0.03, ring) + 0.4 * smoothstep(0.045, 0.01, abs(ring)));
            slime += (1.0 - slime) * seen * 0.85 * smoothstep(0.3, 0.12, length(to / max(big, 0.01) + vec2(0.36, 0.42)));
        }
        slime = mix(slime, deep * 0.8, 0.6 * smoothstep(-0.0045, -0.0005, edge));
        cover *= mix(1.0, 0.86, deepness);
        return vec4(clamp(slime, 0.0, 1.0) * cover, cover);
    }
    if (kind < 30) {
        const float STEP = 0.05;
        vec2 at = p / half_size;
        float here = edge / smallest;
        way = vec2(sign_edge(kind, at + vec2(STEP, 0.0)) - sign_edge(kind, at - vec2(STEP, 0.0)), sign_edge(kind, at + vec2(0.0, STEP)) - sign_edge(kind, at - vec2(0.0, STEP)));
        way /= max(length(way), 0.0001);
        slope = pow(1.0 - clamp(-here / (kind == 0 ? 0.6 : 0.34), 0.0, 1.0), 1.6) * 0.95;
        way *= slope;
        color *= 1.06 - 0.14 * at.y;
        way = vec2(way.x * co - way.y * si, way.x * si + way.y * co);
        color = lit(color, vec3(way, sqrt(1.0 - slope * slope)), 0.85);
        if (kind == 0) { // light gathers low in a drop, and a window shows on its shoulder
            color += (1.0 - color) * v_color.rgb * 0.9 * smoothstep(-0.04, -0.2, here) * smoothstep(0.1, 0.75, dot(at, vec2(0.35, 0.8)));
            vec2 shoulder = at - vec2(-0.42, 0.16);
            shoulder = vec2(shoulder.x * 0.9 - shoulder.y * 0.42, shoulder.x * 0.42 + shoulder.y * 0.9);
            color += (1.0 - color) * 0.8 * smoothstep(1.0, 0.6, length(shoulder / vec2(0.07, 0.24)));
        }
        color = mix(color, deep * 0.75, 0.55 * smoothstep(-0.05 - u_pixel / smallest, -0.01, here));
    } else {
        way = vec2(way.x * co - way.y * si, way.x * si + way.y * co);
        vec3 facing = vec3(way, sqrt(max(1.0 - slope * slope, 0.0)));
        color = lit(color + (1.0 - color) * 0.06, facing, 0.9);
        color += v_color.rgb * 0.28 * smoothstep(0.55, 0.95, slope) * smoothstep(0.1, 0.8, dot(way, vec2(0.45, 0.8)));
        // Bubbles drift about in it
        vec2 cell = v_at * 34.0 + vec2(sin(u_time * 0.4), -u_time * 0.35), home = floor(cell) + 0.5;
        vec2 to = cell - home - (vec2(hash(home), hash(home + 7.0)) - 0.5) * 0.6;
        float big = 0.14 * step(0.62, hash(home + 3.0)) * hash(home + 5.0) + 0.02, ring = length(to) - big;
        color += (1.0 - color) * 0.4 * smoothstep(0.06, 0.02, abs(ring)) * step(0.05, big) * smoothstep(0.9, 0.6, slope);
        color = mix(color, deep * 0.72, 0.6 * smoothstep(0.86 - u_pixel / smallest, 0.99, slope));
        cover *= 1.0 - 0.3 * smoothstep(0.9, 0.2, slope);
    }
    return vec4(clamp(color, 0.0, 1.0) * cover, cover);
}
";

/// Ground made of small squares: smooth hills and caves from a small texture that says which squares are solid, how deep each
/// lies, and what it's made of (`Earth::texture` in the engine). `u_ground` has its corner, columns, and rows, and `u_earthy`
/// a square's size, what grows on it, how dark it is, and how many lamps there are.
pub const EARTH: &str = r"
uniform sampler2D u_earth;
uniform vec4 u_ground;
uniform vec4 u_earthy;
uniform vec4 u_top;
uniform vec4 u_stone;
uniform vec4 u_slime;
uniform vec4 u_wall;
uniform vec4 u_light;
uniform vec3 u_lamps[8];
// Colors from one row of squares down to the next
uniform int u_layers;
uniform float u_layer_from[4];
uniform vec4 u_layer_soil[4];
uniform vec4 u_layer_wall[4];
uniform vec4 u_layer_top[4];
// The map at a place counted in squares. Past its edges, the last squares go on. `half_of` is 1 for the wall behind.
vec4 squares(vec2 q, float half_of) {
    q = clamp(q, vec2(0.5), u_ground.zw - 0.5);
    return texture(u_earth, vec2(q.x / u_ground.z, (q.y + half_of * u_ground.w) / (u_ground.w * 2.0)));
}
// How solid it is, with every corner rounded off: a smooth curve through the squares around, by four looks between them.
float solid_at(vec2 q, float half_of) {
    q -= 0.5;
    vec2 f = fract(q), base = q - f;
    vec2 f2 = f * f, f3 = f2 * f;
    vec2 a = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, b = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0, d = f3 / 6.0, c = 1.0 - a - b - d;
    vec2 low = a + b, high = c + d;
    vec2 from = base + b / low - 0.5, to = base + d / high + 1.5;
    return mix(mix(squares(to, half_of).r, squares(vec2(from.x, to.y), half_of).r, low.x),
        mix(squares(vec2(to.x, from.y), half_of).r, squares(from, half_of).r, low.x), low.y);
}
vec3 lamplight(vec2 p, float dark) {
    float got = 0.0;
    for (int i = 0; i < int(u_earthy.w + 0.5); i++) {
        float reach = u_lamps[i].z * (1.0 + 0.035 * sin(u_time * 5.0 + float(i) * 2.1) * sin(u_time * 3.1 + float(i)));
        float near = clamp(1.0 - length(p - u_lamps[i].xy) / reach, 0.0, 1.0);
        got += near * near * (1.6 - 0.6 * near);
    }
    got = min(got, 1.25);
    return mix(vec3(1.0), mix(vec3(0.34, 0.33, 0.44), mix(vec3(1.0), u_light.rgb * 1.32, 0.55), got), dark);
}
vec4 earth(int part) {
    vec2 p = v_at;
    float size = u_earthy.x;
    vec2 q = (p - u_ground.xy) / size;
    // (Its edge is never quite straight)
    vec2 bent = q + 0.34 * (vec2(noise(q * 1.9 + 7.0), noise(q * 1.9 + 31.0)) - 0.5);
    float inside = solid_at(bent, 0.0);
    vec4 here = squares(bent, 0.0);
    float deep = (here.g * 255.0 - 128.0) / 127.0 * 12.0;
    vec4 seen = vec4(0.0);
    float pixel = u_pixel / size;
    const vec2 STEP = vec2(0.45, 0.0);
    vec2 slope = vec2(solid_at(bent + STEP, 0.0) - solid_at(bent - STEP, 0.0), solid_at(bent + STEP.yx, 0.0) - solid_at(bent - STEP.yx, 0.0)) / 0.9;
    float steep = length(slope);
    // How many squares inside its edge this is, close to the edge
    float rim = (inside - 0.5) / max(steep, 0.18);
    float cover = smoothstep(-pixel * 0.6, pixel * 0.6, rim);
    vec3 light = lamplight(p, u_earthy.z);
    vec3 ground = v_color.rgb, behind = u_wall.rgb, growth = u_top.rgb;
    if (u_layers > 0) {
        // (Where they meet is a wavy line, not a straight one)
        float low = q.y + 5.0 * (noise(vec2(q.x * 0.13, 21.0)) - 0.5) + 1.6 * (noise(q * 0.7 + 51.0) - 0.5);
        for (int i = 0; i < u_layers; i++) {
            float into = smoothstep(-0.9, 0.9, low - u_layer_from[i]);
            ground = mix(ground, u_layer_soil[i].rgb, into);
            behind = mix(behind, u_layer_wall[i].rgb, into);
            growth = mix(growth, u_layer_top[i].rgb, into);
        }
    }
    if (part != 2 && u_wall.a > 0.0) {
        float back = solid_at(q + 0.5 * (vec2(noise(q * 1.1 + 3.0), noise(q * 1.1 + 13.0)) - 0.5), 1.0);
        float held = smoothstep(0.5 - pixel, 0.5 + pixel, back);
        if (held > 0.0 && cover < 1.0) {
            // The back of a cave: worn rock in soft folds, in the shade of what's in front of it
            float fold = noise(q * vec2(0.42, 0.62)) * 0.6 + noise(q * vec2(1.3, 1.9) + 5.0) * 0.4;
            float ridge = noise(q * vec2(0.42, 0.62) + vec2(-0.16, -0.22)) * 0.6 + noise(q * vec2(1.3, 1.9) + 5.0 + vec2(-0.3, -0.4)) * 0.4;
            vec3 color = behind * (0.86 + 0.34 * fold) + (fold - ridge) * vec3(1.0, 0.96, 0.9) * 0.55;
            float far = max(-deep, 0.0);
            color *= mix(0.62, 1.0, smoothstep(0.0, 3.4, far));
            color *= 1.0 - 0.42 * smoothstep(0.12, 0.8, solid_at(bent - vec2(0.8, 1.7), 0.0));
            color *= 1.0 - 0.3 * smoothstep(0.62, 0.5, back);
            color = max(color, 0.0) * light;
            seen = vec4(min(color, 1.0) * held * u_wall.a, held * u_wall.a);
        }
    }
    if (part == 1) return seen;
    float stone = smoothstep(0.42, 0.58, here.b), slime = smoothstep(0.42, 0.58, here.a);
    float kind = u_earthy.y;
    // Blades stand above the ground, each as tall as its own place says, and the turf hangs a little way down over the soil
    float turf = 0.0, blades = 0.0;
    float sway = 0.35 * sin(u_time * 1.3 + q.x * 0.35) + 0.15 * sin(u_time * 2.9 + q.x * 0.9);
    bool snow = kind > 1.5 && kind < 2.5, grass = kind < 1.5;
    if (kind > 0.5) {
        float tuft = noise(vec2(q.x * 0.7, 3.0));
        float hang = snow ? 1.1 + 0.9 * noise(vec2(q.x * 0.8, 9.0)) : (grass ? 0.75 : 0.5) + 1.0 * noise(vec2(q.x * 2.3, 9.0)) * noise(vec2(q.x * 0.9, 17.0));
        turf = smoothstep(0.55, 0.42, solid_at(bent - vec2(0.0, hang), 0.0)) * (1.0 - slime) * (snow ? 1.0 : 1.0 - stone);
        if (cover < 1.0) {
            float tall = snow ? 0.28 + 0.3 * tuft : grass ? 0.25 + 0.95 * tuft : 0.2 + 0.3 * tuft;
            float up = clamp(-rim / tall, 0.0, 1.0);
            float across = snow ? 0.0 : (q.x + sway * up * up) * (grass ? 2.7 : 4.1);
            float blade = snow ? 1.0 : pow(abs(sin(across * 3.14159)), 0.6) * (0.55 + 0.45 * hash(vec2(floor(across), 4.0)));
            vec2 foot = bent + vec2(sway * up * 0.4, tall * max(blade, 0.02));
            vec4 under = squares(foot, 0.0);
            blades = smoothstep(0.5 - pixel * 0.5, 0.5 + pixel * 0.5, solid_at(foot, 0.0)) * (1.0 - smoothstep(0.4, 0.6, under.a)) * (snow ? 1.0 : 1.0 - smoothstep(0.4, 0.6, under.b));
            // (None on a wall's side, or under a ceiling)
            blades *= smoothstep(0.2, 0.6, solid_at(foot + vec2(0.0, 0.7), 0.0));
        }
    }
    vec3 color = growth;
    float whole = cover;
    if (cover > 0.0) {
        // Soil in layers, with darker ones between and pebbles held in it, darker the deeper it lies
        float wander = noise(vec2(q.x * 0.21, q.y * 0.12)) * 5.0;
        float layer = noise(vec2(q.x * 0.07, (q.y + wander) * 0.52));
        float grain = noise(q * 3.1) * 0.6 + noise(q * 7.7) * 0.4;
        vec3 soil = ground * (0.80 + 0.30 * layer) * (0.90 + 0.20 * grain);
        soil = mix(soil, soil * ground * 1.15, 0.5 * smoothstep(0.55, 0.7, layer));
        vec2 lump = q * 0.42, cell_of = floor(lump);
        vec2 off = fract(lump) - 0.5 - 0.42 * (vec2(hash(cell_of + 11.0), hash(cell_of + 23.0)) - 0.5);
        float pebble = length(off * vec2(0.8, 1.15)) - (0.09 + 0.12 * hash(cell_of + 41.0));
        if (hash(cell_of + 3.0) > 0.52) {
            vec3 pale = mix(ground, vec3(0.92, 0.88, 0.86), 0.42) * (1.08 - 1.5 * (off.y + off.x * 0.5));
            soil = mix(soil * (1.0 - 0.3 * smoothstep(0.09, 0.0, pebble)), pale * 0.86, smoothstep(0.035, -0.02, pebble));
        }
        soil *= mix(1.10, 0.50, smoothstep(0.0, 9.5, deep));
        color = soil;
        if (stone > 0.0) {
            // Stone laid in blocks that don't line up, plainly harder than soil
            vec2 brick = vec2(q.x / 4.0, q.y / 2.5);
            brick.x += 0.5 * mod(floor(brick.y), 2.0) + 0.23 * floor(brick.y);
            vec2 part_of = fract(brick) - 0.5;
            float seam = from_box(part_of * vec2(4.0, 2.5), vec2(1.86, 1.11), 0.42), side = smoothstep(-0.5, -0.05, seam);
            vec3 rock = u_stone.rgb * (0.82 + 0.26 * hash(floor(brick))) * (0.84 + 0.32 * grain);
            float tip = part_of.y + part_of.x * 0.4;
            rock += 0.17 * side * smoothstep(0.4, -0.9, tip) - 0.16 * side * smoothstep(-0.2, 0.9, tip);
            rock = mix(max(rock, 0.0), u_stone.rgb * 0.30, smoothstep(-0.03, 0.09, seam));
            color = mix(soil, rock * mix(1.08, 0.62, smoothstep(0.0, 9.5, deep)), stone);
        }
        // Its edge is rolled over and catches the light
        float lean = 1.0 - clamp(rim / 1.15, 0.0, 1.0);
        lean = lean * lean * 0.86;
        vec3 facing = vec3(-slope / max(steep, 0.001) * lean, sqrt(1.0 - lean * lean));
        color = lit(color, facing, 0.12 + 0.22 * stone);
        color = mix(color, color * 0.42, smoothstep(0.24, 0.0, rim) * 0.75);
        if (slime > 0.0) {
            vec3 jelly = lit(mix(u_slime.rgb * 0.92, u_slime.rgb + (1.0 - u_slime.rgb) * 0.3, smoothstep(0.2, 2.0, rim)), facing, 1.0);
            vec2 at = q * 0.8;
            float bubble = length(fract(at) - 0.5 - 0.3 * (vec2(hash(floor(at)), hash(floor(at) + 9.0)) - 0.5)) - 0.14;
            jelly += (1.0 - jelly) * 0.35 * smoothstep(0.07, 0.0, abs(bubble));
            color = mix(color, jelly, slime);
        }
    }
    float green = max(turf * cover, blades * (1.0 - cover));
    if (green > 0.0) {
        float fleck = noise(vec2(q.x * 5.2 + sway * 0.5, q.y * 1.4));
        float down = clamp(rim / 1.6, -0.6, 1.0);
        vec3 leaf = snow ? mix(growth, growth * vec3(0.66, 0.78, 0.96), smoothstep(0.1, 0.9, down)) * (0.97 + 0.06 * fleck) : growth * (0.78 + 0.5 * fleck) * mix(1.22, 0.62, smoothstep(-0.5, 1.0, down));
        if (!snow) leaf += vec3(0.16, 0.17, 0.02) * smoothstep(0.0, -0.6, down);
        color = mix(color, leaf, smoothstep(0.35, 0.65, green));
        whole = max(cover, blades);
    }
    if (whole <= 0.0) return seen;
    color = clamp(color * light, 0.0, 1.0);
    return vec4(color * whole + seen.rgb * (1.0 - whole), whole + seen.a * (1.0 - whole));
}";
