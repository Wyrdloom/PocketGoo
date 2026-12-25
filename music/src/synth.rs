//! Fabric Engine's sound generator, for the instruments music is played on: a sound is a **recipe** (JSON), made into
//! samples when it plays, a little differently each time.
//!
//! - A recipe is **layers** mixed together, then master filters, then normalised to its `peak`.
//! - A layer is a **source** (noise; a tone: sine, saw or square; clashing partials, as metal
//!   rings; or bursts: copies of a smaller layer scattered in time, as grains and crunches),
//!   shaped by **filters** (low, high or band pass, their frequency able to sweep), an
//!   **envelope** (attack, then a fall) and optionally a **window** over its length, placed at
//!   its `start` with its `gain`.
//! - Any number can be a range (`{"min": 0.9, "max": 1.1}`): each play picks within it (by the
//!   play's seed), so no two plays are alike. Frequencies are curves through points over the
//!   layer, eased from one to the next, with an optional wobble.
//! - Any number can follow the game's **context** (`{"input": "speed", "from": 0.06, "to":
//!   0.045}`: from 0.06 at speed 0 to 0.045 at speed 1), so one recipe sounds as the moment is:
//!   a slow step or a run, a light swing or a heavy one. The context ([`Context`]) holds the
//!   values (`speed`, `weight` ..) and tags (`surface: grass`) of the moment.
//! - The same recipe, seed and context always make the same samples ([`render`]).

use serde::{Deserialize, Serialize};
use std::f32::consts::PI;

/// Samples a second of generated sound.
pub const SYNTH_RATE: u32 = 32_000;

/// The moment a sound is made for: values (`speed`, `stride`, `weight`, 0..1 mostly) and tags
/// (`surface: grass`, `feet: shod`).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Context {
    pub values: std::collections::BTreeMap<String, f32>,
    pub tags: std::collections::BTreeMap<String, String>,
}

impl Context {
    pub fn value(&self, name: &str) -> f32 {
        self.values.get(name).copied().unwrap_or(0.0)
    }
    pub fn with_value(mut self, name: &str, v: f32) -> Context {
        self.values.insert(name.to_string(), v);
        self
    }
    pub fn with_tag(mut self, name: &str, v: &str) -> Context {
        self.tags.insert(name.to_string(), v.to_string());
        self
    }
}

/// A number: fixed, a range one is picked from each play, or following a context input (from
/// `from` at the input's `over.0` to `to` at `over.1`, clamped; give or take `jitter` of it;
/// without `from` and `to`, the input as it is).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(untagged)]
pub enum Num {
    Fixed(f32),
    Range { min: f32, max: f32 },
    Input {
        input: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        from: Option<f32>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        to: Option<f32>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        over: Option<(f32, f32)>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        jitter: Option<f32>,
    },
}

impl Default for Num {
    fn default() -> Self {
        Num::Fixed(0.0)
    }
}

impl Num {
    /// Its value for a play (`rng`'s pick) in moment `ctx`.
    pub fn pick(&self, rng: &mut Rng, ctx: &Context) -> f32 {
        match self {
            Num::Fixed(v) => *v,
            Num::Range { min, max } => min + (max - min) * rng.unit(),
            Num::Input { input, from, to, over, jitter } => {
                let x = ctx.value(input);
                let v = match (from, to) {
                    (Some(a), Some(b)) => {
                        let (lo, hi) = over.unwrap_or((0.0, 1.0));
                        let u = ((x - lo) / (hi - lo).max(1e-6)).clamp(0.0, 1.0);
                        a + (b - a) * u
                    }
                    _ => x,
                };
                match jitter {
                    Some(j) => v * (1.0 + j * rng.signed()),
                    None => v,
                }
            }
        }
    }
}

/// A value over a layer's length: a number, or points (time 0..1 of the layer, value) eased from
/// one to the next, with an optional wobble (rate in Hz, depth as a share of the value).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(untagged)]
pub enum Curve {
    Fixed(Num),
    Points {
        points: Vec<(f32, Num)>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        wobble: Option<(Num, Num)>,
    },
}

impl Default for Curve {
    fn default() -> Self {
        Curve::Fixed(Num::Fixed(0.0))
    }
}

/// A curve with its numbers picked for one play.
struct Picked {
    points: Vec<(f32, f32)>,
    wobble: Option<(f32, f32)>,
}

impl Curve {
    fn pick(&self, rng: &mut Rng, ctx: &Context) -> Picked {
        match self {
            Curve::Fixed(n) => Picked { points: vec![(0.0, n.pick(rng, ctx))], wobble: None },
            Curve::Points { points, wobble } => Picked {
                points: points.iter().map(|(t, n)| (*t, n.pick(rng, ctx))).collect(),
                wobble: wobble.as_ref().map(|(r, d)| (r.pick(rng, ctx), d.pick(rng, ctx))),
            },
        }
    }
}

