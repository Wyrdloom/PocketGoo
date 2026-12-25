//! Writes a song as a WAV file, to listen to: `cargo run --release -p fabric_music --example wav -- song.json out.wav 60 intensity=0.5`

use fabric_music::{Band, synth::SYNTH_RATE};
use std::collections::HashMap;

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [song, out, seconds, moment @ ..] = &args[..] else { panic!("song.json out.wav seconds [name=value or name=value@second]...") };
    let seconds: f64 = seconds.parse().unwrap();
    let mut band = Band::read(&std::fs::read_to_string(song).unwrap()).unwrap_or_else(|e| panic!("{song}: {e}"));
    let mut moments: Vec<(f64, &str, f32)> = moment.iter().map(|m| {
        let (name, rest) = m.split_once('=').unwrap();
        let (value, at) = rest.split_once('@').unwrap_or((rest, "0"));
        (at.parse().unwrap(), name, value.parse().unwrap())
    }).collect();
    let rate = SYNTH_RATE as f64;
    let mut mix = vec![0.0f32; (seconds * rate) as usize];
    let mut notes = HashMap::new();
    let mut at = 0.0;
    while at < seconds {
        moments.retain(|&(when, name, value)| { if when <= at { band.set(name, value); } when > at });
        at += 0.25;
        let cues = band.play(at);
        notes.extend(band.fresh());
        for cue in cues {
            let start = (cue.at * rate) as usize;
            for (i, x) in notes[&cue.sample].iter().enumerate() { if let Some(o) = mix.get_mut(start + i) { *o += x * cue.gain; } }
        }
    }
    let peak = mix.iter().fold(0.0f32, |m, x| m.max(x.abs()));
    let level = (mix.iter().map(|x| x * x).sum::<f32>() / mix.len() as f32).sqrt();
    eprintln!("{song}: peak {peak:.2}, level {level:.3}");
    let mut bytes = Vec::new();
    let data = mix.len() as u32 * 2;
    bytes.extend(b"RIFF"); bytes.extend((36 + data).to_le_bytes()); bytes.extend(b"WAVEfmt "); bytes.extend(16u32.to_le_bytes());
    bytes.extend([1u8, 0, 1, 0]); bytes.extend(SYNTH_RATE.to_le_bytes()); bytes.extend((SYNTH_RATE * 2).to_le_bytes()); bytes.extend([2u8, 0, 16, 0]);
    bytes.extend(b"data"); bytes.extend(data.to_le_bytes());
    // (As loud as it is on the page, so songs can be compared, and never bent: squashing the peaks adds a rough edge of its own)
    let turn = 0.98 / peak.max(0.98);
    for x in mix { bytes.extend(((x * turn * 32000.0) as i16).to_le_bytes()); }
    std::fs::write(out, bytes).unwrap();
}
