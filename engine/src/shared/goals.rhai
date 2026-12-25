/* ---- The top of a game that goes on: what to do next, a row of stars, and the time of day ---- */

// What to do next, across the view. `goal` has what it says and `n`, how much of it there is to do, or 0 for words without a
// bar. `now` is how much is done, and `step` which goal it is, so a new one pops. `picture` is a sign
fn draw_goal_card(goal, now, step, y, picture) { draw_goal_card(goal, now, step, y, picture, 0.0); }
// So far to the right, or to the left when it's less than 0, as on a screen that's wider than the view
fn draw_goal_card(goal, now, step, y, picture, x) {
    let pop = changed("goal", step) * 0.012;
    rect(x + 0.03 - pop, y - pop, 0.94 + pop * 2.0, 0.082 + pop * 2.0, 0.03, paint("panel"));
    let n = goal.n ?? 1; now = limit(now, 0, n);
    if n > 0 { rect(x + 0.03, y + 0.072, 0.94 * limit(now * 1.0 / n, 0.03, 1.0), 0.01, 0.005, paint("good")); }
    sign(picture, x + 0.042, y + 0.012, 0.056, 0.056, paint("gold"));
    let count = if n > 1 { "" + now + "/" + n } else { "" };
    text_left(goal.says, x + 0.112, y + 0.039, fits(goal.says, 0.84 - if count == "" { 0.0 } else { 0.045 + count.len() * 0.021 }, 0.043), paint("ink"));
    if count != "" { text_right(count, x + 0.955, y + 0.039, 0.04, paint("good")); }
}
// `got` of `all` stars in a row, from the middle of the first, so far apart. One that's just been won grows in
fn draw_rank(got, all, x, y, step) {
    for i in 0..all { let size = step * if i < got { grow("star" + i) } else { 1.0 }; sign("star", x + i * step - size / 2.0, y - size / 2.0, size, size, if i < got { paint("star") } else { "#ffffff38" }); }
}
// 6.5 hours as 06:30, in steps of ten minutes
fn hour_words(hours) { let h = hours.to_int(); (if h < 10 { "0" } else { "" }) + h + ":" + ((hours - h) * 6.0).to_int() + "0" }
