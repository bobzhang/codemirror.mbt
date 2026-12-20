// A toy language for the indentation engine: `//` and multi-line `/* */`
// comments (the state says whether a line starts inside one), strings,
// words, punctuation, `=`, and `<<...>>`, whose inside another language
// tokenizes (every character punctuation), so its brackets must not count.

///|
fn toy() -> @syntax.Mode[Bool] {
  let inner = @syntax.Mode::new("inner", initial=(), tokenize_line=(
    line,
    _,
    sink,
  ) => {
    for i in 0..<line.length() {
      if line[i] != ' ' {
        sink.push(i, i + 1, @syntax.Tag::new(Punctuation))
      }
    }
  }).tokenizer()
  @syntax.Mode::new("toy", initial=false, tokenize_line=(line, comment, sink) => {
    let n = line.length()
    let mut at = 0
    let mut comment = comment
    while at < n {
      if comment {
        let start = at
        while at < n && !(line[at] == '*' && line.get(at + 1) == Some('/')) {
          at += 1
        }
        if at < n {
          at += 2
          comment = false
        }
        sink.push(start, at, @syntax.Tag::new(Comment))
        continue
      }
      let c = line[at]
      match c {
        ' ' | '\t' => at += 1
        '/' if line.get(at + 1) == Some('/') => {
          sink.push(at, n, @syntax.Tag::new(Comment))
          at = n
        }
        '/' if line.get(at + 1) == Some('*') => {
          comment = true
          sink.push(at, at + 2, @syntax.Tag::new(Comment))
          at += 2
        }
        '"' => {
          let start = at
          at += 1
          while at < n && line[at] != '"' {
            at += 1
          }
          at = if at < n { at + 1 } else { n }
          sink.push(start, at, @syntax.Tag::new(String))
        }
        '<' if line.get(at + 1) == Some('<') => {
          sink.push(at, at + 2, @syntax.Tag::new(Meta))
          let start = at + 2
          let mut end = start
          while end < n && !(line[end] == '>' && line.get(end + 1) == Some('>')) {
            end += 1
          }
          let _ = sink.embed(start, inner, line[start:end], inner.initial)
          at = end
          if at < n {
            sink.push(at, at + 2, @syntax.Tag::new(Meta))
            at += 2
          }
        }
        'a'..<='z' | 'A'..<='Z' | '_' => {
          let start = at
          while at < n &&
                line[at] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') {
            at += 1
          }
          let tag = match line[start:at] {
            "if"
            | "else"
            | "case"
            | "switch"
            | "const"
            | "let"
            | "function"
            | "then"
            | "end" => @syntax.Tag::new(Keyword)
            _ => @syntax.Tag::new(Variable)
          }
          sink.push(start, at, tag)
        }
        '0'..<='9' => {
          let start = at
          while at < n && line[at] is ('0'..<='9') {
            at += 1
          }
          sink.push(start, at, @syntax.Tag::new(Number))
        }
        '=' => {
          sink.push(at, at + 1, @syntax.Tag::new(Operator))
          at += 1
        }
        _ => {
          sink.push(at, at + 1, @syntax.Tag::new(Punctuation))
          at += 1
        }
      }
    }
    comment
  })
}

///|
fn answer(indent : @syntax.Indent) -> String {
  match indent {
    Column(n) => n.to_string()
    Default => "D"
    Keep => "K"
    Pass => "P"
  }
}

