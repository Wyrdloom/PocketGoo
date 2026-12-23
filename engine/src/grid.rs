use serde::Deserialize;

/// The grid piece: a square board of cells. It turns touch, mouse, and arrow keys into cells, so a script never does.
#[derive(Clone, Debug, Deserialize)]
pub struct Grid {
    pub size: usize,
    #[serde(skip)]
    pub cursor: (usize, usize),
    #[serde(skip)]
    pressed: Option<(usize, usize)>,
    #[serde(skip)]
    dragging: bool,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PointerPhase {
    Down,
    Move,
    Up,
    /// The browser took the touch over, such as for a system gesture.
    Cancel,
}

/// What a script is told about.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CellEvent {
    /// A cell was pressed and let go, or chosen with Enter or Space.
    Tap(usize, usize),
    /// A press moved onto a cell. The first of a drag is the cell it started on, with `first` set.
    Drag { row: usize, col: usize, first: bool },
}

impl Grid {
    fn cell(&self, x: f32, y: f32) -> Option<(usize, usize)> {
        let inside = |v: f32| (0.0..1.0).contains(&v).then(|| ((v * self.size as f32) as usize).min(self.size - 1));
        Some((inside(y)?, inside(x)?))
    }

    pub fn pointer(&mut self, phase: PointerPhase, x: f32, y: f32) -> Vec<CellEvent> {
        let at = self.cell(x, y);
        match phase {
            PointerPhase::Down => {
                self.pressed = at;
                self.dragging = false;
                self.cursor = at.unwrap_or(self.cursor);
            }
            PointerPhase::Move => {
                if let (Some(from), Some(to)) = (self.pressed, at)
                    && from != to
                {
                    let mut events = Vec::new();
                    if !self.dragging {
                        events.push(CellEvent::Drag { row: from.0, col: from.1, first: true });
                    }
                    self.dragging = true;
                    self.pressed = Some(to);
                    self.cursor = to;
                    // A quick swipe skips cells between two moves, so fill them in.
                    let steps = from.0.abs_diff(to.0).max(from.1.abs_diff(to.1));
                    for step in 1..=steps {
                        let along = |a: usize, b: usize| {
                            (a as f32 + (b as f32 - a as f32) * step as f32 / steps as f32).round() as usize
                        };
                        events.push(CellEvent::Drag { row: along(from.0, to.0), col: along(from.1, to.1), first: false });
                    }
                    return events;
                }
            }
            PointerPhase::Up => {
                let pressed = self.pressed.take();
                if let Some((row, col)) = pressed
                    && !self.dragging
                    && at == pressed
                {
                    return vec![CellEvent::Tap(row, col)];
                }
            }
            PointerPhase::Cancel => self.pressed = None,
        }
        Vec::new()
    }

    /// The event a key makes, or `None` when the grid has no use for the key.
    pub fn key(&mut self, key: &str) -> Option<Vec<CellEvent>> {
        let (row, col) = &mut self.cursor;
        match key {
            "ArrowUp" => *row = row.saturating_sub(1),
            "ArrowDown" => *row = (*row + 1).min(self.size - 1),
            "ArrowLeft" => *col = col.saturating_sub(1),
            "ArrowRight" => *col = (*col + 1).min(self.size - 1),
            "Enter" | " " => return Some(vec![CellEvent::Tap(*row, *col)]),
            _ => return None,
        }
        Some(Vec::new())
    }
}
