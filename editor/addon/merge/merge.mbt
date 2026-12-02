// Side-by-side diff and merge views (port of addon/merge/merge.js).

///|
priv struct Classes {
  chunk : String
  start : String
  end : String
  insert : String
  del : String
  connect : String
  mut class_location : Array[String]
}

///|
priv enum Marked {
  M(TextMarker)
  L(Line)
}

///|
priv struct MarkState {
  mut from : Int32
  mut to : Int32
  marked : Array[Marked]
}

///|
priv struct DiffView {
  mv : MergeView
  type_ : String
  classes : Classes
  mut edit : Editor?
  mut orig : Editor?
  mut orig_js : JsVal
  mut lock_button : Node?
  mut gap : Node?
  mut copy_buttons : Node?
  mut svg : Node?
  mut diff : Array[Part]
  mut chunks : Array[Chunk]
  mut diff_out_of_date : Bool
  mut dealigned : Bool
  mut needs_scroll_sync : Bool?
  mut show_differences : Bool
  mut lock_scroll : Bool
  mut force_update : (String) -> Unit
  mut js : JsVal
}

///|
priv struct MergeView {
  options : JsVal
  mut left : DiffView?
  mut right : DiffView?
  mut wrap : Node?
  mut edit : Editor?
  mut edit_js : JsVal
  aligners : Array[LineWidget]
  mut js : JsVal
}

///|
fn DiffView::edit(self : DiffView) -> Editor {
  self.edit.unwrap()
}

///|
fn DiffView::orig(self : DiffView) -> Editor {
  self.orig.unwrap()
}

///|
fn opt(o : JsVal, k : String) -> JsVal {
  if o.is_nullish() {
    JsVal::undefined()
  } else {
    o.get(k)
  }
}

///|
fn connect_align(mv : MergeView) -> Bool {
  let c = opt(mv.options, "connect")
  c.is_string() && c.as_string() == "align"
}

///|
fn DiffView::new(mv : MergeView, type_ : String) -> DiffView {
  let p = if type_ == "left" { "l" } else { "r" }
  {
    mv,
    type_,
    classes: {
      chunk: "CodeMirror-merge-" + p + "-chunk",
      start: "CodeMirror-merge-" + p + "-chunk-start",
      end: "CodeMirror-merge-" + p + "-chunk-end",
      insert: "CodeMirror-merge-" + p + "-inserted",
      del: "CodeMirror-merge-" + p + "-deleted",
      connect: "CodeMirror-merge-" + p + "-connect",
      class_location: [],
    },
    edit: None,
    orig: None,
    orig_js: JsVal::null(),
    lock_button: None,
    gap: None,
    copy_buttons: None,
    svg: None,
    diff: [],
    chunks: [],
    diff_out_of_date: false,
    dealigned: false,
    needs_scroll_sync: None,
    show_differences: true,
    lock_scroll: false,
    force_update: _ => (),
    js: JsVal::null(),
  }
}

///|
let diff_views_key : String = "diffViews"

///|
fn diff_views(cm : Editor) -> Array[DiffView] {
  match cm.state().ext().get(diff_views_key) {
    Some(v) => v.unsafe_cast()
    None => {
      let a : Array[DiffView] = []
      cm.state().ext()[diff_views_key] = JsVal::wrap(a)
      a
    }
  }
}

///|
extern "js" fn copy_obj(o : JsVal, target : JsVal) -> JsVal =
  #|(obj, target) => { if (!target) target = {}; for (var prop in obj) if (obj.hasOwnProperty(prop)) target[prop] = obj[prop]; return target }

///|
extern "js" fn new_editor(place : Node, options : JsVal) -> JsVal = "(p, o) => CodeMirror(p, o)"

///|
extern "js" fn as_string(v : JsVal) -> String = "(v) => typeof v == 'string' ? v : v.getValue()"

///|
fn DiffView::init(
  self : DiffView,
  pane : Node,
  orig : JsVal,
  options : JsVal,
) -> Unit {
  let mv = self.mv
  self.edit = mv.edit
  diff_views(self.edit()).push(self)
  let base = JsVal::object()
  base.set("value", orig)
  base.set(
    "readOnly",
    JsVal::from_bool(!opt(mv.options, "allowEditingOriginals").truthy()),
  )
  self.orig_js = new_editor(
    pane,
    copy_obj(base, copy_obj(options, JsVal::object())),
  )
  self.orig = Some(@jsapi.editor_of_js(self.orig_js))
  if connect_align(mv) {
    if get_tracker(self.edit()) is None {
      self.edit().state().ext()[track_key] = JsVal::wrap(
        TrackAlignable::new(self.edit()),
      )
    }
    self.orig().state().ext()[track_key] = JsVal::wrap(
      TrackAlignable::new(self.orig()),
    )
  }
  let lock = self.lock_button.unwrap()
  let title = self.edit().phrase("Toggle locked scrolling")
  lock.set_prop("title", JsVal::from_string(title))
  lock.set_attribute("aria-label", title)
  let views : Array[DiffView] = [self]
  self.orig().state().ext()[diff_views_key] = JsVal::wrap(views)
  let class_location = opt(options, "chunkClassLocation")
  self.classes.class_location = if !class_location.truthy() {
    ["background"]
  } else if class_location.is_array() {
    let a = []
    for i in 0..<class_location.length() {
      a.push(class_location.index(i).as_string())
    }
    a
  } else {
    [class_location.as_string()]
  }
  self.diff = get_diff(
    as_string(orig),
    as_string(opt(options, "value")),
    opt(mv.options, "ignoreWhitespace").truthy(),
  )
  self.chunks = get_chunks(self.diff)
  self.diff_out_of_date = false
  self.dealigned = false
  self.needs_scroll_sync = None
  self.show_differences = !opt(options, "showDifferences").strict_eq(
    JsVal::from_bool(false),
  )
}

