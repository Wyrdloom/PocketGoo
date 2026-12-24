//! Goo Ages: a bot that plays with the same presses a player has wins every map in each of the three ways, one that chooses
//! at random does far worse, and rivals keep up without running away with it.

mod common;
use common::*;
use fabric_engine_web::{Player, Random};
use serde_json::{Value, json};
use std::time::{Duration, Instant};

fn n(value: &Value) -> i64 {
    value.as_f64().unwrap_or(0.0) as i64
}
fn list(value: &Value) -> &[Value] {
    value.as_array().map_or(&[], Vec::as_slice)
}
fn has(game: &Player, id: &str) -> bool {
    game.spots().iter().any(|s| s.id == id)
}

/// How somebody plays.
#[derive(Clone, Copy, PartialEq, Debug)]
enum Way {
    Stars,
    Love,
    Museum,
    /// Presses whatever comes along.
    Careless,
}
use Way::*;

struct Tribe {
    game: Player,
    way: Way,
    random: Random,
    /// The longest any one moment took.
    slowest: Duration,
    presses: usize,
}

impl Tribe {
    fn new(stage: i64, level: i64, way: Way) -> Self {
        let mut game = open("goo-ages", 0, 7 + stage as u64).unwrap();
        hush(&mut game);
        // (Made worlds are chosen by size and number)
        game.act(&json!(["set", { "sheet": "worlds", "level": level, "choice": stage.min(5), "size": (stage - 5).rem_euclid(3), "made": (stage - 5).max(0) / 3 }])).unwrap();
        press_spot(&mut game, "start");
        let mut tribe = Self { game, way, random: Random::new(stage as u64), slowest: Duration::ZERO, presses: 0 };
        hush(&mut tribe.game);
        assert_eq!(tribe.see("/stage"), json!(stage));
        tribe
    }

