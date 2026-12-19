// The exact query answers what a replay from the first line gives, whatever
// edits, approximate reads, precise reads, styling and background slices
// came before it.

///|
/// A state that remembers everything it read: a checksum of every line, and
/// for a line starting with `>`, of the line two below it too (lookahead).
priv struct Sum {
  mut sum : UInt32
}

///|
impl @mode.ModeState for Sum with fn copy(self) {
  { sum: self.sum, }
}

///|
fn Sum::mix(self : Sum, text : String) -> Unit {
  for c in text {
    self.sum = self.sum * 31 + c.to_int().reinterpret_as_uint()
  }
  self.sum = self.sum * 31 + 10
}

///|
impl @mode.ModeState for Sum with fn blank_line(self) {
  self.mix("")
  None
}

///|
impl @mode.ModeState for Sum with fn get(self, key) {
  match key {
    "sum" => Json::string(self.sum.to_string())
    _ => Json::null()
  }
}

///|
let token_calls : Ref[Int32] = { val: 0, }

///|
impl @mode.ModeState for Sum with fn token(self, stream) {
  token_calls.val += 1
  if stream.sol() {
    // Columns depend on the tab size.
    self.mix(stream.indentation().to_string())
  }
  if stream.sol() && stream.peek() == Some(">") {
    self.mix(stream.look_ahead(2).unwrap_or("<none>"))
  }
  stream.skip_to_end()
  let text = stream.current()
  if text.has_prefix(">>") {
    self.mix(stream.look_ahead(5).unwrap_or("<none>"))
  }
  if (text == "EDIT" || text == "EDIT!") && edit_hook.val is Some(hook) {
    edit_hook.val = None
    hook()
  }
  if text == "EDIT!" {
    // Look ahead after the hook, on the same line.
    self.mix(stream.look_ahead(1).unwrap_or("<none>"))
  }
  self.mix(text)
  Some("sum")
}

///|
fn sum_mode(seed~ : UInt32 = 7) -> @mode.Mode {
  @mode.Mode::new("sum", _ => { sum: seed, }, independent_copies=true)
}

///|
/// By default no line is visible, so the worker saves every fifth state.
fn checkpoint_config(
  view_from~ : Int32 = 100000,
  view_to~ : Int32 = 100000,
) -> HighlightConfig {
  {
    tab_size: 4,
    flatten_spans: true,
    add_mode_class: false,
    max_highlight_length: 30,
    mode_gen: 1,
    overlays: [],
    view_from,
    view_to,
  }
}

///|
fn sum_of(state : &@mode.ModeState) -> String {
  state.get("sum").stringify()
}

///|
/// The state after each line, replayed from the first line, as the oracle.
fn replayed(doc : Doc, cfg : HighlightConfig) -> Array[String] {
  let context = Context::new(doc, @mode.start_state(doc.mode), doc.first)
  let states = []
  for i in 0..<doc.size() {
    process_line(doc, cfg, get_line(doc, doc.first + i).text, context)
    states.push(sum_of(context.state))
    context.next_line()
  }
  states
}

///|
fn expected_before(doc : Doc, oracle : Array[String], n : Int32) -> String {
  if n == doc.first {
    sum_of(@mode.start_state(doc.mode))
  } else {
    oracle[n - 1 - doc.first]
  }
}

///|
/// Every checkpoint the exact query would start from holds the replayed
/// state; then the exact state before `n` is the replayed one.
fn check_exact(
  doc : Doc,
  cfg : HighlightConfig,
  n : Int32,
  what : String,
) -> Unit raise {
  let oracle = replayed(doc, cfg)
  if doc.exact.mode is Some(m) &&
    physical_equal(m, doc.mode) &&
    doc.exact.tab_size == cfg.tab_size {
    for i in 0..<doc.size() {
      let at = doc.first + i
      match get_line(doc, at).exact_after {
        Some(checkpoint) if exact_valid(doc, at, checkpoint) =>
          if sum_of(checkpoint.state) != oracle[at - doc.first] {
            fail("\{what}: exact checkpoint after line \{at} is wrong")
          }
        _ => ()
      }
    }
  }
  if sum_of(exact_state_before(doc, cfg, n)) != expected_before(doc, oracle, n) {
    fail("\{what}: exact state before line \{n} is wrong")
  }
}

