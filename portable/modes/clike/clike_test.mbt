///|
fn tokens(state : @clike.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "C-family vocabularies, definition hooks and numeric grammars" {
  let cases : Array[(@clike.Dialect, String, Int32, String, String)] = [
    (C, "int main(", 2, "main", "def"),
    (Cpp, "x::x( 1'000u )", 0, "x::x", "def"),
    (Cpp, "x::x( 1'000u )", 3, "1'000u", "number"),
    (Java, "@interface X { 0B1_0L; }", 2, "X", "def"),
    (Java, "@interface X { 0B1_0L; }", 6, "0B1_0L", "number"),
    (CSharp, "@\"a\"\"b\"", 0, "@\"a\"\"b\"", "string"),
    (Scala, "'symbol 'k'", 2, "'k'", "string-2"),
    (Kotlin, "@Ann 0b1_0UL", 2, "0b1_0UL", "number"),
    (Shader, "vec3 color", 0, "vec3", "type"),
    (NesC, "module demo", 0, "module", "keyword"),
    (ObjectiveC, "@interface A", 2, "A", "def"),
    (ObjectiveCpp, "x::x(", 0, "x::x", "def"),
    (Squirrel, "function name", 2, "name", "def"),
    (Ceylon, "Éclair", 0, "Éclair", "type"),
    (C, "_É 𠮷é int", 0, "_É", "builtin"),
    (C, "_É 𠮷é int", 2, "𠮷é", "variable"),
  ]
  for c in cases {
    assert_eq(
      tokens(@clike.State::new(dialect=c.0), c.1)[c.2],
      (c.3, Some(c.4)),
    )
  }
}

///|
test "C++ raw strings, code-unit delimiter width and nested comments" {
  let cpp = @clike.State::new(dialect=Cpp)
  assert_eq(tokens(cpp, "u8R\"tag(𠮷")[0], ("u8R\"tag(𠮷", Some("string")))
  assert_true(cpp.in_token())
  assert_eq(
    tokens(cpp, "middle)other\" )tag\";")[0],
    ("middle)other\" )tag\"", Some("string")),
  )
  assert_false(cpp.in_token())
  let kotlin = @clike.State::new(dialect=Kotlin)
  ignore(kotlin.tokenize_line("/*".repeat(5000)))
  assert_eq(
    tokens(kotlin, "*/".repeat(5000) + "x").last(),
    Some(("x", Some("variable"))),
  )
}

///|
test "PHP embedded state, handoffs and heredoc continuation" {
  let php = @clike.State::new(dialect=Php)
  assert_true(php.at_top())
  assert_eq(tokens(php, "// yes ?> skip")[0], ("// yes ", Some("comment")))
  assert_eq(tokens(php, "\"$x[0] {$v}\"")[6], ("{", None))
  assert_eq(tokens(php, "<<<\"TAG\"")[0], ("<<<\"TAG\"", Some("string")))
  assert_true(php.in_token())
  assert_eq(tokens(php, "abcTAG;")[0], ("abcTAG", Some("string")))
  assert_false(php.in_token())
  let other = @clike.State::new(dialect=Php)
  let read = other.line_reader(
    @tokenizer.Line::new("\t<?php {", start=1, tab_size=4),
  )
  assert_eq(read(7), (8, None))
  assert_false(other.at_top())
  assert_eq(other.indent_hint("x"), Some(2))
  ignore(other.tokenize_line("}"))
  assert_true(other.at_top())
}

///|
test "Dart raw strings and interpolation" {
  let dart = @clike.State::new(dialect=Dart)
  let line = tokens(dart, "\"a $foo b\"")
  assert_eq(line, [
    ("\"a ", Some("string")),
    ("$", None),
    ("foo", Some("variable")),
    (" ", None),
    ("b\"", Some("string")),
  ])
  assert_eq(tokens(dart, "r\"raw $x\"")[0], ("r\"raw $x\"", Some("string")))
}

///|
test "independent documents retain separate Ceylon interpolation continuations" {
  let a = @clike.State::new(dialect=Ceylon)
  let b = @clike.State::new(dialect=Ceylon)
  let backticks = "``"
  let command = "\"start" + backticks
  let closing = backticks + "tail\""
  assert_eq(tokens(a, command)[0], (command, Some("string")))
  assert_eq(tokens(b, closing)[0], ("`", None))
  assert_eq(tokens(a, closing)[0], (closing, Some("string")))
  for
    (line, expected) in [
      ("#include <zmq.h>", "#"),
      ("#", "#"),
      ("#z", "#"),
      ("$", "$"),
      ("$z", "$"),
      ("#FF", "#FF"),
      ("$101", "$101"),
    ] {
    assert_eq(tokens(a, line)[0], (expected, Some("number")))
  }
  assert_eq(@clike.tokenize("int\r\n\r", dialect=C).length(), 3)
}

///|
test "an embedded C identifier keeps its type suffix after a split surrogate" {
  let state = @clike.State::new(dialect=C)
  let read = state.line_reader(@tokenizer.Line::new("😀name_t"))
  assert_eq(read(1), (8, Some("type")))
}

///|
test "a custom character hook can change both editor offsets and install a continuation" {
  let state = @clike.editor_state_factory("c", indent_unit=4, hook_names=["~"])(
    0,
  )
  let text = "xx~!"
  let events : Array[(String, Int32, Int32)] = []
  fn read(
    s : @clike.State,
    start : Int32,
    pos : Int32,
  ) -> (Int32, Int32, String?) {
    s.read_code_unit(
      text,
      start,
      pos,
      line_start=0,
      column=() => start,
      indentation=() => 0,
      whitespace_start=i => i,
      slice=(a, b) => text[a:b].to_owned(),
      hook=(call, a, b) => {
        match call {
          Character(c) => {
            events.push((c, a, b))
            s.set_continuation(true)
            (0, b, Some(Some("meta")))
          }
          Resume => {
            events.push(("resume", a, b))
            s.set_continuation(false)
            (1, b + 1, Some(Some("string")))
          }
          After(_) => (a, b, None)
        }
      },
    )
  }
  assert_eq(read(state, 2, 2), (0, 3, Some("meta")))
  let copy = state.copy_for_editor()
  assert_eq(read(copy, 3, 3), (1, 4, Some("string")))
  assert_true(state.has_continuation())
  assert_false(copy.has_continuation())
  assert_eq(events, [("~", 2, 3), ("resume", 3, 3)])
}

///|
test "standalone input resumes the base scanner without an external hook" {
  let state = @clike.State::new()
  state.set_continuation(true)
  assert_eq(
    state.tokenize_line("int x;"),
    @clike.State::new().tokenize_line("int x;"),
  )
  assert_false(state.has_continuation())
}

///|
test "custom number rules must consume a nonempty prefix of the input" {
  let expected = @clike.State::new().tokenize_line(".")
  for length in [-1, 0, 2] {
    let start = @clike.editor_state_factory("c", indent_unit=2, number=(_, _) => {
      Some(length)
    })
    assert_eq(start(0).tokenize_line("."), expected)
  }
  let start = @clike.editor_state_factory("c", indent_unit=2, number=(_, _) => {
    Some(1)
  })
  assert_eq(start(0).tokenize_line(".")[0].style, Some("number"))
}

///|
test "an editor token hook can consume a zero-width number match" {
  let state = @clike.editor_state_factory(
    "c",
    indent_unit=2,
    number=(_, _) => Some(0),
    hook_names=["token"],
  )(0)
  let line = "0x2a"
  let token = state.read_code_unit(
    line,
    0,
    0,
    line_start=0,
    slice=(a, b) => line[a:b].to_owned(),
    indentation=() => 0,
    column=() => 0,
    whitespace_start=i => i,
    hook=(call, start, pos) => {
      match call {
        After(Some("number")) if pos == start =>
          (start, line.length(), Some(Some("number")))
        _ => (start, pos, None)
      }
    },
  )
  assert_eq(token, (0, 4, Some("number")))
}
