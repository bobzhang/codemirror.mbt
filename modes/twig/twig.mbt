// Twig templates mode (port of mode/twig/twig.js).

///|
using @js {type RegExp}

///|
let keywords : RegExp = RegExp::new(
  "((" +
  [
    "and", "as", "autoescape", "endautoescape", "block", "do", "endblock", "else",
    "elseif", "extends", "for", "endfor", "embed", "endembed", "filter", "endfilter",
    "flush", "from", "if", "endif", "in", "is", "include", "import", "not", "or",
    "set", "spaceless", "endspaceless", "with", "endwith", "trans", "endtrans", "blocktrans",
    "endblocktrans", "macro", "endmacro", "use", "verbatim", "endverbatim",
  ].join(")|(") +
  "))\\b",
)

///|
let operator : RegExp = RegExp::new("^[+\\-*&%=<>!?|~^]")

///|
let sign : RegExp = RegExp::new("^[:\\[\\(\\{]")

///|
let atom : RegExp = RegExp::new(
  "((" +
  [
    "true", "false", "null", "empty", "defined", "divisibleby", "divisible by", "even",
    "odd", "iterable", "sameas", "same as",
  ].join(")|(") +
  "))\\b",
)

///|
let number : RegExp = RegExp::new("^(\\d[+\\-\\*\\/])?\\d+(\\.\\d+)?")

///|
let comment_close_re : RegExp = RegExp::new("\\#|}")

///|
let tag_open_re : RegExp = RegExp::new("\\{|%")

///|
priv struct TwigState {
  mut incomment : Bool
  mut intag : String?
  mut operator : Bool
  mut sign : Bool
  mut instring : String?
}

///|
fn skip_comment(stream : @mode.StringStream, state : TwigState) -> Unit {
  if !stream.skip_to("#}") {
    stream.skip_to_end()
  } else {
    ignore(stream.eat_while_re(comment_close_re))
    state.incomment = false
  }
}

///|
impl @mode.ModeState for TwigState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for TwigState with fn token(self, stream) {
  let state = self
  let ch = stream.peek()
  if state.incomment {
    // Comment
    skip_comment(stream, state)
    return Some("comment")
  }
  match state.intag {
    Some(intag) => {
      // After operator
      if state.operator {
        state.operator = false
        if stream.matches(atom) {
          return Some("atom")
        }
        if stream.matches(number) {
          return Some("number")
        }
      }
      // After sign
      if state.sign {
        state.sign = false
        if stream.matches(atom) {
          return Some("atom")
        }
        if stream.matches(number) {
          return Some("number")
        }
      }
      match state.instring {
        Some(q) => {
          if ch == Some(q) {
            state.instring = None
          }
          ignore(stream.next())
          return Some("string")
        }
        None => ()
      }
      if ch == Some("'") || ch == Some("\"") {
        state.instring = ch
        ignore(stream.next())
        return Some("string")
      } else if stream.match_str(intag + "}") ||
        (stream.eat("-") is Some(_) && stream.match_str(intag + "}")) {
        state.intag = None
        return Some("tag")
      } else if stream.matches(operator) {
        state.operator = true
        return Some("operator")
      } else if stream.matches(sign) {
        state.sign = true
      } else if stream.eat(" ") is Some(_) || stream.sol() {
        if stream.matches(keywords) {
          return Some("keyword")
        }
        if stream.matches(atom) {
          return Some("atom")
        }
        if stream.matches(number) {
          return Some("number")
        }
        if stream.sol() {
          ignore(stream.next())
        }
      } else {
        ignore(stream.next())
      }
      Some("variable")
    }
    None => {
      if stream.eat("{") is Some(_) {
        if stream.eat("#") is Some(_) {
          state.incomment = true
          skip_comment(stream, state)
          return Some("comment")
        } else {
          match stream.eat_re(tag_open_re) {
            Some(c) => {
              // Cache close tag
              state.intag = Some(if c == "{" { "}" } else { c })
              ignore(stream.eat("-"))
              return Some("tag")
            }
            None => ()
          }
        }
      }
      ignore(stream.next())
      None
    }
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("twig:inner", (_, _) => {
    @mode.Mode::new("twig:inner", _ => {
      let st : TwigState = {
        incomment: false,
        intag: None,
        operator: false,
        sign: false,
        instring: None,
      }
      st
    })
  })
  @mode.define_mode("twig", (config, spec) => {
    let inner = @mode.get_mode(config, @mode.ModeSpec::new("twig:inner"))
    match spec.get("base") {
      Some(Null) | None => inner
      Some(base) =>
        @mode.multiplexing_mode(
          @mode.get_mode(config, @mode.ModeSpec::from_json(base)),
          [
            @mode.InnerMode::new(
              Re(RegExp::new("\\{[{#%]")),
              close=Re(RegExp::new("[}#%]\\}")),
              inner,
              parse_delimiters=true,
            ),
          ],
        )
    }
  })
  @mode.define_mime("text/x-twig", @mode.ModeSpec::new("twig"))
}

///|
fn init {
  register()
}