///|
fn numbered(count : Int32, at? : (Int32) -> String?) -> String {
  let lines = []
  for i in 0..<count {
    let line = match at {
      Some(f) => f(i)
      None => None
    }
    lines.push(line.unwrap_or("  line \{i}"))
  }
  lines.join("\n")
}

///|
test "a cold read past 100 lines still guesses; exact does not" {
  // The least indented line within 100 lines is where a guess restarts.
  let doc = Doc::new(
    numbered(300, at=i => if i == 150 { Some("x") } else { None }),
  )
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  let oracle = replayed(doc, cfg)
  assert_not_eq(sum_of(state_before(doc, cfg, 250)), oracle[249])
  check_exact(doc, cfg, 250, "cold")
  // The exact query left the highlighter's guess where it was.
  assert_not_eq(sum_of(state_before(doc, cfg, 250)), oracle[249])
}

///|
test "precise trusts a guessed state below the frontier; exact does not" {
  let doc = Doc::new(
    numbered(300, at=i => if i == 150 { Some("x") } else { None }),
  )
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  let oracle = replayed(doc, cfg)
  ignore(state_before(doc, cfg, 250))
  // As in CodeMirror, a frontier moved over what came from the guess makes
  // precise accept it.
  doc.set_mode_frontier(300)
  assert_not_eq(sum_of(state_before(doc, cfg, 251, precise=true)), oracle[250])
  assert_eq(doc.mode_frontier, 251)
  check_exact(doc, cfg, 251, "precise")
  assert_eq(doc.mode_frontier, 251)
}

///|
test "an edit, then approximate warming over stale states, then exact" {
  let doc = Doc::new(numbered(200))
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  ignore(highlight_slice(doc, cfg, 200, () => false))
  check_exact(doc, cfg, 200, "worker")
  doc.replace_range("edited ", Pos::new(50, 0))
  ignore(state_before(doc, cfg, 120))
  check_exact(doc, cfg, 120, "edit then warm")
  check_exact(doc, cfg, 51, "edit then warm, at the edit")
}

///|
test "long lines: visible, offscreen and in the exact replay" {
  let long = "y".repeat(40)
  let doc = Doc::new(
    numbered(60, at=i => if i % 20 == 10 { Some(long) } else { None }),
  )
  doc.set_mode(sum_mode())
  ignore(
    highlight_slice(doc, checkpoint_config(view_from=30, view_to=40), 60, () => {
      false
    }),
  )
  ignore(
    get_line_styles(
      doc,
      checkpoint_config(view_from=0, view_to=60),
      get_line(doc, 10),
      None,
    ),
  )
  check_exact(doc, checkpoint_config(), 45, "long lines")
  check_exact(doc, checkpoint_config(), 60, "long lines, to the end")
}

///|
test "an edit inside a checkpoint's lookahead, then a replay past it" {
  // Line 4 reads line 6. The checkpoint after 4 must not come back when a
  // later replay moves the trusted lines past the edit.
  let doc = Doc::new(
    numbered(12, at=i => if i == 4 { Some(">peek") } else { None }),
  )
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  check_exact(doc, cfg, 5, "after line 4")
  assert_true(get_line(doc, 4).exact_after is Some({ ahead: 2, .. }))
  doc.replace_range("changed ", Pos::new(6, 0))
  assert_true(!exact_valid(doc, 4, get_line(doc, 4).exact_after.unwrap()))
  check_exact(doc, cfg, 9, "past the edit")
  check_exact(doc, cfg, 5, "after line 4 again")
}

