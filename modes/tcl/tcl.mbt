// Tcl mode (port of mode/tcl/tcl.js).

///|
using @js {type RegExp}

///|
fn parse_words(s : String) -> Map[String, Unit] {
  let m = Map([])
  for w in @js.str_split(s, " ") {
    m[w] = ()
  }
  m
}

///|
let keywords : Map[String, Unit] = parse_words(
  "Tcl safe after append array auto_execok auto_import auto_load " +
  "auto_mkindex auto_mkindex_old auto_qualify auto_reset bgerror " +
  "binary break catch cd close concat continue dde eof encoding error " +
  "eval exec exit expr fblocked fconfigure fcopy file fileevent filename " +
  "filename flush for foreach format gets glob global history http if " +
  "incr info interp join lappend lindex linsert list llength load lrange " +
  "lreplace lsearch lset lsort memory msgcat namespace open package parray " +
  "pid pkg::create pkg_mkIndex proc puts pwd re_syntax read regex regexp " +
  "registry regsub rename resource return scan seek set socket source split " +
  "string subst switch tcl_endOfWord tcl_findLibrary tcl_startOfNextWord " +
  "tcl_wordBreakAfter tcl_startOfPreviousWord tcl_wordBreakBefore tcltest " +
  "tclvars tell time trace unknown unset update uplevel upvar variable " +
  "vwait",
)

///|
let functions : Map[String, Unit] = parse_words(
  "if elseif else and not or eq ne in ni for foreach while switch",
)

///|
let operator_re : RegExp = RegExp::new("[+\\-*&%=<>!?^\\/\\|]")

///|
let punc_re : RegExp = RegExp::new("[\\[\\]{}\\(\\),;\\.]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let unparsed_re : RegExp = RegExp::new(" *\\[ *\\[")

///|
let var_re : RegExp = RegExp::new("[$_a-z0-9A-Z\\.{:]")

///|
let close_brace_re : RegExp = RegExp::new("}")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_{}\\xa1-\\uffff]")

///|
priv enum Tok {
  Base
  Str(String)
  Comment
  Unparsed
}

///|
priv struct TclState {
  mut tokenize : Tok
  mut before_params : Bool
  mut in_params : Bool
}

///|
fn chain(stream : @mode.StringStream, state : TclState, f : Tok) -> String? {
  state.tokenize = f
  run(f, stream, state)
}

///|
fn token_base(stream : @mode.StringStream, state : TclState) -> String? {
  let before_params = state.before_params
  state.before_params = false
  let ch = stream.next().unwrap_or("")
  if (ch == "\"" || ch == "'") && state.in_params {
    chain(stream, state, Str(ch))
  } else if punc_re.matches(ch) {
    if ch == "(" && before_params {
      state.in_params = true
    } else if ch == ")" {
      state.in_params = false
    }
    None
  } else if digit_re.matches(ch) {
    ignore(stream.eat_while_re(number_re))
    Some("number")
  } else if ch == "#" {
    if stream.eat("*") is Some(_) {
      return chain(stream, state, Comment)
    }
    if stream.matches(unparsed_re) {
      return chain(stream, state, Unparsed)
    }
    stream.skip_to_end()
    Some("comment")
  } else if ch == "\"" {
    // The original passes a regexp to skipTo, which then searches for its
    // source text.
    ignore(stream.skip_to("/\"/"))
    Some("comment")
  } else if ch == "$" {
    ignore(stream.eat_while_re(var_re))
    ignore(stream.eat_while_re(close_brace_re))
    state.before_params = true
    Some("builtin")
  } else if operator_re.matches(ch) {
    ignore(stream.eat_while_re(operator_re))
    Some("comment")
  } else {
    ignore(stream.eat_while_re(word_re))
    let word = @js.to_lower(stream.current())
    if keywords.contains(word) {
      return Some("keyword")
    }
    if functions.contains(word) {
      state.before_params = true
      return Some("keyword")
    }
    None
  }
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : TclState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Str(quote) => {
      let mut escaped = false
      let mut end = false
      while stream.next() is Some(next) {
        if next == quote && !escaped {
          end = true
          break
        }
        escaped = !escaped && next == "\\"
      }
      if end {
        state.tokenize = Base
      }
      Some("string")
    }
    Comment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if ch == "#" && maybe_end {
          state.tokenize = Base
          break
        }
        maybe_end = ch == "*"
      }
      Some("comment")
    }
    Unparsed => {
      let mut maybe_end = 0
      while stream.next() is Some(ch) {
        if ch == "#" && maybe_end == 2 {
          state.tokenize = Base
          break
        }
        if ch == "]" {
          maybe_end += 1
        } else if ch != " " {
          maybe_end = 0
        }
      }
      Some("meta")
    }
  }
}

///|
impl @mode.ModeState for TclState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for TclState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("tcl", (_, _) => {
    @mode.Mode::new(
      "tcl",
      _ => {
        let st : TclState = {
          tokenize: Base,
          before_params: false,
          in_params: false,
        }
        st
      },
      line_comment="#",
    )
  })
  @mode.define_mime("text/x-tcl", @mode.ModeSpec::new("tcl"))
}

///|
fn init {
  register()
}
