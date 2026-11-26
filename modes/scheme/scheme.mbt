// Scheme mode (port of mode/scheme/scheme.js).

///|
using @js {type RegExp}

///|
fn make_keywords(s : String) -> Map[String, Unit] {
  let m = Map([])
  for w in @js.str_split(s, " ") {
    m[w] = ()
  }
  m
}

///|
let keywords : Map[String, Unit] = make_keywords(keywords_str)

///|
let indent_keys : Map[String, Unit] = make_keywords(indent_keys_str)

///|
let indent_word_skip : Int32 = 2

///|
let symbol_atom_re : RegExp = RegExp::new("[^\\s\\(\\)\\[\\]]")

///|
let word_re : RegExp = RegExp::new("[\\w_\\-!$%&*+\\.\\/:<=>?@\\^~]")

///|
let tf_re : RegExp = RegExp::new("[tf]", flags="i")

///|
let ei_re : RegExp = RegExp::new("[ei]", flags="i")

///|
let radix_b_re : RegExp = RegExp::new("^#b", flags="i")

///|
let radix_o_re : RegExp = RegExp::new("^#o", flags="i")

///|
let radix_x_re : RegExp = RegExp::new("^#x", flags="i")

///|
let radix_d_re : RegExp = RegExp::new("^#d", flags="i")

///|
let number_start_re : RegExp = RegExp::new("^[-+0-9.]")

///|
let exactness_re : RegExp = RegExp::new("^#[ei]", flags="i")

///|
let keyword_char_re : RegExp = RegExp::new("[^\\s\\(\\[\\;\\)\\]]")

///|
priv struct Stack {
  indent : Int32
  type_ : String
  prev : Stack?
}

///|
priv enum Mode {
  Default
  Str
  Symbol
  Comment
  SExprComment
}

///|
priv struct SchemeState {
  mut indent_stack : Stack?
  mut indentation : Int32
  mut mode : Mode
  mut s_expr_comment : Int32?
  mut s_expr_quote : Int32?
}

///|
fn process_escaped_sequence(
  stream : @mode.StringStream,
  state : SchemeState,
  token : String,
) -> Unit {
  let mut escaped = false
  while stream.next() is Some(next) {
    if next == token && !escaped {
      state.mode = Default
      break
    }
    escaped = !escaped && next == "\\"
  }
}

///|
fn default_token(stream : @mode.StringStream, state : SchemeState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == "\"" {
    state.mode = Str
    Some("string")
  } else if ch == "'" {
    if stream.peek() == Some("(") || stream.peek() == Some("[") {
      if state.s_expr_quote is None {
        state.s_expr_quote = Some(0)
      } // else already in a quoted expression
      Some("atom")
    } else {
      ignore(stream.eat_while_re(word_re))
      Some("atom")
    }
  } else if ch == "|" {
    state.mode = Symbol
    Some("symbol")
  } else if ch == "#" {
    if stream.eat("|") is Some(_) {
      // Multi-line comment
      state.mode = Comment
      Some("comment")
    } else if stream.eat_re(tf_re) is Some(_) {
      // #t/#f (atom)
      Some("atom")
    } else if stream.eat(";") is Some(_) {
      // S-Expr comment
      state.mode = SExprComment
      Some("comment")
    } else {
      let mut num_test : RegExp? = None
      let mut has_exactness = false
      let mut has_radix = true
      if stream.eat_re(ei_re) is Some(_) {
        has_exactness = true
      } else {
        stream.back_up(1) // must be radix specifier
      }
      if stream.matches(radix_b_re) {
        num_test = Some(binary_matcher)
      } else if stream.matches(radix_o_re) {
        num_test = Some(octal_matcher)
      } else if stream.matches(radix_x_re) {
        num_test = Some(hex_matcher)
      } else if stream.matches(radix_d_re) {
        num_test = Some(decimal_matcher)
      } else if stream.matches(number_start_re, consume=false) {
        has_radix = false
        num_test = Some(decimal_matcher)
      } else if !has_exactness {
        // re-consume the initial # if all matches failed
        ignore(stream.eat("#"))
      }
      match num_test {
        Some(num_re) => {
          if has_radix && !has_exactness {
            // consume optional exactness after radix
            ignore(stream.match_re(exactness_re))
          }
          if stream.matches(num_re) {
            Some("number")
          } else {
            None
          }
        }
        None => None
      }
    }
  } else if number_start_re.matches(ch) && backed_up_decimal(stream) {
    // match non-prefixed number, must be decimal
    Some("number")
  } else if ch == ";" {
    // comment
    stream.skip_to_end() // rest of the line is a comment
    Some("comment")
  } else if ch == "(" || ch == "[" {
    let mut key_word = ""
    let indent_temp = stream.column()
    while stream.eat_re(keyword_char_re) is Some(letter) {
      key_word += letter
    }
    if key_word.length() > 0 && indent_keys.contains(key_word) {
      // indent-word
      state.indent_stack = Some({
        indent: indent_temp + indent_word_skip,
        type_: ch,
        prev: state.indent_stack,
      })
    } else {
      // non-indent word: we continue eating the spaces
      ignore(stream.eat_space())
      if stream.eol() || stream.peek() == Some(";") {
        // nothing significant after; we restart indentation 1 space after
        state.indent_stack = Some({
          indent: indent_temp + 1,
          type_: ch,
          prev: state.indent_stack,
        })
      } else {
        // else we match
        state.indent_stack = Some({
          indent: indent_temp + stream.current().length(),
          type_: ch,
          prev: state.indent_stack,
        })
      }
    }
    stream.back_up(stream.current().length() - 1) // undo all the eating
    match state.s_expr_comment {
      Some(n) => state.s_expr_comment = Some(n + 1)
      None => ()
    }
    match state.s_expr_quote {
      Some(n) => state.s_expr_quote = Some(n + 1)
      None => ()
    }
    Some("bracket")
  } else if ch == ")" || ch == "]" {
    let mut return_type = Some("bracket")
    match state.indent_stack {
      Some(s) if s.type_ == (if ch == ")" { "(" } else { "[" }) => {
        state.indent_stack = s.prev
        match state.s_expr_comment {
          Some(n) =>
            if n - 1 == 0 {
              return_type = Some("comment") // final closing bracket
              state.s_expr_comment = None // turn off s-expr commenting mode
            } else {
              state.s_expr_comment = Some(n - 1)
            }
          None => ()
        }
        match state.s_expr_quote {
          Some(n) =>
            if n - 1 == 0 {
              return_type = Some("atom") // final closing bracket
              state.s_expr_quote = None // turn off s-expr quote mode
            } else {
              state.s_expr_quote = Some(n - 1)
            }
          None => ()
        }
      }
      _ => ()
    }
    return_type
  } else {
    ignore(stream.eat_while_re(word_re))
    if keywords.contains(stream.current()) {
      Some("builtin")
    } else {
      Some("variable")
    }
  }
}

