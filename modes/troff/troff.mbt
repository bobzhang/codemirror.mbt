// troff mode (port of mode/troff/troff.js).

///|
using @js {type RegExp}

///|
let digit_dash_re : RegExp = RegExp::new("[\\d-]")

///|
let word_dash_re : RegExp = RegExp::new("[\\w-]")

///|
let upper_re : RegExp = RegExp::new("[A-Z]")

///|
let lower_re : RegExp = RegExp::new("[a-z]")

///|
fn token_base(stream : @mode.StringStream) -> String? {
  if stream.eat_space() {
    return None
  }
  let sol = stream.sol()
  let ch = stream.next().unwrap_or("")
  if ch == "\\" {
    if ["fB", "fR", "fI", "u", "d", "%", "&"]
      .iter()
      .any(s => stream.match_str(s)) {
      return Some("string")
    }
    if stream.match_str("m[") {
      ignore(stream.skip_to("]"))
      ignore(stream.next())
      return Some("string")
    }
    if stream.match_str("s+") || stream.match_str("s-") {
      ignore(stream.eat_while_re(digit_dash_re))
      return Some("string")
    }
    if stream.match_str("(") || stream.match_str("*(") {
      ignore(stream.eat_while_re(word_dash_re))
      return Some("string")
    }
    return Some("string")
  }
  if sol && (ch == "." || ch == "'") {
    if stream.eat("\\") is Some(_) && stream.eat("\"") is Some(_) {
      stream.skip_to_end()
      return Some("comment")
    }
  }
  if sol && ch == "." {
    if stream.match_str("B ") ||
      stream.match_str("I ") ||
      stream.match_str("R ") {
      return Some("attribute")
    }
    if ["TH ", "SH ", "SS ", "HP "].iter().any(s => stream.match_str(s)) {
      stream.skip_to_end()
      return Some("quote")
    }
    if (stream.matches(upper_re) && stream.matches(upper_re)) ||
      (stream.matches(lower_re) && stream.matches(lower_re)) {
      return Some("attribute")
    }
  }
  ignore(stream.eat_while_re(word_dash_re))
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("troff", (_, _) => {
    @mode.Mode::stateless("troff", token_base)
  })
  for mime in ["text/troff", "text/x-troff", "application/x-troff"] {
    @mode.define_mime(mime, @mode.ModeSpec::new("troff"))
  }
}

///|
fn init {
  register()
}
