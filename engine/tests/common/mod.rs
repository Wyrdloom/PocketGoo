//! Opens the site's own games.
#![allow(dead_code)]

use fabric_engine_web::{Player, PointerPhase};
use serde_json::{Value, json};
use std::{fs, path::PathBuf};

fn folder() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../webapp/root_files/game-data")
}

/// Each game's folder name, and how many levels it has. `GAME=name` picks one.
pub fn games() -> Vec<(String, usize)> {
    let only = std::env::var("GAME").unwrap_or_default();
    let mut all: Vec<_> = fs::read_dir(folder())
        .unwrap()
        .filter_map(|entry| {
            let path = entry.unwrap().path();
            let id = path.file_name()?.to_str()?.to_string();
            let data: Value = serde_json::from_str(&fs::read_to_string(path.join("game.json")).ok()?).unwrap_or_else(|e| panic!("{id}: {e}"));
            (only.is_empty() || only == id).then(|| (id, data["levels"].as_array().map_or(1, |l| l.len().max(1))))
        })
        .collect();
    all.sort();
    assert!(!all.is_empty(), "there is no game named {only}");
    all
}

/// A file of a game's, as text.
pub fn read(id: &str, name: &str) -> String {
    fs::read_to_string(folder().join(id).join(name)).unwrap_or_else(|e| panic!("{id} {name}: {e}"))
}

pub fn open(id: &str, level: usize, seed: u64) -> Result<Player, String> {
    let read = |name: &str| fs::read_to_string(folder().join(id).join(name)).map_err(|e| format!("{name}: {e}"));
    let words = fs::read_to_string(folder().join("words.txt")).unwrap_or_default();
    Player::new(&read("game.json")?, &read("script.rhai")?, level, seed, &words)
}

/// The `trek` of a game with a map of levels (`shared/trek.rhai`), for its state: the map open at the page of a level, with
/// the levels up to `reached` open.
pub fn map_of(reached: i64, page: i64) -> Value {
    serde_json::json!({ "screen": "map", "page": page, "level": 1, "reached": reached, "stars": [], "day": 0 })
}

/// Of a long run of levels that a game made for itself, one in how many to play: this one, or every one of them when
/// `LONG` is set, as in `LONG=1 cargo test`. Run that for a game after changing how it makes its levels.
pub fn one_in(some: u64) -> u64 {
    if std::env::var("LONG").is_ok() { 1 } else { some }
}

/// A match of the cup (`shared/versus.rhai`), with those before it won. Its story has been told, as it is the first time.
pub fn cup_at(id: &str, n: usize, seed: u64) -> Player { cup_after(id, n, 0, seed) }
/// The same after so many matches lost in a row to each goo.
pub fn cup_after(id: &str, n: usize, lost: i64, seed: u64) -> Player {
    let mut game = open(id, 0, seed).unwrap();
    let mut vs = game.state()["vs"].clone();
    vs["stars"] = json!(vec![1; n]);
    vs["lost"] = json!([lost, lost, lost, lost]);
    game.act(&json!(["set", { "vs": vs }])).unwrap();
    press_spot(&mut game, "cup");
    press_spot(&mut game, &format!("stop{}", n + 1));
    assert!(!game.state()["talk"].as_array().unwrap().is_empty(), "{id}: match {} has no story", n + 1);
    skip_talk(&mut game);
    game
}
pub fn skip_talk(game: &mut Player) { while game.spots().iter().any(|s| s.id == "skip") { press_spot(game, "skip"); } }

/// A match against each of the cup's two hardest goos.
pub const HARDEST: [usize; 2] = [6, 7];

