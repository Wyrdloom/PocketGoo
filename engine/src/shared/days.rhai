/* ---- Something new each day, and a streak that forgives one missed day ---- */
// The state has `diary: new_diary()`. A day is a number from today(), and how it went is 2 for a day that went well and
// 1 for one that was played.

fn new_diary() { #{ days: [], streak: 0, best: 0 } }
// How a day went, or 0 for one that wasn't played
fn day_went(day) { for d in this.diary.days { if d[0] == day { return d[1]; } } 0 }
// Writes a day down, once. A single missed day before it doesn't end the streak, and two in a row do.
fn keep_day(day, went) {
    let days = this.diary.days;
    let last = if days.len() > 0 { days[days.len() - 1][0] } else { () };
    // (A clock that was set back never ends a streak)
    if this.day_went(day) > 0 || (last != () && day < last) { return false; }
    this.diary.streak = if last == () || day - last > 2 { 1 } else { this.diary.streak + 1 };
    this.diary.best = max(this.diary.best, this.diary.streak);
    this.diary.days.push([day, went]);
    if this.diary.days.len() > 40 { this.diary.days.remove(0); }
    true
}
// The streak as it is today: 0 once two days in a row were missed
fn streak_now() {
    let days = this.diary.days;
    if days.len() == 0 || today() - days[days.len() - 1][0] > 2 { 0 } else { this.diary.streak }
}
fn streak_words() { let n = this.streak_now(); n + if n == 1 { " day" } else { " days" } }
// The last seven days as goos in a row: glad with a star, happy with a check, or asleep for a day that was missed, with a
// heart when it was forgiven. Today's waits, awake, until it's played.
fn draw_week(x, y, w, color) {
    let now = today();
    let step = w / 7.0;
    let size = step * 0.8;
    for i in 0..7 {
        let day = now - 6 + i;
        let went = this.day_went(day);
        let left = x + i * step + (step - size) / 2.0;
        let mark = size * 0.44;
        if i == 6 { rect(x + i * step + 0.004, y - 0.012, step - 0.008, size * 1.62 + 0.012, 0.03, fade(paint("light"), 0.32)); }
        goo(#{ name: "day" + i, x: left, y: y, size: size, color: if went > 0 { color } else { paint("off") }, mood: if went == 2 { "joy" } else if went == 1 || i == 6 { "happy" } else { "asleep" }, clear: if went > 0 { 0.6 } else { 0.9 } });
        let sign_name = if went == 2 { "star" } else if went == 1 { "check" } else if i < 6 && this.day_went(day - 1) > 0 && (this.day_went(day + 1) > 0 || i == 5) { "heart" } else { "" };
        if sign_name != "" { plain_oval(left + size - mark * 0.86, y + size - mark * 0.86, mark, mark, paint("shade")); sign(sign_name, left + size - mark * 0.68, y + size - mark * 0.68, mark * 0.64, mark * 0.64, paint(if sign_name == "heart" { "bad" } else { "star" })); }
        text(if i == 6 { "Today" } else { date_of(day).weekday.sub_string(0, 3) }, x + (i + 0.5) * step, y + size * 1.38, min(step * 0.28, 0.036), paint("light"));
    }
}
// The streak and the last seven days on a card across the view, and the button for what's new today, for a first screen
fn draw_streak(y, color) {
    rect(0.04, y, 0.92, 0.325, 0.05, paint("shade"));
    text_left("Streak", 0.085, y + 0.05, 0.05, paint("light"));
    text(this.streak_words(), 0.42, y + 0.05, 0.056, paint("star"));
    text_right("Best " + this.diary.best, 0.915, y + 0.05, 0.044, paint("light"));
    this.draw_week(0.065, y + 0.11, 0.87, color);
}
fn draw_today(b, words, done) {
    rect(b.x, b.y, b.w, b.h, 0.05, paint("button"));
    sign(if done { "check" } else { "sun" }, b.x + 0.04, b.y + b.h / 2.0 - 0.0425, 0.085, 0.085, paint("star"));
    text(words, b.x + b.w * 0.56, b.y + b.h * 0.39, fits(words, b.w - 0.2, 0.06), paint("light"));
    text(date_of(today()).name, b.x + b.w * 0.56, b.y + b.h * 0.76, 0.038, paint("light"));
}

// For the page around a game with `one_a_day`: whether today's is done and its end is still up, and the way to today's from
// anywhere, which gives the spot to press there, or "" when it's open. A game with a first screen of its own has its own two
fn today_over() {
    let t = this.trek ?? this.tops;
    t != () && t.screen == "end" && (t.level ?? t.topic) == (if this.trek != () { 0 } else { -2 }) && t.day == today()
}
fn to_today() {
    this.talk = [];
    if this.trek != () { this.trek.screen = "map"; } else if this.tops != () { this.tops.screen = "home"; } else { this.screen = "home"; }
    "today"
}
