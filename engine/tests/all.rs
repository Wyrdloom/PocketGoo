//! Every test file here in one program. `cargo test` runs only this one, since a program for each of them takes far longer
//! to link than to run, and one after another. `cargo test --test goo_zoo` still runs one file by itself.

/// A file that isn't listed below would never run, and nobody would know.
#[test]
fn every_test_file_is_in_this_program() {
    let folder = concat!(env!("CARGO_MANIFEST_DIR"), "/tests");
    let mut there: Vec<String> = std::fs::read_dir(folder).unwrap().filter_map(|file| Some(file.unwrap().file_name().to_str()?.strip_suffix(".rs")?.to_string())).filter(|name| name != "all").collect();
    there.sort();
    let listed = |file: &str, before: &str, after: &str| -> Vec<String> { file.lines().filter_map(|line| Some(line.strip_prefix(before)?.strip_suffix(after)?.to_string())).collect() };
    let cargo = include_str!("../Cargo.toml").replace("name = \"all\"", "").replace("name = \"fabric_engine_web\"", "");
    assert_eq!(listed(include_str!("all.rs"), "mod ", ";"), there, "List every test file again with `npm run tests`");
    assert_eq!(listed(&cargo, "name = \"", "\""), there, "List every test file again with `npm run tests`");
}