/// Somebody plays a cup's match until it's won, pressing Try again after each that isn't. Gives how many matches that took.
pub fn wins_in_the_end(id: &str, n: usize, seed: u64, most: usize, mut play: impl FnMut(&mut Player, u64)) -> usize {
    let mut game = cup_at(id, n, seed);
    for tries in 1..=most {
        let before = game.state()["vs"].clone();
        let lost = before["lost"][before["foe"].as_u64().unwrap() as usize].as_i64().unwrap();
        assert_eq!(before["news"].as_f64().unwrap() > 0.0, lost > 1, "it's told when the goo is sleepy, and only then");
        play(&mut game, seed * 100 + tries as u64);
        skip_talk(&mut game);
        for _ in 0..30 { game.frame(0.05).unwrap(); }
        let vs = game.state()["vs"].clone();
        let now = vs["lost"][vs["foe"].as_u64().unwrap() as usize].as_i64().unwrap();
        if vs["winner"] == 1 {
            assert_eq!((now, vs["stars"].as_array().unwrap().len()), (0, n + 1), "it's wide awake again after a win");
            assert!(lost < 2 || vs["won_stars"].as_i64().unwrap() < 3, "the third star is for beating it wide awake");
            return tries;
        }
        assert_eq!((now, vs["stars"].as_array().unwrap().len()), ((lost + i64::from(vs["winner"] == 2)).min(9), n));
        press_spot(&mut game, "again");
        skip_talk(&mut game);
    }
    panic!("{id}: match {} isn't won after {most} tries", n + 1);
}

/// For whoever doesn't lose twice in a row, a cup's match is the same as ever, and so is every match outside the cup.
pub fn stays_the_same(id: &str, n: usize, seed: u64, play: impl Fn(&mut Player, u64)) {
    let end = |mut game: Player| {
        play(&mut game, seed);
        let mut state = game.state();
        state.as_object_mut().unwrap().retain(|key, _| !["vs", "talk", "said", "told"].contains(&key.as_str()));
        state
    };
    assert!(end(cup_after(id, n, 0, seed)) == end(cup_after(id, n, 1, seed)), "{id}: one lost match changes the next one");
    let solo = |lost: i64| {
        let mut game = open(id, 0, seed).unwrap();
        let mut vs = game.state()["vs"].clone();
        (vs["lost"], vs["arena"], vs["foe"]) = (json!([lost, lost, lost, lost]), json!(n), json!(2));
        game.act(&json!(["set", { "vs": vs }])).unwrap();
        press_spot(&mut game, "solo");
        press_spot(&mut game, "play");
        game
    };
    assert!(end(solo(0)) == end(solo(9)), "{id}: a match outside the cup got easier");
}

/// Does a number of things at once, on every processor, and gives what each gave, in order.
pub fn many<T: Send>(count: usize, each: impl Fn(usize) -> T + Sync) -> Vec<T> {
    use std::sync::atomic::{AtomicUsize, Ordering};
    let next = AtomicUsize::new(0);
    let threads = std::thread::available_parallelism().map_or(4, |n| n.get()).min(count);
    let mut all: Vec<(usize, T)> = std::thread::scope(|scope| {
        let work = || std::iter::from_fn(|| Some(next.fetch_add(1, Ordering::Relaxed)).filter(|i| *i < count)).map(|i| (i, each(i))).collect::<Vec<_>>();
        let running: Vec<_> = (0..threads).map(|_| scope.spawn(work)).collect();
        // (What a check says when it fails is passed on, rather than that a thread stopped)
        running.into_iter().flat_map(|one| one.join().unwrap_or_else(|said| std::panic::resume_unwind(said))).collect()
    });
    all.sort_by_key(|(i, _)| *i);
    all.into_iter().map(|(_, made)| made).collect()
}

/// Whether at least `need` of `all` tries go well, for a check that asks for no more than that. Only as many are played as
/// it takes to be sure either way, a few at once, and always the same ones.
pub fn enough(need: usize, all: usize, each: impl Fn(usize) -> bool + Sync) -> bool {
    let (mut well, mut played) = (0, 0);
    while well < need && need - well <= all - played {
        let next = need - well;
        well += many(next, |i| each(played + i)).into_iter().filter(|went| *went).count();
        played += next;
    }
    well >= need
}

/// The processor time this thread has used, which other programs don't add to, or the clock's where that isn't told.
pub fn worked() -> std::time::Duration {
    static BEGAN: std::sync::OnceLock<std::time::Instant> = std::sync::OnceLock::new();
    let began = BEGAN.get_or_init(std::time::Instant::now);
    std::fs::read_to_string("/proc/thread-self/schedstat").ok().and_then(|all| all.split(' ').next()?.parse().ok()).map_or_else(|| began.elapsed(), std::time::Duration::from_nanos)
}

