// Tracking collapsed markers and line widgets, to align the content of two
// editors (part of the port of addon/merge/merge.js).

///|
let f_widget : Int32 = 1

///|
let f_widget_below : Int32 = 2

///|
let f_marker : Int32 = 4

///|
priv struct TrackAlignable {
  cm : Editor
  alignable : Array[Int32]
  mut height : Double
  realign : Array[() -> Unit]
}

///|
let track_key : String = "trackAlignable"

///|
fn get_tracker(cm : Editor) -> TrackAlignable? {
  match cm.state().ext().get(track_key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

///|
/// Whether a line widget is one of the merge view's spacers (or was given
/// the `mergeSpacer` option).
fn is_merge_spacer(w : LineWidget) -> Bool {
  JsVal::wrap(w).get("__mergeSpacer").truthy() ||
  @jsapi.widget_to_js(w).get("mergeSpacer").truthy()
}

///|
fn marker_collapsed(m : TextMarker) -> Bool {
  @jsapi.marker_to_js(m).get("collapsed").truthy()
}

///|
fn TrackAlignable::new(cm : Editor) -> TrackAlignable {
  let self : TrackAlignable = {
    cm,
    alignable: [],
    height: cm.get_doc().height(),
    realign: [],
  }
  ignore(
    cm.on("markerAdded", args => {
      match args.get(1) {
        Some(Marker(marker)) if marker_collapsed(marker) =>
          match marker.find_side(1) {
            Some(found) => self.set(found.line, f_marker)
            None => ()
          }
        _ => ()
      }
    }),
  )
  ignore(
    cm.on("markerCleared", args => {
      match (args.get(1), args.get(3)) {
        (Some(Marker(marker)), Some(IntArg(max))) if marker_collapsed(marker) =>
          self.check(max, f_marker, n => self.has_marker(n))
        _ => ()
      }
    }),
  )
  ignore(cm.on("markerChanged", _ => self.signal()))
  ignore(
    cm.on("lineWidgetAdded", args => {
      match (args.get(1), args.get(2)) {
        (Some(Widget(widget)), Some(IntArg(line_no))) if !is_merge_spacer(
            widget,
          ) =>
          if widget.above() {
            self.set(line_no - 1, f_widget_below)
          } else {
            self.set(line_no, f_widget)
          }
        _ => ()
      }
    }),
  )
  ignore(
    cm.on("lineWidgetCleared", args => {
      match (args.get(1), args.get(2)) {
        (Some(Widget(widget)), Some(IntArg(line_no))) if !is_merge_spacer(
            widget,
          ) =>
          if widget.above() {
            self.check(line_no - 1, f_widget_below, n => {
              self.has_widget_below(n)
            })
          } else {
            self.check(line_no, f_widget, n => self.has_widget(n))
          }
        _ => ()
      }
    }),
  )
  ignore(cm.on("lineWidgetChanged", _ => self.signal()))
  ignore(
    cm.on("change", args => {
      match args.get(1) {
        Some(Change(change)) => {
          let start = change.from.line
          let n_before = change.to.line - change.from.line
          let n_after = change.text.length() - 1
          let end = start + n_after
          if n_before != 0 || n_after != 0 {
            self.map(start, n_before, n_after)
          }
          self.check(end, f_marker, n => self.has_marker(n))
          if n_before != 0 || n_after != 0 {
            self.check(change.from.line, f_marker, n => self.has_marker(n))
          }
        }
        _ => ()
      }
    }),
  )
  ignore(
    cm.on("viewportChange", _ => {
      if self.cm.get_doc().height() != self.height {
        self.signal()
      }
    }),
  )
  self
}

///|
fn TrackAlignable::signal(self : TrackAlignable) -> Unit {
  for f in self.realign {
    f()
  }
  self.height = self.cm.get_doc().height()
}

///|
fn TrackAlignable::set(self : TrackAlignable, n : Int32, flags : Int32) -> Unit {
  let mut pos = -1
  while pos < self.alignable.length() {
    // (At -1, the original reads `undefined`, which compares as neither.)
    if pos >= 0 {
      let diff = self.alignable[pos] - n
      if diff == 0 {
        let cur = self.alignable.get(pos + 1).unwrap_or(0)
        if (cur & flags) == flags {
          return
        }
        if pos + 1 < self.alignable.length() {
          self.alignable[pos + 1] = cur | flags
        } else {
          self.alignable.push(cur | flags)
        }
        self.signal()
        return
      }
      if diff > 0 {
        break
      }
    }
    pos += 2
  }
  self.signal()
  // `splice(pos, 0, n, flags)`, where -1 counts from the end.
  let at = if pos < 0 {
    let a = self.alignable.length() + pos
    if a < 0 {
      0
    } else {
      a
    }
  } else if pos > self.alignable.length() {
    self.alignable.length()
  } else {
    pos
  }
  self.alignable.insert(at, flags)
  self.alignable.insert(at, n)
}

///|
fn TrackAlignable::find(self : TrackAlignable, n : Int32) -> Int32 {
  let mut i = 0
  while i < self.alignable.length() {
    if self.alignable[i] == n {
      return i
    }
    i += 2
  }
  -1
}

///|
fn TrackAlignable::check(
  self : TrackAlignable,
  n : Int32,
  flag : Int32,
  pred : (Int32) -> Bool,
) -> Unit {
  let found = self.find(n)
  if found == -1 || (self.alignable[found + 1] & flag) == 0 {
    return
  }
  if !pred(n) {
    self.signal()
    let flags = self.alignable[found + 1] & flag.lnot()
    if flags != 0 {
      self.alignable[found + 1] = flags
    } else {
      ignore(self.alignable.remove(found))
      ignore(self.alignable.remove(found))
    }
  }
}

///|
fn TrackAlignable::has_marker(self : TrackAlignable, n : Int32) -> Bool {
  match self.cm.get_line_handle(n) {
    Some(handle) =>
      handle
      .marked_spans()
      .iter()
      .any(s => marker_collapsed(s.marker) && s.to is Some(_))
    None => false
  }
}

///|
fn TrackAlignable::has_widget(self : TrackAlignable, n : Int32) -> Bool {
  match self.cm.get_line_handle(n) {
    Some(handle) =>
      handle.widgets().iter().any(w => !w.above() && !is_merge_spacer(w))
    None => false
  }
}

///|
fn TrackAlignable::has_widget_below(self : TrackAlignable, n : Int32) -> Bool {
  if n == self.cm.last_line() {
    return false
  }
  match self.cm.get_line_handle(n + 1) {
    Some(handle) =>
      handle.widgets().iter().any(w => w.above() && !is_merge_spacer(w))
    None => false
  }
}

///|
fn TrackAlignable::map(
  self : TrackAlignable,
  from : Int32,
  n_before : Int32,
  n_after : Int32,
) -> Unit {
  let diff = n_after - n_before
  let to = from + n_before
  let mut widget_from = -1
  let mut widget_to = -1
  let mut i = 0
  while i < self.alignable.length() {
    let n = self.alignable[i]
    let next = self.alignable.get(i + 1).unwrap_or(0)
    if n == from && (next & f_widget_below) != 0 {
      widget_from = i
    }
    if n == to && (next & f_widget_below) != 0 {
      widget_to = i
    }
    if n <= from {
      i += 2
      continue
    } else if n < to {
      // `splice(i--, 2)` followed by `i += 2`: the original moves on by one.
      ignore(self.alignable.remove(i))
      ignore(self.alignable.remove(i))
      i += 1
      continue
    } else {
      self.alignable[i] += diff
    }
    i += 2
  }
  if widget_from > -1 {
    let flags = self.alignable[widget_from + 1]
    if flags == f_widget_below {
      ignore(self.alignable.remove(widget_from))
      ignore(self.alignable.remove(widget_from))
    } else {
      self.alignable[widget_from + 1] = flags & f_widget_below.lnot()
    }
  }
  if widget_to > -1 && n_after != 0 {
    self.set(from + n_after, f_widget_below)
  }
}