///|
/// Ask `rules` about each line of `text` as an editor would, with the lines
/// above it, and show each line's answer before it.
fn run_rules(
  rules : @syntax.IndentRules[Bool],
  text : String,
  config~ : @syntax.IndentConfig = @syntax.IndentConfig::new(),
) -> String {
  let tokenizer = toy().with_indent_rules(rules).tokenizer()
  let sink = @syntax.TokenSink::new(Abort)
  let out = StringBuilder()
  let above : Array[@syntax.Above] = []
  let mut lexical = tokenizer.initial
  for line in text.split("\n") {
    let mut k = above.length()
    let nearest_first = Iter(() => {
      guard k > 0 else { return None }
      k -= 1
      Some(above[k])
    })
    let indent = tokenizer.indent(line, lexical, nearest_first, config).unwrap()
    out.write_string("\{answer(indent)}|\{line}\n")
    above.push({ text: line.to_owned(), from: 0, before: lexical, })
    lexical = tokenizer.tokenize_line(line, lexical, sink)
    sink.clear()
  }
  out.to_string()
}

///|
test "rules: one unit inside brackets, closers back at the opener's line" {
  inspect(
    run_rules(@syntax.IndentRules::new(), "f(a, {\nb\n}, [\nc\n])\nd"),
    content=(
      #|0|f(a, {
      #|2|b
      #|0|}, [
      #|2|c
      #|0|])
      #|0|d
      #|
    ),
  )
}

///|
test "rules: strings, comments and embedded text do not count" {
  inspect(
    run_rules(
      @syntax.IndentRules::new(),
      (
        #|s = "(" // [
        #|/* {
        #|( */ t
        #|u = <<( [ {>> v
        #|w
      ),
    ),
    content=(
      #|0|s = "(" // [
      #|0|/* {
      #|0|( */ t
      #|0|u = <<( [ {>> v
      #|0|w
      #|
    ),
  )
}

///|
test "rules: leading whitespace is JavaScript's, as CodeMirror's /^\\s*/" {
  inspect(
    @syntax.Target::new("\u{A0}\u{3000}} x").after,
    content=(
      #|} x
    ),
  )
  let facts = @syntax.LineFacts::new("\u{A0} x", [])
  inspect(
    (facts.indent, facts.blank),
    content=(
      #|(2, false)
    ),
  )
  inspect(
    @syntax.LineFacts::new("\u{2003}", []).blank,
    content=(
      #|true
    ),
  )
  inspect(
    run_rules(@syntax.IndentRules::new(), "{\nx\n\u{A0}}"),
    content=(
      #|0|{
      #|2|x
      #|0| }
      #|
    ),
  )
}

///|
test "panic: brackets outside the Basic Multilingual Plane" {
  let _ : @syntax.IndentRules[Bool] = @syntax.IndentRules::new(brackets="🌟)")
}

///|
test "line facts: clipping embedded ranges out of tokens" {
  let tokens : Array[@syntax.Token] = [
    { start: 0, end: 10, tag: @syntax.Tag::new(Punctuation), },
    { start: 10, end: 12, tag: @syntax.Tag::new(Comment), },
  ]
  let text = "0123456789ab"
  fn show(embedded : Array[(Int32, Int32)]) -> String {
    @syntax.LineFacts::new(text, tokens[:], embedded=embedded[:]).tokens
    .iter()
    .map(t => "\{t.start}-\{t.end} \{t.tag}")
    .collect()
    .join(", ")
  }

  inspect(
    show([]),
    content=(
      #|0-10 punctuation, 10-12 comment
    ),
  )
  // Inside one token, across two, unsorted and overlapping, empty.
  inspect(
    show([(2, 4)]),
    content=(
      #|0-2 punctuation, 4-10 punctuation, 10-12 comment
    ),
  )
  inspect(
    show([(8, 11)]),
    content=(
      #|0-8 punctuation, 11-12 comment
    ),
  )
  inspect(
    show([(6, 9), (1, 3), (2, 4), (5, 5)]),
    content=(
      #|0-1 punctuation, 4-6 punctuation, 9-10 punctuation, 10-12 comment
    ),
  )
  inspect(show([(0, 12)]), content="")
}