    fn see(&self, path: &str) -> Value {
        self.game.state().pointer(path).cloned().unwrap_or(Value::Null)
    }
    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
        self.presses += 1;
    }
    fn tap(&mut self, hexagon: i64) {
        self.game.act(&json!(["set", { "cur": hexagon }])).unwrap();
        self.game.key("Enter").unwrap();
        self.game.key_up("Enter");
        self.presses += 1;
    }

    /// Lets the rivals have their turn.
    fn wait(&mut self) {
        let slow = std::env::var("SLOW").is_ok();
        for turn in 0..4000 {
            // (Looking at the whole state takes longer than most of these moments)
            if (slow || turn % 12 == 0) && list(&self.see("/queue")).is_empty() {
                return;
            }
            let job = if slow { self.see("/queue/0") } else { Value::Null };
            let began = Instant::now();
            self.game.frame(0.02).unwrap();
            let took = began.elapsed();
            if slow && took > Duration::from_millis(5) {
                println!("slow {job} {took:.1?}");
            }
            self.slowest = self.slowest.max(took);
        }
        panic!("the rivals' turn never ended");
    }

    fn worth(&self, id: &str) -> f64 {
        let first: &[&str] = match self.way {
            Museum => &["museums", "rowing", "tracks", "compass"],
            Love => &["parties", "drums", "songs", "post", "museums"],
            _ => &["rockets", "clouds", "scribbles", "print", "lamps", "scopes"],
        };
        if let Some(at) = first.iter().position(|f| *f == id) {
            return 50.0 - at as f64;
        }
        match id {
            "baskets" => 40.0,
            "clouds" | "scribbles" | "print" | "lamps" | "scopes" => 38.0,
            "gears" | "trains" | "robots" | "jelly" => 36.0,
            "digging" | "sticks" | "bread" | "plumbing" => 30.0,
            _ => 20.0,
        }
    }

    fn choose_item(&mut self, state: &Value, town: usize) {
        let shown = |game: &Player| -> Vec<String> { game.spots().iter().filter(|s| s.id.starts_with("make")).map(|s| s.label.clone()).collect() };
        let goos: Vec<&str> = list(&state["units"]).iter().filter(|u| n(&u["n"]) == 0).map(|u| u["kind"].as_str().unwrap()).collect();
        let fighters = goos.iter().filter(|k| ["pillow", "splash", "bounce"].contains(k)).count();
        let towns = list(&state["towns"]).iter().filter(|t| n(&t["home"]) == 0).count();
        let (turn, blocks) = (n(&state["turn"]), n(&state["towns"][town]["gain"][1]));
        let mut wanted: Vec<&str> = vec!["Rocket Part", "The Great Party"];
        if self.way == Museum || n(&json!(list(&state["folk"][0]["shelf"]).len())) >= 9 { wanted.extend(["Great Museum", "Paint a Picture"]); }
        if turn < 45 { wanted.push("Wagon"); }
        if fighters < 1 + towns / 2 { wanted.extend(["Bouncer", "Splash Cannon", "Pillow Goo"]); }
        let first: &[&str] = if turn < 3 { &["Scout"] } else { &[] };
        wanted.splice(0..0, first.iter().copied());
        wanted.extend(["Workshop", "Thinking Stump", "Snack Garden", "School", "Windmill", "Clock Tower", "Bubble Lab", "Jelly Works", "Star Port", "Swap Stall", "Bandstand"]);
        if blocks >= 9 || self.way == Museum { wanted.splice(wanted.len() - 5..wanted.len() - 5, ["Everlasting", "Teapot", "Socks", "Pyramid", "Pancakes", "Duck", "Mirrors", "Tickler", "Giant", "Big Drum"]); }
        wanted.extend(["Pillow Fort", "Street Fair", "Everlasting", "Teapot", "Socks", "Pyramid", "Pancakes", "Duck", "Mirrors", "Tickler", "Giant", "Big Drum", "Great Museum", "Paint a Picture", "Bouncer", "Pillow Goo", "Scout"]);
        // (Whoever wants to be loved doesn't fill a museum on the side, which could win before the party)
        if self.way == Love { wanted.retain(|w| *w != "Paint a Picture"); }
        let mut all = Vec::new();
        for tab in ["tab0", "tab1", "tab2"] {
            if has(&self.game, tab) {
                self.press(tab);
                for page in 0..2 {
                    for (i, label) in shown(&self.game).into_iter().enumerate() { all.push((tab, page, i, label)); }
                    if !has(&self.game, "more") { break; }
                    self.press("more");
                }
            }
        }
        if std::env::var("LOUD").is_ok() { println!("{turn} town {town}: {:?}", all.iter().map(|a| &a.3).collect::<Vec<_>>()); }
        let pick = wanted.iter().find_map(|w| all.iter().find(|a| a.3.contains(w))).unwrap_or(&all[0]).clone();
        self.press(pick.0);
        if pick.1 == 1 { self.press("more"); }
        self.press(&format!("make{}", pick.2));
    }

    /// Goes to see rivals, with what they like.
    fn visit(&mut self) {
        let folk = self.see("/folk");
        for m in 1..list(&folk).len() {
            let (you, turn) = (&folk[0], self.see("/turn"));
            if you["met"][m] != true || n(&turn) < n(&you["visit"][m]) || (self.way != Love && you["bond"][m].as_f64().unwrap() >= if self.way == Museum { 7.0 } else { 5.0 }) { continue; }
            if n(&you["fight"][m]) > 0 { continue; }
            self.press("people");
            self.press(&format!("who{m}"));
            let likes: &[&str] = match n(&folk[m]["who"]) { 1 => &["praise", "shiny", "pie", "idea"], 2 => &["idea", "shiny", "pie"], _ => &["pie", "praise", "idea"] };
            let last = &you["gave"][m];
            let gift = likes.iter().find(|g| *last != json!(**g) && has(&self.game, &format!("give {g}"))).map(|g| format!("give {g}"));
            if let Some(gift) = gift { self.press(&gift); }
            self.press("close");
        }
    }

    /// Spends shinies on whatever takes longest.
    fn hurry(&mut self) {
        let state = self.game.state();
        let keep = if self.way == Love { 60 } else { 15 };
        if n(&state["folk"][0]["shinies"]) < keep + 20 || n(&state["turn"]) % 2 == 1 { return; }
        for town in list(&state["towns"]) {
            if n(&town["by"]) != 0 || n(&town["home"]) != 0 || town["make"] == "" { continue; }
            self.tap(n(&town["c"]));
            // (A goo in the town is chosen first)
            if self.see("/sheet") != "town" { self.tap(n(&town["c"])); }
            if self.see("/sheet") != "town" { continue; }
            let cost = self.game.spots().iter().find(|s| s.id == "hurry").and_then(|s| s.label.split(' ').find_map(|w| w.parse::<i64>().ok()));
            if cost.is_some_and(|c| c > 18 && c + keep <= n(&self.see("/folk/0/shinies"))) { self.press("hurry"); }
            self.press("close");
        }
    }

    fn unit(&mut self, state: &Value) {
        let id = &state["sel"]["id"];
        let unit = list(&state["units"]).iter().find(|u| u["id"] == *id).unwrap();
        let (kind, at) = (unit["kind"].as_str().unwrap(), n(&unit["c"]));
        if self.way == Careless {
            let lit = list(&state["lit"]);
            if has(&self.game, "settle") && self.random.below(3) == 0 { return self.press("settle"); }
            if !lit.is_empty() && self.random.below(3) > 0 { let at = self.random.below(lit.len()); return self.tap(n(&lit[at])); }
            return self.press("next");
        }
        match kind {
            "wagon" => match list(&state["stars_at"]).first().map(n) {
                Some(to) if to == at => self.press(if has(&self.game, "settle") { "settle" } else { "next" }),
                Some(to) => self.tap(to),
                None => self.press("next"),
            },
            "scout" | "boat" => self.press("wander"),
            _ if !list(&state["aims"]).is_empty() => {
                self.tap(n(&state["aims"][0]));
                self.press("clash");
            }
            _ if n(&state["turn"]) < 45 && list(&state["folk"][0]["fight"]).iter().all(|f| n(f) == 0) => self.press("wander"),
            _ => self.press("stay"),
        }
    }

    /// Plays one turn, to its end.
    fn turn(&mut self) {
        for _ in 0..400 {
            hush(&mut self.game);
            let state = self.game.state();
            if state["phase"] == "won" { return; }
            if !list(&state["queue"]).is_empty() { self.wait(); return; }
            match state["sheet"].as_str().unwrap() {
                "news" => self.press("yes"),
                "learn" => {
                    let cards = list(&state["folk"][0]["cards"]);
                    let best = (0..cards.len()).max_by(|a, b| self.worth(cards[*a].as_str().unwrap()).total_cmp(&self.worth(cards[*b].as_str().unwrap()))).unwrap();
                    let at = if self.way == Careless { self.random.below(cards.len()) } else { best };
                    self.press(&format!("card{at}"));
                }
                "town" if self.way == Careless => {
                    let tabs: Vec<String> = self.game.spots().iter().filter(|s| s.id.starts_with("tab")).map(|s| s.id.clone()).collect();
                    let tab = &tabs[self.random.below(tabs.len())];
                    self.press(tab);
                    let many = self.game.spots().iter().filter(|s| s.id.starts_with("make")).count();
                    let at = self.random.below(many);
                    self.press(&format!("make{at}"));
                }
                "town" => self.choose_item(&state, n(&state["sel"]["id"]) as usize),
                "" => match state["sel"]["kind"].as_str() {
                    Some("tile") if self.way == Careless => { let lit = list(&state["lit"]); let at = self.random.below(lit.len()); self.tap(n(&lit[at])); }
                    Some("tile") => self.press("next"),
                    Some("unit") => {
                        self.unit(&state);
                        if self.see("/sel/id") == state["sel"]["id"] && self.see("/units") == state["units"] {
                            if std::env::var("LOUD").is_ok() { println!("stuck: {} {} {} {}", list(&state["units"]).iter().find(|u| u["id"] == state["sel"]["id"]).unwrap(), state["stars_at"], state["aims"], self.see("/note")); }
                            self.press("next");
                        }
                    }
                    _ => {
                        if self.way != Careless { self.visit(); self.hurry(); }
                        self.press("next");
                        if !list(&self.see("/queue")).is_empty() { self.wait(); return; }
                    }
                },
                other => panic!("what's {other}?"),
            }
        }
        let s = self.game.state();
        panic!("the turn never ended: {} {} {:?}", s["sel"], s["stars_at"], list(&s["units"]).iter().filter(|u| n(&u["n"]) == 0).map(|u| u.to_string()).collect::<Vec<_>>());
    }

    fn play(&mut self, most: i64) -> Value {
        while self.see("/phase") == "play" && n(&self.see("/turn")) < most {
            self.turn();
            if std::env::var("SHOW").is_ok() && n(&self.see("/turn")) % 10 == 0 { println!("{}", self.tell()); }
            // (Pictures of a game that's under way need its state)
            if let Ok(folder) = std::env::var("SAVE") { if n(&self.see("/turn")) % 10 == 0 { std::fs::write(format!("{folder}/{}.json", self.see("/turn")), self.game.state().to_string()).unwrap(); } }
        }
        self.game.state()
    }

    fn tell(&self) -> String {
        let s = self.game.state();
        let mut out = format!("{:?} world {} turn {:3} presses {} slowest {:.1?}", self.way, s["stage"], s["turn"], self.presses, self.slowest);
        for (i, f) in list(&s["folk"]).iter().enumerate() {
            let towns: Vec<_> = list(&s["towns"]).iter().filter(|t| n(&t["by"]) == i as i64).collect();
            let size: i64 = towns.iter().map(|t| n(&t["size"])).sum();
            let gain: Vec<i64> = (0..4).map(|k| towns.iter().map(|t| n(&t["gain"][k])).sum()).collect();
            out += &format!("\n   {i} age {} known {:2} towns {} size {size:2} gives {gain:?} shelf {} parts {} shinies {} hearts {} units {} {}", f["age"], list(&f["known"]).len(), towns.len(), list(&f["shelf"]).len(), f["parts"], f["shinies"], f["bond"], list(&s["units"]).iter().filter(|u| n(&u["n"]) == i as i64).count(), f["won"]);
        }
        out
    }
}

