// Dylan mode (port of mode/dylan/dylan.js).

///|
using @js {type RegExp}

///|
let unnamed_definition : Array[String] = ["interface"]

///|
let named_definition : Array[String] = [
  "module", "library", "macro", "C-struct", "C-union", "C-function", "C-callable-wrapper",
]

///|
let type_parameterized_definition : Array[String] = [
  "class", "C-subtype", "C-mapped-subtype",
]

///|
let other_parameterized_definition : Array[String] = [
  "method", "function", "C-variable", "C-address",
]

///|
let simple_definition : Array[String] = [
  "constant", "variable", "generic", "domain", "C-pointer-type", "table",
]

///|
let statement : Array[String] = [
  "if", "block", "begin", "method", "case", "for", "select", "when", "unless", "until",
  "while", "iterate", "profiling", "dynamic-bind",
]

///|
let separator : Array[String] = [
  "finally", "exception", "cleanup", "else", "elseif", "afterwards",
]

///|
let other : Array[String] = [
  "above", "below", "by", "from", "handler", "in", "instance", "let", "local", "otherwise",
  "slot", "subclass", "then", "to", "keyed-by", "virtual",
]

///|
let signaling_calls : Array[String] = [
  "signal", "error", "cerror", "break", "check-type", "abort",
]

///|
/// Word -> style; later groups override earlier ones, as in the original.
let style_lookup : Map[String, String] = {
  let m = Map([])
  let keyword = []
  keyword.append(statement)
  keyword.append(separator)
  keyword.append(other)
  let definition = []
  definition.append(type_parameterized_definition)
  definition.append(unnamed_definition)
  definition.append(named_definition)
  definition.append(other_parameterized_definition)
  for
    group in [
      (keyword, "keyword"),
      (definition, "def"),
      (simple_definition, "def"),
      (signaling_calls, "builtin"),
    ] {
    let (ws, style) = group
    for w in ws {
      m[w] = style
    }
  }
  m
}

///|
let symbol_pattern : String = "[-_a-zA-Z?!*@<>$%]+"

///|
let symbol : RegExp = RegExp::new("^" + symbol_pattern)

///|
let patterns : Array[(RegExp, String)] = [
  (RegExp::new("^" + symbol_pattern + ":"), "atom"),
  (RegExp::new("^<" + symbol_pattern + ">"), "tag"),
  (RegExp::new("^\\*" + symbol_pattern + "\\*"), "variable-2"),
  (RegExp::new("^\\$" + symbol_pattern), "variable-3"),
  // Names beginning "with-" and "without-" are commonly used as statement
  // macros
  (RegExp::new("^with(?:out)?-[-_a-zA-Z?!*@<>$%]+"), "keyword"),
]

///|
let number_start_re : RegExp = RegExp::new("[+\\-\\d\\.]")

///|
let number_res : Array[RegExp] = [
  RegExp::new("^[+-]?[0-9]*\\.[0-9]*([esdx][+-]?[0-9]+)?", flags="i"),
  RegExp::new("^[+-]?[0-9]+([esdx][+-]?[0-9]+)", flags="i"),
  RegExp::new("^[+-]?\\d+"),
]

///|
let hash_atom_re : RegExp = RegExp::new(
  "f|t|all-keys|include|key|next|rest",
  flags="i",
)

///|
let bin_re : RegExp = RegExp::new("[01]")

///|
let hex_re : RegExp = RegExp::new("[\\da-f]", flags="i")

///|
let oct_re : RegExp = RegExp::new("[0-7]")

///|
let hash_word_re : RegExp = RegExp::new("[-a-zA-Z]")

///|
let operator_re : RegExp = RegExp::new("[+\\-*\\/^=<>&|]")

///|
let word_re : RegExp = RegExp::new("[\\w\\-]")

///|
priv enum Tok {
  Base
  Comment
  Str(String, String)
}

///|
priv struct DylanState {
  mut tokenize : Tok
}

///|
fn chain(stream : @mode.StringStream, state : DylanState, f : Tok) -> String? {
  state.tokenize = f
  run(f, stream, state)
}

