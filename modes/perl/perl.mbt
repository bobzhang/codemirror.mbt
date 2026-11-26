// Perl mode (port of mode/perl/perl.js).

///|
using @js {type RegExp}

///|
let rx_style : String = "string-2"

///|
let rx_modifiers : RegExp = RegExp::new("[goseximacplud]")

///|
let number_re : RegExp = RegExp::new(
  "^(\\-?((\\d[\\d_]*)?\\.\\d+(e[+-]?\\d+)?|\\d+\\.\\d*)|0x[\\da-fA-F_]+|0b[01_]+|\\d[\\d_]*(e[+-]?\\d+)?)",
)

///|
let heredoc_re : RegExp = RegExp::new("^<<(?=[_a-zA-Z])")

///|
let item_re : RegExp = RegExp::new("^\\=item(?!\\w)")

///|
let word_re : RegExp = RegExp::new("\\w")

///|
let delim_re : RegExp = RegExp::new("[\\^'\"!~\\/]")

///|
let q_delim_re : RegExp = RegExp::new("[\\^'\"!~\\/(\\[{<]")

///|
let open_delim_re : RegExp = RegExp::new("[(\\[{<\\^'\"!~\\/]")

///|
let after_term_re : RegExp = RegExp::new("[\\/>\\]})\\w]")

///|
let match_op_re : RegExp = RegExp::new("~\\s*$")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let sigil_re : RegExp = RegExp::new("[$@%]")

///|
let sigil_amp_re : RegExp = RegExp::new("[$@%&]")

///|
let upper_re : RegExp = RegExp::new("[A-Z]")

///|
let special_var_re : RegExp = RegExp::new(
  "[=|\\\\\\-#?@;:&`~\\^!\\[\\]*'\"$+.,\\/<>()]",
)

///|
let var_word_re : RegExp = RegExp::new("[\\w$]")

///|
let op_char_re : RegExp = RegExp::new("[:+\\-\\^*$&%@=<>!?|\\/~\\.]")

///|
let upper_word_re : RegExp = RegExp::new("[A-Z_]")

///|
let digit_lower_re : RegExp = RegExp::new("[\\da-z]")

///|
let ident_start_re : RegExp = RegExp::new("[a-zA-Z_]")

///|
priv enum Tok {
  Perl
  Chain(Array[String?], String, RegExp?)
  Something(String)
}

///|
priv struct PerlState {
  mut tokenize : Tok
  mut chain : String?
  mut style : String?
  mut tail : RegExp?
}

///|
/// It's like "peek", but need for look-ahead or look-behind if index < 0.
fn look(stream : @mode.StringStream, c : Int32) -> String {
  @js.str_char_at(stream.string, stream.pos + c)
}

///|
extern "js" fn js_substr(s : String, start : Int32, len : Int32) -> String = "(s, a, n) => s.substr(a, n)"

///|
/// Return a part of prefix of current stream from current position.
fn prefix(stream : @mode.StringStream, c? : Int32) -> String {
  match c {
    Some(c) if c != 0 => {
      let x = stream.pos - c
      js_substr(stream.string, if x >= 0 { x } else { 0 }, c)
    }
    _ => js_substr(stream.string, 0, stream.pos - 1)
  }
}

///|
/// Return a part of suffix of current stream from current position.
fn suffix(stream : @mode.StringStream, c : Int32) -> String {
  let y = stream.string.length()
  let x = y - stream.pos + 1
  js_substr(stream.string, stream.pos, if c != 0 && c < y { c } else { x })
}

///|
/// Eating and vomiting a part of stream from current position.
fn eat_suffix(stream : @mode.StringStream, c : Int32) -> Unit {
  let x = stream.pos + c
  let y = stream.string.length() - 1
  if x <= 0 {
    stream.pos = 0
  } else if x >= y {
    stream.pos = y
  } else {
    stream.pos = x
  }
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : PerlState) -> String? {
  match tok {
    Perl => token_perl(stream, state)
    Chain(chain, style, tail) => {
      let mut e = false
      let mut i = 0
      while stream.next() is Some(c) {
        if chain.get(i) == Some(Some(c)) && !e {
          i += 1
          match chain.get(i) {
            Some(next) => {
              state.chain = next
              state.style = Some(style)
              state.tail = tail
            }
            None =>
              match tail {
                Some(t) => ignore(stream.eat_while_re(t))
                None => ()
              }
          }
          state.tokenize = Perl
          return Some(style)
        }
        e = !e && c == "\\"
      }
      Some(style)
    }
    Something(string) => {
      if stream.string == string {
        state.tokenize = Perl
      }
      stream.skip_to_end()
      Some("string")
    }
  }
}