fn hush(game: &mut Player) {
    while has(game, "skip") {
        press_spot(game, "skip");
    }
}

/// Plays several games at once, a few at a time, and gives what each says.
fn at_once<T: Copy + Sync, R: Send>(games: &[T], play: impl Fn(T) -> R + Sync) -> Vec<R> {
    let next = std::sync::atomic::AtomicUsize::new(0);
    let done = std::sync::Mutex::new(Vec::new());
    std::thread::scope(|all| {
        for _ in 0..6 {
            all.spawn(|| while let Some(game) = games.get(next.fetch_add(1, std::sync::atomic::Ordering::Relaxed)) {
                let said = play(*game);
                done.lock().unwrap().push(said);
            });
        }
    });
    done.into_inner().unwrap()
}

/// How far along a tribe is.
fn size(state: &Value, tribe: i64) -> i64 {
    list(&state["towns"]).iter().filter(|t| n(&t["by"]) == tribe).map(|t| n(&t["size"])).sum()
}
fn known(state: &Value, tribe: usize) -> usize {
    list(&state["folk"][tribe]["known"]).len()
}

/// Draws the whole of what's under way, from near and far, and opens every page about it.
fn look(game: &mut Player) {
    let state = game.state();
    for zoom in 0..3 {
        game.act(&json!(["set", { "zoom": zoom, "cx": n(&state["wide"]) / 2, "cz": n(&state["high"]) * 2 / 5 }])).unwrap();
        game.items(false).unwrap();
        let solids = game.scene().unwrap().solids.len();
        assert!(solids < 2900, "{solids} solid things at once is nearly more than can be drawn");
    }
    for (sheet, kind) in [("people", "none"), ("ways", "none"), ("visit", "none"), ("worlds", "none"), ("town", "town"), ("", "tile"), ("", "hex")] {
        let sel = if kind == "none" { Value::Null } else { json!({ "kind": kind, "id": 0 }) };
        game.act(&json!(["set", { "sheet": sheet, "sel": sel }])).unwrap();
        game.items(false).unwrap();
    }
}