///|
fn DiffView::register_events(self : DiffView, other : DiffView?) -> Unit {
  self.force_update = register_update(self)
  set_scroll_lock(self, true, action=false)
  register_scroll(self, other)
}

///|
fn DiffView::set_show_differences(self : DiffView, val : Bool) -> Unit {
  if val != self.show_differences {
    self.show_differences = val
    (self.force_update)("full")
  }
}

///|
fn ensure_diff(dv : DiffView) -> Unit {
  if dv.diff_out_of_date {
    dv.diff = get_diff(
      dv.orig().get_value(),
      dv.edit().get_value(),
      opt(dv.mv.options, "ignoreWhitespace").truthy(),
    )
    dv.chunks = get_chunks(dv.diff)
    dv.diff_out_of_date = false
    dv.edit().signal("updateDiff", [Any(diff_to_js(dv.diff))])
  }
}

///|
let updating : Ref[Bool] = { val: false, }

///|
fn register_update(dv : DiffView) -> (String) -> Unit {
  let edit : MarkState = { from: 0, to: 0, marked: [], }
  let orig : MarkState = { from: 0, to: 0, marked: [], }
  let mut debounce_change : Int32? = None
  let mut updating_fast = false
  let update = (mode : String) => {
    updating.val = true
    updating_fast = false
    if mode == "full" {
      match dv.svg {
        Some(s) => clear(s)
        None => ()
      }
      match dv.copy_buttons {
        Some(c) => clear(c)
        None => ()
      }
      clear_marks(dv.edit(), edit.marked, dv.classes)
      clear_marks(dv.orig(), orig.marked, dv.classes)
      edit.from = 0
      edit.to = 0
      orig.from = 0
      orig.to = 0
    }
    ensure_diff(dv)
    if dv.show_differences {
      update_marks(dv.edit(), dv.diff, edit, diff_insert(), dv.classes)
      update_marks(dv.orig(), dv.diff, orig, diff_delete(), dv.classes)
    }
    if connect_align(dv.mv) {
      align_chunks(dv, false)
    }
    make_connections(dv)
    match dv.needs_scroll_sync {
      Some(to_orig) => ignore(sync_scroll(dv, to_orig))
      None => ()
    }
    updating.val = false
  }
  let set = (fast : Bool) => {
    if updating.val || updating_fast {
      return
    }
    match debounce_change {
      Some(t) => @js.clear_timeout(t)
      None => ()
    }
    if fast {
      updating_fast = true
    }
    debounce_change = Some(
      @js.set_timeout(() => update(""), if fast { 20 } else { 250 }),
    )
  }
  let set_dealign = (fast : Bool) => {
    if updating.val {
      return
    }
    dv.dealigned = true
    set(fast)
  }
  let change = (args : Array[@core.EvArg]) => {
    if !dv.diff_out_of_date {
      dv.diff_out_of_date = true
      edit.from = 0
      edit.to = 0
      orig.from = 0
      orig.to = 0
    }
    // Update faster when a line was added/removed
    match args.get(1) {
      Some(Change(c)) =>
        set_dealign(c.text.length() - 1 != c.to.line - c.from.line)
      _ => set_dealign(false)
    }
  }
  let swap_doc = (_ : Array[@core.EvArg]) => {
    dv.diff_out_of_date = true
    dv.dealigned = true
    update("full")
  }
  ignore(dv.edit().on("change", change))
  ignore(dv.orig().on("change", change))
  ignore(dv.edit().on("swapDoc", swap_doc))
  ignore(dv.orig().on("swapDoc", swap_doc))
  if connect_align(dv.mv) {
    get_tracker(dv.edit()).unwrap().realign.push(() => set_dealign(false))
    get_tracker(dv.orig()).unwrap().realign.push(() => set_dealign(false))
  }
  ignore(dv.edit().on("viewportChange", _ => set(false)))
  ignore(dv.orig().on("viewportChange", _ => set(false)))
  update("")
  update
}

///|
fn register_scroll(dv : DiffView, other : DiffView?) -> Unit {
  ignore(
    dv
    .edit()
    .on("scroll", _ => if sync_scroll(dv, true) { make_connections(dv) }),
  )
  ignore(
    dv
    .orig()
    .on("scroll", _ => {
      if sync_scroll(dv, false) {
        make_connections(dv)
      }
      match other {
        Some(o) => if sync_scroll(o, true) { make_connections(o) }
        None => ()
      }
    }),
  )
}

///|
priv struct ScrollSet {
  by : DiffView
  at : Double
}

///|
let scroll_set_key : String = "scrollSet"