///|
fn token_chain(
  stream : @mode.StringStream,
  state : PerlState,
  chain : Array[String?],
  style : String,
  tail? : RegExp,
) -> String? {
  // NOTE: chain.length > 2 is not working now (it's for s[...][...]geos;)
  state.chain = None
  state.style = None
  state.tail = None
  state.tokenize = Chain(chain, style, tail)
  run(state.tokenize, stream, state)
}

///|
fn token_something(
  stream : @mode.StringStream,
  state : PerlState,
  string : String,
) -> String? {
  state.tokenize = Something(string)
  run(state.tokenize, stream, state)
}

///|
fn one(s : String) -> Array[String?] {
  [Some(s)]
}

///|
fn two(s : String) -> Array[String?] {
  [Some(s), Some(s)]
}

///|
fn closer(c : String) -> String? {
  match c {
    "(" => Some(")")
    "[" => Some("]")
    "{" => Some("}")
    "<" => Some(">")
    _ => None
  }
}

///|
/// The `qx`, `qq`, `qw` and `qr` forms: the delimiter is the character
/// after the second letter.
fn quote_like(
  stream : @mode.StringStream,
  state : PerlState,
  style : String,
  tail : RegExp?,
) -> String?? {
  let c = look(stream, 1)
  match closer(c) {
    Some(close) => {
      eat_suffix(stream, 2)
      return Some(token_chain(stream, state, one(close), style, tail?))
    }
    None => ()
  }
  if delim_re.matches(c) {
    eat_suffix(stream, 1)
    return Some(token_chain(stream, state, [stream.eat(c)], style, tail?))
  }
  None
}

///|
/// The `s`, `y` and `tr` forms, which take two delimited parts.
fn substitution_like(
  stream : @mode.StringStream,
  state : PerlState,
) -> String?? {
  match stream.eat_re(open_delim_re) {
    Some(c) => {
      let chain = match closer(c) {
        Some(close) => two(close)
        None => two(c)
      }
      Some(token_chain(stream, state, chain, rx_style, tail=rx_modifiers))
    }
    None => None
  }
}

///|
fn word_style(c : Int32, l : String) -> String {
  if l != ":" {
    match c {
      1 => "keyword"
      2 => "def"
      3 => "atom"
      4 => "operator"
      5 => "variable-2"
      _ => "meta"
    }
  } else {
    "meta"
  }
}

