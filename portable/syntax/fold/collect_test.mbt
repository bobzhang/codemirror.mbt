// The whole-document fold pass, on a toy language: `//` line comments,
// `/* */` block comments, double-quoted strings, and everything else
// punctuation, folding `{}`, `[]` and `()` (and, for `nested`, Rust-like
// nested block comments).

///|
fn toy(
  nested~ : Bool = false,
  rules? : ReadOnlyArray[@syntax.FoldRule],
) -> @syntax.Tokenizer {
  let rules = match rules {
    Some(r) => r
    None => [Brackets("{}[]()"), BlockComments("/*", "*/", nested~)]
  }
  @syntax.Mode::new("toy", initial=0, tokenize_line=(line, depth, sink) => {
    let n = line.length()
    let mut depth = depth
    let mut i = 0
    let comment = @syntax.Tag::new(Comment)
    while i < n {
      let start = i
      if depth > 0 {
        while i < n && depth > 0 {
          if nested && i + 1 < n && line[i] == '/' && line[i + 1] == '*' {
            depth += 1
            i += 2
          } else if i + 1 < n && line[i] == '*' && line[i + 1] == '/' {
            depth -= 1
            i += 2
          } else {
            i += 1
          }
        }
        sink.push(start, i, comment)
      } else if i + 1 < n && line[i] == '/' && line[i + 1] == '/' {
        sink.push(i, n, comment)
        i = n
      } else if i + 1 < n && line[i] == '/' && line[i + 1] == '*' {
        depth = 1
        i += 2
        while i < n && depth > 0 {
          if nested && i + 1 < n && line[i] == '/' && line[i + 1] == '*' {
            depth += 1
            i += 2
          } else if i + 1 < n && line[i] == '*' && line[i + 1] == '/' {
            depth -= 1
            i += 2
          } else {
            i += 1
          }
        }
        sink.push(start, i, comment)
      } else if line[i] == '"' {
        i += 1
        while i < n && line[i] != '"' {
          i += 1
        }
        i = (i + 1).min(n)
        sink.push(start, i, @syntax.Tag::new(String))
      } else if line[i] == ' ' || line[i] == '\t' {
        i += 1
      } else {
        i += 1
        sink.push(start, i, @syntax.Tag::new(Punctuation))
      }
    }
    depth
  })
  .with_folding(rules)
  .tokenizer()
}

///|
fn folds(
  text : String,
  tokenizer~ : @syntax.Tokenizer = toy(),
  limit~ : Int32 = 5000,
) -> String {
  let found = @fold.collect(tokenizer, text, limit~)
  let out = found.ranges.map(r => {
    "\{kind(r.kind)} \{r.from.line}:\{r.from.ch}-\{r.to.line}:\{r.to.ch}"
  })
  if found.total != found.ranges.length() {
    out.push("(\{found.total} found)")
  }
  out.join("\n")
}

///|
fn lines(text : String) -> String {
  let ls = @syntax.lines(text)
  @fold.collect(toy(), text)
  .lines(n => ls[n])
  .map(r => "\{kind(r.kind)} \{r.start}-\{r.end}")
  .join("\n")
}

///|
test "brackets fold between the delimiters, nested, sorted" {
  inspect(
    folds("f(a, {\n  x: [1,\n    2],\n})\ng()"),
    content=(
      #|Brackets 0:2-3:1
      #|Brackets 0:6-3:0
      #|Brackets 1:6-2:5
    ),
  )
  // On one line: nothing to fold.
  inspect(folds("{ [ ] }\n( )"), content="")
}

///|
test "brackets in comments and strings do not count" {
  inspect(
    folds("{\n  \"}\" // }\n  /* } */\n}"),
    content=(
      #|Brackets 0:1-3:0
    ),
  )
}

///|
test "malformed nesting: a closer drops the openers after its own" {
  // The ( is never closed: } closes { and drops it.
  inspect(
    folds("{\n  (\n}\n"),
    content=(
      #|Brackets 0:1-2:0
    ),
  )
  // A closer with nothing open is ignored.
  inspect(
    folds(")\n{\n]\n}"),
    content=(
      #|Brackets 1:1-3:0
    ),
  )
  // Unclosed at the end: nothing.
  inspect(folds("{\n[\n"), content="")
}

///|
test "block comments, plain and nested" {
  inspect(
    folds("/* a\n b */ x\n/* c */ /* d\n*/"),
    content=(
      #|BlockComment 0:2-1:3
      #|BlockComment 2:10-3:0
    ),
  )
  // Plain: the first closing delimiter ends it.
  inspect(
    folds("/* a /*\n b */ c */"),
    content=(
      #|BlockComment 0:2-1:3
    ),
  )
  inspect(
    folds("/* a /*\n b */\n c */", tokenizer=toy(nested=true)),
    content=(
      #|BlockComment 0:2-2:3
    ),
  )
  // A line comment holding the delimiter starts nothing; an unclosed comment
  // folds nothing.
  inspect(folds("// /*\nx\n*/"), content="")
  inspect(folds("/* a\nb"), content="")
}

///|
test "blank lines, tabs and Unicode: positions are UTF-16 offsets" {
  inspect(
    folds("\t𝕏 = {\n\n\t\t\"é\"\n\t}"),
    content=(
      #|Brackets 0:7-3:1
    ),
  )
}

///|
test "a language without rules folds nothing" {
  inspect(folds("{\n}", tokenizer=toy(rules=[])), content="")
}

///|
test "the cap keeps the shallowest ranges, then the first" {
  let text = "{\n [\n ]\n (\n )\n}\n{\n}"
  inspect(
    folds(text),
    content=(
      #|Brackets 0:1-5:0
      #|Brackets 1:2-2:1
      #|Brackets 3:2-4:1
      #|Brackets 6:1-7:0
    ),
  )
  inspect(
    folds(text, limit=3),
    content=(
      #|Brackets 0:1-5:0
      #|Brackets 1:2-2:1
      #|Brackets 6:1-7:0
      #|(4 found)
    ),
  )
  inspect(
    folds(text, limit=1),
    content=(
      #|Brackets 0:1-5:0
      #|(4 found)
    ),
  )
  inspect(
    folds(text, limit=0),
    content=(
      #|(4 found)
    ),
  )
}

///|
test "in whole lines: a closing bracket starting its line stays visible" {
  inspect(
    lines("{\n  x\n}\n[\n  y]\n/*\n a\n */"),
    content=(
      #|Brackets 0-1
      #|Brackets 3-4
      #|BlockComment 5-6
    ),
  )
  // One fold per line, the outermost; a range that would hide no line (the
  // comment) is left out.
  inspect(
    lines("f({\n  x\n}, [\n  y])\n/*\n */"),
    content=(
      #|Brackets 0-3
      #|Brackets 2-3
    ),
  )
}

///|
fn kind(k : @fold.Kind) -> String {
  match k {
    Brackets => "Brackets"
    BlockComment => "BlockComment"
  }
}