/// The `content` of a game's file, read once: a bot looks things up in it all the time.
pub fn content_of(id: &str) -> &'static Value {
    static READ: std::sync::Mutex<Vec<(String, &'static Value)>> = std::sync::Mutex::new(Vec::new());
    let mut all = READ.lock().unwrap_or_else(|e| e.into_inner());
    if let Some((_, content)) = all.iter().find(|(name, _)| name == id) {
        return content;
    }
    let content = serde_json::from_str::<Value>(&read(id, "game.json")).unwrap()["content"].take();
    all.push((id.to_string(), Box::leak(Box::new(content))));
    all[all.len() - 1].1
}

/// A player whose state is only turned into JSON again once something may have changed it. A bot that asks one question
/// after another about a large game spends most of its time on that otherwise.
pub struct Seen {
    player: Player,
    state: std::cell::OnceCell<std::rc::Rc<Value>>,
}

impl Seen {
    pub fn new(player: Player) -> Self {
        Self { player, state: Default::default() }
    }

    pub fn state(&self) -> std::rc::Rc<Value> {
        self.state.get_or_init(|| self.player.state().into()).clone()
    }
}

impl std::ops::Deref for Seen {
    type Target = Player;
    fn deref(&self) -> &Player {
        &self.player
    }
}

impl std::ops::DerefMut for Seen {
    fn deref_mut(&mut self) -> &mut Player {
        self.state.take();
        &mut self.player
    }
}

pub fn spot_at(player: &Player, index: usize) -> (f32, f32) {
    player.spots()[index].middle()
}

pub fn press(player: &mut Player, x: f32, y: f32) {
    player.pointer(PointerPhase::Down, x, y).unwrap();
    player.pointer(PointerPhase::Up, x, y).unwrap();
    moment(player);
}

pub fn press_spot(player: &mut Player, id: &str) {
    let spot = player.spots().iter().find(|s| s.id == id).unwrap_or_else(|| panic!("no spot named {id}"));
    let (x, y) = spot.middle();
    press(player, x, y);
}

pub fn press_cell(player: &mut Player, row: usize, col: usize) {
    let (x, y) = player.board().unwrap().middle(row, col);
    press(player, x, y);
}

pub fn drag(player: &mut Player, cells: &[(usize, usize)]) {
    let board = player.board().unwrap();
    let (x, y) = board.middle(cells[0].0, cells[0].1);
    player.pointer(PointerPhase::Down, x, y).unwrap();
    for &(row, col) in cells {
        let (x, y) = board.middle(row, col);
        player.pointer(PointerPhase::Move, x, y).unwrap();
    }
    let (x, y) = board.middle(cells[cells.len() - 1].0, cells[cells.len() - 1].1);
    player.pointer(PointerPhase::Up, x, y).unwrap();
}

pub fn cell(value: &Value) -> (usize, usize) {
    let at = |v: &Value| v.as_u64().unwrap() as usize;
    if value.is_array() { (at(&value[0]), at(&value[1])) } else { (at(&value["row"]), at(&value["col"])) }
}

/* ---- A win that's certain is never lost ---- */

thread_local! {
    /// The last moments of a level that's being played for `keeps_its_wins`.
    static MOMENTS: std::cell::RefCell<Option<std::collections::VecDeque<String>>> = const { std::cell::RefCell::new(None) };
}

/// A bot that plays a level calls this after every move and frame, so `keeps_its_wins` can try things at each moment. It
/// does nothing in other tests.
pub fn moment(player: &Player) {
    MOMENTS.with_borrow_mut(|moments| {
        if let Some(moments) = moments {
            if moments.len() == 500 {
                moments.pop_front();
            }
            moments.push_back(player.save());
        }
    });
}

/// All that a game keeps of the levels that were won: how far it got, and the stars.
pub fn won_so_far(state: &Value) -> i64 {
    fn sum(value: &Value) -> i64 {
        match value {
            Value::Array(all) => all.iter().map(sum).sum(),
            Value::Object(all) => all.values().map(sum).sum(),
            value => value.as_i64().unwrap_or(0),
        }
    }
    let list = |value: &Value| if value.is_array() { sum(value) } else { 0 };
    let best = if state["trek"].is_object() { 0 } else { sum(&state["best"]) };
    [&state["trek"]["reached"], &state["reached"]].iter().map(|v| v.as_i64().unwrap_or(0)).sum::<i64>() + list(&state["trek"]["stars"]) + ["stars", "done", "best_of", "wins"].iter().map(|name| list(&state[*name])).sum::<i64>() + list(&state["vs"]["stars"]) + best
}