///|
test "a lookahead past the end, then a line appended" {
  let doc = Doc::new(">peek\nlast")
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  check_exact(doc, cfg, 1, "missing line")
  doc.replace_range("\nnew", Pos::new(1, 4))
  check_exact(doc, cfg, 1, "now found")
  check_exact(doc, cfg, 3, "to the end")
}

///|
test "a linked document renumbered by edits above it" {
  let parent = Doc::new(numbered(60))
  let child = parent.linked_doc(from=20, to=50)
  child.set_mode(sum_mode())
  let cfg = checkpoint_config()
  check_exact(child, cfg, 45, "child")
  parent.replace_range("a\nb\nc\n", Pos::new(0, 0))
  assert_eq(child.first, 23)
  check_exact(child, cfg, 48, "shifted down")
  parent.replace_range("", Pos::new(0, 0), to=Pos::new(5, 0))
  assert_eq(child.first, 18)
  check_exact(child, cfg, 43, "shifted up")
  child.replace_range(">x ", Pos::new(30, 0))
  check_exact(child, cfg, 43, "edited")
}

///|
test "a new mode without reset_highlighting" {
  let doc = Doc::new(numbered(40))
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  check_exact(doc, cfg, 40, "first mode")
  doc.set_mode(sum_mode(seed=99))
  check_exact(doc, cfg, 30, "second mode")
}

///|
test "an exact query after an edit replays only from the edit" {
  let doc = Doc::new(numbered(5000))
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  ignore(exact_state_before(doc, cfg, 5000))
  doc.replace_range("edited ", Pos::new(4000, 0))
  token_calls.val = 0
  ignore(exact_state_before(doc, cfg, 4001))
  assert_true(token_calls.val <= 6)
  token_calls.val = 0
  ignore(exact_state_before(doc, cfg, 4100))
  assert_true(token_calls.val <= 100)
  // The highlighter's paths are untouched by it.
  assert_eq(doc.mode_frontier, doc.first)
}

///|
/// A deterministic generator for the randomized orders below.
priv struct Rng {
  mut seed : UInt32
}

///|
fn Rng::below(self : Rng, n : Int32) -> Int32 {
  self.seed = self.seed * 1103515245 + 12345
  ((self.seed >> 8) % n.reinterpret_as_uint()).reinterpret_as_int()
}

///|
test "random orders of edits, reads, styling, slices and exact queries" {
  for seed in 1U..<=40U {
    let rng = { seed, }
    let doc = Doc::new(
      numbered(260, at=i => {
        match i % 37 {
          3 => Some("y".repeat(35))
          11 => Some(">look")
          17 => Some("")
          _ => None
        }
      }),
    )
    doc.set_mode(sum_mode())
    for step in 0..<40 {
      let size = doc.size()
      let n = rng.below(size + 1)
      let from = rng.below(size)
      let cfg = checkpoint_config(view_from=from, view_to=from + rng.below(30))
      match rng.below(8) {
        0 => {
          let at = rng.below(size)
          let text = match rng.below(4) {
            0 => "z".repeat(40)
            1 => ">x\n  new"
            2 => ""
            _ => "edit \{step} "
          }
          doc.replace_range(text, Pos::new(at, 0))
        }
        1 => {
          let at = rng.below(size - 1)
          doc.replace_range("", Pos::new(at, 0), to=Pos::new(at + 1, 0))
        }
        2 => ignore(state_before(doc, cfg, n))
        3 => ignore(state_before(doc, cfg, n, precise=true))
        4 =>
          if n < size {
            ignore(
              get_line_styles(
                doc,
                cfg,
                get_line(doc, n),
                Some(doc.highlight_frontier),
              ),
            )
          }
        5 => {
          let budget = rng.below(50)
          let mut done = 0
          ignore(
            highlight_slice(doc, cfg, n, () => {
              done += 1
              done > budget
            }),
          )
        }
        6 => ignore(exact_state_before(doc, cfg, n))
        _ => if n < size { ignore(take_tokens(doc, cfg, n, rng.below(2) == 0)) }
      }
      check_exact(
        doc,
        checkpoint_config(),
        rng.below(doc.size() + 1),
        "seed \{seed} step \{step}",
      )
    }
  }
}

