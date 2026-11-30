// The Doc: a document, which can be used without an editor.

///|
let next_doc_id : Ref[Int32] = { val: 0, }

///|
/// Create a new document.
pub fn Doc::new(
  text : String,
  mode~ : @mode.ModeSpec = @mode.ModeSpec::new("null"),
  first_line~ : Int32 = 0,
  line_sep? : String,
  direction~ : String = "ltr",
) -> Doc {
  Doc::from_lines(
    split_lines_with(text, line_sep),
    mode~,
    first_line~,
    line_sep?,
    direction~,
  )
}

///|
fn split_lines_with(text : String, sep : String?) -> Array[String] {
  match sep {
    Some(s) if s != "" => @js.str_split(text, s)
    _ => split_lines_auto(text)
  }
}

///|
/// Create a document from an array of lines.
pub fn Doc::from_lines(
  lines : Array[String],
  mode~ : @mode.ModeSpec = @mode.ModeSpec::new("null"),
  first_line~ : Int32 = 0,
  line_sep? : String,
  direction~ : String = "ltr",
) -> Doc {
  let root = Chunk::branch([Chunk::leaf([Line::new("", None, None)])])
  let start = Pos::new(first_line, 0)
  next_doc_id.val += 1
  let doc : Doc = {
    root,
    first: first_line,
    scroll_top: 0.0,
    scroll_left: 0.0,
    cant_edit: false,
    clean_generation: 1,
    mode_frontier: first_line,
    highlight_frontier: first_line,
    sel: simple_selection(start),
    history: History::new(None),
    id: next_doc_id.val,
    mode_option: mode,
    mode: @mode.null_mode(),
    line_sep,
    direction: if direction == "rtl" {
      "rtl"
    } else {
      "ltr"
    },
    extending: false,
    cm: None,
    linked: [],
    emitter: Emitter::new(),
  }
  root.owner = Some(doc)
  update_doc(doc, ChangeObj::new(start, start, lines), None, None)
  set_selection(doc, simple_selection(start), scroll=false)
  doc
}

///|
fn Doc::op(self : Doc, f : () -> Unit) -> Unit {
  match self.cm {
    Some(cm) => if cm.cur_op is None { run_in_op(cm, f) } else { f() }
    None => f()
  }
}

///|
fn[T] Doc::op_val(self : Doc, f : () -> T) -> T {
  match self.cm {
    Some(cm) => if cm.cur_op is None { run_in_op(cm, f) } else { f() }
    None => f()
  }
}

///|
pub fn Doc::size(self : Doc) -> Int32 {
  self.root.size
}

///|
pub fn Doc::height(self : Doc) -> Double {
  self.root.height
}

///|
/// Iterate over all lines. Stops when `f` returns true.
pub fn Doc::iter_all(self : Doc, f : (Line) -> Bool) -> Unit {
  ignore(self.root.iter_n(0, self.size(), f))
}

///|
/// Iterate over the lines from `from` up to (not including) `to`.
pub fn Doc::iter_range(
  self : Doc,
  from : Int32,
  to : Int32,
  f : (Line) -> Bool,
) -> Unit {
  ignore(self.root.iter_n(from - self.first, to - from, f))
}

///|
/// Call `f` for each line (alias of CodeMirror's `eachLine`).
pub fn Doc::each_line(self : Doc, f : (Line) -> Unit) -> Unit {
  self.iter_all(l => {
    f(l)
    false
  })
}

///|
fn Doc::insert(self : Doc, at : Int32, lines : Array[Line]) -> Unit {
  let mut height = 0.0
  for l in lines {
    height += l.height
  }
  self.root.insert_inner(at - self.first, lines, height)
}

///|
fn Doc::remove(self : Doc, at : Int32, n : Int32) -> Unit {
  self.root.remove_inner(at - self.first, n)
}

///|
pub fn Doc::get_value(self : Doc, line_sep? : String) -> String {
  let lines = get_lines(self, self.first, self.first + self.size())
  lines.join(line_sep.unwrap_or(self.line_separator()))
}

///|
pub fn Doc::get_value_lines(self : Doc) -> Array[String] {
  get_lines(self, self.first, self.first + self.size())
}

