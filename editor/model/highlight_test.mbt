// The highlighter on its own, as a headless host drives it: a stateful mode
// (nesting depth, strings spanning lines, line classes, blank lines).

///|
priv struct Depth {
  mut depth : Int32
  mut in_str : Bool
  mut blanks : Int32
}

///|
impl @mode.ModeState for Depth with fn copy(self) {
  { depth: self.depth, in_str: self.in_str, blanks: self.blanks, }
}

///|
impl @mode.ModeState for Depth with fn blank_line(self) {
  self.blanks += 1
  Some("line-blank")
}

///|
impl @mode.ModeState for Depth with fn get(self, key) {
  match key {
    "depth" => Json::number(self.depth.to_double())
    _ => Json::null()
  }
}

///|
impl @mode.ModeState for Depth with fn token(self, stream) {
  if self.in_str {
    if stream.skip_to("\"") {
      ignore(stream.next())
      self.in_str = false
    } else {
      stream.skip_to_end()
    }
    return Some("string")
  }
  if stream.eat_space() {
    return None
  }
  if stream.match_str("\"") {
    self.in_str = true
    return Some("string")
  }
  if stream.match_str("begin") {
    self.depth += 1
    return Some("keyword")
  }
  if stream.match_str("end") {
    self.depth = if self.depth > 0 { self.depth - 1 } else { 0 }
    return Some("keyword")
  }
  if stream.match_str("#cls") {
    return Some("line-foo comment")
  }
  ignore(stream.eat_while_fn(c => c != " " && c != "\""))
  if stream.pos == stream.start {
    ignore(stream.next())
  }
  Some("variable-\{if self.depth > 3 { 3 } else { self.depth }}")
}

///|
fn depth_mode() -> @mode.Mode {
  @mode.Mode::new("depth", _ => { depth: 0, in_str: false, blanks: 0, })
}

///|
fn config(
  view_from~ : Int32 = 0,
  view_to~ : Int32 = 1000,
) -> @model.HighlightConfig {
  {
    tab_size: 4,
    flatten_spans: true,
    add_mode_class: false,
    max_highlight_length: 10000,
    mode_gen: 1,
    overlays: [],
    view_from,
    view_to,
  }
}

///|
fn sample_doc() -> @model.Doc {
  let doc = @model.Doc::new(
    ["begin x", "  \"open", "  still\" y", "", "#cls z", "end q"].join("\n"),
  )
  doc.set_mode(depth_mode())
  doc
}

///|
fn token_summary(tokens : Array[@model.Token]) -> Array[String] {
  tokens.map(t => {
    "\{t.start()}-\{t.end()} \{t.string()} \{t.type_().unwrap_or("-")} " +
    t.state().get("depth").stringify()
  })
}

///|
test "line tokens carry their state, including across lines" {
  let doc = sample_doc()
  let cfg = config()
  debug_inspect(
    token_summary(@model.take_tokens(doc, cfg, 0, false)),
    content=(
      #|["0-5 begin keyword 1", "5-6   - 1", "6-7 x variable-1 1"]
    ),
  )
  debug_inspect(
    token_summary(@model.take_tokens(doc, cfg, 2, false)),
    content=(
      #|["0-8   still\" string 1", "8-9   - 1", "9-10 y variable-1 1"]
    ),
  )
  let t = @model.take_token(doc, cfg, @selection.Pos::new(5, 1), true)
  assert_eq(t.string(), "end")
  assert_eq(t.state().get("depth").stringify(), "0")
  assert_eq(@model.state_before(doc, cfg, 4).get("depth").stringify(), "1")
}

///|
test "line styles and classes" {
  let doc = sample_doc()
  let cfg = config()
  let line = doc.get_line_handle(4).unwrap()
  let styles = @model.get_line_styles(doc, cfg, line, None)
  debug_inspect(styles.ends, content="[4, 5, 6]")
  debug_inspect(
    styles.styles,
    content="[Some(\" comment\"), None, Some(\"variable-1\")]",
  )
  assert_eq(line.style_classes.map(c => c.text_class), Some(Some("foo")))
  let blank = doc.get_line_handle(3).unwrap()
  ignore(@model.get_line_styles(doc, cfg, blank, None))
  assert_eq(blank.style_classes.map(c => c.text_class), Some(Some("blank")))
}

