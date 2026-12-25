//! Goo Zoo: a bot makes homes, hatches eggs, and opens every land with the same presses a player has. Careless play does
//! clearly worse, somebody who slips out always comes back, and eggs always mix their parents by the rules.

mod common;
use common::*;
use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::collections::BTreeSet;

const NOON: i64 = 1_800_000_000;
const GROUNDS: [&str; 5] = ["grass", "sand", "water", "snow", "moss"];
const THINGS: [&str; 10] = ["bush", "tree", "rock", "ball", "cactus", "cave", "pine", "bell", "glowcap", "lamp"];
// The genes that can be seen, besides colors
const PARTS: [usize; 6] = [0, 3, 4, 5, 6, 7];

struct Zoo {
    game: Player,
    seconds: f64,
}

fn genes(goo: &Value) -> Vec<usize> {
    goo.as_array().unwrap().iter().map(|v| v.as_u64().unwrap() as usize).collect()
}
fn kind(g: &[usize]) -> usize {
    g[4] * 36 + g[7] * 6 + g[6]
}
fn list(value: &Value) -> &Vec<Value> {
    value.as_array().unwrap()
}

impl Zoo {
    fn new(seed: u64) -> Self {
        let mut game = open("goo-zoo", 0, seed).unwrap();
        game.set_clock(NOON);
        Self { game, seconds: 0.0 }
    }

    /// A zoo that has hatched its first egg, and heard the story.
    fn begun(seed: u64) -> Self {
        let mut zoo = Self::new(seed);
        zoo.wait(0.5);
        zoo.finish_show();
        zoo.hush();
        zoo
    }

    fn state(&self) -> Value {
        self.game.state()
    }

    fn n(&self, name: &str) -> f64 {
        self.game.state()[name].as_f64().unwrap_or_else(|| panic!("no number {name}"))
    }

    fn kinds(&self) -> usize {
        self.game.state()["book"].as_object().unwrap().len()
    }

    fn wait(&mut self, seconds: f64) {
        for _ in 0..(seconds / 0.05).ceil() as usize {
            self.game.frame(0.05).unwrap();
        }
        self.seconds += seconds;
    }

    fn has(&self, id: &str) -> bool {
        self.game.spots().iter().any(|s| s.id == id)
    }

    fn press(&mut self, id: &str) {
        press_spot(&mut self.game, id);
    }

    fn hush(&mut self) {
        while self.has("skip") {
            self.press("skip");
        }
    }

    fn set(&mut self, parts: Value) {
        self.game.act(&json!(["set", parts])).unwrap();
        self.game.frame(0.01).unwrap();
    }

    /// Cracks an egg, or welcomes whoever's being shown.
    fn finish_show(&mut self) {
        for _ in 0..20 {
            if self.has("crack") {
                self.press("crack");
            } else if self.has("welcome") {
                self.press("welcome");
            } else {
                return;
            }
            self.wait(0.4);
        }
        panic!("the egg never hatched");
    }

    /// Goes back to the whole zoo, with every home a spot as it is for somebody on the keys.
    fn overview(&mut self) {
        while self.has("close") {
            self.press("close");
        }
        self.game.key("ArrowUp").unwrap();
    }

    fn go_to(&mut self, land: usize) {
        self.overview();
        while (self.n("land") as usize) < land { self.press("right"); }
        while (self.n("land") as usize) > land { self.press("left"); }
        self.wait(1.0);
    }

    fn enter(&mut self, home: usize) {
        self.go_to(home / 3);
        self.press(&format!("home {home}"));
        self.wait(1.0);
    }