///|
pub fn Doc::set_value(self : Doc, code : String) -> Unit {
  self.op(() => {
    let top = Pos::new(self.first, 0)
    let last = self.first + self.size() - 1
    make_change(
      self,
      ChangeObj::new(
        top,
        Pos::new(last, get_line(self, last).text.length()),
        self.split_lines(code),
        origin="setValue",
        full=true,
      ),
      ignore_read_only=true,
    )
    match self.cm {
      Some(cm) => scroll_to_coords(cm, Some(0.0), Some(0.0))
      None => ()
    }
    set_selection(self, simple_selection(top), scroll=false)
  })
}

///|
pub fn Doc::replace_range(
  self : Doc,
  code : String,
  from : Pos,
  to? : Pos,
  origin? : String,
) -> Unit {
  let from = clip_pos(self, from)
  let to = match to {
    Some(t) => clip_pos(self, t)
    None => from
  }
  replace_range_inner(self, self.split_lines(code), from, to, origin)
}

///|
pub fn Doc::get_range(
  self : Doc,
  from : Pos,
  to : Pos,
  line_sep? : String,
) -> String {
  let lines = get_between(self, clip_pos(self, from), clip_pos(self, to))
  lines.join(line_sep.unwrap_or(self.line_separator()))
}

///|
pub fn Doc::get_range_lines(self : Doc, from : Pos, to : Pos) -> Array[String] {
  get_between(self, clip_pos(self, from), clip_pos(self, to))
}

///|
pub fn Doc::get_line(self : Doc, line : Int32) -> String? {
  self.get_line_handle(line).map(l => l.text)
}

///|
pub fn Doc::get_line_handle(self : Doc, line : Int32) -> Line? {
  if is_line(self, line) {
    Some(get_line(self, line))
  } else {
    None
  }
}

///|
pub fn Doc::get_line_number(_self : Doc, line : Line) -> Int32? {
  line_no(line)
}

///|
pub fn Doc::get_line_handle_visual_start(self : Doc, line : LineRef) -> Line {
  match line {
    Num(n) => visual_line(get_line(self, n))
    Handle(l) => visual_line(l)
  }
}

///|
pub fn Doc::line_count(self : Doc) -> Int32 {
  self.size()
}

///|
pub fn Doc::first_line(self : Doc) -> Int32 {
  self.first
}

///|
pub fn Doc::last_line(self : Doc) -> Int32 {
  self.first + self.size() - 1
}

///|
pub fn Doc::clip_pos(self : Doc, pos : Pos) -> Pos {
  clip_pos(self, pos)
}

///|
/// Get the cursor: `which` is "head" (default), "anchor", "from"/"start" or
/// "to"/"end".
pub fn Doc::get_cursor(self : Doc, which~ : String = "head") -> Pos {
  let range = self.sel.primary()
  match which {
    "head" => range.head
    "anchor" => range.anchor
    "end" | "to" => range.to()
    _ => range.from()
  }
}

///|
pub fn Doc::list_selections(self : Doc) -> Array[Range] {
  self.sel.ranges
}

///|
pub fn Doc::selection(self : Doc) -> Selection {
  self.sel
}

///|
pub fn Doc::something_selected(self : Doc) -> Bool {
  self.sel.something_selected()
}

///|
pub fn Doc::set_cursor(
  self : Doc,
  pos : Pos,
  scroll~ : Bool = true,
  origin? : String,
  bias? : Int32,
) -> Unit {
  self.op(() => {
    let p = clip_pos(self, pos)
    set_simple_selection(self, p, p, scroll~, origin?, bias?)
  })
}

///|
pub fn Doc::set_selection(
  self : Doc,
  anchor : Pos,
  head? : Pos,
  scroll~ : Bool = true,
  origin? : String,
  bias? : Int32,
) -> Unit {
  self.op(() => {
    set_simple_selection(
      self,
      clip_pos(self, anchor),
      clip_pos(self, head.unwrap_or(anchor)),
      scroll~,
      origin?,
      bias?,
    )
  })
}

