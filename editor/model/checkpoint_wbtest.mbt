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
  if stream.sol() && stream.peek() == Some(">") {
    self.mix(stream.look_ahead(2).unwrap_or("<none>"))
  }
  stream.skip_to_end()
  self.mix(stream.current())
  Some("sum")
}

///|
fn sum_mode(seed~ : UInt32 = 7) -> @mode.Mode {
  @mode.Mode::new("sum", _ => { sum: seed, })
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
  for n in doc.first..<(doc.first + doc.size()) {
    process_line(doc, cfg, get_line(doc, n).text, context)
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
  if doc.exact.mode is Some(m) && physical_equal(m, doc.mode) {
    for at in doc.first..<(doc.first + doc.size()) {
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
  assert_true(get_line(doc, 4).exact_after is None)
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
