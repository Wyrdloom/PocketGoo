//! Goo Band: whatever is chosen, every note is on the beat and none clash. Every wish can be met with who's there by then,
//! and a song comes back from its link just as it was.

mod common;

use common::*;
use fabric_engine_web::{Note, Player, Random};
use serde_json::{Value, json};
use std::collections::HashMap;

const GAME: &str = "goo-band";

fn data() -> Value {
    serde_json::from_str(&read(GAME, "game.json")).unwrap()
}

/// Lets time pass, in frames as uneven as a phone's, and gives the notes that were handed over.
fn listen(player: &mut Player, seconds: f32) -> Vec<Note> {
    let (mut heard, mut left) = (Vec::new(), seconds);
    let mut frames = [0.016, 0.02, 0.07, 0.033].iter().cycle();
    while left > 0.0 {
        let step = *frames.next().unwrap();
        player.frame(step).unwrap();
        left -= step;
        if let Some(music) = player.status().unwrap().music {
            for note in &music.notes {
                assert!(note.at > music.now - 0.001, "{note:?} came too late, at {}", music.now);
            }
            heard.extend(music.notes);
        }
    }
    heard
}

fn hush(player: &mut Player) {
    while player.spots().iter().any(|s| s.id == "skip") {
        press_spot(player, "skip");
    }
}

fn begin() -> Player {
    let mut player = open(GAME, 0, 5).unwrap();
    hush(&mut player);
    player
}

fn put(player: &mut Player, value: Value) {
    player.act(&json!(["set", value])).unwrap();
}

fn ids(data: &Value, list: &str) -> Vec<String> {
    data["content"][list].as_array().unwrap().iter().map(|m| m["id"].as_str().unwrap().to_string()).collect()
}

/// A stage with these on it, each with one of their loops.
fn part(who: &[(&str, usize)]) -> Value {
    (0..8).map(|i| who.get(i).map_or(json!({ "id": "", "riff": 0 }), |(id, riff)| json!({ "id": id, "riff": riff }))).collect()
}

/// One test for each of everybody's three loops, so they can run at once.
#[test]
fn nothing_clashes_or_leaves_the_beat_in_the_first_loops() {
    never_clashes(0);
}

#[test]
fn nothing_clashes_or_leaves_the_beat_in_the_second_loops() {
    never_clashes(1);
}

#[test]
fn nothing_clashes_or_leaves_the_beat_in_the_third_loops() {
    never_clashes(2);
}

fn never_clashes(riff: usize) {
    let data = data();
    let members = data["content"]["members"].as_array().unwrap();
    let drums: Vec<&str> = members.iter().filter(|m| m["plays"] == "beat").map(|m| m["id"].as_str().unwrap()).collect();
    let pitched: Vec<&str> = members.iter().filter(|m| m["plays"] != "beat").map(|m| m["id"].as_str().unwrap()).collect();
    let mut player = begin();
    let parts = |parts: [Value; 4]| json!({ "parts": parts, "whole": false, "part": 0, "have": ids(&data, "members"), "moods": ids(&data, "moods"), "talk": [], "party": 0.0 });
    for mood in data["content"]["moods"].as_array().unwrap() {
        let step = 15.0 / mood["speed"].as_f64().unwrap();
        // Everybody with a note, on two and a bit stages, each with the same one of its loops
        {
            let mut heard: Vec<Note> = Vec::new();
            for group in pitched.chunks(7) {
                let mut who: Vec<(&str, usize)> = group.iter().map(|id| (*id, riff)).collect();
                who.push((drums[riff], riff));
                let mut state = parts([part(&who), part(&[]), part(&[]), part(&[])]);
                state["mood"] = mood["id"].clone();
                state["playing"] = json!(false);
                state["wish"] = json!({ "who": "", "color": "ink", "wears": [], "says": "", "needs": [["parts", 9]], "gives": "", "thanks": "" });
                put(&mut player, state);
                press_spot(&mut player, "play");
                let zero = player.state()["zero"].as_f64().unwrap();
                let notes = listen(&mut player, step as f32 * 58.0);
                assert!(notes.len() > 30);
                for mut note in notes {
                    // On a sixteenth, or a swung one
                    let at = (note.at - zero) / step;
                    let part = at - (at + 1e-6).floor();
                    let swing = mood["swing"].as_f64().unwrap();
                    assert!(part.abs() < 1e-4 || (part - swing).abs() < 1e-4, "{note:?} is {part} off the beat");
                    if !drums.contains(&note.sound.as_str()) {
                        note.at -= zero;
                        heard.push(note);
                    }
                }
            }
            for (i, a) in heard.iter().enumerate() {
                for b in &heard[i + 1..] {
                    let together = a.at < b.at + f64::from(b.time.unwrap()) - 0.02 && b.at < a.at + f64::from(a.time.unwrap()) - 0.02;
                    let apart = (a.up - b.up).rem_euclid(12.0);
                    assert!(!together || (apart != 1.0 && apart != 11.0), "{a:?} and {b:?} clash in {}", mood["name"]);
                }
            }
        }
    }
}

