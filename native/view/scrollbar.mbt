// Scroll bars: overlay bars (as macOS draws them) at the right of the text
// area, and at its bottom when lines are wider than it, each shown only when
// there is somewhere to scroll. A bar's thumb is as long, within its track,
// as the part of the document shown; dragging it scrolls in proportion, and
// pressing the track beside it scrolls a page toward the press.

///|
/// The thickness of a bar, and the least length of a thumb.
let bar_size : Double = 10.0

///|
let min_thumb : Double = 24.0

///|
/// A scroll bar's geometry, along its axis: the track's start and length,
/// the thumb's start and length, and how far the document scrolls.
priv struct Bar {
  horizontal : Bool
  /// The track's position across the axis (x of a vertical bar, y of a
  /// horizontal one).
  across : Double
  track_start : Double
  track_len : Double
  thumb_start : Double
  thumb_len : Double
  max_scroll : Double
}

///|
/// A thumb being dragged: its bar, and where in the thumb it was grabbed.
priv struct ThumbDrag {
  horizontal : Bool
  grab : Double
}

///|
fn bar_geometry(
  horizontal : Bool,
  across : Double,
  track_start : Double,
  track_len : Double,
  shown : Double,
  total : Double,
  scroll : Double,
) -> Bar {
  let thumb_len = (track_len * shown / total).clamp(
    min=min_thumb.min(track_len),
    max=track_len,
  )
  let max_scroll = (total - shown).max(0.0)
  let frac = if max_scroll <= 0.0 {
    0.0
  } else {
    (scroll / max_scroll).clamp(min=0.0, max=1.0)
  }
  let thumb_start = track_start + (track_len - thumb_len) * frac
  {
    horizontal,
    across,
    track_start,
    track_len,
    thumb_start,
    thumb_len,
    max_scroll,
  }
}

///|
/// Which bars the view shows: vertical when the document is taller than
/// the view, horizontal when its widest line is wider than the text area,
/// each counting the room the other takes.
fn EditorView::bars_shown(self : EditorView) -> (Bool, Bool) {
  let left = self.text_left()
  if self.width <= left + bar_size || self.height <= bar_size {
    return (false, false)
  }
  let doc_height = self.ed.doc().height()
  let content = self.ed.content_width()
  let text_width = self.width - left
  let mut vertical = doc_height > self.height
  let horizontal = content >
    text_width - (if vertical { bar_size } else { 0.0 })
  if !vertical && horizontal && doc_height > self.height - bar_size {
    vertical = true
  }
  (vertical, horizontal)
}

///|
/// The bars shown, each leaving the corner to the other.
fn EditorView::bars(self : EditorView) -> Array[Bar] {
  let (vertical, horizontal) = self.bars_shown()
  let left = self.text_left()
  let bars = []
  if vertical {
    let len = self.height - (if horizontal { bar_size } else { 0.0 })
    bars.push(
      bar_geometry(
        false,
        self.width - bar_size,
        0.0,
        len,
        self.ed.viewport_height(),
        self.ed.doc().height(),
        self.ed.scroll_top(),
      ),
    )
  }
  if horizontal {
    let len = self.width - left - (if vertical { bar_size } else { 0.0 })
    bars.push(
      bar_geometry(
        true,
        self.height - bar_size,
        left,
        len,
        self.ed.viewport_width(),
        self.ed.content_width(),
        self.ed.scroll_left(),
      ),
    )
  }
  bars
}

///|
/// A point's position along a bar's axis, and across it.
fn Bar::along(self : Bar, point : @primitives.Point) -> Double {
  if self.horizontal {
    point.x()
  } else {
    point.y()
  }
}

///|
fn Bar::hit(self : Bar, point : @primitives.Point) -> Bool {
  let across = if self.horizontal { point.y() } else { point.x() }
  let along = self.along(point)
  across >= self.across &&
  across < self.across + bar_size &&
  along >= self.track_start &&
  along < self.track_start + self.track_len
}

///|
/// Scroll a bar's axis to `scroll`.
fn EditorView::scroll_bar_to(
  self : EditorView,
  horizontal : Bool,
  scroll : Double,
) -> Unit {
  if horizontal {
    self.ed.set_scroll_left(scroll)
  } else {
    self.ed.scroll_to(scroll)
  }
}

///|
/// A primary press on a bar, if there is one at `point`: on the thumb, grab
/// it; beside it, scroll a page (the view's extent less a line) toward the
/// press. Whether a bar took the press.
fn EditorView::press_bar(self : EditorView, point : @primitives.Point) -> Bool {
  let bars = self.bars()
  // The corner between two bars is neither's, and not text either.
  if bars.length() == 2 &&
    point.x() >= self.width - bar_size &&
    point.x() < self.width &&
    point.y() >= self.height - bar_size &&
    point.y() < self.height {
    return true
  }
  guard bars.iter().find_first(b => b.hit(point)) is Some(bar) else {
    return false
  }
  let along = bar.along(point)
  if along >= bar.thumb_start && along < bar.thumb_start + bar.thumb_len {
    self.thumb = Some({
      horizontal: bar.horizontal,
      grab: along - bar.thumb_start,
    })
  } else {
    let (scroll, page) = if bar.horizontal {
      (self.ed.scroll_left(), self.ed.viewport_width() - self.char_width)
    } else {
      (self.ed.scroll_top(), self.ed.viewport_height() - self.line_height)
    }
    let dir = if along < bar.thumb_start { -1.0 } else { 1.0 }
    self.scroll_bar_to(
      bar.horizontal,
      scroll +
      dir *
      page.max(if bar.horizontal { self.char_width } else { self.line_height }),
    )
  }
  true
}

///|
/// The pointer moved while a thumb is grabbed: scroll in proportion to the
/// thumb's place in its track. Whether the view changed.
fn EditorView::drag_thumb(self : EditorView, point : @primitives.Point) -> Bool {
  guard self.thumb is Some(thumb) else { return false }
  guard self.bars().iter().find_first(b => b.horizontal == thumb.horizontal)
    is Some(bar) else {
    return false
  }
  let room = bar.track_len - bar.thumb_len
  if room <= 0.0 {
    return false
  }
  let start = bar.along(point) - thumb.grab - bar.track_start
  let before = (self.ed.scroll_top(), self.ed.scroll_left())
  self.scroll_bar_to(
    bar.horizontal,
    (start / room).clamp(min=0.0, max=1.0) * bar.max_scroll,
  )
  before != (self.ed.scroll_top(), self.ed.scroll_left())
}

///|
/// Paint the bars' thumbs.
fn EditorView::paint_bars(
  self : EditorView,
  builder : @scene.SceneBuilder,
) -> Unit raise Refused {
  for bar in self.bars() {
    let r = if bar.horizontal {
      rect(bar.thumb_start, bar.across + 2.0, bar.thumb_len, bar_size - 4.0)
    } else {
      rect(bar.across + 2.0, bar.thumb_start, bar_size - 4.0, bar.thumb_len)
    }
    emit(builder.quad(r, self.theme.scrollbar))
  }
}
