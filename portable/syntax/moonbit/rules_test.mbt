///|
/// `text` re-indented, checking that re-indenting again changes nothing.
fn reindent(text : String) -> String raise {
  let tokenizer = mode().tokenizer()
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let once = tokenizer.reindent(text, config)
  assert_eq(tokenizer.reindent(once, config), once)
  once
}

///|
/// Flush every line left.
fn flatten(text : String) -> String {
  let out = []
  for line in @syntax.lines(text) {
    out.push(@syntax.Target::new(line).after.to_owned())
  }
  out.join("\n")
}

///|
test "chains, pipelines, conditions and multi-line strings, as moon fmt lays them out" {
  let moonbit =
    #|fn f(xs : Array[Int32], a : Bool, b : Bool) -> Int32 {
    #|  let total = xs
    #|    .iter()
    #|    .map(fn(x) { x + 1 })
    #|    .filter(fn(x) { x > 2 })
    #|    .fold(init=0, fn(acc, x) { acc + x }) +
    #|    xs.length() * 1000000 +
    #|    xs.length()
    #|  let r = xs
    #|    |> Array::length
    #|    |> n => { n + 1 }
    #|    |> n => { n * 2222222 }
    #|    |> n => { n * 3333333 }
    #|    |> n => { n + 4 }
    #|  if aaaaaaaaaaaaaaaaaaaaaaa &&
    #|    bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb &&
    #|    ccccccccccccccccccccccccccccccc(xs) &&
    #|    ddddddddd {
    #|    println(1)
    #|  }
    #|  let s =
    #|    #|abc
    #|    #|def
    #|  let t =
    #|    #|abc
    #|    #|def
    #|  let longname = some_function_with_long_name(
    #|    argument_number_one, argument_number_two, argument_three,
    #|  )
    #|  match total {
    #|    1
    #|    | 2
    #|    | 3
    #|    | 444444444
    #|    | 5555555555
    #|    | 666666666
    #|    | 7777777777
    #|    | 888888888
    #|    | 9999999999
    #|    | 1000000000 => println("a very long string here to make it long enough")
    #|    _ => {
    #|      println(2)
    #|      println(3)
    #|    }
    #|  }
    #|  let sb = StringBuilder()
    #|  sb
    #|  ..write_string("aaaaaaaaaaaaaaaaaaaaaaaaaaa")
    #|  ..write_string("bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")
    #|  ..write_string("c")
    #|  while aaaaaaaaaaaaaaaaaaaaaaaa &&
    #|        bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb(xs) &&
    #|        ccccccccccccccccccccccccc {
    #|    break
    #|  }
    #|  let v = if a { 1 } else { 2 }
    #|  let fun : (
    #|    Int32,
    #|    Int32,
    #|    Int32,
    #|    Int32,
    #|    Int32,
    #|    Int32,
    #|    Int32,
    #|    Int32,
    #|    Int32,
    #|    Int32,
    #|    Int32,
    #|  ) -> (Int32, Int32, Int32, Int32, Int32, Int32) = fn(
    #|    a,
    #|    b,
    #|    c,
    #|    d,
    #|    e,
    #|    f,
    #|    g,
    #|    h,
    #|    i,
    #|    j,
    #|    k,
    #|  ) {
    #|    (a, b, c, d, e, f)
    #|  }
    #|  total + r
    #|}
  assert_eq(reindent(flatten(moonbit)), moonbit)
}

///|
test "arms, cascades, guards and records, as moon fmt lays them out" {
  let moonbit =
    #|fn g(sb : StringBuilder, xs : Array[Int32], name : String) -> Unit raise {
    #|  let y = sb
    #|    ..write_string("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
    #|    ..write_string("bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")
    #|  xs
    #|  .iter()
    #|  .map(fn(x) { x + 1111111111 })
    #|  .filter(fn(x) { x > 2222222222 })
    #|  .each(fn(x) { println(x) })
    #|  xs.each(fn(x) { println(x) })
    #|  let z = match xs.length() {
    #|    0 =>
    #|      "the empty array, which is a rather long string to force a break here ok"
    #|    1 => {
    #|      let a = 1
    #|      a.to_string()
    #|    }
    #|    n => if n > 10 { "many" } else { "few" }
    #|  }
    #|  let interp =
    #|    $|hello \{name}
    #|    $|world
    #|  guard xs.length() > 0 &&
    #|    xs.length() < 1000000000000 &&
    #|    name.length() > 1000000000 else {
    #|    fail("no")
    #|  }
    #|  let q = aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa(1) +
    #|    bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb(2) +
    #|    ccccc(3)
    #|  if xs is [first, ..] &&
    #|    first > 100000000000000000 &&
    #|    name is ['a', ..] &&
    #|    name.length() > 1000000000 {
    #|    println(first)
    #|  } else if name.length() > 3 {
    #|    println(name)
    #|  }
    #|  let p = {
    #|    x: 1,
    #|    y: 2,
    #|    zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz: 3,
    #|    wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww: 4,
    #|  }
    #|  try risky() catch {
    #|    e => println(e)
    #|  } noraise {
    #|    v => println(v)
    #|  }
    #|  match xs {
    #|    [a, b] if a > 10000000000000000000000000000000000000000 &&
    #|      b > 20000000000000000000000 => println(a)
    #|    _ => ()
    #|  }
    #|  let r = xs
    #|    .map(x => x * 2222222222222222222222222)
    #|    .filter(x => x > 333333333333333333333333333333)
    #|}
  assert_eq(reindent(flatten(moonbit)), moonbit)
}