/// Puts on a part, or more, that a wish asks for, out of who's in the band.
fn meet(player: &mut Player, data: &Value) {
    let state = player.state();
    let have = |id: &str| state["have"].as_array().unwrap().iter().any(|h| h == id);
    let members = data["content"]["members"].as_array().unwrap();
    let kind_of: HashMap<&str, &str> = members.iter().map(|m| (m["id"].as_str().unwrap(), m["kind"].as_str().unwrap())).collect();
    let (mut who, mut banned, mut all, mut parts): (Vec<&str>, Vec<&str>, Option<usize>, u64) = (vec![], vec![], None, 1);
    let mut mood = None;
    for need in state["wish"]["needs"].as_array().unwrap() {
        match need[0].as_str().unwrap() {
            "mood" => mood = need[1].as_str(),
            "who" => who.push(need[1].as_str().unwrap()),
            "all" => all = Some(need[1].as_u64().unwrap() as usize),
            "parts" => parts = need[1].as_u64().unwrap(),
            kind if need[1] == 0 => banned.push(kind),
            kind => {
                let of: Vec<&str> = members.iter().map(|m| m["id"].as_str().unwrap()).filter(|id| kind_of[id] == kind && have(id) && !who.contains(id)).collect();
                who.extend(&of[..need[1].as_u64().unwrap() as usize]);
            }
        }
    }
    let more = members.iter().map(|m| m["id"].as_str().unwrap()).filter(|id| have(id) && !banned.contains(&kind_of[id]) && !who.contains(id)).collect::<Vec<_>>();
    let wanted = all.unwrap_or(who.len().max(1));
    who.extend(&more[..wanted - who.len()]);
    if let Some(mood) = mood {
        press_spot(player, "tab3");
        press_spot(player, &format!("mood {mood}"));
    }
    for at in 0..parts {
        press_spot(player, &format!("part{at}"));
        // Off with whoever was on, then on with the ones who are wanted
        for i in 0..8 {
            if player.state()["part"] == at && player.state()["parts"][at as usize][i]["id"] != "" {
                press_spot(player, &format!("on{i}"));
                press_spot(player, "off");
            }
        }
        for id in &who {
            let page = match kind_of[id] { "beat" | "low" => 0, "chord" | "tune" => 1, _ => 2 };
            press_spot(player, &format!("tab{page}"));
            press_spot(player, &format!("add {id}"));
        }
    }
}

#[test]
fn every_wish_can_be_met_and_the_whole_band_gets_together() {
    let data = data();
    let story = data["content"]["wishes"].as_array().unwrap().len();
    let mut player = begin();
    // The story's wishes, and then some of the ones without end
    for met in 0..story + 12 {
        assert_eq!(player.state()["met"], met);
        meet(&mut player, &data);
        for _ in 0..80 {
            listen(&mut player, 0.25);
            if player.state()["met"] != met {
                break;
            }
        }
        assert_eq!(player.state()["met"], met + 1, "not met: {} by {} in {}, changed at {}, beat {}", player.state()["wish"], player.state()["parts"], player.state()["mood"], player.state()["changed"], player.state()["beat"]);
        listen(&mut player, 6.0);
        hush(&mut player);
        if met == 9 {
            let mut again = open(GAME, 0, 5).unwrap();
            assert!(again.restore(&player.save()).unwrap());
            assert_eq!(again.state(), player.state());
            player = again;
        }
    }
    let state = player.state();
    assert_eq!(state["have"].as_array().unwrap().len(), ids(&data, "members").len());
    assert_eq!(state["moods"].as_array().unwrap().len(), ids(&data, "moods").len());
}

#[test]
fn anybody_can_be_put_on_without_the_wish_being_met() {
    // (A wish is something to listen for, so it isn't met by whatever comes first)
    let mut player = begin();
    press_spot(&mut player, "add thud");
    press_spot(&mut player, "add grumbo");
    listen(&mut player, 9.0);
    assert_eq!(player.state()["met"], 0);
    assert_eq!(player.state()["parts"][0][1]["id"], "grumbo");
}