///|
test "line facts: indentation, columns with tabs, blank lines" {
  let facts = @syntax.LineFacts::new("\t  a\tb", [], tab_size=4)
  inspect(
    (facts.indent, facts.column(3), facts.column(5), facts.blank),
    content=(
      #|(6, 6, 8, false)
    ),
  )
  inspect(
    @syntax.LineFacts::new(" \t ", []).blank,
    content=(
      #|true
    ),
  )
  // A surrogate pair is one column.
  inspect(
    @syntax.LineFacts::new("🌟x", []).column(3),
    content=(
      #|3
    ),
  )
  inspect(
    @syntax.Target::new("  \t} else").after,
    content=(
      #|} else
    ),
  )
}

///|
test "the sink records embedded ranges, outermost only" {
  let leaf = @syntax.Mode::new("leaf", initial=(), tokenize_line=(line, _, sink) => {
    if line.length() > 0 {
      sink.push(0, line.length(), @syntax.Tag::new(String))
    }
  }).tokenizer()
  // A middle language that embeds the leaf in its own second half.
  let middle = @syntax.Mode::new("middle", initial=(), tokenize_line=(
    line,
    _,
    sink,
  ) => {
    let half = line.length() / 2
    let _ = sink.embed(half, leaf, line[half:], leaf.initial)
  }).tokenizer()
  let sink = @syntax.TokenSink::new(Abort)
  let line = "abcdefghij"
  sink.push(0, 2, @syntax.Tag::new(Keyword))
  let _ = sink.embed(2, middle, line[2:8], middle.initial)
  let _ = sink.embed(9, leaf, line[9:], leaf.initial)
  inspect(
    sink.embedded(),
    content=(
      #|[(2, 8), (9, 10)]
    ),
  )
  inspect(
    @syntax.render(line, [sink.tokens().to_owned()]),
    content=(
      #|1|[keyword ab]cde[string fgh]i[string j]
      #|
    ),
  )
  let _ = sink.take()
  inspect(
    sink.embedded(),
    content=(
      #|[]
    ),
  )
  let _ = sink.embed(0, leaf, line[0:1], leaf.initial)
  sink.clear()
  inspect(
    sink.embedded(),
    content=(
      #|[]
    ),
  )
}

///|
test "the sink records every embed call: nested, empty, in line offsets" {
  let leaf = @syntax.Mode::new("leaf", initial=(), tokenize_line=(_, _, _) => ()).tokenizer()
  let middle = @syntax.Mode::new("middle", initial=(), tokenize_line=(
    line,
    _,
    sink,
  ) => {
    let half = line.length() / 2
    let _ = sink.embed(half, leaf, line[half:], leaf.initial)
  }).tokenizer()
  let sink = @syntax.TokenSink::new(Abort, embeddings=true)
  let line = "abcdefghij"
  let _ = sink.embed(2, middle, line[2:8], middle.initial)
  let _ = sink.embed(10, leaf, line[10:], leaf.initial)
  let calls = sink
    .embeddings()
    .map(e => "\{e.tokenizer.name} \{e.start}-\{e.end} depth \{e.depth}")
  inspect(
    calls,
    content=(
      #|[middle 2-8 depth 0, leaf 5-8 depth 1, leaf 10-10 depth 0]
    ),
  )
  // The empty call is no embedded range.
  inspect(sink.embedded(), content="[(2, 8)]")
  sink.clear()
  inspect(sink.embeddings().length(), content="0")
}