///|
fn sync_scroll(dv : DiffView, to_orig : Bool) -> Bool {
  // Change handler will do a refresh after a timeout when diff is out of
  // date
  if dv.diff_out_of_date {
    if dv.lock_scroll && dv.needs_scroll_sync is None {
      dv.needs_scroll_sync = Some(to_orig)
    }
    return false
  }
  dv.needs_scroll_sync = None
  if !dv.lock_scroll {
    return true
  }
  let now = @js.now()
  let (editor, other) = if to_orig {
    (dv.edit(), dv.orig())
  } else {
    (dv.orig(), dv.edit())
  }
  // Don't take action if the position of this editor was recently set (to
  // prevent feedback loops)
  match editor.state().ext().get(scroll_set_key) {
    Some(v) => {
      let s : ScrollSet = v.unsafe_cast()
      if physical_equal(s.by, dv) && s.at + 250.0 > now {
        return false
      }
    }
    None => ()
  }
  let s_info = editor.get_scroll_info()
  let mut target_pos = 0.0
  if connect_align(dv.mv) {
    target_pos = s_info.top
  } else {
    let half_screen = 0.5 * s_info.client_height
    let mid_y = s_info.top + half_screen
    let mid = editor.line_at_height(mid_y, mode="local")
    let (around_edit, around_orig) = chunk_boundaries_around(
      dv.chunks,
      mid,
      to_orig,
    )
    let off = get_offsets(
      editor,
      if to_orig {
        around_edit
      } else {
        around_orig
      },
    )
    let off_other = get_offsets(
      other,
      if to_orig {
        around_orig
      } else {
        around_edit
      },
    )
    let ratio = (mid_y - off.0) / (off.1 - off.0)
    target_pos = off_other.0 - half_screen + ratio * (off_other.1 - off_other.0)
    // Some careful tweaking to make sure no space is left out of view when
    // scrolling to top or bottom.
    let mix = s_info.top / half_screen
    let bot_dist = s_info.height - s_info.client_height - s_info.top
    if target_pos > s_info.top && mix < 1.0 {
      target_pos = target_pos * mix + s_info.top * (1.0 - mix)
    } else if bot_dist < half_screen {
      let other_info = other.get_scroll_info()
      let bot_dist_other = other_info.height -
        other_info.client_height -
        target_pos
      let mix = bot_dist / half_screen
      if bot_dist_other > bot_dist && mix < 1.0 {
        target_pos = target_pos * mix +
          (other_info.height - other_info.client_height - bot_dist) *
          (1.0 - mix)
      }
    }
  }
  other.scroll_to(x=s_info.left, y=target_pos)
  other.state().ext()[scroll_set_key] = JsVal::wrap(
    ({ by: dv, at: now, } : ScrollSet),
  )
  true
}

///|
fn get_offsets(editor : Editor, around : Around) -> (Double, Double) {
  let bot = match around.after {
    Some(a) => a
    None => editor.last_line() + 1
  }
  (
    editor.height_at_line(Num(around.before.unwrap_or(0)), mode="local"),
    editor.height_at_line(Num(bot), mode="local"),
  )
}

///|
fn set_scroll_lock(dv : DiffView, val : Bool, action~ : Bool = true) -> Unit {
  dv.lock_scroll = val
  if val && action {
    if sync_scroll(dv, true) {
      make_connections(dv)
    }
  }
  match dv.lock_button {
    Some(b) =>
      if val {
        @core.add_class(b, "CodeMirror-merge-scrolllock-enabled")
      } else {
        @core.rm_class(b, "CodeMirror-merge-scrolllock-enabled")
      }
    None => ()
  }
}

// Updating the marks for editor content

///|
fn remove_class(editor : Editor, line : Line, classes : Classes) -> Unit {
  for loc in classes.class_location {
    ignore(editor.remove_line_class(Handle(line), loc, cls=classes.chunk))
    ignore(editor.remove_line_class(Handle(line), loc, cls=classes.start))
    ignore(editor.remove_line_class(Handle(line), loc, cls=classes.end))
  }
}

///|
fn clear_marks(editor : Editor, arr : Array[Marked], classes : Classes) -> Unit {
  for mark in arr {
    match mark {
      M(m) => m.clear()
      L(l) => if l.parent is Some(_) { remove_class(editor, l, classes) }
    }
  }
  arr.clear()
}

///|
fn update_marks(
  editor : Editor,
  diff : Array[Part],
  state : MarkState,
  type_ : Int32,
  classes : Classes,
) -> Unit {
  let (vp_from, vp_to) = editor.get_viewport()
  editor.operation(() => {
    if state.from == state.to ||
      vp_from - state.to > 20 ||
      state.from - vp_to > 20 {
      clear_marks(editor, state.marked, classes)
      mark_changes(editor, diff, type_, state.marked, vp_from, vp_to, classes)
      state.from = vp_from
      state.to = vp_to
    } else {
      if vp_from < state.from {
        mark_changes(
          editor,
          diff,
          type_,
          state.marked,
          vp_from,
          state.from,
          classes,
        )
        state.from = vp_from
      }
      if vp_to > state.to {
        mark_changes(
          editor,
          diff,
          type_,
          state.marked,
          state.to,
          vp_to,
          classes,
        )
        state.to = vp_to
      }
    }
  })
}

///|
fn add_class(
  editor : Editor,
  line_nr : Int32,
  classes : Classes,
  main : Bool,
  start : Bool,
  end : Bool,
) -> Line {
  let line = editor.get_line_handle(line_nr).unwrap()
  for loc in classes.class_location {
    if main {
      ignore(editor.add_line_class(Handle(line), loc, classes.chunk))
    }
    if start {
      ignore(editor.add_line_class(Handle(line), loc, classes.start))
    }
    if end {
      ignore(editor.add_line_class(Handle(line), loc, classes.end))
    }
  }
  line
}

///|
fn cmp_lc(a : MPos, b : MPos) -> Int32 {
  if a.line != b.line {
    a.line - b.line
  } else {
    a.ch - b.ch
  }
}

