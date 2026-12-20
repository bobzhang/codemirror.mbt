///|
/// MoonBit's build configuration, the textual `moon.mod`, `moon.pkg` and
/// `moon.work` files, as a `Mode[Unit]`.
///
/// Nothing spans lines, so every line starts in the same state. A line holds
/// `key = value` pairs, `import { "path" @alias, ... } for "test"` blocks,
/// calls such as `options("is-main": true)`, and `//` comments. Ported from
/// openseek's lexer, with its vocabulary: `import`, `for`, `as`, `module`
/// and `package` are keywords; `options`, `rule` and `dev_build` are
/// functions; `true` and `false` are atoms; `@alias` is meta, as in MoonBit;
/// a bare word before `=` or `:` is a property.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("moon_config", initial=(), tokenize_line=(line, _, sink) => {
    tokenize_line(line, sink)
  }).with_folding([Brackets("{}[]")])
}

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let atom : @syntax.Tag = @syntax.Tag::new(Variable).add(Builtin).add(Readonly)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
fn is_word_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_')
}

///|
fn is_word_char(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-')
}

///|
fn word_end(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && is_word_char(line[i]) {
    i += 1
  }
  i
}

///|
/// The first character at or after `from` that is not a space or tab.
fn next_char(line : StringView, from : Int32) -> UInt16? {
  let mut i = from
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  line.get(i)
}

///|
fn tokenize_line(line : StringView, sink : @syntax.TokenSink) -> Unit {
  let n = line.length()
  let mut at = 0
  while at < n {
    let c = line[at]
    match c {
      ' ' | '\t' | '\r' => at += 1
      '/' if line.get(at + 1) == Some('/') => {
        sink.push(at, n, comment)
        at = n
      }
      '"' => {
        // To the closing quote, or the end of the line.
        let mut end = at + 1
        while end < n && line[end] != '"' {
          end += if line[end] == '\\' && end + 1 < n { 2 } else { 1 }
        }
        end = if end < n { end + 1 } else { n }
        sink.push(at, end, string)
        at = end
      }
      '0'..<='9' => {
        let mut end = at + 1
        while end < n && line[end] is ('0'..<='9' | '_') {
          end += 1
        }
        sink.push(at, end, number)
        at = end
      }
      '@' if at + 1 < n && is_word_start(line[at + 1]) => {
        // `@alias`, or a path such as `@moonbitlang/core`.
        let mut end = word_end(line, at + 1)
        while end + 1 < n && line[end] == '/' && is_word_start(line[end + 1]) {
          end = word_end(line, end + 1)
        }
        sink.push(at, end, meta)
        at = end
      }
      _ if is_word_start(c) => {
        let end = word_end(line, at)
        let tag = match line[at:end] {
          "import" | "for" | "as" | "module" | "package" => keyword
          "options" | "rule" | "dev_build" => function
          "true" | "false" => atom
          _ =>
            if next_char(line, end) is Some('=' | ':') {
              property
            } else {
              variable
            }
        }
        sink.push(at, end, tag)
        at = end
      }
      '=' => {
        sink.push(at, at + 1, operator)
        at += 1
      }
      _ => {
        // Brackets, separators and anything else, a surrogate pair whole.
        let end = if c.is_leading_surrogate() && at + 1 < n {
          at + 2
        } else {
          at + 1
        }
        sink.push(at, end, punctuation)
        at = end
      }
    }
  }
}