/// Lets time go by until a win is kept, at most so many seconds, and says whether it is.
fn comes_to(player: &mut Player, won: i64, seconds: f32) -> bool {
    for turn in 0..(seconds / 0.05) as usize {
        // (Looking at the whole state takes longer than a moment does, and a win that's kept stays kept)
        if turn % 4 == 0 && won_so_far(&player.state()) >= won {
            return true;
        }
        player.frame(0.05).unwrap();
    }
    won_so_far(&player.state()) >= won
}

/// Whoever plays `level` wins it with the last move, though a game may show that for a moment before its end card. No key,
/// button, or tap in that moment may lose the win. `play` is a bot's whole way through a level, that calls `moment`.
/// It gives how many moments there were between the last move and the win being kept, which is 0 when it's kept at once.
pub fn keeps_its_wins(id: &str, play: impl FnOnce()) -> usize {
    keeps_its_wins_from(id, |_| true, play)
}

/// The same for a game where the last move sets something going that can still be called back, such as a train or a shot. It
/// counts from when that's `done`.
pub fn keeps_its_wins_from(id: &str, done: impl Fn(&Value) -> bool, play: impl FnOnce()) -> usize {
    MOMENTS.set(Some(Default::default()));
    play();
    let moments = MOMENTS.take().unwrap();
    let kept = |saved: &String| won_so_far(&serde_json::from_str::<Value>(saved).unwrap()["state"]);
    let won = kept(moments.back().unwrap_or_else(|| panic!("{id}: its bot never calls `moment`")));
    let before: Vec<_> = moments.iter().filter(|saved| kept(saved) < won).collect();
    assert!(!before.is_empty(), "{id}: the bot won nothing new");
    let seed: Value = serde_json::from_str(before[0]).unwrap();
    let mut player = open(id, 0, seed["seed"].as_str().unwrap().parse().unwrap()).unwrap();
    let mut wins_from = |saved: &String| player.restore(saved).unwrap() && comes_to(&mut player, won, 6.0);
    // The first moment from which it's won without doing anything more
    // (Only back to the earliest one tried, since those before it may still need a move)
    let step = before.len() / 60 + 1;
    let sure = before.iter().rev().step_by(step).take_while(|saved| wins_from(saved)).count();
    let certain = if sure == 0 { 0 } else { (sure - 1) * step + 1 };
    let certain = before[before.len() - certain..].iter().filter(|saved| done(&serde_json::from_str::<Value>(saved).unwrap()["state"])).count();
    // (Nobody presses anything within a single frame)
    if certain <= 1 {
        println!("{id}: the win is kept at once");
        return 0;
    }
    let certain = &before[before.len() - certain..];
    let some: Vec<_> = (0..8.min(certain.len())).map(|i| certain[i * certain.len() / 8.min(certain.len())]).chain(certain.last().copied()).collect();
    let mut lost = std::collections::BTreeMap::<_, Vec<_>>::new();
    for (i, saved) in some.iter().enumerate() {
        assert!(player.restore(saved).unwrap());
        // (What a controller's buttons press, the letters most games use, and everything there is to tap)
        // (All but the button that starts over, and its key: that's what whoever presses it asks for)
        let keys = [" ", "Enter", "Escape", "Backspace", "m", "e", "q", "1", "ArrowLeft"].map(|key| (true, key.to_string()));
        let spots: Vec<_> = player.spots().iter().filter(|spot| spot.id != "again").map(|spot| (false, spot.id.clone())).collect();
        // How it stands with nothing pressed, from where it's won: a press that leaves it just like that can't lose it
        for _ in 0..2 {
            player.frame(0.05).unwrap();
        }
        let idle = player.save();
        let idle_wins = comes_to(&mut player, won, 20.0);
        for (is_key, what) in keys.into_iter().chain(spots) {
            player.restore(saved).unwrap();
            // (Twice, as somebody in a hurry does)
            for _ in 0..2 {
                if is_key {
                    player.key(&what).unwrap();
                    player.key_up(&what);
                } else if player.spots().iter().any(|spot| spot.id == what) {
                    press_spot(&mut player, &what);
                }
                player.frame(0.05).unwrap();
            }
            if idle_wins && player.save() == idle {
                continue;
            }
            // (Longer than it takes by itself, since a button may have slowed the game down)
            if comes_to(&mut player, won, 20.0) {
                continue;
            }
            // A map that only covers the level goes away again, and the level goes on
            if let Some(shut) = ["close", "shut"].into_iter().find(|id| player.spots().iter().any(|spot| spot.id == *id)) {
                press_spot(&mut player, shut);
                if comes_to(&mut player, won, 8.0) {
                    continue;
                }
            }
            // The same button that paused it lets it go on
            if !is_key && ["fast", "hold", "pause"].contains(&what.as_str()) && player.spots().iter().any(|spot| spot.id == what) {
                press_spot(&mut player, &what);
                if comes_to(&mut player, won, 20.0) {
                    continue;
                }
            }
            lost.entry(format!("{} {what:?}", if is_key { "key" } else { "spot" })).or_default().push(i);
        }
    }
    println!("{id}: {} moments between the last move and the win, tried at {}", certain.len(), some.len());
    assert!(lost.is_empty(), "{id}: a win that was certain is lost by these at these moments: {lost:?}");
    certain.len()
}