///|
fn token_base(stream : @mode.StringStream, state : DylanState) -> String? {
  let ch = stream.peek().unwrap_or("")
  if ch == "'" || ch == "\"" {
    ignore(stream.next())
    return chain(stream, state, Str(ch, "string"))
  } else if ch == "/" {
    ignore(stream.next())
    if stream.eat("*") is Some(_) {
      return chain(stream, state, Comment)
    } else if stream.eat("/") is Some(_) {
      stream.skip_to_end()
      return Some("comment")
    }
    stream.back_up(1)
  } else if number_start_re.matches(ch) {
    if number_res.iter().any(r => stream.matches(r)) {
      return Some("number")
    }
  } else if ch == "#" {
    ignore(stream.next())
    // Symbol with string syntax
    let ch = stream.peek().unwrap_or("")
    if ch == "\"" {
      ignore(stream.next())
      return chain(stream, state, Str("\"", "string"))
    } else if ch == "b" {
      // Binary number
      ignore(stream.next())
      ignore(stream.eat_while_re(bin_re))
      return Some("number")
    } else if ch == "x" {
      // Hex number
      ignore(stream.next())
      ignore(stream.eat_while_re(hex_re))
      return Some("number")
    } else if ch == "o" {
      // Octal number
      ignore(stream.next())
      ignore(stream.eat_while_re(oct_re))
      return Some("number")
    } else if ch == "#" {
      // Token concatenation in macros
      ignore(stream.next())
      return Some("punctuation")
    } else if ch == "[" || ch == "(" {
      // Sequence literals
      ignore(stream.next())
      return Some("bracket")
    } else if stream.matches(hash_atom_re) {
      // Hash symbol
      return Some("atom")
    } else {
      ignore(stream.eat_while_re(hash_word_re))
      return Some("error")
    }
  } else if ch == "~" {
    ignore(stream.next())
    if stream.peek() == Some("=") {
      ignore(stream.next())
      if stream.peek() == Some("=") {
        ignore(stream.next())
      }
    }
    return Some("operator")
  } else if ch == ":" {
    ignore(stream.next())
    let ch = stream.peek()
    if ch == Some("=") {
      ignore(stream.next())
      return Some("operator")
    } else if ch == Some(":") {
      ignore(stream.next())
      return Some("punctuation")
    }
  } else if ch != "" && @js.str_index_of("[](){}", ch, 0) != -1 {
    ignore(stream.next())
    return Some("bracket")
  } else if ch != "" && @js.str_index_of(".,", ch, 0) != -1 {
    ignore(stream.next())
    return Some("punctuation")
  } else if stream.match_str("end") {
    return Some("keyword")
  }
  for entry in patterns {
    let (pattern, style) = entry
    if stream.matches(pattern) {
      return Some(style)
    }
  }
  if operator_re.matches(ch) {
    ignore(stream.next())
    return Some("operator")
  }
  if stream.match_str("define") {
    return Some("def")
  }
  ignore(stream.eat_while_re(word_re))
  match style_lookup.get(stream.current()) {
    Some(style) => Some(style)
    None =>
      if symbol.matches(stream.current()) {
        Some("variable")
      } else {
        ignore(stream.next())
        Some("variable-2")
      }
  }
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : DylanState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Comment => {
      let mut maybe_end = false
      let mut maybe_nested = false
      let mut nested_count = 0
      while stream.next() is Some(ch) {
        if ch == "/" && maybe_end {
          if nested_count > 0 {
            nested_count -= 1
          } else {
            state.tokenize = Base
            break
          }
        } else if ch == "*" && maybe_nested {
          nested_count += 1
        }
        maybe_end = ch == "*"
        maybe_nested = ch == "/"
      }
      Some("comment")
    }
    Str(quote, style) => {
      let mut escaped = false
      let mut end = false
      while stream.next() is Some(next) {
        if next == quote && !escaped {
          end = true
          break
        }
        escaped = !escaped && next == "\\"
      }
      if end || !escaped {
        state.tokenize = Base
      }
      Some(style)
    }
  }
}

///|
impl @mode.ModeState for DylanState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for DylanState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("dylan", (_, _) => {
    @mode.Mode::new(
      "dylan",
      _ => {
        let st : DylanState = { tokenize: Base, }
        st
      },
      block_comment_start="/*",
      block_comment_end="*/",
    )
  })
  @mode.define_mime("text/x-dylan", @mode.ModeSpec::new("dylan"))
}

///|
fn init {
  register()
}
