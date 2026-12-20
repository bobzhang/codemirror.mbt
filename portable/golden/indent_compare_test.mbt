// Native indentation against CodeMirror 5's, on the golden samples. Each
// language with a native indenter has `__snapshot__/indent-compare-<name>.txt`
// listing the lines where the two differ; its README explains each one. A
// language indented by rules (`@syntax.IndentRules`) has
// `__snapshot__/indent-rules-<name>.txt` instead: rules are a good guess,
// not CodeMirror 5's parse, so it reports how far they agree, for review.

///|
/// One native answer, written as the fixture writes CodeMirror 5's.
fn indent_answer(indent : @syntax.Indent) -> String {
  match indent {
    Column(n) => n.to_string()
    Pass => "P"
    Default => "D"
    Keep => "K"
  }
}

///|
/// The native rows for `sample`: `empty/actual` per line, as the fixture
/// records them, with an indent unit of 2 and a tab size of 4.
fn native_rows(
  tokenizer : @syntax.Tokenizer,
  indentation : @syntax.Indentation,
  sample : String,
) -> Array[String] {
  let lines = @syntax.lines(sample)
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let mut current = 0
  let sink = @syntax.TokenSink::new(Abort, next_line=n => lines.get(current + n))
  let mut lexical = tokenizer.initial
  let mut state = indentation.initial(config)
  let rows = []
  for i, line in lines {
    current = i
    let empty = state.suggest(lexical, @syntax.Target::new(""), config)
    let actual = if is_blank(line) {
      "-"
    } else {
      indent_answer(state.suggest(lexical, @syntax.Target::new(line), config))
    }
    rows.push("\{indent_answer(empty)}/\{actual}")
    let after = tokenizer.tokenize_line(line, lexical, sink)
    let facts = @syntax.LineFacts::new(
      line,
      sink.tokens(),
      tab_size=config.tab_size,
      embedded=sink.embedded(),
    )
    state = state.advance(lexical, facts, after, config)
    sink.clear()
    lexical = after
  }
  rows
}

///|
/// The rows for `sample` by `tokenizer`'s indentation rules, each line asked
/// about with the sample's own lines above it.
fn rule_rows(tokenizer : @syntax.Tokenizer, sample : String) -> Array[String] {
  let lines = @syntax.lines(sample)
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let mut current = 0
  let sink = @syntax.TokenSink::new(Abort, next_line=n => lines.get(current + n))
  let above : Array[@syntax.Above] = []
  let mut lexical = tokenizer.initial
  let rows = []
  let ask = (target : StringView) => {
    let mut k = above.length()
    let nearest_first = Iter(() => {
      guard k > 0 else { return None }
      k -= 1
      Some(above[k])
    })
    guard tokenizer.indent(target, lexical, nearest_first, config)
      is Some(answer) else {
      abort("no rules")
    }
    indent_answer(answer)
  }
  for i, line in lines {
    current = i
    let actual = if is_blank(line) { "-" } else { ask(line) }
    rows.push("\{ask("")}/\{actual}")
    above.push({ text: line, from: 0, before: lexical, })
    lexical = tokenizer.tokenize_line(line, lexical, sink)
    sink.clear()
  }
  rows
}

///|
/// The lines where native and CodeMirror 5 answers differ.
fn compare_indentation(
  fixture : Cm5Indentation,
  rows : Array[String],
  sample : String,
) -> String {
  let lines = @syntax.lines(sample)
  let out = StringBuilder()
  let mut agree = 0
  let mut total = 0
  for i, row in fixture.rows {
    let (cm5_empty, cm5_actual) = row.split("/").collect() |> pair
    let (empty, actual) = rows[i].split("/").collect() |> pair
    total += 2
    if cm5_empty == empty {
      agree += 1
    }
    if cm5_actual == actual {
      agree += 1
    }
    if row != rows[i] {
      out.write_string(
        "\{i + 1}: cm5 \{row}, native \{rows[i]} | \{lines[i]}\n",
      )
    }
  }
  "\{fixture.language}: \{agree} of \{total} answers agree\n\{out}"
}

///|
fn pair(parts : Array[StringView]) -> (StringView, StringView) {
  (parts[0], parts[1])
}

///|
/// Compare `language` and write `__snapshot__/indent-compare-<name>.txt`.
fn check_indentation(it : @test.Test, language : String) -> Unit raise {
  guard cm5_indentation.search_by(f => f.language == language) is Some(i) else {
    fail("no fixture for \{language}")
  }
  guard @languages.tokenizer(language) is Some(tokenizer) else {
    fail("no tokenizer for \{language}")
  }
  let (_, sample) = @corpus.all_cases[i]
  let (rows, kind) = match (tokenizer.indentation(), tokenizer.indent_rules()) {
    (Some(indentation), _) =>
      (native_rows(tokenizer, indentation, sample), "compare")
    (None, Some(_)) => (rule_rows(tokenizer, sample), "rules")
    (None, None) => fail("no native indentation for \{language}")
  }
  it.write(compare_indentation(cm5_indentation[i], rows, sample))
  it.snapshot(filename="indent-\{kind}-\{snapshot_name(language)}.txt")
}