///|
impl @mode.ModeState for SchemeState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for SchemeState with fn token(self, stream) {
  let state = self
  if state.indent_stack is None && stream.sol() {
    // update indentation, but only if indentStack is empty
    state.indentation = stream.indentation()
  }
  // skip spaces
  if stream.eat_space() {
    return None
  }
  let return_type = match state.mode {
    Str => {
      process_escaped_sequence(stream, state, "\"")
      Some("string")
    }
    Symbol => {
      process_escaped_sequence(stream, state, "|")
      Some("symbol")
    }
    Comment => {
      let mut maybe_end = false
      while stream.next() is Some(next) {
        if next == "#" && maybe_end {
          state.mode = Default
          break
        }
        maybe_end = next == "|"
      }
      Some("comment")
    }
    SExprComment => {
      state.mode = Default
      if stream.peek() == Some("(") || stream.peek() == Some("[") {
        // actually start scheme s-expr commenting mode
        state.s_expr_comment = Some(0)
        default_token(stream, state)
      } else {
        // if not we just comment the entire of the next token
        ignore(stream.eat_while_re(symbol_atom_re)) // eat symbol atom
        Some("comment")
      }
    }
    Default => default_token(stream, state)
  }
  if state.s_expr_comment is Some(_) {
    Some("comment")
  } else if state.s_expr_quote is Some(_) {
    Some("atom")
  } else {
    return_type
  }
}

///|
impl @mode.ModeState for SchemeState with fn indent(self, _text_after, _line) {
  match self.indent_stack {
    None => Some(self.indentation)
    Some(s) => Some(s.indent)
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("scheme", (_, _) => {
    @mode.Mode::new(
      "scheme",
      _ => {
        let st : SchemeState = {
          indent_stack: None,
          indentation: 0,
          mode: Default,
          s_expr_comment: None,
          s_expr_quote: None,
        }
        st
      },
      has_indent=true,
      line_comment=";;",
      props={
        "fold": Json::string("brace-paren"),
        "closeBrackets": { "pairs": "()[]{}\"\"" },
      },
    )
  })
  @mode.define_mime("text/x-scheme", @mode.ModeSpec::new("scheme"))
}

///|
fn init {
  register()
}

///|
fn backed_up_decimal(stream : @mode.StringStream) -> Bool {
  stream.back_up(1)
  stream.matches(decimal_matcher)
}
