// Goo Detective: a few goos say who did it. The honest ones say only true things, and the fibbing ones only false things.
// Mark which is which, and pick who did it. A case `g` has n goos: `cast` (who they are), `items` (what each one has),
// `says` (one or two facts each), `notes` (facts that are certain), and its answer, `k` and `c`.
// A fact is a list. About who did it: did a, not a, two a b, has item, hasnt item, next a, above a, below a, end. About who fibs:
// fib a, hon a, same a b, diff a b, count n. And only as a note: cfib, chon (who did it is fibbing, or honest), and mix (one is
// muddled: of the two things it says, one is true and one is false).
// What a goo can be is a number of parts: 1 honest, 2 fibbing, 4 muddled. Who can have done it is one with a part for each goo.

/* ---- What a fact says ---- */

fn everybody(g) { (1 << g.n) - 1 }
fn one_bit(m) { m != 0 && (m & (m - 1)) == 0 }
fn bit_at(m) { for i in 0..8 { if m == 1 << i { return i; } } -1 }
// Those who'd have done it if the fact is true, or -1 for a fact that isn't about that
fn culprits(g, f) {
    let set = 0;
    switch f[0] {
        "did" => { return 1 << f[1]; }
        "not" => { return everybody(g) ^ (1 << f[1]); }
        "two" => { return (1 << f[1]) | (1 << f[2]); }
        "has" => { for i in 0..g.n { if g.items[i] == f[1] { set += 1 << i; } } }
        "hasnt" => { for i in 0..g.n { if g.items[i] != f[1] { set += 1 << i; } } }
        "next" => { for i in 0..g.n { if abs(i - f[1]) == 1 { set += 1 << i; } } }
        "above" => { for i in 0..f[1] { set += 1 << i; } }
        "below" => { for i in f[1] + 1..g.n { set += 1 << i; } }
        "end" => { set = 1 | (1 << (g.n - 1)); }
        _ => { return -1; }
    }
    set
}
// Whether what's known (d.k and d.c) lets a fact be true (1), false (2), or either (3)
fn can_be(g, f, d) {
    let set = culprits(g, f);
    if set >= 0 { return (if (d.c & set) != 0 { 1 } else { 0 }) + if (d.c & (everybody(g) ^ set)) != 0 { 2 } else { 0 }; }
    switch f[0] {
        "fib" => (if (d.k[f[1]] & 2) != 0 { 1 } else { 0 }) + if (d.k[f[1]] & 5) != 0 { 2 } else { 0 },
        "hon" => (if (d.k[f[1]] & 1) != 0 { 1 } else { 0 }) + if (d.k[f[1]] & 6) != 0 { 2 } else { 0 },
        "count" => { let c = how_many(d, 2); (if c[0] <= f[1] && f[1] <= c[1] { 1 } else { 0 }) + if c[0] == c[1] && c[0] == f[1] { 0 } else { 2 } }
        _ => {
            let a = d.k[f[1]]; let b = d.k[f[2]];
            let alike = (a & b) != 0;
            let apart = ((a & 1) != 0 && (b & 2) != 0) || ((a & 2) != 0 && (b & 1) != 0);
            if f[0] == "same" { (if alike { 1 } else { 0 }) + if apart { 2 } else { 0 } } else { (if apart { 1 } else { 0 }) + if alike { 2 } else { 0 } }
        }
    }
}
// The fewest and the most that can be of one kind
fn how_many(d, kind) { let least = 0; let most = 0; for m in d.k { if m == kind { least += 1; } if (m & kind) != 0 { most += 1; } } [least, most] }
fn just_so_many(d, kind, n) {
    let c = how_many(d, kind);
    if n < c[0] || n > c[1] { d.c = 0; return d; }
    for i in 0..d.k.len() { if d.k[i] != kind { if c[0] == n { d.k[i] &= 7 - kind; } else if c[1] == n && (d.k[i] & kind) != 0 { d.k[i] = kind; } } }
    d
}
// What's known once a fact is taken as true or false. Nothing left for somebody means that it can't be
fn take(g, f, yes, d) {
    let set = culprits(g, f);
    if set >= 0 { d.c &= if yes { set } else { everybody(g) ^ set }; return d; }
    switch f[0] {
        "fib" => { d.k[f[1]] &= if yes { 2 } else { 5 }; }
        "hon" => { d.k[f[1]] &= if yes { 1 } else { 6 }; }
        "count" => {
            if yes { return just_so_many(d, 2, f[1]); }
            let c = how_many(d, 2);
            if c[0] == c[1] { if c[0] == f[1] { d.c = 0; } }
            else if c[1] - c[0] == 1 { for i in 0..g.n { if d.k[i] != 2 && (d.k[i] & 2) != 0 { d.k[i] &= if c[0] == f[1] { 2 } else if c[1] == f[1] { 5 } else { 7 }; } } }
        }
        _ => {
            let alike = (f[0] == "same") == yes;
            for i in 1..3 { let a = d.k[f[i]]; if a == 1 || a == 2 { d.k[f[3 - i]] &= if alike { a } else { 3 - a }; } }
        }
    }
    d
}

/* ---- Reasoning, one step at a time ---- */