///|
pub fn Doc::extend_selection(
  self : Doc,
  head : Pos,
  other? : Pos,
  scroll~ : Bool = true,
  origin? : String,
) -> Unit {
  self.op(() => {
    extend_selection(
      self,
      clip_pos(self, head),
      other?=other.map(o => clip_pos(self, o)),
      scroll~,
      origin?,
    )
  })
}

///|
pub fn Doc::extend_selections(
  self : Doc,
  heads : Array[Pos],
  scroll~ : Bool = true,
  origin? : String,
) -> Unit {
  self.op(() => {
    extend_selections(self, clip_pos_array(self, heads), scroll~, origin?)
  })
}

///|
pub fn Doc::extend_selections_by(
  self : Doc,
  f : (Range) -> Pos,
  scroll~ : Bool = true,
  origin? : String,
  bias? : Int32,
) -> Unit {
  self.op(() => {
    let heads = self.sel.ranges.map(f)
    extend_selections(
      self,
      clip_pos_array(self, heads),
      scroll~,
      origin?,
      bias?,
    )
  })
}

///|
pub fn Doc::set_selections(
  self : Doc,
  ranges : Array[Range],
  primary? : Int32,
  scroll~ : Bool = true,
  origin? : String,
) -> Unit {
  if ranges.length() == 0 {
    return
  }
  self.op(() => {
    let out = ranges.map(r => {
      Range::new(clip_pos(self, r.anchor), clip_pos(self, r.head))
    })
    let primary = match primary {
      Some(p) => p
      None => imin(ranges.length() - 1, self.sel.prim_index)
    }
    set_selection(
      self,
      normalize_selection(self.cm, out, primary),
      scroll~,
      origin?,
    )
  })
}

///|
pub fn Doc::add_selection(
  self : Doc,
  anchor : Pos,
  head? : Pos,
  scroll~ : Bool = true,
  origin? : String,
) -> Unit {
  self.op(() => {
    let ranges = self.sel.ranges.copy()
    ranges.push(
      Range::new(clip_pos(self, anchor), clip_pos(self, head.unwrap_or(anchor))),
    )
    set_selection(
      self,
      normalize_selection(self.cm, ranges, ranges.length() - 1),
      scroll~,
      origin?,
    )
  })
}

///|
pub fn Doc::get_selection(self : Doc, line_sep? : String) -> String {
  let lines = []
  for r in self.sel.ranges {
    for l in get_between(self, r.from(), r.to()) {
      lines.push(l)
    }
  }
  lines.join(line_sep.unwrap_or(self.line_separator()))
}

///|
pub fn Doc::get_selections(self : Doc, line_sep? : String) -> Array[String] {
  self.sel.ranges.map(r => {
    get_between(self, r.from(), r.to()).join(
      line_sep.unwrap_or(self.line_separator()),
    )
  })
}

///|
pub fn Doc::replace_selection(
  self : Doc,
  code : String,
  collapse? : String,
  origin~ : String = "+input",
) -> Unit {
  let dup = Array::make(self.sel.ranges.length(), code)
  self.replace_selections(dup, collapse?, origin~)
}

///|
/// Replace each selection with the corresponding string. `collapse` may be
/// "start", "around" or "end".
pub fn Doc::replace_selections(
  self : Doc,
  code : Array[String],
  collapse? : String,
  origin? : String,
) -> Unit {
  self.op(() => {
    let sel = self.sel
    let changes = []
    for i, range in sel.ranges {
      changes.push(
        ChangeObj::new(
          range.from(),
          range.to(),
          self.split_lines(code[i]),
          origin?,
        ),
      )
    }
    let new_sel = match collapse {
      Some(c) if c != "end" => Some(compute_replaced_sel(self, changes, c))
      _ => None
    }
    for i = changes.length() - 1; i >= 0; i = i - 1 {
      make_change(self, changes[i])
    }
    match new_sel {
      Some(s) => set_selection_replace_history(self, s)
      None =>
        match self.cm {
          Some(cm) => ensure_cursor_visible(cm)
          None => ()
        }
    }
  })
}

