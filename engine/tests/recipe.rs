//! Levels made from a recipe: they grow harder, hardly repeat, and are the same each time.

mod common;
use fabric_engine_web::Player;
use serde_json::{Value, json};

const SCRIPT: &str = r#"
fn start(puzzle) { #{ level: first_level() } }
fn draw() { }
fn finished() { false }
fn make(plan) {
    if setting("fussy") && random(4) > 0 { return (); }
    if setting("never") { return (); }
    plan.dice = [random(1000), random(1000)];
    plan
}
fn on_key(key) {
    switch key {
        "n" => { this.level += 1; this.plan = make_level(this.level); }
        "again" => this.plan = make_level(this.level),
        "ahead" => { this.dice = random(1000); this.tries = 1; while !try_level(this.level + 1) { this.tries += 1; } this.next = random(1000); }
        "own" => { this.dice = random(1000); this.plan = make_level(this.level); this.next = random(1000); }
        "plain" => { this.dice = random(1000); this.next = random(1000); }
        "seeded" => this.plan = [make_level(1, 5), make_level(1, 6), make_level(1, 5)],
        "route" => this.plan = [route(["..#.", "..#.", "...."], [0, 0], [0, 3]), route(["..#", "..#"], [0, 0], [0, 2]), route([[0, 1, 0]], [0, 0], [0, 2])]
    }
    true
}
"#;

fn game(settings: Value, recipe: Value) -> Result<Player, String> {
    let data = json!({
        "name": "Test", "background": "#ffffff", "settings": settings, "recipe": recipe,
        "content": { "levels": [{ "by": "hand" }, { "by": "hand too" }], "none": [] }
    });
    Player::new(&data.to_string(), SCRIPT, 0, 3, "")
}

fn usual() -> Value {
    json!({
        "first": "levels", "hardest": 11,
        "numbers": [{ "name": "rocks", "from": 2, "to": 12 }, { "name": "pace", "from": 1.5, "to": 0.5, "vary": 0.2 }],
        "choices": [{ "name": "place", "of": ["cave", "field", "tower", "bog"] }],
        "extras": [{ "name": "lava", "after": 4, "chance": 0.5 }, { "name": "wind", "after": 1, "chance": 1 }, { "name": "ice", "after": 1, "chance": 0 }]
    })
}

fn calm() -> Value {
    json!({ "fussy": false, "never": false })
}

#[test]
fn levels_made_by_hand_come_first_and_then_new_ones_without_end() {
    let mut game = game(calm(), usual()).unwrap();
    game.key("again").unwrap();
    assert_eq!(game.state()["plan"], json!({ "by": "hand" }));
    game.key("n").unwrap();
    assert_eq!(game.state()["plan"], json!({ "by": "hand too" }));
    let mut seen = std::collections::HashSet::new();
    let mut before = Value::Null;
    for number in 3..=200 {
        game.key("n").unwrap();
        let plan = game.state()["plan"].clone();
        assert_eq!(plan["number"], number);
        assert!(seen.insert(plan["dice"].to_string()), "level {number} came before");
        assert_ne!(plan["place"], before, "level {number} is in the same place as the one before");
        before = plan["place"].clone();
        let made = number - 2;
        assert_eq!(plan["rocks"], (made + 1).min(12), "level {number}");
        let pace = plan["pace"].as_f64().unwrap();
        assert!((0.5..=1.5).contains(&pace) && (pace - (1.5 - 0.1 * (made - 1).min(10) as f64)).abs() < 0.2001, "level {number}: {pace}");
        assert_eq!((&plan["wind"], &plan["ice"]), (&json!(true), &json!(false)));
        if made <= 4 { assert_eq!(plan["lava"], made == 4, "level {number}"); }
    }
}

#[test]
fn a_level_is_the_same_each_time_and_leaves_the_games_own_luck_alone() {
    let mut one = game(calm(), usual()).unwrap();
    for _ in 0..6 { one.key("n").unwrap(); }
    let first = one.state()["plan"].clone();
    assert_eq!(one.made_level(7).unwrap(), first);
    one.key("n").unwrap();
    assert_ne!(one.state()["plan"], first);
    assert_eq!(one.made_level(7).unwrap(), first);
    let luck = |key: &str| {
        let mut game = game(calm(), usual()).unwrap();
        for _ in 0..4 { game.key("n").unwrap(); }
        game.key(key).unwrap();
        (game.state()["dice"].clone(), game.state()["next"].clone())
    };
    assert_eq!(luck("own"), luck("plain"));
    one.key("seeded").unwrap();
    let state = one.state();
    assert!(state["plan"][0] == state["plan"][2] && state["plan"][0]["dice"] != state["plan"][1]["dice"] && state["plan"][0]["by"].is_null(), "{state}");
    let mut other = usual();
    other["seed"] = json!(1);
    assert_ne!(game(calm(), other).unwrap().made_level(7).unwrap()["dice"], first["dice"]);
}

#[test]
fn make_tries_again_and_a_player_gets_an_old_level_when_it_cant() {
    let fussy = game(json!({ "fussy": true, "never": false }), usual()).unwrap();
    for number in 3..40 { fussy.made_level(number).unwrap(); }
    let mut never = game(json!({ "fussy": false, "never": true }), usual()).unwrap();
    assert!(never.made_level(3).unwrap_err().contains("20 tries"));
    never.key("n").unwrap();
    never.key("n").unwrap();
    assert_eq!(never.state()["plan"], json!({ "by": "hand" }));
}

#[test]
fn a_recipe_says_whats_wrong_with_it() {
    let wrong = |change: fn(&mut Value)| {
        let mut recipe = usual();
        change(&mut recipe);
        game(calm(), recipe).err().expect("it was taken")
    };
    assert!(wrong(|r| r["first"] = json!("none")).contains("none"));
    assert!(wrong(|r| r["first"] = json!("gone")).contains("gone"));
    assert!(wrong(|r| r["tries"] = json!(0)).contains("times"));
    assert!(wrong(|r| r["hardest"] = json!(0)).contains("hardest"));
    assert!(wrong(|r| r["choices"][0]["of"] = json!([])).contains("place"));
    assert!(wrong(|r| r["extras"][0]["name"] = json!("rocks")).contains("rocks"));
    assert!(wrong(|r| r["numbers"][0]["name"] = json!("seed")).contains("seed"));
    let mut game = game(calm(), Value::Null).unwrap();
    assert!(game.key("again").unwrap_err().contains("isn't set up"));
}

#[test]
fn a_new_game_can_start_at_a_later_level() {
    let mut later = usual();
    later["start"] = json!(9);
    assert_eq!(game(calm(), later).unwrap().state()["level"], 9);
    assert_eq!(game(calm(), usual()).unwrap().state()["level"], 1);
}

#[test]
fn a_route_is_the_shortest_and_goes_around_whats_solid() {
    let mut game = game(calm(), usual()).unwrap();
    game.key("route").unwrap();
    let plan = game.state()["plan"].clone();
    let way: Vec<(i64, i64)> = serde_json::from_value(plan[0].clone()).unwrap();
    assert_eq!((way.len(), way[0], way[7]), (8, (0, 0), (0, 3)));
    assert!(way.windows(2).all(|w| (w[0].0 - w[1].0).abs() + (w[0].1 - w[1].1).abs() == 1) && way.contains(&(2, 2)));
    // (It can end on a square that's solid itself, but not pass through one)
    assert_eq!((plan[1].as_array().unwrap().len(), &plan[2]), (3, &json!([])));
}

/// One of many levels has each choice and each extra some of the time, and not always.
#[test]
fn seeded_levels_have_everything_now_and_then() {
    let script = SCRIPT.replace("\"plain\" =>", "\"many\" => { this.plan = []; for i in 0..80 { this.plan.push(make_level(1, i + 1)); } }\n        \"plain\" =>");
    let data = json!({ "name": "Test", "background": "#ffffff", "settings": { "fussy": false, "never": false }, "recipe": {
        "choices": [{ "name": "kind", "of": ["a", "b", "c", "d"] }], "extras": [{ "name": "hat", "after": 0, "chance": 0.4 }]
    } });
    let mut game = Player::new(&data.to_string(), &script, 0, 3, "").unwrap();
    game.key("many").unwrap();
    let plans = game.state()["plan"].as_array().unwrap().clone();
    for kind in ["a", "b", "c", "d"] {
        let many = plans.iter().filter(|p| p["kind"] == kind).count();
        assert!((8..=36).contains(&many), "{kind} came {many} times");
    }
    let hats = plans.iter().filter(|p| p["hat"] == true).count();
    assert!((16..=48).contains(&hats), "{hats} hats");
}

#[test]
fn a_level_made_ahead_a_try_at_a_time_is_the_same_level() {
    let fussy = || game(json!({ "fussy": true, "never": false }), usual()).unwrap();
    let (mut plain, mut ahead) = (fussy(), fussy());
    let mut most = 0;
    for number in 2..40 {
        ahead.key("ahead").unwrap();
        plain.key("plain").unwrap();
        most = most.max(ahead.state()["tries"].as_u64().unwrap());
        for game in [&mut plain, &mut ahead] { game.key("n").unwrap(); }
        assert_eq!(ahead.state()["plan"], plain.state()["plan"], "level {number}");
        assert_eq!(ahead.state()["next"], plain.state()["next"], "the game's own random numbers stay as they were");
    }
    assert!(most > 3, "some took several tries, but the most was {most}");
}

/// A recipe that knows the try each level comes from goes to it first, whether it's made at once or ahead, and one that's
/// wrong about it still gives a level.
#[test]
fn a_recipe_that_knows_its_tries_gives_the_same_levels_at_once() {
    let settings = || json!({ "fussy": true, "never": false });
    let with = |known: Value| { let mut recipe = usual(); recipe["known"] = known; game(settings(), recipe).unwrap() };
    let plain = game(settings(), usual()).unwrap();
    let dice: Vec<Value> = (3..23).map(|n| plain.made_level(n).unwrap()["dice"].clone()).collect();
    let tries: Vec<u64> = (3..23).map(|n| { plain.made_level(n).unwrap(); plain.tried().unwrap().1 }).collect();
    let known = json!({ "levels": tries });
    let (at_once, mut ahead) = (with(known.clone()), with(known));
    for (i, number) in (3..23).enumerate() {
        let level = at_once.made_level(number).unwrap();
        assert_eq!((&level["dice"], &level["known"], at_once.tried()), (&dice[i], &json!(true), Some((None, tries[i]))), "level {number}");
        ahead.act(&json!(["set", { "level": number - 1 }])).unwrap();
        ahead.key("ahead").unwrap();
        ahead.key("n").unwrap();
        assert_eq!((&ahead.state()["tries"], &ahead.state()["plan"]["dice"], ahead.tried()), (&json!(1), &dice[i], Some((None, tries[i]))), "level {number}");
    }
    // Past those it knows, and where it's wrong, it looks through them all as ever
    assert_eq!(at_once.made_level(30).unwrap(), plain.made_level(30).unwrap());
    let wrong = tries.iter().position(|at| *at > 0).unwrap();
    let old = with(json!({ "levels": vec![0; 20] }));
    let level = old.made_level(3 + wrong as u64).unwrap();
    assert_eq!((&level["dice"], &level["known"]), (&dice[wrong], &json!(false)));
    // A day's level goes by its seed
    let mut recipe = usual();
    recipe["known"] = json!({ "from": 5, "days": [0] });
    let mut days = game(calm(), recipe).unwrap();
    days.key("seeded").unwrap();
    let known: Vec<_> = days.state()["plan"].as_array().unwrap().iter().map(|level| level["known"].clone()).collect();
    assert_eq!(known, [json!(true), json!(false), json!(true)]);
}
