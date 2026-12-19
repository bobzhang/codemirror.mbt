///|
/// HXML, the Haxe compiler's build files, as a `Mode[Unit]`.
///
/// Every line stands alone: a `#` comment, or an option and its argument.
/// Options such as `-cp` and `--next` are attributes, the name after `-D`
/// is a declaration, quoted arguments are strings, and the argument of
/// `--macro`, `-main` and `--run` is Haxe code, tokenized by the Haxe mode.
pub fn hxml_mode() -> @syntax.Mode[Unit] {
  // Each HXML mode builds its own Haxe tokenizer for the embedded code.
  let haxe = mode().tokenizer()
  @syntax.Mode::new("hxml", initial=(), tokenize_line=(line, state, sink) => {
    hxml_line(haxe, line, state, sink)
  })
}

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
fn hxml_line(
  haxe : @syntax.Tokenizer,
  line : StringView,
  _state : Unit,
  sink : @syntax.TokenSink,
) -> Unit {
  let n = line.length()
  let start = skip_spaces(line, 0)
  guard start < n else { return }
  if line[start] == '#' {
    sink.push(start, n, comment)
    return
  }
  let mut pos = start
  let mut flag : StringView = ""
  let rest = line[start:]
  lexmatch rest {
    (re"^--?[a-zA-Z][a-zA-Z0-9_\-]*" as s, after=_) => {
      sink.push(start, start + s.length(), attribute)
      flag = s
      pos = skip_spaces(line, start + s.length())
    }
    _ => ()
  }
  match flag {
    "--macro" | "-main" | "--main" | "-m" | "--run" | "-x" =>
      if pos < n {
        ignore(sink.embed(pos, haxe, line[pos:], haxe.initial))
      }
    "-D" | "--define" => {
      let rest = line[pos:]
      lexmatch rest {
        (re"^[a-zA-Z_][a-zA-Z0-9_\-]*" as s, after=_) => {
          let end = pos + s.length()
          sink.push(pos, end, variable.add(Declaration))
          if end < n && line[end] == '=' {
            sink.push(end, end + 1, operator)
            arguments(line, end + 1, sink)
          }
        }
        _ => arguments(line, pos, sink)
      }
    }
    _ => arguments(line, pos, sink)
  }
}

///|
/// Style the quoted parts of an option's arguments from `pos`.
fn arguments(line : StringView, pos : Int32, sink : @syntax.TokenSink) -> Unit {
  let n = line.length()
  let mut i = pos
  while i < n {
    let c = line[i]
    if c is ('\'' | '"') {
      let mut j = i + 1
      while j < n && line[j] != c {
        j += 1
      }
      let end = if j < n { j + 1 } else { n }
      sink.push(i, end, string)
      i = end
      continue
    }
    i += 1
  }
}