///|
/// A state whose copies share a counter, as some CodeMirror modes share
/// mutable parts between copies (Go's contexts).
priv struct Shared {
  count : Ref[Int32]
  mut sum : UInt32
}

///|
impl @mode.ModeState for Shared with fn copy(self) {
  { count: self.count, sum: self.sum, }
}

///|
impl @mode.ModeState for Shared with fn get(self, key) {
  match key {
    "sum" => Json::string(self.sum.to_string())
    _ => Json::null()
  }
}

///|
impl @mode.ModeState for Shared with fn token(self, stream) {
  stream.skip_to_end()
  self.count.val += 1
  self.sum = self.sum * 31 + stream.current().length().reinterpret_as_uint()
  None
}

///|
test "a mode with shared copies is replayed from the first line each time" {
  let doc = Doc::new(numbered(50))
  doc.set_mode(@mode.Mode::new("shared", _ => { count: { val: 0, }, sum: 1, }))
  let cfg = checkpoint_config()
  check_exact(doc, cfg, 30, "first")
  check_exact(doc, cfg, 40, "second")
  assert_true(get_line(doc, 29).exact_after is None)
}

///|
test "the tab size keys the checkpoints" {
  let doc = Doc::new(
    numbered(20, at=i => if i % 3 == 0 { Some("\tx") } else { None }),
  )
  doc.set_mode(sum_mode())
  check_exact(doc, { ..checkpoint_config(), tab_size: 4, }, 15, "tab 4")
  check_exact(doc, { ..checkpoint_config(), tab_size: 8, }, 15, "tab 8")
}

///|
test "a query during update_doc, from its height callback, publishes nothing" {
  let doc = Doc::new("a\nb\nc\nd")
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  check_exact(doc, cfg, 4, "before")
  // Delete the first line; the callback asks while lines are half moved.
  let change = ChangeObj::new(Pos::new(0, 0), Pos::new(1, 0), ["", ""])
  update_doc(
    doc,
    change,
    None,
    Some(_ => {
      ignore(exact_state_before(doc, cfg, 3))
      1.0
    }),
  )
  check_exact(doc, cfg, 3, "after")
}

///|
/// Run once by the `Editing` tokenizer when it reads a line `EDIT`.
let edit_hook : Ref[(() -> Unit)?] = { val: None, }

///|
priv struct Editing {
  mut total : UInt32
}

///|
impl @mode.ModeState for Editing with fn copy(self) {
  { total: self.total, }
}

///|
impl @mode.ModeState for Editing with fn get(self, key) {
  match key {
    "sum" => Json::string(self.total.to_string())
    _ => Json::null()
  }
}

///|
impl @mode.ModeState for Editing with fn token(self, stream) {
  stream.skip_to_end()
  let text = stream.current()
  if text == "EDIT" && edit_hook.val is Some(hook) {
    edit_hook.val = None
    hook()
  }
  for c in text {
    self.total = self.total * 31 + c.to_int().reinterpret_as_uint()
  }
  self.total = self.total * 31 + 10
  None
}

///|
test "a tokenizer that edits the document mid-replay publishes nothing" {
  let doc = Doc::new(
    numbered(30, at=i => if i == 20 { Some("EDIT") } else { None }),
  )
  doc.set_mode(
    @mode.Mode::new("editing", _ => { total: 3, }, independent_copies=true),
  )
  let cfg = checkpoint_config()
  // Reading line 20 changes line 2, which the replay has already passed.
  edit_hook.val = Some(() => doc.replace_range("changed ", Pos::new(2, 0)))
  ignore(exact_state_before(doc, cfg, 25))
  assert_eq(doc.exact.lines, 0)
  check_exact(doc, cfg, 25, "after")
}