///|
test "every native indenter is compared" {
  let compared = []
  for fixture in cm5_indentation {
    if @languages.tokenizer(fixture.language) is Some(tokenizer) &&
      (
        tokenizer.indentation() is Some(_) ||
        tokenizer.indent_rules() is Some(_)
      ) {
      compared.push(fixture.language)
    }
  }
  assert_eq(compared, [
    "objective-c++", "clike", "cpp", "csharp", "java", "kotlin", "scala", "dart",
    "glsl", "nesc", "objective-c", "squirrel", "ceylon", "css", "scss", "less", "go",
    "javascript", "typescript", "json", "jsonld", "moonbit", "rust",
  ])
}

///|
test "indent-compare/css" (it : @test.Test) {
  check_indentation(it, "css")
}

///|
test "indent-compare/scss" (it : @test.Test) {
  check_indentation(it, "scss")
}

///|
test "indent-compare/less" (it : @test.Test) {
  check_indentation(it, "less")
}

///|
test "indent-compare/clike" (it : @test.Test) {
  check_indentation(it, "clike")
}

///|
test "indent-compare/cpp" (it : @test.Test) {
  check_indentation(it, "cpp")
}

///|
test "indent-compare/java" (it : @test.Test) {
  check_indentation(it, "java")
}

///|
test "indent-compare/csharp" (it : @test.Test) {
  check_indentation(it, "csharp")
}

///|
test "indent-compare/kotlin" (it : @test.Test) {
  check_indentation(it, "kotlin")
}

///|
test "indent-compare/scala" (it : @test.Test) {
  check_indentation(it, "scala")
}

///|
test "indent-compare/objective-c" (it : @test.Test) {
  check_indentation(it, "objective-c")
}

///|
test "indent-compare/objective-c++" (it : @test.Test) {
  check_indentation(it, "objective-c++")
}

///|
test "indent-compare/dart" (it : @test.Test) {
  check_indentation(it, "dart")
}

///|
test "indent-compare/glsl" (it : @test.Test) {
  check_indentation(it, "glsl")
}

///|
test "indent-compare/nesc" (it : @test.Test) {
  check_indentation(it, "nesc")
}

///|
test "indent-compare/squirrel" (it : @test.Test) {
  check_indentation(it, "squirrel")
}

///|
test "indent-compare/ceylon" (it : @test.Test) {
  check_indentation(it, "ceylon")
}

///|
test "indent-compare/go" (it : @test.Test) {
  check_indentation(it, "go")
}

///|
test "indent-compare/rust" (it : @test.Test) {
  check_indentation(it, "rust")
}

///|
test "indent-compare/moonbit" (it : @test.Test) {
  check_indentation(it, "moonbit")
}

///|
/// `sample` with every line re-indented by the native answer, in order, as
/// `indentAuto` over the whole document does: each line is indented
/// before the next one is asked about. A line answered with anything but a
/// column keeps its whitespace.
fn reindent(
  tokenizer : @syntax.Tokenizer,
  indentation : @syntax.Indentation,
  sample : String,
) -> String {
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let sink = @syntax.TokenSink::new(Abort)
  let mut lexical = tokenizer.initial
  let mut state = indentation.initial(config)
  let out = []
  for line in @syntax.lines(sample) {
    let target = @syntax.Target::new(line)
    let text = if target.after.length() == 0 {
      ""
    } else if state.suggest(lexical, target, config) is Column(n) {
      " ".repeat(n) + target.after.to_string()
    } else {
      line.to_string()
    }
    let after = tokenizer.tokenize_line(text, lexical, sink)
    let facts = @syntax.LineFacts::new(
      text,
      sink.tokens(),
      tab_size=config.tab_size,
      embedded=sink.embedded(),
    )
    state = state.advance(lexical, facts, after, config)
    sink.clear()
    lexical = after
    out.push(text)
  }
  out.join("\n")
}

///|
test "re-indenting a sample twice changes nothing the second time" {
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  for i, fixture in cm5_indentation {
    guard @languages.tokenizer(fixture.language) is Some(tokenizer) else {
      continue
    }
    let (_, sample) = @corpus.all_cases[i]
    if tokenizer.indentation() is Some(indentation) {
      let once = reindent(tokenizer, indentation, sample)
      assert_eq(
        reindent(tokenizer, indentation, once),
        once,
        msg=fixture.language,
      )
    } else if tokenizer.indent_rules() is Some(_) {
      let once = tokenizer.reindent(sample, config)
      assert_eq(tokenizer.reindent(once, config), once, msg=fixture.language)
    }
  }
}

///|
test "indent-rules/javascript" (it : @test.Test) {
  check_indentation(it, "javascript")
}

///|
test "indent-rules/typescript" (it : @test.Test) {
  check_indentation(it, "typescript")
}

///|
test "indent-rules/json" (it : @test.Test) {
  check_indentation(it, "json")
}

///|
test "indent-rules/jsonld" (it : @test.Test) {
  check_indentation(it, "jsonld")
}
