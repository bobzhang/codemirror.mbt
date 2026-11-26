// Oz mode (port of mode/oz/oz.js).

///|
using @js {type RegExp}

///|
fn word_regexp(words : Array[String]) -> RegExp {
  RegExp::new("^((" + words.join(")|(") + "))\\b")
}

///|
let single_operators : RegExp = RegExp::new("[\\^@!\\|<>#~\\.\\*\\-\\+\\\\/,=]")

///|
let double_operators : RegExp = RegExp::new(
  "(<-)|(:=)|(=<)|(>=)|(<=)|(<:)|(>:)|(=:)|(\\\\=)|(\\\\=:)|(!!)|(==)|(::)",
)

///|
let triple_operators : RegExp = RegExp::new("(:::)|(\\.\\.\\.)|(=<:)|(>=:)")

///|
let middle : Array[String] = [
  "in", "then", "else", "of", "elseof", "elsecase", "elseif", "catch", "finally",
  "with", "require", "prepare", "import", "export", "define", "do",
]

///|
let atoms : RegExp = word_regexp(["true", "false", "nil", "unit"])

///|
let common_keywords : RegExp = word_regexp([
  "andthen", "at", "attr", "declare", "feat", "from", "lex", "mod", "div", "mode",
  "orelse", "parser", "prod", "prop", "scanner", "self", "syn", "token",
])

///|
let opening_keywords : RegExp = word_regexp([
  "local", "proc", "fun", "case", "class", "if", "cond", "or", "dis", "choice", "not",
  "thread", "try", "raise", "lock", "for", "suchthat", "meth", "functor",
])

///|
let middle_keywords : RegExp = word_regexp(middle)

///|
let end_keywords : RegExp = word_regexp(["end"])

///|
let brace_re : RegExp = RegExp::new("[{}]")

///|
let number_start_re : RegExp = RegExp::new("[~\\d]")

///|
let digit_start_re : RegExp = RegExp::new("^[0-9]")

///|
let hex_re : RegExp = RegExp::new("^[xX][0-9a-fA-F]+")

///|
let number_re : RegExp = RegExp::new("^[0-9]*(\\.[0-9]+)?([eE][~+]?[0-9]+)?")

///|
let word_re : RegExp = RegExp::new("\\w")

///|
let class_name_re : RegExp = RegExp::new("([A-Z][A-Za-z0-9_]*)|(`.+`)")

///|
let meth_name_re : RegExp = RegExp::new("([a-zA-Z][A-Za-z0-9_]*)|(`.+`)")

///|
let fun_name_re : RegExp = RegExp::new("([A-Z][A-Za-z0-9_]*)|(`.+`)|\\$")

///|
let trim_re : RegExp = RegExp::new("^\\s+|\\s+$", flags="g")

///|
let empty_list_re : RegExp = RegExp::new("(\\[])")

///|
priv enum Tok {
  Base
  Class
  Meth
  FunProc
  Comment
  Str(String)
}