impl Picked {
    /// The value at `u` (0..1 of the layer), `t` seconds in (for the wobble).
    fn at(&self, u: f32, t: f32) -> f32 {
        let p = &self.points;
        let v = if p.len() == 1 || u <= p[0].0 {
            p[0].1
        } else if u >= p[p.len() - 1].0 {
            p[p.len() - 1].1
        } else {
            let k = p.windows(2).position(|w| u <= w[1].0).unwrap_or(0);
            let (a, b) = (p[k], p[k + 1]);
            let s = ((u - a.0) / (b.0 - a.0).max(1e-6)).clamp(0.0, 1.0);
            a.1 + (b.1 - a.1) * smoother(s)
        };
        match self.wobble {
            Some((rate, depth)) => v * (1.0 + depth * (2.0 * PI * rate * t).sin()),
            None => v,
        }
    }
}

/// Eased 0..1 (smootherstep).
fn smoother(s: f32) -> f32 {
    s * s * s * (s * (s * 6.0 - 15.0) + 10.0)
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Wave {
    #[default]
    Sine,
    Saw,
    Square,
}

/// One clashing tone of a ring: frequency, loudness, and how long it rings (seconds to fall to
/// about a third).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Partial {
    pub freq: Num,
    pub amp: Num,
    pub decay: Num,
}

/// Where a layer's sound comes from.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Source {
    /// White noise.
    Noise,
    /// A tone, its frequency able to sweep and wobble.
    Tone { wave: Wave, freq: Curve },
    /// Clashing tones, each ringing down (metal).
    Partials(Vec<Partial>),
    /// `count` copies of `layer`, each starting somewhere in `spread` (seconds), each at a
    /// gain picked from `gain`, less by `falloff` for each one before it.
    Bursts {
        count: Num,
        spread: (Num, Num),
        gain: Num,
        #[serde(default)]
        falloff: f32,
        layer: Box<Layer>,
    },
}

impl Default for Source {
    fn default() -> Self {
        Source::Noise
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum FilterKind {
    #[default]
    Low,
    High,
    Band,
}

/// A filter: what it lets through around `freq` (Hz, a curve over the layer), how sharply.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Filter {
    pub kind: FilterKind,
    pub freq: Curve,
    #[serde(default = "default_q")]
    pub q: f32,
}

fn default_q() -> f32 {
    0.707
}

/// Attack (seconds, eased in), then a fall: down by e^-curve every `decay` seconds.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Envelope {
    pub attack: Num,
    pub decay: Num,
    #[serde(default = "default_curve")]
    pub curve: f32,
}

fn default_curve() -> f32 {
    4.0
}

/// A shape over a layer's whole length (u: 0..1).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Window {
    /// sin(πu)^power: up and down.
    Arch { power: f32 },
    /// A bell centred at `peak`, `width` wide.
    Bell { peak: Num, width: f32 },
    /// Up to `rise` (share of the length) as (u/rise)^power, then cut off over the last `cut`.
    Rise { rise: f32, cut: f32, power: f32 },
    /// From `from` up to 1 across the layer.
    Ramp { from: f32 },
}

/// One layer of a sound.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Layer {
    pub source: Source,
    /// When it starts (seconds) and how long it lasts (None: to the sound's end).
    #[serde(default)]
    pub start: Num,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub length: Option<Num>,
    #[serde(default = "one")]
    pub gain: Num,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub filters: Vec<Filter>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub envelope: Option<Envelope>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub window: Option<Window>,
    /// Raised to this power before the gain: a window or envelope's own shape sharpened.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub window_power: Option<f32>,
}

impl Layer {
    /// A plain layer of `source`: from the start, to the end, at full gain, unshaped.
    pub fn of(source: Source) -> Layer {
        Layer { source, start: Num::Fixed(0.0), length: None, gain: Num::Fixed(1.0), filters: Vec::new(), envelope: None, window: None, window_power: None }
    }
}

fn one() -> Num {
    Num::Fixed(1.0)
}

/// A sound: its length (seconds), its layers, master filters, and the peak it's normalised to.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Recipe {
    pub length: Num,
    pub layers: Vec<Layer>,
    #[serde(default)]
    pub filters: Vec<Filter>,
    #[serde(default = "default_peak")]
    pub peak: Num,
}

fn default_peak() -> Num {
    Num::Fixed(0.8)
}

impl Recipe {
    /// A recipe from a `.fabric-sound` file's text.
    pub fn parse(text: &str) -> Result<Recipe, String> {
        serde_json::from_str(text).map_err(|e| e.to_string())
    }
}

/// A small, seeded random source (xorshift).
pub struct Rng(u64);