///|
pub fn Doc::undo(self : Doc) -> Unit {
  self.op(() => make_change_from_history(self, "undo"))
}

///|
pub fn Doc::redo(self : Doc) -> Unit {
  self.op(() => make_change_from_history(self, "redo"))
}

///|
pub fn Doc::undo_selection(self : Doc) -> Unit {
  self.op(() => {
    make_change_from_history(self, "undo", allow_selection_only=true)
  })
}

///|
pub fn Doc::redo_selection(self : Doc) -> Unit {
  self.op(() => {
    make_change_from_history(self, "redo", allow_selection_only=true)
  })
}

///|
pub fn Doc::set_extending(self : Doc, val : Bool) -> Unit {
  self.extending = val
}

///|
pub fn Doc::get_extending(self : Doc) -> Bool {
  self.extending
}

///|
/// Returns (undo, redo) counts.
pub fn Doc::history_size(self : Doc) -> (Int32, Int32) {
  let hist = self.history
  let mut done = 0
  let mut undone = 0
  for e in hist.done {
    if e is Edit(_) {
      done += 1
    }
  }
  for e in hist.undone {
    if e is Edit(_) {
      undone += 1
    }
  }
  (done, undone)
}

///|
pub fn Doc::clear_history(self : Doc) -> Unit {
  self.release_pending_selection()
  self.history = History::new(Some(self.history))
  linked_docs(
    self,
    (d, _) => {
      d.release_pending_selection()
      d.history = self.history
    },
    shared_hist_only=true,
  )
}

///|
pub fn Doc::mark_clean(self : Doc) -> Unit {
  self.clean_generation = self.change_generation(force_split=true)
}

///|
pub fn Doc::change_generation(self : Doc, force_split~ : Bool = false) -> Int32 {
  if force_split {
    self.history.last_op = -1
    self.history.last_sel_op = -1
    self.history.last_origin = None
  }
  self.history.generation
}

///|
pub fn Doc::is_clean(self : Doc, gen? : Int32) -> Bool {
  self.history.generation == gen.unwrap_or(self.clean_generation)
}

///|
/// A copy of the history: (done, undone).
pub fn Doc::get_history(self : Doc) -> (Array[HistEvent], Array[HistEvent]) {
  (
    copy_history_array(self.history.done()),
    copy_history_array(self.history.undone()),
  )
}

///|
pub fn Doc::set_history(
  self : Doc,
  done : Array[HistEvent],
  undone : Array[HistEvent],
) -> Unit {
  self.release_pending_selection()
  let hist = History::new(Some(self.history))
  self.history = hist
  hist.done = copy_history_array(done).map(HistoryEntry::from_event)
  hist.undone = copy_history_array(undone).map(HistoryEntry::from_event)
  fn attach_if_current(stack : Array[HistoryEntry]) {
    if stack.last() is Some(Saved(last, _)) &&
      same_saved_selection(last, self.sel) {
      stack[stack.length() - 1] = Saved(self.sel, Live(self.id))
    }
  }
  attach_if_current(hist.done)
  attach_if_current(hist.undone)
}

///|
pub fn Doc::set_gutter_marker(
  self : Doc,
  line : LineRef,
  gutter_id : String,
  value : @js.Node?,
) -> Line? {
  self.op_val(() => {
    change_line(self, line, "gutter", (line, _) => {
      let markers = match line.gutter_markers {
        Some(m) => m
        None => {
          let m = Map([])
          line.gutter_markers = Some(m)
          m
        }
      }
      match value {
        Some(v) => markers[gutter_id] = v
        None => markers.remove(gutter_id)
      }
      if value is None && markers.is_empty() {
        line.gutter_markers = None
      }
      true
    })
  })
}

///|
pub fn Doc::clear_gutter(self : Doc, gutter_id : String) -> Unit {
  self.op(() => {
    self.iter_all(line => {
      match line.gutter_markers {
        Some(m) =>
          if m.contains(gutter_id) {
            ignore(
              change_line(self, Handle(line), "gutter", (_, _) => {
                m.remove(gutter_id)
                if m.is_empty() {
                  line.gutter_markers = None
                }
                true
              }),
            )
          }
        None => ()
      }
      false
    })
  })
}