///|
priv struct OzState {
  indent_unit : Int32
  mut tokenize : Tok
  mut current_indent : Int32
  mut do_in_current_line : Bool
  mut has_passed_first_stage : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : OzState) -> String? {
  if stream.eat_space() {
    return None
  }
  // Brackets
  if stream.matches(brace_re) {
    return Some("bracket")
  }
  // Special [] keyword
  if stream.match_str("[]") {
    return Some("keyword")
  }
  // Operators
  if stream.matches(triple_operators) || stream.matches(double_operators) {
    return Some("operator")
  }
  // Atoms
  if stream.matches(atoms) {
    return Some("atom")
  }
  // Opening keywords
  match stream.match_re(opening_keywords) {
    Some(m) => {
      if !state.do_in_current_line {
        state.current_indent += 1
      } else {
        state.do_in_current_line = false
      }
      // Special matching for signatures
      match m.text() {
        "proc" | "fun" => state.tokenize = FunProc
        "class" => state.tokenize = Class
        "meth" => state.tokenize = Meth
        _ => ()
      }
      return Some("keyword")
    }
    None => ()
  }
  // Middle and other keywords
  if stream.matches(middle_keywords) || stream.matches(common_keywords) {
    return Some("keyword")
  }
  // End keywords
  if stream.matches(end_keywords) {
    state.current_indent -= 1
    return Some("keyword")
  }
  // Eat the next char for next comparisons
  let ch = stream.next().unwrap_or("")
  // Strings
  if ch == "\"" || ch == "'" {
    state.tokenize = Str(ch)
    return run(Str(ch), stream, state)
  }
  // Numbers
  if number_start_re.matches(ch) {
    if ch == "~" {
      if !digit_start_re.matches(stream.peek().unwrap_or("undefined")) {
        return None
      } else if (stream.next() == Some("0") && stream.matches(hex_re)) ||
        stream.matches(number_re) {
        return Some("number")
      }
    }
    if (ch == "0" && stream.matches(hex_re)) || stream.matches(number_re) {
      return Some("number")
    }
    return None
  }
  // Comments
  if ch == "%" {
    stream.skip_to_end()
    return Some("comment")
  } else if ch == "/" {
    if stream.eat("*") is Some(_) {
      state.tokenize = Comment
      return run(Comment, stream, state)
    }
  }
  // Single operators
  if single_operators.matches(ch) {
    return Some("operator")
  }
  // If nothing match, we skip the entire alphanumeric block
  ignore(stream.eat_while_re(word_re))
  Some("variable")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : OzState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Class => {
      if stream.eat_space() {
        return None
      }
      ignore(stream.match_re(class_name_re))
      state.tokenize = Base
      Some("variable-3")
    }
    Meth => {
      if stream.eat_space() {
        return None
      }
      ignore(stream.match_re(meth_name_re))
      state.tokenize = Base
      Some("def")
    }
    FunProc => {
      if stream.eat_space() {
        return None
      }
      if !state.has_passed_first_stage && stream.eat("{") is Some(_) {
        state.has_passed_first_stage = true
        Some("bracket")
      } else if state.has_passed_first_stage {
        ignore(stream.match_re(fun_name_re))
        state.has_passed_first_stage = false
        state.tokenize = Base
        Some("def")
      } else {
        state.tokenize = Base
        None
      }
    }
    Comment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if ch == "/" && maybe_end {
          state.tokenize = Base
          break
        }
        maybe_end = ch == "*"
      }
      Some("comment")
    }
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
      if end || !escaped {
        state.tokenize = Base
      }
      Some("string")
    }
  }
}

///|
impl @mode.ModeState for OzState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for OzState with fn token(self, stream) {
  if stream.sol() {
    self.do_in_current_line = false
  }
  run(self.tokenize, stream, self)
}

///|
impl @mode.ModeState for OzState with fn indent(self, text_after, _line) {
  let true_text = trim_re.replace(text_after, "")
  if end_keywords.matches(true_text) ||
    middle_keywords.matches(true_text) ||
    empty_list_re.matches(true_text) {
    return Some(self.indent_unit * (self.current_indent - 1))
  }
  if self.current_indent < 0 {
    return Some(0)
  }
  Some(self.current_indent * self.indent_unit)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("oz", (config, _) => {
    let all_closings = middle.copy()
    all_closings.push("end")
    @mode.Mode::new(
      "oz",
      _ => {
        let st : OzState = {
          indent_unit: config.indent_unit,
          tokenize: Base,
          current_indent: 0,
          do_in_current_line: false,
          has_passed_first_stage: false,
        }
        st
      },
      has_indent=true,
      electric_input=RegExp::new("[\\[\\]]|(" + all_closings.join("|") + ")$"),
      line_comment="%",
      block_comment_start="/*",
      block_comment_end="*/",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-oz", @mode.ModeSpec::new("oz"))
}

///|
fn init {
  register()
}
