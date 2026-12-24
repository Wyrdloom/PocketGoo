//! Tiny Quest: every tale is read in every way there is, through its buttons, so no page stops, no choice leads nowhere, and
//! every ending can be found. What's been found is never lost, whichever way the pages are turned.

mod common;
use common::{open, press_spot};
use fabric_engine_web::Player;
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet, VecDeque};

const ID: &str = "tiny-quest";

fn content() -> Value {
    serde_json::from_str::<Value>(&common::read(ID, "game.json")).unwrap()["content"].take()
}
fn set(game: &mut Player, parts: Value) {
    game.act(&json!(["set", parts])).unwrap();
}
fn told(c: &Value) -> Vec<String> {
    c["tale"].as_object().unwrap().keys().cloned().collect()
}
fn fresh(c: &Value) -> Player {
    let mut game = open(ID, 0, 5).unwrap();
    set(&mut game, json!({ "talk": [], "told": told(c) }));
    game.items(false).unwrap();
    game
}
fn list(v: &Value) -> Vec<String> {
    v.as_array().into_iter().flatten().map(|x| x.as_str().unwrap().to_string()).collect()
}
fn page<'a>(c: &'a Value, tale: usize, id: &str) -> &'a Value {
    let page = &c[format!("{tale} {id}")];
    assert!(page.is_object(), "tale {tale} has no page {id}");
    page
}
fn tap(game: &mut Player, id: &str) {
    game.items(false).unwrap();
    press_spot(game, id);
    if !game.state()["talk"].as_array().unwrap().is_empty() {
        set(game, json!({ "talk": [] }));
    }
}
/// The shortest choices from the start to every page, with each thing that can be carried there.
fn ways(c: &Value, tale: usize) -> Vec<(String, Vec<String>, Vec<usize>)> {
    let mut seen = HashSet::from([("start".to_string(), Vec::<String>::new())]);
    let mut open = VecDeque::from([("start".to_string(), Vec::<String>::new(), Vec::<usize>::new())]);
    let mut all = Vec::new();
    while let Some((id, has, way)) = open.pop_front() {
        for (i, pick) in page(c, tale, &id)["picks"].as_array().unwrap().iter().enumerate() {
            if pick["needs"].as_str().is_some_and(|need| !has.iter().any(|h| h == need)) {
                continue;
            }
            let mut next = has.clone();
            if let Some(gift) = pick["gives"].as_str().filter(|gift| !has.iter().any(|h| h == gift)) {
                next.push(gift.into());
                next.sort();
            }
            let to = pick["to"].as_str().unwrap().to_string();
            if seen.insert((to.clone(), next.clone())) {
                open.push_back((to, next, way.iter().copied().chain([i]).collect()));
            }
        }
        all.push((id, has, way));
    }
    all
}

#[test]
fn every_ending_is_found_through_the_buttons() {
    let c = content();
    let tales = c["tales"].as_array().unwrap();
    let mut game = fresh(&c);
    let mut found = 0;
    for (t, tale) in tales.iter().enumerate() {
        let ways = ways(&c, t);
        for end in tale["ends"].as_array().unwrap() {
            let id = end[0].as_str().unwrap();
            let (_, _, way) = ways.iter().find(|w| w.0 == id).unwrap_or_else(|| panic!("tale {t}: {id} can't be reached"));
            tap(&mut game, &format!("book{t}"));
            tap(&mut game, "read");
            for i in way {
                tap(&mut game, &format!("pick{i}"));
            }
            assert_eq!(game.state()["page"], id);
            found += 1;
            assert_eq!(game.state()["found"].as_array().unwrap().len(), found);
            // (It's in the saved game at once)
            let saved: Value = serde_json::from_str(&game.save()).unwrap();
            assert_eq!(saved["state"]["found"].as_array().unwrap().len(), found);
            tap(&mut game, "cover");
            tap(&mut game, "shelf");
        }
    }
    assert!(game.status().unwrap().status.contains(&format!("{found} of {found} endings")));
    assert!(game.save().len() < 20_000);
}

