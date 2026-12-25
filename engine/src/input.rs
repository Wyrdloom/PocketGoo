/// Something other than a grid cell that can be pressed: a button piece, or a spot the script gives.
#[derive(Clone, Debug, PartialEq)]
pub struct Spot {
    pub id: String,
    pub x: f32,
    pub y: f32,
    pub w: f32,
    pub h: f32,
    pub label: String,
    /// It can be picked up and dropped on another spot.
    pub drag: bool,
    /// It's held down, such as to steer, so a touch on it never scrolls the page.
    pub hold: bool,
    /// Small and close to others: a finger takes the nearest one, can slide to another, and presses it on letting go.
    pub aim: bool,
    pub button: bool,
    pub key: String,
}

impl Spot {
    fn has(&self, x: f32, y: f32) -> bool {
        x >= self.x && x < self.x + self.w && y >= self.y && y < self.y + self.h
    }

    pub fn middle(&self) -> (f32, f32) {
        (self.x + self.w / 2.0, self.y + self.h / 2.0)
    }
}

/// Where the grid is, and how many cells it has.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Board {
    pub x: f32,
    pub y: f32,
    pub w: f32,
    pub h: f32,
    pub rows: usize,
    pub cols: usize,
    /// How much of a cell, from its middle out, a drag has to touch, or 0 for all of it.
    pub near: f32,
    /// A press shows where it is, can slide to another cell, and counts on letting go.
    pub aim: bool,
    /// Holding a cell does something of its own.
    pub holds: bool,
}

impl Board {
    /// The cell a drag is on: none between cells, when only their middles count.
    fn dragged_to(&self, x: f32, y: f32) -> Option<(usize, usize)> {
        let at = self.cell_at(x, y)?;
        let (mx, my) = self.middle(at.0, at.1);
        let off = ((x - mx) / self.w * self.cols as f32).hypot((y - my) / self.h * self.rows as f32) * 2.0;
        (self.near <= 0.0 || off <= self.near).then_some(at)
    }

    pub fn cell_at(&self, x: f32, y: f32) -> Option<(usize, usize)> {
        let along = |v: f32, count: usize| (0.0..1.0).contains(&v).then(|| ((v * count as f32) as usize).min(count - 1));
        Some((along((y - self.y) / self.h, self.rows)?, along((x - self.x) / self.w, self.cols)?))
    }

    /// The cell a finger aims at, which can be half a cell outside the board.
    fn aimed_at(&self, x: f32, y: f32) -> Option<Focus> {
        let along = |v: f32, count: usize| (-0.5..count as f32 + 0.5).contains(&v).then(|| (v.max(0.0) as usize).min(count - 1));
        Some(Focus::Cell(along((y - self.y) / self.h * self.rows as f32, self.rows)?, along((x - self.x) / self.w * self.cols as f32, self.cols)?))
    }