// Written by tools/tests.mjs
#[path = "ahead.rs"]
mod ahead;
#[path = "aim.rs"]
mod aim;
#[path = "backgammon.rs"]
mod backgammon;
#[path = "belts.rs"]
mod belts;
#[path = "bridges.rs"]
mod bridges;
#[path = "cage_sums.rs"]
mod cage_sums;
#[path = "callers.rs"]
mod callers;
#[path = "checkers.rs"]
mod checkers;
#[path = "chess.rs"]
mod chess;
#[path = "close_enough.rs"]
mod close_enough;
#[path = "concepts.rs"]
mod concepts;
#[path = "copy_the_goo.rs"]
mod copy_the_goo;
#[path = "crates.rs"]
mod crates;
#[path = "crowd.rs"]
mod crowd;
#[path = "cubes.rs"]
mod cubes;
#[path = "daily_path.rs"]
mod daily_path;
#[path = "dark.rs"]
mod dark;
#[path = "deck_of_goos.rs"]
mod deck_of_goos;
#[path = "demos.rs"]
mod demos;
#[path = "domino_day.rs"]
mod domino_day;
#[path = "dominoes.rs"]
mod dominoes;
#[path = "doodle.rs"]
mod doodle;
#[path = "dots_and_fences.rs"]
mod dots_and_fences;
#[path = "drags.rs"]
mod drags;
#[path = "fence_me_in.rs"]
mod fence_me_in;
#[path = "fingers.rs"]
mod fingers;
#[path = "finish_the_picture.rs"]
mod finish_the_picture;
#[path = "five_a_day.rs"]
mod five_a_day;
#[path = "five_in_a_row.rs"]
mod five_in_a_row;
#[path = "five_letters.rs"]
mod five_letters;
#[path = "flip.rs"]
mod flip;
#[path = "flip_world.rs"]
mod flip_world;
#[path = "four_groups.rs"]
mod four_groups;
#[path = "four_in_a_line.rs"]
mod four_in_a_line;
#[path = "games.rs"]
mod games;
#[path = "goo_ages.rs"]
mod goo_ages;
#[path = "goo_airport.rs"]
mod goo_airport;
#[path = "goo_aquarium.rs"]
mod goo_aquarium;
#[path = "goo_band.rs"]
mod goo_band;
#[path = "goo_beat.rs"]
mod goo_beat;
#[path = "goo_bounce.rs"]
mod goo_bounce;
#[path = "goo_bowling.rs"]
mod goo_bowling;
#[path = "goo_cafe.rs"]
mod goo_cafe;
#[path = "goo_carve.rs"]
mod goo_carve;
#[path = "goo_castaway.rs"]
mod goo_castaway;
#[path = "goo_city.rs"]
mod goo_city;
#[path = "goo_colony.rs"]
mod goo_colony;
#[path = "goo_curling.rs"]
mod goo_curling;
#[path = "goo_detective.rs"]
mod goo_detective;
#[path = "goo_dice.rs"]
mod goo_dice;
#[path = "goo_doodle.rs"]
mod goo_doodle;
#[path = "goo_duel.rs"]
mod goo_duel;
#[path = "goo_dungeon.rs"]
mod goo_dungeon;
#[path = "goo_elevator.rs"]
mod goo_elevator;
#[path = "goo_explorers.rs"]
mod goo_explorers;
#[path = "goo_fishing.rs"]
mod goo_fishing;
#[path = "goo_fleet.rs"]
mod goo_fleet;
#[path = "goo_golf.rs"]
mod goo_golf;
#[path = "goo_grapple.rs"]
mod goo_grapple;
#[path = "goo_harvest.rs"]
mod goo_harvest;
#[path = "goo_heights.rs"]
mod goo_heights;
#[path = "goo_helpers.rs"]
mod goo_helpers;
#[path = "goo_hockey.rs"]
mod goo_hockey;
#[path = "goo_hoops.rs"]
mod goo_hoops;
#[path = "goo_hotel.rs"]
mod goo_hotel;
#[path = "goo_islands.rs"]
mod goo_islands;
#[path = "goo_keep.rs"]
mod goo_keep;
#[path = "goo_kingdom.rs"]
mod goo_kingdom;
#[path = "goo_lab.rs"]
mod goo_lab;
#[path = "goo_league.rs"]
mod goo_league;
#[path = "goo_lords.rs"]
mod goo_lords;
#[path = "goo_marble.rs"]
mod goo_marble;
#[path = "goo_mart.rs"]
mod goo_mart;
#[path = "goo_merge.rs"]
mod goo_merge;
#[path = "goo_mold.rs"]
mod goo_mold;
#[path = "goo_mystery_manor.rs"]
mod goo_mystery_manor;
#[path = "goo_of_the_day.rs"]
mod goo_of_the_day;
#[path = "goo_park.rs"]
mod goo_park;
#[path = "goo_pinball.rs"]
mod goo_pinball;
#[path = "goo_post.rs"]
mod goo_post;
#[path = "goo_pusher.rs"]
mod goo_pusher;
#[path = "goo_quest.rs"]
mod goo_quest;
#[path = "goo_racing.rs"]
mod goo_racing;
#[path = "goo_railways.rs"]
mod goo_railways;
#[path = "goo_realms.rs"]
mod goo_realms;
#[path = "goo_reef.rs"]
mod goo_reef;
#[path = "goo_shuffle.rs"]
mod goo_shuffle;
#[path = "goo_siege.rs"]
mod goo_siege;
#[path = "goo_speller.rs"]
mod goo_speller;
#[path = "goo_split.rs"]
mod goo_split;
#[path = "goo_spread.rs"]
mod goo_spread;
#[path = "goo_station.rs"]
mod goo_station;
#[path = "goo_studio.rs"]
mod goo_studio;
#[path = "goo_submarine.rs"]
mod goo_submarine;
#[path = "goo_tactics.rs"]
mod goo_tactics;
#[path = "goo_theater.rs"]
mod goo_theater;
#[path = "goo_trader.rs"]
mod goo_trader;
#[path = "goo_train.rs"]
mod goo_train;
#[path = "goo_tug.rs"]
mod goo_tug;
#[path = "goo_typist.rs"]
mod goo_typist;
#[path = "goo_valley.rs"]
mod goo_valley;
#[path = "goo_workshop.rs"]
mod goo_workshop;
#[path = "goo_zoo.rs"]
mod goo_zoo;
#[path = "guides.rs"]
mod guides;
#[path = "hexes.rs"]
mod hexes;
#[path = "higher_or_lower.rs"]
mod higher_or_lower;
#[path = "hints.rs"]
mod hints;
#[path = "hold_the_bridge.rs"]
mod hold_the_bridge;
#[path = "holds.rs"]
mod holds;
#[path = "kept_wins.rs"]
mod kept_wins;
#[path = "king_for_a_day.rs"]
mod king_for_a_day;
#[path = "kit.rs"]
mod kit;
#[path = "land.rs"]
mod land;
#[path = "last_card.rs"]
mod last_card;
#[path = "letters.rs"]
mod letters;
#[path = "levels.rs"]
mod levels;
#[path = "lighthouses.rs"]
mod lighthouses;
#[path = "locked_in.rs"]
mod locked_in;
#[path = "lost_in_the_goo_lands.rs"]
mod lost_in_the_goo_lands;
#[path = "mancala.rs"]
mod mancala;
#[path = "marble_run.rs"]
mod marble_run;
#[path = "mirror_light.rs"]
mod mirror_light;
#[path = "mirror_paint.rs"]
mod mirror_paint;
#[path = "mud_goo_racing.rs"]
mod mud_goo_racing;
#[path = "night_watch.rs"]
mod night_watch;
#[path = "notes.rs"]
mod notes;
#[path = "one_button_maze.rs"]
mod one_button_maze;
#[path = "paint_fight.rs"]
mod paint_fight;
#[path = "peaks.rs"]
mod peaks;
#[path = "physics.rs"]
mod physics;
#[path = "recipe.rs"]
mod recipe;
#[path = "rhyme_time.rs"]
mod rhyme_time;
#[path = "rivals.rs"]
mod rivals;
#[path = "roll.rs"]
mod roll;
#[path = "rule_breaker.rs"]
mod rule_breaker;
#[path = "rules.rs"]
mod rules;
#[path = "sea.rs"]
mod sea;
#[path = "search.rs"]
mod search;
#[path = "shade.rs"]
mod shade;
#[path = "shadow_goo.rs"]
mod shadow_goo;
#[path = "shared.rs"]
mod shared;
#[path = "show.rs"]
mod show;
#[path = "sideways.rs"]
mod sideways;
#[path = "small_helps.rs"]
mod small_helps;
#[path = "sneaky_goo.rs"]
mod sneaky_goo;
#[path = "soft.rs"]
mod soft;
#[path = "spider.rs"]
mod spider;
#[path = "squares.rs"]
mod squares;
#[path = "sticky_climb.rs"]
mod sticky_climb;
#[path = "sum_squares.rs"]
mod sum_squares;
#[path = "targets.rs"]
mod targets;
#[path = "tidy_up.rs"]
mod tidy_up;
#[path = "time_twin.rs"]
mod time_twin;
#[path = "timeline.rs"]
mod timeline;
#[path = "tiny_quest.rs"]
mod tiny_quest;
#[path = "todays.rs"]
mod todays;
#[path = "toys.rs"]
mod toys;
#[path = "track.rs"]
mod track;
#[path = "true_or_goo.rs"]
mod true_or_goo;
#[path = "tumble.rs"]
mod tumble;
#[path = "twists.rs"]
mod twists;
#[path = "two_goos.rs"]
mod two_goos;
#[path = "vessel.rs"]
mod vessel;
#[path = "watched.rs"]
mod watched;
#[path = "what_changed.rs"]
mod what_changed;
#[path = "where_is_it.rs"]
mod where_is_it;
#[path = "word_search.rs"]
mod word_search;
