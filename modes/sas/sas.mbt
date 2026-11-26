// SAS mode (port of mode/sas/sas.js).

///|
using @js {type RegExp}

///|
let double_operator_syms : Array[String] = [
  "eq", "lt", "le", "gt", "ge", "in", "ne", "or",
]

///|
let double_op_re : RegExp = RegExp::new("(<=|>=|!=|<>)")

///|
let single_op_re : RegExp = RegExp::new("[=\\(:\\),{}.*<>+\\-\\/^\\[\\]]")

///|
let number_start_re : RegExp = RegExp::new("[\\d\\.]")

///|
let frac_re : RegExp = RegExp::new("^[0-9]+([eE][\\-+]?[0-9]+)?")

///|
let hex_re : RegExp = RegExp::new("^[xX][0-9a-fA-F]+")

///|
let oct_re : RegExp = RegExp::new("^0[0-7]+")

///|
let dec_re : RegExp = RegExp::new("^[0-9]*\\.?[0-9]*([eE][\\-+]?[0-9]+)?")

///|
let word_chars_re : RegExp = RegExp::new("[%&;\\w]+")

///|
let amp_re : RegExp = RegExp::new("&")

///|
let word_re : RegExp = RegExp::new("[\\w]+")

///|
let run_re : RegExp = RegExp::new("run\\s;")

///|
let alnum_re : RegExp = RegExp::new("\\w")

///|
let eq_re : RegExp = RegExp::new("=")

///|
let title_re : RegExp = RegExp::new("title[1-9]")

///|
let digit19_re : RegExp = RegExp::new("[1-9]")

///|
priv struct SasState {
  mut in_data_step : Bool
  mut in_proc : Bool
  mut in_macro : Bool
  mut nextword : Bool
  mut continue_string : String?
  mut continue_comment : Bool
}

///|
fn has_context(word : String, ctx : String) -> Bool {
  match words.get(word) {
    Some((_, states)) => states.contains(ctx)
    None => false
  }
}

///|
fn style_of(word : String) -> String? {
  match words.get(word) {
    Some((style, _)) => Some(style)
    None => None
  }
}