///|
pub struct LineInfo {
  line : Int32
  handle : Line
  text : String
  gutter_markers : Map[String, @js.Node]?
  text_class : String?
  bg_class : String?
  wrap_class : String?
  widgets : Array[LineWidget]?
}

///|
pub fn Doc::line_info(self : Doc, line : LineRef) -> LineInfo? {
  let (n, handle) = match line {
    Num(n) => {
      if !is_line(self, n) {
        return None
      }
      (n, get_line(self, n))
    }
    Handle(l) =>
      match line_no(l) {
        Some(n) => (n, l)
        None => return None
      }
  }
  Some({
    line: n,
    handle,
    text: handle.text,
    gutter_markers: handle.gutter_markers,
    text_class: handle.text_class,
    bg_class: handle.bg_class,
    wrap_class: handle.wrap_class,
    widgets: handle.widgets,
  })
}

///|
fn line_class_get(line : Line, where_ : String) -> String? {
  match where_ {
    "text" => line.text_class
    "background" => line.bg_class
    "gutter" => line.gutter_class
    _ => line.wrap_class
  }
}

///|
fn line_class_set(line : Line, where_ : String, v : String?) -> Unit {
  match where_ {
    "text" => line.text_class = v
    "background" => line.bg_class = v
    "gutter" => line.gutter_class = v
    _ => line.wrap_class = v
  }
}

///|
/// Add a CSS class to a line. `where_` is "text", "background", "gutter" or
/// "wrap".
pub fn Doc::add_line_class(
  self : Doc,
  handle : LineRef,
  where_ : String,
  cls : String,
) -> Line? {
  self.op_val(() => {
    change_line(
      self,
      handle,
      if where_ == "gutter" {
        "gutter"
      } else {
        "class"
      },
      (line, _) => {
        match line_class_get(line, where_) {
          None => line_class_set(line, where_, Some(cls))
          Some(cur) => {
            if class_test(cls).matches(cur) {
              return false
            }
            line_class_set(line, where_, Some(cur + " " + cls))
          }
        }
        true
      },
    )
  })
}

///|
/// Remove a CSS class from a line (all classes when `cls` is None).
pub fn Doc::remove_line_class(
  self : Doc,
  handle : LineRef,
  where_ : String,
  cls? : String,
) -> Line? {
  self.op_val(() => {
    change_line(
      self,
      handle,
      if where_ == "gutter" {
        "gutter"
      } else {
        "class"
      },
      (line, _) => {
        guard line_class_get(line, where_) is Some(cur) else { return false }
        match cls {
          None => line_class_set(line, where_, None)
          Some(cls) => {
            guard class_test(cls).exec(cur) is Some(found) else { return false }
            let end = found.index + found.text().length()
            let v = slice(cur, 0, end=found.index) +
              (if found.index == 0 || end == cur.length() { "" } else { " " }) +
              slice(cur, end)
            line_class_set(line, where_, if v == "" { None } else { Some(v) })
          }
        }
        true
      },
    )
  })
}

///|
pub fn Doc::add_line_widget(
  self : Doc,
  handle : LineRef,
  node : @js.Node,
  cover_gutter~ : Bool = false,
  no_h_scroll~ : Bool = false,
  above~ : Bool = false,
  handle_mouse_events~ : Bool = false,
  insert_at? : Int32,
  class_name? : String,
  height? : Double,
) -> LineWidget {
  self.op_val(() => {
    add_line_widget(
      self,
      handle,
      node,
      cover_gutter~,
      no_h_scroll~,
      above~,
      handle_mouse_events~,
      insert_at?,
      class_name?,
      height?,
    )
  })
}

///|
pub fn Doc::remove_line_widget(_self : Doc, widget : LineWidget) -> Unit {
  widget.clear()
}

///|
pub fn Doc::mark_text(
  self : Doc,
  from : Pos,
  to : Pos,
  options~ : MarkOptions = MarkOptions::new(),
) -> TextMarker {
  mark_text(self, clip_pos(self, from), clip_pos(self, to), options, "range")
}