#[test]
fn every_world_can_be_won_in_each_way() {
    let mut games = Vec::new();
    for world in 1..=4 {
        for way in [Stars, Love, Museum] {
            games.push((world, 1, way));
        }
    }
    // (Made worlds of each size, against each kind of rivals)
    games.extend([(5, 0, Museum), (6, 1, Love), (7, 2, Stars)]);
    let wrong: Vec<String> = at_once(&games, |(world, level, way)| {
        let mut tribe = Tribe::new(world, level, way);
        let mut half = Value::Null;
        while tribe.see("/phase") == "play" && n(&tribe.see("/turn")) < 100 {
            tribe.turn();
            if half.is_null() && n(&tribe.see("/turn")) >= 30 { half = tribe.game.state(); }
        }
        let end = tribe.game.state();
        let mut wrong = Vec::new();
        if end["won_by"] != format!("{way:?}").to_lowercase() { wrong.push(format!("it ended with {} at turn {}", end["won_by"], end["turn"])); }
        for rival in 1..list(&end["folk"]).len() {
            // Rivals get somewhere, and then further, but the player keeps up
            if known(&half, rival) < 4 || size(&half, rival as i64) < 9 || known(&end, rival) <= known(&half, rival) { wrong.push(format!("rival {rival} got stuck")); }
            if known(&end, rival) > known(&end, 0) * 3 / 2 + 1 { wrong.push(format!("rival {rival} ran away with it")); }
        }
        // It's saved, and still draws, with the win on it and after it
        tribe.game.items(false).unwrap();
        tribe.press("look");
        look(&mut tribe.game);
        if wrong.is_empty() { String::new() } else { format!("{world} {level} {way:?}: {}", wrong.join(", ")) }
    })
    .into_iter()
    .filter(|w| !w.is_empty())
    .collect();
    assert!(wrong.is_empty(), "{}", wrong.join("\n"));
}