    /// Paints and builds what everybody in a home is missing, as far as the coins go.
    fn care_for(&mut self, home: usize) {
        let state = self.state();
        let goos: Vec<Vec<usize>> = list(&state["goos"]).iter().filter(|g| g["h"] == home).map(|g| genes(&g["g"])).collect();
        let mut land: Vec<usize> = genes(&state["homes"][home]["land"]);
        let has: Vec<&str> = list(&state["homes"][home]["has"]).iter().map(|t| t.as_str().unwrap()).collect();
        let (prices, lands) = (content("things"), state["lands"].as_u64().unwrap() as usize);
        let mut coins = state["coins"].as_f64().unwrap() - if lands < 2 { 0.0 } else { 40.0 };
        let mut work: Vec<(String, usize)> = Vec::new();
        let wanted: BTreeSet<usize> = goos.iter().map(|g| g[10]).filter(|&g| g <= lands).collect();
        for &ground in &wanted {
            while land.iter().filter(|&&v| v == ground).count() < 5 {
                let spare = (0..16).find(|&i| !wanted.contains(&land[i]) || land.iter().filter(|&&v| v == land[i]).count() > 5).unwrap();
                land[spare] = ground;
                coins -= prices[GROUNDS[ground]].as_f64().unwrap();
                if coins >= 0.0 { work.push((GROUNDS[ground].into(), spare)); }
            }
        }
        let mut free: Vec<usize> = (0..16).filter(|&i| has[i].is_empty()).collect();
        for thing in goos.iter().map(|g| THINGS[g[11]]).collect::<BTreeSet<_>>() {
            let cost = prices[thing].as_f64().unwrap();
            if !has.contains(&thing) && !free.is_empty() && coins >= cost && THINGS.iter().position(|t| *t == thing).unwrap() <= 1 + lands * 2 {
                coins -= cost;
                work.push((thing.into(), free.remove(0)));
            }
        }
        if work.is_empty() { return; }
        self.enter(home);
        let mut tool = String::new();
        for (with, square) in work {
            if with != tool {
                self.press(&format!("tool {with}"));
                tool = with;
            }
            self.press(&format!("square {square}"));
        }
        self.overview();
    }

    fn move_to(&mut self, goo: u64, from: usize, to: usize) {
        self.enter(from);
        self.press(&format!("goo {goo}"));
        self.press("move");
        self.go_to(to / 3);
        self.press(&format!("home {to}"));
        self.overview();
    }

    /// Offers the right food, waves while it isn't looking, and keeps still while it is.
    fn coax(&mut self) {
        self.overview();
        self.press("coax");
        let state = self.state();
        let goo = list(&state["goos"]).iter().find(|g| g["id"] == state["out"]).unwrap().clone();
        let place = list(&state["coax"]["foods"]).iter().position(|f| *f == goo["g"][13]).unwrap();
        self.press(&format!("food {place}"));
        let mut holds = false;
        for _ in 0..1200 {
            let coax = self.state()["coax"].clone();
            if coax.is_null() { break; }
            let wave = coax["up"] == false && coax["done"] == 0.0;
            if wave != holds {
                self.game.pointer(if wave { PointerPhase::Down } else { PointerPhase::Up }, 0.5, 0.8).unwrap();
                holds = wave;
            }
            self.wait(0.05);
        }
        if holds { self.game.pointer(PointerPhase::Up, 0.5, 0.8).unwrap(); }
        assert_eq!(self.n("out"), 0.0, "nobody came home");
    }
}

fn content(name: &str) -> Value {
    serde_json::from_str::<Value>(&read("goo-zoo", "game.json")).unwrap()["content"][name].clone()
}

/// How many kinds nobody has met that two goos could have between them.
fn hopes(book: &Value, a: &[usize], b: &[usize]) -> usize {
    let mut all = BTreeSet::new();
    for n in 0..8 {
        let mut g = a.to_vec();
        for (bit, i) in [4, 6, 7].into_iter().enumerate() { if n >> bit & 1 == 1 { g[i] = b[i]; } }
        if book.get(format!("k{}", kind(&g))).is_none() { all.insert(kind(&g)); }
    }
    all.len()
}