///|
pub fn Doc::set_bookmark(
  self : Doc,
  pos : Pos,
  widget? : @js.Node,
  insert_left~ : Bool = false,
  shared~ : Bool = false,
  handle_mouse_events~ : Bool = false,
) -> TextMarker {
  let opts = MarkOptions::new(
    replaced_with?=widget,
    insert_left~,
    clear_when_empty=false,
    shared~,
    handle_mouse_events~,
  )
  let pos = clip_pos(self, pos)
  mark_text(self, pos, pos, opts, "bookmark")
}

///|
fn marker_public(m : TextMarker) -> TextMarker {
  match m.parent {
    Some(p) => p
    None => m
  }
}

///|
pub fn Doc::find_marks_at(self : Doc, pos : Pos) -> Array[TextMarker] {
  let pos = clip_pos(self, pos)
  let markers = []
  match get_line(self, pos.line).marked_spans {
    Some(spans) =>
      for span in spans {
        if (match span.from {
            None => true
            Some(f) => f <= pos.ch
          }) &&
          (match span.to {
            None => true
            Some(t) => t >= pos.ch
          }) {
          markers.push(marker_public(span.marker))
        }
      }
    None => ()
  }
  markers
}

///|
fn Doc::find_marks_raw(
  self : Doc,
  from : Pos,
  to : Pos,
  filter : (TextMarker) -> Bool,
) -> Array[TextMarker] {
  let from = clip_pos(self, from)
  let to = clip_pos(self, to)
  let found = []
  let mut line_no = from.line
  self.iter_range(from.line, to.line + 1, line => {
    match line.marked_spans {
      Some(spans) =>
        for span in spans {
          let excluded = (
              span.to is Some(t) && line_no == from.line && from.ch >= t
            ) ||
            (span.from is None && line_no != from.line) ||
            (span.from is Some(f) && line_no == to.line && f >= to.ch)
          if !excluded && filter(span.marker) {
            found.push(marker_public(span.marker))
          }
        }
      None => ()
    }
    line_no += 1
    false
  })
  found
}

///|
pub fn Doc::find_marks(
  self : Doc,
  from : Pos,
  to : Pos,
  filter? : (TextMarker) -> Bool,
) -> Array[TextMarker] {
  self.find_marks_raw(
    from,
    to,
    match filter {
      Some(f) => f
      None => _ => true
    },
  )
}

///|
pub fn Doc::get_all_marks(self : Doc) -> Array[TextMarker] {
  let markers = []
  self.iter_all(line => {
    match line.marked_spans {
      Some(sps) =>
        for sp in sps {
          if sp.from is Some(_) {
            markers.push(sp.marker)
          }
        }
      None => ()
    }
    false
  })
  markers
}

///|
pub fn Doc::pos_from_index(self : Doc, off : Int32) -> Pos {
  let mut ch = 0
  let mut off = off
  let mut line_no = self.first
  let sep_size = self.line_separator().length()
  let mut found = false
  self.iter_all(line => {
    let sz = line.text.length() + sep_size
    if sz > off {
      ch = off
      found = true
      return true
    }
    off -= sz
    line_no += 1
    false
  })
  if !found {
    ch = 0
  }
  clip_pos(self, Pos::new(line_no, ch))
}

///|
pub fn Doc::index_from_pos(self : Doc, coords : Pos) -> Int32 {
  let coords = clip_pos(self, coords)
  let mut index = coords.ch
  if coords.line < self.first || coords.ch < 0 {
    return 0
  }
  let sep_size = self.line_separator().length()
  self.iter_range(self.first, coords.line, line => {
    index += line.text.length() + sep_size
    false
  })
  index
}

///|
pub fn Doc::copy(self : Doc, copy_history~ : Bool = false) -> Doc {
  let doc = Doc::from_lines(
    get_lines(self, self.first, self.first + self.size()),
    mode=self.mode_option,
    first_line=self.first,
    line_sep?=self.line_sep,
    direction=self.direction,
  )
  doc.scroll_top = self.scroll_top
  doc.scroll_left = self.scroll_left
  doc.sel = snapshot_selection(self.sel)
  doc.extending = false
  if copy_history {
    doc.history.undo_depth = self.history.undo_depth
    let (done, undone) = self.get_history()
    doc.set_history(done, undone)
  }
  doc
}

