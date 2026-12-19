// Compare the native `@syntax` modes with the CodeMirror snapshots of the
// same samples, mapped through `@syntax.tag_of_codemirror_style`. Every
// difference is listed per language in `__snapshot__/compare-*.txt` and
// reviewed in `portable/syntax/README.md`. The snapshots pin the old side:
// the golden tests check `@highlight.tokenize` against them.

///|
/// The tag of every UTF-16 unit of every line, or `None` in a gap.
fn old_tags(language : String, source : String) -> Array[Array[@syntax.Tag?]] {
  let lines = @highlight.tokenize(language, source).unwrap()
  let texts = @syntax.lines(source)
  let out = []
  for i, spans in lines {
    let units : Array[@syntax.Tag?] = Array::make(texts[i].length(), None)
    for span in spans {
      let tag = span.style.bind(s => @syntax.tag_of_codemirror_style(s))
      for j in span.start..<span.end {
        units[j] = tag
      }
    }
    out.push(units)
  }
  out
}

///|
fn new_tags(language : String, source : String) -> Array[Array[@syntax.Tag?]] {
  let tokenizer = @languages.tokenizer(language).unwrap()
  let texts = @syntax.lines(source)
  let out = []
  for i, tokens in tokenizer.tokenize(source) {
    let units : Array[@syntax.Tag?] = Array::make(texts[i].length(), None)
    for token in tokens {
      for j in token.start..<token.end {
        units[j] = Some(token.tag)
      }
    }
    out.push(units)
  }
  out
}

///|
fn tag_name(tag : @syntax.Tag?) -> String {
  match tag {
    Some(tag) => tag.to_string()
    None => "(gap)"
  }
}

///|
/// Compare non-blank units, grouping differing runs by (old, new) tags.
fn compare(language : String, source : String, native? : String) -> String {
  let texts = @syntax.lines(source)
  let old = old_tags(language, source)
  let new = new_tags(native.unwrap_or(language), source)
  let groups : Map[String, (Int32, Array[String])] = Map([])
  let mut total = 0
  let mut same = 0
  for i, text in texts {
    let mut j = 0
    while j < text.length() {
      if text[j] is (' ' | '\t') {
        j += 1
        continue
      }
      total += 1
      if old[i][j] == new[i][j] {
        same += 1
        j += 1
        continue
      }
      // A run of units with the same pair of tags, spaces included.
      let start = j
      let pair = (old[i][j], new[i][j])
      let mut units = 0
      while j < text.length() && (old[i][j], new[i][j]) == pair {
        if !(text[j] is (' ' | '\t')) {
          units += 1
        }
        j += 1
      }
      total += units - 1
      let key = "\{tag_name(pair.0)} -> \{tag_name(pair.1)}"
      let (count, runs) = groups.get(key).unwrap_or((0, []))
      runs.push("L\{i + 1}:\{start + 1} \{repr(text[start:j])}")
      groups[key] = (count + units, runs)
    }
  }
  let out = StringBuilder()
  out.write_string(
    "\{language}: \{same} of \{total} non-blank units agree, \{total - same} differ\n",
  )
  let keys = groups.keys().collect()
  keys.sort_by((a, b) => {
    let by_count = groups[b].0.compare(groups[a].0)
    if by_count != 0 {
      by_count
    } else {
      a.compare(b)
    }
  })
  for key in keys {
    let (count, runs) = groups[key]
    out.write_string("\n\{key}: \{count} units in \{runs.length()} runs\n")
    for run in runs[:if runs.length() < 6 { runs.length() } else { 6 }] {
      out.write_string("  \{run}\n")
    }
    if runs.length() > 6 {
      out.write_string("  ...\n")
    }
  }
  out.to_string()
}

///|
fn repr(text : StringView) -> String {
  let shown = if text.length() > 40 {
    text[:37].to_owned() + "..."
  } else {
    text.to_owned()
  }
  "\"" + shown + "\""
}

///|
test "compare/moonbit" (it : @test.Test) {
  it.write(compare("moonbit", @corpus.sample_moonbit))
  it.snapshot(filename="compare-moonbit.txt")
}

///|
test "compare/markdown" (it : @test.Test) {
  it.write(compare("markdown", @corpus.sample_markdown))
  it.snapshot(filename="compare-markdown.txt")
}

///|
test "compare/gfm" (it : @test.Test) {
  it.write(compare("gfm", @corpus.sample_markdown))
  it.snapshot(filename="compare-gfm.txt")
}

///|
/// Every CodeMirror class the 121 modes emit on the golden samples, with
/// how often it appears and what the mapping table makes of it.
test "compare/codemirror-classes" (it : @test.Test) {
  let counts : Map[String, Int32] = Map([])
  for case in @corpus.all_cases {
    let (language, source) = case
    for spans in @highlight.tokenize(language, source).unwrap() {
      for span in spans {
        guard span.style is Some(style) else { continue }
        for class in style.split(" ") {
          let class = class.to_owned()
          counts[class] = counts.get(class).unwrap_or(0) + 1
        }
      }
    }
  }
  let classes = counts.keys().collect()
  classes.sort_by((a, b) => {
    let by_count = counts[b].compare(counts[a])
    if by_count != 0 {
      by_count
    } else {
      a.compare(b)
    }
  })
  for class in classes {
    let mapped = match @syntax.codemirror_class(class) {
      None => "dropped"
      Some((token_type, mods)) => {
        let parts = token_type.map(t => [t.name()]).unwrap_or([])
        for m in mods {
          parts.push("+" + m.name())
        }
        parts.join("")
      }
    }
    it.writeln("\{class} \{counts[class]} -> \{mapped}")
  }
  it.snapshot(filename="codemirror-classes.txt")
}
