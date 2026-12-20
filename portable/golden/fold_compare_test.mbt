// The whole-document fold pass (`@fold.collect`) against CodeMirror 5's fold
// gutter, on the golden samples. `__snapshot__/fold-compare.txt` lists, for
// each language with fold rules, the lines where the two differ; the README
// of `syntax/fold` explains each kind of difference.
//
// On each line, CodeMirror 5's gutter folds what `auto` finds at the line's
// start (`fold_cm5_data_test.mbt`); the fold pass may find several ranges
// starting there, of which runs of line comments and regions, which
// CodeMirror 5 does not fold, are left out. The two agree on a line when both find nothing, or when
// the gutter's range is one of the pass's.

///|
/// CodeMirror 5's gutter range on each line of `fixture`'s sample: `None`
/// for nothing, `Some(None)` where upstream used a helper the port does not
/// have (XML's), else the range, as `from-to`.
fn cm5_gutter(fixture : Cm5Folds, lines : Int32) -> Array[String??] raise {
  let mode_at = Map([])
  for row in fixture.mode_at {
    let (at, index) = split_first(row)
    mode_at[at] = @string.parse_int(index)
  }
  Array::makei(lines, line => {
    let pos = @fold.Pos::new(line, 0)
    if fixture.source is Port {
      return recorded(fixture, "auto", pos).map(r => Some(r))
    }
    let mode = fixture.modes[mode_at
      .get(key(pos))
      .unwrap_or(fixture.common_mode)]
    for h in mode.helpers {
      guard @cm5.finder_named(h) is Some(_) else { return Some(None) }
      match recorded(fixture, h, pos) {
        Some(r) => return Some(Some(r))
        None => ()
      }
    }
    None
  })
}

///|
/// The lines where the fold pass and CodeMirror 5's gutter differ.
fn compare_folds(
  fixture : Cm5Folds,
  sample : String,
  folds : @fold.Folds,
) -> String raise {
  let lines = @syntax.lines(sample)
  let gutter = cm5_gutter(fixture, lines.length())
  let out = StringBuilder()
  let mut agree = 0
  let mut compared = 0
  let mut inline = 0
  for line, text in lines {
    let native = folds.ranges
      .filter(r => r.from.line == line && !(r.kind is (LineComments | Region)))
      .map(r => "\{key(r.from)}-\{key(r.to)}")
    let cm5 = match gutter[line] {
      Some(None) => continue
      Some(Some(r)) => Some(r)
      None => None
    }
    // CodeMirror 5 also folds within a line (a one-line `/* */` comment);
    // the fold pass only gives ranges that span lines.
    if cm5 is Some(r) && within_line(r) && native.is_empty() {
      inline += 1
      continue
    }
    compared += 1
    let same = match cm5 {
      None => native.is_empty()
      Some(r) => native.contains(r)
    }
    if same {
      agree += 1
    } else {
      let cm5 = cm5.unwrap_or("-")
      let native = if native.is_empty() { "-" } else { native.join(" ") }
      out.write_string("\{line + 1}: cm5 \{cm5}, native \{native} | \{text}\n")
    }
  }
  let inline = if inline > 0 {
    "; CodeMirror 5's folds within a line, left out: \{inline}"
  } else {
    ""
  }
  "\{fixture.language}: \{agree} of \{compared} lines agree\{inline}\n\{out}"
}

///|
/// Whether a range, `line:ch-line:ch`, starts and ends on one line.
fn within_line(range : String) -> Bool {
  let (from, to) = split_at(range, '-')
  let (from, _) = split_at(from, ':')
  let (to, _) = split_at(to, ':')
  from == to
}

///|
fn split_at(text : String, sep : Char) -> (String, String) {
  match text.find(sep.to_string()) {
    Some(i) => (text[:i].to_owned(), text[i + 1:].to_owned())
    None => (text, "")
  }
}

///|
/// The golden languages with fold rules, all compared.
let folded_languages : Array[String] = [
  "objective-c++", "asn1", "clike", "cpp", "csharp", "java", "kotlin", "scala", "dart",
  "glsl", "nesc", "objective-c", "squirrel", "ceylon", "clojure", "coffeescript",
  "commonlisp", "css", "scss", "less", "d", "fcl", "gfm", "go", "groovy", "javascript",
  "typescript", "json", "jsonld", "jsx", "tsx", "livescript", "markdown", "moonbit",
  "powershell", "protobuf", "python", "ruby", "rust", "scheme", "shell", "sql", "mysql",
  "mariadb", "sqlite", "postgres", "mssql", "plsql", "hive", "cassandra", "gql",
  "greenplum", "sparksql", "esper", "trino", "swift", "ttcn-cfg", "ttcn", "yaml",
]

///|
test "every golden language with fold rules is compared" {
  let ruled = []
  for case in @corpus.all_cases {
    let (language, _) = case
    if @languages.tokenizer(language) is Some(t) && t.folding().length() > 0 {
      ruled.push(language)
    }
  }
  assert_eq(ruled, folded_languages)
}

///|
test "fold-compare" (it : @test.Test) {
  for language in folded_languages {
    guard cm5_folds.search_by(f => f.language == language) is Some(i) else {
      fail("no fixture for \{language}")
    }
    let (_, sample) = @corpus.all_cases[i]
    let tokenizer = @languages.tokenizer(language).unwrap()
    it.write(
      compare_folds(cm5_folds[i], sample, @fold.collect(tokenizer, sample)),
    )
    it.write("\n")
  }
  it.snapshot(filename="fold-compare.txt")
}

///|
test "a mode built from another keeps its rules: jsonc" {
  let jsonc = @languages.tokenizer("jsonc").unwrap()
  assert_eq(jsonc.folding(), @languages.tokenizer("jsonld").unwrap().folding())
  inspect(
    @fold.collect(jsonc, "{\n  /* a\n  b */\n  \"x\": [\n  ]\n}").ranges.length(),
    content="3",
  )
}
