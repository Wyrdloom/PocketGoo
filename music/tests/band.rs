//! What a song plays, and when.

use fabric_music::{Band, Cue, Song, Texture, instruments, parse_pattern, synth::SYNTH_RATE};

const SONG: &str = r#"{
    "tempo": 120, "beats_per_bar": 4, "gain": 1, "loop_from": 1,
    "instruments": { "lead": { "sound": "flute", "gain": 1 }, "drum": { "sound": "snare", "gain": 1 } },
    "patterns": { "tune": "C4:1 E4+G4:1 r:2", "beat": "x:2" },
    "sections": [{ "name": "in", "bars": 1, "gain": 1 }, { "name": "round", "bars": 1, "gain": 1 }],
    "tracks": [
        { "name": "lead", "instrument": "lead", "gain": 1, "parts": ["tune", ""] },
        { "name": "drum", "instrument": "drum", "gain": { "input": "intensity", "from": 0, "to": 1 }, "parts": ["", "beat"] }
    ]
}"#;

fn starts(cues: &[Cue]) -> Vec<f64> { cues.iter().map(|c| (c.at * 1000.0).round() / 1000.0).collect() }

#[test]
fn notes_start_on_their_beats_and_the_song_goes_round_from_its_loop() {
    let mut band = Band::read(SONG).unwrap();
    band.set("intensity", 1.0);
    // (Half a second a beat, so a bar is two)
    assert_eq!(starts(&band.play(2.0)), [0.0, 0.5, 0.5]);
    assert_eq!(starts(&band.play(6.0)), [2.0, 3.0, 4.0, 5.0], "the drum's section goes round");
    let mut bits = Band::read(SONG).unwrap();
    bits.set("intensity", 1.0);
    let small: Vec<f64> = (1..=60).flat_map(|n| starts(&bits.play(n as f64 / 10.0))).collect();
    assert_eq!(small, [0.0, 0.5, 0.5, 2.0, 3.0, 4.0, 5.0], "in small pieces it's the same");
}

#[test]
fn a_track_comes_in_with_the_moment() {
    let mut band = Band::read(SONG).unwrap();
    assert_eq!(band.play(6.0).len(), 3, "the drum waits for a fight");
    band.set("intensity", 1.0);
    let gains: Vec<f32> = band.play(12.0).iter().map(|c| c.gain).collect();
    assert!(gains.windows(2).all(|two| two[0] <= two[1]) && gains[0] < 0.5 && *gains.last().unwrap() > 0.79, "it eases in: {gains:?}");
}

#[test]
fn every_note_has_samples_and_is_made_only_a_few_times() {
    let mut band = Band::read(SONG).unwrap();
    band.set("intensity", 1.0);
    let cues = band.play(60.0);
    let fresh = band.fresh();
    assert!(cues.iter().all(|c| fresh.iter().any(|(number, _)| *number == c.sample)));
    assert!(fresh.len() <= 8, "{} made", fresh.len());
    assert!(fresh.iter().all(|(_, samples)| samples.iter().any(|x| x.abs() > 0.1) && samples.iter().all(|x| x.abs() <= 1.0)));
    let flute = fresh.iter().find(|(number, _)| *number == cues[0].sample).unwrap();
    assert_eq!(flute.1.len(), SYNTH_RATE as usize / 2, "as long as its beat");
    assert!(band.fresh().is_empty() && band.dropped().is_empty());
}

#[test]
fn a_texture_swaps_instruments_and_adds_its_own() {
    let texture = Texture::parse(r#"{
        "instruments": { "bell": { "sound": "glass", "gain": 1 }, "shake": { "sound": "shaker", "gain": 1 } },
        "swaps": { "lead": "bell" }, "patterns": { "shakes": "r:3 x:1" }, "low_pass": 5000, "echo": { "beats": 1, "feedback": 0.4, "mix": 0.3 },
        "tracks": [{ "name": "shake", "instrument": "shake", "pattern": "shakes", "gain": 1 }]
    }"#).unwrap();
    let mut band = Band::read(SONG).unwrap();
    band.set_texture(Some(texture)).unwrap();
    assert_eq!(starts(&band.play(2.0)), [0.0, 0.5, 0.5, 1.5]);
    assert!((band.room().low_pass - 5000.0).abs() < 1.0 && (band.room().echo - 0.5).abs() < 0.01);
    band.set_texture(None).unwrap();
    band.play(8.0);
    assert!(band.room().low_pass > 19_000.0 && band.room().mix < 0.01, "it goes out again");
    assert!(band.play(20.0).is_empty(), "and its own tracks with it");
}

#[test]
fn mistakes_are_named() {
    for (wrong, right, said) in [("\"tune\", \"\"", "\"tuna\", \"\"", "no pattern named tuna"), ("\"flute\"", "\"kazoo\"", "no sound named kazoo"), ("C4:1", "H4:1", "note H4 in H4:1")] {
        let e = Band::read(&SONG.replace(wrong, right)).err().unwrap();
        assert!(e.contains(said), "{e}");
    }
    assert!(parse_pattern("C4:0").is_err() && Song::parse("{").is_err());
}

#[test]
fn every_instrument_plays_low_and_high() {
    for name in instruments().keys() {
        let song = SONG.replace("\"flute\"", &format!("{name:?}")).replace("C4:1 E4+G4:1", "C2:1 C4:1 C6:1");
        let mut band = Band::read(&song).unwrap();
        assert_eq!(band.play(2.0).len(), 3, "{name}");
        for (_, samples) in band.fresh() { assert!(samples.iter().all(|x| x.is_finite()) && samples.iter().any(|x| x.abs() > 0.05), "{name} is silent"); }
    }
}