///|
fn mark_changes(
  editor : Editor,
  diff : Array[Part],
  type_ : Int32,
  marks : Array[Marked],
  from : Int32,
  to : Int32,
  classes : Classes,
) -> Unit {
  let mut pos : MPos = { line: 0, ch: 0, }
  let top : MPos = { line: from, ch: 0, }
  let bot_p = editor.clip_pos(Pos::new(to - 1, 1 << 30))
  let bot : MPos = { line: bot_p.line, ch: bot_p.ch, }
  let cls = if type_ == diff_delete() { classes.del } else { classes.insert }
  let mark_chunk = (start : Int32, end : Int32) => {
    let bfrom = if from > start { from } else { start }
    let bto = if to < end { to } else { end }
    for i = bfrom; i < bto; i = i + 1 {
      marks.push(
        L(add_class(editor, i, classes, true, i == start, i == end - 1)),
      )
    }
    // When the chunk is empty, make sure a horizontal line shows up
    if start == end && bfrom == end && bto == end {
      if bfrom != 0 {
        marks.push(L(add_class(editor, bfrom - 1, classes, false, false, true)))
      } else {
        marks.push(L(add_class(editor, bfrom, classes, false, true, false)))
      }
    }
  }
  let mut chunk_start = 0
  let mut pending = false
  for i in 0..<diff.length() {
    let part = diff[i]
    let tp = part.tp
    let str = part.text
    if tp == diff_equal() {
      let clean_from = pos.line +
        (if start_of_line_clean(diff, i) { 0 } else { 1 })
      ignore(move_over(pos, str))
      let clean_to = pos.line + (if end_of_line_clean(diff, i) { 1 } else { 0 })
      if clean_to > clean_from {
        if pending {
          mark_chunk(chunk_start, clean_from)
          pending = false
        }
        chunk_start = clean_to
      }
    } else {
      pending = true
      if tp == type_ {
        let end = move_over(pos, str, copy=true)
        let a = if cmp_lc(top, pos) > 0 { top } else { pos }
        let b = if cmp_lc(bot, end) < 0 { bot } else { end }
        if !(a.line == b.line && a.ch == b.ch) {
          marks.push(
            M(
              editor.mark_text(
                Pos::new(a.line, a.ch),
                Pos::new(b.line, b.ch),
                options=@model.MarkOptions::new(class_name=cls),
              ),
            ),
          )
        }
        pos = end
      }
    }
  }
  if pending {
    mark_chunk(chunk_start, pos.line + 1)
  }
}

// Updating the gap between editor and original

///|
fn clear(node : Node) -> Unit {
  for count = node.child_count(); count > 0; count = count - 1 {
    match node.first_child() {
      Some(c) => ignore(node.remove_child(c))
      None => ()
    }
  }
}

///|
extern "js" fn num_str(d : Double) -> String = "(d) => String(d)"

///|
fn make_connections(dv : DiffView) -> Unit {
  if !dv.show_differences {
    return
  }
  let gap = dv.gap.unwrap()
  let mut w = 0.0
  match dv.svg {
    Some(svg) => {
      clear(svg)
      w = gap.offset_width()
      svg.set_attribute("width", num_str(w))
      svg.set_attribute("height", num_str(gap.offset_height()))
    }
    None => ()
  }
  match dv.copy_buttons {
    Some(c) => clear(c)
    None => ()
  }
  let (vp_edit_from, vp_edit_to) = dv.edit().get_viewport()
  let (vp_orig_from, vp_orig_to) = dv.orig().get_viewport()
  let outer_top = dv.mv.wrap.unwrap().get_bounding_client_rect().top()
  let s_top_edit = outer_top -
    dv.edit().get_scroller_element().get_bounding_client_rect().top() +
    dv.edit().get_scroll_info().top
  let s_top_orig = outer_top -
    dv.orig().get_scroller_element().get_bounding_client_rect().top() +
    dv.orig().get_scroll_info().top
  for ch in dv.chunks {
    if ch.edit_from <= vp_edit_to &&
      ch.edit_to >= vp_edit_from &&
      ch.orig_from <= vp_orig_to &&
      ch.orig_to >= vp_orig_from {
      draw_connectors_for_chunk(dv, ch, s_top_orig, s_top_edit, w)
    }
  }
}

///|
extern "js" fn create_svg_element(tag : String) -> Node = "(t) => document.createElementNS('http://www.w3.org/2000/svg', t)"

///|
extern "js" fn set_chunk(n : Node, c : Chunk) -> Unit = "(n, c) => { n.chunk = c }"

///|
extern "js" fn get_chunk(n : Node) -> JsVal = "(n) => n.chunk || null"