#[test]
fn careless_play_is_far_behind_sensible_play_and_never_stuck() {
    at_once(&[1, 2, 3, 4], |world| {
        let at = |way| {
            let mut tribe = Tribe::new(world, 1, way);
            (tribe.play(45), tribe)
        };
        let ((sensible, _), (careless, mut tribe)) = (at(Stars), at(Careless));
        let (a, b) = (size(&sensible, 0) + known(&sensible, 0) as i64, size(&careless, 0) + known(&careless, 0) as i64);
        assert!(careless["phase"] == "play" && b * 3 < a * 2, "world {world}: careless play came to {b}, and sensible play to {a}");
        // Somebody who starts to play well after all that still wins, though the others had theirs long ago
        if world == 1 {
            tribe.way = Love;
            let end = tribe.play(125);
            assert_eq!(end["phase"], "won", "world {world}: there was no way back from {b}");
        }
    });
}

#[test]
fn a_rivals_turn_is_over_soon() {
    let mut tribe = Tribe::new(6, 1, Stars);
    tribe.play(40);
    while list(&tribe.see("/queue")).is_empty() {
        // (Up to where the turn ends)
        for _ in 0..200 {
            if tribe.see("/due/kind") == "end" || !list(&tribe.see("/queue")).is_empty() { break; }
            match tribe.see("/sheet").as_str().unwrap() { "news" => tribe.press("yes"), "learn" => tribe.press("card0"), "town" => tribe.press("make0"), _ => tribe.press("next") }
        }
        if list(&tribe.see("/queue")).is_empty() { tribe.press("next"); }
    }
    let mut moments = 0;
    while !list(&tribe.see("/queue")).is_empty() {
        tribe.game.frame(0.016).unwrap();
        moments += 1;
    }
    assert!(moments < 100, "three rivals took {moments} moments");
}

#[test]
fn a_game_goes_on_where_it_was_saved_even_in_a_rivals_turn() {
    let mut tribe = Tribe::new(1, 1, Stars);
    tribe.play(8);
    for _ in 0..60 {
        if !list(&tribe.see("/queue")).is_empty() { break; }
        match tribe.see("/sheet").as_str().unwrap() { "news" => tribe.press("yes"), "learn" => tribe.press("card0"), "town" => tribe.press("make0"), _ => tribe.press("next") }
    }
    for _ in 0..5 { tribe.game.frame(0.016).unwrap(); }
    assert!(!list(&tribe.see("/queue")).is_empty());
    let mut again = open("goo-ages", 0, 8).unwrap();
    assert!(again.restore(&tribe.game.save()).unwrap());
    again.items(false).unwrap();
    let mut again = Tribe { game: again, way: Stars, random: Random::new(1), slowest: Duration::ZERO, presses: 0 };
    tribe.wait();
    again.wait();
    let end = tribe.game.state();
    assert_eq!(n(&end["turn"]), 9);
    for part in ["turn", "towns", "units", "folk"] { assert_eq!(end[part], again.game.state()[part], "{part}"); }
}

