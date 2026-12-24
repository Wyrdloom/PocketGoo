use std::collections::HashMap;
use wasm_bindgen::{JsCast, JsValue};
use web_sys::{OffscreenCanvas, OffscreenCanvasRenderingContext2d, WebGl2RenderingContext as Gl, WebGlTexture};

/// The texture letters are kept in: so many of them across and down, each in a square of `CELL` pixels.
const ACROSS: usize = 16;
const CELL: usize = 102;
/// The size of a letter in its square, leaving room for tails and accents.
const SIZE: f32 = 72.0;
const WIDE: usize = ACROSS * CELL;

#[derive(Clone, Copy)]
pub struct Letter {
    /// The left and top of its square in the texture, from 0 to 1.
    pub u: f32,
    pub v: f32,
    /// How far along the next letter starts, for text of size 1.
    pub step: f32,
}

const DEVICE_FONTS: &str = "system-ui, -apple-system, 'Segoe UI', Roboto, 'Noto Sans', sans-serif";

/// Draws each letter once with the browser's own fonts, then reuses it at any size and color.
pub struct Letters {
    context: OffscreenCanvasRenderingContext2d,
    texture: WebGlTexture,
    known: HashMap<char, Letter>,
    /// Letters were added since the smaller copies of the texture were made.
    grown: bool,
}

impl Letters {
    /// A letter's square across the texture, from 0 to 1.
    pub const SQUARE: f32 = CELL as f32 / WIDE as f32;
    /// A letter's square, for text of size 1.
    pub const BOX: f32 = CELL as f32 / SIZE;

    pub fn new(gl: &Gl) -> Result<Self, JsValue> {
        let canvas = OffscreenCanvas::new(CELL as u32, CELL as u32)?;
        let context: OffscreenCanvasRenderingContext2d = canvas.get_context("2d")?.ok_or("This browser can't draw letters")?.dyn_into()?;
        context.set_font(&format!("800 {SIZE}px {DEVICE_FONTS}"));
        context.set_text_baseline("middle");
        let texture = gl.create_texture().ok_or("WebGL2 has no texture to give")?;
        gl.bind_texture(Gl::TEXTURE_2D, Some(&texture));
        gl.pixel_storei(Gl::UNPACK_ALIGNMENT, 1);
        let side = WIDE as i32;
        gl.tex_image_2d_with_i32_and_i32_and_i32_and_format_and_type_and_opt_u8_array(Gl::TEXTURE_2D, 0, Gl::R8 as i32, side, side, 0, Gl::RED, Gl::UNSIGNED_BYTE, Some(&vec![0; WIDE * WIDE]))?;
        for (name, value) in [
            (Gl::TEXTURE_MIN_FILTER, Gl::LINEAR_MIPMAP_LINEAR),
            (Gl::TEXTURE_MAG_FILTER, Gl::LINEAR),
            (Gl::TEXTURE_WRAP_S, Gl::CLAMP_TO_EDGE),
            (Gl::TEXTURE_WRAP_T, Gl::CLAMP_TO_EDGE),
        ] {
            gl.tex_parameteri(Gl::TEXTURE_2D, name, value as i32);
        }
        Ok(Self { context, texture, known: HashMap::new(), grown: true })
    }

    /// Makes the letters ready to draw with. Making the smaller copies is slow, so it's done once for all new letters.
    pub fn bind(&mut self, gl: &Gl) {
        gl.bind_texture(Gl::TEXTURE_2D, Some(&self.texture));
        if std::mem::take(&mut self.grown) {
            gl.generate_mipmap(Gl::TEXTURE_2D);
        }
    }

    /// Draws every letter afresh in Nunito, once it has come. It's never asked for before then: Chromium remembers what it
    /// used in its place, and would go on using that.
    pub fn in_nunito(&mut self) {
        self.context.set_font(&format!("800 {SIZE}px Nunito, {DEVICE_FONTS}"));
        self.known.clear();
    }

    pub fn get(&mut self, gl: &Gl, ch: char) -> Result<Letter, JsValue> {
        if let Some(letter) = self.known.get(&ch) {
            return Ok(*letter);
        }
        if self.known.len() == ACROSS * ACROSS {
            // (More letters than any alphabet game shows at once, so start over rather than grow without end)
            self.known.clear();
        }
        let at = self.known.len();
        let (x, y) = (at % ACROSS * CELL, at / ACROSS * CELL);
        let text = ch.to_string();
        let step = self.context.measure_text(&text)?.width() as f32 / SIZE;
        let side = CELL as f64;
        self.context.clear_rect(0.0, 0.0, side, side);
        self.context.fill_text(&text, f64::from(CELL as f32 - step * SIZE) / 2.0, side / 2.0)?;
        let pixels = self.context.get_image_data(0.0, 0.0, side, side)?.data();
        let cover: Vec<u8> = pixels.iter().skip(3).step_by(4).copied().collect();
        gl.bind_texture(Gl::TEXTURE_2D, Some(&self.texture));
        gl.tex_sub_image_2d_with_i32_and_i32_and_u32_and_type_and_opt_u8_array(Gl::TEXTURE_2D, 0, x as i32, y as i32, CELL as i32, CELL as i32, Gl::RED, Gl::UNSIGNED_BYTE, Some(&cover))?;
        self.grown = true;
        let letter = Letter { u: x as f32 / WIDE as f32, v: y as f32 / WIDE as f32, step };
        self.known.insert(ch, letter);
        Ok(letter)
    }

    /// How wide text of size 1 is.
    pub fn width(&mut self, gl: &Gl, text: &str) -> Result<f32, JsValue> {
        let mut sum = 0.0;
        for ch in text.chars() {
            sum += self.get(gl, ch)?.step;
        }
        Ok(sum)
    }

    /// Text in lines no wider than its box, at the largest size up to its own that fits.
    pub fn fit(&mut self, gl: &Gl, text: &str, size: f32, wide: f32, high: f32) -> Result<(Vec<String>, f32), JsValue> {
        let mut size = size;
        loop {
            let mut lines = Vec::new();
            let mut widest: f32 = 0.0;
            for part in text.split('\n') {
                let mut line = String::new();
                for word in part.split(' ') {
                    let longer = if line.is_empty() { word.to_string() } else { format!("{line} {word}") };
                    if !line.is_empty() && self.width(gl, &longer)? * size > wide {
                        lines.push(std::mem::replace(&mut line, word.to_string()));
                    } else {
                        line = longer;
                    }
                }
                lines.push(line);
            }
            for line in &lines {
                widest = widest.max(self.width(gl, line)? * size);
            }
            if (widest <= wide && lines.len() as f32 * size * LINE <= high.max(size * LINE)) || size < 0.012 {
                return Ok((lines, size));
            }
            size *= 0.92;
        }
    }
}

/// From one line of text to the next, for text of size 1.
pub const LINE: f32 = 1.2;