    pub fn middle(&self, row: usize, col: usize) -> (f32, f32) {
        (self.x + (col as f32 + 0.5) * self.w / self.cols as f32, self.y + (row as f32 + 0.5) * self.h / self.rows as f32)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PointerPhase {
    Down,
    Move,
    Up,
    /// Held in place for a while, or pressed with the right mouse button.
    Long,
    /// The browser took the touch over, such as for a system gesture.
    Cancel,
}

/// What a script is told about.
#[derive(Clone, Debug, PartialEq)]
pub enum Event {
    /// A cell was pressed and let go, or chosen with Enter or Space.
    Tap(usize, usize),
    Long(usize, usize),
    /// A press moved onto a cell. The first of a drag is the cell it started on, with `first` set.
    Drag { row: usize, col: usize, first: bool },
    /// A drag over cells ended.
    DragEnd,
    Button(String),
    Spot(String),
    /// A spot was dropped on another, or on nothing.
    Drop { id: String, over: String },
    /// The keyboard or a controller moved to a cell.
    Focus(usize, usize),
    /// Presses that hit nothing above, for games with things that move freely.
    Press(f32, f32),
    /// Such a press was held in place, or it was made with the right mouse button.
    Hold(f32, f32),
    Move(f32, f32),
    Release(f32, f32),
}

#[derive(Clone, Debug, PartialEq)]
pub enum Focus {
    Cell(usize, usize),
    Spot(String),
}

#[derive(Clone, Debug, PartialEq)]
enum Held {
    Cell { at: (usize, usize), dragging: bool },
    /// On a cell or spot that's aimed at, or on none of them for now.
    Aim(Option<Focus>),
    Spot { id: String, button: bool, drag: bool, from: (f32, f32), moved: bool },
    /// On nothing. Only the first such finger tells the script what it does, and `fingers` gives them all.
    Free { from: (f32, f32), first: bool },
}

/// Turns touch, mouse, and keys into what a script is told, so scripts never do.
#[derive(Clone, Debug, Default)]
pub struct Input {
    pub board: Option<Board>,
    pub focus: Option<Focus>,
    /// The focus was last moved with the keyboard, so it's worth showing.
    pub by_keys: bool,
    /// `Jump` left the board for its buttons and spots, so arrows and Enter are for those. Has the place to go back to.
    pub jumped: Option<Focus>,
    held: Option<Held>,
    at: (f32, f32),
    /// Which finger `held` is for, and what the other fingers hold.
    finger: u32,
    others: Vec<(u32, Held, (f32, f32))>,
    /// A press beside a small spot counts for it. (Where the script takes presses anywhere, only those it does nothing with.)
    pub reaches: bool,
}

/// How far a press moves, in game units, before it's a drag.
const DRAG_FROM: f32 = 0.02;

/// How much room a finger needs, in game units: about 40 px on a phone. Anything smaller is reached from just beside it.
const FINGER: f32 = 0.1;

impl Input {
    pub fn new(board: Option<Board>) -> Self {
        Self { board, ..Self::default() }
    }

    /// What one of several fingers does. More fingers can press buttons and spots while another moves something, but only one
    /// presses freely or drags. A script that follows more, such as for two players, asks for `fingers`.
    pub fn touch(&mut self, finger: u32, phase: PointerPhase, x: f32, y: f32, spots: &[Spot]) -> Vec<Event> {
        if finger != self.finger {
            if let Some(held) = self.held.take() {
                self.others.push((self.finger, held, self.at));
            }
            self.finger = finger;
            if let Some(i) = self.others.iter().position(|other| other.0 == finger) {
                let (_, held, at) = self.others.remove(i);
                (self.held, self.at) = (Some(held), at);
            } else if phase != PointerPhase::Down {
                self.go_back();
                return Vec::new();
            }
        }
        let mut events = self.pointer(phase, x, y, spots);
        if phase == PointerPhase::Down && !self.others.is_empty() {
            let taken = |held: &Held| matches!(held, Held::Free { first: true, .. } | Held::Cell { .. } | Held::Aim(_) | Held::Spot { drag: true, .. });
            if self.held.as_ref().is_some_and(taken) && self.others.iter().any(|(_, held, _)| taken(held)) {
                self.held = matches!(self.held, Some(Held::Free { .. })).then_some(Held::Free { from: (x, y), first: false });
                events.clear();
            }
        }
        if self.held.is_none() {
            self.go_back();
        }
        events
    }

    /// Goes back to a finger that's still down.
    fn go_back(&mut self) {
        if let Some((finger, held, at)) = self.others.pop() {
            (self.finger, self.held, self.at) = (finger, Some(held), at);
        }
    }

    /// Every finger that's on none of the buttons, spots, and cells: its number, where it is, and where it came down.
    pub fn fingers(&self) -> Vec<(u32, (f32, f32), (f32, f32))> {
        let holds = self.held.iter().map(|held| (self.finger, held, self.at)).chain(self.others.iter().map(|(finger, held, at)| (*finger, held, *at)));
        let mut all: Vec<_> = holds.filter_map(|(finger, held, at)| if let Held::Free { from, .. } = held { Some((finger, at, *from)) } else { None }).collect();
        all.sort_by_key(|(finger, ..)| *finger);
        all
    }

    /// The buttons and spots under a finger now.
    pub fn pressing(&self) -> Vec<String> {
        self.held.iter().chain(self.others.iter().map(|other| &other.1)).filter_map(|held| if let Held::Spot { id, .. } | Held::Aim(Some(Focus::Spot(id))) = held { Some(id.clone()) } else { None }).collect()
    }

    /// What a finger aims at now, to show what letting go will press.
    pub fn aimed(&self) -> Option<Focus> {
        self.held.iter().chain(self.others.iter().map(|other| &other.1)).find_map(|held| if let Held::Aim(at) = held { at.clone() } else { None })
    }

    /// A small spot so close beside a press that it's what was meant.
    pub fn beside<'a>(&self, x: f32, y: f32, spots: &'a [Spot]) -> Option<&'a Spot> {
        let off = |spot: &Spot| {
            let past = |at: f32, from: f32, size: f32| (from - at).max(at - from - size).max(0.0);
            let (dx, dy) = (past(x, spot.x, spot.w), past(y, spot.y, spot.h));
            (dx <= (FINGER - spot.w) / 2.0 + 1e-6 || dx == 0.0).then_some(())?;
            (dy <= (FINGER - spot.h) / 2.0 + 1e-6 || dy == 0.0).then_some(dx.hypot(dy))
        };
        if self.board.and_then(|board| board.cell_at(x, y)).is_some() || spots.iter().any(|spot| spot.aim && spot.has(x, y)) { return None; }
        let near = spots.iter().filter(|spot| !spot.aim).filter_map(|spot| Some((off(spot)?, spot)));
        near.min_by(|a, b| a.0.total_cmp(&b.0)).map(|(_, spot)| spot)
    }