/// Words that count one thing as many, such as "1 blocks", which `counted(n, "block")` gets right. A name's number is no
/// count, as in "Player 1 wins".
fn miscounts(words: &str) -> bool {
    let words: Vec<&str> = words.split_whitespace().collect();
    words.windows(2).enumerate().any(|(i, pair)| {
        let many = pair[1].trim_end_matches(|c: char| c.is_ascii_punctuation());
        let name = i > 0 && words[i - 1].chars().all(char::is_alphabetic) && (words[i - 1] == "of" || words[i - 1].starts_with(char::is_uppercase));
        pair[0].trim_start_matches('+') == "1" && !name && many.len() > 3 && many.chars().all(|c| c.is_ascii_lowercase()) && many.ends_with('s') && many != "works" && !["ss", "us", "is"].iter().any(|end| many.ends_with(end))
    })
}

/// The computer plays everything in a demo, so nothing it shows calls a side "You". What it shows also counts right.
pub fn calls_nobody_you(player: &mut Player) {
    let called = |s: &str| s == "You" || s == "YOU" || s == "Yours" || s.starts_with("You:") || s == "You won!" || s.contains("Your turn") || s.starts_with("You win") || s.starts_with("You scored") || s.starts_with("You got ")
        || s.strip_prefix("You came ").is_some_and(|place| place.starts_with(|c: char| c.is_ascii_digit()));
    for item in player.items(false).unwrap() {
        if let fabric_engine_web::Item::Text(text) = item { assert!(!called(&text.text) && !miscounts(&text.text), "a demo says {:?}", text.text); }
    }
    let status = player.status().unwrap().status;
    assert!(!called(&status) && !status.starts_with("You ") && !miscounts(&status), "a demo's status says {status:?}");
}

/// For a game of questions by topic: with every other question in the player's open round, so that one let through would soon
/// turn up, a demo's rounds have none of them.
pub fn demo_leaves_the_players_questions(id: &str, mut game: Player) {
    let content = serde_json::from_str::<Value>(&read(id, "game.json")).unwrap()["content"].clone();
    let own: Vec<Value> = content["topics"].as_array().unwrap().iter().enumerate()
        .flat_map(|(t, topic)| (0..content[topic[0].as_str().unwrap()].as_array().unwrap().len()).step_by(2).map(move |i| serde_json::json!([t, i])))
        .collect();
    game.act(&serde_json::json!(["spot", "topic0"])).unwrap();
    let mut tops = game.state()["tops"].clone();
    tops["list"] = serde_json::json!(own);
    game.act(&serde_json::json!(["set", { "tops": tops }])).unwrap();
    game.set_demo(true);
    let mut shown = std::collections::HashSet::new();
    for frame in 0.. {
        assert!(frame < 20_000, "{id}: only {} questions shown", shown.len());
        game.frame(0.05).unwrap();
        let state = game.state();
        if game.watched().0 > 0 && state["tops"]["screen"] == "play" {
            let at = &state["q"]["at"];
            assert!(!own.contains(at), "{id}: a demo shows the player's question {at}");
            shown.insert(at.to_string());
        }
        if game.watched().0 > 2 { break; }
    }
    assert!(shown.len() >= 7, "{id}: {shown:?}");
}