///|
test "undo, redo and reset_highlighting" {
  let doc = Doc::new(
    numbered(40, at=i => if i == 7 { Some(">look") } else { None }),
  )
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  check_exact(doc, cfg, 40, "start")
  doc.replace_range("x\ny\n", Pos::new(8, 0))
  check_exact(doc, cfg, 40, "edit")
  doc.undo()
  check_exact(doc, cfg, 40, "undo")
  doc.redo()
  check_exact(doc, cfg, 40, "redo")
  doc.reset_highlighting()
  assert_true(get_line(doc, 5).exact_after is None)
  check_exact(doc, cfg, 20, "reset")
}

///|
/// What the highlighter keeps: every line's saved state and styles, and
/// the frontiers.
fn shared_caches(doc : Doc) -> String {
  let out = StringBuilder()
  out.write_string("\{doc.mode_frontier} \{doc.highlight_frontier}\n")
  for n in doc.first..<(doc.first + doc.size()) {
    let line = get_line(doc, n)
    match line.state_after {
      Some(s) => out.write_string("\{sum_of(s.state)}/\{s.look_ahead}")
      None => out.write_string("-")
    }
    match line.styles {
      Some(st) => out.write_string(" \{st.ends} \{st.styles}")
      None => ()
    }
    out.write_string("\n")
  }
  out.to_string()
}

///|
test "exact queries leave the highlighter's caches and frontiers as they were" {
  for seed in 1U..<=20U {
    let with_exact = { seed, }
    let without = { seed, }
    let a = Doc::new(
      numbered(200, at=i => if i % 23 == 5 { Some(">p") } else { None }),
    )
    let b = Doc::new(
      numbered(200, at=i => if i % 23 == 5 { Some(">p") } else { None }),
    )
    a.set_mode(sum_mode())
    b.set_mode(sum_mode())
    for step in 0..<30 {
      for pair in [(a, with_exact), (b, without)] {
        let (doc, rng) = pair
        let size = doc.size()
        let n = rng.below(size + 1)
        let from = rng.below(size)
        let cfg = checkpoint_config(
          view_from=from,
          view_to=from + rng.below(30),
        )
        match rng.below(5) {
          0 => doc.replace_range("e\{step} ", Pos::new(rng.below(size), 0))
          1 => ignore(state_before(doc, cfg, n))
          2 => ignore(state_before(doc, cfg, n, precise=true))
          3 => {
            let budget = rng.below(40)
            let mut done = 0
            ignore(
              highlight_slice(doc, cfg, n, () => {
                done += 1
                done > budget
              }),
            )
          }
          _ =>
            if n < size {
              ignore(
                get_line_styles(
                  doc,
                  cfg,
                  get_line(doc, n),
                  Some(doc.highlight_frontier),
                ),
              )
            }
        }
      }
      // Only `a` sees exact queries.
      ignore(
        exact_state_before(
          a,
          checkpoint_config(),
          with_exact.below(a.size() + 1),
        ),
      )
      ignore(without.below(b.size() + 1))
      assert_eq(shared_caches(a), shared_caches(b))
    }
  }
}

///|
test "a replay from a checkpoint carries its lookahead on" {
  // Line 5 reads line 7. A replay that starts after line 5's checkpoint
  // must count that dependency for the checkpoints it saves (after 6).
  let doc = Doc::new(
    numbered(14, at=i => if i == 5 { Some(">peek") } else { None }),
  )
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  check_exact(doc, cfg, 13, "all")
  check_exact(doc, cfg, 7, "from line 5's checkpoint")
  assert_true(get_line(doc, 6).exact_after is Some({ ahead: 1, .. }))
  doc.replace_range("changed ", Pos::new(7, 0))
  check_exact(doc, cfg, 8, "after the edit")
}

