/* ---- A map of levels ---- */
// `map` has places (from map_places), stars (of every level played), reached, and now (the level you're on). It may have
// title, each (what a level is called, such as Stage), names, first (the number of its first place, when a map has
// several pages), far (a button's words, for levels past the last), and far_color, far_says, back_says, and size.

fn map_first(map) { map.first ?? 1 }
fn map_open(map) { limit(map.reached - map_first(map) + 1, 0, map.places.len()) }
fn map_spots(map) {
    let all = [];
    let high = view_height();
    let first = map_first(map);
    let each = if map.each == () { "" } else { map.each + " " };
    for i in 0..map_open(map) {
        let n = first + i;
        let won = if n <= map.stars.len() { map.stars[n - 1] } else { 0 };
        all.push(#{ id: "stop" + n, x: map.places[i][0] - 0.07, y: map.places[i][1] - 0.07, w: 0.14, h: 0.14, label: each + n + if map.names == () { "" } else { ", " + map.names[i] } + if won > 0 { ", " + won + " of 3 stars" } else { "" } });
    }
    all.push(#{ id: "close", x: 0.04, y: high - 0.16, w: 0.43, h: 0.12, label: map.back_says ?? "Back" });
    if map.far != () && map.reached >= first + map.places.len() { all.push(#{ id: "far", x: 0.52, y: high - 0.16, w: 0.44, h: 0.12, label: map.far_says ?? map.far }); }
    all
}
// Which level a spot of the map is, or 0
fn map_choice(map, id) { let n = if id == "far" { map.reached } else if id.starts_with("stop") { parse_int(id.sub_string(4)) } else { 0 }; if n > map.reached { 0 } else { n } }

// The whole map, or only its path and buttons for a game that draws its own scenery first
fn draw_map_of(map) {
    text(map.title, 0.5, 0.08, fits(map.title, 0.9, 0.066), paint("light"));
    draw_map_stars(map, 0.34, 0.13);
    draw_map_path(map);
}
// How many of a page's stars were won
fn map_page_stars(map) { let first = map_first(map); map.stars.extract(min(first - 1, map.stars.len()), map.places.len()) }
fn draw_map_stars(map, x, y) { let got = 0; for s in map_page_stars(map) { got += s; } badge("star", paint("star"), got + " of " + map.places.len() * 3, x, y, 0.32); }
fn draw_map_path(map) {
    let first = map_first(map);
    level_map(#{ places: map.places, first: first, stars: map_page_stars(map), open: map_open(map), now: if map.now >= first + map.places.len() { -1 } else { map.now - first }, size: map.size ?? 0.13, path: paint("path"), paint: paint("button"), closed: paint("closed"), star: paint("star"), ink: paint("light") });
    for b in map_spots(map) { if b.id == "close" { draw_button(b, "Back"); } if b.id == "far" { draw_button(b, map.far, map.far_color ?? paint("good"), true); } }
}
// The button that opens it, at a place
fn draw_map_button(b) {
    rect(b.x, b.y, b.w, b.h, b.w * 0.33, paint("button"));
    let s = b.w / 0.12;
    tube([[b.x + 0.03 * s, b.y + 0.09 * s], [b.x + 0.065 * s, b.y + 0.07 * s], [b.x + 0.047 * s, b.y + 0.047 * s], [b.x + 0.09 * s, b.y + 0.03 * s]], 0.012 * s, paint("path"));
    for i in 0..2 { plain_oval(b.x + [0.017, 0.077][i] * s, b.y + [0.077, 0.017][i] * s, 0.026 * s, 0.026 * s, paint("star")); }
}
