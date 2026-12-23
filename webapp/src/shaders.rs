/// A quad for each shape, with room around it for soft edges and wobble.
pub const VERTEX: &str = r"#version 300 es
layout(location = 0) in vec4 a_box;
layout(location = 1) in vec4 a_color;
layout(location = 2) in vec4 a_how;
out vec2 v_at;
flat out vec4 v_box;
flat out vec4 v_color;
flat out vec4 v_how;
void main() {
    vec2 corner = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    vec2 at = a_box.xy - 0.012 + corner * (a_box.zw + 0.024);
    v_at = at;
    v_box = a_box;
    v_color = a_color;
    v_how = a_how;
    gl_Position = vec4(at.x * 2.0 - 1.0, 1.0 - at.y * 2.0, 0.0, 1.0);
}";

/// Every art style in one pass over each shape, which costs a phone far less than passes over the whole screen.
pub const FRAGMENT: &str = r"#version 300 es
precision highp float;
in vec2 v_at;
flat in vec4 v_box;
flat in vec4 v_color;
flat in vec4 v_how; // roundness, kind, plain, seed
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
    vec2 half_size = v_box.zw * 0.5;
    vec2 p = v_at - v_box.xy - half_size;
    float smallest = min(half_size.x, half_size.y);
    bool oval = v_how.y > 0.5;
    bool plain = v_how.z > 0.5;
    float seed = v_how.w * 17.0;
    float edge; // below 0 inside the shape
    if (oval) {
        edge = (length(p / half_size) - 1.0) * smallest;
    } else {
        vec2 q = abs(p) - half_size + v_how.x;
        edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - v_how.x;
    }
    vec3 color = v_color.rgb;
    float alpha = v_color.a;

    if (u_style == 1 && !plain) {
        // Cartoon: flat bands of light and a dark outline.
        if (oval) {
            float light = dot(p / half_size, normalize(vec2(-0.5, -0.8)));
            color *= light > 0.45 ? 1.18 : light < -0.45 ? 0.82 : 1.0;
            color = mix(color, vec3(0.13, 0.09, 0.15), smoothstep(-0.006 - u_pixel, -0.006, edge));
        } else if (edge > -0.009) {
            // A lit edge at the top left, and a shaded one at the bottom right.
            color *= p.x / half_size.x + p.y / half_size.y < 0.0 ? 1.14 : 0.9;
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