///|
fn token_perl(stream : @mode.StringStream, state : PerlState) -> String? {
  if stream.eat_space() {
    return None
  }
  match state.chain {
    Some(chain) =>
      return token_chain(
        stream,
        state,
        one(chain),
        state.style.unwrap_or("null"),
        tail?=state.tail,
      )
    None => ()
  }
  if stream.matches(number_re) {
    return Some("number")
  }
  if stream.matches(heredoc_re) {
    // NOTE: <<SOMETHING\n...\nSOMETHING\n
    ignore(stream.eat_while_re(word_re))
    let cur = stream.current()
    return token_something(stream, state, js_substr(cur, 2, cur.length()))
  }
  if stream.sol() && stream.matches(item_re) {
    // NOTE: \n=item...\n=cut\n
    return token_something(stream, state, "=cut")
  }
  let ch = stream.next().unwrap_or("")
  if ch == "\"" || ch == "'" {
    // NOTE: ' or " or <<'SOMETHING'\n...\nSOMETHING\n or <<"SOMETHING"\n...\nSOMETHING\n
    if prefix(stream, c=3) == "<<" + ch {
      let p = stream.pos
      ignore(stream.eat_while_re(word_re))
      let cur = stream.current()
      let n = js_substr(cur, 1, cur.length())
      if n != "" && stream.eat(ch) is Some(_) {
        return token_something(stream, state, n)
      }
      stream.pos = p
    }
    return token_chain(stream, state, one(ch), "string")
  }
  if ch == "q" {
    let c = look(stream, -2)
    if !(c != "" && word_re.matches(c)) {
      let c = look(stream, 0)
      if c == "x" {
        match quote_like(stream, state, rx_style, Some(rx_modifiers)) {
          Some(r) => return r
          None => ()
        }
      } else if c == "q" {
        match quote_like(stream, state, "string", None) {
          Some(r) => return r
          None => ()
        }
      } else if c == "w" {
        match quote_like(stream, state, "bracket", None) {
          Some(r) => return r
          None => ()
        }
      } else if c == "r" {
        match quote_like(stream, state, rx_style, Some(rx_modifiers)) {
          Some(r) => return r
          None => ()
        }
      } else if q_delim_re.matches(c) {
        match closer(c) {
          Some(close) => {
            eat_suffix(stream, 1)
            return token_chain(stream, state, one(close), "string")
          }
          None => ()
        }
        if delim_re.matches(c) {
          return token_chain(stream, state, [stream.eat(c)], "string")
        }
      }
    }
  }
  if ch == "m" {
    let c = look(stream, -2)
    if !(c != "" && word_re.matches(c)) {
      match stream.eat_re(open_delim_re) {
        Some(c) => {
          if delim_re.matches(c) {
            return token_chain(
              stream,
              state,
              one(c),
              rx_style,
              tail=rx_modifiers,
            )
          }
          match closer(c) {
            Some(close) =>
              return token_chain(
                stream,
                state,
                one(close),
                rx_style,
                tail=rx_modifiers,
              )
            None => ()
          }
        }
        None => ()
      }
    }
  }
  if ch == "s" || ch == "y" {
    if !after_term_re.matches(look(stream, -2)) {
      match substitution_like(stream, state) {
        Some(r) => return r
        None => ()
      }
    }
  }
  if ch == "t" {
    if !after_term_re.matches(look(stream, -2)) {
      if stream.eat("r") is Some(_) {
        match substitution_like(stream, state) {
          Some(r) => return r
          None => ()
        }
      }
    }
  }
  if ch == "`" {
    return token_chain(stream, state, one(ch), "variable-2")
  }
  if ch == "/" {
    if !match_op_re.matches(prefix(stream)) {
      return Some("operator")
    } else {
      return token_chain(stream, state, one(ch), rx_style, tail=rx_modifiers)
    }
  }
  if ch == "$" {
    let p = stream.pos
    if stream.eat_while_re(digit_re) ||
      (
        stream.eat("{") is Some(_) &&
        stream.eat_while_re(digit_re) &&
        stream.eat("}") is Some(_)
      ) {
      return Some("variable-2")
    } else {
      stream.pos = p
    }
  }
  if sigil_re.matches(ch) {
    let p = stream.pos
    if (stream.eat("^") is Some(_) && stream.eat_re(upper_re) is Some(_)) ||
      (
        !sigil_amp_re.matches(look(stream, -2)) &&
        stream.eat_re(special_var_re) is Some(_)
      ) {
      let c = stream.current()
      if perl_words.contains(c) {
        return Some("variable-2")
      }
    }
    stream.pos = p
  }
  if sigil_amp_re.matches(ch) {
    if stream.eat_while_re(var_word_re) ||
      (
        stream.eat("{") is Some(_) &&
        stream.eat_while_re(var_word_re) &&
        stream.eat("}") is Some(_)
      ) {
      let c = stream.current()
      if perl_words.contains(c) {
        return Some("variable-2")
      } else {
        return Some("variable")
      }
    }
  }
  if ch == "#" {
    if look(stream, -2) != "$" {
      stream.skip_to_end()
      return Some("comment")
    }
  }
  if op_char_re.matches(ch) {
    let p = stream.pos
    ignore(stream.eat_while_re(op_char_re))
    if perl_words.contains(stream.current()) {
      return Some("operator")
    } else {
      stream.pos = p
    }
  }
  if ch == "_" {
    if stream.pos == 1 {
      if suffix(stream, 6) == "_END__" {
        return token_chain(stream, state, one("\u{0}"), "comment")
      } else if suffix(stream, 7) == "_DATA__" {
        return token_chain(stream, state, one("\u{0}"), "variable-2")
      } else if suffix(stream, 7) == "_C__" {
        return token_chain(stream, state, one("\u{0}"), "string")
      }
    }
  }
  if word_re.matches(ch) {
    let p = stream.pos
    if look(stream, -2) == "{" &&
      (
        look(stream, 0) == "}" ||
        (stream.eat_while_re(word_re) && look(stream, 0) == "}")
      ) {
      return Some("string")
    } else {
      stream.pos = p
    }
  }
  if upper_re.matches(ch) {
    let l = look(stream, -2)
    let p = stream.pos
    ignore(stream.eat_while_re(upper_word_re))
    if digit_lower_re.matches(look(stream, 0)) {
      stream.pos = p
    } else {
      match perl_words.get(stream.current()) {
        None => return Some("meta")
        Some(c) => return Some(word_style(c, l))
      }
    }
  }
  if ident_start_re.matches(ch) {
    let l = look(stream, -2)
    ignore(stream.eat_while_re(word_re))
    match perl_words.get(stream.current()) {
      None => return Some("meta")
      Some(c) => return Some(word_style(c, l))
    }
  }
  None
}

///|
impl @mode.ModeState for PerlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for PerlState with fn token(self, stream) {
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("perl", (_, _) => {
    @mode.Mode::new(
      "perl",
      _ => {
        let st : PerlState = {
          tokenize: Perl,
          chain: None,
          style: None,
          tail: None,
        }
        st
      },
      line_comment="#",
    )
  })
  @mode.register_helper("wordChars", "perl", var_word_re.to_jsval())
  @mode.define_mime("text/x-perl", @mode.ModeSpec::new("perl"))
}

///|
fn init {
  register()
}