/// A look at the zoo, and whatever's worth doing. A careful player gives goos what their bubbles ask for, and pairs those
/// who'd have somebody new. A careless one takes whoever comes, and never looks at a bubble.
fn play(zoo: &mut Zoo, careful: bool) {
    zoo.finish_show();
    zoo.hush();
    zoo.overview();
    if careful && zoo.n("out") != 0.0 { zoo.coax(); }
    let state = zoo.state();
    let (coins, lands) = (state["coins"].as_f64().unwrap(), state["lands"].as_u64().unwrap() as usize);
    let goos = list(&state["goos"]).clone();
    if !state["guest"].is_null() && state["out"] == 0 {
        let who = if careful { (0..3).max_by_key(|&i| { let g = genes(&state["guest"][i][1]); (state["book"].get(format!("k{}", kind(&g))).is_none(), g[4..8].iter().filter(|v| **v > 0).count()) }).unwrap() } else { 0 };
        zoo.go_to(0);
        if zoo.has("gate") {
            zoo.press("gate");
            zoo.press(&format!("invite {who}"));
            zoo.overview();
        }
    }
    if let Some(ready) = list(&zoo.state()["nests"]).iter().position(|e| e["t"].as_f64().unwrap() <= 0.0) {
        zoo.go_to(0);
        zoo.press(&format!("egg {ready}"));
        zoo.wait(0.2);
        zoo.finish_show();
        zoo.overview();
    }
    if careful {
        for home in 0..12 {
            if goos.iter().any(|g| g["h"] == home && ["ground", "thing"].contains(&g["why"].as_str().unwrap())) { zoo.care_for(home); }
        }
        // Somebody who can't stand a neighbor moves to where there's none
        let state = zoo.state();
        let goos = list(&state["goos"]);
        if let Some(sad) = goos.iter().find(|g| g["why"] == "foe" && g["id"] != state["out"]) {
            let hates = |t: usize| [4, 2, 1, 5, 0, 3][t];
            let from = sad["h"].as_u64().unwrap() as usize;
            let to = (0..12).find(|&h| h != from && state["homes"][h]["open"] == true && { let there: Vec<_> = goos.iter().filter(|g| g["h"] == h).collect(); there.len() < 3 && there.iter().all(|g| genes(&g["g"])[9] != hates(genes(&sad["g"])[9])) });
            if let Some(to) = to { zoo.move_to(sad["id"].as_u64().unwrap(), from, to); }
        }
    }
    // The goal for treats
    let goal = zoo.n("goal") as usize;
    if careful && content("goals")[goal]["what"] == "treat" {
        for goo in goos.iter().take(2) {
            zoo.enter(goo["h"].as_u64().unwrap() as usize);
            zoo.press(&format!("goo {}", goo["id"]));
            zoo.press("treat");
        }
        zoo.overview();
    }
    // Eggs
    let state = zoo.state();
    if list(&state["nests"]).len() < [1, 2, 2, 3][lands - 1] {
        let grown: Vec<_> = list(&state["goos"]).iter().filter(|g| state["time"].as_f64().unwrap() - g["born"].as_f64().unwrap() > 45.0 && g["joy"].as_f64().unwrap() >= 55.0 && g["id"] != state["out"]).collect();
        let mut best = None;
        for a in 0..grown.len() { for b in 0..a {
            let worth = if careful { hopes(&state["book"], &genes(&grown[a]["g"]), &genes(&grown[b]["g"])) } else { 0 };
            if best.as_ref().is_none_or(|(w, _, _)| worth > *w) { best = Some((worth, grown[a]["id"].clone(), grown[b]["id"].clone())); }
        } }
        if let Some((_, a, b)) = best {
            zoo.press("eggs");
            for id in [a, b] {
                while !zoo.has(&format!("pick {id}")) { zoo.press("after"); }
                zoo.press(&format!("pick {id}"));
            }
            zoo.press("lay");
            zoo.overview();
        }
    }
    // Lands come first, then homes, then helpers
    let state = zoo.state();
    let next = &content("lands")[lands.min(3)];
    let ready = lands < 4 && zoo.kinds() as u64 >= next["kinds"].as_u64().unwrap();
    if ready && state["coins"].as_f64().unwrap() >= next["cost"].as_f64().unwrap() {
        zoo.go_to(lands);
        zoo.press("open land");
        zoo.hush();
        return;
    }
    if ready { return; }
    let open = (0..lands * 3).find(|&h| state["homes"][h]["open"] == false && content("homes")[h].as_f64().unwrap() <= coins);
    if let Some(h) = open {
        zoo.go_to(h / 3);
        zoo.press(&format!("open {h}"));
    } else if careful {
        zoo.press("crew");
        for i in [0, 2, 1, 3] {
            let level = state["crew"][i].as_u64().unwrap() as i32;
            if level < 3 && content("crew")[i]["price"].as_f64().unwrap() * 4f64.powi(level) * 1.5 < zoo.n("coins") { zoo.press(&format!("hire {i}")); }
        }
        zoo.overview();
        // Somebody from the meadow has a turn, so there are new parents
        let state = zoo.state();
        let room = (0..lands * 3).any(|h| state["homes"][h]["open"] == true && list(&state["goos"]).iter().filter(|g| g["h"] == h).count() < 3);
        if !list(&state["meadow"]).is_empty() {
            let last = list(&state["meadow"]).last().unwrap()["id"].clone();
            if !room {
                let all: Vec<_> = list(&state["goos"]).iter().filter(|g| g["id"] != state["out"] && g["n"].as_u64().unwrap() < 100).collect();
                let old = all.iter().max_by_key(|g| all.iter().filter(|o| genes(&o["g"])[4..8] == genes(&g["g"])[4..8]).count() * 100 + 10 - genes(&g["g"])[3..8].iter().filter(|v| **v > 0).count()).unwrap();
                zoo.enter(old["h"].as_u64().unwrap() as usize);
                zoo.press(&format!("goo {}", old["id"]));
                zoo.press("rest");
                zoo.overview();
            }
            zoo.press("meadow");
            while !zoo.has(&format!("pick {last}")) { zoo.press("after"); }
            zoo.press(&format!("pick {last}"));
            zoo.overview();
        }
    }
}