/// A pillow fight with a rival, whose goo stands beside one of ours.
fn beside_a_foe(ours: &str, theirs: &str) -> (Tribe, i64) {
    let mut tribe = Tribe::new(1, 0, Museum);
    tribe.play(12);
    let mut state = tribe.game.state();
    let wide = n(&state["wide"]);
    let land = list(&state["land"]).to_vec();
    let taken: Vec<i64> = list(&state["units"]).iter().chain(list(&state["towns"])).map(|u| n(&u["c"])).collect();
    let free = |c: i64| land[c as usize] == "g" && !taken.contains(&c);
    let at = (0..land.len() as i64 - 1).find(|c| c % wide < wide - 1 && free(*c) && free(c + 1)).unwrap();
    let find = |state: &Value, who: i64| list(&state["units"]).iter().position(|u| n(&u["n"]) == who).unwrap();
    let (a, b) = (find(&state, 0), find(&state, 1));
    for (i, c, kind) in [(a, at, ours), (b, at + 1, theirs)] {
        for (key, value) in [("c", json!(c)), ("kind", json!(kind)), ("hp", json!(4)), ("left", json!(2)), ("dizzy", json!(0)), ("stay", json!(false)), ("to", json!(-1))] { state["units"][i][key] = value; }
    }
    for (x, y) in [(0, 1), (1, 0)] { state["folk"][x]["fight"][y] = json!(8); state["folk"][x]["met"][y] = json!(true); }
    for c in 0..land.len() { state["folk"][0]["seen"][c] = json!(1); }
    state["news"] = json!([]);
    state["folk"][0]["cards"] = json!([]);
    state["sheet"] = json!("");
    state["sel"] = Value::Null;
    tribe.game.act(&json!(["set", state])).unwrap();
    tribe.tap(at);
    (tribe, at)
}

#[test]
fn a_clash_goes_just_as_it_was_said_to() {
    for (ours, theirs) in [("pillow", "bounce"), ("pillow", "splash"), ("splash", "pillow"), ("bounce", "bounce")] {
        let (mut tribe, at) = beside_a_foe(ours, theirs);
        tribe.tap(at + 1);
        assert_eq!(n(&tribe.see("/aim")), at + 1, "a foe that's tapped is aimed at, not hit");
        let said: Vec<i64> = tribe.game.items(false).unwrap().into_iter().filter_map(|item| match item { fabric_engine_web::Item::Text(t) => t.text.strip_prefix("lose ").and_then(|k| k.parse().ok()), _ => None }).collect();
        let hearts = |tribe: &Tribe| -> i64 { list(&tribe.see("/units")).iter().filter(|u| [at, at + 1].contains(&n(&u["c"])) || n(&u["dizzy"]) > 0).map(|u| n(&u["hp"]).max(0)).sum() };
        let before = hearts(&tribe);
        tribe.press("clash");
        assert_eq!(said.len(), 2);
        assert_eq!(before - hearts(&tribe), said.iter().sum::<i64>(), "{ours} against {theirs} was said to cost {said:?}");
    }
}

#[test]
fn a_borrowed_town_comes_back_with_a_present() {
    let (mut tribe, at) = beside_a_foe("scout", "bounce");
    // Our second town, with nobody at home, one splash from giving in
    let mut state = tribe.game.state();
    let mut town = state["towns"][0].clone();
    for (key, value) in [("c", json!(at)), ("first", json!(false)), ("home", json!(0)), ("by", json!(0)), ("hp", json!(1)), ("safe", json!(0)), ("tiles", json!([])), ("name", json!("Lent"))] { town[key] = value; }
    let i = list(&state["towns"]).len();
    state["towns"].as_array_mut().unwrap().push(town);
    state["units"].as_array_mut().unwrap().retain(|u| n(&u["n"]) != 0);
    state["sel"] = Value::Null;
    tribe.game.act(&json!(["set", state])).unwrap();
    let by = format!("/towns/{i}/by");
    let mut lent = 0;
    for _ in 0..30 {
        tribe.turn();
        if n(&tribe.see(&by)) != 0 { lent += 1; } else if lent > 0 { break; }
    }
    assert!((5..=9).contains(&lent), "it was away for {lent} turns");
    assert!(n(&tribe.see(&format!("/towns/{i}/blocks"))) >= 30, "it brings something back");
    assert_eq!(tribe.see("/phase"), "play");
}