/// How strong one tone is in some samples.
fn tone(samples: &[f32], freq: f32) -> f32 {
    let (mut c, mut s) = (0.0f64, 0.0f64);
    for (i, x) in samples.iter().enumerate() {
        let a = f64::from(freq) * i as f64 / f64::from(SYNTH_RATE) * std::f64::consts::TAU;
        c += f64::from(*x) * a.cos();
        s += f64::from(*x) * a.sin();
    }
    (c.hypot(s) * 2.0 / samples.len() as f64) as f32
}

#[test]
fn a_held_note_has_no_static_under_it() {
    use fabric_music::synth::{Context, Recipe, render};
    // The 21st tone of a saw at 1,500 would fold back to 500
    for wave in ["saw", "square"] {
        let raw = Recipe::parse(&format!(r#"{{ "length": 1, "layers": [{{ "source": {{ "tone": {{ "wave": "{wave}", "freq": 1500 }} }} }}] }}"#)).unwrap();
        let samples = render(&raw, 1, &Context::default());
        let mid = &samples[3200..28800];
        assert!(tone(mid, 1500.0) > 0.4 && tone(mid, 500.0) < 0.002, "{wave}: {}", tone(mid, 500.0));
    }
    // A ringing sound's own high tones are left out rather than folded: 9 times 2,500 would come back at 9,500
    let samples = render(&instruments()["marimba"], 1, &Context::default().with_value("freq", 2500.0));
    assert!(tone(&samples[..3200], 2500.0) > 0.1 && tone(&samples[..3200], 9500.0) < tone(&samples[..3200], 2500.0) / 50.0);
    // A flute's breath is gone while its note is held: what's far above its two tones is next to nothing
    let flute = &instruments()["flute"];
    let samples = render(flute, 1, &Context::default().with_value("freq", 440.0).with_value("length", 2.0));
    let held = &samples[24000..48000];
    let hiss: f32 = (0..60).map(|i| tone(held, 1800.0 + i as f32 * 31.0)).fold(0.0, f32::max);
    assert!(hiss < tone(held, 440.0) / 2000.0, "{hiss}");
}

#[test]
fn making_notes_ahead_changes_nothing_but_when_they_are_made() {
    let (mut plain, mut ahead) = (Band::read(SONG).unwrap(), Band::read(SONG).unwrap());
    for second in 1..12 {
        if second == 4 { for band in [&mut plain, &mut ahead] { band.set("intensity", 1.0); } }
        ahead.ready(f64::from(second) + 3.0);
        let made = ahead.fresh().len();
        let (want, got) = (plain.play(f64::from(second)), ahead.play(f64::from(second)));
        assert_eq!(starts(&want), starts(&got));
        assert!(want.iter().zip(&got).all(|(a, b)| a.gain == b.gain));
        assert_eq!(ahead.fresh().len(), 0, "{made} were made ahead, and still one was missing");
    }
}

#[test]
fn a_tempo_that_follows_the_moment_makes_few_notes_anew() {
    let song = SONG.replace("\"tempo\": 120", r#""tempo": { "input": "intensity", "from": 100, "to": 130 }"#).replace("\"loop_from\": 1", "\"loop_from\": 0");
    let mut band = Band::read(&song).unwrap();
    for i in 0..60 {
        band.set("intensity", if i / 5 % 2 == 0 { 0.0 } else { 1.0 });
        band.play(f64::from(i) + 1.0);
    }
    let made = band.fresh().len();
    // (Three flute notes at up to nine speeds, and the drum, each in two takes at most)
    assert!(made <= 56, "{made} made");
}

/// Every song on the site, as (name, text).
fn songs() -> Vec<(String, String)> {
    let folder = concat!(env!("CARGO_MANIFEST_DIR"), "/../webapp/root_files/music");
    let files = std::fs::read_dir(folder).unwrap().map(|file| file.unwrap().path());
    let mut songs: Vec<_> = files.filter(|path| path.extension().is_some_and(|e| e == "json") && !path.ends_with("songs.json"))
        .map(|path| (path.file_stem().unwrap().to_string_lossy().into_owned(), std::fs::read_to_string(&path).unwrap())).collect();
    songs.sort();
    songs
}

#[test]
fn every_song_plays_through_and_round_again() {
    let songs = songs();
    assert!(!songs.is_empty());
    std::thread::scope(|scope| for (name, text) in &songs {
        scope.spawn(move || {
            let mut band = Band::read(text).unwrap_or_else(|e| panic!("{name}: {e}"));
            let song: serde_json::Value = serde_json::from_str(text).unwrap();
            for (input, value) in song["jukebox"].as_object().into_iter().flatten() { band.set(input, value.as_f64().unwrap() as f32); }
            let rate = SYNTH_RATE as usize;
            let mut sounds: Vec<Vec<f32>> = Vec::new();
            let mut heard = vec![0.0f32; 200 * rate];
            for second in 1..=195 {
                let cues = band.play(f64::from(second));
                for (id, samples) in band.fresh() {
                    let id = id as usize;
                    if sounds.len() <= id { sounds.resize(id + 1, Vec::new()); }
                    sounds[id] = samples;
                }
                for cue in cues {
                    let from = (cue.at * rate as f64) as usize;
                    for (into, x) in heard[from..].iter_mut().zip(&sounds[cue.sample as usize]) { *into += x * cue.gain; }
                }
            }
            let peak = heard.iter().fold(0.0f32, |most, x| most.max(x.abs()));
            assert!((0.3..=1.0).contains(&peak), "{name} is too loud or too soft: its loudest moment is {peak}");
            // (A gap where it goes round, or a part that was left empty, is a silence)
            for (i, part) in heard[..190 * rate].chunks(2 * rate).enumerate() {
                assert!(part.iter().any(|x| x.abs() > 0.01), "{name} is silent at {} seconds", i * 2);
            }
        });
    });
}