fn run(seed: u64, careful: bool, minutes: f64, each: impl FnMut(&Zoo)) -> Zoo {
    run_on(Zoo::begun(seed), careful, minutes, each)
}

fn run_on(mut zoo: Zoo, careful: bool, minutes: f64, mut each: impl FnMut(&Zoo)) -> Zoo {
    while zoo.seconds < minutes * 60.0 && zoo.n("lands") < 4.0 {
        play(&mut zoo, careful);
        zoo.wait(4.0);
        each(&zoo);
    }
    zoo.finish_show();
    zoo.hush();
    zoo.overview();
    zoo
}

/// How many visitors there are, once no home is found to have more goos than fit.
fn crowd(zoo: &Zoo) -> usize {
    let s = zoo.state();
    for h in 0..12 { assert!(list(&s["goos"]).iter().filter(|g| g["h"] == h).count() <= 3); }
    list(&s["folk"]).len()
}

/// A zoo after 5 or 9 minutes of care, and the most visitors it had at once. It's played once, for every test that needs one.
fn grown(minutes: usize) -> (Zoo, usize) {
    static SAVED: std::sync::OnceLock<Vec<(f64, String, usize)>> = std::sync::OnceLock::new();
    let saved = SAVED.get_or_init(|| {
        let (mut zoo, mut most, mut saved) = (Zoo::begun(3), 0, Vec::new());
        for minutes in [5.0, 9.0] {
            zoo = run_on(zoo, true, minutes, |zoo| most = most.max(crowd(zoo)));
            saved.push((zoo.seconds, zoo.game.save(), most));
        }
        saved
    });
    let (seconds, save, most) = &saved[usize::from(minutes == 9)];
    let mut zoo = Zoo::new(3);
    assert!(zoo.game.restore(save).unwrap());
    zoo.seconds = *seconds;
    (zoo, *most)
}

#[test]
#[ignore = "It only prints how a game goes, to tune costs by"]
fn how_a_zoo_goes() {
    for careful in [true, false] {
        let mut last = -5.0;
        let began = std::time::Instant::now();
        let zoo = run(3, careful, 90.0, |zoo| {
            if zoo.seconds / 60.0 < last + 3.0 { return; }
            last = zoo.seconds / 60.0;
            let s = zoo.state();
            let goos = list(&s["goos"]);
            println!("{last:5.1} min  lands {}  goal {:2}  coins {:5}  avg {:5.0}  kinds {:3}  goos {:2} (+{})  joy {:3.0}  hatched {:3}  slipped {}  crew {}  folk {}", s["lands"], s["goal"], s["coins"], s["avg"].as_f64().unwrap(), zoo.kinds(), goos.len(), list(&s["meadow"]).len(), goos.iter().map(|g| g["joy"].as_f64().unwrap()).sum::<f64>() / goos.len() as f64, s["hatched"], s["coaxed"], s["crew"], list(&s["folk"]).len());
        });
        println!("careful {careful}: {:.1} min, took {:.1?}", zoo.seconds / 60.0, began.elapsed());
    }
}

#[test]
#[ignore = "It only prints times"]
fn how_long_a_moment_takes() {
    let mut zoo = run(3, true, 14.0, |_| {});
    let time = |name: &str, zoo: &mut Zoo| {
        let began = std::time::Instant::now();
        for _ in 0..600 { zoo.game.frame(0.016).unwrap(); }
        let step = began.elapsed().as_secs_f64() / 0.6;
        let began = std::time::Instant::now();
        for _ in 0..200 { zoo.game.items(false).unwrap(); }
        println!("{name}: step {step:.3} ms, draw {:.3} ms", began.elapsed().as_secs_f64() * 5.0);
    };
    time("the zoo", &mut zoo);
    for sheet in ["eggs", "crew", "book"] { zoo.press(sheet); time(sheet, &mut zoo); zoo.overview(); }
    zoo.go_to(1);
    time("the shore", &mut zoo);
    zoo.enter(3);
    time("a home", &mut zoo);
}