#[test]
fn it_can_be_played_with_keys_alone() {
    let mut game = open("goo-ages", 0, 3).unwrap();
    hush(&mut game);
    let mut turns = 1;
    for _ in 0..400 {
        let state = game.state();
        turns = n(&state["turn"]);
        if turns > 8 { break; }
        hush(&mut game);
        let key = match state["sheet"].as_str().unwrap() { "town" | "learn" => "1", _ => "n" };
        game.key(key).unwrap();
        game.key_up(key);
        for _ in 0..80 { if !game.frame(0.02).unwrap() { break; } }
    }
    assert!(turns > 8, "keys got no further than turn {turns}");
    for (key, sheet) in [("p", "people"), ("g", "ways"), ("m", "worlds")] {
        while game.state()["sheet"] != "" { game.key(if game.state()["sheet"] == "news" { "n" } else { "1" }).unwrap(); }
        game.key(key).unwrap();
        assert_eq!(game.state()["sheet"], sheet);
        game.items(false).unwrap();
        game.key("Backspace").unwrap();
    }
    game.key("ArrowLeft").unwrap();
    assert!(game.state()["cur"].is_number());
}

#[test]
#[ignore = "It only prints how every world goes, for tuning. LEVEL and WORLDS choose them"]
fn how_all_go() {
    let get = |name: &str, or: i64| std::env::var(name).map_or(or, |v| v.parse().unwrap());
    let out = std::sync::Mutex::new(Vec::new());
    std::thread::scope(|all| {
        for world in get("FIRST", 1)..=get("WORLDS", 4) {
            for way in [Stars, Love, Museum, Careless] {
                let out = &out;
                all.spawn(move || {
                    let mut tribe = Tribe::new(world, get("LEVEL", 1), way);
                    let s = tribe.play(120);
                    let line = format!("{world} {way:?}: {} at {}, first {}, known {:?}, presses {}, slowest {:.1?}", s["won_by"], s["turn"], s["firsts"], list(&s["folk"]).iter().map(|f| list(&f["known"]).len()).collect::<Vec<_>>(), tribe.presses, tribe.slowest);
                    out.lock().unwrap().push(line);
                });
            }
        }
    });
    let mut out = out.into_inner().unwrap();
    out.sort();
    println!("{}", out.join("\n"));
}

#[test]
#[ignore = "It only prints how a world goes. WORLD, LEVEL, WAY, and TURNS choose it"]
fn how_it_goes() {
    let get = |name: &str, or: i64| std::env::var(name).map_or(or, |v| v.parse().unwrap());
    let way = [Stars, Love, Museum, Careless][get("WAY", 0) as usize];
    let mut tribe = Tribe::new(get("WORLD", 1), get("LEVEL", 1), way);
    let began = Instant::now();
    tribe.play(get("TURNS", 100));
    println!("{}\nin {:.1?}", tribe.tell(), began.elapsed());
}

#[test]
#[ignore = "It only prints how long drawing takes, without each part, for a state in the file FROM"]
fn how_long_it_draws() {
    let state: Value = serde_json::from_str(&std::fs::read_to_string(std::env::var("FROM").unwrap()).unwrap()).unwrap();
    let time = |cut: &str| {
        let script = if cut.is_empty() { read("goo-ages", "script.rhai") } else { read("goo-ages", "script.rhai").replace(cut.split("=>").next().unwrap(), cut.split("=>").nth(1).unwrap_or("")) };
        let mut game = Player::new(&read("goo-ages", "game.json"), &script, 0, 7, "").unwrap();
        hush(&mut game);
        game.act(&json!(["set", state])).unwrap();
        game.items(false).unwrap();
        let solids = game.scene().unwrap().solids;
        if cut.is_empty() || cut == "zzz" { println!("{} solids: {:?}", solids.len(), solids.iter().fold(std::collections::BTreeMap::new(), |mut m, s| { *m.entry(format!("{:?} {:?}", s.form, s.look)).or_insert(0) += 1; m })); }
        let mut best = Duration::MAX;
        for _ in 0..80 { let began = Instant::now(); let k = game.items(false).unwrap().len(); best = best.min(began.elapsed()); assert!(k > 0); }
        best
    };
    let all = time("");
    println!("all {all:.2?}");
    for cut in std::env::var("CUT").unwrap_or_default().split('|') { println!("{cut}  saves {:.2} ms", all.as_secs_f64() * 1000.0 - time(cut).as_secs_f64() * 1000.0); }
}

/// Whatever is pressed between the last move and the end card, the win stays.
#[test]
fn no_press_after_the_last_move_loses_the_win() {
    common::keeps_its_wins("goo-ages", || {
        let mut tribe = Tribe::new(1, 1, Museum);
        tribe.play(100);
        common::moment(&tribe.game);
    });
}
