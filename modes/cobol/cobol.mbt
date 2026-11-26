// COBOL mode (port of mode/cobol/cobol.js).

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
let atoms : Map[String, Unit] = make_keywords(
  "TRUE FALSE ZEROES ZEROS ZERO SPACES SPACE LOW-VALUE LOW-VALUES ",
)

///|
let keywords : Map[String, Unit] = make_keywords(keywords_str)

///|
let builtins : Map[String, Unit] = make_keywords("- * ** / + < <= = > >= ")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let digit_or_colon_re : RegExp = RegExp::new("[\\d:]")

///|
let hex_re : RegExp = RegExp::new("[0-9a-f]", flags="i")

///|
let x_re : RegExp = RegExp::new("x", flags="i")

///|
let sign_re : RegExp = RegExp::new("[+-]")

///|
let exponent_re : RegExp = RegExp::new("e", flags="i")

///|
let symbol_re : RegExp = RegExp::new("[\\w*+\\-]")

///|
let quote_re : RegExp = RegExp::new("['\"]")

///|
priv struct CobolState {
  mut in_string : Bool
  mut indentation : Int32
}

///|
fn is_number(ch : String, stream : @mode.StringStream) -> Bool {
  // hex
  if ch == "0" && stream.eat_re(x_re) is Some(_) {
    ignore(stream.eat_while_re(hex_re))
    return true
  }
  let mut ch = ch
  // leading sign
  if (ch == "+" || ch == "-") &&
    digit_re.matches(stream.peek().unwrap_or("undefined")) {
    ignore(stream.eat_re(sign_re))
    ch = stream.next().unwrap_or("")
  }
  if digit_re.matches(ch) {
    ignore(stream.eat(ch))
    ignore(stream.eat_while_re(digit_re))
    if stream.peek() == Some(".") {
      ignore(stream.eat("."))
      ignore(stream.eat_while_re(digit_re))
    }
    if stream.eat_re(exponent_re) is Some(_) {
      ignore(stream.eat_re(sign_re))
      ignore(stream.eat_while_re(digit_re))
    }
    return true
  }
  false
}

///|
impl @mode.ModeState for CobolState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for CobolState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    // update indentation (the indent stack is never used)
    state.indentation = 6
  }
  // skip spaces
  if stream.eat_space() {
    return None
  }
  if state.in_string {
    // multi-line string parsing mode
    while stream.next() is Some(next) {
      if (next == "\"" || next == "'") &&
        !stream.matches(quote_re, consume=false) {
        state.in_string = false
        break
      }
    }
    return Some("string")
  }
  let ch = stream.next().unwrap_or("")
  let mut col = stream.column()
  if col >= 0 && col <= 5 {
    Some("def")
  } else if col >= 72 && col <= 79 {
    stream.skip_to_end()
    Some("header")
  } else if ch == "*" && col == 6 {
    // comment
    stream.skip_to_end() // rest of the line is a comment
    Some("comment")
  } else if ch == "\"" || ch == "'" {
    state.in_string = true
    Some("string")
  } else if ch == "." {
    Some("link")
  } else if is_number(ch, stream) {
    Some("number")
  } else {
    if symbol_re.matches(stream.current()) {
      while col < 71 {
        if stream.eat_re(symbol_re) is None {
          break
        } else {
          col += 1
        }
      }
    }
    let upper = @js.to_upper(stream.current())
    if keywords.contains(upper) {
      Some("keyword")
    } else if builtins.contains(upper) {
      Some("builtin")
    } else if atoms.contains(upper) {
      Some("atom")
    } else {
      None
    }
  }
}

///|
impl @mode.ModeState for CobolState with fn indent(self, _text_after, _line) {
  Some(self.indentation)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("cobol", (_, _) => {
    @mode.Mode::new(
      "cobol",
      _ => {
        let st : CobolState = { in_string: false, indentation: 0, }
        st
      },
      has_indent=true,
    )
  })
  @mode.define_mime("text/x-cobol", @mode.ModeSpec::new("cobol"))
}

///|
fn init {
  register()
}