/// Something lovely comes first: the egg hatches in a few taps, and a guest is at the gate, all within half a minute.
#[test]
fn an_egg_hatches_in_the_first_moments() {
    let mut zoo = Zoo::new(4);
    zoo.wait(1.0);
    for _ in 0..3 {
        zoo.press("crack");
        zoo.wait(0.5);
    }
    assert_eq!(zoo.n("hatched"), 1.0);
    zoo.press("welcome");
    zoo.wait(0.5);
    zoo.hush();
    zoo.press("gate");
    zoo.wait(1.0);
    zoo.press("invite 1");
    zoo.wait(3.0);
    assert_eq!(list(&zoo.state()["goos"]).len(), 2);
    assert!(zoo.n("goal") >= 1.0 && zoo.seconds < 30.0);
}

/// Care opens every land, and never leaves anybody without a home or the meadow.
#[test]
fn care_opens_every_land() {
    let (zoo, mut most) = grown(9);
    let zoo = run_on(zoo, true, 70.0, |zoo| most = most.max(crowd(zoo)));
    println!("every land after {:.0} minutes, with {} kinds and {} coins", zoo.seconds / 60.0, zoo.kinds(), zoo.n("coins"));
    assert_eq!(zoo.n("lands"), 4.0, "{:.0} minutes, {} kinds, {} coins", zoo.seconds / 60.0, zoo.kinds(), zoo.n("coins"));
    assert!(zoo.seconds > 15.0 * 60.0, "it was all over in {:.0} minutes", zoo.seconds / 60.0);
    assert!(most <= 22, "{most} visitors at once");
}

#[test]
fn never_looking_at_a_bubble_does_clearly_worse() {
    let (good, bad) = (grown(9).0, run(3, false, 9.0, |_| {}));
    let joy = |zoo: &Zoo| { let s = zoo.state(); let all: Vec<f64> = list(&s["goos"]).iter().map(|g| g["joy"].as_f64().unwrap()).collect(); all.iter().sum::<f64>() / all.len() as f64 };
    println!("kinds {} and {}, pay {:.0} and {:.0}, joy {:.0} and {:.0}", good.kinds(), bad.kinds(), good.n("avg"), bad.n("avg"), joy(&good), joy(&bad));
    assert!(good.n("avg") > bad.n("avg") * 1.4 && joy(&good) > joy(&bad) + 20.0 && good.kinds() > bad.kinds());
}

/// Lays an egg from two parents, looks at it, and takes it away again.
fn egg(zoo: &mut Zoo, a: &[usize], b: &[usize]) -> (Vec<usize>, i64) {
    let mut state = zoo.state();
    let mut two = vec![list(&state["goos"])[0].clone(), list(&state["goos"])[0].clone()];
    for (i, g) in [a, b].into_iter().enumerate() {
        two[i]["id"] = json!(900 + i);
        two[i]["g"] = json!(g);
        two[i]["joy"] = json!(90.0);
        two[i]["born"] = json!(-100.0);
    }
    state["goos"] = json!(two);
    zoo.set(json!({ "goos": two, "nests": [], "two": [900, 901], "sheet": "eggs" }));
    zoo.press("lay");
    let egg = zoo.state()["nests"][0].clone();
    (genes(&egg["g"]), egg["fresh"].as_i64().unwrap())
}