///|
fn draw_connectors_for_chunk(
  dv : DiffView,
  chunk : Chunk,
  s_top_orig : Double,
  s_top_edit : Double,
  w : Double,
) -> Unit {
  let flip = dv.type_ == "left"
  let top = dv
    .orig()
    .height_at_line(Num(chunk.orig_from), mode="local", include_widgets=true) -
    s_top_orig
  match dv.svg {
    Some(svg) => {
      let mut top_lpx = top
      let mut top_rpx = dv
        .edit()
        .height_at_line(
          Num(chunk.edit_from),
          mode="local",
          include_widgets=true,
        ) -
        s_top_edit
      if flip {
        let tmp = top_lpx
        top_lpx = top_rpx
        top_rpx = tmp
      }
      let mut bot_lpx = dv
        .orig()
        .height_at_line(Num(chunk.orig_to), mode="local", include_widgets=true) -
        s_top_orig
      let mut bot_rpx = dv
        .edit()
        .height_at_line(Num(chunk.edit_to), mode="local", include_widgets=true) -
        s_top_edit
      if flip {
        let tmp = bot_lpx
        bot_lpx = bot_rpx
        bot_rpx = tmp
      }
      let n = num_str
      let curve_top = " C " +
        n(w / 2.0) +
        " " +
        n(top_rpx) +
        " " +
        n(w / 2.0) +
        " " +
        n(top_lpx) +
        " " +
        n(w + 2.0) +
        " " +
        n(top_lpx)
      let curve_bot = " C " +
        n(w / 2.0) +
        " " +
        n(bot_lpx) +
        " " +
        n(w / 2.0) +
        " " +
        n(bot_rpx) +
        " -1 " +
        n(bot_rpx)
      let path = svg.append_child(create_svg_element("path"))
      path.set_attribute(
        "d",
        "M -1 " +
        n(top_rpx) +
        curve_top +
        " L " +
        n(w + 2.0) +
        " " +
        n(bot_lpx) +
        curve_bot +
        " z",
      )
      path.set_attribute("class", dv.classes.connect)
    }
    None => ()
  }
  match dv.copy_buttons {
    Some(buttons) => {
      let copy = buttons.append_child(
        elt_text(
          "div",
          if dv.type_ == "left" {
            "\u{21dd}"
          } else {
            "\u{21dc}"
          },
          "CodeMirror-merge-copy",
        ),
      )
      let edit_originals = opt(dv.mv.options, "allowEditingOriginals").truthy()
      let title = dv
        .edit()
        .phrase(if edit_originals { "Push to left" } else { "Revert chunk" })
      copy.set_prop("title", JsVal::from_string(title))
      set_chunk(copy, chunk)
      copy.set_style(
        "top",
        num_str(
          if chunk.orig_to > chunk.orig_from {
            top
          } else {
            dv.edit().height_at_line(Num(chunk.edit_from), mode="local") -
            s_top_edit
          },
        ) +
        "px",
      )
      copy.set_attribute("role", "button")
      copy.set_attribute("tabindex", "0")
      copy.set_attribute("aria-label", title)
      if edit_originals {
        let top_reverse = dv
          .edit()
          .height_at_line(Num(chunk.edit_from), mode="local") -
          s_top_edit
        let copy_reverse = buttons.append_child(
          elt_text(
            "div",
            if dv.type_ == "right" {
              "\u{21dd}"
            } else {
              "\u{21dc}"
            },
            "CodeMirror-merge-copy-reverse",
          ),
        )
        copy_reverse.set_prop("title", JsVal::from_string("Push to right"))
        set_chunk(copy_reverse, {
          edit_from: chunk.orig_from,
          edit_to: chunk.orig_to,
          orig_from: chunk.edit_from,
          orig_to: chunk.edit_to,
        })
        copy_reverse.set_style("top", num_str(top_reverse) + "px")
        if dv.type_ == "right" {
          copy_reverse.set_style("left", "2px")
        } else {
          copy_reverse.set_style("right", "2px")
        }
        copy_reverse.set_attribute("role", "button")
        copy_reverse.set_attribute("tabindex", "0")
        copy_reverse.set_attribute("aria-label", "Push to right")
      }
    }
    None => ()
  }
}

///|
extern "js" fn js_pos_line(line : Int32) -> JsVal = "(l) => CodeMirror.Pos(l)"

///|
fn copy_chunk(dv : DiffView, to : Editor, from : Editor, chunk : Chunk) -> Unit {
  if dv.diff_out_of_date {
    return
  }
  let orig_start = if chunk.orig_to > from.last_line() {
    Pos::new(chunk.orig_from - 1, 1 << 30)
  } else {
    Pos::new(chunk.orig_from, 0)
  }
  let orig_end = Pos::new(chunk.orig_to, 0)
  let edit_start = if chunk.edit_to > to.last_line() {
    Pos::new(chunk.edit_from - 1, 1 << 30)
  } else {
    Pos::new(chunk.edit_from, 0)
  }
  let edit_end = Pos::new(chunk.edit_to, 0)
  let handler = opt(dv.mv.options, "revertChunk")
  if handler.truthy() {
    // The original passes `Pos(line)` (no `ch`) for end-of-line positions.
    let p = (pos : Pos) => {
      if pos.ch == 1 << 30 {
        js_pos_line(pos.line)
      } else {
        @jsapi.pos_to_js(pos)
      }
    }
    ignore(
      handler.apply(
        @jsapi.js_array_of([
          dv.mv.js,
          @jsapi.editor_to_js(from),
          p(orig_start),
          p(orig_end),
          @jsapi.editor_to_js(to),
          p(edit_start),
          p(edit_end),
        ]),
      ),
    )
  } else {
    to.replace_range(
      from.get_range(orig_start, orig_end),
      edit_start,
      to=edit_end,
    )
  }
}

// Alignment

///|
fn alignable_for(
  cm : Editor,
  chunks : Array[Chunk],
  is_orig : Bool,
) -> Array[Int32] {
  let tracker = get_tracker(cm).unwrap()
  let mut start = cm.first_line()
  let mut track_i = 0
  let result = []
  let mut i = 0
  while true {
    let chunk = chunks.get(i)
    let chunk_start = match chunk {
      None => 1000000000
      Some(c) => if is_orig { c.orig_from } else { c.edit_from }
    }
    while track_i < tracker.alignable.length() {
      let n = tracker.alignable[track_i] + 1
      if n <= start {
        track_i += 2
        continue
      }
      if n <= chunk_start {
        result.push(n)
      } else {
        break
      }
      track_i += 2
    }
    match chunk {
      None => break
      Some(c) => {
        start = if is_orig { c.orig_to } else { c.edit_to }
        result.push(start)
      }
    }
    i += 1
  }
  result
}

