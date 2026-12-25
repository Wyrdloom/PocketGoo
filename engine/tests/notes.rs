//! Notes for music, handed to the page with the moment each is played on, and what a game tells its song.

use fabric_engine_web::{Note, Player};

fn play(script: &str) -> Player {
    let data = r##"{ "name": "Test", "background": "#ffffff", "height": 1, "sounds": { "bass": {} } }"##;
    let script = format!("fn draw() {{ }} fn finished() {{ false }} fn start(p) {{ #{{ time: 0.0, next: 1 }} }} {script}");
    Player::new(data, &script, 0, 1, "").unwrap()
}

#[test]
fn every_note_is_handed_over_once_with_its_own_moment() {
    let mut player = play(
        "fn on_frame(seconds) {
            this.time += seconds;
            let notes = [];
            while this.next * 0.25 < this.time + 0.3 { notes.push(#{ sound: \"bass\", at: this.next * 0.25, up: this.next % 12, time: 0.2, loud: 0.5 }); this.next += 1; }
            if !notes.is_empty() { play_notes(this.time, notes); }
            true
        }",
    );
    let mut heard: Vec<Note> = Vec::new();
    // (Uneven frames, as on a busy phone)
    for i in 0..500 {
        player.frame([0.016, 0.017, 0.05, 0.09][i % 4]).unwrap();
        if let Some(music) = player.status().unwrap().music {
            for note in music.notes {
                assert!(note.at > music.now, "a note comes before its moment");
                heard.push(note);
            }
        }
    }
    assert!(heard.len() > 60);
    for (i, note) in heard.iter().enumerate() {
        assert!((note.at - (i + 1) as f64 * 0.25).abs() < 1e-9);
        assert_eq!((note.up, note.time, note.loud), (((i + 1) % 12) as f32, Some(0.2), 0.5));
    }
    assert!(player.status().unwrap().music.is_none());
}

#[test]
fn a_note_without_a_moment_is_a_mistake() {
    let mut player = play("fn on_frame(seconds) { play_notes(0, [#{ sound: \"bass\" }]); true }");
    assert!(player.frame(0.02).unwrap_err().contains("at"));
}

/// What the page is told about the moment, or nothing when it's as it was.
fn moment(player: &mut Player) -> Option<Vec<(String, f32)>> {
    player.status().unwrap().moment.map(|all| all.into_iter().collect())
}

#[test]
fn a_song_is_told_what_the_moment_is_like_only_when_that_changes() {
    let mut player = play(
        "fn on_frame(seconds) { this.time += seconds; music(\"intensity\", if this.time < 1.0 { 0.0 } else { 7 }); true }
        fn on_key(key) { if key == \"t\" { this.talk = [[\"you\", \"Hello\"]]; } else { this.talk = []; } true }",
    );
    // (The page starts from nothing too, so a game opened again leaves nothing of the one before)
    assert_eq!(moment(&mut player), Some(vec![]));
    for _ in 0..10 { player.frame(0.05).unwrap(); }
    assert_eq!(moment(&mut player), None);
    for _ in 0..12 { player.frame(0.05).unwrap(); }
    assert_eq!(moment(&mut player), Some(vec![("intensity".into(), 1.0)]), "never more than 1");
    player.frame(0.1).unwrap();
    assert_eq!(moment(&mut player), None);
    player.key("t").unwrap();
    assert_eq!(moment(&mut player), Some(vec![("intensity".into(), 1.0), ("quiet".into(), 1.0)]), "it's quieter while somebody talks");
    player.key("x").unwrap();
    assert_eq!(moment(&mut player), Some(vec![("intensity".into(), 1.0)]));
    player.reset().unwrap();
    assert_eq!(moment(&mut player), Some(vec![]));
}