/// Every part of a baby is one of its parents', but for the one that's marked as new. It has something of each when they
/// look different, a color between theirs, and nothing only rare goos have.
#[test]
fn eggs_mix_both_parents_by_the_rules() {
    let mut zoo = Zoo::begun(6);
    zoo.wait(1.0);
    zoo.overview();
    zoo.set(json!({ "hatched": 9, "lands": 4 }));
    let a = [0, 0, 7, 1, 1, 0, 1, 3, 0, 0, 0, 3, 0, 0];
    let b = [1, 4, 9, 2, 2, 1, 0, 0, 0, 5, 1, 0, 1, 2];
    let (mut all, mut fresh, mut colors) = (BTreeSet::new(), 0, BTreeSet::new());
    for n in 0..500 {
        let (g, new) = egg(&mut zoo, &a, &b);
        for i in 0..14 {
            if i == 1 { assert!(g[1] <= 4, "{} isn't between {} and {}", g[1], a[1], b[1]); }
            else if i == 2 { assert!(g[2] != g[1] && [a[1], a[2], b[1], b[2], 12].contains(&g[2])); }
            else if i as i64 == new { assert!(g[i] != a[i] && g[i] != b[i]); }
            else { assert!(g[i] == a[i] || g[i] == b[i], "egg {n}: gene {i} is {}, and nobody said it was new", g[i]); }
        }
        for (one, other) in [(&a, &b), (&b, &a)] { assert!(PARTS.iter().any(|&i| g[i] == one[i] && g[i] != other[i]), "egg {n} has nothing of one parent: {g:?}"); }
        assert!(g[5] != 4 && g[1] < 12, "a rare part came from nowhere");
        all.insert(PARTS.map(|i| g[i]));
        colors.insert(g[1]);
        fresh += (new >= 0) as usize;
    }
    println!("{} different babies of 500, {} colors, {fresh} with something new", all.len(), colors.len());
    assert!(all.len() > 60 && colors.len() >= 3);
    assert!((80..260).contains(&fresh), "{fresh} of 500 had something new");

    // Twins have children like themselves, but for something new
    for _ in 0..100 {
        let (g, new) = egg(&mut zoo, &a, &a);
        assert!((3..8).all(|i| g[i] == a[i] || i as i64 == new));
    }
    // What only rare goos have comes down from them
    let rare = genes(&content("rares")[6]["g"]);
    let (mut horn, mut white) = (0, 0);
    for _ in 0..100 {
        let (g, _) = egg(&mut zoo, &rare, &a);
        horn += (g[5] == 4) as usize;
        white += (g[1] == 12) as usize;
        assert!(g[1] == 12 || g[1] == a[1], "white was mixed with a color");
    }
    assert!(horn > 30 && white > 20, "{horn} horns and {white} white");
}

/// Two plain goos can fill the book: their children, and theirs, go on having new looks for a long time.
#[test]
fn two_goos_can_have_hundreds_of_kinds_in_their_family() {
    let mut zoo = Zoo::begun(8);
    zoo.wait(1.0);
    zoo.overview();
    zoo.set(json!({ "hatched": 9, "lands": 4 }));
    let mut family = vec![vec![0, 0, 7, 1, 1, 0, 1, 0, 0, 0, 0, 3, 0, 0], vec![1, 4, 9, 0, 0, 1, 0, 0, 0, 5, 1, 0, 1, 2]];
    let mut met = BTreeSet::new();
    let mut eggs = 0;
    while met.len() < 150 && eggs < 1500 {
        // (Whoever's newest, with somebody from anywhere in the family)
        let (a, b) = (family[family.len() - 1 - eggs % 2].clone(), family[eggs * 7919 % family.len()].clone());
        let (g, _) = egg(&mut zoo, &a, &b);
        eggs += 1;
        if met.insert(kind(&g)) { family.push(g); }
    }
    println!("{} kinds in {eggs} eggs", met.len());
    assert!(met.len() >= 150, "only {} kinds in {eggs} eggs", met.len());
}

/// Each rare goo comes by itself once a home is as its page in the book shows, and not before.
#[test]
fn every_rare_goo_comes_to_a_home_that_suits_it() {
    for (i, rare) in list(&content("rares")).iter().enumerate() {
        let mut zoo = Zoo::begun(20 + i as u64);
        let mut homes = zoo.state()["homes"].clone();
        for (h, home) in homes.as_array_mut().unwrap().iter_mut().enumerate() {
            home["open"] = json!(true);
            home["has"] = json!(vec![""; 16]);
            // (Nothing suits anybody until it's painted)
            home["land"] = json!(vec![if h / 3 == 0 { 3 } else { 0 }; 16]);
        }
        zoo.set(json!({ "homes": homes, "lands": 4, "coins": 5000, "told": ["start", "land2", "land3", "land4", "all"] }));
        zoo.wait(5.0);
        assert!(zoo.state()["show"].is_null(), "{} came too soon", rare["name"]);
        let home = rare["land"].as_u64().unwrap() as usize * 3 + 1;
        zoo.enter(home);
        let mut square = 0;
        for part in list(&rare["land_of"]) {
            zoo.press(&format!("tool {}", GROUNDS[part[0].as_u64().unwrap() as usize]));
            for _ in 0..part[1].as_u64().unwrap() { zoo.press(&format!("square {square}")); square += 1; }
        }
        assert!(square <= 16);
        for (at, thing) in list(&rare["has"]).iter().enumerate() {
            zoo.press(&format!("tool {}", thing.as_str().unwrap()));
            zoo.press(&format!("square {at}"));
        }
        // (What suits one may suit another as well, who comes first)
        for _ in 0..3 {
            zoo.wait(5.0);
            zoo.finish_show();
            zoo.hush();
        }
        assert!(list(&zoo.state()["goos"]).iter().any(|g| g["n"] == 100 + i && g["h"] == home), "{} never came", rare["name"]);
    }
}