///|
fn merge_alignable(
  result : Array[Array[Int32?]],
  orig_alignable : Array[Int32],
  chunks : Array[Chunk],
  set_index : Int32,
) -> Unit {
  let mut r_i = 0
  let mut orig_i = 0
  let mut chunk_i = 0
  let mut diff = 0
  while true {
    let next_r = result.get(r_i)
    let next_o = orig_alignable.get(orig_i)
    if next_r is None && next_o is None {
      break
    }
    let r_line = match next_r {
      Some(r) => r[0].unwrap_or(0)
      None => 1000000000
    }
    let o_line = next_o.unwrap_or(1000000000)
    let mut restart = false
    while chunk_i < chunks.length() {
      let chunk = chunks[chunk_i]
      if chunk.orig_from <= o_line && chunk.orig_to > o_line {
        orig_i += 1
        r_i -= 1
        restart = true
        break
      }
      if chunk.edit_to > r_line {
        if chunk.edit_from <= r_line {
          restart = true
        }
        break
      }
      diff += chunk.orig_to -
        chunk.orig_from -
        (chunk.edit_to - chunk.edit_from)
      chunk_i += 1
    }
    if !restart {
      if r_line == o_line - diff {
        next_r.unwrap()[set_index] = Some(o_line)
        orig_i += 1
      } else if r_line < o_line - diff {
        next_r.unwrap()[set_index] = Some(r_line + diff)
      } else {
        let record : Array[Int32?] = [Some(o_line - diff), None, None]
        record[set_index] = Some(o_line)
        result.insert(r_i, record)
        orig_i += 1
      }
    }
    r_i += 1
  }
}

///|
fn find_aligned_lines(dv : DiffView, other : DiffView?) -> Array[Array[Int32?]] {
  let alignable = alignable_for(dv.edit(), dv.chunks, false)
  let result = []
  match other {
    Some(o) => {
      let mut j = 0
      for c in o.chunks {
        let n = c.edit_to
        while j < alignable.length() && alignable[j] < n {
          j += 1
        }
        if j == alignable.length() || alignable[j] != n {
          alignable.insert(j, n)
          j += 1
        }
      }
    }
    None => ()
  }
  for a in alignable {
    result.push([Some(a), None, None])
  }
  merge_alignable(
    result,
    alignable_for(dv.orig(), dv.chunks, true),
    dv.chunks,
    1,
  )
  match other {
    Some(o) =>
      merge_alignable(
        result,
        alignable_for(o.orig(), o.chunks, true),
        o.chunks,
        2,
      )
    None => ()
  }
  result
}

///|
fn align_chunks(dv : DiffView, force : Bool) -> Unit {
  if !dv.dealigned && !force {
    return
  }
  if dv.orig().cur_op() is None {
    return dv.orig().operation(() => align_chunks(dv, force))
  }
  dv.dealigned = false
  let other = match dv.mv.left {
    Some(l) if physical_equal(l, dv) => dv.mv.right
    _ => dv.mv.left
  }
  match other {
    Some(o) => {
      ensure_diff(o)
      o.dealigned = false
    }
    None => ()
  }
  let lines_to_align = find_aligned_lines(dv, other)
  // Clear old aligners
  let aligners = dv.mv.aligners
  for a in aligners {
    a.clear()
  }
  aligners.clear()
  let cm = [dv.edit(), dv.orig()]
  match other {
    Some(o) => cm.push(o.orig())
    None => ()
  }
  let scroll = cm.map(c => c.get_scroll_info().top)
  let offset = cm.map(c => {
    -c.get_scroller_element().get_bounding_client_rect().top()
  })
  if offset[0] != offset[1] || (cm.length() == 3 && offset[1] != offset[2]) {
    align_lines(cm, offset, [Some(0), Some(0), Some(0)], aligners)
  }
  for lines in lines_to_align {
    align_lines(cm, offset, lines, aligners)
  }
  for i in 0..<cm.length() {
    cm[i].scroll_to(y=scroll[i])
  }
}

///|
fn align_lines(
  cm : Array[Editor],
  cm_offset : Array[Double],
  lines : Array[Int32?],
  aligners : Array[LineWidget],
) -> Unit {
  let mut max_offset = -1.0e8
  let offset : Array[Double] = cm.map(_ => 0.0)
  for i in 0..<cm.length() {
    match lines[i] {
      Some(l) => {
        let off = cm[i].height_at_line(Num(l), mode="local") - cm_offset[i]
        offset[i] = off
        if off > max_offset {
          max_offset = off
        }
      }
      None => ()
    }
  }
  for i in 0..<cm.length() {
    match lines[i] {
      Some(l) => {
        let diff = max_offset - offset[i]
        if diff > 1.0 {
          aligners.push(pad_above(cm[i], l, diff))
        }
      }
      None => ()
    }
  }
}

///|
fn pad_above(cm : Editor, line : Int32, size : Double) -> LineWidget {
  let mut above = true
  let mut line = line
  if line > cm.last_line() {
    line -= 1
    above = false
  }
  let elt = @js.create_element(@js.document(), "div")
  elt.set_class_name("CodeMirror-merge-spacer")
  elt.set_style("height", num_str(size) + "px")
  elt.set_style("minWidth", "1px")
  let mut widget : LineWidget? = None
  // Mark it as a spacer before the widget events fire.
  cm.operation(() => {
    let w = cm.add_line_widget(
      Num(line),
      elt,
      above~,
      handle_mouse_events=true,
      height=size,
    )
    JsVal::wrap(w).set_hidden("__mergeSpacer", JsVal::from_bool(true))
    @jsapi.widget_to_js(w).set("mergeSpacer", JsVal::from_bool(true))
    widget = Some(w)
  })
  widget.unwrap()
}

// Collapsing identical stretches

///|
fn collapse_single(
  cm : Editor,
  from : Int32,
  to : Int32,
) -> (TextMarker, () -> Unit) {
  ignore(
    cm.add_line_class(Num(from), "wrap", "CodeMirror-merge-collapsed-line"),
  )
  let widget = @js.create_element(@js.document(), "span")
  widget.set_class_name("CodeMirror-merge-collapsed-widget")
  widget.set_prop(
    "title",
    JsVal::from_string(cm.phrase("Identical text collapsed. Click to expand.")),
  )
  let mark = cm.mark_text(
    Pos::new(from, 0),
    cm.clip_pos(Pos::new(to - 1, 1 << 30)),
    options=@model.MarkOptions::new(
      inclusive_left=true,
      inclusive_right=true,
      replaced_with=@model.ViewNode::of_node(widget),
      clear_on_enter=true,
    ),
  )
  let clear = () => {
    mark.clear()
    ignore(
      cm.remove_line_class(
        Num(from),
        "wrap",
        cls="CodeMirror-merge-collapsed-line",
      ),
    )
  }
  if mark.explicitly_cleared() {
    clear()
  }
  widget.add_event_listener("click", _ => clear())
  ignore(mark.on("clear", _ => clear()))
  widget.add_event_listener("click", _ => clear())
  (mark, clear)
}

