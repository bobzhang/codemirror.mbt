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
/// Run `indenter` over `text` as an editor would, line by line, and show
/// each line's answer before it.
fn[I] run_indenter(
  indenter : @syntax.Indenter[Bool, I],
  text : String,
  config~ : @syntax.IndentConfig = @syntax.IndentConfig::new(),
) -> String {
  let mode = toy()
  let sink = @syntax.TokenSink::new(Abort)
  let out = StringBuilder()
  let mut state = (indenter.initial)(config)
  let mut lexical = mode.initial
  for line in text.split("\n") {
    let indent = (indenter.suggest)(
      state,
      lexical,
      @syntax.Target::new(line),
      config,
    )
    out.write_string("\{answer(indent)}|\{line}\n")
    let after = (mode.tokenize_line)(line, lexical, sink)
    let facts = @syntax.LineFacts::new(
      line,
      sink.tokens(),
      tab_size=config.tab_size,
      embedded=sink.embedded(),
    )
    state = (indenter.advance)(state, lexical, facts, after, config)
    lexical = after
    sink.clear()
  }
  out.to_string()
}

///|
test "brackets: one unit inside, closers back at the opener's line" {
  let rules = @syntax.BracketRules::new(align="([")
  inspect(
    run_indenter(
      rules.indenter(),
      (
        #|foo(
        #|a,
        #|b
        #|)
        #|x = [1,
        #|2]
        #|if (a) {
        #|b
        #|} else {
        #|c
        #|}
      ),
    ),
    content=(
      #|0|foo(
      #|2|a,
      #|2|b
      #|0|)
      #|0|x = [1,
      #|5|2]
      #|0|if (a) {
      #|2|b
      #|0|} else {
      #|2|c
      #|0|}
      #|
    ),
  )
}

///|
test "brackets: aligned contents and closer, as CodeMirror's foo(  x," {
  // Continuation at 4, after the opener; `)` at 3, under it.
  let rules = @syntax.BracketRules::new(align="(")
  inspect(
    run_indenter(
      rules.indenter(),
      (
        #|foo(  x,
        #|y
        #|)
        #|z
      ),
    ),
    content=(
      #|0|foo(  x,
      #|4|y
      #|3|)
      #|0|z
      #|
    ),
  )
}

///|
test "brackets: a comment after an opener does not align" {
  let rules = @syntax.BracketRules::new(align="(")
  inspect(
    run_indenter(
      rules.indenter(),
      (
        #|foo( // why
        #|a
        #|)
      ),
    ),
    content=(
      #|0|foo( // why
      #|2|a
      #|0|)
      #|
    ),
  )
}

///|
test "brackets: several leading closers, unmatched closers" {
  let rules = @syntax.BracketRules::new()
  inspect(
    run_indenter(
      rules.indenter(),
      (
        #|f({
        #|  a
        #|  [b,
        #|    c
        #|})
        #|) ]
        #|done
      ),
    ),
    content=(
      #|0|f({
      #|2|  a
      #|2|  [b,
      #|4|    c
      #|0|})
      #|0|) ]
      #|0|done
      #|
    ),
  )
}