/// Makes the only goo so unhappy that it slips out.
fn slipped(seed: u64) -> Zoo {
    let mut zoo = Zoo::begun(seed);
    zoo.overview();
    let mut goo = zoo.state()["goos"][0].clone();
    // A goo that wants moss and a lamp, which can't be had yet
    goo["g"][10] = json!(4);
    goo["g"][11] = json!(9);
    zoo.set(json!({ "goos": [goo] }));
    for _ in 0..80 {
        if zoo.n("out") != 0.0 { return zoo; }
        zoo.wait(4.0);
    }
    panic!("nobody slipped out");
}

#[test]
fn somebody_who_slips_out_always_comes_back() {
    let mut zoo = slipped(11);
    let (coins, goo) = (zoo.n("coins"), zoo.n("out"));
    let began = zoo.seconds;
    zoo.coax();
    assert!(zoo.seconds - began < 40.0, "coaxing took {:.0} seconds", zoo.seconds - began);
    assert!(zoo.n("coins") >= coins);
    assert!(list(&zoo.state()["goos"]).iter().any(|g| g["id"] == goo && g["joy"].as_f64().unwrap() > 60.0));

    // Waving all the time takes longer, but nobody runs away for good
    let mut zoo = slipped(12);
    zoo.press("coax");
    let place = list(&zoo.state()["coax"]["foods"]).iter().position(|f| *f == zoo.state()["goos"][0]["g"][13]).unwrap();
    // (Only its favorite food will do, and asking with another costs nothing)
    zoo.press(&format!("food {}", (place + 1) % 3));
    assert_eq!(zoo.state()["coax"]["food"], -1);
    zoo.press(&format!("food {place}"));
    zoo.game.pointer(PointerPhase::Down, 0.5, 0.8).unwrap();
    zoo.wait(3.0);
    let far = zoo.state()["coax"]["far"].as_f64().unwrap_or(0.0);
    zoo.wait(5.0);
    assert!(far <= 9.0);
    zoo.game.pointer(PointerPhase::Up, 0.5, 0.8).unwrap();

    // Left alone, it comes back for supper
    let mut zoo = slipped(13);
    zoo.wait(160.0);
    assert_eq!(zoo.n("out"), 0.0);
    assert_eq!(list(&zoo.state()["goos"]).len(), 1);
}

/// With no coins at all and everybody sulking, visitors still pay for something, and a guest brings a new start.
#[test]
fn a_zoo_with_nothing_left_can_go_on() {
    let mut zoo = slipped(14);
    zoo.set(json!({ "coins": 0 }));
    for _ in 0..40 {
        play(&mut zoo, true);
        zoo.wait(4.0);
    }
    assert!(zoo.n("coins") + zoo.n("goal") * 40.0 > 60.0 && list(&zoo.state()["goos"]).len() > 2);
    assert!(zoo.state()["goos"].as_array().unwrap().iter().any(|g| g["joy"].as_f64().unwrap() > 60.0));
}

#[test]
fn a_saved_zoo_goes_on_as_it_was() {
    let zoo = run(7, true, 4.0, |_| {});
    let saved = zoo.game.save();
    let mut again = open("goo-zoo", 0, 7).unwrap();
    again.set_clock(NOON);
    assert!(again.restore(&saved).unwrap());
    for (name, value) in zoo.state().as_object().unwrap() { assert_eq!(&again.state()[name], value, "{name}"); }
    // (Visitors may take another way around, since the ways they know aren't saved)
    let mut again = Zoo { game: again, seconds: 0.0 };
    for _ in 0..20 {
        play(&mut again, true);
        again.wait(4.0);
    }
    assert!(again.n("coins") > 0.0 && again.kinds() >= zoo.kinds() && again.n("hatched") > zoo.n("hatched"));
}