///|
fn collapse_stretch(
  size : Int32,
  editors : Array[(Int32, Editor)],
) -> TextMarker {
  let marks : Array[(TextMarker, () -> Unit)] = []
  let clear = () => {
    for m in marks {
      (m.1)()
    }
  }
  for e in editors {
    let m = collapse_single(e.1, e.0, e.0 + size)
    marks.push(m)
    ignore(m.0.on("clear", _ => clear()))
  }
  marks[0].0
}

///|
fn unclear_near_chunks(
  dv : DiffView,
  margin : Int32,
  off : Int32,
  clear : Array[Bool],
) -> Unit {
  for chunk in dv.chunks {
    for l = chunk.edit_from - margin; l < chunk.edit_to + margin; l = l + 1 {
      let pos = l + off
      if pos >= 0 && pos < clear.length() {
        clear[pos] = false
      }
    }
  }
}

///|
fn collapse_identical_stretches(mv : MergeView, margin_v : JsVal) -> Unit {
  let margin = if margin_v.is_number() { margin_v.as_int() } else { 2 }
  let edit = mv.edit.unwrap()
  let off = edit.first_line()
  let clear = []
  for l = off; l <= edit.last_line(); l = l + 1 {
    clear.push(true)
  }
  match mv.left {
    Some(l) => unclear_near_chunks(l, margin, off, clear)
    None => ()
  }
  match mv.right {
    Some(r) => unclear_near_chunks(r, margin, off, clear)
    None => ()
  }
  let mut i = 0
  while i < clear.length() {
    if clear[i] {
      let line = i + off
      let mut size = 1
      while i < clear.length() - 1 && clear[i + 1] {
        i += 1
        size += 1
      }
      if size > margin {
        let editors = [(line, edit)]
        match mv.left {
          Some(l) =>
            editors.push(
              (get_matching_orig_line(line, l.chunks).unwrap_or(0), l.orig()),
            )
          None => ()
        }
        match mv.right {
          Some(r) =>
            editors.push(
              (get_matching_orig_line(line, r.chunks).unwrap_or(0), r.orig()),
            )
          None => ()
        }
        let mark = collapse_stretch(size, editors)
        let on_collapse = opt(mv.options, "onCollapse")
        if on_collapse.truthy() {
          ignore(
            on_collapse.apply(
              @jsapi.js_array_of([
                mv.js,
                JsVal::from_int(line),
                JsVal::from_int(size),
                @jsapi.marker_to_js(mark),
              ]),
            ),
          )
        }
      }
    }
    i += 1
  }
}

// General utilities

///|
fn elt(
  tag : String,
  content : Array[Node],
  class_name? : String,
  style? : String,
) -> Node {
  let e = @js.create_element(@js.document(), tag)
  match class_name {
    Some(c) => e.set_class_name(c)
    None => ()
  }
  match style {
    Some(s) => e.set_css_text(s)
    None => ()
  }
  for c in content {
    ignore(e.append_child(c))
  }
  e
}

///|
fn elt_text(tag : String, text : String, class_name : String) -> Node {
  let e = elt(tag, [], class_name~)
  ignore(e.append_child(@js.create_text_node(@js.document(), text)))
  e
}

///|
fn build_gap(dv : DiffView) -> Node {
  let lock = elt("div", [], class_name="CodeMirror-merge-scrolllock")
  dv.lock_button = Some(lock)
  lock.set_attribute("role", "button")
  lock.set_attribute("tabindex", "0")
  let lock_wrap = elt(
    "div",
    [lock],
    class_name="CodeMirror-merge-scrolllock-wrap",
  )
  lock.add_event_listener("click", _ => set_scroll_lock(dv, !dv.lock_scroll))
  lock.add_event_listener("keyup", e => {
    if e.key() == "Enter" || e.code() == "Space" {
      set_scroll_lock(dv, !dv.lock_scroll)
    }
  })
  let gap_elts = [lock_wrap]
  if !opt(dv.mv.options, "revertButtons").strict_eq(JsVal::from_bool(false)) {
    let copy_buttons = elt(
      "div",
      [],
      class_name="CodeMirror-merge-copybuttons-" + dv.type_,
    )
    dv.copy_buttons = Some(copy_buttons)
    let on_copy = (e : Event) => {
      let node = Node::from_jsval(event_target(e))
      let c = get_chunk(node)
      if c.is_nullish() {
        return
      }
      let chunk : Chunk = c.unsafe_cast()
      if node.class_name() == "CodeMirror-merge-copy-reverse" {
        copy_chunk(dv, dv.orig(), dv.edit(), chunk)
        return
      }
      copy_chunk(dv, dv.edit(), dv.orig(), chunk)
    }
    copy_buttons.add_event_listener("click", on_copy)
    copy_buttons.add_event_listener("keyup", e => {
      if e.key() == "Enter" || e.code() == "Space" {
        on_copy(e)
      }
    })
    gap_elts.insert(0, copy_buttons)
  }
  if !connect_align(dv.mv) {
    let svg = create_svg_element("svg")
    if has_create_svg_rect(svg) {
      dv.svg = Some(svg)
      gap_elts.push(svg)
    }
  }
  let gap = elt("div", gap_elts, class_name="CodeMirror-merge-gap")
  dv.gap = Some(gap)
  gap
}

