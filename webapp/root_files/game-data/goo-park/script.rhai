// Goo Park: build coasters and slides from pieces of goo track, ride them, and look after the park around them.
// The park is 48 squares wide and 8 deep, with the gate at the front (z = 8). Behind it, from z = -12 to 0, are three lots
// for coasters, each 16 wide. Everything built is in `places`, coasters too. A coaster's track is only words in its `code`,
// one letter a piece; the engine keeps the track itself (`track`), laid again from the code whenever it's needed.

/* ---- The start ---- */

fn start(puzzle) {
    let park = #{
        day: 1, t: 9.0, coins: setting("coins"), star: 0, goal: 0, earned: 0, avg: 0.0, mood: 60.0, all: 0, rode: 0, ids: 1,
        places: [], folk: [], crew: [], mess: [], rows: first_rows(), lots: [0, 0, 0], missed: #{ food: 0, drink: 0, rest: 0, ride: 0 },
        sheet: "", pick: 0, lot: 1, tool: "", cur: [24, 3], keys: false, cx: 24.0, cz: 1.0, aim: (), far: false, from: (), laying: false,
        edit: (), trip: (), end: (), note: "", note_time: 0.0, time: 0.0, tick: 0.0, next_goo: 1.0, fast: false, away: (), thought: (),
        counts: #{}, rides: [], busy: [], rests: [], still: [], pretty: [], talk: [], said: 0, quiet: 0.0, told: [], stick: (), pull: [0.0, 0.0], last_seen: (), began: false, invited: 0,
        caller: (), met: [], owed: [], call_in: 40.0, last_call: -1
    };
    // A few things that were growing here already
    for at in [["tree", 19, 3], ["tree", 28, 2], ["tree", 17, 6], ["tree", 30, 5], ["flowers", 22, 5], ["flowers", 25, 5], ["flowers", 22, 2], ["flowers", 25, 2]] { let p = park.new_place(at[0], at[1], at[2], 0); p.made = -9.0; park.places.push(p); }
    park.find_doors();
    park
}
// The way in from the gate, and a street along the lot
fn first_rows() {
    let rows = ["xxxxxxxxxxxxxxxxxx............xxxxxxxxxxxxxxxxxx"];
    for i in 0..7 { rows.push("xxxxxxxxxxxxxxxxxxxxxxx..xxxxxxxxxxxxxxxxxxxxxxx"); }
    rows
}
fn theme() { #{ button: "button", panel: "panel", ink: "ink", star: "gold", shade: "shade" } }
fn tau() { 6.2831853 }
fn soft(t) { t * t * (3.0 - 2.0 * t) }
fn between(a, b, t) { a + (b - a) * t }

/* ---- Money and words ---- */

fn spend(coins) {
    if this.coins < coins { sound("no"); this.say_so("You need " + short(coins - this.coins) + if coins - this.coins == 1 { " more coin" } else { " more coins" }); return false; }
    this.coins -= coins;
    true
}
fn say_so(words) { this.note = words; this.note_time = 3.4; }
fn pay(p, coins) {
    this.coins += coins;
    this.earned += coins;
    this.places[p].got += coins;
    if this.edit != () || this.trip != () { return; }
    let at = this.top_of(this.places[p]);
    if at != () && at.x > 0.05 && at.x < 0.95 && at.y > 0.25 && at.y < 1.4 { rise("+" + coins, at.x, at.y, 0.038, "gold"); }
}
fn cost_of(k) {
    let one = content(k).cost;
    if k == "path" { return one; }
    let n = this.counts[k] ?? 0;
    if content(k).sort == "ride" || content(k).sort == "shop" { ((one * (1.0 + n * 0.25)) / 5.0).round().to_int() * 5 } else { one + n / 3 }
}

/* ---- Earning while away ---- */
// `away` is what's shown until it's taken

fn away_pay(seconds) { if this.avg < 1.0 { 0 } else { (this.avg * seconds / 3600.0 * setting("away_days_an_hour")).to_int() } }
fn welcome_back() {
    let gone = this.time_away(24 * 3600);
    if gone < 60.0 { return; }
    let coins = this.away_pay(gone);
    if coins < 1 { return; }
    if gone < 600.0 { this.coins += coins; this.say_so("+" + counted(coins, "coin") + " while you were away"); return; }
    // (Going away again before taking it adds to it, but never past a whole day)
    if this.away != () { gone = min(gone + this.away.gone, 86400.0); coins = max(this.away_pay(gone), this.away.coins); }
    this.away = #{ gone: gone, coins: coins };
}
fn how_long(seconds) {
    let hours = (seconds / 3600.0).to_int();
    if hours >= 24 { return "a whole day"; }
    if hours >= 1 { return "" + hours + if hours == 1 { " hour" } else { " hours" }; }
    counted((seconds / 60.0).to_int(), "minute")
}

/* ---- Laying track ---- */
// All in the lot's own measure: X from 0 to 16, and Z from -12 at the back to 0 at the street. A place on the way has a
// heading `a` (0 is to the right, and a quarter turn more is toward the player) and a slope `b`, in radians.

fn front() { -1.6 }
fn start_pose(k) { if k == "slide" { #{ x: 3.0, y: 4.7, z: -3.0, a: -1.5707963, b: 0.0 } } else { #{ x: 6.2, y: 0.5, z: front(), a: 0.0, b: 0.0 } } }
// Where the join leads back to: the station's other end, or the pool
fn goal_pose(k) { if k == "slide" { #{ x: 10.0, y: 0.42, z: -2.2, a: 1.5707963 } } else { #{ x: 2.6, y: 0.5, z: front(), a: 0.0 } } }
// Where the front car stands in the station
fn stands(k) { if k == "slide" { 0.1 } else { 3.3 } }

// One piece from a place on the way: its points (each with which way is up), and where it ends. `before` and `after` are
// the pieces beside it, so bends that go on stay tipped over.
fn piece(at, k, before, after) {
    let pts = [];
    let x = at.x; let y = at.y; let z = at.z; let a = at.a; let b = at.b;
    switch k {
        "o" => {
            // A loop, tighter at its top, that steps aside so it doesn't run into itself
            let ca = cos(a); let sa = sin(a);
            let f = 0.0; let up = 0.0;
            for i in 1..=20 {
                let q = (i - 0.5) / 20.0 * tau();
                let wide = 1.0 + 0.75 * cos(q / 2.0) * cos(q / 2.0);
                f += wide * cos(q) * tau() / 20.0;
                up += wide * sin(q) * tau() / 20.0;
                let e = i / 20.0 * tau();
                let side = 1.0 * soft(i / 20.0);
                pts.push([x + ca * f - sa * side, y + up, z + sa * f + ca * side, -ca * sin(e), cos(e), -sa * sin(e)]);
            }
            let last = pts[19];
            return #{ pts: pts, at: #{ x: last[0], y: y, z: last[2], a: a, b: 0.0 } };
        }
        "x" => {
            let ca = cos(a); let sa = sin(a);
            for i in 1..=16 {
                let t = i / 16.0;
                let q = soft(t) * tau();
                let side = 0.6 * sin(q);
                pts.push([x + ca * 4.0 * t - sa * side, y + 0.6 * (1.0 - cos(q)), z + sa * 4.0 * t + ca * side, sa * sin(q), cos(q), -ca * sin(q)]);
            }
            return #{ pts: pts, at: #{ x: x + ca * 4.0, y: y, z: z + sa * 4.0, a: a, b: 0.0 } };
        }
        "b" | "w" => {
            // Two humps, or a dip through a bowl of goo
            let long = if k == "b" { 5.0 } else { 4.4 };
            let n = if k == "b" { 14 } else { 8 };
            for i in 1..=n {
                let t = i * 1.0 / n;
                let up = if k == "b" { 0.34 * (1.0 - cos(tau() * 2.0 * t)) } else { -0.1 * (1.0 - cos(tau() * t)) };
                pts.push([x + cos(a) * long * t, y + up, z + sin(a) * long * t, 0.0, 1.0, 0.0]);
            }
            return #{ pts: pts, at: #{ x: x + cos(a) * long, y: y, z: z + sin(a) * long, a: a, b: 0.0 } };
        }
        _ => {}
    }
    let to = switch k { "s" => 0.0, "u" => 0.7, "d" => if b < -0.6 { -1.1 } else { -0.7 }, _ => b };
    let turn = switch k { "r" => 0.7853982, "l" => -0.7853982, _ => 0.0 };
    let bends = abs(to - b);
    let long = if turn != 0.0 { 1.55 } else if k == "f" { 2.4 } else if bends < 0.01 { 2.0 } else { 1.2 + 0.8 * bends / 0.7 };
    let n = if turn != 0.0 || bends > 0.01 { 6 } else { 2 };
    let own = if turn > 0.0 { 0.55 } else { -0.55 };
    let tip0 = if before == k { own } else { 0.0 };
    let tip1 = if after == k { own } else { 0.0 };
    for i in 1..=n {
        let m = (i - 0.5) / n;
        let sb = between(b, to, soft(m));
        let sa = a + turn * m;
        x += cos(sa) * cos(sb) * long / n; y += sin(sb) * long / n; z += sin(sa) * cos(sb) * long / n;
        let t = i * 1.0 / n;
        let nb = between(b, to, soft(t));
        let na = a + turn * t;
        let tip = if turn == 0.0 { 0.0 } else if t < 0.5 { between(tip0, own, soft(t * 2.0)) } else { between(own, tip1, soft(t * 2.0 - 1.0)) };
        let ct = cos(tip); let st = sin(tip);
        pts.push([x, y, z, -cos(na) * sin(nb) * ct - sin(na) * st, cos(nb) * ct, -sin(na) * sin(nb) * ct + cos(na) * st]);
    }
    #{ pts: pts, at: #{ x: x, y: y, z: z, a: a + turn, b: to } }
}

// Goo stretched from the end of the track back to the start, one of several ways (a letter, from A)
fn ways(k) {
    if k == "slide" { return [(), [7.0, -10.4, 1.0, 0.0], [7.0, -10.4, 2.4, 0.0], [7.0, -8.6, 1.0, 0.0], [7.0, -8.6, 2.4, 0.0], [7.0, -6.6, 1.0, 0.0], [7.0, -6.6, 2.4, 0.0], [13.6, -7.0, 0.9, 1.5708], [13.6, -7.0, 2.4, 1.5708], [10.0, -6.5, 0.9, 1.5708], [10.0, -6.5, 2.0, 1.5708], [6.5, -7.5, 0.9, 1.5708], [6.5, -7.5, 2.2, 1.5708]]; }
    let half = 3.14159; let near = 1.5708;
    [(), [7.0, -10.6, 0.9, half], [7.0, -10.6, 2.8, half], [7.0, -9.0, 0.9, half], [7.0, -9.0, 2.8, half], [6.0, -7.2, 0.9, half], [6.0, -7.2, 2.8, half], [6.0, -5.2, 1.0, half], [1.5, -6.0, 1.0, near], [1.5, -6.0, 3.0, near], [2.5, -4.6, 0.9, near], [7.0, -10.6, 4.8, half], [6.0, -7.8, 4.8, half], [6.0, -6.0, 6.0, half], [1.5, -7.5, 5.0, near]]
}
fn stretch(p, q, dp, dq) {
    let far = distance(p[0], p[2], q[0], q[2]) + abs(p[1] - q[1]) * 0.5;
    let n = max((far * 1.4).to_int(), 5);
    let pts = [];
    for i in 1..=n {
        let t = i * 1.0 / n;
        let t2 = t * t; let t3 = t2 * t;
        let h1 = 2.0 * t3 - 3.0 * t2 + 1.0; let h2 = (t3 - 2.0 * t2 + t) * far; let h3 = 3.0 * t2 - 2.0 * t3; let h4 = (t3 - t2) * far;
        pts.push([h1 * p[0] + h2 * dp[0] + h3 * q[0] + h4 * dq[0], max(h1 * p[1] + h2 * dp[1] + h3 * q[1] + h4 * dq[1], 0.38), h1 * p[2] + h2 * dp[2] + h3 * q[2] + h4 * dq[2], 0.0, 1.0, 0.0]);
    }
    pts
}
fn join_points(k, at, which) {
    let to = goal_pose(k);
    let p = [at.x, at.y, at.z];
    let dp = [cos(at.a) * cos(at.b), sin(at.b), sin(at.a) * cos(at.b)];
    let q = [to.x, to.y, to.z];
    let dq = [cos(to.a), 0.0, sin(to.a)];
    let via = ways(k)[which];
    if via == () { return stretch(p, q, dp, dq); }
    let mid = [via[0], via[2], via[1]];
    let dm = [cos(via[3]), 0.0, sin(via[3])];
    let pts = stretch(p, mid, dp, dm);
    pts.append(stretch(mid, q, dm, dq));
    pts
}

// The whole way: its points, where it ends, and each piece's stretch of it
fn shape_of(k, code) {
    let at = start_pose(k);
    let pts = [];
    if k == "coaster" { for x in [2.6, 4.4, 6.2] { pts.push([x, 0.5, front(), 0.0, 1.0, 0.0]); } } else { for z in [-1.8, -3.0] { pts.push([at.x, at.y, z, 0.0, 1.0, 0.0]); } }
    let far = if k == "coaster" { 3.6 } else { 1.2 };
    let marks = [];
    let all = code.split("");
    all.retain(|c| c != "");
    for i in 0..all.len() {
        let c = all[i];
        let from = far;
        let begin = at;
        let last = pts[pts.len() - 1];
        let made = if c >= "A" && c <= "Z" { #{ pts: join_points(k, at, "ABCDEFGHIJKLMNOP".index_of(c)), at: at } } else { piece(at, c, if i > 0 { all[i - 1] } else { "" }, if i + 1 < all.len() { all[i + 1] } else { "" }) };
        for p in made.pts {
            let dx = p[0] - last[0]; let dy = p[1] - last[1]; let dz = p[2] - last[2];
            far += sqrt(dx * dx + dy * dy + dz * dz);
            last = p;
        }
        pts.append(made.pts);
        at = made.at;
        marks.push([c, from, far, begin.x, begin.y, begin.z, begin.a, begin.b]);
    }
    #{ pts: pts, at: at, marks: marks }
}
fn way_name(k, code) { k + " " + code }
// Lays a way, unless the engine has it, and gives its name
fn lay(k, code) {
    let name = way_name(k, code);
    if track(name) {
        for p in shape_of(k, code).pts { track_point(p[0], p[1], p[2], p[3], p[4], p[5]); }
        end_track();
    }
    name
}
fn joined(code) { code != "" && code[-1] >= 'A' && code[-1] <= 'Z' }

fn outside(x, z) { x < 0.7 || x > 15.3 || z < -11.3 || z > -0.75 }
fn in_station(k, x, y, z) { if k == "coaster" { x > 2.0 && x < 6.15 && z > -2.7 && y < 2.75 } else { (x > 1.9 && x < 4.1 && z > -2.8) || (x > 8.6 && x < 11.4 && z > -3.0 && y < 1.1) } }

// Why a piece can't go next, or nothing when it can
fn why_not(k, code, at, long, name, c, star) {
    let about = content("track")[c];
    if about.star > star { return "star"; }
    if k == "slide" && (c == "o" || c == "x") { return "slide"; }
    if ["o", "x", "b", "w"].contains(c) && abs(at.b) > 0.01 {
        let level = piece(at, "s", "", "");
        let first = why_not(k, code, at, long, name, "s", star);
        if first != "" { return first; }
        at = level.at;
    }
    let made = piece(at, c, "", "");
    let top = content("tall")[min(star, 5)];
    let end = made.at;
    let level = abs(end.b);
    let more = (1.2 + 0.8 * level / 0.7) * sin(level / 2.0);
    if end.b < -0.01 && end.y - more < 0.4 { return "low"; }
    if end.y + (if end.b > 0.01 { more } else { 0.0 }) > top && end.y > at.y { return "high"; }
    for i in 0..made.pts.len() {
        // (Every other point is enough to tell)
        if i % 2 == 0 && i + 1 < made.pts.len() { continue; }
        let p = made.pts[i];
        if outside(p[0], p[2]) { return "edge"; }
        if p[1] < 0.28 { return "low"; }
        if in_station(k, p[0], p[1], p[2]) { return "bump"; }
        if long > 3.0 && track_close(name, p[0], p[1], p[2], 0.0, long - 2.3) < 0.78 { return "bump"; }
    }
    ""
}
fn reason(why) { switch why { "edge" => "That goes past the fence", "low" => "That goes into the ground", "high" => "That's as high as it can go for now", "bump" => "Something is in the way there", "star" => "Opens with a later star", "slide" => "That's only for coasters", _ => "" } }

// The best of the ways to join: it bumps into nothing if it can, and has no sharp corners
fn best_join(k, code) {
    let name = lay(k, code);
    let long = track_long(name);
    let at = shape_of(k, code).at;
    let best = [100000.0, 0];
    let to = goal_pose(k);
    for w in 0..ways(k).len() {
        let pts = join_points(k, at, w);
        let bad = pts.len() * 0.25;
        let last = [at.x, at.y, at.z];
        let way = [cos(at.a) * cos(at.b), sin(at.b), sin(at.a) * cos(at.b)];
        for i in 0..pts.len() {
            let p = pts[i];
            let dx = p[0] - last[0]; let dy = p[1] - last[1]; let dz = p[2] - last[2];
            let step = max(sqrt(dx * dx + dy * dy + dz * dz), 0.001);
            dx /= step; dy /= step; dz /= step;
            let straight = dx * way[0] + dy * way[1] + dz * way[2];
            if straight < 0.86 { bad += (0.86 - straight) * 30.0; }
            if abs(dy) > 0.8 { bad += 2.0; }
            if outside(p[0], p[2]) { bad += 7.0; }
            if i % 2 == 1 && distance(p[0], p[2], to.x, to.z) > 1.3 {
                if in_station(k, p[0], p[1], p[2]) { bad += 12.0; }
                if track_close(name, p[0], p[1], p[2], 0.0, long - 1.6) < 0.7 { bad += 12.0; }
            }
            last = p; way = [dx, dy, dz];
        }
        if bad < best[0] { best = [bad, w]; }
    }
    "ABCDEFGHIJKLMNOP".sub_string(best[1], 1)
}

/* ---- How fast it goes ---- */
// The first climb pulls the car. From its top on, a car has only the speed it fell for, less what rubbing takes, and what
// a boost adds. `fast` has the speed at every half square, and the ride is as thrilling as what happens on the way.

fn pulls() { 6.0 }
fn run_of(k, code) {
    let name = lay(k, code);
    let marks = shape_of(k, code).marks;
    let long = track_long(name);
    let v2 = if k == "slide" { 5.0 } else { 4.0 };
    let pulled = k == "coaster";
    let climbed = false;
    let fast = [];
    let run = #{ stop: -1.0, top: 0.0, tall: 0.0, drop: 0.0, air: 0.0, flips: 0, time: 0.0, long: long, thrill: 0.0, scare: 0.0, rough: false, fast: [], pulled: 0.0 };
    let high = 0.0; let press = 0.0; let hard = 0.0;
    let here = track_at(name, 0.0);
    let n = (long / 0.5).to_int();
    let m = 0;
    for i in 0..=n {
        let d = i * 0.5;
        let next = track_at(name, min(d + 0.5, long));
        while m + 1 < marks.len() && d >= marks[m][2] { m += 1; }
        let c = if marks.len() > 0 && d >= marks[m][1] { marks[m][0] } else { "" };
        let back = c >= "A" && c <= "Z";
        if pulled {
            if here.ahead[1] > 0.05 { climbed = true; }
            v2 = 4.4;
            run.pulled = d;
            if climbed && here.ahead[1] < 0.03 { pulled = false; }
            if back { pulled = false; }
        }
        if !pulled {
            v2 -= (next.y - here.y) * 2.0 * pulls() + 0.5 * (0.2 + 0.011 * v2);
            if c == "f" { v2 = max(v2 + 6.5, 9.0); }
            if c == "w" { v2 *= 0.94; }
            // (The goo that joins it pulls the car along, and slows it down for the station)
            if back { v2 = min(max(v2, 4.0), 5.0 + (long - d) * 9.0); }
            if v2 < 0.3 { run.stop = d; run.fast = fast; return run; }
        }
        let v = sqrt(v2);
        fast.push((v * 100.0).round() / 100.0);
        let time = 0.5 / v;
        run.time += time;
        if d > 2.0 {
            let pushed = 0.0;
            for j in 0..3 { pushed += (next.ahead[j] - here.ahead[j]) * here.up[j]; }
            let felt = pushed * 2.0 * v2 / pulls() + here.up[1];
            if felt < 0.25 && here.up[1] > 0.4 { run.air += time; }
            if felt > 4.6 { hard += time; }
            run.top = max(run.top, v);
            run.tall = max(run.tall, here.y);
            if here.y > high || here.ahead[1] > 0.1 { high = here.y; } else { run.drop = max(run.drop, high - here.y); }
        }
        here = next;
    }
    run.fast = fast;
    let kinds = [];
    let fun = 0.0;
    for mark in marks {
        if mark[0] == "o" || mark[0] == "x" { run.flips += 1; }
        if mark[0] == "w" || mark[0] == "b" { fun += 0.7; }
        if !kinds.contains(mark[0]) { kinds.push(mark[0]); }
    }
    let quick = max(run.top - 3.5, 0.0);
    let wild = run.drop * 0.5 + quick * 0.42 + min(run.air, 3.0) * 1.0 + min(run.flips, 4) * 1.1;
    run.rough = hard > 0.5;
    let much = wild + fun + max(kinds.len() - 3, 0) * 0.35 + min(run.time, 40.0) * 0.045;
    if run.rough { much *= 0.75; }
    run.thrill = tenths(10.0 * (1.0 - exp(-much / 7.3)));
    run.scare = tenths(10.0 * (1.0 - exp(-(wild + if run.rough { 1.5 } else { 0.0 }) / 5.6)));
    run
}
fn tenths(n) { (n * 10.0).round() / 10.0 }
fn speed_at(fast, d) {
    let i = limit(d / 0.5, 0.0, fast.len() - 1.001);
    let n = i.to_int();
    if n + 1 >= fast.len() { return max(fast[fast.len() - 1], 0.6); }
    max(between(fast[n], fast[n + 1], i - n), 0.6)
}

/* ---- Places ---- */

fn sort_of(k) { content(k).sort }
fn at_place(id) { this.places.place_of("id", id) }
fn is_track(k) { k == "coaster" || k == "slide" }
// Whether goos can use it now
fn is_open(p) { p.door != () && p.st != "broken" && p.st != "mend" && (!is_track(p.k) || (p.open && this.edit == ())) }
fn what_at(x, z) {
    for i in 0..this.places.len() { let p = this.places[i]; if x >= p.x && x < p.x + p.w && z >= p.z && z < p.z + p.d { return i; } }
    -1
}
fn lot_open(n) { this.star >= [4, 0, 2][n] }
fn lot_star(n) { [4, 0, 2][n] }
fn in_park(x, z) { z >= 0 && z < 8 && x >= 0 && x < 48 && this.lot_open(x / 16) }
fn is_path(x, z) { z >= 0 && z < 8 && x >= 0 && x < 48 && this.rows[z][x] == '.' }

fn new_place(k, x, z, paid) {
    let about = content(k);
    this.ids += 1;
    let p = #{ id: this.ids, k: k, x: x, z: z, w: about.w ?? 6, d: about.d ?? 12, paid: paid, door: (), look: [0, 1], q: [], on: [], st: "wait", wait: 0.0, runs: 0, got: 0, served: 0, all: 0, made: this.time };
    if is_track(k) { p.code = ""; p.open = false; p.name = random(content("names").len()); p.paint = random(5); p.cars = 1; p.far = 0.0; p.run = (); }
    p
}
// What's looked at over and over, listed once after each change: which places are rides, are for something, or are seats,
// what only stands there (its model, x, z, turn, made, id, kind), and how pretty it is around each square, from 0 to 9
fn list_places() {
    this.rides = []; this.busy = []; this.rests = []; this.still = []; this.counts = #{};
    let near = [];
    near.pad(8 * 48, 0);
    for i in 0..this.places.len() {
        let p = this.places[i];
        let sort = sort_of(p.k);
        this.counts[p.k] = (this.counts[p.k] ?? 0) + 1;
        if sort == "ride" { this.rides.push(i); }
        if sort == "ride" || sort == "shop" { this.busy.push(i); continue; }
        if sort == "rest" { this.rests.push(i); }
        this.still.push([if p.k == "tree" { "" } else { "thing " + p.k }, p.x + 0.5, p.z + 0.5, if sort == "rest" { facing(p.look) } else { 0 }, p.made, p.id, p.k]);
        let much = switch p.k { "flowers" | "tree" => 1, "fountain" => 3, _ => 0 };
        if much > 0 { for z in max(p.z - 1, 0)..min(p.z + 2, 8) { for x in max(p.x - 1, 0)..min(p.x + 2, 48) { near[z * 48 + x] = min(near[z * 48 + x] + much, 9); } } }
    }
    this.pretty = [];
    for z in 0..8 { let row = ""; for x in 0..48 { row += near[z * 48 + x]; } this.pretty.push(row); }
}
fn facing(look) { if look[0] != 0 { look[0] * 90 } else if look[1] < 0 { 180 } else { 0 } }
// Where each place is entered from: a path beside it that leads to the gate
fn find_doors() {
    for i in 0..this.places.len() {
        let p = this.places[i];
        let best = ();
        let look = [0, 1];
        if is_track(p.k) {
            // (On the street along the lots, in front of the station)
            let x = p.x + 4;
            if this.is_path(x, 0) && route(this.rows, [0, x], [7, 24]).len() > 0 { best = [x + 0.5, 0.5]; look = [0, 1]; }
        } else {
            let all = [];
            for j in 0..p.w { all.push([p.x + j, p.z + p.d, 0, 1]); }
            for j in 0..p.d { all.push([p.x + p.w, p.z + j, 1, 0]); all.push([p.x - 1, p.z + j, -1, 0]); }
            for j in 0..p.w { all.push([p.x + j, p.z - 1, 0, -1]); }
            for s in all { if this.is_path(s[0], s[1]) && route(this.rows, [s[1], s[0]], [7, 24]).len() > 0 { best = [s[0] + 0.5, s[1] + 0.5]; look = [s[2], s[3]]; break; } }
        }
        this.places[i].door = best;
        this.places[i].look = look;
    }
    this.list_places();
}
fn can_place(k, x, z) {
    let about = content(k);
    for i in 0..about.w { for j in 0..about.d {
        if !this.in_park(x + i, z + j) { return "That's past the fence"; }
        if this.rows[z + j][x + i] == '.' { return "There's a path there"; }
        if this.what_at(x + i, z + j) >= 0 { return "Something is there already"; }
    } }
    ""
}
// A wide thing goes around the square that's tapped
fn corner(k, x, z) { let about = content(k); [limit(x - (about.w - 1) / 2, 0, 48 - about.w), limit(z - (about.d - 1) / 2, 0, 8 - about.d)] }

fn use_tool(x, z) {
    let k = this.tool;
    if k == "remove" { this.remove_at(x, z); return; }
    if k == "path" {
        if this.is_path(x, z) { return; }
        let why = this.can_place(k, x, z);
        if why != "" { sound("no"); this.say_so(why); return; }
        if !this.spend(content(k).cost) { return; }
        this.rows[z][x] = '.';
        sound("tap");
        this.find_doors();
        return;
    }
    let at = corner(k, x, z);
    let why = this.can_place(k, at[0], at[1]);
    if why != "" { sound("no"); this.say_so(why); return; }
    let cost = this.cost_of(k);
    if !this.spend(cost) { return; }
    let p = this.new_place(k, at[0], at[1], cost);
    this.places.push(p);
    this.find_doors();
    sound("build");
    let last = this.places[this.places.len() - 1];
    if last.door == () && sort_of(k) != "deco" { this.say_so("It needs a path beside it"); }
    let seen = this.top_of(last);
    if seen != () { burst(seen.x, seen.y, "gold", 12); }
}
fn remove_at(x, z) {
    let i = this.what_at(x, z);
    if i >= 0 { this.remove_place(i); return; }
    if !this.is_path(x, z) { return; }
    // (The way in from the gate stays, so nobody is ever shut in)
    if (x == 23 || x == 24) || (z == 0 && first_rows()[0][x] == '.') { sound("no"); this.say_so("The way in stays"); return; }
    this.rows[z][x] = 'x';
    this.coins += content("path").cost;
    sound("off");
    this.find_doors();
}
fn remove_place(i) {
    let p = this.places[i];
    this.send_off(i, true);
    this.coins += p.paid;
    if is_track(p.k) { this.lots[(p.x / 16)] = 0; }
    this.places.remove(i);
    this.find_doors();
    this.say_so("+" + counted(p.paid, "coin") + " back");
    sound("off");
    if this.pick == p.id { this.pick = 0; }
}
// Everyone waiting for it, or on it too, does something else
fn send_off(i, all) {
    let p = this.places[i];
    let who = p.q;
    if all { who += p.on; this.places[i].on = []; }
    this.places[i].q = [];
    for id in who { let f = this.folk.place_of("id", id); if f >= 0 { this.let_out(f, p); } }
}
fn let_out(f, p) {
    this.folk[f].st = "idle"; this.folk[f].firm = false; this.folk[f].at = 0;
    if p.door != () { this.folk[f].x = p.door[0] + (random() - 0.5) * 0.5; this.folk[f].z = p.door[1] + (random() - 0.5) * 0.5; }
}

/* ---- Visitors ---- */

fn new_goo() {
    this.ids += 1;
    let n = random(1000);
    this.all += 1;
    #{ id: this.ids, look: n, x: 23.5 + random(), z: 7.7, to: (), pace: 0.85 + random() * 0.35, size: 0.3, thin: true, firm: false, near: 0.3, turn: 180.0, st: "idle", t: 0.0, at: 0, seat: 0, brave: 2.0 + random() * 7.5, c: 62.0, hungry: random() * 0.6, thirsty: random() * 0.5, tired: 0.0, left: 5 + random(5), been: [], wish: "", wish_t: 0.0, wr: "" }
}
// How many would like to be here
fn draws() {
    let much = 3.0;
    let shops = [];
    let pretty = 0;
    for p in this.places {
        let about = content(p.k);
        if about.sort == "ride" { if this.is_open(p) { much += 1.8 + 0.75 * thrill_of(p); } }
        else if about.sort == "shop" { if !shops.contains(p.k) { shops.push(p.k); much += 1.0; } }
        else { pretty += if p.k == "fountain" { 5 } else { 1 }; }
    }
    much += min(pretty, 40) * 0.12;
    much * (0.45 + this.mood / 110.0)
}
// How much better a flat ride or a shop was made, from 0 to 3 (parks saved before this have none)
fn better_of(p) { p.lv ?? 0 }
fn can_be_better(p) { let s = content(p.k).sort; !is_track(p.k) && (s == "ride" || s == "shop") }
fn better_cost(p) { let lv = better_of(p); if lv > 2 { 0 } else { (content(p.k).cost * [2, 5, 10][lv]).to_int() } }
fn thrill_of(p) { if is_track(p.k) { p.run.thrill } else { content(p.k).thrill + better_of(p) * 0.6 } }
fn scare_of(p) { if is_track(p.k) { p.run.scare } else { content(p.k).scare } }
fn price_of(p) { if is_track(p.k) { content(p.k).price + (p.run.thrill * 1.3).to_int() } else { (content(p.k).price * (1.0 + better_of(p) * 0.35)).round().to_int() } }
fn seats_of(p) { if is_track(p.k) { p.cars * content(p.k).seats } else { content(p.k).seats } }
fn queue_room(p) { if is_track(p.k) { 12 } else { 6 } }

fn wishes(i, wish) { this.folk[i].wish = wish; this.folk[i].wish_t = 6.0; }
fn feel(i, much) { this.folk[i].c = limit(this.folk[i].c + much, 0.0, 100.0); }
fn nearest(i, wish) {
    let f = this.folk[i];
    let best = (); let least = 100000.0;
    for n in if wish == "rest" { this.rests } else { this.busy } {
        let p = this.places[n];
        let about = content(p.k);
        if p.door == () || (if wish == "rest" { about.sort != "rest" || p.on.len() > 1 } else { about.wish != wish }) { continue; }
        let far = distance(f.x, f.z, p.door[0], p.door[1]) + random() * 3.0;
        if far < least { least = far; best = p; }
    }
    best
}
fn send(i, p, why) { this.folk[i].at = p.id; this.folk[i].to = p.door; this.folk[i].st = why; this.folk[i].left -= 1; }
fn go_home(i) { this.folk[i].st = "home"; this.folk[i].to = [23.4 + random() * 1.2, 7.75]; }

// What a goo does next
fn choose(i) {
    let f = this.folk[i];
    if f.left <= 0 || f.c < 14.0 || this.t > 20.6 { this.go_home(i); return; }
    // (Somebody who couldn't have what they wished for asks again after a while)
    for need in [["food", f.hungry], ["drink", f.thirsty], ["rest", f.tired]] {
        if need[1] < 1.0 || (need[0] == "drink" && this.star < 1) { continue; }
        let p = this.nearest(i, need[0]);
        if p != () { this.send(i, p, "walk"); this.wishes(i, need[0]); return; }
        this.feel(i, -7.0);
        this.missed[need[0]] += 1;
        this.wishes(i, need[0]);
        switch need[0] { "food" => this.folk[i].hungry = 0.5, "drink" => this.folk[i].thirsty = 0.5, _ => this.folk[i].tired = 0.5 }
    }
    let best = (); let most = 0.6;
    for n in this.busy {
        let p = this.places[n];
        let sort = sort_of(p.k);
        let want = 0.0;
        if sort == "ride" {
            if !this.is_open(p) || p.q.len() >= queue_room(p) { continue; }
            let been = 0;
            for id in f.been { if id == p.id { been += 1; } }
            want = 2.0 + thrill_of(p) - max(scare_of(p) - f.brave, 0.0) * 2.5 - been * 2.5 - p.q.len() * 0.35 + random() * 4.0;
        } else if p.k == "balloons" || p.k == "ice" {
            if p.door == () || f.been.contains(p.id) { continue; }
            want = random() * 7.0;
        } else { continue; }
        if want > most { most = want; best = p; }
    }
    if best != () { this.send(i, best, "walk"); return; }
    // Nothing for them now, so they look around
    let open = places_near(this.rows, 24.0 + (random() - 0.5) * 22.0, 1.0 + random() * 5.0, 1, 0.5);
    if open.len() > 0 { this.folk[i].to = open[0]; }
    this.folk[i].st = "look";
    this.folk[i].left -= 1;
    this.feel(i, -2.5);
    if random(3) == 0 { this.missed.ride += 1; this.wishes(i, "ride"); }
}

fn arrive(i) {
    let f = this.folk[i];
    if f.st == "home" { this.mood = between(this.mood, f.c, 0.045); this.folk.remove(i); return; }
    if f.st == "look" { this.folk[i].st = "stand"; this.folk[i].t = 1.0 + random() * 1.5; return; }
    let n = this.at_place(f.at);
    if n < 0 || this.places[n].door == () { this.folk[i].st = "idle"; return; }
    let p = this.places[n];
    // (Pushed aside on the way, or the door moved)
    if distance(f.x, f.z, p.door[0], p.door[1]) > 1.4 { this.folk[i].to = p.door; this.folk[i].t += 1.0; if this.folk[i].t > 4.0 { this.folk[i].t = 0.0; this.folk[i].st = "idle"; } return; }
    this.folk[i].t = 0.0;
    switch sort_of(p.k) {
        "ride" => {
            if !this.is_open(p) || p.q.len() >= queue_room(p) { this.feel(i, -5.0); this.folk[i].st = "idle"; return; }
            this.places[n].q.push(f.id);
            this.folk[i].st = "queue"; this.folk[i].firm = true;
        }
        "rest" => {
            if p.on.len() > 1 { this.folk[i].st = "idle"; this.folk[i].tired = 0.7; return; }
            this.places[n].on.push(f.id);
            this.folk[i].st = "sit"; this.folk[i].firm = true; this.folk[i].seat = p.on.len(); this.folk[i].t = 4.0;
        }
        _ => { this.folk[i].st = "buy"; this.folk[i].t = 1.1; }
    }
}

fn mind(i, seconds) {
    let f = this.folk[i];
    switch f.st {
        "idle" => { this.choose(i); return; }
        "walk" | "look" | "home" => { if f.to == () { this.arrive(i); } return; }
        "stand" => { this.folk[i].t -= seconds; if f.t <= 0.0 { this.folk[i].st = "idle"; } }
        "queue" => {
            this.folk[i].t += seconds;
            if f.t > 14.0 { this.feel(i, -seconds * 0.9); }
            // (Nobody waits forever)
            if f.t > 42.0 {
                let n = this.at_place(f.at);
                if n >= 0 { let id = f.id; this.places[n].q.retain(|q| q != id); this.let_out(i, this.places[n]); } else { this.folk[i].st = "idle"; this.folk[i].firm = false; }
                this.feel(i, -10.0); this.wishes(i, "wait");
            }
        }
        "sit" => {
            this.folk[i].t -= seconds;
            if f.t > 0.0 { return; }
            this.folk[i].tired = 0.0; this.feel(i, 7.0);
            let n = this.at_place(f.at);
            if n >= 0 { let id = f.id; this.places[n].on.retain(|q| q != id); this.places[n].served += 1; this.let_out(i, this.places[n]); } else { this.folk[i].st = "idle"; this.folk[i].firm = false; }
        }
        "buy" => {
            this.folk[i].t -= seconds;
            if f.t > 0.0 { return; }
            this.folk[i].st = "idle";
            let n = this.at_place(f.at);
            if n < 0 { return; }
            let k = this.places[n].k;
            this.pay(n, content(k).price);
            this.places[n].served += 1;
            this.folk[i].been.push(f.at);
            this.feel(i, if k == "ice" || k == "balloons" { 9.0 } else { 6.0 });
            switch k { "buns" => this.folk[i].hungry = 0.0, "slush" => this.folk[i].thirsty = 0.0, "ice" => this.folk[i].hungry = 0.0, _ => this.folk[i].wr = "balloon" }
            if f.wish != "" { this.folk[i].wish = "joy"; this.folk[i].wish_t = 2.0; }
            // Some of it ends up on the ground
            if k != "balloons" && this.mess.len() < 10 && random() < 0.3 { let at = places_near(this.rows, f.x + (random() - 0.5) * 4.0, f.z + (random() - 0.5) * 3.0, 1, 0.5); if at.len() > 0 { this.mess.push([at[0][0] + (random() - 0.5) * 0.4, at[0][1] + (random() - 0.5) * 0.4, random(100)]); } }
        }
        "ride" => {}
        _ => this.folk[i].st = "idle"
    }
}
fn needs(i, hours) {
    this.folk[i].hungry += hours * 0.24; this.folk[i].thirsty += hours * 0.2; this.folk[i].tired += hours * 0.17;
    let f = this.folk[i];
    if f.st != "walk" && f.st != "look" { return; }
    for m in this.mess { if distance(f.x, f.z, m[0], m[1]) < 0.8 { this.feel(i, -hours * 9.0); } }
    let r = f.z.floor().to_int(); let c = f.x.floor().to_int();
    if r >= 0 && r < 8 && c >= 0 && c < 48 { let much = this.pretty[r][c]; if much != '0' { this.feel(i, hours * 2.8 * parse_int(much.to_string())); } }
}

/* ---- Rides at work ---- */

fn long_of(k) { switch k { "round" | "cups" => 9.0, "wheel" => 13.0, _ => 7.5 } }
fn work(n, seconds) {
    // (Most of the time nothing happens but going on, so the whole place is only looked at when something does)
    let st = this.places[n].st;
    if st == "wait" && this.places[n].q.len() == 0 { this.places[n].wait = 0.0; return; }
    if st == "run" {
        this.places[n].wait += seconds;
        let k = this.places[n].k;
        if is_track(k) {
            let far = this.places[n].far;
            far += speed_at(this.places[n].run.fast, far + stands(k)) * seconds;
            this.places[n].far = far;
            if far < this.places[n].run.long - if k == "slide" { 0.2 } else { 0.0 } { return; }
        } else if this.places[n].wait < long_of(k) { return; }
    }
    let p = this.places[n];
    switch p.st {
        "wait" => {
            if !this.is_open(p) || p.q.len() == 0 { this.places[n].wait = 0.0; return; }
            this.places[n].wait += seconds;
            let room = seats_of(p);
            if p.wait < 1.2 || (p.q.len() < room && p.wait < 4.5) { return; }
            let price = price_of(p);
            let on = [];
            while on.len() < room && this.places[n].q.len() > 0 {
                let id = this.places[n].q.shift();
                let f = this.folk.place_of("id", id);
                if f < 0 { continue; }
                this.folk[f].st = "ride"; this.folk[f].seat = on.len(); this.folk[f].firm = true;
                on.push(id);
            }
            this.pay(n, price * on.len());
            this.places[n].served += on.len(); this.places[n].all += on.len();
            this.places[n].on = on; this.places[n].st = "run"; this.places[n].wait = 0.0; this.places[n].far = 0.0;
        }
        "run" => {
            let thrill = thrill_of(p); let scare = scare_of(p);
            for id in p.on {
                let f = this.folk.place_of("id", id);
                if f < 0 { continue; }
                this.folk[f].been.push(p.id);
                let scared = max(scare - this.folk[f].brave, 0.0);
                this.feel(f, 4.0 + thrill * 1.7 - scared * 3.0);
                this.folk[f].wish = if scared > 1.5 { "dizzy" } else { "joy" }; this.folk[f].wish_t = 2.5;
                this.let_out(f, p);
            }
            this.places[n].on = []; this.places[n].st = "wait"; this.places[n].wait = 0.0; this.places[n].far = 0.0;
            this.places[n].runs += 1;
            // It stops now and then, never on somebody's way around
            if this.places[n].runs > 6 && this.all > 12 && random() < 0.085 { this.places[n].st = "broken"; this.places[n].runs = 0; if this.edit == () && this.trip == () { sound("broke"); } this.say_so(this.name_of(p) + " stopped. Tap it to mend it"); }
        }
        "broken" => { this.places[n].wait += seconds; }
        "mend" => { this.places[n].wait += seconds; if p.wait > 2.5 { this.places[n].st = "wait"; this.places[n].wait = 0.0; if this.edit == () && this.trip == () { sound("mend"); let at = this.top_of(p); if at != () { burst(at.x, at.y, "gold", 14); } } } }
        _ => this.places[n].st = "wait"
    }
}
fn name_of(p) { if is_track(p.k) { content("names")[p.name] } else { content(p.k).name } }
fn mend(n) { if this.places[n].st == "broken" { this.places[n].st = "mend"; this.places[n].wait = 0.0; sound("tap"); } }

/* ---- Helpers ---- */

fn hire_cost(id) { let n = 0; for c in this.crew { if c.k == id { n += 1; } } for h in content("crew") { if h.id == id { return (h.cost * [1.0, 1.8, 3.0, 3.0][min(n, 3)] / 5.0).round().to_int() * 5; } } 0 }
fn hired(id) { let n = 0; for c in this.crew { if c.k == id { n += 1; } } n }
fn hire(id) {
    if this.hired(id) >= 3 || !this.spend(this.hire_cost(id)) { return; }
    this.ids += 1;
    this.crew.push(#{ id: this.ids, k: id, x: 24.0, z: 7.0, to: (), pace: 1.3, size: 0.3, near: 0.3, thin: true, turn: 180.0, st: "idle", t: 0.0, at: () });
    sound("build");
}
fn help(i, seconds) {
    let h = this.crew[i];
    if h.st == "work" {
        this.crew[i].t -= seconds;
        if h.t > 0.0 { return; }
        if h.k == "sweep" { for j in 0..this.mess.len() { if distance(h.x, h.z, this.mess[j][0], this.mess[j][1]) < 0.9 { this.mess.remove(j); break; } } }
        this.crew[i].st = "idle";
        return;
    }
    if h.st == "walk" {
        if h.to != () { return; }
        this.crew[i].st = "work"; this.crew[i].t = 0.9;
        if h.k == "mend" { let n = this.at_place(h.at ?? 0); if n >= 0 && this.places[n].st == "broken" { this.places[n].st = "mend"; this.places[n].wait = 0.0; this.crew[i].t = 2.5; } else { this.crew[i].st = "idle"; } }
        return;
    }
    let best = (); let least = 1000.0; let what = ();
    if h.k == "sweep" { for m in this.mess { let far = distance(h.x, h.z, m[0], m[1]) + random() * 3.0; if far < least { least = far; best = [m[0], m[1]]; } } }
    else { for n in this.rides { let p = this.places[n]; if p.st == "broken" && p.door != () { let far = distance(h.x, h.z, p.door[0], p.door[1]); if far < least { least = far; best = p.door; what = p.id; } } } }
    if best != () { this.crew[i].to = best; this.crew[i].at = what; this.crew[i].st = "walk"; return; }
    if random() < 0.02 { let open = places_near(this.rows, 24.0 + (random() - 0.5) * 16.0, random() * 6.0, 1, 0.5); if open.len() > 0 { this.crew[i].to = open[0]; } }
}

/* ---- Goals and stars ---- */

fn goal_now() { let all = content("goals"); if this.goal < all.len() { all[this.goal] } else { this.far_goal() } }
// After the last star, goals without end
fn far_goal() {
    let n = this.goal - content("goals").len();
    if n % 2 == 0 { let want = 2500 + n * 400; #{ star: 5, what: "earn", n: want, says: "Earn " + counted(want, "coin") + " in a day", pay: want / 2 } }
    else { let want = 1000 + n * 750; #{ star: 5, what: "all", n: want, says: "Welcome " + counted(want, "visitor") + " in all", pay: 1500 + n * 200 } }
}
fn goal_at(goal) {
    switch goal.what {
        "have" => { let n = 0; for p in this.places { if p.k == goal.k && (p.door != ()) { n += 1; } } n }
        "open" => { let n = 0; for p in this.places { if is_track(p.k) && p.open { n += 1; } } n }
        "slide" => { let n = 0; for p in this.places { if p.k == "slide" && p.open { n += 1; } } n }
        "part" => { let n = 0; for p in this.places { if is_track(p.k) && p.open && p.code.contains(goal.k) { n += 1; } } n }
        "thrill" => { let n = 0.0; for p in this.places { if is_track(p.k) && p.open { n = max(n, p.run.thrill); } } n.to_int() }
        "scare" => { let n = 0.0; for p in this.places { if is_track(p.k) && p.open { n = max(n, p.run.scare); } } n.to_int() }
        "rode" => this.rode, "all" => this.all, "here" => this.folk.len(), "earn" => max(this.earned, this.avg.to_int()), "mood" => this.mood.to_int(), "crew" => this.crew.len(), _ => 0
    }
}
fn check_goal() {
    let goal = this.goal_now();
    if this.goal_at(goal) < goal.n { return; }
    this.coins += goal.pay;
    this.goal += 1;
    sound("goal");
    this.say_so("Well done! +" + counted(goal.pay, "coin"));
    fireworks(["gold", "rose", "g0", "g2"], 0.4);
    if this.goal_now().star > this.star { this.earn_star(); }
}
fn earn_star() {
    this.star += 1;
    sound("star");
    this.tool = "";
    if this.sheet != "" { this.sheet = ""; }
    // The street goes on along the new lot
    let n = switch this.star { 2 => 2, 4 => 0, _ => -1 };
    if n >= 0 { for x in n * 16..n * 16 + 16 { if this.what_at(x, 0) < 0 { this.rows[0][x] = '.'; } } for x in 16..32 { if this.what_at(x, 0) < 0 { this.rows[0][x] = '.'; } } this.find_doors(); this.aim = [[8.0, 24.0, 40.0][n], -1.0]; }
    this.tell("star" + this.star);
}

/* ---- Building a coaster ---- */

fn open_lot(n) {
    this.lot = n;
    this.aim = [n * 16.0 + 8.0, -1.0];
    this.sheet = if this.lots[n] == 0 { "lot" } else { "ride" };
    this.pick = this.lots[n];
    this.tool = "";
}
fn begin(k) {
    let cost = content(k).cost;
    if this.star < content(k).star || !this.spend(cost) { return; }
    let p = this.new_place(k, this.lot * 16, -12, cost);
    p.w = 16;
    this.places.push(p);
    this.lots[this.lot] = p.id;
    this.pick = p.id;
    this.find_doors();
    sound("build");
    this.begin_edit();
}
fn begin_edit() {
    let n = this.at_place(this.pick);
    if n < 0 { return; }
    this.send_off(n, true);
    this.places[n].st = "wait"; this.places[n].far = 0.0;
    let e = start_pose(this.places[n].k);
    this.edit = #{ id: this.pick, can: #{}, at: e, long: 0.0, eye: [e.x, e.y, e.z], turn: e.a, whole: joined(this.places[n].code), v: 0.0, stop: (), test: -1.0, sure: false };
    this.sheet = "";
    this.tool = "";
    this.look_again();
}
// Works out everything about the track once, after each change
fn look_again() {
    let n = this.at_place(this.edit.id);
    let k = this.places[n].k; let code = this.places[n].code;
    let name = lay(k, code);
    let shape = shape_of(k, code);
    this.edit.at = shape.at;
    this.edit.long = track_long(name);
    let done = joined(code);
    let can = #{};
    for c in content("track").keys() { can[c] = if done { "done" } else { why_not(k, code, shape.at, this.edit.long, name, c, this.star) }; }
    this.edit.can = can;
    let run = run_of(k, code);
    this.edit.v = if run.stop >= 0.0 || run.fast.len() == 0 { 0.0 } else { run.fast[run.fast.len() - 1] };
    this.edit.stop = if run.stop >= 0.0 { let at = track_at(name, run.stop); [at.x, at.y, at.z] } else { () };
    this.edit.test = if done && run.stop < 0.0 { 0.0 } else { -1.0 };
    this.places[n].run = run;
    this.places[n].open = done && run.stop < 0.0;
    this.places[n].far = 0.0;
}
fn add_piece(c) {
    let n = this.at_place(this.edit.id);
    let why = this.edit.can[c] ?? "";
    if why == "done" { sound("no"); this.say_so("Press Take Off first to change it"); return; }
    if why != "" { sound("no"); this.say_so(if why == "star" { "Opens with star " + content("track")[c].star } else { reason(why) }); return; }
    let more = "";
    // (A loop needs level track before it, so that goes on by itself)
    if ["o", "x", "b", "w"].contains(c) && abs(this.edit.at.b) > 0.01 { more = "s"; }
    let cost = content("track")[c].cost + if more == "" { 0 } else { content("track").s.cost };
    if !this.spend(cost) { return; }
    this.places[n].paid += cost;
    this.places[n].code += more + c;
    this.look_again();
    sound(if c == "b" { "boing" } else { "piece" });
}
fn take_off() {
    let n = this.at_place(this.edit.id);
    let code = this.places[n].code;
    if code == "" { sound("no"); return; }
    let c = code.sub_string(code.len() - 1, 1);
    this.places[n].code = code.sub_string(0, code.len() - 1);
    if !(c >= "A" && c <= "Z") { let back = content("track")[c].cost; this.coins += back; this.places[n].paid -= back; }
    this.look_again();
    sound("off");
}
fn join_up() {
    let n = this.at_place(this.edit.id);
    let p = this.places[n];
    if joined(p.code) { return; }
    if p.code.len() < 3 { sound("no"); this.say_so("Add a few pieces first"); return; }
    this.places[n].code = p.code + best_join(p.k, p.code);
    this.look_again();
    if this.places[n].open { sound("goal"); this.edit.whole = true; } else { sound("no"); this.say_so("The car is too slow at the mark. Take some off, or add a boost"); }
}
fn use_plan() {
    let n = this.at_place(this.edit.id);
    if this.places[n].code != "" { return; }
    let best = "";
    let cost = 0;
    for plan in content("plans")[this.places[n].k] {
        let sum = 0;
        for c in plan.code.split("") { if c != "" { sum += content("track")[c].cost; } }
        if plan.star <= this.star && sum <= this.coins { best = plan.code; cost = sum; }
    }
    if best == "" { sound("no"); this.say_so("You need more coins for a plan"); return; }
    this.coins -= cost;
    this.places[n].paid += cost;
    this.places[n].code = best;
    this.look_again();
    sound("build");
}
fn stop_edit() {
    let n = this.at_place(this.edit.id);
    if n >= 0 && this.places[n].code == "" { this.edit = (); this.remove_place(n); this.sheet = ""; return; }
    this.edit = ();
    this.sheet = if n >= 0 { "ride" } else { "" };
    this.aim = [this.lot * 16.0 + 8.0, -1.0];
    this.cx = this.aim[0];
    this.find_doors();
}

/* ---- The ride ---- */

fn begin_trip(beside) {
    let n = this.at_place(this.pick);
    if n < 0 || !this.places[n].open { sound("no"); return; }
    let p = this.places[n];
    let from = stands(p.k);
    // (Someone whose device asks for less motion starts beside it)
    let still = wave(1.0, 0.3) == 0.0 && wave(1.0, 1.4) == 0.0;
    this.trip = #{ id: p.id, d: from, gone: 0.0, wait: 1.6, v: 0.0, beside: beside || still, eye: (), arms: 0.0, back: this.edit != (), sang: 0.0, fell: false, spun: false, click: 0.0 };
    this.sheet = "";
    this.end = ();
    this.trip_eye(1.0);
}
// Watching from beside it, the eye drifts along and never tips over
fn trip_eye(part) {
    let p = this.places[this.at_place(this.trip.id)];
    let at = track_at(lay(p.k, p.code), this.trip.d % p.run.long);
    let to = [at.x, at.y, at.z];
    if this.trip.eye == () { this.trip.eye = to; return; }
    for j in 0..3 { this.trip.eye[j] += (to[j] - this.trip.eye[j]) * part; }
}
fn on_trip(seconds) {
    let p = this.places[this.at_place(this.trip.id)];
    if this.trip.wait > 0.0 { this.trip.wait -= seconds; return; }
    let long = p.run.long;
    let d = this.trip.d % long;
    let v = speed_at(p.run.fast, d);
    this.trip.v = v;
    this.trip.d += v * seconds;
    this.trip.gone += v * seconds;
    this.trip.arms = max(this.trip.arms - seconds, 0.0);
    this.trip.sang = max(this.trip.sang - seconds, 0.0);
    this.trip_eye(min(seconds * 2.6, 1.0));
    let at = track_at(lay(p.k, p.code), d);
    if d < p.run.pulled && p.k == "coaster" { this.trip.click += v * seconds; if this.trip.click > 0.55 { this.trip.click = 0.0; sound("click"); } }
    if at.ahead[1] < -0.35 { if !this.trip.fell && v > 3.0 { sound("drop"); } this.trip.fell = true; } else if at.ahead[1] > 0.0 { this.trip.fell = false; }
    if at.up[1] < 0.0 { if !this.trip.spun { sound("whoosh"); } this.trip.spun = true; } else { this.trip.spun = false; }
    let over = if p.k == "slide" { this.trip.gone >= long - 0.6 } else { this.trip.gone >= long };
    if over { this.end_trip(true); }
}
fn hands_up() { if this.trip.arms <= 0.0 { sound("wee"); burst(0.5, 1.0, "gold", 10); } this.trip.arms = 1.2; }
fn end_trip(whole) {
    if whole { this.rode += 1; this.end = this.trip.id; sound("goal"); }
    if this.trip.back && !whole { this.trip = (); return; }
    this.trip = ();
}
fn leave_end() { this.end = (); if this.edit != () { this.stop_edit(); } else { this.sheet = "ride"; } }

/* ---- What can be pressed ---- */

fn bar_y() { 1.452 }
fn cards() { let all = []; for k in content("kinds") { if content(k).star <= this.star + 1 { all.push(k); } } all.push("remove"); all }
fn sheet_top() { if this.tool != "" { return bar_y() - 0.02; } switch this.sheet { "build" => 1.575 - 0.115 - ((this.cards().len() + 3) / 4) * 0.192, "lot" => 1.04, "ride" => 1.0, "thing" => { let n = this.at_place(this.pick); if n >= 0 && can_be_better(this.places[n]) { 1.06 } else { 1.19 } }, "crew" => 1.03, _ => bar_y() - 0.02 } }
fn specials() { ["o", "f", "b", "w", "x"] }
fn piece_spots() {
    let all = [];
    let about = content("track");
    let row = ["l", "u", "s", "d", "r"];
    for i in 0..5 { all.push(#{ id: "add " + row[i], x: 0.03 + i * 0.19, y: 1.262, w: 0.18, h: 0.15, label: about[row[i]].name + ", " + about[row[i]].cost + " coins" }); }
    let more = specials();
    for i in 0..5 { let c = more[i]; all.push(#{ id: "add " + c, x: 0.03 + i * 0.19, y: 1.123, w: 0.18, h: 0.128, label: about[c].name + if about[c].star > this.star { ", with star " + about[c].star } else { ", " + counted(about[c].cost, "coin") } }); }
    all
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.away != () { return card_spots([["take", "Collect"]]); }
    if this.asking() { return this.caller_spots(); }
    if this.end != () { return card_spots([["on", "Done"], ["again", "Again"]]); }
    if this.trip != () { return [#{ id: "beside", x: 0.03, y: 1.46, w: 0.44, h: 0.11, label: if this.trip.beside { "Front seat" } else { "Watch from beside" } }, #{ id: "off", x: 0.73, y: 1.46, w: 0.24, h: 0.11, label: "Get off" }]; }
    let all = [];
    if this.edit != () {
        let p = this.places[this.at_place(this.edit.id)];
        let whole = joined(p.code);
        all = if whole { [] } else { this.piece_spots() };
        if whole && p.open { all.push(#{ id: "try", x: 0.03, y: 1.262, w: 0.94, h: 0.15, label: "Ride it" }); }
        all.push(#{ id: "off", x: 0.03, y: 1.43, w: 0.29, h: 0.14, label: "Take off the last piece" });
        if p.code == "" { all.push(#{ id: "plan", x: 0.335, y: 1.43, w: 0.33, h: 0.14, label: "Start with a plan" }); }
        else if !whole { all.push(#{ id: "join", x: 0.335, y: 1.43, w: 0.33, h: 0.14, label: "Join it to the station" }); }
        all.push(#{ id: "done", x: 0.68, y: 1.43, w: 0.29, h: 0.14, label: if whole && p.open { "Open it" } else { "Close, and go on later" } });
        all.push(#{ id: "whole", x: 0.83, y: 0.235, w: 0.14, h: 0.1, label: if this.edit.whole { "Look from behind the track" } else { "See all of it" } });
        return all;
    }
    all.push(#{ id: "zoom", x: 0.85, y: 0.3, w: 0.12, h: 0.1, label: if this.far { "Look closer" } else { "See more" } });
    if this.tool != "" { all.push(#{ id: "ready", x: 0.68, y: bar_y(), w: 0.29, h: 0.125, label: "Done" }); return all; }
    if this.sheet == "" {
        all.push(#{ id: "build", x: 0.03, y: bar_y(), w: 0.3, h: 0.125, label: "Build" });
        all.push(#{ id: "rides", x: 0.345, y: bar_y(), w: 0.3, h: 0.125, label: "Coasters" });
        all.push(#{ id: "help", x: 0.66, y: bar_y(), w: 0.15, h: 0.125, label: "Helpers" });
        all.push(#{ id: "fast", x: 0.825, y: bar_y(), w: 0.145, h: 0.125, label: if this.fast { "Normal speed" } else { "Go faster" } });
        let caller = this.caller_button(0.864, 0.44); if caller != () { all.push(caller); }
        return all;
    }
    let top = this.sheet_top();
    all.push(#{ id: "close", x: 0.855, y: top + 0.012, w: 0.125, h: 0.09, label: "Close" });
    switch this.sheet {
        "build" => {
            let list = this.cards();
            for i in 0..list.len() {
                let k = list[i];
                all.push(#{ id: "make " + k, x: 0.035 + (i % 4) * 0.2345, y: top + 0.105 + (i / 4) * 0.192, w: 0.226, h: 0.184, label: if k == "remove" { "Take something away" } else { let about = content(k); about.name + ", " + if about.star > this.star { "with star " + about.star } else { counted(this.cost_of(k), "coin") + ". " + about.about } } });
            }
        }
        "crew" => { let list = content("crew"); for i in 0..list.len() { all.push(#{ id: "hire " + list[i].id, x: 0.62, y: top + 0.13 + i * 0.2, w: 0.33, h: 0.13, label: "Hire a " + list[i].name + ", " + counted(this.hire_cost(list[i].id), "coin") }); } }
        "lot" | "ride" => {
            if this.star > 1 { all.push(#{ id: "before", x: 0.03, y: top + 0.012, w: 0.11, h: 0.09, label: "The lot before" }); all.push(#{ id: "after", x: 0.735, y: top + 0.012, w: 0.11, h: 0.09, label: "The next lot" }); }
            if this.sheet == "lot" { for i in 0..2 { let k = ["coaster", "slide"][i]; all.push(#{ id: "new " + k, x: 0.04 + i * 0.47, y: top + 0.13, w: 0.45, h: 0.38, label: content(k).name + if content(k).star > this.star { ", with star 2" } else { ", " + counted(content(k).cost, "coin") + ". " + content(k).about } }); } }
            else {
                let n = this.at_place(this.pick);
                if n >= 0 {
                    let p = this.places[n];
                    if p.open { all.push(#{ id: "ride", x: 0.04, y: top + 0.27, w: 0.45, h: 0.135, label: "Ride it" }); all.push(#{ id: "watch", x: 0.51, y: top + 0.27, w: 0.21, h: 0.135, label: "Watch it go" }); }
                    all.push(#{ id: "change", x: if p.open { 0.74 } else { 0.04 }, y: top + 0.27, w: if p.open { 0.22 } else { 0.92 }, h: 0.135, label: "Change the track" });
                    all.push(#{ id: "name", x: 0.04, y: top + 0.42, w: 0.215, h: 0.135, label: "Another name" });
                    all.push(#{ id: "paint", x: 0.275, y: top + 0.42, w: 0.215, h: 0.135, label: "Another color" });
                    all.push(#{ id: "cars", x: 0.51, y: top + 0.42, w: 0.21, h: 0.135, label: if p.cars > 4 { "No more cars fit" } else { "One more car, " + counted(car_cost(p), "coin") } });
                    all.push(#{ id: "scrap", x: 0.74, y: top + 0.42, w: 0.22, h: 0.135, label: "Take it down" });
                }
            }
        }
        "thing" => {
            all.push(#{ id: "scrap", x: 0.64, y: top + 0.235, w: 0.32, h: 0.12, label: "Take it away" });
            let n = this.at_place(this.pick);
            if n >= 0 && can_be_better(this.places[n]) { let cost = better_cost(this.places[n]); all.push(#{ id: "better", x: 0.04, y: top + 0.373, w: 0.92, h: 0.125, label: if cost > 0 { "Make it better, for " + counted(cost, "coin") } else { "As good as it gets" } }); }
        }
        _ => {}
    }
    all
}
fn car_cost(p) { [90, 180, 320, 520, 0][p.cars - 1] }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.caller_spot(id) { return "keep"; }
    let at = id.split(" ");
    let n = this.at_place(this.pick);
    switch at[0] {
        "take" => { this.coins += this.away.coins; this.away = (); sound("coins"); return "keep"; }
        "on" => { this.leave_end(); sound("tap"); }
        "again" => { let id = this.end; this.end = (); this.pick = id; this.begin_trip(false); }
        "beside" => { this.trip.beside = !this.trip.beside; sound("tap"); }
        "off" => if this.trip != () { this.end_trip(false); if this.edit == () { this.sheet = "ride"; } sound("tap"); } else { this.take_off(); },
        "add" => this.add_piece(at[1]),
        "join" => this.join_up(),
        "plan" => this.use_plan(),
        "try" => { this.pick = this.edit.id; this.begin_trip(false); }
        "done" => { this.stop_edit(); sound("tap"); }
        "whole" => { this.edit.whole = !this.edit.whole; sound("tap"); }
        "zoom" => { this.far = !this.far; sound("tap"); }
        "ready" => { this.tool = ""; sound("tap"); }
        "build" => { this.sheet = "build"; sound("tap"); }
        "rides" => { this.open_lot(this.lot); sound("tap"); }
        "help" => { this.sheet = "crew"; sound("tap"); }
        "fast" => { this.fast = !this.fast; sound("tap"); }
        "close" => { this.sheet = ""; sound("tap"); }
        "make" => { if at[1] != "remove" && content(at[1]).star > this.star { sound("no"); this.say_so("Opens with star " + content(at[1]).star); } else { this.tool = at[1]; this.sheet = ""; sound("tap"); if this.cz < 0.5 { this.aim = [this.cx, 2.2]; } } }
        "hire" => { let about = content("crew"); for h in about { if h.id == at[1] { if h.star > this.star { sound("no"); this.say_so("Opens with star " + h.star); } else { this.hire(at[1]); } } } }
        "before" | "after" => { let by = if at[0] == "after" { 1 } else { 2 }; let to = (this.lot + by) % 3; if !this.lot_open(to) { to = (to + by) % 3; } this.open_lot(to); sound("tap"); }
        "new" => this.begin(at[1]),
        "ride" => this.begin_trip(false),
        "watch" => this.begin_trip(true),
        "change" => { this.begin_edit(); sound("tap"); }
        "name" => { this.places[n].name = (this.places[n].name + 1) % content("names").len(); sound("tap"); }
        "paint" => { this.places[n].paint = (this.places[n].paint + 1) % content("paints").len(); sound("tap"); }
        "cars" => { let p = this.places[n]; if p.cars > 4 { sound("no"); } else if this.spend(car_cost(p)) { this.places[n].paid += car_cost(p); this.places[n].cars += 1; sound("build"); } }
        "better" => {
            let p = this.places[n]; let cost = better_cost(p);
            if cost == 0 { sound("no"); } else if this.spend(cost) { this.places[n].lv = better_of(p) + 1; this.places[n].paid += cost; sound("goal"); let at = this.top_of(p); if at != () { burst(at.x, at.y, "gold", 16); } }
        }
        "scrap" => { if n >= 0 { this.remove_place(n); } this.sheet = ""; }
        _ => return false
    }
    "keep"
}

/* ---- The view, and presses on the park ---- */

fn away_by() { if this.far { 22.0 } else { 14.5 } }
fn look() {
    let far = this.away_by();
    // (With a sheet up, what it's about stays above it)
    let low = if this.sheet == "" || this.tool != "" { 0.0 } else { (1.45 - this.sheet_top()) * far * 0.62 };
    camera(this.cx, far * 0.74, this.cz + low + far * 0.68, this.cx, 0.0, this.cz + low, 45);
}
fn keep_in() { this.cx = limit(this.cx, if this.star > 3 { 4.0 } else { 18.0 }, if this.star > 1 { 44.0 } else { 30.0 }); this.cz = limit(this.cz, -9.0, 7.0); }
fn top_of(p) { this.look(); if is_track(p.k) { on_screen(p.x + 4.4, 2.6, front()) } else { on_screen(p.x + p.w / 2.0, if p.w > 1 { 2.0 } else { 1.2 }, p.z + p.d / 2.0) } }

fn on_press(x, y) {
    if this.trip != () { this.hands_up(); return "keep"; }
    if this.talking() || this.away != () || this.asking() || this.end != () || y < 0.21 { return false; }
    if this.edit != () { if y > 1.1 { return false; } this.from = [x, y, this.edit.turn, 0.0, false]; return "keep"; }
    if y > this.sheet_top() { return false; }
    this.keys = false;
    this.from = [x, y, this.cx, this.cz, false];
    if this.tool == "path" {
        // A drag that begins beside a path, or on one, lays more of it. Any other moves the view
        this.look();
        let at = on_ground(x, y, 0.0);
        if at == () { return "keep"; }
        let c = at.x.floor().to_int(); let r = at.z.floor().to_int();
        if this.is_path(c, r) || this.is_path(c - 1, r) || this.is_path(c + 1, r) || this.is_path(c, r - 1) || this.is_path(c, r + 1) { this.laying = true; if !this.is_path(c, r) { this.use_tool(c, r); } }
    }
    "keep"
}
fn on_move(x, y) {
    if this.from == () || this.trip != () { return false; }
    if this.edit != () {
        // Look around the track while it's held
        let dx = x - this.from[0];
        if abs(dx) > 0.02 { this.from[4] = true; }
        this.from[3] = dx * 3.4;
        return "keep";
    }
    if this.laying {
        this.look();
        let at = on_ground(x, y, 0.0);
        if at != () { let c = at.x.floor().to_int(); let r = at.z.floor().to_int(); if this.in_park(c, r) && !this.is_path(c, r) && this.can_place("path", c, r) == "" { this.use_tool(c, r); } }
        return "keep";
    }
    let dx = x - this.from[0]; let dy = y - this.from[1];
    if !this.from[4] && distance(0, 0, dx, dy) < 0.025 { return false; }
    this.from[4] = true;
    this.aim = ();
    this.cx = this.from[2] - dx * this.away_by() * 0.84;
    this.cz = this.from[3] - dy * this.away_by() * 1.2;
    this.keep_in();
    "keep"
}
fn on_release(x, y) {
    if this.from == () { return false; }
    let moved = this.from[4];
    let laid = this.laying;
    this.from = (); this.laying = false;
    if moved || laid || this.edit != () || this.trip != () { return "keep"; }
    this.look();
    if this.tool == "" {
        // The sign over a ride that stopped, and the tops of tall things, are in front of what's behind them
        for n in this.rides { if this.places[n].st == "broken" { let at = mark_at(this.places[n]); if at != () && distance(x, y, at.x, at.y) < 0.075 { this.mend(n); return "keep"; } } }
        for high in [1.3, 0.7] {
            let at = on_ground(x, y, high);
            let n = if at == () { -1 } else { this.what_at(at.x.floor().to_int(), at.z.floor().to_int()) };
            if n >= 0 && !is_track(this.places[n].k) && (this.places[n].w > 1 || (high < 1.0 && sort_of(this.places[n].k) == "shop")) { this.tap(at.x, at.z); return "keep"; }
        }
    }
    let at = on_ground(x, y, 0.25);
    if at != () { this.tap(at.x, at.z); }
    "keep"
}
fn tap(x, z) {
    let c = x.floor().to_int(); let r = z.floor().to_int();
    if this.tool != "" { if r < 0 { sound("no"); this.say_so("That's room for a coaster"); } else { this.use_tool(limit(c, 0, 47), min(r, 7)); } return; }
    for i in 0..this.mess.len() { if distance(x, z, this.mess[i][0], this.mess[i][1]) < 0.55 { this.mess.remove(i); this.coins += 1; sound("off"); return; } }
    let n = this.what_at(c, r);
    if n >= 0 && this.places[n].st == "broken" { this.mend(n); return; }
    let near = -1; let least = 0.5;
    for i in 0..this.folk.len() { let f = this.folk[i]; if f.st == "ride" || f.st == "queue" { continue; } let far = distance(x, z, f.x, f.z); if far < least { least = far; near = i; } }
    if near >= 0 { this.thought = [this.folk[near].id, this.thinks(this.folk[near]), 3.5]; sound("tap"); return; }
    if r < 0 { let l = limit(c / 16, 0, 2); if this.lot_open(l) { this.open_lot(l); sound("tap"); } else { sound("no"); this.say_so("Opens with star " + lot_star(l)); } return; }
    if n >= 0 { this.pick = this.places[n].id; this.sheet = "thing"; sound("tap"); return; }
    if !this.in_park(c, r) && c >= 0 && c < 48 { sound("no"); this.say_so("Opens with star " + lot_star(c / 16)); return; }
    this.sheet = "";
}
fn thinks(f) {
    if f.wish == "wait" { return "That line was too long!"; }
    if f.wish == "dizzy" { return "Whoa. That was too scary for me."; }
    if f.hungry > 0.85 { return "I'm getting hungry."; }
    if f.thirsty > 0.85 && this.star > 0 { return "I could drink a whole puddle."; }
    if f.tired > 0.85 { return "My foot is tired. A bench would be nice."; }
    for m in this.mess { if distance(f.x, f.z, m[0], m[1]) < 1.2 { return "Eww, somebody spilled."; } }
    if f.been.len() > 0 { let n = this.at_place(f.been[-1]); if n >= 0 { return this.name_of(this.places[n]) + " was great!"; } }
    if f.brave > 7.0 { "I want something really scary!" } else if f.brave < 3.5 { "Nothing too fast for me, please." } else { "What a nice day!" }
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    let yes = key == "Enter" || key == " ";
    let back = key == "Backspace" || key == "Escape";
    if this.away != () { if yes { return this.on_spot("take") != false; } return false; }
    if this.can_call() && this.caller_key(key) { return true; }
    if this.asking() { return false; }
    if this.end != () { if yes || back { this.on_spot("on"); return true; } return false; }
    if this.trip != () { if yes || key == "ArrowUp" { this.hands_up(); return true; } if back { this.on_spot("off"); return true; } if key == "v" || key == "r" { this.on_spot("beside"); return true; } return false; }
    if this.edit != () {
        let p = this.places[this.at_place(this.edit.id)];
        if back { if p.code == "" { this.stop_edit(); } else { this.take_off(); } return true; }
        if joined(p.code) { if yes && p.open { this.on_spot("try"); return true; } if key == "j" && p.open { this.on_spot("done"); return true; } return false; }
        let c = switch key { "ArrowUp" => "u", "ArrowDown" => "d", "ArrowLeft" => "l", "ArrowRight" => "r", "Enter" | " " => "s", "1" => "o", "2" => "f", "3" => "b", "4" => "w", "5" => "x", _ => "" };
        if c != "" { this.add_piece(c); return true; }
        if key == "j" { this.join_up(); return true; }
        if key == "v" { this.on_spot("whole"); return true; }
        return false;
    }
    if back { if this.tool != "" { this.tool = ""; } else if this.sheet != "" { this.sheet = ""; } else { return false; } sound("tap"); return true; }
    if this.sheet != "" { return false; }
    if this.tool == "" { let id = switch key { "b" => "build", "r" => "rides", "h" => "help", "f" => "fast", "v" => "zoom", _ => "" }; if id != "" { this.on_spot(id); return true; } }
    if yes { this.keys = true; if this.cur[1] < 0 { this.tap(this.cur[0] + 0.5, -4.0); } else { this.tap(this.cur[0] + 0.5, this.cur[1] + 0.5); } return true; }
    switch key {
        "ArrowUp" => this.cur[1] = max(this.cur[1] - 1, -1), "ArrowDown" => this.cur[1] = min(this.cur[1] + 1, 7),
        "ArrowLeft" => this.cur[0] = max(this.cur[0] - 1, 0), "ArrowRight" => this.cur[0] = min(this.cur[0] + 1, 47),
        _ => return false
    }
    this.keys = true;
    if !this.lot_open(this.cur[0] / 16) { this.cur[0] = if this.cur[0] < 16 { 16 } else { 31 }; }
    this.aim = [this.cur[0] + 0.5, this.cur[1] * 0.8 + 0.5];
    true
}

/* ---- Callers (see callers.rhai) ---- */

fn can_call() { this.sheet == "" && this.tool == "" && this.edit == () && this.trip == () && this.end == () }
fn caller_words(what, n) { if what == "cheer" { ["heart", "+" + n + " cheer"] } else { ["flower", counted(n, "visitor")] } }
fn caller_gives(what, n) {
    if what == "cheer" {
        this.mood = min(this.mood + n, 100.0);
        for i in 0..this.folk.len() { this.folk[i].c = min(this.folk[i].c + n * 2.0, 100.0); this.folk[i].wish = "joy"; this.folk[i].wish_t = 3.0; }
        return;
    }
    // They come through the gate one after another, in the morning when it's late (see go_on_by)
    this.invited = (this.invited ?? 0) + n;
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.time += seconds;
    if !this.began { this.began = true; this.tell("start"); }
    if this.note_time > 0.0 { this.note_time -= seconds; }
    if this.thought != () { this.thought[2] -= seconds; if this.thought[2] <= 0.0 { this.thought = (); } }
    this.welcome_back();
    if this.talk_frame(seconds) || this.away != () || this.end != () { return true; }
    if this.trip != () { this.on_trip(seconds); return true; }
    if this.edit != () { this.edit_eye(seconds); return true; }
    if this.can_call() && this.callers_frame(seconds) { return true; }
    if this.aim != () {
        let part = min(seconds * 6.0, 1.0);
        this.cx += (this.aim[0] - this.cx) * part; this.cz += (this.aim[1] - this.cz) * part;
        if abs(this.aim[0] - this.cx) + abs(this.aim[1] - this.cz) < 0.02 { this.aim = (); }
        this.keep_in();
    }
    for n in 0..if this.fast { 3 } else { 1 } { this.go_on_by(seconds); }
    true
}
// The view follows the end of the track from behind, so left is always left
fn edit_eye(seconds) {
    let part = min(seconds * 4.5, 1.0);
    let at = this.edit.at;
    let to = [at.x, at.y, at.z];
    for j in 0..3 { this.edit.eye[j] += (to[j] - this.edit.eye[j]) * part; }
    this.edit.turn += (at.a - this.edit.turn) * part;
    if this.edit.test >= 0.0 {
        let run = this.places[this.at_place(this.edit.id)].run;
        this.edit.test += speed_at(run.fast, this.edit.test) * seconds;
        if this.edit.test >= run.long { this.edit.test = 0.0; }
    }
}
fn go_on_by(seconds) {
    // Nights go by quickly once everyone has gone home
    let night = this.t >= 21.0 || this.t < 8.5;
    let hours = seconds * 12.5 / setting("day_seconds") * if night && this.folk.len() == 0 { 9.0 } else { 1.0 };
    let was = this.t;
    this.t += hours;
    if this.t >= 24.0 { this.t -= 24.0; this.new_day(); }
    this.folk.walk(this.rows, seconds);
    if this.crew.len() > 0 { this.crew.walk(this.rows, seconds); }
    for n in this.rides { this.work(n, seconds); }
    let i = this.folk.len() - 1;
    while i >= 0 { let st = this.folk[i].st; if st != "ride" && (this.folk[i].to == () || (st != "walk" && st != "look" && st != "home")) { this.mind(i, seconds); } i -= 1; }
    for i in 0..this.crew.len() { this.help(i, seconds); }
    this.tick += hours;
    if this.tick > 0.04 {
        for i in 0..this.folk.len() { this.needs(i, this.tick); if this.folk[i].wish_t > 0.0 { this.folk[i].wish_t -= this.tick * setting("day_seconds") / 12.5; if this.folk[i].wish_t <= 0.0 { this.folk[i].wish = ""; } } }
        this.tick = 0.0;
        this.check_goal();
    }
    this.next_goo -= seconds;
    if this.next_goo <= 0.0 {
        this.next_goo = 0.7 + random() * 1.1;
        if (this.invited ?? 0) > 0 && this.t > 8.8 && this.t < 18.0 && this.folk.len() < setting("crowd") { this.invited -= 1; this.next_goo = 0.35; let one = this.new_goo(); one.c = 80.0; this.folk.push(one); return; }
        if this.t > 8.8 && this.t < 19.8 && this.folk.len() < min(this.draws().to_int(), setting("crowd") - 24 + min(this.star, 4) * 6) { let one = this.new_goo(); this.folk.push(one); }
    }
}
fn new_day() {
    this.day += 1;
    if this.earned > 0 { this.avg = if this.avg < 1.0 { this.earned * 1.0 } else { between(this.avg, this.earned * 1.0, 0.5) }; this.say_so("Yesterday the park earned " + counted(short(this.earned), "coin")); }
    this.earned = 0;
    for i in 0..this.places.len() { this.places[i].got = 0; this.places[i].served = 0; }
    this.missed = #{ food: 0, drink: 0, rest: 0, ride: 0 };
}

fn finished() { false }
fn status() { "Day " + this.day + ", " + this.star + (if this.star == 1 { " star, " } else { " stars, " }) + counted(this.folk.len(), "visitor") }

/* ---- Drawing: things made once ---- */

// A round roof with stripes and a ball on its top
fn tent(x, y, z, w, h, a, b) {
    put_can(x, y + h / 2.0, z, w, h, a, 0.08);
    for i in 0..8 { let q = i * tau() / 8.0; put_ball(x + cos(q) * w * 0.47, y + 0.02, z + sin(q) * w * 0.47, w * 0.17, if i % 2 == 0 { b } else { a }); }
    put_ball(x, y + h, z, w * 0.13, b);
}

fn thing_model(k) {
    let name = "thing " + k;
    if !model(name) { return name; }
    switch k {
        "bench" => { for i in 0..3 { put_box(0, 0.24, -0.12 + i * 0.13, 0.86, 0.06, 0.1, "bench", 0.02); } for i in 0..2 { put_box(0, 0.38 + i * 0.13, -0.24, 0.86, 0.1, 0.05, "bench", 0.02); } for s in [-1, 1] { put_box(s * 0.34, 0.12, 0.0, 0.07, 0.24, 0.36, "steel"); put_box(s * 0.34, 0.36, -0.27, 0.07, 0.3, 0.05, "steel"); } }
        "flowers" => {
            solid_can(#{ y: 0.09, w: 0.86, h: 0.18, color: "stone2", round: 0.05 });
            solid_ball(#{ y: 0.2, w: 0.76, h: 0.24, color: "leaves", look: "grass" });
            for i in 0..7 { let q = i * tau() / 6.0; let r = if i == 6 { 0.0 } else { 0.25 }; put_ball(cos(q) * r, 0.36, sin(q) * r, 0.19, ["rose", "gold", "g4", "rose", "gold", "g4", "light"][i]); }
        }
        "lamp" => { put_can(0, 0.05, 0, 0.3, 0.1, "trim"); put_can(0, 0.7, 0, 0.08, 1.3, "trim"); solid_ball(#{ y: 1.42, size: 0.32, color: "lampglow", look: "glow" }); put_can(0, 1.62, 0, 0.26, 0.1, "trim", 0.3); }
        "fountain" => {
            put_can(0, 0.13, 0, 0.98, 0.26, "stone2"); solid_can(#{ y: 0.24, w: 0.82, h: 0.08, color: "water", look: "jelly" }); put_can(0, 0.4, 0, 0.16, 0.5, "stone"); put_can(0, 0.64, 0, 0.5, 0.1, "stone2", 1.25);
            for i in 0..6 { let q = i * tau() / 6.0; solid_ball(#{ x: cos(q) * 0.22, y: 0.76, z: sin(q) * 0.22, w: 0.12, h: 0.3, color: "water", look: "jelly" }); } solid_ball(#{ y: 0.98, w: 0.2, h: 0.4, color: "water", look: "jelly" });
        }
        "buns" | "slush" | "balloons" | "ice" => {
            let look = switch k { "buns" => ["g7", "cream"], "slush" => ["g0", "light"], "balloons" => ["g4", "gold"], _ => ["rose", "light"] };
            put_box(0, 0.24, 0.05, 0.84, 0.48, 0.6, look[0], 0.06); put_box(0, 0.5, 0.12, 0.94, 0.07, 0.6, look[1], 0.03);
            for s in [-1, 1] { put_can(s * 0.4, 0.72, 0.3, 0.05, 0.6, "steel"); put_can(s * 0.4, 0.72, -0.24, 0.05, 0.6, "steel"); }
            for i in 0..5 { put_box(-0.4 + i * 0.2, 1.05, 0.08, 0.2, 0.1, 0.84, if i % 2 == 0 { look[0] } else { look[1] }, 0.03); put_ball(-0.4 + i * 0.2, 1.0, 0.48, 0.2, if i % 2 == 0 { look[0] } else { look[1] }); }
            switch k {
                "buns" => { solid_ball(#{ y: 1.32, w: 0.52, h: 0.34, color: "bun" }); put_can(0, 1.24, 0, 0.56, 0.06, "leaves"); put_can(0, 1.17, 0, 0.5, 0.1, "bun"); }
                "slush" => { solid_can(#{ y: 1.35, w: 0.3, h: 0.46, top: 1.3, color: "g0", look: "jelly" }); put_can(0.05, 1.68, 0, 0.05, 0.4, "rose"); put_ball(0, 1.58, 0, 0.34, "light"); }
                "balloons" => for i in 0..4 { let q = i * 1.7; put_can(cos(q) * 0.1, 1.35, sin(q) * 0.1, 0.02, 0.6, "light"); solid_ball(#{ x: cos(q) * 0.24, y: 1.7 + i % 2 * 0.16, z: sin(q) * 0.24, w: 0.32, h: 0.38, color: ["g7", "g0", "g6", "g2"][i], look: "jelly" }); }
                _ => { solid_can(#{ y: 1.3, w: 0.08, h: 0.42, top: 4.0, color: "bun" }); put_ball(0, 1.6, 0, 0.4, "rose"); put_ball(0, 1.82, 0, 0.3, "cream"); put_ball(0, 1.99, 0, 0.1, "g7"); }
            }
        }
        "round" => { put_can(0, 0.1, 0, 1.92, 0.2, "trim"); put_can(0, 0.22, 0, 1.78, 0.06, "cream"); put_can(0, 0.85, 0, 0.3, 1.3, "gold"); tent(0, 1.5, 0, 1.96, 0.62, "rose", "cream"); }
        "cups" => { put_can(0, 0.09, 0, 1.94, 0.18, "g4"); put_can(0, 0.19, 0, 1.78, 0.05, "cream"); put_can(0, 0.4, 0, 0.26, 0.42, "gold"); put_ball(0, 0.68, 0, 0.3, "rose"); }
        "wheel" => { put_box(0, 0.06, 0, 2.7, 0.12, 1.5, "trim", 0.04); for s in [-1, 1] { for t in [-1, 1] { solid_can(#{ x: t * 0.42, y: 0.98, z: s * 0.36, w: 0.13, h: 2.0, color: "trim2", roll: -t * 24 }); } } solid_can(#{ y: 1.9, w: 0.2, h: 0.95, color: "gold", tilt: 90 }); }
        "plop" => { put_box(0, 0.1, 0, 1.8, 0.2, 1.8, "trim", 0.06); put_box(0, 2.2, 0, 0.42, 4.2, 0.42, "trim2", 0.05); for i in 0..5 { put_box(0, 0.6 + i * 0.85, 0, 0.46, 0.2, 0.46, "gold"); } put_ball(0, 4.45, 0, 0.6, "rose"); solid_star(#{ y: 4.95, w: 0.5, h: 0.5, d: 0.16, color: "gold" }); }
        _ => {}
    }
    end_model();
    name
}
// What turns, or goes up and down, on a ride
// What shows that a ride or shop was made better: gold posts at its corners, then flags on them, then lights between them
fn trim_model(w, d, lv) {
    let name = "trim " + w + " " + d + " " + lv;
    if !model(name) { return name; }
    let x = w / 2.0 - 0.06; let z = d / 2.0 - 0.06; let high = if w > 1 { 1.1 } else { 0.8 }; let at = [[-x, z], [x, z], [x, -z], [-x, -z]];
    for i in 0..4 {
        solid_can(#{ x: at[i][0], y: high / 2.0, z: at[i][1], w: 0.07, h: high, color: "gold" }); solid_ball(#{ x: at[i][0], y: high + 0.05, z: at[i][1], size: 0.17, color: "gold" });
        if lv > 1 { solid_block(#{ x: at[i][0] + 0.15, y: high - 0.12, z: at[i][1], w: 0.24, h: 0.17, d: 0.03, round: 0.01, color: ["g0", "g2", "g4", "g5"][i] }); }
        if lv > 2 { let q = at[(i + 1) % 4]; let many = if w > 1 { 7 } else { 4 }; for k in 1..many { let t = k * 1.0 / many; solid_ball(#{ x: between(at[i][0], q[0], t), y: high - sin(t * 3.14159) * 0.2, z: between(at[i][1], q[1], t), size: 0.1, color: "#ffe9a0", look: "glow" }); } }
    }
    end_model(); name
}
fn moving_model(k) {
    let name = "moving " + k;
    if !model(name) { return name; }
    switch k {
        "round" => for i in 0..6 { let q = i * tau() / 6.0; let x = cos(q) * 0.66; let z = sin(q) * 0.66; put_can(x, 0.86, z, 0.045, 1.25, "gold"); solid_ball(#{ x: x, y: 0.42, z: z, w: 0.34, h: 0.26, color: "g" + i, look: "jelly" }); }
        "cups" => for i in 0..3 { let q = i * tau() / 3.0; let x = cos(q) * 0.56; let z = sin(q) * 0.56; put_can(x, 0.38, z, 0.52, 0.34, ["rose", "g0", "gold"][i], 1.25); put_can(x, 0.52, z, 0.68, 0.06, "light"); put_ball(x + cos(q) * 0.36, 0.4, z + sin(q) * 0.36, 0.17, "light"); }
        "wheel" => { for s in [-1, 1] { for i in 0..16 { let q = i * tau() / 16.0; solid_block(#{ x: cos(q) * 1.4, y: sin(q) * 1.4, z: s * 0.24, w: 0.1, h: 0.56, d: 0.07, roll: -q * 57.29578, color: if i % 2 == 0 { "trim" } else { "gold" } }); } for i in 0..4 { solid_block(#{ z: s * 0.24, w: 0.06, h: 2.76, d: 0.05, roll: i * 45, color: "light" }); } } }
        "plop" => { put_box(0, 0, 0, 0.78, 0.3, 0.78, "g7", 0.08); solid_can(#{ y: -0.1, w: 1.35, h: 0.1, color: "gold" }); }
        _ => {}
    }
    end_model();
    name
}
fn gondola_model(i) { let name = "gondola " + i; if model(name) { put_can(0, 0.0, 0, 0.46, 0.22, "g" + i, 1.15); put_can(0, 0.34, 0, 0.03, 0.5, "light"); put_can(0, 0.6, 0, 0.56, 0.16, "g" + i, 0.15); end_model(); } name }
fn car_model(paint) {
    let name = "car " + paint;
    if model(name) {
        let c = content("paints")[paint];
        solid_block(#{ y: 0.17, w: 0.56, h: 0.2, d: 0.82, round: 0.08, color: c[0] });
        put_box(0, 0.36, -0.36, 0.52, 0.34, 0.1, c[0], 0.05); put_box(0, 0.29, 0.34, 0.54, 0.16, 0.14, c[0], 0.05);
        for s in [-1, 1] { put_box(s * 0.27, 0.27, 0.0, 0.05, 0.14, 0.76, c[1], 0.02); put_can(s * 0.25, 0.06, 0.26, 0.1, 0.12, "ink"); put_can(s * 0.25, 0.06, -0.26, 0.1, 0.12, "ink"); }
        end_model();
    }
    name
}
fn nose_model(paint) {
    let name = "nose " + paint;
    if model(name) {
        let c = content("paints")[paint];
        solid_ball(#{ y: 0.18, z: 0.38, w: 0.56, h: 0.34, d: 0.66, color: c[0] });
        solid_star(#{ y: 0.24, z: 0.69, w: 0.26, h: 0.26, d: 0.08, color: "gold" });
        end_model();
    }
    name
}
fn ring_model(paint) { let name = "ring " + paint; if model(name) { let c = content("paints")[paint]; for i in 0..8 { let q = i * tau() / 8.0; solid_ball(#{ x: cos(q) * 0.2, y: 0.09, z: sin(q) * 0.2, size: 0.2, color: if i % 2 == 0 { c[0] } else { "light" } }); } put_can(0, 0.05, 0, 0.36, 0.06, "light"); end_model(); } name }

// A whole coaster or slide, with its station
fn way_model(p) {
    let name = "way " + p.k + p.paint + " " + p.code;
    let way = lay(p.k, p.code);
    if !model(name) { return name; }
    let c = content("paints")[p.paint];
    let z = front();
    if p.k == "coaster" {
        solid_track(way, #{ wide: 0.46, rail: 0.1, color: c[0], floor: c[1], look: "jelly", ties: 0.7, tie: c[2], legs: 2.1, leg: c[2] });
        put_box(4.4, 0.18, z + 0.72, 4.4, 0.36, 0.78, "trim2", 0.05); put_box(4.4, 0.38, z + 0.72, 4.4, 0.06, 0.7, "cream");
        put_box(4.4, 0.18, z - 0.62, 4.4, 0.36, 0.5, "trim2", 0.05);
        for x in [2.35, 6.05] { for s in [-0.72, 0.98] { put_can(x, 1.25, z + s, 0.12, 2.1, "light"); put_ball(x, 2.36, z + s, 0.2, "gold"); } }
        put_box(4.2, 2.42, z + 0.12, 4.1, 0.12, 2.2, fade(c[0], 0.55), 0.05);
        for i in 0..7 { put_ball(2.25 + i * 0.65, 2.34, z + 1.18, 0.26, if i % 2 == 0 { c[0] } else { c[1] }); }
    } else {
        solid_track(way, #{ wide: 0.62, rail: 0.11, color: c[0], floor: c[1], look: "jelly", walls: 0.3, legs: 2.1, leg: c[2] });
        z = -1.9;
        for x in [2.25, 3.75] { for s in [-0.75, 0.75] { put_can(x, 3.2, z + s, 0.14, 6.4, c[2]); } }
        put_box(3.0, 4.52, z, 1.8, 0.14, 1.7, "trim", 0.04);
        for i in 0..11 { put_box(3.0, 0.3 + i * 0.4, z + 0.8, 0.8, 0.07, 0.16, "trim2"); }
        for s in [-0.4, 0.4] { put_box(3.0 + s, 2.3, z + 0.86, 0.08, 4.5, 0.08, "trim"); }
        for y in [1.5, 3.0] { put_box(3.0, y, z - 0.75, 1.5, 0.08, 0.08, "trim"); for s in [-0.75, 0.75] { put_box(3.0 + s, y, z, 0.08, 0.08, 1.5, "trim"); } }
        tent(3.0, 6.4, z, 2.3, 0.95, c[0], "cream");
        solid_can(#{ x: 10, y: 0.16, z: z, w: 2.6, h: 0.32, color: "trim2", round: 0.08 }); solid_can(#{ x: 10, y: 0.3, z: z, w: 2.26, h: 0.1, color: "pool", look: "jelly" });
        for i in 0..5 { let q = i * 1.3; solid_ball(#{ x: 10 + cos(q) * 0.7, y: 0.36, z: z + sin(q) * 0.7, size: 0.16 + i % 2 * 0.1, color: "pool", look: "jelly" }); }
    }
    for m in shape_of(p.k, p.code).marks {
        if m[0] == "f" { let d = m[1] + 0.3; while d < m[2] { let a = track_at(way, d); for s in [-1, 1] { solid_block(#{ x: a.x + a.right[0] * s * 0.12 + a.up[0] * 0.06, y: a.y + a.right[1] * s * 0.12 + a.up[1] * 0.06, z: a.z + a.right[2] * s * 0.12 + a.up[2] * 0.06, w: 0.3, h: 0.05, d: 0.12, turn: a.turn + s * 32, tilt: a.tilt, roll: a.roll, color: "gold", look: "glow" }); } d += 0.42; } }
        if m[0] == "w" || m[0] == "b" {
            let x = m[3] + cos(m[6]) * 2.2; let zz = m[5] + sin(m[6]) * 2.2; let turn = -m[6] * 57.29578;
            if m[0] == "w" {
                solid_ball(#{ x: x, y: m[4] - 0.24, z: zz, w: 3.5, h: 0.86, d: 1.9, turn: turn, color: "pool", look: "jelly" });
                for i in 0..6 { let q = i * tau() / 6.0; let a = cos(q) * 1.6; let b = sin(q) * 0.85; solid_ball(#{ x: x + cos(m[6]) * a - sin(m[6]) * b, y: m[4] - 0.1, z: zz + sin(m[6]) * a + cos(m[6]) * b, size: 0.36, color: "pool", look: "jelly" }); }
                if m[4] > 0.8 { put_can(x, (m[4] - 0.55) / 2.0, zz, 0.5, m[4] - 0.55, c[2]); }
            } else { for s in [1.25, 3.75] { solid_ball(#{ x: m[3] + cos(m[6]) * s, y: m[4] + 0.22, z: m[5] + sin(m[6]) * s, w: 1.05, h: 0.62, d: 0.8, turn: turn, color: "g2", look: "jelly" }); } }
        }
    }
    end_model();
    name
}

fn path_model(rows) {
    let name = "paths";
    for r in rows { name += r; }
    if !model(name) { return name; }
    for z in 0..8 {
        let x = 0;
        while x < 48 {
            if rows[z][x] != '.' { x += 1; continue; }
            let from = x;
            while x < 48 && rows[z][x] == '.' { x += 1; }
            solid_block(#{ x: (from + x) / 2.0, y: -0.02, z: z + 0.5, w: x - from + 0.12, h: 0.14, d: 1.12, color: "stone2" });
            solid_block(#{ x: (from + x) / 2.0, y: 0.0, z: z + 0.5, w: x - from - 0.02, h: 0.14, d: 1.0, color: "stone", look: "stone" });
        }
    }
    end_model();
    name
}
fn edge_model(star) {
    let name = "edges " + star;
    if !model(name) { return name; }
    let low = if star > 3 { 0.0 } else { 16.0 };
    let high = if star > 1 { 48.0 } else { 32.0 };
    let mid = (low + high) / 2.0;
    let wall = |x, z, w, d| solid_block(#{ x: x, y: 0.26, z: z, w: w, h: 0.62, d: d, round: 0.16, color: "hedge", look: "grass" });
    wall.call(mid, -12.4, high - low + 0.8, 0.5);
    for x in [low - 0.3, high + 0.3] { wall.call(x, -2.0, 0.5, 20.9); }
    wall.call((low + 22.4) / 2.0, 8.4, 22.4 - low, 0.5); wall.call((high + 25.6) / 2.0, 8.4, high - 25.6, 0.5);
    // The gate, and the road up to it
    for s in [-1, 1] { put_can(24 + s * 1.45, 0.9, 8.4, 0.42, 1.8, "rose"); put_can(24 + s * 1.45, 1.86, 8.4, 0.54, 0.14, "cream"); put_ball(24 + s * 1.45, 2.14, 8.4, 0.46, "gold"); }
    for i in 0..7 { let q = i / 6.0 * 3.14159; put_ball(24 - cos(q) * 1.45, 1.95 + sin(q) * 0.72, 8.4, 0.4, if i % 2 == 0 { "rose" } else { "cream" }); }
    solid_block(#{ x: 24, y: -0.02, z: 14, w: 2.3, h: 0.14, d: 11.6, color: "stone2" }); solid_block(#{ x: 24, y: 0.0, z: 14, w: 2.0, h: 0.14, d: 11.6, color: "stone", look: "stone" });
    // Woods outside, and on land that isn't open yet
    for i in 0..46 {
        let x = -8.0 + luck(i) * 64.0; let z = -21.0 + luck(i + 60) * 36.0;
        if x > low - 1.2 && x < high + 1.2 && z > -13.6 && z < 9.8 { continue; }
        if abs(x - 24.0) < 2.6 && z > 7.0 { continue; }
        solid_tree(#{ x: x, y: 0, z: z, w: 1.7 + luck(i + 9) * 1.0, h: 2.6 + luck(i + 21) * 1.4, color: if i % 3 == 0 { "leaves2" } else { "leaves" }, trunk: "trunk", seed: i, kind: if i % 5 == 0 { "pine" } else { "leafy" } });
    }
    end_model();
    name
}

/* ---- Drawing: what moves ---- */

// Where somebody on a ride sits: x, y (their foot), z, and which way they face
fn seat_at(p, seat) {
    let mx = p.x + p.w / 2.0; let mz = p.z + p.d / 2.0;
    let q = turn_of(p);
    switch p.k {
        "round" => { let a = seat * tau() / 6.0 + q; [mx + cos(a) * 0.66, 0.5, mz + sin(a) * 0.66, -a * 57.3] }
        "cups" => { let a = (seat % 3) * tau() / 3.0 + q; let e = q * 2.0 + seat / 3 * 3.14; [mx + cos(a) * 0.56 + cos(e) * 0.13, 0.36, mz + sin(a) * 0.56 + sin(e) * 0.13, -e * 57.3 + 90.0] }
        "wheel" => { let a = seat * tau() / 8.0 + q; [mx + cos(a) * 1.4, 1.9 + sin(a) * 1.4 - 0.62, mz, 0.0] }
        _ => { let a = seat * tau() / 6.0; [mx + cos(a) * 0.52, plop_at(p) + 0.02, mz + sin(a) * 0.52, 90.0 - a * 57.3] }
    }
}
fn turn_of(p) { if p.st != "run" { return 0.0; } let t = p.wait / long_of(p.k); let e = if t < 0.15 { t * t / 0.255 } else if t > 0.85 { 1.0 - (1.0 - t) * (1.0 - t) / 0.255 } else { (t - 0.075) / 0.85 }; e * tau() * switch p.k { "wheel" => 2.0, "cups" => 4.0, _ => 3.0 } }
fn plop_at(p) {
    if p.st != "run" { return 0.45; }
    let t = p.wait / 7.5;
    if t < 0.62 { 0.45 + soft(t / 0.62) * 3.2 } else if t < 0.7 { 3.65 } else if t < 0.8 { let f = (t - 0.7) / 0.1; 3.65 - f * f * 3.1 } else { 0.55 + abs(sin((t - 0.8) * 31.4)) * (1.0 - t) * 3.0 - 0.1 * (t - 0.8) * 5.0 }
}
fn color_of(f) { "g" + f.look % 8 }
fn wears_of(f) { let list = []; let n = f.look % 23; if n < 9 { list.push(["party_hat", "straw_hat", "beanie", "bow", "top_hat", "sprout", "headphones", "flowers", "glasses"][n]); } if f.wr != "" { list.push(f.wr); } list }
fn mood_of(f) { if f.wish == "dizzy" { "dizzy" } else if f.wish == "joy" { "joy" } else if f.c < 22.0 || (f.st == "queue" && f.t > 24.0) { "angry" } else if f.c < 40.0 { "sad" } else if f.c > 72.0 { "joy" } else { "happy" } }
fn draw_goo(f, x, y, z, turn, mood) { solid_goo(#{ name: "v" + f.id, x: x, y: y, z: z, size: 0.44 + (f.look % 5) * 0.02, color: color_of(f), mood: mood, turn: turn, wears: wears_of(f) }); }

fn queue_at(k, x, d, look, i) {
    if is_track(k) { return [x + 3.0 + i * 0.36, -0.36, 0.0]; }
    [d[0] - look[0] * 0.38 + look[1].abs() * (i * 0.34 - 0.3), d[1] - look[1] * 0.38 + look[0].abs() * (i * 0.34 - 0.3), 0.0]
}

// Cars, or rings, on their way, with whoever is in them
fn draw_train(p, d, riders, hide_first) {
    let way = lay(p.k, p.code);
    let long = track_long(way);
    let slide = p.k == "slide";
    for c in 0..p.cars {
        let e = d - c * 0.92;
        if slide { e = max(e, 0.1 + (p.cars - c) * 0.05); } else if e < 0.0 { e += long; }
        let at = track_at(way, e);
        let x = p.x + at.x;
        if slide { solid_model(ring_model(p.paint), #{ x: x + at.up[0] * 0.03, y: at.y + at.up[1] * 0.03, z: at.z + at.up[2] * 0.03, turn: at.turn, tilt: at.tilt, roll: at.roll }); }
        else {
            let place = #{ x: x, y: at.y, z: at.z, turn: at.turn, tilt: at.tilt, roll: at.roll };
            solid_model(car_model(p.paint), place);
            if c == 0 { solid_model(nose_model(p.paint), place); }
        }
        if hide_first && c == 0 { continue; }
        let seats = if slide { 1 } else { 2 };
        for s in 0..seats {
            let n = c * seats + s;
            if n >= riders.len() { continue; }
            let f = riders[n];
            let side = if slide { 0.0 } else { s * 0.24 - 0.12 };
            let up = if slide { 0.3 } else { 0.42 };
            let h = 0.42;
            solid_goo(#{ name: "v" + f.id, x: x + at.right[0] * side + at.up[0] * up, y: at.y + at.right[1] * side + at.up[1] * up - h / 2.0, z: at.z + at.right[2] * side + at.up[2] * up, size: h, color: color_of(f), mood: if at.ahead[1] < -0.3 || at.up[1] < 0.0 { if f.brave > 6.0 { "joy" } else { "surprised" } } else { "joy" }, turn: at.turn, tilt: at.tilt, roll: at.roll, loose: 0.3, wears: wears_of(f) });
        }
    }
}
fn riders_of(p) { let all = []; for id in p.on { let f = this.folk.place_of("id", id); if f >= 0 { all.push(this.folk[f]); } } all }

fn draw_still(low, high) {
    let made = [];
    for s in this.still {
        if s[1] < low - 0.5 || s[1] > high + 0.5 { continue; }
        if s[0] == "" { solid_tree(#{ x: s[1], y: 0, z: s[2], w: 1.15, h: 1.75, color: if s[5] % 2 == 0 { "leaves" } else { "leaves2" }, trunk: "trunk", seed: s[5] % 97 }); continue; }
        if !made.contains(s[6]) { made.push(s[6]); thing_model(s[6]); }
        solid_model(s[0], #{ x: s[1], y: 0, z: s[2], turn: s[3], size: if this.time - s[4] < 1.0 { grow("made" + s[5]) } else { 1.0 } });
    }
}
fn draw_places(low, high, hide) {
    for n in this.busy {
        let p = this.places[n];
        if p.x + p.w < low || p.x > high { continue; }
        if is_track(p.k) {
            solid_model(way_model(p), #{ x: p.x, y: 0, z: 0 });
            if p.id != hide && p.open { this.draw_train(p, if p.st == "run" { p.far + stands(p.k) } else { stands(p.k) }, this.riders_of(p), false); }
            continue;
        }
        let mx = p.x + p.w / 2.0; let mz = p.z + p.d / 2.0;
        let size = if this.time - p.made < 1.0 { grow("made" + p.id) } else { 1.0 };
        let turn = if p.w == 1 { facing(p.look) } else { 0 };
        solid_model(thing_model(p.k), #{ x: mx, y: 0, z: mz, turn: turn, size: size });
        if better_of(p) > 0 { solid_model(trim_model(p.w, p.d, better_of(p)), #{ x: mx, y: 0, z: mz, size: size }); }
        switch p.k {
            "round" | "cups" => solid_model(moving_model(p.k), #{ x: mx, y: 0, z: mz, turn: -turn_of(p) * 57.29578, size: size }),
            "wheel" => { let q = turn_of(p); solid_model(moving_model("wheel"), #{ x: mx, y: 1.9, z: mz, roll: -q * 57.29578, size: size }); for i in 0..8 { let a = i * tau() / 8.0 + q; solid_model(gondola_model(i), #{ x: mx + cos(a) * 1.4 * size, y: 1.9 + sin(a) * 1.4 * size - 0.6, z: mz, size: size }); } }
            "plop" => solid_model(moving_model("plop"), #{ x: mx, y: plop_at(p), z: mz, size: size }),
            "buns" | "slush" | "balloons" | "ice" => { let a = turn / 57.29578; solid_goo(#{ name: "seller" + p.id, x: mx - sin(a) * 0.12, y: 0.3, z: mz - cos(a) * 0.12, size: 0.46, color: "g" + (p.id * 3) % 8, mood: "happy", turn: turn, wears: ["chef_hat"] }); }
            _ => {}
        }
        if p.st == "broken" { for i in 0..3 { let t = (this.time * 0.6 + i / 3.0) % 1.0; solid_ball(#{ x: mx + sin(i * 2.0 + t * 2.0) * 0.3, y: 1.0 + t * 1.6, z: mz, size: 0.25 + t * 0.5, color: fade("shade", 0.5 * (1.0 - t)) }); } }
    }
}
fn draw_folk(low, high, hide) {
    for f in this.folk {
        if f.x < low - 1.0 || f.x > high + 1.0 { continue; }
        switch f.st {
            "ride" => { let n = this.at_place(f.at); if n >= 0 && !is_track(this.places[n].k) { let at = seat_at(this.places[n], f.seat); draw_goo(f, at[0], at[1], at[2], at[3], "joy"); } }
            "queue" => { let n = this.at_place(f.at); if n < 0 || this.places[n].door == () { continue; } let at = queue_at(this.places[n].k, this.places[n].x, this.places[n].door, this.places[n].look, max(this.places[n].q.index_of(f.id), 0)); let name = "v" + f.id; draw_goo(f, glide(name + "x", at[0]), 0.07, glide(name + "z", at[1]), at[2], mood_of(f)); }
            "sit" => { let n = this.at_place(f.at); if n < 0 { continue; } let look = this.places[n].look; let a = f.seat * 0.36 - 0.18; draw_goo(f, this.places[n].x + 0.5 + look[1].abs() * a, 0.27, this.places[n].z + 0.5 + look[0].abs() * a, facing(look), "happy"); }
            "buy" => { let n = this.at_place(f.at); let turn = if n < 0 { 180 } else { let l = this.places[n].look; if l[0] != 0 { -l[0] * 90 } else if l[1] < 0 { 0 } else { 180 } }; draw_goo(f, f.x, 0.07, f.z, turn, mood_of(f)); }
            _ => draw_goo(f, f.x, 0.07, f.z, f.turn, mood_of(f))
        }
    }
    for h in this.crew { solid_goo(#{ name: "crew" + h.id, x: h.x, y: 0.07, z: h.z, size: 0.5, color: h.k, mood: "happy", turn: h.turn, wears: if h.k == "sweep" { #{ bow_tie: "light", straw_hat: "" } } else { #{ helmet: "", backpack: "" } } }); }
    for m in this.mess { solid_ball(#{ x: m[0], y: 0.08, z: m[1], w: 0.5, h: 0.09, d: 0.4, turn: m[2] * 3, color: "mess", look: "jelly" }); solid_ball(#{ x: m[0] + 0.22, y: 0.08, z: m[1] + 0.1, w: 0.2, h: 0.07, color: "mess", look: "jelly" }); }
}
// Everything in the park between two places along it. In a park so full that it's more than can be drawn, what's least
// missed goes first: flowers, trees, and benches
fn draw_park(low, high, seen, hide) {
    try { this.draw_places(low, high, hide); this.draw_folk(low + seen, high - seen, hide); this.draw_still(low, high); } catch { }
}
fn draw_ground() { solid_block(#{ x: 24, y: -0.52, z: -4, w: 190, h: 1.0, d: 150, color: "grass", look: "grass" }); }

/* ---- Drawing: over the scene ---- */

fn coins_text(n, x, y, size, color) { picture("coin", x, y - size * 0.55, size * 1.1, size * 1.1, "light", 0); text_left(short(n), x + size * 1.3, y, size, color); }
fn draw_icon(name, x, y, size) {
    if ["flower", "leaf", "drop", "sun", "cross", "star", "bolt", "heart"].contains(name) { sign(name, x, y, size, size, switch name { "flower" => "rose", "leaf" => "leaves", "drop" => "g0", "cross" | "heart" => "g7", _ => "gold" }); }
    else { picture(name, x, y, size, size, "light", 0); }
}
fn draw_note(y) {
    if this.note_time <= 0.0 || this.note == "" { return; }
    let part = min(this.note_time * 4.0, 1.0);
    let w = min(this.note.len() * 0.0215 + 0.08, 0.94);
    rect(0.5 - w / 2.0, y, w, 0.068, 0.034, fade("ink", 0.88 * part)); text(this.note, 0.5, y + 0.035, fits(this.note, w - 0.04, 0.038), fade("light", part));
}
fn draw_top() {
    rect(0.03, 0.025, 0.27, 0.085, 0.042, "shade");
    coins_text(this.coins, 0.048, 0.069, 0.05, "light");
    rect(0.317, 0.03, 0.31, 0.075, 0.037, fade("shade", 0.8));
    draw_rank(this.star, 5, 0.36, 0.068, 0.056);
    rect(0.655, 0.025, 0.315, 0.085, 0.042, "shade");
    goo(#{ name: "many", x: 0.668, y: 0.036, size: 0.062, color: "g0", mood: "happy" });
    text_left("" + this.folk.len(), 0.738, 0.069, 0.046, "light");
    goo(#{ name: "cheer", x: 0.82, y: 0.036, size: 0.062, color: if this.mood > 58.0 { "g2" } else if this.mood > 40.0 { "g3" } else { "g7" }, mood: if this.mood > 72.0 { "joy" } else if this.mood > 52.0 { "happy" } else if this.mood > 36.0 { "worried" } else { "sad" } });
    text_left("" + this.mood.to_int(), 0.89, 0.069, 0.046, "light");
    let goal = this.goal_now();
    draw_goal_card(goal, this.goal_at(goal), this.goal, 0.122, "star");
    // The time, as the sun going over
    let h = this.t.to_int();
    rect(0.77, 0.222, 0.2, 0.062, 0.031, "shade");
    sign(if h > 6 && h < 19 { "sun" } else { "moon" }, 0.782, 0.232, 0.042, 0.042, if h > 6 && h < 19 { "gold" } else { "cream" });
    text(hour_words(this.t), 0.895, 0.255, 0.036, "light");
    this.draw_note(0.222 + if this.note.len() > 30 { 0.19 } else { 0.0 });
}
fn plate(b, color) { let down = if pressing(b.id) { 0.004 } else { 0.0 }; rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - down * 2.0, min(0.036, b.h * 0.3), color); }

fn draw_bar(spots) {
    for b in spots {
        let mid = b.y + b.h / 2.0;
        switch b.id {
            "zoom" => { plate(b, "shade"); ring(b.x + 0.034, b.y + 0.018, 0.045, 0.045, 0.009, "light"); line(b.x + 0.073, b.y + 0.058, b.x + 0.088, b.y + 0.075, 0.012, "light"); line(b.x + 0.046, b.y + 0.0405, b.x + 0.067, b.y + 0.0405, 0.007, "light"); if this.far { line(b.x + 0.0565, b.y + 0.03, b.x + 0.0565, b.y + 0.051, 0.007, "light"); } }
            "build" => { plate(b, "build"); sign("cross", b.x + 0.03, mid - 0.027, 0.054, 0.054, "light", 45); text("Build", b.x + 0.185, mid, 0.05, "light"); }
            "rides" => { plate(b, "ridec"); picture("coaster", b.x + 0.022, mid - 0.036, 0.074, 0.074, "light", 0); text("Rides", b.x + 0.195, mid, 0.05, "light"); }
            "help" => { plate(b, "good"); goo(#{ name: "helper", x: b.x + 0.036, y: mid - 0.042, size: 0.08, color: "sweep", mood: "happy" }); }
            "fast" => { plate(b, if this.fast { "good" } else { "button" }); for i in 0..if this.fast { 3 } else { 2 } { sign("arrow", b.x + 0.022 + i * 0.03, mid - 0.021, 0.042, 0.042, "light"); } }
            _ => {}
        }
    }
}
// What each piece of track looks like
fn piece_icon(c, x, y, s, color) {
    let p = |px, py| [x + px * s, y + py * s];
    switch c {
        "s" => { tube([p.call(0.5, 0.95), p.call(0.5, 0.35)], s * 0.16, color); sign("arrow", x + s * 0.26, y - s * 0.02, s * 0.48, s * 0.48, color, -90); }
        "l" => { tube([p.call(0.74, 0.95), p.call(0.74, 0.42), p.call(0.4, 0.42)], s * 0.16, color); sign("arrow", x + s * 0.0, y + s * 0.18, s * 0.48, s * 0.48, color, 180); }
        "r" => { tube([p.call(0.26, 0.95), p.call(0.26, 0.42), p.call(0.6, 0.42)], s * 0.16, color); sign("arrow", x + s * 0.52, y + s * 0.18, s * 0.48, s * 0.48, color, 0); }
        "u" => { line(x + s * 0.08, y + s * 0.86, x + s * 0.62, y + s * 0.38, s * 0.16, color); sign("arrow", x + s * 0.46, y + s * 0.02, s * 0.52, s * 0.52, color, -42); }
        "d" => { line(x + s * 0.08, y + s * 0.14, x + s * 0.62, y + s * 0.62, s * 0.16, color); sign("arrow", x + s * 0.46, y + s * 0.46, s * 0.52, s * 0.52, color, 42); }
        "o" => { ring(x + s * 0.16, y + s * 0.06, s * 0.68, s * 0.72, s * 0.14, color); line(x, y + s * 0.84, x + s, y + s * 0.84, s * 0.14, color); }
        "f" => sign("bolt", x + s * 0.1, y, s * 0.8, s, color),
        "b" => tube([p.call(0.0, 0.8), p.call(0.14, 0.72), p.call(0.27, 0.25), p.call(0.4, 0.72), p.call(0.5, 0.8), p.call(0.6, 0.72), p.call(0.73, 0.25), p.call(0.86, 0.72), p.call(1.0, 0.8)], s * 0.14, color),
        "w" => { sign("drop", x + s * 0.28, y, s * 0.44, s * 0.6, color); sign("drop", x, y + s * 0.3, s * 0.26, s * 0.36, color); sign("drop", x + s * 0.74, y + s * 0.3, s * 0.26, s * 0.36, color); line(x + s * 0.06, y + s * 0.88, x + s * 0.94, y + s * 0.88, s * 0.13, color); }
        "x" => { for i in 0..3 { ring(x + s * (0.02 + i * 0.26), y + s * 0.16, s * 0.42, s * 0.68, s * 0.1, color); } }
        _ => {}
    }
}
fn draw_edit() {
    let p = this.places[this.at_place(this.edit.id)];
    let e = this.edit;
    // What there is to know: coins, speed at the end, and how high it is
    rect(0.03, 0.025, 0.27, 0.085, 0.042, "shade"); coins_text(this.coins, 0.048, 0.069, 0.05, "light");
    let name = this.name_of(p); rect(0.317, 0.03, 0.653, 0.075, 0.037, fade("shade", 0.8)); text(name, 0.643, 0.069, fits(name, 0.6, 0.048), "light");
    let whole = joined(p.code);
    if whole && p.open { this.draw_grades(p, 0.03, 0.125); }
    else {
        rect(0.03, 0.125, 0.46, 0.088, 0.04, "panel"); text_left("Speed", 0.055, 0.17, 0.038, "ink"); bar(e.v / 11.0, 0.185, 0.15, 0.2, 0.04, if e.v < 2.4 { "bad" } else { "good" }); text_right("" + (e.v * 7.0).to_int(), 0.47, 0.17, 0.042, if e.v < 2.4 { "bad" } else { "ink" });
        let top = content("tall")[min(this.star, 5)];
        rect(0.51, 0.125, 0.46, 0.088, 0.04, "panel"); text_left("Height", 0.535, 0.17, 0.038, "ink"); bar(e.at.y / top, 0.69, 0.15, 0.145, 0.04, "button"); text_right("" + (e.at.y * 3.0).to_int() + " m", 0.95, 0.17, 0.042, "ink");
    }
    for b in this.spots() {
        let mid = b.x + b.w / 2.0;
        if b.id.starts_with("add ") {
            let c = b.id.sub_string(4);
            let about = content("track")[c];
            let why = e.can[c] ?? "";
            if why == "star" { plate(b, fade("shade", 0.75)); sign("star", mid - 0.05, b.y + 0.04, 0.05, 0.05, "gold"); text_left("" + about.star, mid + 0.01, b.y + 0.067, 0.045, "light"); continue; }
            let on = why == "" && about.cost <= this.coins;
            let special = specials().contains(c);
            plate(b, if !on { "off" } else if special { "ridec" } else { "button" });
            piece_icon(c, mid - 0.032, b.y + 0.014, 0.064, if on { "light" } else { "#ffffff70" });
            text(about.name, mid, b.y + b.h - if special { 0.03 } else { 0.041 }, fits(about.name, b.w - 0.02, 0.037), if on { "light" } else { "#ffffff90" });
            continue;
        }
        switch b.id {
            "off" => { plate(b, if p.code == "" { "off" } else { "g7" }); text("Take Off", mid, b.y + b.h / 2.0, 0.047, "light"); }
            "plan" => { plate(b, "build"); text("Use a Plan", mid, b.y + b.h / 2.0, 0.045, "light"); }
            "join" => { let ready = p.code.len() > 2; plate(b, if ready { "good" } else { "off" }); if ready { let g = 0.004 + wave(3.0, 0.0) * 0.004; frame(b.x - g, b.y - g, b.w + g * 2.0, b.h + g * 2.0, 0.04, 0.008, "gold"); } text("Join", mid, b.y + b.h / 2.0, 0.055, "light"); }
            "done" => { plate(b, if whole && p.open { "good" } else { "shade" }); text(if whole && p.open { "Open It" } else { "Close" }, mid, b.y + b.h / 2.0, 0.047, "light"); }
            "try" => { plate(b, "build"); picture("coaster", 0.28, b.y + 0.028, 0.095, 0.095, "light", 0); text("Ride It!", 0.54, b.y + b.h / 2.0, 0.07, "light"); }
            "whole" => { plate(b, "shade"); picture("eye", b.x + 0.035, b.y + 0.015, 0.07, 0.07, "light", 0); }
            _ => {}
        }
    }
    if p.code == "" { hint(if p.k == "slide" { "Which way first? Add a piece!" } else { "Up first, then down. Add a piece!" }, 0.98); }
    else if !whole && e.long > 26.0 && this.goal < 1 { hint("Press Join whenever you like", 0.98); }
    this.draw_note(0.232);
}
fn draw_grades(p, x, y) {
    rect(x, y, 0.94, 0.088, 0.04, "panel");
    sign("star", x + 0.02, y + 0.019, 0.05, 0.05, "gold"); text_left("Thrill " + p.run.thrill, x + 0.08, y + 0.046, 0.043, "ink");
    goo(#{ name: "scared", x: x + 0.335, y: y + 0.012, size: 0.062, color: "g3", mood: if p.run.scare > 6.0 { "surprised" } else if p.run.scare > 3.0 { "worried" } else { "happy" } }); text_left("Scare " + p.run.scare, x + 0.41, y + 0.046, 0.043, "ink");
    let says = if p.run.rough { "Bumpy!" } else { "" + (p.run.top * 7.0).to_int() + " km/h" }; text_right(says, x + 0.915, y + 0.046, 0.043, if p.run.rough { "bad" } else { "good" });
}

fn draw_sheet(spots) {
    let top = this.sheet_top();
    rect(0.012, top, 0.976, 1.594 - top, 0.05, "trim");
    rect(0.022, top + 0.01, 0.956, 1.574 - top, 0.042, "panel");
    let n = this.at_place(this.pick);
    let title = switch this.sheet { "build" => "What would you like to build?", "crew" => "Helpers", "lot" => "Room for a ride", _ => if n >= 0 { this.name_of(this.places[n]) } else { "" } };
    if this.sheet == "lot" || (this.sheet == "ride" && this.star > 1) { text(title, 0.44, top + 0.058, fits(title, 0.56, 0.052), "ink"); } else { text_left(title, if this.sheet == "thing" { 0.17 } else { 0.055 }, top + 0.058, fits(title, 0.72, 0.052), "ink"); }
    for b in spots {
        let mid = b.x + b.w / 2.0;
        let id = b.id.split(" ");
        switch id[0] {
            "zoom" => {}
            "close" => { rect(b.x + 0.015, b.y + 0.008, 0.09, 0.074, 0.03, "faint"); sign("cross", b.x + 0.04, b.y + 0.025, 0.04, 0.04, "ink"); }
            "before" | "after" => { rect(b.x + 0.01, b.y + 0.008, 0.09, 0.074, 0.03, "faint"); sign("arrow", b.x + 0.033, b.y + 0.023, 0.044, 0.044, "ink", if id[0] == "before" { 180 } else { 0 }); }
            "make" => {
                let k = id[1];
                if k == "remove" { rect(b.x, b.y, b.w, b.h, 0.026, "faint"); sign("cross", mid - 0.035, b.y + 0.02, 0.07, 0.07, "g7"); text("Take Away", mid, b.y + 0.13, 0.038, "ink"); continue; }
                let about = content(k);
                let open = about.star <= this.star;
                rect(b.x, b.y, b.w, b.h, 0.026, if open { "light" } else { "faint" });
                draw_icon(about.icon, mid - 0.041, b.y + 0.012, 0.082);
                text(about.name, mid, b.y + 0.114, fits(about.name, b.w - 0.02, 0.037), if open { "ink" } else { "off" });
                if open { let price = this.cost_of(k); coins_text(price, mid - 0.045, b.y + 0.153, 0.036, if price <= this.coins { "good" } else { "bad" }); }
                else { sign("star", mid - 0.034, b.y + 0.135, 0.034, 0.034, "gold"); text_left("" + about.star, mid + 0.006, b.y + 0.153, 0.034, "off"); }
            }
            "new" => {
                let k = id[1]; let about = content(k); let open = about.star <= this.star;
                rect(b.x, b.y, b.w, b.h, 0.036, if open { "light" } else { "faint" });
                picture(k, mid - 0.08, b.y + 0.02, 0.16, 0.16, "light", 0);
                text(about.name, mid, b.y + 0.212, 0.05, if open { "ink" } else { "off" });
                text_box(about.about, b.x + 0.025, b.y + 0.245, b.w - 0.05, 0.075, 0.034, if open { "ink" } else { "off" });
                if open { coins_text(about.cost, mid - 0.06, b.y + 0.345, 0.042, if about.cost <= this.coins { "good" } else { "bad" }); } else { sign("star", mid - 0.045, b.y + 0.322, 0.044, 0.044, "gold"); text_left("" + about.star, mid + 0.01, b.y + 0.346, 0.044, "off"); }
            }
            "hire" => { for h in content("crew") { if h.id == id[1] {
                let have = this.hired(h.id); let full = have > 2; let open = h.star <= this.star; let cost = this.hire_cost(h.id);
                goo(#{ name: "hire" + h.id, x: 0.05, y: b.y, size: 0.13, color: h.id, mood: if open { "happy" } else { "asleep" } });
                text_left(h.name + if have > 0 { " x" + have } else { "" }, 0.21, b.y + 0.035, 0.046, "ink"); text_left(h.about, 0.21, b.y + 0.09, fits(h.about, 0.39, 0.034), "ink");
                plate(b, if !open || full { "off" } else if cost <= this.coins { "good" } else { "off" });
                if !open { sign("star", mid - 0.05, b.y + 0.04, 0.05, 0.05, "gold"); text_left("" + h.star, mid + 0.01, b.y + 0.067, 0.046, "light"); } else if full { text("That's plenty", mid, b.y + 0.065, 0.042, "light"); } else { text("Hire", mid, b.y + 0.04, 0.042, "light"); coins_text(cost, mid - 0.055, b.y + 0.092, 0.04, "light"); }
            } } }
            "ride" => { plate(b, "build"); text("Ride It", mid, b.y + b.h / 2.0, 0.06, "light"); }
            "watch" => { plate(b, "ridec"); picture("eye", mid - 0.035, b.y + 0.012, 0.07, 0.07, "light", 0); text("Watch", mid, b.y + 0.103, 0.036, "light"); }
            "change" => { plate(b, "button"); if b.w > 0.5 { text("Go On Building", mid, b.y + b.h / 2.0, 0.055, "light"); } else { piece_icon("r", mid - 0.03, b.y + 0.014, 0.062, "light"); text("Change", mid, b.y + 0.103, 0.036, "light"); } }
            "name" => { rect(b.x, b.y, b.w, b.h, 0.034, "faint"); text("Aa", mid, b.y + 0.05, 0.065, "ink"); text("Name", mid, b.y + 0.103, 0.036, "ink"); }
            "paint" => { rect(b.x, b.y, b.w, b.h, 0.034, "faint"); let c = content("paints")[this.places[n].paint]; for i in 0..3 { oval(mid - 0.075 + i * 0.05, b.y + 0.02, 0.055, 0.055, c[i]); } text("Color", mid, b.y + 0.103, 0.036, "ink"); }
            "cars" => { let p = this.places[n]; let cost = car_cost(p); rect(b.x, b.y, b.w, b.h, 0.034, "faint"); text(if p.cars > 4 { "" + p.cars + if p.k == "slide" { " rings" } else { " cars" } } else { if p.k == "slide" { "Add ring" } else { "Add car" } }, mid, b.y + 0.04, 0.04, "ink"); if p.cars > 4 { sign("check", mid - 0.025, b.y + 0.072, 0.05, 0.05, "good"); } else { coins_text(cost, mid - 0.05, b.y + 0.095, 0.04, if cost <= this.coins { "good" } else { "bad" }); } }
            "better" => {
                let p = this.places[n]; let lv = better_of(p); let cost = better_cost(p);
                if cost > 0 && cost <= this.coins { plate(b, "build"); } else { rect(b.x, b.y, b.w, b.h, 0.034, "faint"); }
                let ink = if cost > 0 && cost <= this.coins { "light" } else { "ink" };
                for i in 0..3 { sign("star", b.x + 0.025 + i * 0.062, b.y + 0.034, 0.057, 0.057, if i < lv { "gold" } else { "#1d153838" }); }
                if cost == 0 { text("As good as it gets", b.x + 0.55, b.y + b.h / 2.0, 0.048, "ink"); }
                else { text_left("Make It Better", b.x + 0.235, b.y + b.h / 2.0, 0.05, ink); coins_text(cost, b.x + 0.675, b.y + b.h / 2.0, 0.045, ink); }
            }
            "scrap" => { plate(b, "off"); let p = this.places[n]; text("Take away", mid, b.y + 0.042, 0.038, "light"); coins_text(p.paid, mid - 0.055, b.y + 0.09, 0.037, "light"); }
            _ => {}
        }
    }
    if n < 0 { return; }
    let p = this.places[n];
    if this.sheet == "ride" {
        if p.open {
            this.draw_grades(p, 0.03, top + 0.105);
            let says = if p.st == "broken" { "It stopped. Tap it to mend it" } else if p.served == 0 { "Goos are on their way" } else { "Rides today: " + p.served + ", waiting: " + p.q.len() };
            text_left(says, 0.055, top + 0.23, 0.038, "ink"); if p.got > 0 { coins_text(p.got, 0.76, top + 0.23, 0.04, "ink"); }
        } else { let says = if p.code == "" { "Nothing here yet" } else if joined(p.code) { "The car is too slow at one place" } else { "It isn't joined to its station yet" }; text_left(says, 0.055, top + 0.18, 0.045, "bad"); }
    }
    if this.sheet == "thing" {
        let about = content(p.k);
        draw_icon(about.icon, 0.055, top + 0.018, 0.09);
        text_left(about.about, 0.055, top + 0.14, fits(about.about, 0.88, 0.04), "ink");
        if about.sort == "shop" { text_left("Price " + price_of(p), 0.055, top + 0.2, 0.04, "good"); }
        if about.sort == "ride" { text_left("Thrill " + tenths(thrill_of(p)) + "   Scare " + about.scare, 0.055, top + 0.2, 0.04, "good"); }
        let says = if p.door == () && about.sort != "deco" { "It needs a path beside it" } else if about.sort == "deco" { "Pretty!" } else if about.sort == "rest" { "Goos who sat here today: " + p.served } else { "Goos served today: " + p.served };
        text_left(says, 0.055, top + 0.265, fits(says, 0.56, 0.04), if p.door == () && about.sort != "deco" { "bad" } else { "ink" });
        if p.got > 0 { coins_text(p.got, 0.055, top + 0.325, 0.042, "ink"); }
    }
}

/* ---- Drawing: signs over the park ---- */

fn mark_at(p) { if is_track(p.k) { on_screen(p.x + 4.4, 3.2, -1.6) } else { on_screen(p.x + p.w / 2.0, if p.w > 1 { 2.6 } else { 2.0 }, p.z + p.d / 2.0) } }
fn draw_marks(low, high) {
    let all = this.busy;
    all.append(this.rests);
    for n in all {
        let p = this.places[n];
        if p.x + p.w < low || p.x > high { continue; }
        let needs = p.door == () && content(p.k).sort != "deco" && !is_track(p.k);
        if p.st != "broken" && p.st != "mend" && !needs { continue; }
        let at = mark_at(p);
        if at == () { continue; }
        let s = 0.1 + wave(5.0, p.id * 1.0) * 0.006;
        rect(at.x - s / 2.0, at.y - s / 2.0, s, s, s * 0.4, if needs { "panel" } else if p.st == "mend" { "good" } else { "g7" });
        picture(if needs { "path" } else { "wrench" }, at.x - s * 0.33, at.y - s * 0.33, s * 0.66, s * 0.66, "light", if p.st == "mend" { this.time * 300.0 % 90.0 - 45.0 } else { 0 });
        if needs { sign("cross", at.x + s * 0.12, at.y + s * 0.1, s * 0.42, s * 0.42, "bad"); }
    }
    let shown = 0;
    for f in this.folk {
        if f.wish == "" || shown > 6 || f.x < low || f.x > high || f.st == "ride" { continue; }
        let at = if f.st == "queue" { () } else { on_screen(f.x, 0.95, f.z) };
        if at == () || at.y < 0.32 || at.y > 1.4 { continue; }
        shown += 1;
        let s = (if this.far { 0.048 } else { 0.064 });
        rect(at.x - s / 2.0, at.y - s, s, s, s * 0.4, "panel"); plain_oval(at.x - s * 0.1, at.y + s * 0.06, s * 0.2, s * 0.2, "panel");
        let i = s * 0.7; let x = at.x - i / 2.0; let y = at.y - s * 0.86;
        switch f.wish { "food" => picture("bun", x, y, i, i, "light", 0), "drink" => picture("slush", x, y, i, i, "light", 0), "rest" => picture("bench", x, y, i, i, "light", 0), "joy" => sign("heart", x, y, i, i, "rose"), "ride" => picture("coaster", x, y, i, i, "light", 0), _ => sign("cloud", x, y, i, i, "off") }
    }
    if this.thought != () {
        let n = this.folk.place_of("id", this.thought[0]);
        if n >= 0 { let f = this.folk[n]; let at = on_screen(f.x, 0.95, f.z); if at != () { let says = this.thought[1]; let w = says.len() * 0.0195 + 0.06; let x = limit(at.x - w / 2.0, 0.03, max(0.97 - w, 0.03)); rect(x, at.y - 0.085, min(w, 0.94), 0.075, 0.034, "panel"); plain_oval(at.x - 0.01, at.y - 0.005, 0.02, 0.02, "panel"); text(says, x + min(w, 0.94) / 2.0, at.y - 0.046, 0.036, "ink"); } }
    }
    // Lots with room for a ride, and land that opens later
    for n in 0..3 {
        if n * 16 + 16 < low || n * 16 > high { continue; }
        let at = on_screen(n * 16.0 + 8.0, 0.4, -4.6);
        if at == () || at.y < 0.25 { continue; }
        if !this.lot_open(n) { rect(at.x - 0.15, at.y - 0.05, 0.3, 0.1, 0.05, "shade"); sign("star", at.x - 0.115, at.y - 0.033, 0.064, 0.064, "gold"); text_left("Star " + lot_star(n), at.x - 0.035, at.y + 0.002, 0.048, "light"); }
        else if this.lots[n] == 0 && this.sheet == "" && this.tool == "" { let g = wave(3.0, 0.0) * 0.006; rect(at.x - 0.2 - g, at.y - 0.055 - g, 0.4 + g * 2.0, 0.11 + g * 2.0, 0.05, "build"); text("Build a ride here", at.x, at.y + 0.001, 0.042, "light"); }
    }
}
fn draw_ghost() {
    // Squares that can be built on, and where the keys are
    let k = this.tool;
    if k != "" { let low = max(this.cx.to_int() - 9, if this.lot_open(0) { 0 } else { 16 }); let high = min(this.cx.to_int() + 9, if this.lot_open(2) { 48 } else { 32 }); for x in low..high { for z in 0..8 { if this.rows[z][x] != '.' { solid_block(#{ x: x + 0.5, y: 0.03, z: z + 0.5, w: 0.86, h: 0.02, d: 0.86, color: "#ffffff30" }); } } } }
    if !this.keys { return; }
    let x = this.cur[0]; let z = this.cur[1];
    if z < 0 { solid_block(#{ x: (x / 16) * 16 + 8.0, y: 0.12, z: -6.0, w: 15.6, h: 0.05, d: 11.4, color: fade("gold", 0.35) }); return; }
    let w = 1; let d = 1;
    if k != "" && k != "remove" && k != "path" { let at = corner(k, x, z); x = at[0]; z = at[1]; w = content(k).w; d = content(k).d; }
    solid_block(#{ x: x + w / 2.0, y: 0.14, z: z + d / 2.0, w: w, h: 0.06, d: d, color: fade("gold", 0.55) });
}

fn dark_now() { let t = this.t; if t < 6.5 || t > 21.0 { 1.0 } else if t < 8.5 { (8.5 - t) / 2.0 } else if t > 18.5 { (t - 18.5) / 2.5 } else { 0.0 } }
fn draw_night(low, high) {
    let dark = this.dark_now();
    if dark < 0.02 { return; }
    plain_rect(-1.5, -1.5, 4.0, 5.0, fade("night", 0.52 * dark));
    for s in this.still {
        if s[6] != "lamp" || s[1] < low || s[1] > high { continue; }
        let at = on_screen(s[1], 1.42, s[2]);
        if at == () { continue; }
        let r = 3.4 / this.away_by();
        glow(at.x - r / 2.0, at.y - r / 2.0, r, r, r * 0.6, fade("lampglow", 0.42 * dark)); glow(at.x - r * 0.1, at.y - r * 0.1, r * 0.2, r * 0.2, r * 0.08, fade("cream", 0.9 * dark));
    }
    for n in this.busy {
        let p = this.places[n];
        if p.x + p.w < low || p.x > high { continue; }
        let tall = switch p.k { "round" => 1.6, "cups" => 0.7, "wheel" => 1.9, "plop" => 3.6, "coaster" | "slide" => 2.0, "buns" | "slush" | "balloons" | "ice" => 0.7, _ => 0.0 };
        if tall == 0.0 { continue; }
        let at = if is_track(p.k) { on_screen(p.x + 4.4, tall, -1.4) } else { on_screen(p.x + p.w / 2.0, tall, p.z + p.d / 2.0) };
        if at == () { continue; }
        let s = (if p.w > 1 { 2.6 } else { 1.4 }) / this.away_by();
        glow(at.x - s / 2.0, at.y - s / 2.0, s, s, s * 0.7, fade(switch p.k { "round" => "rose", "cups" => "g4", "wheel" => "g5", "plop" => "g7", _ => "lampglow" }, 0.42 * dark));
    }
}

/* ---- Drawing: the ride ---- */

fn draw_trip() {
    let p = this.places[this.at_place(this.trip.id)];
    let way = lay(p.k, p.code);
    let long = p.run.long;
    let slide = p.k == "slide";
    let ahead = |d| if slide { min(d, long) } else { d % long };
    let d = ahead.call(this.trip.d);
    let at = track_at(way, d);
    let v = this.trip.v;
    let me = #{ id: "me", look: 0, brave: 9.0, wr: "", c: 90.0 };
    if this.trip.beside {
        let e = this.trip.eye;
        camera(p.x + e[0] + 1.5, e[1] + 2.6, e[2] + 6.4, p.x + e[0], e[1] + 0.3, e[2], 48);
    } else {
        let next = track_at(way, ahead.call(d + 1.8 + v * 0.1));
        // From the front seat, looking at a point that moves along the track ahead
        let up = 0.86;
        let x = p.x + at.x + at.up[0] * up - at.ahead[0] * 0.08; let y = at.y + at.up[1] * up - at.ahead[1] * 0.08; let z = at.z + at.up[2] * up - at.ahead[2] * 0.08;
        camera(x, y, z, p.x + next.x + next.up[0] * 0.42, next.y + next.up[1] * 0.42, next.z + next.up[2] * 0.42, 74.0 + min(v, 11.0) * 1.6);
        camera_up(at.up[0] + next.up[0] * 0.4, at.up[1] + next.up[1] * 0.4, at.up[2] + next.up[2] * 0.4);
    }
    sky("sky1", "sky2");
    haze("sky2", 26, 62);
    // (Only what's near enough to see well)
    let here = p.x + at.x;
    let low = here - 15.0; let high = here + 15.0;
    draw_ground();
    solid_model(path_model(this.rows), #{ x: 0, y: 0, z: 0 });
    solid_model(edge_model(this.star), #{ x: 0, y: 0, z: 0 });
    if this.trip.beside { this.draw_train(p, d, [me], false); }
    else {
        this.draw_train(p, d, [], true);
        // Our own two hands: on the bar, or up in the air
        let lift = if this.trip.arms > 0.0 { min((1.2 - this.trip.arms) * 7.0, 1.0) * min(this.trip.arms * 5.0, 1.0) } else { 0.0 };
        for s in [-1, 1] {
            let a = 0.42 + lift * 0.42; let b = 0.42 + lift * 0.26; let c = s * (0.17 + lift * 0.12);
            solid_ball(#{ x: p.x + at.x + at.up[0] * a + at.ahead[0] * b + at.right[0] * c, y: at.y + at.up[1] * a + at.ahead[1] * b + at.right[1] * c, z: at.z + at.up[2] * a + at.ahead[2] * b + at.right[2] * c, size: 0.13, color: "hero", look: "jelly" });
        }
    }
    this.draw_park(low, high, 6.0, p.id);
    // Wind at the edges when it's quick
    if v > 5.5 && !this.trip.beside { for i in 0..10 { let q = i * 0.628 + 0.3; let t = (this.time * (2.0 + i % 3 * 0.5) + luck(i)) % 1.0; let r = 0.5 + t * 0.5; line(0.5 + cos(q) * r, 0.75 + sin(q) * r * 1.5, 0.5 + cos(q) * (r + 0.09), 0.75 + sin(q) * (r + 0.09) * 1.5, 0.005, fade("light", min((v - 5.5) * 0.12, 0.45) * t)); } }
    badge("" + (v * 7.0).to_int() + " km/h", 0.03, 0.03, 0.3);
    badge("" + (at.y * 3.0).to_int() + " m up", 0.67, 0.03, 0.3);
    if this.trip.wait > 0.0 { let name = this.name_of(p); text(name, 0.5, 0.42, fits(name, 0.9, 0.11), "light"); text("Hold on!", 0.5, 0.54, 0.07, "gold"); }
    else if this.trip.gone < 6.0 && !demo() { hint("Tap to put your hands up!", 1.38); }
    for b in this.spots() { plate(b, if b.id == "beside" { "ridec" } else { "shade" }); text(if b.id == "off" { "Get Off" } else if this.trip.beside { "Front Seat" } else { "Watch From Beside" }, b.x + b.w / 2.0, b.y + b.h / 2.0, fits(b.label, b.w - 0.05, 0.043), "light"); }
}
fn draw_building() {
    let e = this.edit;
    let p = this.places[this.at_place(e.id)];
    let drag = if this.from != () { this.from[3] } else { 0.0 };
    if e.whole {
        let a = 1.5708 + drag * 0.6;
        camera(p.x + 8.0 + cos(a) * 15.0, 12.5, -6.0 + sin(a) * 15.5, p.x + 8.0, -1.8, -3.6, 54);
    } else {
        let a = e.turn + drag;
        let x = p.x + e.eye[0]; let y = e.eye[1]; let z = e.eye[2];
        camera(x - cos(a) * 6.4, y + 4.0, z - sin(a) * 6.4, x + cos(a) * 1.4, y - 1.7, z + sin(a) * 1.4, 56);
    }
    sky("sky1", "sky2");
    haze("sky2", 30, 70);
    draw_ground();
    solid_model(path_model(this.rows), #{ x: 0, y: 0, z: 0 });
    solid_model(edge_model(this.star), #{ x: 0, y: 0, z: 0 });
    // The fence of the lot, so its edges show
    for i in 0..9 { for z in [-11.8, -0.62] { if z > -1.0 && i > 1 && i < 6 { continue; } put_can(p.x + 0.4 + i * 1.9, 0.3, z, 0.12, 0.6, "light"); } }
    for z in [-11.8, -0.62] { if z < -1.0 { put_box(p.x + 8.0, 0.44, z, 15.2, 0.08, 0.06, "light"); } }
    for x in [0.4, 15.6] { for i in 0..5 { put_can(p.x + x, 0.3, -11.8 + i * 2.795, 0.12, 0.6, "light"); } put_box(p.x + x, 0.44, -6.2, 0.06, 0.08, 11.2, "light"); }
    if e.test >= 0.0 { this.draw_train(p, e.test, [#{ id: "me", look: 0, brave: 9.0, wr: "", c: 90.0 }], false); }
    else if p.k == "coaster" { this.draw_train(p, stands(p.k), [], false); }
    if !joined(p.code) {
        // Where the next piece goes
        let at = e.at;
        let far = 0.75 + wave(4.0, 0.0) * 0.1;
        for j in 0..3 { solid_block(#{ x: p.x + at.x + cos(at.a) * cos(at.b) * (far + j * 0.3), y: at.y + sin(at.b) * (far + j * 0.3) + 0.05, z: at.z + sin(at.a) * cos(at.b) * (far + j * 0.3), w: 0.46 - j * 0.15, h: 0.08, d: 0.2, turn: 90.0 - at.a * 57.29578, tilt: -at.b * 57.29578, color: "gold", look: "glow" }); }
    }
    this.draw_places(p.x, p.x + 15.0, p.id);
    try { this.draw_still(p.x - 8.0, p.x + 24.0); } catch { }
    if e.stop != () {
        solid_goo(#{ name: "slow", x: p.x + e.stop[0], y: e.stop[1] + 0.15, z: e.stop[2], size: 0.7, color: "g7", mood: "worried" });
        let at = on_screen(p.x + e.stop[0], e.stop[1] + 1.35, e.stop[2]);
        if at != () && at.y > 0.25 && at.y < 1.08 { let x = limit(at.x, 0.2, 0.8); rect(x - 0.17, at.y - 0.036, 0.34, 0.072, 0.034, "bad"); text("Too slow here", x, at.y + 0.001, 0.042, "light"); }
    }
    this.draw_edit();
}

fn draw() {
    if this.trip != () { this.draw_trip(); return; }
    if this.edit != () && this.end == () { this.draw_building(); return; }
    this.look();
    let reach = this.away_by() * 0.62;
    let low = this.cx - reach; let high = this.cx + reach;
    let spots = this.spots();
    sky("sky1", "sky2");
    draw_ground();
    solid_model(path_model(this.rows), #{ x: 0, y: 0, z: 0 });
    solid_model(edge_model(this.star), #{ x: 0, y: 0, z: 0 });
    this.draw_ghost();
    this.draw_park(low, high, 0.0, 0);
    this.draw_night(low, high);
    if this.end != () {
        let n = this.at_place(this.end);
        let p = this.places[n]; let run = p.run;
        draw_card(#{ title: this.name_of(p), good: true, says: "Top speed " + (run.top * 7.0).to_int() + " km/h, biggest drop " + (run.drop * 3.0).to_int() + " m" }, [["on", "Done"], ["again", "Again"]]);
        let y = card_top();
        goo(#{ name: "rider", x: 0.14, y: y + 0.17, size: 0.22, color: "hero", mood: if run.scare > 7.0 { "dizzy" } else { "joy" } });
        text_left("Thrill " + run.thrill, 0.42, y + 0.24, 0.07, "good"); text_left("Scare " + run.scare, 0.42, y + 0.33, 0.055, "ink");
        return;
    }
    if this.sheet == "" { this.draw_marks(low, high); }
    this.draw_top();
    if this.talking() { this.draw_talk(); return; }
    if this.away != () {
        draw_card(#{ title: "Welcome back!", good: true, says: "Earned in " + how_long(this.away.gone) + " away" }, [["take", "Collect"]]);
        goo(#{ name: "keeper", x: 0.14, y: card_top() + 0.17, size: 0.22, color: "dot", mood: "joy" });
        coins_text(this.away.coins, 0.41, card_top() + 0.3, 0.095, "ink");
        return;
    }
    if this.tool != "" {
        this.draw_bar(spots);
        let b = spot_named(spots, "ready");
        rect(0.03, bar_y(), 0.63, 0.125, 0.036, "panel");
        if this.tool == "remove" { sign("cross", 0.055, bar_y() + 0.025, 0.075, 0.075, "g7"); text_left("Tap what you don't want", 0.155, bar_y() + 0.045, 0.04, "ink"); text_left("You get all its coins back", 0.155, bar_y() + 0.09, 0.034, "good"); }
        else { let about = content(this.tool); draw_icon(about.icon, 0.05, bar_y() + 0.02, 0.085); text_left(about.name, 0.155, bar_y() + 0.042, 0.043, "ink"); coins_text(this.cost_of(this.tool), 0.5, bar_y() + 0.044, 0.042, if this.cost_of(this.tool) <= this.coins { "good" } else { "bad" }); text_left(if this.tool == "path" { "Tap or drag to lay it" } else { "Tap where it goes" }, 0.155, bar_y() + 0.09, 0.034, "off"); }
        plate(b, "good"); text("Done", b.x + b.w / 2.0, b.y + b.h / 2.0, 0.052, "light");
        return;
    }
    if this.asking() { this.draw_caller(); return; }
    if this.sheet == "" { this.draw_bar(spots); this.draw_caller_button(0.864, 0.44); } else { this.draw_sheet(spots); }
}

/* ---- A demo ---- */
// A park with rides already is looked after: something new is built beside a path, and then somebody rides a coaster

fn watch_start() {
    this.watch_set(0); this.told = content("tale").keys(); this.coins = 3000 + random(2000); this.lot = random(2); this.cx = [17.0, 24.0, 31.0][random(3)];
    // (All of it has stood here for a while, so nothing is still being put up)
    for i in 0..this.places.len() { this.places[i].made = -9.0; }
    this.find_doors();
    // (The whole park first, and a ride)
    this.plan = ["zoom", ["wait", 3.0], "zoom", "rides", ["wait", 1.2], "ride"];
}
fn next_press() {
    if this.asking() { return this.watch_answer(); }
    if this.end != () { return #{ act: ["spot", "on"], aim: 3.0 }; }
    if this.trip != () { return if this.trip.arms <= 0.0 && this.trip.v > 5.0 { #{ act: ["press", 0.5, 0.75], aim: 0.0, rest: 2.0 } } else { () }; }
    if this.tool != "" {
        let at = this.watch_place(this.tool);
        if at == () || this.acts > 40 { return ["spot", "ready"]; }
        this.acts += 40;
        return at;
    }
    let next = this.from_plan();
    if next != () { return next; }
    if this.sheet != "" { return ["spot", "close"]; }
    for n in this.rides { if this.places[n].st == "broken" { let at = mark_at(this.places[n]); if at != () && at.x > 0.08 && at.x < 0.92 && at.y > 0.3 && at.y < 1.3 { return #{ act: ["press", at.x, at.y], aim: 1.0 }; } } }
    if this.caller != () { return ["spot", "caller"]; }
    this.acts = this.acts % 40 + 1;
    switch this.acts {
        1 | 3 | 6 => { let all = []; for k in ["balloons", "slush", "buns", "ice", "flowers", "tree", "fountain"] { if content(k).star <= this.star && this.cost_of(k) <= this.coins { all.push(k); } } this.plan = ["build", "make " + all[random(all.len())]]; }
        // (Along the rides, and back at the end of them)
        2 | 5 => { return if this.cx > 32.0 { ["pull", 0.2, 0.9, 0.75, 0.9] } else { ["pull", 0.8, 0.9, 0.25, 0.9] }; }
        4 => { this.plan = ["rides", ["wait", 1.2], "ride"]; }
        7 => { this.plan = ["zoom", ["wait", 3.0], "zoom"]; }
        _ => return "next"
    }
    this.from_plan()
}
// Where a thing goes: the free place nearest to the middle of the view, beside a path
fn watch_place(k) {
    this.look();
    let best = (); let least = 9.0;
    for z in 0..8 { for x in max(this.cx.to_int() - 6, 1)..min(this.cx.to_int() + 7, 47) {
        if this.can_place(k, x, z) != "" || !(this.is_path(x, z + 1) || this.is_path(x, z - 1)) { continue; }
        let at = on_screen(x + 0.5, 0.25, z + 0.5);
        if at == () || at.x < 0.08 || at.x > 0.8 || at.y < 0.4 || at.y > 1.35 { continue; }
        let far = abs(at.x - 0.5) + abs(at.y - 0.85);
        if far < least { least = far; best = ["press", at.x, at.y]; }
    } }
    best
}
