// A document styled by a toy tokenizer, as a fold source: `//` and `/* */`
// comments, double-quoted strings, `#include` lines (meta), `#` headings
// (header, in Markdown) and the keywords `func` and `import`.

///|
struct Doc {
  lines : Array[String]
  tokens : Array[Array[@cm5.Token]]
  mode : @cm5.ModeInfo
  folded : Array[@fold.Pos]
}

///|
fn tokenize(lines : Array[String], markdown : Bool) -> Array[Array[@cm5.Token]] {
  let mut in_comment = false
  lines.map(text => {
    let out : Array[@cm5.Token] = []
    let push = (start : Int32, end : Int32, style : String?) => {
      match out.last() {
        Some(t) if t.style is None && style is None =>
          out[out.length() - 1] = {
            ..t,
            end,
            string: text.unsafe_view(start=t.start, end~).to_owned(),
          }
        _ =>
          out.push({
            start,
            end,
            string: text.unsafe_view(start~, end~).to_owned(),
            style,
          })
      }
    }
    let n = text.length()
    let find = (sub : String, from : Int32) => {
      for i = from; i + sub.length() <= n; i = i + 1 {
        if text.unsafe_view(start=i, end=i + sub.length()) == sub {
          return Some(i)
        }
      }
      None
    }
    let is_word = (c : UInt16) => {
      (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_'
    }
    for i = 0; i < n; {
      if in_comment {
        let end = match find("*/", i) {
          Some(e) => {
            in_comment = false
            e + 2
          }
          None => n
        }
        push(i, end, Some("comment"))
        continue end
      }
      let rest = text.unsafe_view(start=i, end=n)
      if i == 0 && markdown && rest.has_prefix("#") {
        push(0, n, Some("header"))
        continue n
      } else if i == 0 && rest.has_prefix("#include") {
        push(0, n, Some("meta"))
        continue n
      } else if rest.has_prefix("//") {
        push(i, n, Some("comment"))
        continue n
      } else if rest.has_prefix("/*") {
        in_comment = true
        continue i
      } else if text[i] == '"' {
        let end = match find("\"", i + 1) {
          Some(e) => e + 1
          None => n
        }
        push(i, end, Some("string"))
        continue end
      } else if is_word(text[i]) {
        let mut end = i
        while end < n && is_word(text[end]) {
          end += 1
        }
        let word = text.unsafe_view(start=i, end~)
        let style = if word == "func" || word == "import" {
          Some("keyword")
        } else {
          None
        }
        push(i, end, style)
        continue end
      } else {
        push(i, i + 1, None)
        continue i + 1
      }
    }
    out
  })
}

///|
fn doc(
  text : String,
  fold? : Array[String],
  block_comment~ : (String, String) = ("/*", "*/"),
  markdown~ : Bool = false,
) -> Doc {
  let lines = text.split("\n").map(l => l.to_owned()).collect()
  {
    lines,
    tokens: tokenize(lines, markdown),
    mode: {
      name: if markdown {
        "markdown"
      } else {
        "toy"
      },
      helper_type: None,
      fold,
      block_comment: Some(block_comment),
    },
    folded: [],
  }
}

///|
impl @cm5.Source for Doc with fn first_line(_) {
  0
}

///|
impl @cm5.Source for Doc with fn last_line(self) {
  self.lines.length() - 1
}

///|
impl @cm5.Source for Doc with fn line(self, n) {
  self.lines.get(n)
}

///|
impl @cm5.Source for Doc with fn tab_size(_) {
  4
}

///|
/// The style before `pos` (of the first token, at the line's start), as
/// upstream's getTokenTypeAt.
impl @cm5.Source for Doc with fn token_style(self, pos) {
  let tokens = self.tokens[pos.line]
  for t in tokens {
    if pos.ch < t.end || (pos.ch == t.end && pos.ch > 0) {
      return t.style
    }
  }
  tokens.last().bind(t => t.style)
}

///|
impl @cm5.Source for Doc with fn token(self, pos) {
  for t in self.tokens[pos.line] {
    if t.start < pos.ch && pos.ch <= t.end {
      return t
    }
  }
  { start: pos.ch, end: pos.ch, string: "", style: None, }
}

///|
impl @cm5.Source for Doc with fn mode(self, _) {
  self.mode
}

///|
impl @cm5.Folds for Doc with fn folded(self, pos) {
  self.folded.contains(pos)
}

///|
impl @cm5.Folds for Doc with fn unfold(self, pos) {
  self.folded.retain(p => p != pos)
}

///|
fn range(r : @cm5.Range?) -> String {
  match r {
    Some(r) => "\{r.from.line}:\{r.from.ch}-\{r.to.line}:\{r.to.ch}"
    None => "none"
  }
}

///|
fn p(line : Int32, ch : Int32) -> @fold.Pos {
  @fold.Pos::new(line, ch)
}