///|
test "brackets: strings, comments and embedded text do not count" {
  let rules = @syntax.BracketRules::new()
  inspect(
    run_indenter(
      rules.indenter(),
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
test "continuation: C's unterminated declaration indents the next line" {
  // CodeMirror's C sample ends `2/-` after `int b` without `;`.
  let continues = (facts : @syntax.LineFacts) => {
    let text = facts.text
    let mut i = text.length() - 1
    while i >= 0 && text[i] is (' ' | '\t') {
      i -= 1
    }
    i >= 0 && !(text[i] is (';' | '{' | '}'))
  }
  let rules = @syntax.BracketRules::new(continues~)
  inspect(
    run_indenter(
      rules.indenter(),
      (
        #|int a = 1;
        #|int b
        #|= 2;
        #|{
        #|c
        #|}
      ),
    ),
    content=(
      #|0|int a = 1;
      #|0|int b
      #|2|= 2;
      #|0|{
      #|2|c
      #|0|}
      #|
    ),
  )
}

///|
test "outdent words: Go's case at the body's column, or one unit less" {
  // Go's frozen case rows are 6/6: no outdent. C-like takes a unit off.
  let source =
    #|switch x {
    #|case 1:
    #|y
    #|}
  inspect(
    run_indenter(@syntax.BracketRules::new().indenter(), source),
    content=(
      #|0|switch x {
      #|2|case 1:
      #|2|y
      #|0|}
      #|
    ),
  )
  inspect(
    run_indenter(
      @syntax.BracketRules::new(outdent=["case"]).indenter(),
      source,
      config=@syntax.IndentConfig::new(unit=4),
    ),
    content=(
      #|0|switch x {
      #|0|case 1:
      #|4|y
      #|0|}
      #|
    ),
  )
}

///|
/// A custom indenter's frames: braces, and a declaration whose value
/// continues on the next line, aligned with the declared name, as
/// JavaScript's `vardef`: `const x =` continues at 6, `let x =` at 4.
#derive(Eq, Hash, Debug)
priv enum Kind {
  Brace
  VarDef
}

///|
fn vardef() -> @syntax.Indenter[Bool, @syntax.Frames[Kind]] {
  @syntax.Indenter::new(
    initial=_ => @syntax.Frames::empty(),
    advance=(frames, _, facts, _, _) => {
      if facts.blank {
        return frames
      }
      let mut frames = match frames.top() {
        Some({ kind: VarDef, .. }) => frames.pop()
        _ => frames
      }
      for unit in facts.structural() {
        match unit.1 {
          '{' =>
            frames = frames.push(
              @syntax.Frame::new(
                Brace,
                base=facts.indent,
                column=facts.column(unit.0),
                aligned=false,
              ),
            )
          '}' => frames = frames.pop_to(kind => kind == Brace)
          _ => ()
        }
      }
      let words = facts.tokens.filter(t => t.tag.token_type() == Keyword)
      let ends_with_equals = facts.text.trim_end().has_suffix("=")
      if words.length() > 0 &&
        facts.text[words[0].start:words[0].end] is ("const" | "let") &&
        ends_with_equals {
        // The name is the token after the keyword.
        let name = facts.tokens.iter().find_first(t => t.start > words[0].end)
        let column = facts.column(name.map(t => t.start).unwrap_or(0))
        frames = frames.push(
          @syntax.Frame::new(VarDef, base=facts.indent, column~, aligned=true),
        )
      }
      frames
    },
    suggest=(frames, _, target, config) => {
      match frames.top() {
        None => Column(config.base)
        Some({ kind: VarDef, column, .. }) => Column(column)
        Some(frame) =>
          if target.after.has_prefix("}") {
            Column(frame.base)
          } else {
            Column(frame.base + config.unit)
          }
      }
    },
  )
}

///|
test "a custom indenter: JavaScript's vardef alignment" {
  inspect(
    run_indenter(
      vardef(),
      (
        #|const x =
        #|1
        #|let y =
        #|2
        #|{
        #|const z =
        #|3
        #|}
      ),
    ),
    content=(
      #|0|const x =
      #|6|1
      #|0|let y =
      #|4|2
      #|0|{
      #|2|const z =
      #|6|3
      #|0|}
      #|
    ),
  )
}

///|
test "the lexical state decides inside comments: Pass or a column" {
  // C answers CodeMirror's Pass inside a block comment; SCSS answers the
  // enclosing block's column (its frozen row 12 is `2/2`).
  let rules = @syntax.BracketRules::new()
  let inner = rules.indenter()
  fn with_comment(in_comment : Bool) -> @syntax.Indenter[Bool, _] {
    @syntax.Indenter::new(initial=inner.initial, advance=inner.advance, suggest=(
      state,
      comment,
      target,
      config,
    ) => {
      if comment && in_comment {
        Pass
      } else {
        (inner.suggest)(state, comment, target, config)
      }
    })
  }
  let source =
    #|a {
    #|/* note
    #|more */
    #|}
  inspect(
    run_indenter(with_comment(true), source),
    content=(
      #|0|a {
      #|2|/* note
      #|P|more */
      #|0|}
      #|
    ),
  )
  inspect(
    run_indenter(with_comment(false), source),
    content=(
      #|0|a {
      #|2|/* note
      #|2|more */
      #|0|}
      #|
    ),
  )
}

///|
/// Lua counts depth: a `function` or `then` opens a level, `end` closes
/// one, and a line's column is its depth in units.
fn depth() -> @syntax.Indenter[Bool, @syntax.Frames[Unit]] {
  @syntax.Indenter::new(
    initial=_ => @syntax.Frames::empty(),
    advance=(frames, _, facts, _, _) => {
      let mut frames = frames
      for token in facts.tokens {
        guard token.tag.token_type() == Keyword else { continue }
        match facts.text[token.start:token.end] {
          "function" | "then" =>
            frames = frames.push(
              @syntax.Frame::new(
                (),
                base=facts.indent,
                column=facts.column(token.start),
                aligned=false,
              ),
            )
          "end" => frames = frames.pop()
          _ => ()
        }
      }
      frames
    },
    suggest=(frames, _, target, config) => {
      let depth = frames.depth() -
        (if target.after.has_prefix("end") { 1 } else { 0 })
      Column(config.base + depth * config.unit)
    },
  )
}

///|
test "a custom indenter: Lua's depth" {
  // Lua's frozen rows 9 and 10 are 4/2 and 6/4: depth, not brackets.
  inspect(
    run_indenter(
      depth(),
      (
        #|function f()
        #|if a then
        #|if b then
        #|c()
        #|end
        #|end
        #|end
      ),
    ),
    content=(
      #|0|function f()
      #|2|if a then
      #|4|if b then
      #|6|c()
      #|4|end
      #|2|end
      #|0|end
      #|
    ),
  )
}

///|
test "frames: rebuilt equal stacks are equal, hash equally, and find each other" {
  fn build(n : Int32) -> @syntax.Frames[Char] {
    let mut frames = @syntax.Frames::empty()
    for i in 0..<n {
      frames = frames.push(
        @syntax.Frame::new(
          if i % 2 == 0 {
            ')'
          } else {
            '}'
          },
          base=i,
          column=i * 2,
          aligned=i % 3 == 0,
        ),
      )
    }
    frames
  }

  for n in [0, 1, 2, 10, 10000] {
    let a = build(n)
    let b = build(n)
    assert_false(physical_equal(a, b) && n > 0)
    assert_eq(a, b)
    assert_eq(Hash::hash(a), Hash::hash(b))
    let map : Map[@syntax.Frames[Char], Int32] = {}
    map[a] = n
    assert_eq(map.get(b), Some(n))
    assert_eq(b.depth(), n)
  }
  // Equal depth, different at the bottom only.
  let a = build(10000)
  let mut b = @syntax.Frames::empty().push(
    @syntax.Frame::new(')', base=-1, column=0, aligned=false),
  )
  for i in 1..<10000 {
    b = b.push(
      @syntax.Frame::new(
        if i % 2 == 0 {
          ')'
        } else {
          '}'
        },
        base=i,
        column=i * 2,
        aligned=i % 3 == 0,
      ),
    )
  }
  assert_eq(a.depth(), b.depth())
  assert_not_eq(a, b)
  // A frame differs in one field.
  let c = build(2).push(@syntax.Frame::new('}', base=0, column=0, aligned=true))
  let d = build(2).push(
    @syntax.Frame::new('}', base=0, column=0, aligned=false),
  )
  assert_not_eq(c, d)
}

///|
test "frames: pops share, unmatched closers change nothing" {
  let base = @syntax.Frames::empty().push(
    @syntax.Frame::new('}', base=0, column=0, aligned=false),
  )
  let above = base.push(@syntax.Frame::new(')', base=2, column=5, aligned=true))
  assert_true(physical_equal(above.pop(), base))
  assert_true(physical_equal(above.pop_to(k => k == '}'), base.pop()))
  assert_true(physical_equal(above.pop_to(k => k == ']'), above))
  assert_true(
    physical_equal(@syntax.Frames::empty().pop(), @syntax.Frames::empty()),
  )
  inspect(
    above.iter().map(f => f.kind).collect(),
    content=(
      #|[), }]
    ),
  )
}

///|
test "brackets: a line that changes nothing keeps its state physically" {
  let rules = @syntax.BracketRules::new()
  let indenter = rules.indenter()
  let config = @syntax.IndentConfig::new()
  let mode = toy()
  let sink = @syntax.TokenSink::new(Abort)
  fn step(state, line : String) {
    let after = (mode.tokenize_line)(line, false, sink)
    let facts = @syntax.LineFacts::new(line, sink.tokens())
    sink.clear()
    (indenter.advance)(state, false, facts, after, config)
  }

  let open = step((indenter.initial)(config), "a {")
  assert_true(physical_equal(step(open, "b = c"), open))
  assert_true(physical_equal(step(open, ""), open))
  assert_true(physical_equal(step(open, "d // }"), open))
  assert_false(physical_equal(step(open, "}"), open))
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
test "brackets: comments and embedded text after an opener" {
  // A comment then code aligns, as CodeMirror's `foo( /* why */ x,` (4, `)`
  // at 3). `<<` and `>>` are the host's own tokens, so `bar( <<x>>` aligns
  // too; text that only an embedded language wrote does not count (below).
  let rules = @syntax.BracketRules::new(align="(")
  inspect(
    run_indenter(
      rules.indenter(),
      (
        #|foo( /* why */ x,
        #|y
        #|)
        #|bar( <<x>>
        #|z
        #|)
      ),
    ),
    content=(
      #|0|foo( /* why */ x,
      #|4|y
      #|3|)
      #|0|bar( <<x>>
      #|4|z
      #|3|)
      #|
    ),
  )
}

///|
test "brackets: unmatched leading closers are passed over" {
  let rules = @syntax.BracketRules::new()
  inspect(
    run_indenter(rules.indenter(), "{\n] }\nx"),
    content=(
      #|0|{
      #|0|] }
      #|0|x
      #|
    ),
  )
}

///|
test "columns count UTF-16 units, as CodeMirror's countColumn" {
  // `🌟ab` is four units, so the tab reaches 8 and `(` is at 8.
  let rules = @syntax.BracketRules::new(align="(")
  inspect(
    run_indenter(rules.indenter(), "🌟ab\t(x,\ny\n)"),
    content=(
      #|0|🌟ab	(x,
      #|9|y
      #|8|)
      #|
    ),
  )
}

///|
test "leading whitespace is JavaScript's, as CodeMirror's /^\\s*/" {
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
  let rules = @syntax.BracketRules::new()
  inspect(
    run_indenter(rules.indenter(), "{\nx\n\u{A0}}"),
    content=(
      #|0|{
      #|2|x
      #|0| }
      #|
    ),
  )
}

///|
test "brackets: a long line of openers" {
  let rules = @syntax.BracketRules::new()
  let line = "(".repeat(20000)
  let indenter : @syntax.Indenter[Bool, _] = rules.indenter()
  let config = @syntax.IndentConfig::new()
  let state = (indenter.advance)(
    (indenter.initial)(config),
    false,
    @syntax.LineFacts::new(line, [
      { start: 0, end: 20000, tag: @syntax.Tag::new(Punctuation), },
    ]),
    false,
    config,
  )
  inspect(
    answer((indenter.suggest)(state, false, @syntax.Target::new(")"), config)),
    content=(
      #|0
    ),
  )
}

///|
test "panic: brackets outside the Basic Multilingual Plane" {
  let _ = @syntax.BracketRules::new(pairs="🌟)")
}

///|
test "panic: electric characters with electric words" {
  ignore(@syntax.Electric::new(chars="}", words=["else"]))
}

///|
test "brackets: closers alone, or with outdent words as words" {
  let plain = @syntax.BracketRules::new().indenter().electric
  assert_eq((plain.chars(), plain.regexp_source()), (")]}", None))
  let words = @syntax.BracketRules::new(outdent=["else"]).indenter().electric
  assert_eq(words.chars(), "")
  assert_eq(["  }", "else", "a}", "elsewhere"].map(s => words.matches(s)), [
    true, true, false, false,
  ])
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
test "brackets: runs of unmatched closers stay linear" {
  let rules = @syntax.BracketRules::new()
  let indenter : @syntax.Indenter[Bool, _] = rules.indenter()
  let config = @syntax.IndentConfig::new()
  let n = 8000
  let line = "(".repeat(n) + "]".repeat(n)
  let punctuation = @syntax.Tag::new(Punctuation)
  let state = (indenter.advance)(
    (indenter.initial)(config),
    false,
    @syntax.LineFacts::new(line, [{ start: 0, end: 2 * n, tag: punctuation, }]),
    false,
    config,
  )
  // Every `(` is still open; the `]` run closed nothing.
  let after = "]".repeat(n) + ")"
  inspect(
    answer((indenter.suggest)(state, false, @syntax.Target::new(after), config)),
    content=(
      #|0
    ),
  )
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

///|
test "brackets: unmatched closers between openers stay linear" {
  // `[]]` over a deep stack of `(`: each second `]` closes nothing.
  let rules = @syntax.BracketRules::new()
  let indenter : @syntax.Indenter[Bool, _] = rules.indenter()
  let config = @syntax.IndentConfig::new()
  let n = 8000
  let line = "(".repeat(n) + "[]]".repeat(n) + ")"
  let state = (indenter.advance)(
    (indenter.initial)(config),
    false,
    @syntax.LineFacts::new(line, [
      { start: 0, end: line.length(), tag: @syntax.Tag::new(Punctuation), },
    ]),
    false,
    config,
  )
  let after = "[]]".repeat(n) + ")"
  inspect(
    answer((indenter.suggest)(state, false, @syntax.Target::new(after), config)),
    content=(
      #|2
    ),
  )
}

///|
/// Run `indenter` as `run_indenter` does, but through a tokenizer built
/// from the toy mode with the indenter attached: the erased form.
fn[I] run_erased(
  indenter : @syntax.Indenter[Bool, I],
  text : String,
  config~ : @syntax.IndentConfig = @syntax.IndentConfig::new(),
) -> String {
  let tokenizer = toy().with_indenter(indenter).tokenizer()
  let indentation = tokenizer.indentation().unwrap()
  let sink = @syntax.TokenSink::new(Abort)
  let out = StringBuilder()
  let mut state = indentation.initial(config)
  let mut lexical = tokenizer.initial
  for line in text.split("\n") {
    let indent = state.suggest(lexical, @syntax.Target::new(line), config)
    out.write_string("\{answer(indent)}|\{line}\n")
    let after = tokenizer.tokenize_line(line, lexical, sink)
    let facts = @syntax.LineFacts::new(
      line,
      sink.tokens(),
      tab_size=config.tab_size,
      embedded=sink.embedded(),
    )
    state = state.advance(lexical, facts, after, config)
    lexical = after
    sink.clear()
  }
  out.to_string()
}

///|
test "erased: a tokenizer's indentation answers as the typed indenter" {
  let source =
    #|function f() {
    #|  const x =
    #|1 // }
    #|/* {
    #|more */ let y = foo(a,
    #|  "{", <<{{>>
    #|b)
    #|if a then
    #|	c()
    #|end
    #|}
    #|
    #|  end
  let rules = @syntax.BracketRules::new(align="(")
  let inner = rules.indenter()
  let in_comment = @syntax.Indenter::new(
    initial=inner.initial,
    advance=inner.advance,
    suggest=(state, comment, target, config) => {
      if comment {
        Pass
      } else {
        (inner.suggest)(state, comment, target, config)
      }
    },
  )
  for
    config in [
      @syntax.IndentConfig::new(),
      @syntax.IndentConfig::new(unit=4, tab_size=8, base=3),
    ] {
    assert_eq(
      run_erased(rules.indenter(), source, config~),
      run_indenter(rules.indenter(), source, config~),
    )
    assert_eq(
      run_erased(in_comment, source, config~),
      run_indenter(in_comment, source, config~),
    )
    assert_eq(
      run_erased(vardef(), source, config~),
      run_indenter(vardef(), source, config~),
    )
    assert_eq(
      run_erased(depth(), source, config~),
      run_indenter(depth(), source, config~),
    )
  }
  // The comment case is answered from the lexical state, through the
  // tokenizer's own ids.
  assert_true(run_erased(in_comment, source).contains("P|more */"))
}

///|
test "erased: an unchanged line keeps its state physically" {
  let tokenizer = toy()
    .with_indenter(@syntax.BracketRules::new().indenter())
    .tokenizer()
  let indentation = tokenizer.indentation().unwrap()
  let config = @syntax.IndentConfig::new()
  let sink = @syntax.TokenSink::new(Abort)
  fn step(state : @syntax.IndentState, line : String) {
    let after = tokenizer.tokenize_line(line, tokenizer.initial, sink)
    let facts = @syntax.LineFacts::new(line, sink.tokens())
    sink.clear()
    state.advance(tokenizer.initial, facts, after, config)
  }

  let open = step(indentation.initial(config), "a {")
  assert_true(physical_equal(step(open, "b = c"), open))
  assert_true(physical_equal(step(open, ""), open))
  assert_false(physical_equal(step(open, "}"), open))
}

///|
test "erased: electric input, and no indentation without an indenter" {
  assert_true(toy().tokenizer().indentation() is None)
  let electric = @syntax.Electric::new(chars="}")
  let indenter = @syntax.Indenter::new(
    initial=_ => 0,
    advance=(i, _, _, _, _) => i,
    suggest=(_, _, _, _) => Default,
    electric~,
  )
  let indentation = toy().with_indenter(indenter).tokenizer().indentation()
  assert_eq(indentation.map(i => i.electric().chars()), Some("}"))
  // Attaching again replaces the indenter.
  let replaced = toy()
    .with_indenter(indenter)
    .with_indenter(
      @syntax.Indenter::new(initial=_ => 0, advance=(i, _, _, _, _) => i, suggest=(
        _,
        _,
        _,
        _,
      ) => Keep),
    )
    .tokenizer()
  let state = replaced
    .indentation()
    .unwrap()
    .initial(@syntax.IndentConfig::new())
  assert_eq(
    state.suggest(
      replaced.initial,
      @syntax.Target::new(""),
      @syntax.IndentConfig::new(),
    ),
    Keep,
  )
  assert_eq(replaced.indentation().unwrap().electric().chars(), "")
}