#[test]
fn every_page_can_be_come_to_and_none_goes_round_for_ever() {
    let c = content();
    for t in 0..c["tales"].as_array().unwrap().len() {
        let ways = ways(&c, t);
        let reached: HashSet<_> = ways.iter().map(|w| w.0.clone()).collect();
        for name in c.as_object().unwrap().keys().filter_map(|key| key.strip_prefix(&format!("{t} "))) {
            assert!(reached.contains(name), "tale {t}: nobody ever comes to {name}");
        }
        // Every page has a way on to an ending without anything carried
        let mut ends: HashSet<String> = reached.iter().filter(|id| !page(&c, t, id)["end"].is_null()).cloned().collect();
        while let Some(more) = reached.iter().find(|id| !ends.contains(*id) && page(&c, t, id)["picks"].as_array().unwrap().iter().any(|k| k["needs"].is_null() && ends.contains(k["to"].as_str().unwrap()))) {
            ends.insert(more.clone());
        }
        assert_eq!(ends.len(), reached.len(), "tale {t}: a page has no way to an ending");
        // What a choice needs can be had by the time it's offered
        for id in &reached {
            for pick in page(&c, t, id)["picks"].as_array().unwrap() {
                if let Some(need) = pick["needs"].as_str() {
                    assert!(ways.iter().any(|w| w.0 == *id && w.1.iter().any(|h| h == need)), "tale {t}: {need} is never there on {id}");
                    assert!(ways.iter().any(|w| w.0 == *id && !w.1.iter().any(|h| h == need)), "tale {t}: {need} is always there on {id}");
                }
            }
        }
    }
}

#[test]
fn a_choice_that_needs_something_says_what_and_waits() {
    let c = content();
    let mut game = fresh(&c);
    set(&mut game, json!({ "screen": "page", "tale": 5, "page": "top" }));
    let pick = page(&c, 5, "top")["picks"].as_array().unwrap().iter().position(|k| k["needs"] == "key").unwrap();
    tap(&mut game, &format!("pick{pick}"));
    assert_eq!(game.state()["page"], "top");
    assert!(game.state()["note"].as_str().unwrap().starts_with(page(&c, 5, "top")["picks"][pick]["hint"].as_str().unwrap()));
    set(&mut game, json!({ "has": ["key"] }));
    tap(&mut game, &format!("pick{pick}"));
    assert_eq!(game.state()["page"], page(&c, 5, "top")["picks"][pick]["to"]);
}

#[test]
fn trying_another_way_finds_every_ending_without_starting_again() {
    // Whoever keeps to "Try another way", and to choices with a spark, finds all that can still be found from there
    let c = content();
    let tales = c["tales"].as_array().unwrap();
    for (t, tale) in tales.iter().enumerate() {
        let ends: Vec<_> = tale["ends"].as_array().unwrap().iter().map(|e| e[0].as_str().unwrap().to_string()).collect();
        let mut game = fresh(&c);
        tap(&mut game, &format!("book{t}"));
        tap(&mut game, "read");
        let mut tried: HashMap<String, usize> = HashMap::new();
        for _ in 0..400 {
            let state = game.state();
            let id = state["page"].as_str().unwrap().to_string();
            let found = list(&state["found"]);
            if found.len() == ends.len() {
                break;
            }
            let here = page(&c, t, &id);
            if !here["end"].is_null() {
                let before = found.len();
                tap(&mut game, "back");
                assert_ne!(game.state()["page"], id.as_str());
                assert_eq!(game.state()["found"].as_array().unwrap().len(), before);
                continue;
            }
            let has = list(&state["has"]);
            let open = |k: &Value| k["needs"].as_str().is_none_or(|need| has.iter().any(|h| h == need));
            let with = list(&tale["carry"]).into_iter().filter(|c| has.contains(c)).collect::<Vec<_>>().join("+");
            let news = |k: &Value| k["leads"][&with].as_array().unwrap().iter().any(|e| !found.contains(&format!("{t} {}", ends[e.as_u64().unwrap() as usize])));
            let picks = here["picks"].as_array().unwrap();
            let best = (0..picks.len()).filter(|i| open(&picks[*i])).min_by_key(|i| (!news(&picks[*i]), tried.get(&format!("{id} {i}")).copied().unwrap_or(0))).unwrap();
            *tried.entry(format!("{id} {best}")).or_default() += 1;
            tap(&mut game, &format!("pick{best}"));
        }
        assert_eq!(game.state()["found"].as_array().unwrap().len(), ends.len(), "tale {t}");
    }
}

