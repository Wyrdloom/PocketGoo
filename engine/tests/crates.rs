//! Crates pushed onto marks: what each push does, and whether there's a way home.

use fabric_engine_web::{Player, crates::{Answer, Kind, Search, Yard, fewest}};
use serde_json::{Value, json};

fn yard(rows: &[&str]) -> Yard {
    Yard::new(&rows.iter().map(ToString::to_string).collect::<Vec<_>>()).unwrap()
}

/// What `push_crate` gives, from a script.
fn pushed(rows: &[&str], crates: &Value, at: (i64, i64), way: i64) -> Value {
    let data = json!({ "name": "T", "background": "ink", "height": 1.0, "colors": { "ink": "#223344" }, "pieces": [] });
    let script = format!(r#"fn start(p) {{ #{{ got: () }} }} fn finished() {{ false }} fn draw() {{}} fn on_key(k) {{ this.got = push_crate(parse_json(`{{"v":{}}}`).v, parse_json(`{{"v":{crates}}}`).v, [{}, {}], {way}); true }}"#, json!(rows), at.0, at.1);
    let mut game = Player::new(&data.to_string(), &script, 0, 1, "").unwrap();
    game.key("x").unwrap();
    game.state()["got"].clone()
}

#[test]
fn each_kind_moves_in_its_own_way() {
    let hall = ["########", "#......#", "#......#", "########"];
    assert_eq!(pushed(&hall, &json!([[1, 2, "plain"]]), (1, 2), 1)["crates"], json!([[1, 3, "plain"]]));
    let slid = pushed(&hall, &json!([[1, 2, "slick"], [1, 5, "plain"]]), (1, 2), 1);
    assert_eq!(slid["crates"], json!([[1, 4, "slick"], [1, 5, "plain"]]));
    assert_eq!(slid["moves"], json!([[0, [[1, 3], [1, 4]]]]));
    assert!(pushed(&hall, &json!([[1, 2, "plain"], [1, 3, "plain"]]), (1, 2), 1).is_null(), "one crate doesn't push another");
    // Two sticky ones go together, and take along a third they come to touch only from then on
    let stuck = pushed(&hall, &json!([[1, 2, "sticky"], [2, 2, "sticky"], [2, 4, "sticky"]]), (1, 2), 1);
    assert_eq!(stuck["crates"], json!([[1, 3, "sticky"], [2, 3, "sticky"], [2, 4, "sticky"]]));
    assert!(pushed(&hall, &json!([[1, 2, "sticky"], [2, 2, "sticky"], [2, 3, "plain"]]), (1, 2), 1).is_null());
}

#[test]
fn one_splits_on_a_corner_and_fills_holes_and_slides_on_ice() {
    let room = ["#####", "##^##", "#...#", "#...#", "#...#", "#####"];
    let split = pushed(&room, &json!([[2, 2, "twin"]]), (2, 2), 0);
    assert_eq!(split["crates"], json!([[2, 3, "half"], [2, 1, "half"]]));
    assert!(pushed(&room, &json!([[2, 2, "twin"], [2, 1, "plain"]]), (2, 2), 0).is_null(), "no room for one half");
    assert!(pushed(&room, &json!([[2, 2, "plain"]]), (2, 2), 0).is_null());
    let hole = pushed(&["#####", "#..o#", "#####"], &json!([[1, 2, "plain"]]), (1, 2), 1);
    assert_eq!((&hole["crates"], &hole["rows"][1]), (&json!([]), &json!("#..,#")));
    let ice = pushed(&["#######", "#..~~.#", "#######"], &json!([[1, 2, "plain"]]), (1, 2), 1);
    assert_eq!(ice["crates"], json!([[1, 5, "plain"]]));
}

#[test]
fn a_search_finds_the_way_or_says_there_is_none() {
    let room = yard(&["######", "#....#", "#..x.#", "#....#", "######"]);
    let at = |r, c| room.square(r, c).unwrap();
    let from = room.stand(&[(at(2, 2), Kind::Plain)], at(1, 1)).unwrap();
    assert_eq!(fewest(&room, from).unwrap(), [(at(2, 2), 1)]);
    // In a corner, it never comes out
    let stuck = room.stand(&[(at(1, 1), Kind::Plain)], at(2, 2)).unwrap();
    assert_eq!(*Search::new(room.clone(), stuck, 1).go_on(1000), Answer::Never);
    // A little at a time gives the same as all at once
    let mut search = Search::new(room.clone(), from, 1);
    while *search.go_on(1) == Answer::Looking {}
    let Answer::Way(way) = search.answer.clone() else { panic!("{:?}", search.answer) };
    let mut now = from;
    for push in way {
        let mut next = None;
        room.pushes(&now, |p, stand| if p == push { next = Some(stand) });
        now = next.expect("a push that can be done");
    }
    assert!(room.done(&now));
}