impl Rng {
    pub fn new(seed: u64) -> Rng {
        Rng(seed.wrapping_mul(0x9E37_79B9_7F4A_7C15) | 1)
    }
    fn next(&mut self) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        self.0
    }
    /// 0..1.
    pub fn unit(&mut self) -> f32 {
        (self.next() >> 40) as f32 / (1u64 << 24) as f32
    }
    /// -1..1.
    fn signed(&mut self) -> f32 {
        self.unit() * 2.0 - 1.0
    }
}

/// Makes `recipe` into mono samples at `SYNTH_RATE`, as play `seed` picks its ranges, for
/// `ctx` (the moment's inputs).
pub fn render(recipe: &Recipe, seed: u64, ctx: &Context) -> Vec<f32> {
    let (mut out, peak) = render_raw(recipe, seed, ctx);
    finish(&mut out, peak);
    out
}

/// `render` before normalising: the samples, and the peak they're to be normalised to.
pub fn render_raw(recipe: &Recipe, seed: u64, ctx: &Context) -> (Vec<f32>, f32) {
    let (mut out, peak, mut rng) = render_layers(recipe, seed, ctx);
    master_filters(recipe, &mut out, &mut rng, ctx);
    (out, peak)
}

/// The recipe's master filters, on `out`.
fn master_filters(recipe: &Recipe, out: &mut [f32], rng: &mut Rng, ctx: &Context) {
    for f in &recipe.filters {
        let picked = f.freq.pick(rng, ctx);
        biquad(out, f.kind, &picked, f.q);
    }
}

/// The recipe's layers mixed (no master filters yet), its peak, and the random source as left.
fn render_layers(recipe: &Recipe, seed: u64, ctx: &Context) -> (Vec<f32>, f32, Rng) {
    let mut rng = Rng::new(seed);
    let seconds = recipe.length.pick(&mut rng, ctx).clamp(0.001, 10.0);
    let n = (seconds * SYNTH_RATE as f32) as usize;
    let mut out = vec![0.0f32; n];
    for layer in &recipe.layers {
        add_layer(&mut out, layer, 0, &mut rng, 1.0, ctx);
    }
    let peak = recipe.peak.pick(&mut rng, ctx);
    (out, peak, rng)
}

/// Adds `layer` into `out` from sample `offset` (plus its own start), times `scale`.
fn add_layer(out: &mut [f32], layer: &Layer, offset: usize, rng: &mut Rng, scale: f32, ctx: &Context) {
    let rate = SYNTH_RATE as f32;
    let start = offset + (layer.start.pick(rng, ctx).max(0.0) * rate) as usize;
    if start >= out.len() {
        return;
    }
    let n = match &layer.length {
        Some(l) => ((l.pick(rng, ctx).max(0.0) * rate) as usize).min(out.len() - start),
        None => out.len() - start,
    };
    if n == 0 {
        return;
    }
    let gain = layer.gain.pick(rng, ctx) * scale;
    let mut x = vec![0.0f32; n];
    match &layer.source {
        Source::Noise => {
            for v in &mut x {
                *v = rng.signed();
            }
        }
        Source::Tone { wave, freq } => {
            let f = freq.pick(rng, ctx);
            let mut phase = 0.0f32;
            for (i, v) in x.iter_mut().enumerate() {
                let t = i as f32 / rate;
                let step = f.at(i as f32 / n as f32, t) / rate;
                phase = (phase + step).fract();
                *v = match wave {
                    Wave::Sine => (2.0 * PI * phase).sin(),
                    Wave::Saw => 2.0 * phase - 1.0 - jump(phase, step),
                    Wave::Square => (if phase < 0.5 { 1.0 } else { -1.0 }) + jump(phase, step) - jump((phase + 0.5).fract(), step),
                };
            }
        }
        Source::Partials(list) => {
            for p in list {
                let (f, a, d) = (p.freq.pick(rng, ctx), p.amp.pick(rng, ctx), p.decay.pick(rng, ctx).max(1e-4));
                // (One too high for the rate would fold back as a tone that isn't in the chord)
                if f >= rate * 0.48 { continue; }
                for (i, v) in x.iter_mut().enumerate() {
                    let t = i as f32 / rate;
                    *v += a * (2.0 * PI * f * t).sin() * (-t / d).exp();
                }
            }
        }
        Source::Bursts { count, spread, gain: g, falloff, layer: inner } => {
            let count = count.pick(rng, ctx).round().max(0.0) as usize;
            let (a, b) = (spread.0.pick(rng, ctx), spread.1.pick(rng, ctx));
            for k in 0..count {
                let at = ((a + (b - a) * rng.unit()).max(0.0) * rate) as usize;
                let s = (g.pick(rng, ctx) - falloff * k as f32).max(0.0);
                add_layer(&mut x, inner, at, rng, s, ctx);
            }
        }
    }
    for f in &layer.filters {
        let picked = f.freq.pick(rng, ctx);
        biquad(&mut x, f.kind, &picked, f.q);
    }
    if let Some(e) = &layer.envelope {
        let (attack, decay) = (e.attack.pick(rng, ctx).max(1e-4), e.decay.pick(rng, ctx).max(1e-4));
        for (i, v) in x.iter_mut().enumerate() {
            let t = i as f32 / rate;
            let a = (t / attack).clamp(0.0, 1.0);
            let a = a * a * (3.0 - 2.0 * a);
            *v *= a * (-(t - attack).max(0.0) * e.curve / decay).exp();
        }
    }
    if let Some(w) = &layer.window {
        let peak = match w {
            Window::Bell { peak, .. } => peak.pick(rng, ctx),
            _ => 0.0,
        };
        let power = layer.window_power.unwrap_or(1.0);
        for (i, v) in x.iter_mut().enumerate() {
            let u = i as f32 / (n.max(2) - 1) as f32;
            let s = match w {
                Window::Arch { power } => (PI * u).sin().max(0.0).powf(*power),
                Window::Bell { width, .. } => (-((u - peak) / width.max(1e-4)).powi(2)).exp(),
                Window::Rise { rise, cut, power } => (u / rise.max(1e-4)).clamp(0.0, 1.0).powf(*power) * ((1.0 - u) / cut.max(1e-4)).clamp(0.0, 1.0),
                Window::Ramp { from } => from + (1.0 - from) * u,
            };
            *v *= s.powf(power);
        }
    }
    for (i, v) in x.iter().enumerate() {
        if let Some(o) = out.get_mut(start + i) {
            *o += v * gain;
        }
    }
}