fn all_open(g) { let k = []; for i in 0..g.n { k.push(if g.mix { 7 } else { 3 }); } #{ k: k, c: everybody(g) } }
fn cannot_be(d) { d.c == 0 || d.k.contains(0) }
fn is_solved(d) { if !one_bit(d.c) { return false; } for m in d.k { if !one_bit(m) { return false; } } true }
fn alike(a, b) { a.c == b.c && a.k == b.k }
// The ways to learn more: from what's certain (n), from who's honest or not (u), and from whether what somebody says is true (s)
fn ways(g) { let all = []; for i in 0..g.n { all.push(["u", i]); } for i in 0..g.notes.len() { all.push(["n", i]); } for i in 0..g.n { all.push(["s", i]); } all }
fn learn(g, way, d) {
    let i = way[1];
    switch way[0] {
        "n" => {
            let f = g.notes[i];
            switch f[0] {
                "cfib" | "chon" => {
                    let kind = if f[0] == "cfib" { 2 } else { 1 };
                    for a in 0..g.n { if (d.k[a] & kind) == 0 { d.c &= everybody(g) ^ (1 << a); } }
                    if one_bit(d.c) { d.k[bit_at(d.c)] &= kind; }
                }
                "mix" => { return just_so_many(d, 4, 1); }
                _ => { return take(g, f, true, d); }
            }
        }
        "u" => {
            let k = d.k[i];
            let says = g.says[i];
            if k == 1 || k == 2 { for f in says { d = take(g, f, k == 1, d); if cannot_be(d) { return d; } } }
            else if k == 4 {
                let a = can_be(g, says[0], d); let b = can_be(g, says[1], d);
                if a < 3 && b == 3 { d = take(g, says[1], a == 2, d); } else if b < 3 && a == 3 { d = take(g, says[0], b == 2, d); }
            }
        }
        _ => {
            let may = 7;
            let can = [];
            for f in g.says[i] { let c = can_be(g, f, d); can.push(c); if (c & 1) == 0 { may &= 6; } if (c & 2) == 0 { may &= 5; } }
            if !g.mix || can.len() < 2 || !(((can[0] & 1) != 0 && (can[1] & 2) != 0) || ((can[0] & 2) != 0 && (can[1] & 1) != 0)) { may &= 3; }
            d.k[i] &= may;
        }
    }
    d
}
// The shortest way found from something supposed to what can't be, as a list of ways, or nothing
fn clash(g, start) {
    let all = ways(g);
    let d = start;
    let chain = [];
    while chain.len() < 9 {
        let next = ();
        for way in all { let to = learn(g, way, d); if cannot_be(to) { chain.push(way); next = "end"; break; } if next == () && !alike(to, d) { next = [way, to]; } }
        if next == () { return (); }
        if next == "end" {
            // (Leaves out what it doesn't need)
            let i = chain.len() - 2;
            while i >= 0 {
                let less = chain; less.remove(i);
                let e = start; let still = true;
                for j in 0..less.len() { e = learn(g, less[j], e); if cannot_be(e) { still = j == less.len() - 1; break; } }
                if still && cannot_be(e) { chain = less; }
                i -= 1;
            }
            return chain;
        }
        chain.push(next[0]); d = next[1];
    }
    ()
}
// The next thing to work out: #{ d: what's known after it, way } or #{ d, if_k or if_c: what was supposed, chain }
fn next_step(g, d) {
    for way in ways(g) { let to = learn(g, way, d); if !alike(to, d) { return #{ d: to, way: way }; } }
    let best = ();
    for i in 0..g.n {
        if one_bit(d.k[i]) { continue; }
        for kind in [1, 2, 4] {
            if (d.k[i] & kind) == 0 { continue; }
            let e = d; e.k[i] = kind;
            let chain = clash(g, e);
            if chain != () && (best == () || chain.len() < best.chain.len()) { let to = d; to.k[i] = d.k[i] ^ kind; best = #{ d: to, if_k: [i, kind], chain: chain }; if chain.len() == 1 { return best; } }
        }
    }
    if !one_bit(d.c) { for i in 0..g.n {
        if (d.c & (1 << i)) == 0 { continue; }
        let e = d; e.c = 1 << i;
        let chain = clash(g, e);
        if chain != () && (best == () || chain.len() < best.chain.len()) { let to = d; to.c = d.c ^ (1 << i); best = #{ d: to, if_c: i, chain: chain }; }
    } }
    best
}

/* ---- The same in words ---- */

fn called(g, i) { content("goos")[g.cast[i]].who }
fn kind_word(k) { switch k { 1 => "honest", 2 => "fibbing", 4 => "muddled", 3 => "honest or fibbing", 5 => "honest or muddled", _ => "fibbing or muddled" } }
fn count_word(n) { ["none", "one", "two", "three", "four", "five", "six"][n] }
fn item_name(i) { content("things")[i][1] }
fn listed(words, last) { let out = ""; for i in 0..words.len() { out += (if i == 0 { "" } else if i == words.len() - 1 { last } else { ", " }) + words[i]; } out }
// A fact as somebody says it: 0 plainly, 1 grandly, or 2 with feeling. `me` is who speaks, or -1
fn fact_words(g, f, me, how) {
    let a = if f.len() > 1 && !["has", "hasnt", "count"].contains(f[0]) { if f[1] == me { "me" } else { called(g, f[1]) } } else { "" };
    let mine = a == "me";
    let who = ["Whoever did it", "The culprit", "The one who did it"][how % 3];
    let end = [".", ".", "!"][how % 3];
    // (3 is plainly and short, for a goo with two things to say)
    if how == 3 {
        switch f[0] {
            "has" => { return "It was someone with " + item_name(f[1]) + "."; }
            "hasnt" => { return "It was someone without " + item_name(f[1]) + "."; }
            "next" => { return "It was someone next to " + a + "."; }
            "above" => { return "It was someone above " + a + "."; }
            "below" => { return "It was someone below " + a + "."; }
            "end" => { return "It was the top or bottom goo."; }
        }
        how = 0;
    }
    switch f[0] {
        "did" => if mine { ["I did it.", "The culprit is me.", "It was me!"][how] } else { [a + " did it.", "The culprit is " + a + ".", "It was " + a + "!"][how] },
        "not" => if mine { ["I didn't do it.", "The culprit is not me.", "It wasn't me!"][how] } else { [a + " didn't do it.", "The culprit is not " + a + ".", "It wasn't " + a + "!"][how] },
        "two" => {
            let b = if f[2] == me { "me" } else { called(g, f[2]) };
            if mine { b = a; a = called(g, f[2]); }
            ["It was " + a + " or " + b + ".", "The culprit is either " + a + " or " + b + ".", "It was " + a + " or " + b + "!"][how]
        }
        "has" => who + " has " + item_name(f[1]) + end,
        "hasnt" => who + " doesn't have " + item_name(f[1]) + end,
        "next" => who + " is right next to " + a + end,
        "above" => who + " is higher up than " + a + end,
        "below" => who + " is lower down than " + a + end,
        "end" => who + " is at the very top or bottom" + end,
        "fib" => [a + " is fibbing.", a + " is one of the fibbers.", a + " tells nothing but fibs!"][how],
        "hon" => [a + " is honest.", a + " is an honest goo.", a + " only says true things!"][how],
        "same" => { let b = called(g, f[2]); if mine { b + " and I are both honest, or both fibbing" + end } else if f[2] == me { a + " and I are both honest, or both fibbing" + end } else { a + " and " + b + " are both honest, or both fibbing" + end } }
        "diff" => { let b = called(g, f[2]); if mine || f[2] == me { "Of " + (if mine { b } else { a }) + " and me, exactly one is fibbing" + end } else { "Of " + a + " and " + b + ", exactly one is fibbing" + end } }
        "count" => "Exactly " + count_word(f[1]) + " of us " + (if f[1] == 1 { "is" } else { "are" }) + " fibbing" + end,
        _ => ""
    }
}
fn note_words(g, f) {
    switch f[0] {
        "cfib" => "Whoever did it is fibbing.",
        "chon" => "Whoever did it is honest.",
        "mix" => "Exactly one goo is muddled.",
        "count" => "Exactly " + count_word(f[1]) + (if f[1] == 1 { " goo is" } else { " goos are" }) + " fibbing.",
        _ => fact_words(g, f, -1, 0)
    }
}
// What somebody says, with a few words of its own before it
fn line_of(g, i) {
    let p = content("goos")[g.cast[i]];
    // (Whoever has two things to say gets on with it, so they stay big enough to read)
    let out = if g.says[i].len() > 1 { "" } else { p.first[(g.cast[i] * 3 + g.says[i].len() + g.n + (g.seed ?? 0)) % p.first.len()] };
    for f in g.says[i] { out += (if out == "" { "" } else { " " }) + fact_words(g, f, i, if g.says[i].len() > 1 { 3 } else { p.how }); }
    out
}
// What's new from one state of things to the next
fn news(g, d, e) {
    let all = [];
    for i in 0..g.n {
        if d.k[i] == e.k[i] { continue; }
        all.push(called(g, i) + if one_bit(e.k[i]) { " is " + kind_word(e.k[i]) } else { " is " + kind_word(e.k[i]) });
    }
    if d.c != e.c {
        if one_bit(e.c) { all.push(called(g, bit_at(e.c)) + " did it"); }
        else { let gone = []; for i in 0..g.n { if (d.c & (1 << i)) != 0 && (e.c & (1 << i)) == 0 { gone.push(called(g, i)); } } all.push("it wasn't " + listed(gone, " or ")); }
    }
    listed(all, ", and ")
}
fn step_words(g, d, step) {
    let so = news(g, d, step.d);
    if step.way != () {
        let i = step.way[1];
        let who = if step.way[0] == "n" { "" } else { called(g, i) };
        return switch step.way[0] {
            "n" => "We know this for sure: " + note_words(g, g.notes[i]) + " So " + so + ".",
            "u" => switch d.k[i] {
                1 => who + " is honest, so it's all true. That means " + so + ".",
                2 => who + " is fibbing, so none of it is true. That means " + so + ".",
                _ => who + " is muddled, so one half is true and the other isn't. That means " + so + "."
            },
            _ => switch step.d.k[i] {
                1 => "What " + who + " says is true. So " + so + ".",
                2 => "What " + who + " says isn't true. So " + so + ".",
                4 => "One thing " + who + " says is true, and one isn't. So " + so + ".",
                3 => who + " can't be half right here. So " + so + ".",
                5 => "Not everything " + who + " says can be false. So " + so + ".",
                _ => "Not everything " + who + " says can be true. So " + so + "."
            }
        };
    }
    let e = d;
    let out = "";
    if step.if_k != () { e.k[step.if_k[0]] = step.if_k[1]; out = "What if " + called(g, step.if_k[0]) + " were " + kind_word(step.if_k[1]) + "? "; }
    else { e.c = 1 << step.if_c; out = "What if " + called(g, step.if_c) + " did it? "; }
    for j in 0..step.chain.len() {
        let way = step.chain[j];
        let to = learn(g, way, e);
        if j < step.chain.len() - 1 { out += (["Then ", "So ", "And so ", "Then "][min(j, 3)]) + news(g, e, to) + ". "; }
        else {
            out += if j == 0 { "Then " } else { "But then " };
            if way[0] == "n" { out += "this would be wrong: " + note_words(g, g.notes[way[1]]); }
            else {
                let who = called(g, way[1]);
                out += switch e.k[way[1]] { 1 => who + " would be honest, and still say something false.", 2 => who + " would be fibbing, and still say something true.", 4 => "muddled " + who + " would say two true things, or two false ones.", _ => "nothing " + who + " could be would fit." };
            }
        }
        e = to;
    }
    out + " So " + so + "."
}

/* ---- Making cases ---- */

// (The game's own dice, so a day's case is the same for everybody)
fn roll(n) { this.dice = (this.dice * 1103515245 + 12345) & 2147483647; (this.dice >> 9) % n }
fn is_true(g, f, k, c) {
    let set = culprits(g, f);
    if set >= 0 { return (set & (1 << c)) != 0; }
    switch f[0] {
        "fib" => k[f[1]] == 2, "hon" => k[f[1]] == 1, "same" => k[f[1]] == k[f[2]], "diff" => k[f[1]] != k[f[2]],
        "count" => { let n = 0; for v in k { if v == 2 { n += 1; } } n == f[1] }
        _ => true
    }
}
fn any_fact(g, i, how) {
    let kind = how.facts[this.roll(how.facts.len())];
    let a = this.roll(g.n);
    let b = (a + 1 + this.roll(g.n - 1)) % g.n;
    switch kind {
        "has" | "hasnt" => [kind, g.items[a]],
        "end" => [kind],
        "count" => [kind, 1 + this.roll(g.n - 1)],
        "two" | "same" | "diff" => [kind, min(a, b), max(a, b)],
        _ => [kind, a]
    }
}
fn opposite(kind) { switch kind { "fib" => "hon", "hon" => "fib", "did" => "not", "not" => "did", "has" => "hasnt", "hasnt" => "has", _ => "" } }
// Something for a goo to say that's true or not, as it should be, and that nobody says already
fn a_fact(g, i, yes, how) {
    for t in 0..24 {
        let f = this.any_fact(g, i, how);
        if ["fib", "hon"].contains(f[0]) && f[1] == i { continue; }
        // (Muddled ones can't be told apart by these)
        if g.mix && ["same", "diff"].contains(f[0]) { continue; }
        if is_true(g, f, g.k, g.c) != yes { continue; }
        // (Nothing that's always true or always false, such as standing above the top one)
        let set = culprits(g, f);
        if set == 0 || set == everybody(g) { continue; }
        let used = g.notes.contains(f);
        for says in g.says { if says.contains(f) { used = true; } }
        // (Nor both that somebody is fibbing and that it's honest, which would give a muddled one away)
        for said in g.says[i] ?? [] { if said.len() == 2 && f.len() == 2 && said[1] == f[1] && opposite(said[0]) == f[0] { used = true; } }
        if !used { return f; }
    }
    ()
}
fn wants(g, i, j) { if g.k[i] == 1 { true } else if g.k[i] == 2 { false } else { (j + g.c) % 2 == 0 } }
fn draft(how) {
    let n = how.n;
    let k = [];
    for i in 0..n { k.push(1); }
    let fibs = how.fibs[0] + this.roll(how.fibs[1] - how.fibs[0] + 1);
    for t in 0..fibs { let i = this.roll(n); while k[i] != 1 { i = (i + 1) % n; } k[i] = 2; }
    let mix = how.mix ?? false;
    if mix { let i = this.roll(n); while k[i] != 1 { i = (i + 1) % n; } k[i] = 4; }
    let c = this.roll(n);
    let people = content("goos").len();
    let cast = how.cast ?? [];
    while cast.len() < n { let p = this.roll(people); if !cast.contains(p) { cast.push(p); } }
    let things = [];
    while things.len() < 3 { let t = this.roll(content("things").len()); if !things.contains(t) { things.push(t); } }
    let items = [];
    for i in 0..n { items.push(if how.items == true { things[if i < 3 { (i + c) % 3 } else { this.roll(3) }] } else { -1 }); }
    let g = #{ n: n, cast: cast, items: items, notes: [], says: [], mix: mix, k: k, c: c };
    for note in how.notes ?? [] {
        if note == "count" { g.notes.push(["count", fibs]); }
        else if note == "who" { if k[c] != 4 { g.notes.push([if k[c] == 2 { "cfib" } else { "chon" }]); } }
        else if note == "mix" { g.notes.push(["mix"]); }
        else if note == "clue" {
            // (Never one that says it all by itself)
            let f = ["has", items[c]];
            if one_bit(culprits(g, f)) || this.roll(2) == 0 { let t = things[this.roll(3)]; if t == items[c] { return (); } f = ["hasnt", t]; }
            let set = culprits(g, f);
            if one_bit(set) || set == everybody(g) { return (); }
            g.notes.push(f);
        }
        else if note == "where" { for t in 0..12 { let f = [["above", "below", "next"][this.roll(3)], this.roll(n)]; let set = culprits(g, f); if (set & (1 << c)) != 0 && set != everybody(g) && !one_bit(set) { g.notes.push(f); break; } } }
    }
    for i in 0..n {
        let says = [];
        let many = if k[i] == 4 || this.roll(100) < (how.two ?? 0) || (mix && this.roll(100) < 60) { 2 } else { 1 };
        g.says.push([]);
        for j in 0..many { let f = this.a_fact(g, i, wants(g, i, j), how); if f == () { return (); } says.push(f); g.says[i] = says; }
    }
    g
}
// How many answers fit, at most 2. Every way to share out who is what is tried
fn answers(g) {
    let found = 0;
    let all = everybody(g);
    let sets = []; for says in g.says { let row = []; for f in says { row.push(culprits(g, f)); } sets.push(row); }
    let halves = if g.mix { g.n } else { 1 };
    for m in 0..halves {
        for code in 0..(1 << g.n) {
            let k = [];
            for i in 0..g.n { k.push(if (code & (1 << i)) != 0 { 2 } else { 1 }); }
            if g.mix { if k[m] == 2 { continue; } k[m] = 4; }
            let who = all;
            let fits = true;
            for f in g.notes {
                let set = culprits(g, f);
                if set >= 0 { who &= set; }
                else if f[0] == "cfib" || f[0] == "chon" { for i in 0..g.n { if k[i] != (if f[0] == "cfib" { 2 } else { 1 }) { who &= all ^ (1 << i); } } }
                else if !is_true(g, f, k, 0) { fits = false; break; }
            }
            if !fits || who == 0 { continue; }
            for i in 0..g.n {
                let says = g.says[i];
                if k[i] != 4 { for j in 0..says.len() { let set = sets[i][j]; if set >= 0 { who &= if k[i] == 1 { set } else { all ^ set }; } else if is_true(g, says[j], k, 0) != (k[i] == 1) { fits = false; break; } } }
                else if says.len() < 2 { fits = false; }
                else {
                    let two = [];
                    for j in 0..2 { let set = sets[i][j]; two.push(if set >= 0 { set } else if is_true(g, says[j], k, 0) { all } else { 0 }); }
                    who &= two[0] ^ two[1];
                }
                if !fits || who == 0 { break; }
            }
            if fits { while who != 0 { found += 1; if found > 1 { return 2; } who &= who - 1; } }
        }
    }
    found
}
// One bit of looking for a case, small enough for one frame. Gives the case back once there's a good one
fn look_for(m) {
    if m.d != () {
        let step = next_step(m.g, m.d);
        if step == () { m.d = (); m.g = (); this.making = m; return (); }
        m.steps += 1;
        if step.chain != () { m.what_ifs += 1; m.longest = max(m.longest, step.chain.len()); }
        m.d = step.d;
        if m.longest > (m.how.chain ?? 4) || m.steps > m.how.steps[1] { m.d = (); m.g = (); this.making = m; return (); }
        if !is_solved(m.d) { this.making = m; return (); }
        let good = m.steps >= m.how.steps[0] && m.what_ifs >= (m.how.what_ifs ?? [0, 9])[0] && m.what_ifs <= (m.how.what_ifs ?? [0, 9])[1];
        if good { let g = m.g; g.steps = m.steps; g.what_ifs = m.what_ifs; return g; }
        m.d = (); m.g = (); this.making = m; return ();
    }
    if m.g == () || m.tries > 9 { m.g = this.draft(m.how); m.tries = 0; }
    else {
        let i = this.roll(m.g.n); let j = this.roll(m.g.says[i].len());
        let f = this.a_fact(m.g, i, wants(m.g, i, j), m.how);
        if f != () { m.g.says[i][j] = f; }
        m.tries += 1;
    }
    if m.g != () && answers(m.g) == 1 { m.d = all_open(m.g); m.steps = 0; m.what_ifs = 0; m.longest = 0; }
    this.making = m;
    ()
}
fn new_search(how) { #{ how: how, g: (), d: (), tries: 0, steps: 0, what_ifs: 0, longest: 0 } }

/* ---- The game ---- */

fn theme() { #{ button: "button", panel: "panel", star: "gold", shade: "shade" } }
fn total() { 40 }
fn land_of(n) { limit((n - 1) / 10, 0, 3) }
fn start(puzzle) {
    #{ screen: "home", mode: "case", now: 1, page: 0, best: #{}, dice: 0, making: (), games: #{}, solved: #{ small: 0, medium: 0, large: 0 }, says: "", tone: "", since: 0.0, why: (), waited: 0.0, diary: new_diary(), talk: [], said: 0, told: [], quiet: 0.0 }
}
// The case that's open. Each kind keeps its own, so none is lost by looking at another
fn g() { this.games[this.mode] }
fn reached() { let n = 1; while n < total() && (this.best["" + n] ?? 0) > 0 { n += 1; } n }

fn open_case(g, title, what, end) {
    g.title = title; g.what = what; g.end = end;
    g.marks = []; for i in 0..g.n { g.marks.push(0); }
    g.did = -1; g.out = []; g.helps = 0; g.misses = 0; g.over = false; g.known = all_open(g);
    this.games[this.mode] = g;
    this.screen = "play"; this.why = (); this.making = (); this.quiet_now();
}
fn quiet_now() { this.says = ""; this.tone = ""; this.since = 0.0; }
fn say(words, tone) { this.says = words; this.tone = tone; this.since = 0.0; }

fn open_number(n) {
    this.mode = "case";
    let old = this.games["case"];
    if old != () && this.now == n && !old.over { this.screen = "play"; this.why = (); this.quiet_now(); return; }
    this.now = n;
    this.page = land_of(n);
    let c = content("cases" + (land_of(n) + 1))[(n - 1) % 10];
    let g = c.g; g.seed = n;
    this.open_case(g, c.title, c.what, c.end);
    if c.twist != () { this.say(c.twist, "new"); }
    this.tell("land" + (land_of(n) + 1));
}
fn sizes() { ["small", "medium", "large"] }
// How a made case of each size may be. Which of these it is goes by its number
fn makings(size, turn) {
    let all = switch size {
        "small" => [
            #{ n: 3, fibs: [1, 2], facts: ["did", "not", "fib", "hon", "two"], notes: ["count"], steps: [4, 10], what_ifs: [1, 2] },
            #{ n: 4, fibs: [1, 2], facts: ["not", "fib", "hon", "two"], notes: ["count", "who"], steps: [5, 11], what_ifs: [1, 2] },
            #{ n: 3, fibs: [1, 2], facts: ["has", "hasnt", "not", "fib", "hon"], notes: ["clue", "count"], items: true, steps: [4, 10], what_ifs: [1, 2], two: 30 }],
        "medium" => [
            #{ n: 4, fibs: [1, 3], facts: ["not", "fib", "hon", "same", "diff", "two"], notes: ["who"], steps: [5, 12], what_ifs: [1, 3] },
            #{ n: 5, fibs: [1, 3], facts: ["has", "hasnt", "not", "fib", "hon", "two"], notes: ["count"], items: true, steps: [6, 12], what_ifs: [1, 3] },
            #{ n: 5, fibs: [2, 3], facts: ["above", "below", "next", "end", "fib", "hon"], notes: ["who"], steps: [6, 12], what_ifs: [1, 3] },
            #{ n: 4, fibs: [1, 2], facts: ["not", "two", "fib", "hon", "has"], notes: ["mix"], mix: true, items: true, steps: [6, 12], what_ifs: [1, 3] }],
        _ => [
            #{ n: 6, fibs: [2, 4], facts: ["not", "two", "fib", "hon", "same", "diff"], notes: ["count"], steps: [8, 16], what_ifs: [1, 5] },
            #{ n: 6, fibs: [2, 4], facts: ["above", "below", "next", "has", "hasnt", "fib", "hon"], notes: ["who", "clue"], items: true, steps: [8, 16], what_ifs: [1, 5] },
            #{ n: 5, fibs: [1, 3], facts: ["not", "two", "fib", "hon", "above", "below"], notes: ["mix"], mix: true, steps: [8, 16], what_ifs: [1, 5], two: 20 }]
    };
    all[turn % all.len()]
}
fn open_made(size, again) {
    this.mode = size;
    let old = this.games[size];
    if old != () && !old.over && !again { this.screen = "play"; this.why = (); this.quiet_now(); return; }
    this.dice = random(2000000000) + 1;
    this.making = new_search(makings(size, this.dice / 7));
    this.waited = 0.0;
    this.screen = "look";
}
fn open_today() {
    this.mode = "today";
    let old = this.games["today"];
    if old != () && old.day == today() { this.screen = "play"; this.why = (); this.quiet_now(); return; }
    this.dice = (today() * 48271 + 11) & 2147483647;
    for i in 0..5 { this.roll(9); }
    this.making = new_search(makings("medium", today()));
    this.waited = 0.0;
    this.screen = "look";
}
fn made_one(g) {
    let day = this.mode == "today";
    let crimes = content("crimes");
    let c = crimes[if day { today() % crimes.len() } else { this.roll(crimes.len()) }];
    if day { g.day = today(); }
    g.seed = this.roll(1000);
    this.open_case(g, c[0], c[1], c[2]);
}

fn earned(g) { limit(3 - g.misses - (if g.helps > 4 { 2 } else if g.helps > 1 { 1 } else { 0 }), 1, 3) }

// Whether the notes give an answer, and what's wrong with it if it's not the right one
fn check() {
    let g = this.g();
    for i in 0..g.n { if g.marks[i] == 0 { this.say("Mark " + called(g, i) + " first: honest or fibbing?", "ask"); sound("no"); return; } }
    if g.did < 0 { this.say("And who did it? Tap a goo's face.", "ask"); sound("no"); return; }
    if g.marks == g.k && g.did == g.c { this.solve(); return; }
    this.games[this.mode].misses += 1;
    shake(0.3); sound("miss");
    for i in 0..g.n {
        let right = 0;
        for f in g.says[i] { if is_true(g, f, g.marks, g.did) { right += 1; } }
        let who = called(g, i);
        if g.marks[i] == 1 && right < g.says[i].len() { this.say("That can't be. You marked " + who + " honest, but by your notes, " + who + " says something false.", "bad"); return; }
        if g.marks[i] == 2 && right > 0 { this.say("That can't be. You marked " + who + " fibbing, but by your notes, " + who + " says something true.", "bad"); return; }
        if g.marks[i] == 4 && right != 1 { this.say("That can't be. Muddled " + who + " has to say one true thing and one false thing.", "bad"); return; }
    }
    for f in g.notes {
        let ok = switch f[0] { "cfib" => g.marks[g.did] == 2, "chon" => g.marks[g.did] == 1, "mix" => { let n = 0; for m in g.marks { if m == 4 { n += 1; } } n == 1 } _ => is_true(g, f, g.marks, g.did) };
        if !ok { this.say("That can't be. Your notes don't go with this: " + note_words(g, f), "bad"); return; }
    }
}
fn solve() {
    let g = this.g();
    g.over = true;
    this.games[this.mode] = g;
    this.quiet_now();
    let stars = earned(g);
    if this.mode == "case" { let id = "" + this.now; this.best[id] = max(this.best[id] ?? 0, stars); if this.now == total() { this.tell("end"); } }
    else if this.mode == "today" { this.keep_day(g.day, if stars == 3 { 2 } else { 1 }); }
    else { this.solved[this.mode] += 1; }
    fireworks(["gold", "good", "button"], 0.45);
    sound("won");
}
// Takes away a mark that's wrong, or else works out the next thing that isn't noted yet, and notes it
fn hint_now() {
    let g = this.g();
    // (By itself, as a filter can't look into g)
    let c = g.c;
    g.helps += 1;
    sound("hint");
    for i in 0..g.n {
        if g.marks[i] != 0 && g.marks[i] != g.k[i] { g.marks[i] = 0; this.games[this.mode] = g; this.say("Something doesn't fit. I rubbed out the mark beside " + called(g, i) + ".", "hint"); return; }
    }
    if g.did >= 0 && g.did != g.c || g.out.contains(g.c) { g.did = -1; g.out = g.out.filter(|i| i != c); this.games[this.mode] = g; this.say("Something doesn't fit. Think again about who did it.", "hint"); return; }
    for t in 0..24 {
        let step = next_step(g, g.known);
        if step == () { break; }
        let before = g.known;
        g.known = step.d;
        let fresh = false;
        for i in 0..g.n {
            if step.d.k[i] != before.k[i] && g.marks[i] == 0 { fresh = true; if one_bit(step.d.k[i]) { g.marks[i] = step.d.k[i]; } }
            if (step.d.c & (1 << i)) == 0 && (before.c & (1 << i)) != 0 && !g.out.contains(i) && g.did < 0 { g.out.push(i); fresh = true; }
        }
        if one_bit(step.d.c) && g.did < 0 { g.did = bit_at(step.d.c); g.out = g.out.filter(|i| i != c); fresh = true; }
        if fresh { this.games[this.mode] = g; this.say(step_words(g, before, step), "hint"); return; }
    }
    this.games[this.mode] = g;
    this.say("Everything is noted. Close the case!", "hint");
}
// After a case: how it could be worked out, a step at a time
fn next_why() {
    let g = this.g();
    if this.why == () { this.why = #{ d: all_open(g), n: 0, words: "", done: false }; }
    let step = next_step(g, this.why.d);
    if step == () { this.why.done = true; this.why.words = "And that's everything. " + called(g, g.c) + " did it."; return; }
    this.why.words = step_words(g, this.why.d, step);
    this.why.d = step.d;
    this.why.n += 1;
    if is_solved(step.d) { this.why.done = true; }
}

/* ---- What a demo does: made cases, worked out a step at a time as hints explain them ---- */
fn watch_start() { this.hush(); this.open_made(if random(2) == 0 { "medium" } else { "large" }, true); }
fn next_press() {
    if this.screen != "play" { return (); }
    let g = this.g();
    if g.over { if this.tone == "seen" { return "next"; } this.tone = "seen"; return ["wait", 3.5]; }
    if g.did >= 0 && !g.marks.contains(0) { this.quiet_now(); return #{ act: ["spot", "check"], aim: 0.9 }; }
    this.hint_now(); this.games[this.mode].helps = 0;
    ["wait", limit(this.says.len() * 0.035, 2.0, 4.0)]
}

/* ---- What can be pressed ---- */

fn high() { 1.6 }
// How much there is on each side of the view, in views, when it's enough to use, as on a phone held sideways. Then what happened
// and the buttons have the left, and the goos have the rest of the width, where everything they say is larger
fn beside() { let b = spare()[0]; if b < 0.75 { 0.0 } else { min(b, 1.2) } }
fn part_size() { min((beside() * 2.0 + 1.0) * 0.4, 1.3) }
fn part_x(x) { let b = beside(); if b == 0.0 { x } else { 0.005 - b + x * part_size() } }
// A box in the left part: where it is on the view when it's upright, and its height from top to bottom when it isn't
fn part_box(x, y, w, h, top, tall) { if beside() == 0.0 { #{ x: x, y: y, w: w, h: h } } else { #{ x: part_x(x), y: top, w: w * part_size(), h: tall } } }
fn back_box() { part_box(0.02, 0.02, 0.13, 0.1, 0.02, 0.13) }
fn hint_box() { part_box(0.85, 0.02, 0.13, 0.1, 0.02, 0.13) }
fn clear_box() { part_box(0.03, 1.41, 0.25, 0.135, 1.4, 0.17) }
fn check_box() { part_box(0.31, 1.41, 0.66, 0.135, 1.4, 0.17) }
fn more_box() { part_box(0.3, 1.47, 0.4, 0.11, 1.42, 0.135) }
fn says_box(lift) { part_box(0.02, 1.36 - lift, 0.96, 0.232 + lift, 0.84, 0.74) }
// (What's certain can take two lines, and then the goos stand a little lower)
fn sure_words(g) { let sure = ""; for f in g.notes { sure += (if sure == "" { "" } else { " " }) + note_words(g, f); } sure }
fn row_box(g, i) { if beside() > 0.0 { let h = min(1.56 / g.n, 0.42); return #{ y: 0.02 + (1.56 - h * g.n) / 2.0 + i * h, h: h }; } let from = if sure_words(g).len() > 40 { 0.368 } else { 0.328 }; let h = min((1.362 - from) / g.n, 0.25); #{ y: from + (1.362 - from - h * g.n) / 2.0 + i * h, h: h } }
// The goos move up over what happened, to leave room for a long piece of reasoning
fn lift() { if beside() > 0.0 { 0.0 } else if this.why != () || (this.tone == "hint" && this.says.len() > 120) { 0.185 } else { 0.0 } }
fn mark_word(m) { switch m { 1 => "Honest", 2 => "Fibbing", 4 => "Muddled", _ => "Mark" } }
fn map_of() {
    let names = []; for c in content("cases" + (this.page + 1)) { names.push(c.title); }
    let stars = []; for i in 1..total() + 1 { stars.push(this.best["" + i] ?? 0); }
    #{ title: content("lands")[this.page], places: map_places(10, 0.2, 0.36, 0.6, 0.84), names: names, stars: stars, reached: this.reached(), now: this.now, first: this.page * 10 + 1, each: "Case" }
}
fn end_buttons() {
    if this.mode == "case" { if this.now < total() { [["next", "Next Case"], ["why", "Why?"], ["done", "Map"]] } else { [["done", "All Cases"], ["why", "Why?"]] } }
    else if this.mode == "today" { [["done", "Done"], ["why", "Why?"]] }
    else { [["next", "Next Case"], ["why", "Why?"], ["done", "Done"]] }
}
fn home_spots() {
    let all = [#{ id: "today", x: 0.06, y: 0.64, w: 0.88, h: 0.16, label: "Today's case" }, #{ id: "cases", x: 0.06, y: 0.825, w: 0.88, h: 0.15, label: "The forty cases" }];
    for i in 0..3 { all.push(#{ id: sizes()[i], x: 0.06 + i * 0.3, y: 1.13, w: 0.28, h: 0.36, label: ["Small new case, 3 or 4 goos", "Medium new case, 4 or 5 goos", "Large new case, 5 or 6 goos"][i] }); }
    all
}
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.screen == "home" { return home_spots(); }
    if this.screen == "look" { return [#{ id: "leave", x: 0.02, y: 0.02, w: 0.13, h: 0.1, label: "Back" }]; }
    if this.screen == "map" {
        let all = map_spots(this.map_of());
        for i in 0..4 { if i != this.page && this.reached() > i * 10 { all.push(#{ id: "land" + i, x: 0.52 + i * 0.112, y: 1.44, w: 0.104, h: 0.12, label: content("lands")[i] }); } }
        return all;
    }
    let g = this.g();
    if g.over && this.why == () { return card_spots(this.end_buttons()); }
    let all = [back_box() + #{ id: "leave", label: "Back" }];
    if this.why != () { all.push(more_box() + #{ id: "more", label: if this.why.done { "Close" } else { "Go on" } }); return all; }
    all.push(hint_box() + #{ id: "hint", label: "Hint" });
    let wide = beside() > 0.0; let left = if wide { part_x(1.0) } else { 0.0 }; let far = if wide { 0.98 + beside() } else { 0.98 };
    for i in 0..g.n {
        let b = row_box(g, i); let first = if wide { min(b.h * 1.05, 0.34) } else { 0.215 };
        b.y -= this.lift();
        let who = called(g, i);
        all.push(#{ id: "who" + i, x: left + 0.02, y: b.y, w: first, h: b.h - 0.008, label: who + if g.did == i { ", did it" } else if g.out.contains(i) { ", didn't do it" } else { "" } + if g.items[i] >= 0 { ", has " + item_name(g.items[i]) } else { "" } });
        all.push(#{ id: "mark" + i, x: left + first + 0.025, y: b.y, w: far - left - first - 0.025, h: b.h - 0.008, label: who + " says: " + line_of(g, i) + " " + (if g.marks[i] == 0 { "Not marked" } else { "Marked " + kind_word(g.marks[i]) }) });
    }
    if this.says != "" { let b = says_box(this.lift()); if !wide { b.h -= 0.002; } all.push(b + #{ id: "hush", label: this.says + " Tap to close" }); }
    else { all.push(check_box() + #{ id: "check", label: "Close the case" }); all.push(clear_box() + #{ id: "clear", label: "Clear the notes" }); }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.screen == "home" {
        sound("tap");
        switch id { "today" => this.open_today(), "cases" => { this.screen = "map"; this.page = land_of(this.reached()); } _ => this.open_made(id, false) }
        return "keep";
    }
    if this.screen == "look" { this.making = (); this.screen = "home"; sound("tap"); return "keep"; }
    if this.screen == "map" {
        sound("tap");
        if id == "close" { this.screen = "home"; }
        else if id.starts_with("land") { this.page = parse_int(id.sub_string(4)); }
        else { let n = map_choice(this.map_of(), id); if n > 0 { this.open_number(n); } }
        return "keep";
    }
    let g = this.g();
    switch id {
        "leave" | "done" => { sound("tap"); if this.why != () { this.why = (); } else { this.screen = if this.mode == "case" { "map" } else { "home" }; } }
        "next" => { sound("tap"); if this.mode == "case" { this.open_number(this.now + 1); } else { this.open_made(this.mode, true); } }
        "why" => { sound("tap"); this.next_why(); }
        "more" => { sound("tap"); if this.why.done { this.why = (); } else { this.next_why(); } }
        "hush" => { sound("tap"); this.quiet_now(); }
        "hint" => this.hint_now(),
        "check" => this.check(),
        "clear" => { for i in 0..g.n { g.marks[i] = 0; } g.did = -1; g.out = []; g.known = all_open(g); this.games[this.mode] = g; sound("rub"); }
        _ => {
            if this.tone != "" { this.quiet_now(); }
            let i = parse_int(id.sub_string(id.len() - 1));
            if id.starts_with("mark") {
                g.marks[i] = switch g.marks[i] { 0 => 1, 1 => 2, 2 => if g.mix { 4 } else { 0 }, _ => 0 };
                sound(switch g.marks[i] { 0 => "rub", 1 => "yes", 2 => "fib", _ => "half" });
            } else if id.starts_with("who") {
                // (Did it, then didn't, then nothing)
                if g.did == i { g.did = -1; g.out.push(i); sound("rub"); } else if g.out.contains(i) { g.out = g.out.filter(|j| j != i); sound("tap"); } else { g.did = i; sound("pick"); }
            }
            this.games[this.mode] = g;
        }
    }
    "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return "keep"; }
    if key == "Backspace" || key == "Escape" { if this.screen == "home" { return false; } return this.on_spot(if this.screen == "map" { "close" } else if this.screen == "play" && this.g().over && this.why == () { "done" } else { "leave" }); }
    if this.screen != "play" || this.g().over { return false; }
    let g = this.g();
    switch key {
        "h" => this.on_spot("hint"),
        "c" => this.on_spot("check"),
        "x" => this.on_spot("clear"),
        _ => { for i in 0..g.n { if key == "" + (i + 1) { return this.on_spot("mark" + i); } } false }
    }
}
fn on_frame(seconds) {
    if this.talk_frame(seconds) { return true; }
    this.since += seconds;
    if this.screen == "look" {
        this.waited += seconds;
        for t in 0..1 { if this.making == () { return "keep"; } let g = this.look_for(this.making); if g != () { this.made_one(g); return "keep"; } }
        return true;
    }
    if this.says == "" { return false; }
    if this.tone == "ask" && this.since > 4.0 { this.quiet_now(); return "keep"; }
    this.since < 5.0
}
fn finished() { false }
fn status() {
    if this.screen != "play" { return if this.streak_now() > 0 { "Your streak is " + this.streak_words() } else { "Find out who's fibbing" }; }
    let g = this.g();
    if g.over { return "Case closed, with " + earned(g) + if earned(g) == 1 { " star" } else { " stars" }; }
    let n = 0; for m in g.marks { if m != 0 { n += 1; } }
    g.title + if g.title.ends_with("?") { " Marked " } else { ". Marked " } + n + " of " + g.n
}
fn today_over() { this.mode == "today" && this.screen == "play" && this.g().over && this.g().day == today() }

// What the Share buttons say, without giving the answer away
fn share() {
    if this.screen != "play" { return ""; }
    let g = this.g();
    if !g.over { return ""; }
    let stars = earned(g);
    let out = "Goo Detective, " + (if this.mode == "today" { date_of(g.day).name } else if this.mode == "case" { "case " + this.now } else { "a " + this.mode + " case" }) + ": " + g.title + "\n";
    for i in 0..3 { out += if i < stars { "★" } else { "☆" }; }
    out += "\n" + (if g.helps == 0 { "No hints" } else if g.helps == 1 { "1 hint" } else { counted(g.helps, "hint") });
    if this.mode == "today" && this.streak_now() > 1 { out += ", " + this.streak_words() + " in a row"; }
    out
}

/* ---- Drawing ---- */

// The place the goos stand in: the police station's parlor, or one of the four lands. Solid, with a step for each goo to stand on
fn place_now() { if this.screen == "play" && this.mode == "case" { land_of(this.now) } else if this.screen == "map" { this.page } else { 4 } }
fn colors_of(place) { [["#ffcf8a", "#e08a5c", "#8f3f38"], ["#a5e6ef", "#4fb0cf", "#17587c"], ["#ffc7a0", "#a8325a", "#571838"], ["#b9b4f5", "#5a5aa8", "#26244f"], ["#ffe0a0", "#2f8a83", "#154a52"]][place] }
fn look() { colors_of(this.place_now()) }
// Where a height on the screen is in the scene, for something z in front of the back of the steps
fn scene_y(y, z) { let down = atan(3.5 / 14.0); 3.5 + (14.0 - z) * tan(atan((0.8 - y) * 0.36) - down) }
fn scene_x(x, y, z) { let down = atan(3.5 / 14.0); let up = atan((0.8 - y) * 0.36); (x - 0.5) * 0.36 * (14.0 - z) * cos(up) / cos(up - down) }
fn scene_size(y, z) { scene_x(1.0, y, z) - scene_x(0.0, y, z) }
fn window_arch(x, y, z, w, h, glass, frame) {
    stand_box(x, y - 0.12, z + 0.04, w + 0.3, h + 0.1, 0.16, frame);
    solid_can(#{ x: x, y: y + h - 0.05, z: z + 0.04, w: w + 0.3, h: 0.16, tilt: 90, color: frame });
    solid_block(#{ x: x, y: y + h / 2.0, z: z + 0.1, w: w, h: h, d: 0.1, color: glass, look: "glow" });
    solid_can(#{ x: x, y: y + h, z: z + 0.1, w: w, h: 0.1, tilt: 90, color: glass, look: "glow" });
    put_box(x, y + h / 2.0 + w * 0.2, z + 0.18, 0.08, h + w * 0.7, 0.06, frame);
    let up = y + 0.7; while up < y + h { put_box(x, up, z + 0.18, w, 0.07, 0.06, frame); up += 1.0; }
    stand_box(x, y - 0.26, z + 0.2, w + 0.5, 0.18, 0.5, frame);
}
// (Made once for each place)
fn make_place(place) {
    let c = colors_of(place);
    let wide = 22.0; let back = -2.3;
    if place == 0 {
        // A row of shops at sundown: brick, the baker's lit window, and an awning
        stand_box(0.0, -9.0, back - 0.5, wide, 20.0, 1.0, "#d98a62", "stone");
        for x in [-7.2, -2.15, 7.0] { window_arch(x, -3.6, back, 1.5, 7.4, "#ffdf96", "#7a3b3a"); }
        for x in [-7.2, -2.15, 7.0] { for up in 0..7 { let y = -3.2 + up; for k in 0..3 { put_egg(x - 0.42 + k * 0.42, y - 0.13, back + 0.32, 0.36, 0.24, ["#c9793a", "#e0a050", "#b5652f"][(up + k) % 3]); } } }
        for i in 0..22 { let x = -10.5 + i; solid_block(#{ x: x, y: 4.75, z: back + 0.8, w: 1.0, h: 0.14, d: 1.9, tilt: 26, round: 0.04, color: if i % 2 == 0 { "#e4574f" } else { "#fff4e2" } }); solid_can(#{ x: x, y: 4.33, z: back + 1.64, w: 1.0, h: 0.12, tilt: 90, color: if i % 2 == 0 { "#e4574f" } else { "#fff4e2" } }); }
        for x in [2.75, -4.6] { put_can(x, 1.0, back + 0.4, 0.13, 13.0, "#4a3040"); }
        for x in [2.1, -5.4] { put_rod(x, 3.0, back + 0.5, 0.07, 1.0, "#4a3040", 90, 0); put_lamp(x, 2.62, back + 1.0, 0.42, "#ffe9a8"); put_can(x, 2.92, back + 1.0, 0.6, 0.24, "#4a3040", 0.3); }
        stand_box(0.0, -11.0, 0.6, wide, 6.3, 6.0, "#a9705c", "stone");
    } else if place == 1 {
        // The harbor: a pier over the sea, with a lighthouse and boats
        put_box(0.0, -9.0, -30.0, 80.0, 16.0, 30.0, "#2c93bd");
        for i in 0..9 { put_box((i * 7 % 13) * 1.6 - 10.0, -0.96, -16.0 - (i * 5 % 7) * 2.0, 1.8, 0.06, 0.1, "#bff0fa"); }
        for side in [-1, 1] {
            let x = if side < 0 { -2.6 } else { 9.0 }; let z = -9.0;
            stand_can(x, -1.4, z, 5.0, 1.4, 0.7, "#7c8794", "rock");
            for i in 0..5 { let w = 1.9 - i * 0.18; solid_can(#{ x: x, y: 0.6 + i * 1.1, z: z, w: w, h: 1.1, top: 0.905, color: if i % 2 == 0 { "#fff8ee" } else { "#e4504c" } }); }
            put_can(x, 6.0, z, 1.5, 0.14, "#24506a"); put_can(x, 6.5, z, 0.75, 0.9, "#ffe9a0"); put_lamp(x, 6.45, z, 0.7, "#fff3c0"); put_can(x, 7.25, z, 1.2, 0.7, "#e4504c", 0.0);
        }
        for b in [[3.1, -7.0, "#ff8a4c", "#fff6e6"], [-9.0, -8.5, "#ffd257", "#ffe3ea"], [-6.0, -14.0, "#e4504c", "#fff6e6"]] {
            solid_ball(#{ x: b[0], y: -0.7, z: b[1], w: 2.4, h: 1.1, d: 1.1, color: b[2] }); put_can(b[0], 0.9, b[1], 0.09, 3.0, "#f4e7d0");
            solid_can(#{ x: b[0] + 0.5, y: 1.05, z: b[1], w: 1.6, h: 2.4, top: 0.0, color: b[3] });
        }
        for x in [-4.4, 2.8, 5.8, -8.0] { stand_can(x, -9.0, back + 0.4, 0.5, 14.4, 1.0, "#5d6f86"); stand_can(x, 5.2, back + 0.4, 0.62, 0.2, 1.0, "#fff8ee"); put_can(x, 4.7, back + 0.4, 0.56, 0.3, "#fff8ee"); }
        stand_box(0.0, -11.0, 0.6, wide, 6.3, 6.0, "#3f7e98");
        for i in 0..23 { put_box(-11.0 + i, -4.7, 0.62, 0.05, 0.06, 6.0, "#23566e"); }
    } else if place == 2 {
        // The theater: a red curtain in folds, gold, and lamps
        put_box(0.0, 0.0, back - 0.9, wide, 24.0, 0.4, "#4a1030");
        for i in 0..36 { solid_can(#{ x: -10.5 + i * 0.6, y: 0.0, z: back - 0.35 + (i % 2) * 0.22, w: 0.78, h: 22.0, color: if i % 2 == 0 { "#c22a4e" } else { "#9c1e42" } }); }
        put_box(0.0, 5.2, back + 0.55, wide, 1.5, 0.3, "#8a1a3c");
        for i in 0..14 { let x = -10.4 + i * 1.6; solid_ball(#{ x: x, y: 4.4, z: back + 0.6, w: 1.66, h: 1.5, d: 0.5, color: "#c22a4e" }); solid_ball(#{ x: x, y: 3.66, z: back + 0.72, w: 0.9, h: 0.12, d: 0.4, color: "#ffcb52" }); put_egg(x + 0.8, 4.2, back + 0.9, 0.18, 0.8, "#ffcb52"); }
        for x in [-2.75, 2.75, -7.5, 7.5] { stand_can(x, -9.0, back + 0.5, 0.42, 20.0, 1.0, "#e9b04a"); for up in 0..7 { put_can(x, -4.4 + up * 1.4, back + 0.5, 0.56, 0.16, "#ffe09a"); } }
        stand_box(0.0, -11.0, 0.6, wide, 6.3, 6.0, "#7d2c48");
        for i in 0..15 { let x = -10.5 + i * 1.5; stand_can(x, -4.72, 3.2, 0.5, 0.2, 0.8, "#e9b04a"); put_lamp(x, -4.42, 3.2, 0.34, "#fff0b8"); }
    } else if place == 3 {
        // The palace: old stone, tall windows full of moonlight, banners, and candles
        stand_box(0.0, -9.0, back - 0.5, wide, 20.0, 1.0, "#6a66b0", "stone");
        for x in [-2.1, 2.3, -6.6, 6.8] { window_arch(x, -3.4, back, 1.3, 6.9, "#6c93e6", "#37346e"); }
        for x in [0.1, -4.4, 4.6] { put_box(x, 2.3, back + 0.1, 1.3, 5.2, 0.12, "#8c3f9e"); put_box(x, 2.3, back + 0.14, 0.9, 5.2, 0.1, "#a955b8"); solid_star(#{ x: x, y: 3.0, z: back + 0.26, w: 0.7, h: 0.7, d: 0.14, color: "gold" }); }
        for x in [-3.2, 3.35, -8.4, 8.6] { stand_can(x, -9.0, back + 0.5, 0.7, 20.0, 1.0, "#4d4a8c", "rock"); }
        stand_box(0.0, -11.0, 0.6, wide, 6.3, 6.0, "#4a4788", "stone");
        put_box(0.0, -4.68, 0.8, 3.4, 0.08, 6.0, "#8c3f9e");
        for x in [-2.45, 2.45, -6.0, 6.0] { for k in 0..3 { let w = 0.22; stand_can(x + (k - 1) * 0.26, -4.7, 3.1 - (k % 2) * 0.2, w, 0.5 + (k % 2) * 0.3, 1.0, "#fff3dc"); put_egg(x + (k - 1) * 0.26, -4.02 + (k % 2) * 0.3, 3.1 - (k % 2) * 0.2, 0.13, 0.26, "#ffc860"); } }
    } else {
        // The station's parlor: green wallpaper, shelves of files, a lamp, and the board with pictures and string
        put_box(0.0, 0.0, back - 0.4, wide, 24.0, 0.8, "#2f8a83");
        for i in 0..22 { put_box(-10.5 + i, 0.0, back + 0.01, 0.34, 24.0, 0.04, "#3a9a90"); }
        for x in [-2.35, 7.0] {
            put_box(x, 0.0, back + 0.1, 1.9, 24.0, 0.12, "#17474c");
            for s in [-1, 1] { put_box(x + s * 0.98, 0.0, back + 0.4, 0.12, 24.0, 0.8, "#c9824f"); }
            for up in 0..12 { let y = -5.0 + up * 1.05; put_box(x, y, back + 0.4, 1.9, 0.1, 0.8, "#c9824f");
                let at = x - 0.82; for k in 0..7 { let w = 0.17 + (k * 3 + up) % 3 * 0.04; let h = 0.55 + (k * 5 + up * 3) % 4 * 0.09; solid_block(#{ x: at + w / 2.0, y: y + 0.05 + h / 2.0, z: back + 0.45, w: w - 0.02, h: h, d: 0.55, round: 0.03, color: ["#e4574f", "#ffc83d", "#4c9be8", "#fff1d6", "#8a5fd0", "#f08a4a"][(k + up * 2) % 6] }); at += w + 0.015; if at > x + 0.75 { break; } } }
        }
        for x in [2.6, -6.4] {
            put_box(x, 2.2, back + 0.08, 2.4, 3.6, 0.12, "#8f4f3a"); put_box(x, 2.2, back + 0.14, 2.16, 3.36, 0.1, "#d9a066");
            for k in 0..6 { let a = x - 0.62 + (k % 2) * 1.1 + (k % 3) * 0.08; let b = 3.3 - (k / 2) * 1.05; solid_block(#{ x: a, y: b, z: back + 0.23, w: 0.62, h: 0.7, d: 0.04, roll: (k * 7 % 5) * 5 - 10, color: "#fffaf0" }); solid_ball(#{ x: a, y: b + 0.04, z: back + 0.27, w: 0.34, h: 0.36, d: 0.08, color: ["#ff7fa8", "#58b8f0", "#9ad65c", "#ffc83d", "#a06ad6", "#f08a4a"][k] }); put_ball(a, b + 0.3, back + 0.3, 0.1, "#e4374f"); }
            for k in 0..3 { put_rod(x - 0.02, 3.6 - k * 1.05, back + 0.32, 0.035, 1.12, "#e4374f", 0, 84 + k * 7); }
        }
        stand_box(0.0, -11.0, 0.6, wide, 6.3, 6.0, "#b5573f");
        put_box(0.0, -4.69, 1.0, 8.0, 0.05, 5.0, "#e9c27a"); put_box(0.0, -4.67, 1.0, 7.5, 0.05, 4.6, "#c04a50");
    }
}
// A step across the scene, its top at 0
fn make_step(place) {
    let front = [ "#f6d9b0", "#e8f3f4", "#a62a4c", "#7d79c4", "#d98d58"][place]; let edge = ["#b56a4a", "#4f7fa0", "#ffcb52", "#524e96", "#f4b878"][place];
    solid_block(#{ y: -0.11, z: -0.95, w: 22.0, h: 0.22, d: 2.5, round: 0.05, color: front, look: if place == 3 { "stone" } else { "plain" } });
    solid_block(#{ y: -0.25, z: 0.2, w: 22.0, h: 0.12, d: 0.12, round: 0.05, color: edge });
    if place == 1 { for i in 0..23 { put_box(-11.0 + i, 0.003, -0.95, 0.04, 0.012, 2.5, "#8fb3c4"); } }
    if place == 2 { for i in 0..45 { put_ball(-11.0 + i * 0.5, -0.33, 0.22, 0.13, "#ffcb52"); } }
}
fn draw_place() {
    let place = this.place_now();
    let c = colors_of(place);
    camera(0, 3.5, 14.0, 0, 0, 0, 20.4);
    sunlight(-0.45, 0.75, 0.75, [0.95, 1.05, 0.95, 0.75, 0.95][place]);
    if place == 1 { sky("#3f9fe0", "#d8f4fb"); haze("#d8f4fb", 26, 90); } else { sky(c[1], c[2]); }
    if model("place" + place) { make_place(place); end_model(); }
    solid_model("place" + place, #{});
}
fn draw() {
    this.draw_place();
    switch this.screen { "home" => this.draw_home(), "map" => this.draw_map(), "look" => this.draw_look(), _ => this.draw_play() }
    this.draw_talk();
}
fn glass(x, y, s) {
    line(x + s * 0.26, y + s * 0.26, x + s * 0.62, y + s * 0.62, s * 0.17, "#6a3fa0");
    plain_oval(x - s * 0.4, y - s * 0.4, s * 0.8, s * 0.8, "#dff6ff70");
    ring(x - s * 0.43, y - s * 0.43, s * 0.86, s * 0.86, s * 0.12, "gold");
    plain_oval(x - s * 0.24, y - s * 0.26, s * 0.2, s * 0.13, "#ffffffc0");
}
fn draw_home() {
    text("Goo Detective", 0.504, 0.075, 0.095, "shade"); text("Goo Detective", 0.5, 0.07, 0.095, "light");
    for i in 0..3 { let p = content("goos")[[0, 5, 8][i]]; goo(#{ name: "home" + i, x: 0.1 + i * 0.21, y: 0.155 + (if i == 1 { -0.012 } else { 0.0 }), size: 0.175, color: p.color, mood: ["worried", "happy", "joy"][i] }); }
    goo(#{ name: "you", x: 0.74, y: 0.165, size: 0.165, color: "hero", mood: "happy" });
    worn_picture("top_hat", 0.767, 0.108, 0.095, "#3a2c66");
    glass(0.92, 0.265, 0.1);
    this.draw_streak(0.35 - 0.02, "button");
    let b = this.spots();
    if this.talking() { b = home_spots(); }
    let g = this.games["today"];
    let now = g != () && g.day == today();
    let done = this.day_went(today()) > 0;
    draw_today(b[0], if done { "See Today's Case" } else if now { "Go On with Today's" } else { "Today's Case" }, done);
    let stars = 0; for id in this.best.keys() { stars += this.best[id]; }
    rect(b[1].x, b[1].y, b[1].w, b[1].h, 0.05, "case");
    glass(b[1].x + 0.075, b[1].y + 0.068, 0.085);
    text("The Forty Cases", 0.53, b[1].y + 0.058, 0.06, "light");
    text(if this.best.len() == 0 { "Start with number 1" } else { "Solved " + this.best.len() + " of 40, with " + counted(stars, "star") }, 0.53, b[1].y + 0.112, 0.038, "light");
    rect(0.2, 1.022, 0.6, 0.082, 0.041, "shade"); text("New cases, without end", 0.5, 1.064, 0.046, "light");
    for i in 0..3 {
        let s = b[2 + i];
        rect(s.x, s.y, s.w, s.h, 0.05, ["good", "button", "plum"][i]);
        let n = [3, 4, 6][i];
        for k in 0..n { let across = if n > 4 { 3 } else { n }; let size = [0.075, 0.062, 0.062][i]; let row = k / across; let p = content("goos")[(i * 5 + k * 3) % 16]; goo(#{ name: "size" + i + k, x: s.x + s.w / 2.0 + (k % across - (across - 1) / 2.0) * size * 1.05 - size / 2.0, y: s.y + (if n > 4 { 0.03 + row * 0.07 } else { 0.06 }), size: size, color: p.color, mood: "happy" }); }
        text(["Small", "Medium", "Large"][i], s.x + s.w / 2.0, s.y + 0.21, 0.056, "light");
        text(["3 or 4 goos", "4 or 5 goos", "5 or 6 goos"][i], s.x + s.w / 2.0, s.y + 0.262, 0.036, "light");
        let old = this.games[sizes()[i]];
        text(if old != () && !old.over { "Go on" } else if this.solved[sizes()[i]] > 0 { "Solved: " + this.solved[sizes()[i]] } else { "" }, s.x + s.w / 2.0, s.y + 0.315, 0.036, "gold");
    }
}
fn draw_map() {
    let m = this.map_of();
    rect(0.1, 0.026, 0.8, 0.1, 0.05, fade("shade", 0.8));
    rect(0.05, 0.215, 0.9, 1.15, 0.07, fade(this.look()[2], 0.5));
    draw_map_of(m);
    for i in 0..4 { let open = this.reached() > i * 10; let x = 0.52 + i * 0.112; rect(x, 1.44, 0.104, 0.12, 0.03, if i == this.page { "gold" } else if open { "button" } else { "#ffffff30" }); if open { text("" + (i + 1), x + 0.052, 1.502, 0.055, if i == this.page { "ink" } else { "light" }); } else { rect(x + 0.034, 1.495, 0.036, 0.03, 0.006, "light"); ring(x + 0.039, 1.474, 0.026, 0.03, 0.006, "light"); } }
}
fn draw_look() {
    rect(0.02, 0.02, 0.13, 0.1, 0.045, "shade"); sign("arrow", 0.055, 0.04, 0.06, 0.06, "light", 180);
    let t = this.waited;
    goo(#{ name: "you", x: 0.36, y: 0.52, size: 0.28, color: "hero", mood: "happy" });
    worn_picture("top_hat", 0.395, 0.4, 0.2, "#3a2c66");
    glass(0.5 + sin(t * 2.6) * 0.26, 0.76 + cos(t * 3.3) * 0.05, 0.16);
    text("Looking for a case...", 0.5, 0.98, 0.062, "light");
}
fn draw_mark(x, y, s, m) {
    rect(x, y, s, s, s * 0.3, ["#8d87a8", "good", "bad", "", "plum"][m]);
    if m == 0 { text("?", x + s / 2.0, y + s * 0.54, s * 0.78, "light"); }
    else if m == 1 { plain_sign("check", x + s * 0.16, y + s * 0.18, s * 0.68, s * 0.66, "light"); }
    else if m == 2 { plain_sign("cross", x + s * 0.18, y + s * 0.18, s * 0.64, s * 0.64, "light"); }
    else { plain_sign("check", x + s * 0.06, y + s * 0.1, s * 0.46, s * 0.46, "light"); plain_sign("cross", x + s * 0.47, y + s * 0.46, s * 0.42, s * 0.42, "light"); }
}
fn draw_play() {
    let g = this.g();
    let c = this.look();
    let place = this.place_now();
    if model("step" + place) { make_step(place); end_model(); }
    let list = if this.talking() { [] } else { this.spots() };
    let wide = beside() > 0.0; let z = if wide { part_size() } else { 1.0 }; let top = if wide { 0.0425 } else { 0.0275 };
    let b = back_box(); rect(b.x, b.y, b.w, b.h, 0.045, "shade"); sign("arrow", b.x + b.w / 2.0 - 0.03, b.y + b.h / 2.0 - 0.03, 0.06, 0.06, "light", 180);
    badge(if this.mode == "today" { date_of(g.day).name } else if this.mode == "case" { "Case " + this.now } else { ["Small Case", "Medium Case", "Large Case"][sizes().index_of(this.mode)] }, part_x(0.165), top, 0.38 * z);
    star_badge(earned(g), part_x(0.56), top, 0.275 * z);
    if !g.over { let b = hint_box(); rect(b.x, b.y, b.w, b.h, 0.045, "shade"); let x = b.x + b.w / 2.0; let y = b.y + b.h / 2.0; plain_oval(x - 0.028, y - 0.036, 0.056, 0.056, "gold"); plain_rect(x - 0.014, y + 0.014, 0.028, 0.022, 0.006, "light"); }
    let lift = this.lift();
    let up = glide("lift", lift);
    // What happened, and what's certain
    if wide {
        let sure = sure_words(g); let x = part_x(0.02); let w = 0.96 * z; let mid = x + w / 2.0;
        rect(x, 0.185, w, 0.63, 0.055, "paper");
        text(g.title, mid, 0.25, fits(g.title, w - 0.12, 0.078), "ink");
        text_box(g.what, x + 0.05, 0.3, w - 0.1, if sure == "" { 0.46 } else { 0.24 }, 0.062, "soft");
        if sure != "" { plain_rect(x + 0.03, 0.56, w - 0.06, 0.215, 0.04, "#ffe08a"); plain_sign("star", x + 0.055, 0.635, 0.065, 0.065, "#c07a10"); text_box(sure, x + 0.135, 0.57, w - 0.185, 0.195, 0.062, "ink"); }
    } else if lift == 0.0 {
        let sure = sure_words(g); let two = sure.len() > 40; let more = if two { 0.04 } else { 0.0 };
        rect(0.03, 0.135, 0.94, 0.182 + more, 0.04, "paper");
        text(g.title, 0.5, 0.166, fits(g.title, 0.86, 0.052), "ink");
        text_box(g.what, 0.05, 0.188, 0.9, 0.05, 0.039, "soft");
        if sure != "" { plain_rect(0.05, 0.242, 0.9, 0.064 + more, 0.02, "#ffe08a"); plain_sign("star", 0.064, 0.254 + more / 2.0, 0.04, 0.04, "#c07a10"); if two { text_box(sure, 0.11, 0.245, 0.83, 0.1, 0.043, "ink"); } else { text(sure, 0.52, 0.275, fits(sure, 0.82, 0.043), "ink"); } }
    }
    let shown = if this.why != () { this.why.d } else { () };
    for i in 0..g.n {
        let b = row_box(g, i);
        b.y -= if wide { 0.0 } else { up };
        let p = content("goos")[g.cast[i]];
        let k = if shown != () { if one_bit(shown.k[i]) { shown.k[i] } else { 0 } } else { g.marks[i] };
        let did = if shown != () { shown.c == 1 << i } else { g.did == i };
        let out = if shown != () { (shown.c & (1 << i)) == 0 } else { g.out.contains(i) };
        let h = b.h - 0.012;
        // The step it stands on
        let foot = scene_y(b.y + h, 0.0);
        solid_model("step" + place, #{ y: foot });
        let from = if wide { part_x(1.0) } else { 0.0 }; let first = if wide { min(b.h * 1.05, 0.34) } else { 0.215 };
        let s = min(h * 0.72, if wide { 0.27 } else { 0.19 });
        if g.items[i] >= 0 && h < (if wide { 0.3 } else { 0.2 }) { s *= 0.86; }
        let mood = if g.over { if g.c == i { "surprised" } else if g.k[i] == 2 { "worried" } else { "joy" } } else if k == 2 { "worried" } else if k == 1 { "joy" } else { "happy" };
        let x = scene_x(from + 0.034 + s * 0.56, b.y + h, 0.02);
        if did { solid_can(#{ x: x, y: foot + 0.02, z: 0.02, w: if wide { s * 1.3 * scene_size(b.y + h, 0.02) } else { 1.12 }, h: 0.05, color: "#ffd84a", look: "glow" }); }
        let looks = #{ name: "row" + g.cast[i], x: x, y: foot + 0.01, z: 0.02, size: s * scene_size(b.y + h, 0.02), color: if out { mix(p.color, "#8b8798", 0.6) } else { p.color }, mood: if did && !g.over { "surprised" } else { mood }, clear: 0.45 };
        solid_goo(looks);
        if g.items[i] >= 0 { let t = min(s * 0.56, if wide { 0.13 } else { 0.085 }); let right = from + first + 0.001; let thing = content("things")[g.items[i]]; plain_oval(right - t / 2.0 - 0.008, b.y, t + 0.016, t + 0.016, "ink"); plain_oval(right - t / 2.0 - 0.004, b.y + 0.004, t + 0.008, t + 0.008, "#fffdf6"); worn_picture(thing[0], right - t / 2.0 + t * 0.06, b.y + 0.008 + t * 0.06, t * 0.88, thing[2]); }
        if did { glass(from + 0.07 * if wide { 1.4 } else { 1.0 }, b.y + h * 0.7, s * 0.44); }
        if out { let t = s * 0.4; plain_oval(from + 0.034, b.y + h * 0.18, t, t, "shade"); plain_sign("cross", from + 0.034 + t * 0.22, b.y + h * 0.18 + t * 0.22, t * 0.56, t * 0.56, "light"); }
        // What it says, in a bubble with its name, and what you think of it
        let left = from + first + 0.047; let w = if wide { 0.98 + beside() - left } else { 0.716 }; let top = b.y + 0.004; let tall = h - 0.01;
        let part = if wide { 0.2 } else { 0.144 }; let big = if wide { min(h / 0.25, 1.35) } else { 1.0 };
        plain_triangle(left - 0.026, b.y + h * 0.52, 0.05, 0.034, "paper");
        rect(left, top, w, tall, 0.032, "paper");
        text_left(p.who, left + 0.024, top + 0.03 * big, 0.038 * big, p.dark);
        text_box(line_of(g, i), left + 0.012, top + 0.05 * big, w - part - 0.016, tall - 0.007 - 0.05 * big, if wide { 0.075 } else { 0.0455 }, "ink");
        plain_rect(left + w - part, top, part, tall - 0.012, 0.03, ["#ebe7f2", "#d6f2dd", "#ffdfe0", "", "#ecdffa"][k]);
        let m = min(tall * 0.62, 0.105 * big); let mid = left + w - part / 2.0;
        draw_mark(mid - m / 2.0, top + tall * 0.43 - m / 2.0 - 0.008, m, k);
        text(mark_word(k), mid, top + tall * 0.43 + m / 2.0 + 0.012 * big, 0.034 * big, ["soft", "#146b36", "#b0233a", "", "#6a35a5"][k]);
    }
    if this.why != () {
        if wide { let b = says_box(0.0); rect(b.x, b.y, b.w, b.h, 0.055, "button"); rect(b.x + 0.012, b.y + 0.012, b.w - 0.024, b.h - 0.024, 0.045, "paper"); text_box(this.why.words, b.x + 0.045, b.y + 0.03, b.w - 0.09, 0.53, 0.062, "ink"); }
        else {
            rect(0.02, 1.15, 0.96, 0.44, 0.045, "button"); rect(0.03, 1.16, 0.94, 0.42, 0.038, "paper");
            text_box(this.why.words, 0.055, 1.172, 0.89, 0.285, 0.043, "ink");
        }
        draw_button(spot_named(list, "more"), if this.why.done { "I See!" } else { "Go On" });
    } else if this.says != "" && !this.talking() {
        let ink = switch this.tone { "bad" => "bad", "new" => "plum", "hint" => "button", _ => "shade" };
        let b = says_box(lift);
        rect(b.x, b.y, b.w, b.h, 0.045, ink); rect(b.x + 0.01, b.y + 0.01, b.w - 0.02, b.h - 0.02, 0.038, "paper");
        text_box(this.says, b.x + 0.035, b.y + if wide { 0.03 } else { 0.015 }, b.w - 0.07, b.h - if wide { 0.13 } else { 0.067 }, if wide { 0.062 } else { 0.043 }, "ink");
        text("Tap to close", b.x + b.w / 2.0, b.y + b.h - if wide { 0.055 } else { 0.035 }, 0.034 * z, "soft");
    } else if !g.over && list.len() > 0 {
        draw_button(spot_named(list, "clear"), "Clear", "off", true);
        let ready = g.did >= 0 && !g.marks.contains(0);
        draw_button(spot_named(list, "check"), "Close the Case", if ready { "good" } else { "off" }, true);
    }
    if g.over && this.why == () { let p = content("goos")[g.cast[g.c]]; let end = g.end; end.replace("{c}", p.who); draw_card(#{ title: ["Case closed!", "Well done!", "Brilliant!"][earned(g) - 1], good: true, stars: earned(g), goo: p.color, mood: "surprised", says: " " }, this.end_buttons()); text_box(end, 0.14, card_top() + 0.4, 0.72, 0.115, 0.046, "ink"); }
}