///|
test "electric: characters anywhere, words and patterns before the cursor" {
  let chars = @syntax.Electric::new(chars="{}):")
  inspect(
    chars.chars(),
    content=(
      #|{}):
    ),
  )
  inspect(
    ["x", "a)", "ab", "{}"].map(s => chars.triggered_by(s)),
    content=(
      #|[false, true, false, true]
    ),
  )
  inspect(chars.regexp_source(), content="None")
  let electric = @syntax.Electric::new(words=["}", "else", "end"], patterns=[
    ("^\\s*case [0-9]+:$", case_label),
  ])
  inspect(electric.chars(), content="")
  inspect(
    [
      "}", "  }", "\t else", "else ", "elsewhere", "  case 1:", "case 1", " end",
      "",
    ].map(s => electric.matches(s)),
    content=(
      #|[true, true, true, false, false, true, false, true, false]
    ),
  )
  inspect(
    electric.regexp_source(),
    content=(
      #|Some((?:^\s*(?:\}|else|end)$)|(?:^\s*case [0-9]+:$))
    ),
  )
  inspect(
    @syntax.Electric::none().regexp_source(),
    content=(
      #|None
    ),
  )
  inspect(
    @syntax.Electric::new(words=["(.)", "a|b"]).regexp_source(),
    content=(
      #|Some(^\s*(?:\(\.\)|a\|b)$)
    ),
  )
  // A config with a tab size and unit.
  let config = @syntax.IndentConfig::new(unit=4, tab_size=8, base=2)
  inspect(
    (config.unit, config.tab_size, config.base),
    content=(
      #|(4, 8, 2)
    ),
  )
}

///|
test "panic: electric characters with electric words" {
  ignore(@syntax.Electric::new(chars="}", words=["else"]))
}

///|
test "panic: an electric word starting with whitespace" {
  let _ = @syntax.Electric::new(words=[" else"])
}

///|
test "panic: an electric pattern with a backreference" {
  let _ = @syntax.Electric::new(patterns=[("^(a)\\1$", _ => false)])
}

///|
test "line facts: code after an offset, past comments and embedded text" {
  let text = "bar( xyz /* c */ w"
  let tokens : Array[@syntax.Token] = [
    { start: 0, end: 3, tag: @syntax.Tag::new(Variable), },
    { start: 3, end: 4, tag: @syntax.Tag::new(Punctuation), },
    { start: 9, end: 16, tag: @syntax.Tag::new(Comment), },
    { start: 17, end: 18, tag: @syntax.Tag::new(Variable), },
  ]
  let embedded = @syntax.LineFacts::new(text, tokens[:], embedded=[(5, 8)])
  // From the opener: embedded text, a comment, then `w`.
  inspect(
    embedded.code_from(4),
    content=(
      #|true
    ),
  )
  inspect(
    @syntax.LineFacts::new(text[:16], tokens[:3], embedded=[(5, 8)]).code_from(
      4,
    ),
    content=(
      #|false
    ),
  )
  // Without the embedded range, `xyz` is a gap of the host's own text.
  inspect(
    @syntax.LineFacts::new(text[:16], tokens[:3]).code_from(4),
    content=(
      #|true
    ),
  )
}

///|
/// JavaScript's `\s`.
fn js_space(c : UInt16) -> Bool {
  c is ('\t' | '\n' | '\u{0B}' | '\u{0C}' | '\r' | ' ' | '\u{A0}' | '\u{1680}') ||
  c is ('\u{2000}'..<='\u{200A}') ||
  c
  is ('\u{2028}'
  | '\u{2029}'
  | '\u{202F}'
  | '\u{205F}'
  | '\u{3000}'
  | '\u{FEFF}')
}

///|
/// The predicate of `^\s*case [0-9]+:$`, for the electric tests.
fn case_label(before : StringView) -> Bool {
  let mut i = 0
  while i < before.length() && js_space(before[i]) {
    i += 1
  }
  let text = before[i:]
  guard text.has_prefix("case ") && text.has_suffix(":") else { return false }
  let digits = text[5:text.length() - 1]
  digits.length() > 0 && digits.iter().all(c => c is ('0'..<='9'))
}

///|
test "electric: escaped backslashes and classes are not backreferences" {
  let _ = @syntax.Electric::new(patterns=[("^\\\\1$", _ => false)])
  let _ = @syntax.Electric::new(patterns=[("^[\\1]$", _ => false)])
  let _ = @syntax.Electric::new(patterns=[("^\\\\\\\\k$", _ => false)])
}

///|
test "panic: a named backreference" {
  let _ = @syntax.Electric::new(patterns=[("^(?<a>x)\\k<a>$", _ => false)])
}
