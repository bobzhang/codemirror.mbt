///|
/// Dylan as a `Mode[State]`. A file opens with `Keyword: value` header
/// lines up to the first blank line; `/* */` comments nest and span lines;
/// a string continues on the next line when its line ends with `\`.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("dylan", initial=Start, tokenize_line~)
}

///|
/// The Dylan mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What the next line continues.
#derive(Eq, Hash, Debug)
pub enum State {
  /// The first line of a file, where a header may begin.
  Start
  /// The file header after its first `Keyword: value` line, up to the
  /// first blank line.
  Header
  /// Ordinary code.
  Code
  /// Inside `depth` nested `/* */` comments.
  Comment(depth~ : Int32)
  /// A string continued after a `\` at the line end; `quote` closes it.
  Text(quote~ : Char)
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
/// Symbols (`name:`, `#"name"`) and the booleans `#t` and `#f`.
let symbol : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
/// What a definition word defines.
priv enum Kind {
  /// `class` and the C types.
  Class
  /// `method`, `function`, `generic`, `macro`.
  Callable
  /// `constant`.
  Constant
  /// `variable`, `domain`, `table`.
  Binding
  /// `library`, `module`.
  Namespace
  /// `interface` and other definitions without a name to color.
  Unnamed
}

///|
fn definition_kind(word : StringView) -> Kind? {
  match word {
    "class"
    | "C-struct"
    | "C-union"
    | "C-subtype"
    | "C-mapped-subtype"
    | "C-pointer-type" => Some(Class)
    "method"
    | "function"
    | "generic"
    | "macro"
    | "C-function"
    | "C-callable-wrapper" => Some(Callable)
    "constant" => Some(Constant)
    "variable" | "domain" | "table" | "C-variable" | "C-address" =>
      Some(Binding)
    "library" | "module" => Some(Namespace)
    "interface" => Some(Unnamed)
    _ => None
  }
}

///|
/// Words that may stand between `define` and the definition word.
fn is_adjective(word : StringView) -> Bool {
  word
  is ("sealed"
  | "open"
  | "abstract"
  | "concrete"
  | "primary"
  | "free"
  | "inline"
  | "inline-only"
  | "not-inline"
  | "may-inline"
  | "default-inline"
  | "dynamic"
  | "sideways"
  | "thread"
  | "virtual"
  | "each-subclass"
  | "instance"
  | "class"
  | "constant"
  | "required")
}

///|
fn is_keyword(word : StringView) -> Bool {
  word
  is ("define"
  | "end"
  | "if"
  | "block"
  | "begin"
  | "method"
  | "case"
  | "for"
  | "select"
  | "when"
  | "unless"
  | "until"
  | "while"
  | "iterate"
  | "profiling"
  | "dynamic-bind"
  | "finally"
  | "exception"
  | "cleanup"
  | "else"
  | "elseif"
  | "afterwards"
  | "above"
  | "below"
  | "by"
  | "from"
  | "handler"
  | "in"
  | "instance"
  | "let"
  | "local"
  | "otherwise"
  | "slot"
  | "subclass"
  | "then"
  | "to"
  | "keyed-by"
  | "virtual"
  | "use"
  | "export"
  | "create"
  | "import"
  | "exclude"
  | "rename"
  | "prefix")
}

///|
fn is_signaling(word : StringView) -> Bool {
  word is ("signal" | "error" | "cerror" | "break" | "check-type" | "abort")
}

///|
/// What the next name means, from the words before it on the line.
priv enum Expect {
  Nothing
  /// After `define` and any adjectives.
  DefinitionWord
  /// The name a definition introduces.
  Defined(Kind)
  /// After `end`: perhaps a definition word, then its name.
  EndWord
  /// The name repeated after `end <word>`.
  Ended(Kind)
  /// After `use`, `import` and the like: a library or module.
  UsedNamespace
  /// After `slot`: the slot's name.
  SlotName
}

///|
/// Tokenize a nested comment body from `at`. Returns where it closed, or
/// the depth still open at the line end.
fn block_comment(
  line : StringView,
  at : Int32,
  depth : Int32,
  sink : @syntax.TokenSink,
) -> Result[Int32, Int32] {
  let mut depth = depth
  for i = at; i < line.length(); {
    if line[i] == '/' && i + 1 < line.length() && line[i + 1] == '*' {
      depth += 1
      continue i + 2
    }
    if line[i] == '*' && i + 1 < line.length() && line[i + 1] == '/' {
      depth -= 1
      if depth == 0 {
        sink.push(at, i + 2, comment)
        return Ok(i + 2)
      }
      continue i + 2
    }
    continue i + 1
  }
  sink.push(at, line.length(), comment)
  Err(depth)
}

///|
/// Tokenize string text from `at` up to its closing `quote`. Returns where
/// it closed, or `None` when it runs to the line end, with whether the
/// line ended with a `\`.
fn string_body(
  line : StringView,
  at : Int32,
  quote : Char,
  sink : @syntax.TokenSink,
) -> (Int32?, Bool) {
  for i = at; i < line.length(); {
    let c = line[i]
    if c == quote.to_int().to_uint16() {
      sink.push(i, i + 1, string)
      return (Some(i + 1), false)
    }
    if c == '\\' {
      if i + 1 == line.length() {
        sink.push(i, i + 1, escape)
        return (None, true)
      }
      let end = lexmatch line[i:] {
        (re"^\\<[0-9a-fA-F]+>" as s, after=_) => i + s.length()
        _ => i + 2
      }
      sink.push(i, end, escape)
      continue end
    }
    sink.push(i, i + 1, string)
    continue i + 1
  }
  (None, false)
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut start = 0
  match state {
    Start | Header => {
      if line.trim(chars=" \t") == "" {
        return Code
      }
      lexmatch line {
        (re"^[A-Za-z][A-Za-z0-9\-]*:" as key, after=rest) => {
          sink.push(0, key.length(), meta)
          let value = key.length() +
            (rest.length() - rest.trim_start(chars=" \t").length())
          sink.push(value, line.length(), string)
          return Header
        }
        (re"^[ \t]+" as s, after=_) =>
          // A header value continued on an indented line; without a header
          // line before it, the line is code.
          if state is Header {
            sink.push(s.length(), line.length(), string)
            return Header
          }
        _ => ()
      }
    }
    Comment(depth~) =>
      match block_comment(line, 0, depth, sink) {
        Ok(end) => start = end
        Err(depth) => return Comment(depth~)
      }
    Text(quote~) =>
      match string_body(line, 0, quote, sink) {
        (Some(end), _) => start = end
        (None, true) => return state
        (None, false) => return Code
      }
    Code => ()
  }
  let mut expect = Nothing
  for at = start, view = line[start:] {
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^//.*" as s, after=rest) => {
        sink.push(at, at + s.length(), comment)
        continue at + s.length(), rest
      }
      (re"^/[*]", after=_) => {
        sink.push(at, at + 2, comment)
        match block_comment(line, at + 2, 1, sink) {
          Ok(end) => continue end, line[end:]
          Err(depth) => return Comment(depth~)
        }
      }
      (re"^#?[\"']", after=_) => {
        let open = if line[at] == '#' { at + 1 } else { at }
        let quote = if line[open] == '"' { '"' } else { '\'' }
        // `#"name"` is a symbol.
        let tag = if open > at { symbol } else { string }
        sink.push(at, open + 1, tag)
        let result = if tag == symbol {
          let close = for i in (open + 1)..<line.length() {
            if line[i] == '"' {
              break Some(i + 1)
            }
          } nobreak {
            None
          }
          match close {
            Some(end) => {
              sink.push(open + 1, end, symbol)
              (Some(end), false)
            }
            None => {
              sink.push(open + 1, line.length(), symbol)
              (None, false)
            }
          }
        } else {
          string_body(line, open + 1, quote, sink)
        }
        expect = Nothing
        match result {
          (Some(end), _) => continue end, line[end:]
          (None, true) => return Text(quote~)
          (None, false) => break
        }
      }
      (re"^#(?:[xX][0-9a-fA-F]+|[bB][01]+|[oO][0-7]+)" as s, after=rest) => {
        sink.push(at, at + s.length(), number)
        continue at + s.length(), rest
      }
      (re"^#[tTfF]" as s, after=rest) => {
        sink.push(at, at + s.length(), symbol)
        continue at + s.length(), rest
      }
      (re"^#(?:rest|key|all-keys|next|include)" as s, after=rest) => {
        sink.push(at, at + s.length(), keyword)
        continue at + s.length(), rest
      }
      (re"^#[(\[]", after=rest) => {
        sink.push(at, at + 2, punctuation)
        continue at + 2, rest
      }
      (
        re"^(?:[0-9]+/[0-9]+|[0-9]*\.[0-9]+(?:[esdxESDX][+\-]?[0-9]+)?|[0-9]+(?:\.[0-9]*)?(?:[esdxESDX][+\-]?[0-9]+)?)" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), number)
        expect = Nothing
        continue at + s.length(), rest
      }
      (re"^<[A-Za-z0-9_\-!*?$%@&]+>" as s, after=rest) => {
        let end = at + s.length()
        let tag = match expect {
          Defined(Class) => type_.add(Declaration)
          _ => type_
        }
        sink.push(at, end, tag)
        expect = Nothing
        continue end, rest
      }
      (re"^\*[A-Za-z0-9_\-!?$%@&<>]+\*" as s, after=rest) => {
        let end = at + s.length()
        let tag = match expect {
          Defined(_) => variable.add(Declaration)
          _ => variable
        }
        sink.push(at, end, tag)
        expect = Nothing
        continue end, rest
      }
      (re"^\$[A-Za-z0-9_\-!*?$%@&<>]+" as s, after=rest) => {
        let end = at + s.length()
        let tag = match expect {
          Defined(_) => variable.add(Declaration).add(Readonly)
          _ => variable.add(Readonly)
        }
        sink.push(at, end, tag)
        expect = Nothing
        continue end, rest
      }
      (re"^[A-Za-z_][A-Za-z0-9_\-!*?$%@&<>]*" as s, after=rest) => {
        let end = at + s.length()
        // `name:` is a keyword symbol, but not `name::` or `name:=`.
        if rest is [':', ..] && !(rest is [':', ':' | '=', ..]) {
          sink.push(at, end + 1, symbol)
          expect = Nothing
          continue end + 1, rest[1:]
        }
        match expect {
          DefinitionWord =>
            match definition_kind(s) {
              Some(kind) => {
                sink.push(at, end, keyword)
                expect = Defined(kind)
                continue end, rest
              }
              None =>
                if is_adjective(s) {
                  sink.push(at, end, keyword)
                  continue end, rest
                }
            }
          Defined(kind) => {
            let tag = match kind {
              Class => type_.add(Declaration)
              Callable => function.add(Declaration)
              Constant => variable.add(Declaration).add(Readonly)
              Binding => variable.add(Declaration)
              Namespace => meta.add(Declaration)
              Unnamed => variable
            }
            sink.push(at, end, tag)
            expect = Nothing
            continue end, rest
          }
          EndWord =>
            if definition_kind(s) is Some(kind) {
              sink.push(at, end, keyword)
              expect = Ended(kind)
              continue end, rest
            }
          Ended(kind) => {
            let tag = match kind {
              Callable => function
              Namespace => meta
              Class => type_
              _ => variable
            }
            sink.push(at, end, tag)
            expect = Nothing
            continue end, rest
          }
          UsedNamespace => {
            sink.push(at, end, meta)
            expect = Nothing
            continue end, rest
          }
          SlotName => {
            sink.push(at, end, @syntax.Tag::new(Property).add(Declaration))
            expect = Nothing
            continue end, rest
          }
          Nothing => ()
        }
        expect = Nothing
        if s == "define" {
          sink.push(at, end, keyword)
          expect = DefinitionWord
        } else if s == "end" {
          sink.push(at, end, keyword)
          expect = EndWord
        } else if s == "let" {
          sink.push(at, end, keyword)
          expect = Defined(Binding)
        } else if s == "slot" {
          sink.push(at, end, keyword)
          expect = SlotName
        } else if is_adjective(s) &&
          next_word(rest) is Some(next) &&
          (next == "slot" || is_adjective(next)) {
          // `constant slot`, `sealed class slot`.
          sink.push(at, end, keyword)
        } else if s is ("use" | "import") {
          sink.push(at, end, keyword)
          expect = UsedNamespace
        } else if is_keyword(s) ||
          s.has_prefix("with-") ||
          s.has_prefix("without-") {
          sink.push(at, end, keyword)
        } else if is_signaling(s) {
          sink.push(at, end, function.add(Builtin))
        } else if rest is ['(', ..] {
          sink.push(at, end, function)
        } else if at > 0 && line[at - 1] == '.' {
          sink.push(at, end, @syntax.Tag::new(Property))
        } else {
          sink.push(at, end, variable)
        }
        continue end, rest
      }
      (re"^(?:::|[,;.()\[\]{}])" as s, after=rest) => {
        sink.push(at, at + s.length(), punctuation)
        continue at + s.length(), rest
      }
      (re"^(?:=>|:=|==|~==|~=|<=|>=|[=<>+\-*/\^&\|~])" as s, after=rest) => {
        sink.push(at, at + s.length(), operator)
        expect = Nothing
        continue at + s.length(), rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
  Code
}

///|
/// The name that starts `rest` after its leading blanks.
fn next_word(rest : StringView) -> StringView? {
  let rest = rest.trim_start(chars=" \t")
  let mut end = 0
  while end < rest.length() &&
        rest[end] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '-' | '_') {
    end += 1
  }
  if end == 0 {
    None
  } else {
    Some(rest[:end])
  }
}