/// What rounds off a wave's jump over the sample on each side of it (a "polyBLEP"). A jump straight from one sample to the next
/// has tones too high for the rate, which fold back as a rough noise under the note.
fn jump(phase: f32, step: f32) -> f32 {
    if step <= 0.0 { return 0.0; }
    if phase < step { let t = phase / step; t + t - t * t - 1.0 } else if phase > 1.0 - step { let t = (phase - 1.0) / step; t * t + t + t + 1.0 } else { 0.0 }
}

/// Filters `x` in place (a biquad; its frequency follows `freq` across `x`).
fn biquad(x: &mut [f32], kind: FilterKind, freq: &Picked, q: f32) {
    let n = x.len().max(1);
    let rate = SYNTH_RATE as f32;
    let (mut x1, mut x2, mut y1, mut y2) = (0.0f32, 0.0f32, 0.0f32, 0.0f32);
    let numbers = |i: usize| {
        let f = freq.at(i as f32 / n as f32, i as f32 / rate).clamp(10.0, rate * 0.45);
        let w = 2.0 * PI * f / rate;
        let alpha = w.sin() / (2.0 * q.max(0.05));
        let c = w.cos();
        let (b0, b1, b2) = match kind {
            FilterKind::Low => ((1.0 - c) / 2.0, 1.0 - c, (1.0 - c) / 2.0),
            FilterKind::High => ((1.0 + c) / 2.0, -(1.0 + c), (1.0 + c) / 2.0),
            FilterKind::Band => (alpha, 0.0, -alpha),
        };
        (b0, b1, b2, 1.0 + alpha, -2.0 * c, 1.0 - alpha)
    };
    // (One that stays put needs them once)
    let still = freq.points.len() == 1 && freq.wobble.is_none();
    let mut now = numbers(0);
    for i in 0..x.len() {
        if !still {
            now = numbers(i);
        }
        let (b0, b1, b2, a0, a1, a2) = now;
        let v = (b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0;
        x2 = x1;
        x1 = x[i];
        y2 = y1;
        y1 = v;
        x[i] = v;
    }
}

/// Centred, normalised to `peak`, eased in over a few milliseconds and out over a longer end, since a bell or a string that still
/// rings when its sound is over would click (no clicks).
fn finish(x: &mut [f32], peak: f32) {
    if x.is_empty() {
        return;
    }
    let mean = x.iter().sum::<f32>() / x.len() as f32;
    let top = x.iter().map(|v| (v - mean).abs()).fold(0.0f32, f32::max);
    let scale = if top > 0.0 { peak / top } else { 0.0 };
    for v in x.iter_mut() {
        *v = (*v - mean) * scale;
    }
    let ends = |seconds: f32| (x.len() / 4).min((seconds * SYNTH_RATE as f32) as usize);
    let (first, last) = (ends(0.004), ends(0.12));
    for i in 0..first {
        x[i] *= i as f32 / first as f32;
    }
    for i in 0..last {
        let j = x.len() - 1 - i;
        x[j] *= smoother(i as f32 / last as f32);
    }
}