///|
test "bare expressions and assignments, as moon fmt lays them out" {
  let moonbit =
    #|fn h(
    #|  xs : Array[Int32],
    #|  a : Bool,
    #|  bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb : Bool,
    #|) -> Bool {
    #|  xs
    #|  |> Array::length
    #|  |> n => { n + 1222222222222222 }
    #|  |> n => { n * 2222222222222222 }
    #|  |> ignore
    #|  x = aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa(1) +
    #|    bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb(2) +
    #|    cccccc(3)
    #|  x += aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa(1) +
    #|    bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb(2) +
    #|    cccccc(3)
    #|  match x {
    #|    1 =>
    #|      aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa(1) +
    #|      bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb(2) +
    #|      c(3)
    #|    _ => ()
    #|  }
    #|  foo(
    #|    aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa(1) +
    #|    bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb(2) +
    #|    cccccc(3),
    #|    2,
    #|  )
    #|  let f = fn(x) {
    #|    aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa(x) &&
    #|    bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
    #|  }
    #|  if a {
    #|    return aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa(1) &&
    #|      bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb(2) &&
    #|      cccccc(3)
    #|  }
    #|  let r = xs
    #|    .iter()
    #|    .map(fn(x) { x + 1111111111 })
    #|    .filter(fn(x) { x > 2222222222 })
    #|    .count() >
    #|    0 &&
    #|    a
    #|  raise Failure(
    #|    aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.to_string() +
    #|    bbbbbbbbbbbbbbbbbbbb,
    #|  )
    #|  let t = (
    #|    aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa, bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb,
    #|  )
    #|  for x in xs {
    #|    if aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa(x) ||
    #|      bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb ||
    #|      cccccccccccccccccccc {
    #|      continue
    #|    }
    #|  }
    #|  a &&
    #|  bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb &&
    #|  xs.length() > 1000000000000000000 &&
    #|  xs.length() < 200000000000000000000000
    #|}
  assert_eq(reindent(flatten(moonbit)), moonbit)
}

///|
test "an arm's body whose condition spans lines (editor/addon/tern)" {
  let moonbit =
    #|fn f() {
    #|  match doc.changed {
    #|    Some(changed) =>
    #|      if doc.doc.line_count() > big_doc &&
    #|        changed.to - changed.from < 100 &&
    #|        changed.from <= line_of(start_pos) &&
    #|        changed.to > line_of(query.get("end")) {
    #|        let fragment = get_fragment_around(doc, start_pos, query.get("end"))
    #|        files.push(fragment)
    #|        query.set("file", str("#0"))
    #|        let offset_lines = fragment.get("offsetLines").as_double()
    #|        let start = query.get("start")
    #|        if !start.is_nullish() {
    #|          // (Sic: the original adds the offset here.)
    #|          query.set(
    #|            "start",
    #|            js_pos(
    #|              JsVal::from_double(start.get("line").as_double() + offset_lines),
    #|              start.get("ch"),
    #|            ),
    #|          )
    #|        }
    #|        let end = query.get("end")
    #|        query.set(
    #|          "end",
    #|          js_pos(
    #|            JsVal::from_double(end.get("line").as_double() - offset_lines),
    #|            end.get("ch"),
    #|          ),
    #|        )
    #|      } else {
    #|        files.push(
    #|          obj([
    #|            ("type", str("full")),
    #|            ("name", str(doc.name)),
    #|            ("text", doc_value(ts, doc)),
    #|          ]),
    #|        )
    #|        query.set("file", str(doc.name))
    #|        doc.changed = None
    #|      }
    #|    None => query.set("file", str(doc.name))
    #|  }
    #|}
  assert_eq(reindent(flatten(moonbit)), moonbit)
}

