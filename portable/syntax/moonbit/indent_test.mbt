// MoonBit indentation on samples harder than the golden one, against
// this project's CodeMirror 5-style MoonBit mode (`modes/moonbit`, the
// reference, since upstream CodeMirror 5 has no MoonBit mode). Its rows
// were recorded by a throwaway test in `modes/moonbit` that ran the mode's
// `State::indent` before each line (on an empty line and on the line's own
// text after its whitespace) and then `State::tokenize_line` with a tab
// size of 4, as the editor does. Rows are `empty/actual`, as in
// golden/indent_cm5_data_test.mbt, with `P` for no answer (CodeMirror's
// `Pass`). Where native answers differently, the difference is listed with
// its reason; see the README.

///|
/// `empty/actual` rows for `text`, as the golden comparison writes them.
fn rows(text : String) -> Array[String] {
  let tokenizer = @moonbit.mode().tokenizer()
  guard tokenizer.indentation() is Some(indentation) else { abort("none") }
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let sink = @syntax.TokenSink::new(Abort)
  let mut lexical = tokenizer.initial
  let mut state = indentation.initial(config)
  let rows = []
  let answer = (indent : @syntax.Indent) => {
    match indent {
      Column(n) => n.to_string()
      Pass => "P"
      Default => "D"
      Keep => "K"
    }
  }
  for line in @syntax.lines(text) {
    let empty = answer(state.suggest(lexical, @syntax.Target::new(""), config))
    let target = @syntax.Target::new(line)
    let actual = if target.after.length() == 0 {
      "-"
    } else {
      answer(state.suggest(lexical, target, config))
    }
    rows.push("\{empty}/\{actual}")
    let after = tokenizer.tokenize_line(line, lexical, sink)
    let facts = @syntax.LineFacts::new(line, sink.tokens(), tab_size=4)
    state = state.advance(lexical, facts, after, config)
    sink.clear()
    lexical = after
  }
  rows
}

///|
/// Native rows against the port's, with the intended differences: line
/// number, native row and reason.
fn check_against_port(
  text : String,
  port : Array[String],
  differences : Array[(Int32, String, String)],
) -> Unit raise {
  let native = rows(text)
  assert_eq(native.length(), port.length())
  let expected = port.copy()
  for difference in differences {
    let (line, row, _) = difference
    assert_true(expected[line - 1] != row, msg="line \{line} agrees")
    expected[line - 1] = row
  }
  for i, row in native {
    assert_eq(row, expected[i], msg="line \{i + 1}")
  }
}