    /// The spot a finger presses: what's right under it, or a small one beside it.
    fn under<'a>(&self, x: f32, y: f32, spots: &'a [Spot]) -> Option<&'a Spot> {
        let beside = || if self.reaches { self.beside(x, y, spots) } else { None };
        spots.iter().rev().find(|spot| !spot.aim && spot.has(x, y)).or_else(beside)
    }

    /// The spot to aim at whose middle is nearest, when it's no further off than the spot is long, nor a finger past a long one.
    fn aim_at(&self, x: f32, y: f32, spots: &[Spot]) -> Option<Focus> {
        let far = |spot: &Spot| (x - spot.middle().0).hypot(y - spot.middle().1);
        let past = |at: f32, from: f32, size: f32| (from - at).max(at - from - size).max(0.0);
        let close = |spot: &Spot| far(spot) <= spot.w.max(spot.h).max(FINGER / 2.0) && past(x, spot.x, spot.w).hypot(past(y, spot.y, spot.h)) <= FINGER;
        let near = spots.iter().filter(|spot| spot.aim && close(spot)).min_by(|a, b| far(a).total_cmp(&far(b)));
        near.map(|spot| Focus::Spot(spot.id.clone())).or_else(|| self.board.filter(|board| board.aim).and_then(|board| board.aimed_at(x, y)))
    }

    pub fn let_go(&mut self) {
        self.others.clear();
        self.held = None;
    }

    fn pointer(&mut self, phase: PointerPhase, x: f32, y: f32, spots: &[Spot]) -> Vec<Event> {
        self.at = (x, y);
        self.by_keys = false;
        self.jumped = None;
        let cell = self.board.and_then(|board| board.cell_at(x, y));
        match phase {
            PointerPhase::Down => {
                // (What's drawn last is on top)
                if let Some(spot) = self.under(x, y, spots) {
                    if !spot.button {
                        self.focus = Some(Focus::Spot(spot.id.clone()));
                    }
                    self.held = Some(Held::Spot { id: spot.id.clone(), button: spot.button, drag: spot.drag, from: (x, y), moved: false });
                } else if let Some(at) = self.aim_at(x, y, spots).filter(|at| cell.is_some() || matches!(at, Focus::Spot(_))) {
                    self.focus = Some(at.clone());
                    self.held = Some(Held::Aim(Some(at)));
                } else if let Some((row, col)) = cell {
                    self.focus = Some(Focus::Cell(row, col));
                    self.held = Some(Held::Cell { at: (row, col), dragging: false });
                } else {
                    self.held = Some(Held::Free { from: (x, y), first: true });
                    return vec![Event::Press(x, y)];
                }
            }
            PointerPhase::Move if matches!(self.held, Some(Held::Aim(_))) => {
                let at = self.aim_at(x, y, spots);
                self.focus.clone_from(&at);
                self.held = Some(Held::Aim(at));
            }
            PointerPhase::Move => match &mut self.held {
                Some(Held::Cell { at, dragging }) => {
                    let (from, Some(to)) = (*at, self.board.and_then(|board| board.dragged_to(x, y))) else { return Vec::new() };
                    if from == to {
                        return Vec::new();
                    }
                    let mut events = Vec::new();
                    if !*dragging {
                        events.push(Event::Drag { row: from.0, col: from.1, first: true });
                    }
                    *dragging = true;
                    *at = to;
                    self.focus = Some(Focus::Cell(to.0, to.1));
                    // A quick swipe skips cells between two moves, so fill them in.
                    let steps = from.0.abs_diff(to.0).max(from.1.abs_diff(to.1));
                    for step in 1..=steps {
                        let along = |a: usize, b: usize| (a as f32 + (b as f32 - a as f32) * step as f32 / steps as f32).round() as usize;
                        events.push(Event::Drag { row: along(from.0, to.0), col: along(from.1, to.1), first: false });
                    }
                    return events;
                }
                Some(Held::Spot { drag: true, from, moved, .. }) => {
                    *moved |= (x - from.0).hypot(y - from.1) > DRAG_FROM;
                }
                Some(Held::Free { first: true, .. }) => return vec![Event::Move(x, y)],
                _ => {}
            },
            PointerPhase::Up => match self.held.take() {
                Some(Held::Aim(_)) => {
                    return match self.aim_at(x, y, spots) {
                        Some(Focus::Cell(row, col)) => vec![Event::Tap(row, col)],
                        Some(Focus::Spot(id)) => vec![Event::Spot(id)],
                        None => Vec::new(),
                    };
                }
                Some(Held::Cell { dragging: true, .. }) => return vec![Event::DragEnd],
                Some(Held::Cell { at, .. }) if cell == Some(at) => return vec![Event::Tap(at.0, at.1)],
                Some(Held::Spot { id, moved: true, from, .. }) => {
                    let over = Self::dropped_on(&id, (x - from.0, y - from.1), (x, y), spots).map(|spot| spot.id.clone()).unwrap_or_default();
                    return vec![Event::Drop { id, over }];
                }
                Some(Held::Spot { id, button, .. }) if self.under(x, y, spots).is_some_and(|spot| spot.id == id) => {
                    return vec![if button { Event::Button(id) } else { Event::Spot(id) }];
                }
                Some(Held::Free { first: true, .. }) => return vec![Event::Release(x, y)],
                _ => {}
            },
            PointerPhase::Long => {
                // (A cell that's aimed at can be held too, when that does something)
                if let (Some(Held::Aim(Some(Focus::Cell(row, col)))), Some(true)) = (&self.held, self.board.map(|board| board.holds)) {
                    let at = (*row, *col);
                    self.held = None;
                    return vec![Event::Long(at.0, at.1)];
                }
                if let (Some(Held::Cell { dragging: false, .. }) | None, Some(cell)) = (&self.held, cell) {
                    self.held = None;
                    self.focus = Some(Focus::Cell(cell.0, cell.1));
                    return vec![Event::Long(cell.0, cell.1)];
                }
                let free = match &self.held {
                    Some(held) => matches!(held, Held::Free { first: true, .. }),
                    None => !spots.iter().any(|spot| spot.has(x, y)),
                };
                if cell.is_none() && free {
                    return vec![Event::Hold(x, y)];
                }
            }
            PointerPhase::Cancel => match self.held.take() {
                Some(Held::Free { first: true, .. }) => return vec![Event::Release(x, y)],
                Some(Held::Cell { dragging: true, .. }) => return vec![Event::DragEnd],
                _ => {}
            },
        }
        Vec::new()
    }

    /// What a dragged spot would be dropped on: what the finger is on, or else what it covers most of.
    pub fn dropped_on<'a>(id: &str, moved: (f32, f32), at: (f32, f32), spots: &'a [Spot]) -> Option<&'a Spot> {
        let other = |spot: &&Spot| !spot.button && spot.id != id;
        let near = || {
            let own = spots.iter().find(|spot| spot.id == id)?;
            let (left, top) = (own.x + moved.0, own.y + moved.1);
            let shared = |spot: &Spot| {
                let wide = (left + own.w).min(spot.x + spot.w) - left.max(spot.x);
                let high = (top + own.h).min(spot.y + spot.h) - top.max(spot.y);
                wide.max(0.0) * high.max(0.0)
            };
            spots.iter().filter(other).filter(|spot| shared(spot) > 0.0).max_by(|a, b| shared(a).total_cmp(&shared(b)))
        };
        spots.iter().rev().filter(other).find(|spot| spot.has(at.0, at.1)).or_else(near)
    }

    /// Where the finger is that drags a spot.
    pub fn dragged_at(&self) -> Option<(f32, f32)> {
        let dragging = |held: &Held| matches!(held, Held::Spot { moved: true, .. });
        if self.held.as_ref().is_some_and(dragging) { return Some(self.at); }
        self.others.iter().find(|other| dragging(&other.1)).map(|other| other.2)
    }

    /// The finger on something that can be carried.
    pub fn carrier(&self) -> Option<u32> {
        let holds = self.held.iter().map(|held| (self.finger, held)).chain(self.others.iter().map(|other| (other.0, &other.1)));
        holds.into_iter().find_map(|(finger, held)| matches!(held, Held::Spot { drag: true, .. }).then_some(finger))
    }

    /// The spot being dragged, and how far it has moved.
    pub fn dragged(&self) -> Option<(&str, f32, f32)> {
        let holds = self.held.iter().map(|held| (held, self.at)).chain(self.others.iter().map(|other| (&other.1, other.2)));
        holds.into_iter().find_map(|(held, at)| match held {
            Held::Spot { id, from, moved: true, .. } => Some((id.as_str(), at.0 - from.0, at.1 - from.1)),
            _ => None,
        })
    }

    /// Whether a button is being pressed now, to draw it so.
    pub fn is_pressing(&self, button: &str) -> bool {
        self.held.iter().chain(self.others.iter().map(|other| &other.1)).any(|held| matches!(held, Held::Spot { id, button: true, .. } if id == button))
    }

    /// The events a key makes, or `None` when there's no use for it.
    pub fn key(&mut self, key: &str, spots: &[Spot]) -> Option<Vec<Event>> {
        if let Some(button) = spots.iter().find(|spot| spot.button && !spot.key.is_empty() && spot.key.eq_ignore_ascii_case(key)) {
            self.by_keys = false;
            return Some(vec![Event::Button(button.id.clone())]);
        }
        let step = match key {
            "ArrowUp" => (-1, 0),
            "ArrowDown" => (1, 0),
            "ArrowLeft" => (0, -1),
            "ArrowRight" => (0, 1),
            "Enter" | " " => {
                return Some(match self.focus.clone() {
                    Some(Focus::Cell(row, col)) => vec![Event::Tap(row, col)],
                    Some(Focus::Spot(id)) => match spots.iter().find(|spot| spot.id == id) {
                        Some(spot) if spot.button => vec![Event::Button(id)],
                        Some(_) => vec![Event::Spot(id)],
                        None => Vec::new(),
                    },
                    None => return None,
                });
            }
            "f" | "F" => {
                return match self.focus {
                    Some(Focus::Cell(row, col)) => Some(vec![Event::Long(row, col)]),
                    _ => None,
                };
            }
            _ => return None,
        };
        if self.board.is_none() && spots.is_empty() {
            return None;
        }
        self.by_keys = true;
        let was = self.focus.clone();
        self.step(step, spots);
        Some(match self.focus {
            Some(Focus::Cell(row, col)) if self.focus != was => vec![Event::Focus(row, col)],
            _ => Vec::new(),
        })
    }

    /// Goes from the board to its buttons and spots, or back to where it was. False when there are none.
    pub fn jump(&mut self, spots: &[Spot]) -> bool {
        self.by_keys = true;
        if let Some(back) = self.jumped.take() {
            self.focus = Some(back);
            return true;
        }
        let Some(first) = spots.iter().find(|spot| spot.button).or(spots.first()) else { return false };
        self.jumped = self.focus.replace(Focus::Spot(first.id.clone()));
        true
    }

    /// Puts the focus somewhere that exists: scripts can take spots away.
    pub fn settle(&mut self, spots: &[Spot]) {
        let here = match &self.focus {
            Some(Focus::Cell(row, col)) => self.board.is_some_and(|b| *row < b.rows && *col < b.cols),
            Some(Focus::Spot(id)) => spots.iter().any(|spot| spot.id == *id),
            None => false,
        };
        if !here {
            self.focus = match (self.board, spots.first()) {
                (Some(_), _) => Some(Focus::Cell(0, 0)),
                (None, Some(spot)) => Some(Focus::Spot(spot.id.clone())),
                _ => None,
            };
        }
    }

    /// Moves the focus to the nearest cell or spot in a direction.
    fn step(&mut self, (down, right): (i32, i32), spots: &[Spot]) {
        let from = match &self.focus {
            Some(Focus::Cell(row, col)) => {
                let Some(board) = self.board else { return };
                let (r, c) = (*row as i32 + down, *col as i32 + right);
                if (0..board.rows as i32).contains(&r) && (0..board.cols as i32).contains(&c) {
                    self.focus = Some(Focus::Cell(r as usize, c as usize));
                    return;
                }
                board.middle(*row, *col)
            }
            Some(Focus::Spot(id)) => match spots.iter().find(|spot| spot.id == *id) {
                Some(spot) => spot.middle(),
                None => return,
            },
            None => return,
        };
        let far = |to: (f32, f32)| {
            let (dx, dy) = (to.0 - from.0, to.1 - from.1);
            let (along, across) = if right == 0 { (dy * down as f32, dx.abs()) } else { (dx * right as f32, dy.abs()) };
            (along > 0.001).then_some(along + across * 2.0)
        };
        let here = self.focus.clone();
        let mut best = None;
        for spot in spots {
            if here != Some(Focus::Spot(spot.id.clone()))
                && let Some(d) = far(spot.middle())
                && best.as_ref().is_none_or(|(least, _)| d < *least)
            {
                best = Some((d, Focus::Spot(spot.id.clone())));
            }
        }
        if let (Some(board), Some(Focus::Spot(_)), None) = (self.board, &here, &self.jumped) {
            for row in 0..board.rows {
                for col in 0..board.cols {
                    if let Some(d) = far(board.middle(row, col))
                        && best.as_ref().is_none_or(|(least, _)| d < *least)
                    {
                        best = Some((d, Focus::Cell(row, col)));
                    }
                }
            }
        }
        if let Some((_, to)) = best {
            self.focus = Some(to);
        }
    }
}