///|
extern "js" fn has_create_svg_rect(n : Node) -> Bool = "(n) => !!n.createSVGRect"

///|
extern "js" fn event_target(e : Event) -> JsVal = "(e) => e.target || e.srcElement"

///|
extern "js" fn detached(n : Node) -> Bool =
  #|(wrapElt) => { for (var p = wrapElt.parentNode; p && p != document.body; p = p.parentNode) {} return !p }

///|
/// Create a merge view in `node` (see the original's options: `value`,
/// `orig`, `origLeft`, `origRight`, `connect`, `collapseIdentical`, ...).
fn merge_view(node : Node, options : JsVal) -> MergeView {
  let mv : MergeView = {
    options,
    left: None,
    right: None,
    wrap: None,
    edit: None,
    edit_js: JsVal::null(),
    aligners: [],
    js: JsVal::null(),
  }
  let orig_left = opt(options, "origLeft")
  let orig_right = if opt(options, "origRight").is_nullish() {
    opt(options, "orig")
  } else {
    opt(options, "origRight")
  }
  let has_left = !orig_left.is_nullish()
  let has_right = !orig_right.is_nullish()
  let panes = 1 +
    (if has_left { 1 } else { 0 }) +
    (if has_right { 1 } else { 0 })
  let wrap = []
  let mut left_pane : Node? = None
  let mut right_pane : Node? = None
  if has_left {
    let left = DiffView::new(mv, "left")
    mv.left = Some(left)
    let lp = elt(
      "div",
      [],
      class_name="CodeMirror-merge-pane CodeMirror-merge-left",
    )
    left_pane = Some(lp)
    wrap.push(lp)
    wrap.push(build_gap(left))
  }
  let edit_pane = elt(
    "div",
    [],
    class_name="CodeMirror-merge-pane CodeMirror-merge-editor",
  )
  wrap.push(edit_pane)
  if has_right {
    let right = DiffView::new(mv, "right")
    mv.right = Some(right)
    wrap.push(build_gap(right))
    let rp = elt(
      "div",
      [],
      class_name="CodeMirror-merge-pane CodeMirror-merge-right",
    )
    right_pane = Some(rp)
    wrap.push(rp)
  }
  let rightmost = match right_pane {
    Some(rp) => rp
    None => edit_pane
  }
  rightmost.set_class_name(
    rightmost.class_name() + " CodeMirror-merge-pane-rightmost",
  )
  wrap.push(elt("div", [], style="height: 0; clear: both;"))
  let wrap_elt = node.append_child(
    elt(
      "div",
      wrap,
      class_name="CodeMirror-merge CodeMirror-merge-" +
        panes.to_string() +
        "pane",
    ),
  )
  mv.wrap = Some(wrap_elt)
  mv.edit_js = new_editor(edit_pane, copy_obj(options, JsVal::object()))
  mv.edit = Some(@jsapi.editor_of_js(mv.edit_js))
  match mv.left {
    Some(l) => l.init(left_pane.unwrap(), orig_left, options)
    None => ()
  }
  match mv.right {
    Some(r) => r.init(right_pane.unwrap(), orig_right, options)
    None => ()
  }
  mv.js = merge_view_to_js(mv)
  let collapse = opt(options, "collapseIdentical")
  if collapse.truthy() {
    mv.edit.unwrap().operation(() => collapse_identical_stretches(mv, collapse))
  }
  if connect_align(mv) {
    match mv.left {
      Some(l) => align_chunks(l, true)
      None => align_chunks(mv.right.unwrap(), true)
    }
  }
  match mv.left {
    Some(l) => l.register_events(mv.right)
    None => ()
  }
  match mv.right {
    Some(r) => r.register_events(mv.left)
    None => ()
  }
  let on_resize = (_ : Event) => {
    match mv.left {
      Some(l) => make_connections(l)
      None => ()
    }
    match mv.right {
      Some(r) => make_connections(r)
      None => ()
    }
  }
  @js.window().add_event_listener("resize", on_resize)
  let resize_interval : Ref[Int32] = { val: 0, }
  resize_interval.val = @js.set_interval(
    () => {
      if detached(wrap_elt) {
        @js.clear_interval(resize_interval.val)
        @js.window().remove_event_listener("resize", on_resize)
      }
    },
    5000,
  )
  mv
}

///|
fn go_nearby_diff(cm : Editor, dir : Int32) -> Unit raise {
  let mut found : Int32? = None
  let line = cm.get_cursor().line
  match cm.state().ext().get(diff_views_key) {
    Some(v) => {
      let views : Array[DiffView] = v.unsafe_cast()
      for dv in views {
        let is_orig = match dv.orig {
          Some(o) => physical_equal(o, cm)
          None => false
        }
        ensure_diff(dv)
        let pos = if dir < 0 {
          find_prev_diff(dv.chunks, line, is_orig)
        } else {
          find_next_diff(dv.chunks, line, is_orig)
        }
        match (pos, found) {
          (Some(p), None) => found = Some(p)
          (Some(p), Some(f)) if (if dir < 0 { p > f } else { p < f }) =>
            found = Some(p)
          _ => ()
        }
      }
    }
    None => ()
  }
  match found {
    Some(f) => cm.get_doc().set_selection(cm.clip_pos(Pos::new(f, 0)))
    None => raise @commands.Pass
  }
}

///|
fn init {
  @core.define_command("goNextDiff", cm => go_nearby_diff(cm, 1))
  @core.define_command("goPrevDiff", cm => go_nearby_diff(cm, -1))
}