///|
test "MoonBit indentation against the port" {
  let text =
    #|///|
    #|fn parse(input : String, pos~ : Int = 0) -> Result[Int, String] {
    #|  let table = [
    #|    ('(', ')'),
    #|    ('{', '}'), ('[', ']'),
    #|  ]
    #|  let msg = "unclosed { here \{ table.length() } and ( there"
    #|  let regex = re"[a-z]+("
    #|  // a comment with { and (
    #|  /// doc ( comment
    #|  let s = b"bytes {"
    #|  for i = 0; i < 10; i = i + 1 {
    #|    if i % 2 == 0 { continue }
    #|    println("\{i} \{ { let x = (1, 2); x.0 } }")
    #|  }
    #|  let v = match pos {
    #|    0 => Ok(1)
    #|    1 => {
    #|      foo(bar(fn(x) {
    #|        x + 1
    #|      }))
    #|    }
    #|    _ =>
    #|      Err("bad")
    #|  }
    #|  let w =
    #|    compute(1, 2)
    #|  let t = foo(
    #|    1,
    #|    2,
    #|  )
    #|  guard pos > 0 else {
    #|    return Err("neg")
    #|  }
    #|  if pos > 1 {
    #|    ()
    #|  } else if pos > 2 {
    #|    ()
    #|  } else {
    #|    ()
    #|  }
    #|  try {
    #|    risky()
    #|  } catch {
    #|    e => raise e
    #|  }
    #|  v
    #|}
    #|
    #|///|
    #|test "multiline" {
    #|  let doc =
    #|    #|first line {
    #|    #|  second line (
    #|    #|third
    #|  let interp =
    #|    $|hello \{name} {
    #|    $|  world
    #|  let after = #|starts after code
    #|    #|continues
    #|  inspect(doc, content=
    #|    #|first line {
    #|  )
    #|  let trailing = 1 + // comment (
    #|    2
    #|  struct_lit(x=1, y=2)
    #|}
    #|
    #|enum Tree[T] {
    #|  Leaf
    #|  Node(Tree[T], T, Tree[T])
    #|} derive(Show)
    #|
    #|fn Tree::size[T](self : Tree[T]) -> Int {
    #|  match self {
    #|    Leaf => 0
    #|    Node(l, _, r) =>
    #|      l.size() +
    #|      1 + r.size()
    #|  }
    #|}
  check_against_port(
    text,
    [
      "0/0", "0/0", "2/2", "4/4", "4/4", "4/2", "2/2", "2/2", "2/2", "2/2", "2/2",
      "2/2", "4/4", "4/4", "4/2", "2/2", "4/4", "4/4", "6/6", "8/8", "8/6", "6/4",
      "4/4", "4/4", "4/2", "2/2", "2/2", "2/2", "4/4", "4/4", "4/2", "2/2", "4/4",
      "4/2", "2/2", "4/4", "4/2", "4/4", "4/2", "4/4", "4/2", "2/2", "4/4", "4/2",
      "4/4", "4/2", "2/2", "2/0", "0/-", "0/0", "0/0", "2/2", "2/2", "2/2", "2/2",
      "2/2", "2/2", "P/P", "P/P", "2/2", "2/2", "4/4", "4/2", "2/2", "2/2", "2/2",
      "2/0", "0/-", "0/0", "2/2", "2/2", "2/0", "0/-", "0/0", "2/2", "4/4", "4/4",
      "4/4", "4/4", "4/2", "2/0",
    ],
    [
      (24, "6/6", "a `=>` arm's body on the next line continues the arm"),
      (27, "4/4", "a `let x =` value on the next line continues the binding"),
      (53, "4/4", "a `#|` block after `=` continues the binding"),
      (54, "4/4", "a `#|` line lines up with the one before"),
      (55, "4/4", "a `#|` line lines up with the one before"),
      (56, "4/2", "Enter after a `#|` line continues the block"),
      (57, "4/4", "a `$|` block after `=` continues the binding"),
      (58, "4/4", "the port passes after `$|`; a `$|` line lines up"),
      (59, "4/2", "the port passes after `$|`; Enter continues the block"),
      (60, "4/4", "after `#|` that follows code, the block goes one unit in"),
      (61, "4/2", "Enter after a `#|` line continues the block"),
      (65, "4/4", "a `let` expression after a trailing `+` goes one unit in"),
      (78, "6/6", "a `=>` arm's body on the next line continues the arm"),
      (79, "6/6", "a bare expression after a trailing `+` stays under itself"),
    ],
  )
}

///|
test "Odd layouts against the port" {
  let text =
    #|fn odd() {
    #|	let tabbed = {
    #|		a: 1,
    #|	}
    #|      misindented(
    #|  )
    #|  foo({
    #|    a
    #|  }
    #|  )
    #|  x = [ ( 1,
    #|    2 ) ]
    #|  } } )
    #|let after_extra = 1
    #|  "unterminated { string
    #|  next_line(
    #|  )
    #|  let s = "x" + "y\"(" + '\'' + '"'
    #|  call( 1 ) ; call2(
    #|    3)
    #|  lambda = (x) =>
    #|    x
    #|  y == 
    #|    z
    #|  w = 
    #|    // a comment between
    #|    value
    #|}
  check_against_port(
    text,
    [
      "0/0", "2/2", "6/6", "6/2", "2/2", "8/2", "2/2", "4/4", "4/4", "4/2", "2/2",
      "4/4", "2/0", "0/0", "0/0", "P/P", "4/0", "0/0", "0/0", "4/4", "0/0", "0/0",
      "0/0", "0/0", "0/0", "0/0", "0/0", "0/0",
    ],
    [
      (4, "6/4", "a closer goes to the line that opened its bracket"),
      (6, "8/6", "a closer goes to the line that opened its bracket"),
      (9, "4/2", "a lone `}` goes to the line that opened its `{`"),
      (16, "0/0", "the port carries an unclosed `\"` into the next line"),
      (17, "4/2", "a closer goes to the line that opened its bracket"),
      (22, "4/4", "a `=>` body on the next line continues"),
      (24, "2/2", "a bare expression after a trailing `==` stays under itself"),
      (26, "4/4", "a comment line after `=` continues"),
      (27, "4/4", "a value after `=` and a comment line continues"),
    ],
  )
}

