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
test "in whole lines: closing brackets before a range's end keep its line" {
  // `}).c({` closes one call and opens the next: the line stays visible, so
  // the second call folds too.
  inspect(
    lines("a({\n  b\n}).c({\n  d\n})"),
    content=(
      #|Brackets 0-1
      #|Brackets 2-3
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
    LineComments => "LineComments"
    Region => "Region"
    Indentation => "Indentation"
    Heading => "Heading"
    Declaration => "Declaration"
    String => "String"
  }
}

///|
test "runs of line comments, two lines or more" {
  let rules : ReadOnlyArray[@syntax.FoldRule] = [LineComments("//", docs=None)]
  let text = "// a\n// b\nx\n// c\n\n// d\n// e\n/// f\nx // g\n// h"
  inspect(
    folds(text, tokenizer=toy(rules~)),
    content=(
      #|LineComments 0:4-1:4
      #|LineComments 5:4-7:5
    ),
  )
  // Doc comments never join a run.
  let rules : ReadOnlyArray[@syntax.FoldRule] = [
    LineComments("//", docs=Some("///")),
  ]
  inspect(
    folds(text, tokenizer=toy(rules~)),
    content=(
      #|LineComments 0:4-1:4
      #|LineComments 5:4-6:4
    ),
  )
  // Lines inside a block comment are not line comments.
  let rules : ReadOnlyArray[@syntax.FoldRule] = [
    LineComments("//", docs=None),
    BlockComments("/*", "*/", nested=false),
  ]
  inspect(
    folds("/*\n// a\n// b\n*/", tokenizer=toy(rules~)),
    content=(
      #|BlockComment 0:2-3:0
    ),
  )
}

///|
test "regions: markers nest, an unmatched end is ignored" {
  let rules : ReadOnlyArray[@syntax.FoldRule] = [
    Regions(prefix="//", start="#region", end="#endregion"),
  ]
  inspect(
    folds(
      "// #region A\nx\n  //#region B\ny\n// #endregion\n// #endregion\n// #endregion",
      tokenizer=toy(rules~),
    ),
    content=(
      #|Region 0:12-5:13
      #|Region 2:13-4:13
    ),
  )
  // Not a marker: in a string, after code, or a longer word.
  inspect(
    folds(
      "\"// #region\"\nx // #region\n// #regional\nx\n// #endregion",
      tokenizer=toy(rules~),
    ),
    content="",
  )
}

///|
test "regions win over ranges they cross; marker lines join no run" {
  let rules : ReadOnlyArray[@syntax.FoldRule] = [
    Brackets("{}"),
    LineComments("//", docs=None),
    Regions(prefix="//", start="#region", end="#endregion"),
  ]
  inspect(
    folds("{\n// #region\n}\n// #endregion\n{\n}", tokenizer=toy(rules~)),
    content=(
      #|Region 1:10-3:13
      #|Brackets 4:1-5:0
    ),
  )
  inspect(
    folds("// a\n// #region\n// b\n// #endregion", tokenizer=toy(rules~)),
    content=(
      #|Region 1:10-3:13
    ),
  )
}

///|
test "indentation: deeper and blank lines, through the last that is not blank" {
  let rules : ReadOnlyArray[@syntax.FoldRule] = [Indentation]
  inspect(
    folds("a\n  b\n\n  c\n d\ne\n\tf\n\n", tokenizer=toy(rules~)),
    content=(
      #|Indentation 0:1-4:2
      #|Indentation 5:1-6:2
    ),
  )
  // A tab is as wide as the tab size: here, as two spaces.
  let found = @fold.collect(toy(rules~), "a\n\tb\n  c\n   d", tab_size=2)
  inspect(
    found.ranges.map(r => "\{r.from.line}-\{r.to.line}"),
    content=(
      #|[0-3, 2-3]
    ),
  )
}

///|
test "an outline's folds replace ranges that reach into their headers" {
  // A stand-in for a language's outline pass, with folds fixed by hand.
  let outline = @syntax.Outline::new("fixed", _ => {
    [
      Body(header=1, from=(3, 3), to=(6, 0)),
      Comments(first=8, last=9),
      Body(header=12, from=(12, 3), to=(12, 3)),
    ]
  })
  let rules : ReadOnlyArray[@syntax.FoldRule] = [
    Brackets("{}[]()"),
    LineComments("//", docs=None),
    Regions(prefix="//", start="#region", end="#endregion"),
    Outline(outline),
  ]
  let text =
    #|// #region
    #|head(
    #|  a,
    #|) {
    #|  [
    #|  ]
    #|}
    #|// #endregion
    #|// c
    #|// d
    #|// e
    #|(
    #|) {}
  // Kept: the region around a declaration, header and all, and the
  // brackets inside its body. Dropped: the parentheses of its header, the
  // braces of its body (the outline's fold replaces them), the comment run
  // starting where the outline's starts, and the parentheses reaching into
  // the last header, though that body folds nothing.
  inspect(
    folds(text, tokenizer=toy(rules~)),
    content=(
      #|Region 0:10-7:13
      #|Declaration 3:3-6:0
      #|Brackets 4:3-5:2
      #|LineComments 8:4-9:4
    ),
  )
}

///|
test "an outline's folds count in any order, nested too" {
  // A comment run inside an outer body but in an inner declaration's header
  // is dropped, whichever fold the outline gives first.
  let text = "a {\nb(\n// c\n// d\n) {\n}\n\n}"
  let found = [false, true].map(reverse => {
    let outline = @syntax.Outline::new("fixed", _ => {
      let folds : Array[@syntax.OutlineFold] = [
        Body(header=0, from=(0, 3), to=(7, 0)),
        Body(header=1, from=(4, 3), to=(5, 0)),
      ]
      if reverse {
        folds.rev_in_place()
      }
      folds
    })
    folds(
      text,
      tokenizer=toy(rules=[
        Brackets("{}()"),
        LineComments("//", docs=None),
        Outline(outline),
      ]),
    )
  })
  assert_eq(found[0], found[1])
  inspect(
    found[0],
    content=(
      #|Declaration 0:3-7:0
      #|Declaration 4:3-5:0
    ),
  )
}
