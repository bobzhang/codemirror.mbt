// Solr query mode (port of mode/solr/solr.js).

///|
using @js {type RegExp}

///|
let is_string_char : RegExp = RegExp::new(
  "[^\\s\\|\\!\\+\\-\\*\\?\\~\\^\\&\\:\\(\\)\\[\\]\\{\\}\\\"\\\\]",
)

///|
let is_operator_char : RegExp = RegExp::new("[\\|\\!\\+\\-\\*\\?\\~\\^\\&]")

///|
let is_operator_string : RegExp = RegExp::new("^(OR|AND|NOT|TO)$", flags="i")

///|
extern "js" fn is_number(word : String) -> Bool = "(w) => parseFloat(w).toString() === w"

///|
priv enum Tok {
  Base
  Str(String)
  Operator(String)
  Word(String)
}

///|
priv struct SolrState {
  mut tokenize : Tok
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : SolrState) -> String? {
  match tok {
    Base => {
      let ch = stream.next().unwrap_or("")
      if ch == "\"" {
        state.tokenize = Str(ch)
      } else if is_operator_char.matches(ch) {
        state.tokenize = Operator(ch)
      } else if is_string_char.matches(ch) {
        state.tokenize = Word(ch)
      }
      match state.tokenize {
        Base => None
        t => run(t, stream, state)
      }
    }
    Str(quote) => {
      let mut escaped = false
      while stream.next() is Some(next) {
        if next == quote && !escaped {
          break
        }
        escaped = !escaped && next == "\\"
      }
      if !escaped {
        state.tokenize = Base
      }
      Some("string")
    }
    Operator(op) => {
      let mut style = "operator"
      if op == "+" {
        style += " positive"
      } else if op == "-" {
        style += " negative"
      } else if op == "|" {
        ignore(stream.eat("|"))
      } else if op == "&" {
        ignore(stream.eat("&"))
      } else if op == "^" {
        style += " boost"
      }
      state.tokenize = Base
      Some(style)
    }
    Word(ch) => {
      let mut word = ch
      while stream.peek() is Some(c) && is_string_char.matches(c) {
        word += stream.next().unwrap()
      }
      state.tokenize = Base
      if is_operator_string.matches(word) {
        Some("operator")
      } else if is_number(word) {
        Some("number")
      } else if stream.peek() == Some(":") {
        Some("field")
      } else {
        Some("string")
      }
    }
  }
}

///|
impl @mode.ModeState for SolrState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for SolrState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("solr", (_, _) => {
    @mode.Mode::new("solr", _ => {
      let st : SolrState = { tokenize: Base, }
      st
    })
  })
  @mode.define_mime("text/x-solr", @mode.ModeSpec::new("solr"))
}

///|
fn init {
  register()
}