#[test]
fn a_song_comes_back_from_its_link_and_the_players_own_waits() {
    let data = data();
    let (members, moods) = (ids(&data, "members"), ids(&data, "moods"));
    let mut random = Random::new(6);
    for _ in 0..20 {
        let mut stages = [json!([]), json!([]), json!([]), json!([])];
        for stage in &mut stages {
            let mut who = members.clone();
            random.shuffle(&mut who);
            let some: Vec<(&str, usize)> = who[..random.below(8) + 1].iter().map(|id| (id.as_str(), random.below(3))).collect();
            *stage = part(&some);
        }
        let mut player = begin();
        put(&mut player, json!({ "parts": stages, "mood": random.pick(&moods).unwrap(), "pace": random.below(3) }));
        let link = player.status().unwrap().link;
        let mut other = begin();
        press_spot(&mut other, "add thud");
        let own = other.status().unwrap().link;
        assert!(other.open_link(&link).unwrap());
        for name in ["parts", "mood", "pace"] {
            assert_eq!(other.state()[name], player.state()[name]);
        }
        assert_eq!(other.status().unwrap().link, link);
        assert_eq!(other.state()["before"], own);
        // Tapping their own puts it back
        press_spot(&mut other, "song0");
        assert_eq!(other.status().unwrap().link, own);
    }
}

#[test]
fn a_made_up_link_changes_nothing() {
    let good = {
        let mut player = begin();
        press_spot(&mut player, "add thud");
        player.status().unwrap().link
    };
    let mut player = begin();
    let before = player.state();
    let twice = format!("{}{}{}", &good[..2], &good[2..4].repeat(2), &good[6..]);
    for bad in ["", "abc", &good[1..], &good.replace('0', "z"), &good.replace('0', "_"), &good.to_uppercase().replace('0', "Q"), &"0".repeat(66), &twice] {
        assert!(!player.open_link(bad).unwrap(), "{bad}");
        assert_eq!(player.state(), before);
    }
}

#[test]
fn songs_are_kept_and_taken_off() {
    let mut player = begin();
    press_spot(&mut player, "tab4");
    press_spot(&mut player, "keep");
    assert_eq!(player.state()["songs"], json!([]), "there's nothing to keep yet");
    press_spot(&mut player, "tab0");
    press_spot(&mut player, "add thud");
    press_spot(&mut player, "tab4");
    press_spot(&mut player, "keep");
    let first = player.status().unwrap().link;
    press_spot(&mut player, "tab0");
    press_spot(&mut player, "add tisk");
    press_spot(&mut player, "tab4");
    press_spot(&mut player, "keep");
    assert_eq!(player.state()["songs"].as_array().unwrap().len(), 2);
    press_spot(&mut player, "song1");
    assert_eq!(player.status().unwrap().link, first);
    press_spot(&mut player, "keep");
    assert_eq!(player.state()["songs"].as_array().unwrap().len(), 1);
}

#[test]
fn a_new_speed_or_mood_never_misses_a_beat() {
    let mut player = begin();
    let data = data();
    put(&mut player, json!({ "parts": [part(&[("tisk", 2)]), part(&[]), part(&[]), part(&[])], "moods": ids(&data, "moods") }));
    let mut heard = listen(&mut player, 2.0);
    press_spot(&mut player, "tab3");
    for spot in ["pace2", "mood brave", "pace0", "mood rainy", "pace1"] {
        press_spot(&mut player, spot);
        heard.extend(listen(&mut player, 1.5));
    }
    let longest = 15.0 / 76.0 / 0.84;
    for pair in heard.windows(2) {
        let gap = pair[1].at - pair[0].at;
        assert!(gap > 0.05 && gap < longest * 2.0 + 0.01, "{gap} between {pair:?}");
    }
}

/// Whatever room there is beside the view, everything can be pressed, lies over nothing else, and is on the screen.
#[test]
fn at_any_width_nothing_lies_over_anything_else_or_past_the_screen() {
    for beside in [0.0_f32, 0.4, 0.8, 1.07, 1.6] {
        let mut player = begin();
        player.set_spare([beside, 0.0]).unwrap();
        let mut look = |player: &mut Player, press: &str, needs: &str| {
            press_spot(player, press);
            let spots: Vec<_> = player.spots().iter().map(|s| (s.id.clone(), s.x, s.y, s.w, s.h)).collect();
            assert!(spots.iter().any(|s| s.0 == needs), "no {needs} after {press} at {beside}");
            let a = if beside < 0.75 { 0.0 } else { beside };
            for (i, s) in spots.iter().enumerate() {
                assert!(s.1 >= -a && s.1 + s.3 <= 1.0 + a && s.2 >= 0.0 && s.2 + s.4 <= 1.6, "after {press} at {beside}: {s:?}");
                for o in &spots[i + 1..] {
                    let apart = s.1 + s.3 <= o.1 + 0.001 || o.1 + o.3 <= s.1 + 0.001 || s.2 + s.4 <= o.2 + 0.001 || o.2 + o.4 <= s.2 + 0.001;
                    // (Two who stand beside each other on the stage share a little of the floor)
                    assert!(apart || (s.0.starts_with("on") && o.0.starts_with("on")), "after {press} at {beside}: {s:?} over {o:?}");
                }
            }
        };
        look(&mut player, "add thud", "on0");
        look(&mut player, "tab3", "pace2");
        look(&mut player, "tab4", "keep");
        look(&mut player, "keep", "song0");
        look(&mut player, "on0", "riff2");
    }
}