#[test]
fn turning_back_keeps_what_was_found_and_gives_back_what_was_carried() {
    let c = content();
    let mut game = fresh(&c);
    tap(&mut game, "book2");
    tap(&mut game, "read");
    tap(&mut game, "pick2");
    assert_eq!(game.state()["has"], json!(["hats"]));
    game.act(&json!(["wait", 2.0])).unwrap();
    tap(&mut game, "snail");
    assert_eq!(game.state()["snails"], json!(["ship"]));
    tap(&mut game, "page");
    let state = game.state();
    assert_eq!((&state["page"], &state["has"], &state["snails"]), (&json!("start"), &json!([]), &json!(["ship"])));
    // The place in the tale is kept, too
    tap(&mut game, "pick0");
    let saved = game.save();
    let mut other = open(ID, 0, 5).unwrap();
    assert!(other.restore(&saved).unwrap());
    assert_eq!(other.state(), game.state());
    tap(&mut other, "pick1");
    assert_eq!(other.state()["page"], "whale");
}

#[test]
fn every_page_draws_and_everybody_on_it_answers() {
    let c = content();
    let sets = list(&c["sets"]);
    let mut game = fresh(&c);
    let mut met = HashSet::new();
    let mut names: Vec<_> = c.as_object().unwrap().iter().filter(|(_, p)| p["set"].is_string()).collect();
    names.sort_by_key(|(name, _)| name.to_string());
    for (name, page) in names {
        let (tale, id) = name.split_once(' ').unwrap();
        set(&mut game, json!({ "screen": "page", "tale": tale.parse::<i64>().unwrap(), "page": id, "came": 2.0, "words": "", "poked": -1 }));
        game.items(false).unwrap();
        assert!(sets.contains(&page["set"].as_str().unwrap().to_string()));
        for (i, goo) in page["goos"].as_array().unwrap().iter().enumerate() {
            tap(&mut game, &format!("goo{i}"));
            let words = game.state()["words"].as_str().unwrap().to_string();
            assert!(list(&c["cast"][goo[0].as_str().unwrap()]["pokes"]).contains(&words), "{name}: goo {i} said {words:?}");
        }
        tap(&mut game, "snail");
        met.insert(page["set"].as_str().unwrap().to_string());
        assert_eq!(game.state()["snails"].as_array().unwrap().len(), met.len(), "{name}");
    }
    assert_eq!(met.len(), sets.len());
}

#[test]
fn it_can_be_read_with_keys_alone() {
    let c = content();
    let mut game = fresh(&c);
    game.key("ArrowRight").unwrap();
    game.key("Enter").unwrap();
    assert_eq!(game.state()["screen"], "cover");
    tap(&mut game, "read");
    game.key("1").unwrap();
    assert_eq!(game.state()["way"].as_array().unwrap().len(), 1);
    game.key("b").unwrap();
    assert_eq!(game.state()["page"], "start");
    game.key("h").unwrap();
    assert_eq!(game.state()["sparks"], true);
    game.key("m").unwrap();
    game.key("m").unwrap();
    assert_eq!(game.state()["screen"], "shelf");
}