///|
test "a tokenizer that deletes lines ahead of the replay" {
  let doc = Doc::new("EDIT\na\nb\nc")
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  edit_hook.val = Some(() => {
    doc.replace_range("", Pos::new(1, 0), to=Pos::new(3, 0))
  })
  ignore(exact_state_before(doc, cfg, 4))
  check_exact(doc, cfg, 2, "after")
}

///|
test "a nested query under another tab size, mid-replay" {
  let text = numbered(12, at=i => {
    match i {
      3 => Some("EDIT")
      _ if i % 2 == 0 => Some("\tx")
      _ => None
    }
  })
  let doc = Doc::new(text)
  doc.set_mode(sum_mode())
  let tab4 = { ..checkpoint_config(), tab_size: 4, }
  let tab8 = { ..checkpoint_config(), tab_size: 8, }
  edit_hook.val = Some(() => ignore(exact_state_before(doc, tab8, 6)))
  // The outer answer is whole, under its own tab size.
  let outer = sum_of(exact_state_before(doc, tab4, 10))
  assert_eq(outer, replayed(doc, tab4)[9])
  check_exact(doc, tab8, 10, "tab 8 after a tab 4 replay")
}

///|
test "reset_highlighting mid-replay" {
  let doc = Doc::new(
    numbered(12, at=i => if i == 3 { Some("EDIT") } else { None }),
  )
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  check_exact(doc, cfg, 2, "before")
  edit_hook.val = Some(() => {
    doc.set_mode(sum_mode(seed=11))
    doc.reset_highlighting()
  })
  ignore(exact_state_before(doc, cfg, 10))
  check_exact(doc, cfg, 10, "after")
}

///|
test "a nested update from update_doc's height callback" {
  let doc = Doc::new("a\nb\nc\nd\ne")
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  check_exact(doc, cfg, 5, "before")
  let once : Ref[Bool] = { val: true, }
  let change = ChangeObj::new(Pos::new(0, 0), Pos::new(1, 0), ["", ""])
  update_doc(
    doc,
    change,
    None,
    Some(_ => {
      if once.val {
        once.val = false
        doc.replace_range("z", Pos::new(2, 0))
        ignore(exact_state_before(doc, cfg, 4))
      }
      1.0
    }),
  )
  check_exact(doc, cfg, 4, "after")
}

///|
test "a mode with shared copies in a document starting below zero" {
  let doc = Doc::new(numbered(3), first_line=-4)
  doc.set_mode(@mode.Mode::new("shared", _ => { count: { val: 0, }, sum: 1, }))
  let cfg = checkpoint_config()
  check_exact(doc, cfg, -2, "below zero")
  check_exact(doc, cfg, -1, "the end")
}

///|
test "a lookahead past the last representable line" {
  // Line 0 reads lines 2 and 5; the document ends at the largest line,
  // so line 5 lies past it, and so does the line after the last.
  for first in [2147483643, 2147483644] {
    let doc = Doc::new(">>x\na\nb\nc", first_line=first)
    doc.set_mode(sum_mode())
    let cfg = checkpoint_config()
    check_exact(doc, cfg, first + 1, "before")
    doc.replace_range("changed ", Pos::new(first + 2, 0))
    check_exact(doc, cfg, first + 1, "after editing what it read")
    check_exact(doc, cfg, first + 3, "before the last line")
  }
}

///|
/// A state wrapping an inner `Sum`. Blank lines reach the inner state only
/// through the document's mode, when it declares inner modes: so a mode
/// switch changes how the same states read the same lines.
priv struct Outer {
  inner : Sum
}

///|
let inner_sum_mode : @mode.Mode = sum_mode()

///|
impl @mode.ModeState for Outer with fn copy(self) {
  { inner: { sum: self.inner.sum, }, }
}