///|
test "highlight slices give the same styles one line at a time" {
  let whole = sample_doc()
  let cfg = config()
  let changed = @model.highlight_slice(whole, cfg, 6, () => false)
  assert_eq(changed, [0, 1, 2, 3, 4, 5])
  assert_eq(whole.highlight_frontier, 6)
  let sliced = sample_doc()
  let mut calls = 0
  while sliced.highlight_frontier < 6 {
    calls += 1
    ignore(@model.highlight_slice(sliced, cfg, 6, () => true))
  }
  assert_eq(calls, 6)
  for n in 0..<6 {
    let a = whole.get_line_handle(n).unwrap().styles.unwrap()
    let b = sliced.get_line_handle(n).unwrap().styles.unwrap()
    assert_eq(a.ends, b.ends)
    assert_eq(a.styles, b.styles)
  }
  // Nothing changes when the slice runs again over cached lines.
  whole.set_highlight_frontier(0)
  assert_eq(@model.highlight_slice(whole, cfg, 6, () => false), [])
}

///|
test "lines before the visible range only advance the parse state" {
  let doc = sample_doc()
  ignore(@model.highlight_slice(doc, config(view_from=4), 6, () => false))
  assert_true(doc.get_line_handle(1).unwrap().styles is None)
  assert_true(doc.get_line_handle(4).unwrap().styles is Some(_))
  assert_true(doc.get_line_handle(5).unwrap().state_after is Some(_))
}

///|
test "a linked document shifted by an edit above it still highlights" {
  let parent = sample_doc()
  let child = parent.linked_doc(from=1, to=3)
  child.set_mode(depth_mode())
  parent.replace_range("x\n", @selection.Pos::new(0, 0))
  assert_eq(child.first, 2)
  assert_eq(child.highlight_frontier, 2)
  ignore(@model.highlight_slice(child, config(), 4, () => false))
  assert_eq(child.highlight_frontier, 4)
  assert_true(child.get_line_handle(2).unwrap().styles is Some(_))
}

///|
test "reset_highlighting makes a new mode take effect" {
  let doc = @model.Doc::new("begin x\nbegin y")
  ignore(@model.highlight_slice(doc, config(), 2, () => false))
  assert_eq(@model.take_tokens(doc, config(), 1, true).length(), 1)
  doc.set_mode(depth_mode())
  doc.reset_highlighting()
  let cfg = { ..config(), mode_gen: 2, }
  debug_inspect(
    token_summary(@model.take_tokens(doc, cfg, 1, true)),
    content=(
      #|["0-5 begin keyword 2", "5-6   - 2", "6-7 y variable-2 2"]
    ),
  )
  assert_eq(doc.highlight_frontier, 0)
}

///|
test "an edit without an editor moves the frontiers back" {
  let doc = sample_doc()
  let cfg = config()
  ignore(@model.highlight_slice(doc, cfg, 6, () => false))
  assert_eq(doc.highlight_frontier, 6)
  doc.replace_range("begin ", @selection.Pos::new(4, 0))
  assert_true(doc.highlight_frontier <= 4)
  let changed = @model.highlight_slice(doc, cfg, 6, () => false)
  assert_true(changed.contains(5))
  debug_inspect(
    token_summary(@model.take_tokens(doc, cfg, 5, false)),
    content=(
      #|["0-3 end keyword 1", "3-4   - 1", "4-5 q variable-1 1"]
    ),
  )
}

///|
test "an overlay mode's tokens and styles survive repeated queries" {
  let overlay = @mode.Mode::stateless("ov", stream => {
    if stream.match_str("x") {
      Some("mark")
    } else {
      ignore(stream.next())
      None
    }
  })
  let doc = sample_doc()
  doc.set_mode(@mode.overlay_mode(depth_mode(), overlay))
  doc.reset_highlighting()
  let cfg = config()
  for _ in 0..<3 {
    let t = @model.take_token(doc, cfg, @selection.Pos::new(0, 7), false)
    assert_eq(t.string(), "x")
    // Without `combine`, the overlay style replaces the base style.
    assert_eq(t.type_(), Some("mark"))
  }
  let styles = @model.get_line_styles(
    doc,
    cfg,
    doc.get_line_handle(0).unwrap(),
    None,
  )
  debug_inspect(
    styles.styles,
    content=(
      #|[Some("keyword"), None, Some("mark")]
    ),
  )
}
