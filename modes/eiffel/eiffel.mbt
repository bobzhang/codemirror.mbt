// Eiffel mode (port of mode/eiffel/eiffel.js).

///|
using @js {type RegExp}

///|
let keywords : Array[String] = [
  "note", "across", "when", "variant", "until", "unique", "undefine", "then", "strip",
  "select", "retry", "rescue", "require", "rename", "reference", "redefine", "prefix",
  "once", "old", "obsolete", "loop", "local", "like", "is", "inspect", "infix", "include",
  "if", "frozen", "from", "external", "export", "ensure", "end", "elseif", "else",
  "do", "creation", "create", "check", "alias", "agent", "separate", "invariant",
  "inherit", "indexing", "feature", "expanded", "deferred", "class", "Void", "True",
  "Result", "Precursor", "False", "Current", "create", "attached", "detachable",
  "as", "and", "implies", "not", "or",
]

///|
let operators : Array[String] = [":=", "and then", "and", "or", "<<", ">>"]

///|
let digit_re : RegExp = RegExp::new("[0-9]")

///|
let number_chars_re : RegExp = RegExp::new("[xXbBCc0-9\\.]")

///|
let suffix_re : RegExp = RegExp::new("[\\?\\!]")

///|
let ident_re : RegExp = RegExp::new("[a-zA-Z_0-9]")

///|
let operator_re : RegExp = RegExp::new("[=+\\-\\/*^%<>~]")

///|
let ident_styles : Array[(RegExp, String)] = [
  (RegExp::new("^[A-Z][A-Z_0-9]*$"), "tag"),
  (RegExp::new("^0[bB][0-1]+$"), "number"),
  (RegExp::new("^0[cC][0-7]+$"), "number"),
  (RegExp::new("^0[xX][a-fA-F0-9]+$"), "number"),
  (RegExp::new("^([0-9]+\\.[0-9]*)|([0-9]*\\.[0-9]+)$"), "number"),
  (RegExp::new("^[0-9]+$"), "number"),
]

///|
priv enum Tok {
  Base
  Quoted(String)
}

///|
priv struct EiffelState {
  tokenize : Array[Tok]
}

///|
fn token_base(stream : @mode.StringStream, state : EiffelState) -> String? {
  if stream.eat_space() {
    return None
  }
  let ch = stream.next().unwrap_or("")
  if ch == "\"" || ch == "'" {
    state.tokenize.push(Quoted(ch))
    read_quoted(ch, stream, state)
  } else if ch == "-" && stream.eat("-") is Some(_) {
    stream.skip_to_end()
    Some("comment")
  } else if ch == ":" && stream.eat("=") is Some(_) {
    Some("operator")
  } else if digit_re.matches(ch) {
    ignore(stream.eat_while_re(number_chars_re))
    ignore(stream.eat_re(suffix_re))
    Some("ident")
  } else if ident_re.matches(ch) {
    ignore(stream.eat_while_re(ident_re))
    ignore(stream.eat_re(suffix_re))
    Some("ident")
  } else if operator_re.matches(ch) {
    ignore(stream.eat_while_re(operator_re))
    Some("operator")
  } else {
    None
  }
}

///|
fn read_quoted(
  quote : String,
  stream : @mode.StringStream,
  state : EiffelState,
) -> String? {
  let mut escaped = false
  while stream.next() is Some(ch) {
    if ch == quote && !escaped {
      ignore(state.tokenize.pop())
      break
    }
    escaped = !escaped && ch == "%"
  }
  Some("string")
}

///|
impl @mode.ModeState for EiffelState with fn copy(self) {
  { tokenize: self.tokenize.copy(), }
}

///|
impl @mode.ModeState for EiffelState with fn token(self, stream) {
  let style = match self.tokenize.last() {
    Some(Quoted(q)) => read_quoted(q, stream, self)
    _ => token_base(stream, self)
  }
  if style == Some("ident") {
    let word = stream.current()
    if keywords.contains(word) {
      return Some("keyword")
    }
    if operators.contains(word) {
      return Some("operator")
    }
    for entry in ident_styles {
      let (re, s) = entry
      if re.matches(word) {
        return Some(s)
      }
    }
    return Some("variable")
  }
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("eiffel", (_, _) => {
    @mode.Mode::new(
      "eiffel",
      _ => {
        let st : EiffelState = { tokenize: [Base], }
        st
      },
      line_comment="--",
    )
  })
  @mode.define_mime("text/x-eiffel", @mode.ModeSpec::new("eiffel"))
}

///|
fn init {
  register()
}