/// Comes back at a time, and says what's waiting to be collected.
fn back_at(saved: &str, now: i64) -> (Player, f64) {
    let mut game = open("goo-zoo", 0, 3).unwrap();
    game.set_clock(now);
    assert!(game.restore(saved).unwrap());
    game.frame(0.05).unwrap();
    let coins = game.state()["away"]["coins"].as_f64().unwrap_or(0.0);
    (game, coins)
}

#[test]
fn a_zoo_earns_while_away_for_a_day_at_most() {
    let (mut zoo, _) = grown(5);
    let nests = list(&zoo.state()["nests"]).clone();
    if nests.is_empty() { zoo.set(json!({ "nests": [{ "g": zoo.state()["goos"][0]["g"], "from": vec![0; 14], "fresh": -1, "a": "Pip", "b": "Dot", "ca": 1, "cb": 2, "t": 30.0, "all": 30.0 }] })); }
    let saved = zoo.game.save();
    let hour = 3600;
    let (_, some) = back_at(&saved, NOON + 8 * hour);
    let (mut game, day) = back_at(&saved, NOON + 24 * hour);
    let (_, month) = back_at(&saved, NOON + 30 * 24 * hour);
    assert!(some > 0.0 && day > some * 2.0, "8 hours brought {some} and 24 brought {day}");
    assert_eq!(day, month);
    // Eggs kept warm, and nobody left
    let state = game.state();
    assert!(list(&state["nests"]).iter().all(|e| e["t"] == 0.0));
    assert_eq!(list(&state["goos"]).len(), list(&zoo.state()["goos"]).len());
    let had = state["coins"].as_f64().unwrap();
    press_spot(&mut game, "take");
    assert_eq!(game.state()["coins"].as_f64().unwrap(), had + day);
    game.frame(0.05).unwrap();
    assert!(game.state()["away"].is_null(), "it was given twice");
    // A clock set back brings nothing
    assert_eq!(back_at(&saved, NOON - 50 * hour).1, 0.0);
}

#[test]
fn a_finger_paints_along_and_taps_goos() {
    let mut zoo = Zoo::begun(15);
    zoo.set(json!({ "coins": 500 }));
    // The first home, tapped in the scene
    press(&mut zoo.game, 0.25, 0.5);
    assert_eq!(zoo.n("home"), 0.0);
    zoo.wait(1.5);
    zoo.press("tool sand");
    zoo.game.pointer(PointerPhase::Down, 0.3, 0.72).unwrap();
    for i in 1..=20 { zoo.game.pointer(PointerPhase::Move, 0.3 + i as f32 * 0.02, 0.72).unwrap(); }
    zoo.game.pointer(PointerPhase::Up, 0.7, 0.72).unwrap();
    let state = zoo.state();
    let sand = genes(&state["homes"][0]["land"]).iter().filter(|v| **v == 1).count();
    assert!((3..=8).contains(&sand), "{sand} squares were painted");
    assert_eq!(state["coins"].as_f64().unwrap(), 500.0 - sand as f64 * 2.0);
}

#[test]
fn keys_alone_can_run_the_zoo() {
    let mut zoo = Zoo::new(2);
    zoo.wait(1.0);
    for _ in 0..4 { zoo.game.key("Enter").unwrap(); zoo.wait(0.5); }
    zoo.hush();
    let key = |zoo: &mut Zoo, k: &str| { zoo.game.key(k).unwrap(); zoo.wait(0.3); };
    key(&mut zoo, "g");
    assert_eq!(zoo.state()["sheet"], "gate");
    for _ in 0..12 { if zoo.state()["guest"].is_null() { break; } key(&mut zoo, "ArrowDown"); key(&mut zoo, "Enter"); if zoo.state()["sheet"] == "" && !zoo.state()["guest"].is_null() { key(&mut zoo, "g"); } }
    assert_eq!(list(&zoo.state()["goos"]).len(), 2);
    for (k, sheet) in [("e", "eggs"), ("m", "meadow"), ("h", "crew"), ("b", "book")] {
        key(&mut zoo, k);
        assert_eq!(zoo.state()["sheet"], sheet);
        key(&mut zoo, "Backspace");
        assert_eq!(zoo.state()["sheet"], "");
    }
    key(&mut zoo, "r");
    assert_eq!(zoo.n("land"), 1.0);
    key(&mut zoo, "q");
    // A home is a stop for the arrows
    key(&mut zoo, "ArrowUp");
    assert!(zoo.has("home 0"));
}