///|
fn tokenize(stream : @mode.StringStream, state : SasState) -> String? {
  let ch = stream.next().unwrap_or("")
  // BLOCKCOMMENT
  if ch == "/" && stream.eat("*") is Some(_) {
    state.continue_comment = true
    return Some("comment")
  } else if state.continue_comment {
    // in comment block; comment ends at the beginning of the line
    if ch == "*" && stream.peek() == Some("/") {
      ignore(stream.next())
      state.continue_comment = false
    } else if stream.skip_to("*") {
      // comment is potentially later in line
      ignore(stream.skip_to("*"))
      ignore(stream.next())
      if stream.eat("/") is Some(_) {
        state.continue_comment = false
      }
    } else {
      stream.skip_to_end()
    }
    return Some("comment")
  }
  if ch == "*" && stream.column() == stream.indentation() {
    stream.skip_to_end()
    return Some("comment")
  }
  let peek = stream.peek().unwrap_or("undefined")
  let double_operator = ch + peek
  if (ch == "\"" || ch == "'") && state.continue_string is None {
    state.continue_string = Some(ch)
    return Some("string")
  } else if state.continue_string is Some(q) {
    if q == ch {
      state.continue_string = None
    } else if stream.skip_to(q) {
      // quote found on this line
      ignore(stream.next())
      state.continue_string = None
    } else {
      stream.skip_to_end()
    }
    return Some("string")
  } else if number_start_re.matches(ch) {
    // find numbers
    if ch == "." {
      ignore(stream.match_re(frac_re))
    } else if ch == "0" {
      if !stream.matches(hex_re) {
        ignore(stream.match_re(oct_re))
      }
    } else {
      ignore(stream.match_re(dec_re))
    }
    return Some("number")
  } else if double_op_re.matches(ch + peek) {
    // TWO SYMBOL TOKENS
    ignore(stream.next())
    return Some("operator")
  } else if double_operator_syms.contains(double_operator) {
    ignore(stream.next())
    if stream.peek() == Some(" ") {
      return Some("operator")
    }
  } else if single_op_re.matches(ch) {
    // SINGLE SYMBOL TOKENS
    return Some("operator")
  }
  // Matches one whole word -- even if the word is a character
  let mut word = if stream.matches(word_chars_re, consume=false) {
    let w = ch + stream.match_re(word_chars_re).unwrap().text()
    if amp_re.matches(w) {
      return Some("variable")
    }
    w
  } else {
    ch
  }
  // the word after DATA PROC or MACRO
  if state.nextword {
    ignore(stream.match_re(word_re))
    // match memname.libname
    if stream.peek() == Some(".") {
      ignore(stream.skip_to(" "))
    }
    state.nextword = false
    return Some("variable-2")
  }
  word = @js.to_lower(word)
  // Are we in a DATA Step?
  if state.in_data_step {
    if word == "run;" || stream.matches(run_re) {
      state.in_data_step = false
      return Some("builtin")
    }
    // variable formats
    if word != "" && stream.next() == Some(".") {
      // either a format or libname.memname
      if alnum_re.matches(stream.peek().unwrap_or("undefined")) {
        return Some("variable-2")
      } else {
        return Some("variable")
      }
    }
    // do we have a DATA Step keyword
    if word != "" &&
      (has_context(word, "inDataStep") || has_context(word, "ALL")) {
      // backup to the start of the word
      if stream.start < stream.pos {
        stream.back_up(stream.pos - stream.start)
      }
      // advance the length of the word and return
      for _ in 0..<word.length() {
        ignore(stream.next())
      }
      return style_of(word)
    }
  }
  // Are we in an Proc statement?
  if state.in_proc {
    if word == "run;" || word == "quit;" {
      state.in_proc = false
      return Some("builtin")
    }
    // do we have a proc keyword
    if word != "" && (has_context(word, "inProc") || has_context(word, "ALL")) {
      ignore(stream.match_re(word_re))
      return style_of(word)
    }
  }
  // Are we in a Macro statement?
  if state.in_macro {
    if word == "%mend" {
      if stream.peek() == Some(";") {
        ignore(stream.next())
      }
      state.in_macro = false
      return Some("builtin")
    }
    if word != "" && (has_context(word, "inMacro") || has_context(word, "ALL")) {
      ignore(stream.match_re(word_re))
      return style_of(word)
    }
    return Some("atom")
  }
  // Do we have Keywords specific words?
  if word != "" && words.contains(word) {
    // Negates the initial next()
    stream.back_up(1)
    // Actually move the stream
    ignore(stream.match_re(word_re))
    if word == "data" && !eq_re.matches(stream.peek().unwrap_or("undefined")) {
      state.in_data_step = true
      state.nextword = true
      return Some("builtin")
    }
    if word == "proc" {
      state.in_proc = true
      state.nextword = true
      return Some("builtin")
    }
    if word == "%macro" {
      state.in_macro = true
      state.nextword = true
      return Some("builtin")
    }
    if title_re.matches(word) {
      return Some("def")
    }
    if word == "footnote" {
      ignore(stream.eat_re(digit19_re))
      return Some("def")
    }
    // Returns their value as state in the prior define methods
    if state.in_data_step && has_context(word, "inDataStep") {
      return style_of(word)
    }
    if state.in_proc && has_context(word, "inProc") {
      return style_of(word)
    }
    if state.in_macro && has_context(word, "inMacro") {
      return style_of(word)
    }
    if has_context(word, "ALL") {
      return style_of(word)
    }
    return None
  }
  // Unrecognized syntax
  None
}

///|
impl @mode.ModeState for SasState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for SasState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  tokenize(stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sas", (_, _) => {
    @mode.Mode::new(
      "sas",
      _ => {
        let st : SasState = {
          in_data_step: false,
          in_proc: false,
          in_macro: false,
          nextword: false,
          continue_string: None,
          continue_comment: false,
        }
        st
      },
      block_comment_start="/*",
      block_comment_end="*/",
    )
  })
  @mode.define_mime("text/x-sas", @mode.ModeSpec::new("sas"))
}

///|
fn init {
  register()
}