///|
test "Conditions that span lines against the port" {
  let text =
    #|fn conditions(a : Bool, b : Bool) -> Int {
    #|  if a &&
    #|    b ||
    #|    check(1) {
    #|    1
    #|  } else if a ||
    #|    !b {
    #|    2
    #|  }
    #|  while ready(a) &&
    #|        compute(
    #|          1,
    #|          2,
    #|        ) > 0 {
    #|    step()
    #|  }
    #|  guard a ||
    #|    b else {
    #|    return 0
    #|  }
    #|  let total = first +
    #|    second(
    #|      3,
    #|    )
    #|  match x {
    #|    Some(y) if y > 0 &&
    #|      y < 10 => {
    #|      y
    #|    }
    #|    _ => 0
    #|  }
    #|  let s = a == b
    #|  s
    #|}
  let block = "a `{` that ends a condition belongs to the condition's first line"
  check_against_port(
    text,
    [
      "0/0", "2/2", "2/2", "2/2", "6/6", "6/2", "2/2", "6/6", "6/2", "2/2", "2/2",
      "10/10", "10/10", "10/2", "10/10", "10/2", "2/2", "2/2", "6/6", "6/2", "2/2",
      "2/2", "6/6", "6/2", "2/2", "4/4", "4/4", "8/8", "8/4", "4/4", "4/2", "2/2",
      "2/2", "2/0",
    ],
    [
      (3, "4/4", "an `if` condition after `&&` goes one unit in"),
      (4, "4/4", "an `if` condition after `||` goes one unit in"),
      (5, "4/4", block),
      (6, "4/2", block),
      (7, "4/4", "an `if` condition after `||` goes one unit in"),
      (8, "4/4", block),
      (9, "4/2", block),
      (11, "8/8", "a `while` condition lines up after `while`"),
      (14, "10/8", "a closer goes to the line of its bracket"),
      (15, "4/4", block),
      (16, "4/2", block),
      (18, "4/4", "a `guard` condition after `||` goes one unit in"),
      (19, "4/4", block),
      (20, "4/2", block),
      (22, "4/4", "a `let` expression after a trailing `+` goes one unit in"),
      (24, "6/4", "a closer goes to the line of its bracket"),
      (27, "6/6", "an arm's guard after `&&` goes one unit in"),
      (28, "6/6", "a `{` that ends an arm's guard belongs to the arm"),
      (29, "6/4", "a `{` that ends an arm's guard belongs to the arm"),
    ],
  )
}

///|
test "a block in an embedded language indents as a plain one" {
  // With `resolve`, `// language = moonbit` highlights the `#|` block as
  // MoonBit: its brackets are the embedded language's, not the host's.
  let tokenizer = @moonbit.mode(resolve=name => {
    if name == "moonbit" {
      Some(@moonbit.mode().tokenizer())
    } else {
      None
    }
  }).tokenizer()
  guard tokenizer.indentation() is Some(indentation) else { abort("none") }
  let text =
    #|fn f() {
    #|  // language = moonbit
    #|  let doc =
    #|    #|fn g() {
    #|    #|  (
    #|  doc
    #|}
  let lines = @syntax.lines(text)
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let mut current = 0
  let sink = @syntax.TokenSink::new(Abort, next_line=n => lines.get(current + n))
  let mut lexical = tokenizer.initial
  let mut state = indentation.initial(config)
  let answers = []
  let mut embedded = 0
  for i, line in lines {
    current = i
    answers.push(state.suggest(lexical, @syntax.Target::new(line), config))
    let after = tokenizer.tokenize_line(line, lexical, sink)
    let facts = @syntax.LineFacts::new(
      line,
      sink.tokens(),
      tab_size=4,
      embedded=sink.embedded(),
    )
    if sink.embedded().length() > 0 {
      embedded += 1
    }
    state = state.advance(lexical, facts, after, config)
    sink.clear()
    lexical = after
  }
  assert_eq(embedded, 2)
  assert_eq(answers, [
    Column(0),
    Column(2),
    Column(2),
    Column(4),
    Column(4),
    Column(2),
    Column(0),
  ])
}
