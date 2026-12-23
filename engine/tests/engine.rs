use fabric_engine_web::{Player, kit};

const DATA: &str = r##"{"name":"Test","style":"flat","background":"#ffffff","grid":{"size":5}}"##;

fn script(on_tap: &str) -> String {
    format!("fn start(p) {{ #{{ n: 0 }} }} fn draw(f) {{}} fn finished() {{ false }} fn describe(r, c) {{ `${{this.n}}` }} fn on_tap(r, c) {{ {on_tap} }}")
}

#[test]
fn every_areas_puzzle_has_one_solution_and_the_same_seed_gives_it_again() {
    for size in 5..=9 {
        for seed in 0..40 {
            let puzzle = kit::Areas::make(size, seed).unwrap();
            assert_eq!(kit::solutions(&puzzle.areas, 2), vec![puzzle.solution.clone()], "size {size}, seed {seed}");
            assert_eq!(kit::Areas::make(size, seed).unwrap(), puzzle);
        }
    }
}

#[test]
fn a_script_that_never_ends_is_stopped_and_changes_nothing() {
    let mut player = Player::new(DATA, &script("this.n = 5; loop {}"), "{}").unwrap();
    assert!(player.key("Enter").is_err());
    assert_eq!(player.describe().unwrap(), "Row 1, column 1. 0");
    assert!(!player.can_undo());
}

#[test]
fn a_script_cannot_grow_without_limit() {
    let mut player = Player::new(DATA, &script("let a = [1]; loop { a += a; }"), "{}").unwrap();
    assert!(player.key("Enter").is_err());
}

#[test]
fn a_handler_that_says_nothing_changed_is_not_a_step_to_undo() {
    let mut player = Player::new(DATA, &script("this.n = 5; false"), "{}").unwrap();
    assert_eq!(player.key("Enter").unwrap(), Some(false));
    assert!(!player.can_undo());
    assert_eq!(player.describe().unwrap(), "Row 1, column 1. 0");
}

#[test]
fn a_broken_game_says_what_is_wrong() {
    let fails = |data: &str, script: &str| Player::new(data, script, "{}").err().unwrap();
    assert!(fails(DATA, "fn start(p) {}").contains("draw"));
    assert!(fails(DATA, "fn (").contains("line 1"));
    assert!(fails(&DATA.replace("flat", "oil"), &script("true")).contains("oil"));
    assert!(fails(&DATA.replace(":5", ":0"), &script("true")).contains("grid"));
}