///|
impl @mode.ModeState for Outer with fn inner_mode(self) {
  Some((inner_sum_mode, self.inner))
}

///|
impl @mode.ModeState for Outer with fn get(self, key) {
  @mode.ModeState::get(self.inner, key)
}

///|
impl @mode.ModeState for Outer with fn token(self, stream) {
  @mode.ModeState::token(self.inner, stream)
}

///|
fn outer_mode(has_inner_mode~ : Bool) -> @mode.Mode {
  @mode.Mode::new(
    "outer",
    _ => { inner: { sum: 5, }, },
    has_inner_mode~,
    independent_copies=true,
  )
}

///|
test "a bare mode switch mid-replay, then back" {
  let doc = Doc::new(
    numbered(12, at=i => {
      match i {
        3 => Some("EDIT")
        _ if i % 4 == 1 => Some("")
        _ => None
      }
    }),
  )
  let first_mode = outer_mode(has_inner_mode=false)
  doc.set_mode(first_mode)
  let cfg = checkpoint_config()
  // From line 3 on, blank lines also reach the inner state.
  edit_hook.val = Some(() => doc.set_mode(outer_mode(has_inner_mode=true)))
  ignore(exact_state_before(doc, cfg, 10))
  doc.set_mode(first_mode)
  check_exact(doc, cfg, 10, "back to the first mode")
}

///|
test "a linked document renumbered mid-replay" {
  let parent = Doc::new(
    numbered(40, at=i => {
      match i {
        25 => Some("EDIT")
        26 => Some(">look")
        _ => None
      }
    }),
  )
  let child = parent.linked_doc(from=20, to=35)
  child.set_mode(sum_mode())
  let cfg = checkpoint_config()
  // Reading line 25 inserts two lines above the child.
  edit_hook.val = Some(() => parent.replace_range("p\nq\n", Pos::new(0, 0)))
  // The answer covers the 13 lines asked for, renumbered or not.
  let outer = sum_of(exact_state_before(child, cfg, 33))
  assert_eq(child.first, 22)
  assert_eq(outer, replayed(child, cfg)[12])
  check_exact(child, cfg, 35, "after")
}

///|
test "the last line at the largest Int32, warmed, then a line appended" {
  let first = 2147483643
  let doc = Doc::new(">x\na\nb\nc", first_line=first)
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  check_exact(doc, cfg, first + 3, "warm")
  ignore(exact_state_before(doc, cfg, 2147483647))
  doc.replace_range("\nd", Pos::new(first + 3, 1))
  check_exact(doc, cfg, first + 1, "after appending")
}

///|
test "a query far past the end of a document starting below zero" {
  let doc = Doc::new("a\n>b\nc", first_line=-4)
  doc.set_mode(sum_mode())
  let cfg = checkpoint_config()
  assert_eq(
    sum_of(exact_state_before(doc, cfg, 2147483647)),
    replayed(doc, cfg)[2],
  )
}

///|
test "a linked document renumbered mid-line, then a lookahead on that line" {
  let parent = Doc::new(
    numbered(40, at=i => if i == 25 { Some("EDIT!") } else { None }),
  )
  let child = parent.linked_doc(from=20, to=35)
  child.set_mode(sum_mode())
  let cfg = checkpoint_config()
  edit_hook.val = Some(() => parent.replace_range("p\nq\n", Pos::new(0, 0)))
  let outer = sum_of(exact_state_before(child, cfg, 33))
  assert_eq(outer, replayed(child, cfg)[12])
}

///|
test "is_line far past the end of a document starting below zero" {
  let doc = Doc::new("a\nb\nc", first_line=-4)
  assert_true(!is_line(doc, 2147483647))
  assert_true(is_line(doc, -2))
  assert_true(!is_line(doc, -1))
  assert_true(doc.get_line_handle(2147483647) is None)
}
