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
    if (a_how.y > 4.5) { // the backdrop
        at = a_box.xy + corner * a_box.zw;
        v_from = corner;
    } else if (a_how.y > 3.5) { // a letter: v_from is its place in the texture
        at = a_box.xy + corner * a_box.zw;
        v_from = a_more.zw + corner * u_square;
    } else if (a_how.y > 2.5) { // three corners of any kind
        middle = (a_box.xy + a_box.zw + a_more.zw) / 3.0;
        at = gl_VertexID == 0 ? a_box.xy : gl_VertexID == 1 ? a_box.zw : a_more.zw;
        v_from = vec2(gl_VertexID == 0, gl_VertexID == 1); // how near each corner
    } else {
        v_from = (corner - 0.5) * (a_box.zw + 0.024 + a_more.z * 2.0);
        float s = sin(a_more.x), c = cos(a_more.x);
        at = a_box.xy + a_box.zw * 0.5 + vec2(v_from.x * c - v_from.y * s, v_from.x * s + v_from.y * c);
    }
    v_at = at;
    // The board comes in from the top, each piece growing into place. Big ones are there from the start.
    if (u_enter < 1.0 && a_how.y < 4.5 && max(a_box.z, a_box.w) < 0.45) {
        float t = clamp(u_enter * 1.8 - middle.y / u_height * 0.7 - middle.x * 0.1, 0.0, 1.0) - 1.0;
        at = middle + (at - middle) * (1.0 + 2.2 * t * t * t + 1.2 * t * t);
    }
    at += u_shift;
    gl_Position = vec4(at.x * 2.0 - 1.0, 1.0 - at.y / u_height * 2.0, 0.0, 1.0);
}";

/// Every art style in one pass over each shape, which costs a phone far less than passes over the whole screen.
pub const FRAGMENT: &str = r"#version 300 es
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

void main() {
    if (v_how.y > 4.5) {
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
    if (v_how.y > 3.5) {
        float cover = texture(u_letters, v_from).r * v_color.a;
        if (cover <= 0.004) discard;
        o_color = vec4(v_color.rgb * cover, cover);
        return;
    }
    if (v_how.y > 2.5) {
        vec3 fill = v_color.rgb;
        if (u_style == 2) fill = mix(fill, u_paper, 0.12 + 0.3 * cloud(v_at * 9.0));
        if (u_style == 3) fill = mix(u_paper, fill, 0.6 + 0.4 * noise(v_at * 300.0));
        // Its outer edges are smoothed, and those it shares with the next triangle aren't, which would leave a seam.
        vec3 near = vec3(v_from, 1.0 - v_from.x - v_from.y);
        vec3 far = clamp(near / max(fwidth(near), 0.00001), 0.0, 1.0);
        int outer = int(v_how.x + 0.5);
        float cover = v_color.a;
        if ((outer & 1) != 0) cover *= far.x;
        if ((outer & 2) != 0) cover *= far.y;
        if ((outer & 4) != 0) cover *= far.z;
        o_color = vec4(fill * cover, cover);
        return;
    }
    vec2 half_size = v_box.zw * 0.5;
    vec2 p = v_from;
    float smallest = min(half_size.x, half_size.y);
    bool oval = v_how.y > 0.5 && v_how.y < 1.5;
    bool triangle = v_how.y > 1.5;
    bool plain = v_how.z > 0.5 && v_how.z < 1.5;
    bool sunk = v_how.z > 1.5;
    float seed = v_how.w * 17.0;
    float edge; // below 0 inside the shape
    if (oval) {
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
            if (oval) {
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
}";