///|
test "layouts the rules do not follow moon fmt in" {
  // A `for` header over lines, an or-pattern list in parentheses, and a
  // call whose closer a field access follows, where `moon fmt` hangs the
  // arguments two levels in: the rules go one level in, or by brackets.
  let moonbit =
    #|fn f(word : String) -> Bool {
    #|  for i = 0, j = 0
    #|      i < 10
    #|      i = i + 1, j = j + 1 {
    #|    continue
    #|  }
    #|  let top = into_coord_system(
    #|      cm,
    #|      "line",
    #|    ).top
    #|  word
    #|  is ("and"
    #|  | "as")
    #|}
  inspect(
    reindent(flatten(moonbit)),
    content=(
      #|fn f(word : String) -> Bool {
      #|  for i = 0, j = 0
      #|  i < 10
      #|  i = i + 1, j = j + 1 {
      #|    continue
      #|  }
      #|  let top = into_coord_system(
      #|    cm,
      #|    "line",
      #|  ).top
      #|  word
      #|  is ("and"
      #|    | "as")
      #|}
    ),
  )
}

///|
test "Enter and typed text" {
  let tokenizer = mode().tokenizer()
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let sink = @syntax.TokenSink::new(Abort)
  // The answer for `target` as a new line after `text`.
  let after = (text : String, target : String) => {
    let done : Array[@syntax.Above] = []
    let mut state = tokenizer.initial
    for line in @syntax.lines(text) {
      done.push({ text: line, from: 0, before: state, })
      state = tokenizer.tokenize_line(line, state, sink)
      sink.clear()
    }
    let mut k = done.length()
    let above = Iter(() => {
      guard k > 0 else { return None }
      k -= 1
      Some(done[k])
    })
    tokenizer.indent(target, state, above, config)
  }
  // Enter after a `#|` line continues the string; after its last line, a
  // statement goes back.
  assert_eq(after("fn f() {\n  let s =\n    #|a", ""), Some(Column(4)))
  assert_eq(after("fn f() {\n  let s =\n    #|a", "#|b"), Some(Column(4)))
  assert_eq(after("fn f() {\n  let s =\n    #|a", "g()"), Some(Column(2)))
  assert_eq(after("fn f() {\n  let s = #|a", "g()"), Some(Column(2)))
  // Typing `|>` or `.` re-indents a pipeline's or a chain's line.
  assert_eq(after("fn f() {\n  let n = xs", "|>"), Some(Column(4)))
  assert_eq(after("fn f() {\n  let n = xs", "."), Some(Column(4)))
  let electric = tokenizer.indent_rules().unwrap().electric()
  assert_eq(
    ["  }", "  )", "  ]", "  |>", "  .", "  #|", "  $|", "x }", "  |", "  .x"].map(s => {
        electric.matches(s)
      },
    ),
    [true, true, true, true, true, true, true, false, false, false],
  )
}

///|
test "review cases" {
  // A value after `) -> T =`, a header ended by a chain or an `is`, a
  // condition's `{` after a closer that follows code, a cascade passed as
  // an argument (but a spread is not one), and statements after a string
  // starting after code or holding `#|` in an ordinary string.
  let moonbit =
    #|extern "js" fn make_panel(
    #|  node : Node,
    #|  options : JsVal,
    #|) -> JsVal =
    #|  #|node => node
    #|  #|  .x
    #|
    #|fn f(xs : Array[Int32]) -> Unit {
    #|  if xs
    #|    .iter()
    #|    .map(x => x + 1)
    #|    .any(x => x > 3 && x < 999999999999999) {
    #|    g()
    #|  }
    #|  guard list_re.match_str(cm.get_line(start_line).unwrap_or("undefined"))
    #|    is Some(start_item) else {
    #|    return
    #|  }
    #|  while end < line.length() &&
    #|        !(line[end] == quote || (double && line[end] == '$')) {
    #|    end += 1
    #|  }
    #|  while end < line.length() &&
    #|        !(
    #|          line[end] == quote || (double && line[end] == '$')) {
    #|    end += 1
    #|  }
    #|  let x = foo(
    #|    arg=sb
    #|      ..write_string("some long string some long string some long")
    #|      ..write_string("another some long string"),
    #|    n=2,
    #|  )
    #|  let tokens = sink
    #|    .tokens()
    #|    .map(token => {
    #|      ..token,
    #|      start: token.start + from,
    #|    })
    #|  let r = xs
    #|    |> n => {
    #|      n + 1
    #|    }
    #|  let s = #|hello
    #|  println(s)
    #|  let msg = "one\n#|two"
    #|  print(msg)
    #|}
  assert_eq(reindent(flatten(moonbit)), moonbit)
}