///|
pub fn Doc::linked_doc(
  self : Doc,
  shared_hist~ : Bool = false,
  from? : Int32,
  to? : Int32,
  mode? : @mode.ModeSpec,
) -> Doc {
  let mut f = self.first
  let mut t = self.first + self.size()
  match from {
    Some(x) => if x > f { f = x }
    None => ()
  }
  match to {
    Some(x) => if x < t { t = x }
    None => ()
  }
  let copy = Doc::from_lines(
    get_lines(self, f, t),
    mode=mode.unwrap_or(self.mode_option),
    first_line=f,
    line_sep?=self.line_sep,
    direction=self.direction,
  )
  if shared_hist {
    copy.history = self.history
  }
  self.linked.push({ doc: copy, shared_hist, is_parent: false, })
  copy.linked = [{ doc: self, is_parent: true, shared_hist, }]
  copy_shared_markers(copy, find_shared_markers(self))
  copy
}

///|
pub fn Doc::unlink_doc(self : Doc, other : Doc) -> Unit {
  for i, link in self.linked {
    if !physical_equal(link.doc, other) {
      continue
    }
    self.linked.remove(i) |> ignore
    other.unlink_doc(self)
    detach_shared_markers(find_shared_markers(self))
    break
  }
  // If the histories were shared, split them again
  if physical_equal(other.history, self.history) {
    let group = [other]
    linked_docs(
      other,
      (d, _) => if physical_equal(d.history, self.history) { group.push(d) },
      shared_hist_only=true,
    )
    let split_ids = group.map(d => d.id)
    let split = History::new(Some(self.history))
    split.generation = self.history.generation
    split.done = copy_history_array(self.history.done(), new_group=split_ids).map(
      HistoryEntry::from_event,
    )
    split.undone = copy_history_array(
      self.history.undone(),
      new_group=split_ids,
    ).map(HistoryEntry::from_event)
    fn move_live_tail(old : Array[HistoryEntry], copied : Array[HistoryEntry]) {
      if old.last() is Some(Saved(sel, Live(owner))) &&
        split_ids.contains(owner) {
        copied[copied.length() - 1] = Saved(sel, Live(owner))
        freeze_pending_selection(old)
      }
    }
    move_live_tail(self.history.done, split.done)
    move_live_tail(self.history.undone, split.undone)
    for d in group {
      d.history = split
    }
  }
}

///|
pub fn Doc::iter_linked_docs(self : Doc, f : (Doc, Bool) -> Unit) -> Unit {
  linked_docs(self, f)
}

///|
pub fn Doc::get_mode(self : Doc) -> @mode.Mode {
  self.mode
}

///|
pub fn Doc::get_editor(self : Doc) -> Editor? {
  self.cm
}

///|
pub fn Doc::id(self : Doc) -> Int32 {
  self.id
}

///|
pub fn Doc::split_lines(self : Doc, s : String) -> Array[String] {
  split_lines_with(s, self.line_sep)
}

///|
pub fn Doc::line_separator(self : Doc) -> String {
  match self.line_sep {
    Some(s) if s != "" => s
    _ => "\n"
  }
}

///|
pub fn Doc::direction(self : Doc) -> String {
  self.direction
}

///|
pub fn Doc::set_direction(self : Doc, dir : String) -> Unit {
  self.op(() => {
    let dir = if dir != "rtl" { "ltr" } else { dir }
    if dir == self.direction {
      return
    }
    self.direction = dir
    self.iter_all(line => {
      line.order = NotComputed
      false
    })
    match self.cm {
      Some(cm) => direction_changed(cm)
      None => ()
    }
  })
}

///|
pub fn Doc::scroll_top(self : Doc) -> Double {
  self.scroll_top
}

///|
pub fn Doc::scroll_left(self : Doc) -> Double {
  self.scroll_left
}

///|
pub fn Doc::mode_option(self : Doc) -> @mode.ModeSpec {
  self.mode_option
}
