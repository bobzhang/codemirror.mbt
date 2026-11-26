// Crystal mode (port of mode/crystal/crystal.js).

///|
using @js {type RegExp}

///|
fn word_regexp(words : Array[String], end~ : Bool = false) -> RegExp {
  RegExp::new(
    (if end { "" } else { "^" }) +
    "(?:" +
    words.join("|") +
    ")" +
    (if end { "$" } else { "\\b" }),
  )
}

///|
let operators : RegExp = RegExp::new("^(?:[-+/%|&^]|\\*\\*?|[<>]{2})")

///|
let conditional_operators : RegExp = RegExp::new(
  "^(?:[=!]~|===|<=>|[<>=!]=?|[|&]{2}|~)",
)

///|
let indexing_operators : RegExp = RegExp::new("^(?:\\[\\][?=]?)")

///|
let another_operators : RegExp = RegExp::new("^(?:\\.(?:\\.{2})?|->|[?:])")

///|
let idents : RegExp = RegExp::new(
  "^[a-z_\\u009F-\\uFFFF][a-zA-Z0-9_\\u009F-\\uFFFF]*",
)

///|
let types : RegExp = RegExp::new(
  "^[A-Z_\\u009F-\\uFFFF][a-zA-Z0-9_\\u009F-\\uFFFF]*",
)

///|
let keywords : RegExp = word_regexp([
  "abstract", "alias", "as", "asm", "begin", "break", "case", "class", "def", "do",
  "else", "elsif", "end", "ensure", "enum", "extend", "for", "fun", "if", "include",
  "instance_sizeof", "lib", "macro", "module", "next", "of", "out", "pointerof",
  "private", "protected", "rescue", "return", "require", "select", "sizeof", "struct",
  "super", "then", "type", "typeof", "uninitialized", "union", "unless", "until",
  "when", "while", "with", "yield", "__DIR__", "__END_LINE__", "__FILE__", "__LINE__",
])

///|
let atom_words : RegExp = word_regexp(["true", "false", "nil", "self"])

///|
let indent_keywords : RegExp = word_regexp([
  "def", "fun", "macro", "class", "module", "struct", "lib", "enum", "union", "do",
  "for",
])

///|
let indent_expression_keywords : RegExp = word_regexp([
  "if", "unless", "case", "while", "until", "begin", "then",
])

///|
let dedent_keywords_array : Array[String] = [
  "end", "else", "elsif", "rescue", "ensure",
]

///|
let dedent_keywords : RegExp = word_regexp(dedent_keywords_array)

///|
let dedent_punctuals_array : Array[String] = ["\\)", "\\}", "\\]"]

///|
let dedent_punctuals : RegExp = RegExp::new(
  "^(?:" + dedent_punctuals_array.join("|") + ")$",
)

///|
fn matching(s : String) -> String? {
  match s {
    "[" => Some("]")
    "{" => Some("}")
    "(" => Some(")")
    "<" => Some(">")
    _ => None
  }
}

///|
let q_mark_re : RegExp = RegExp::new("[?!]")

///|
let pct_delim_re : RegExp = RegExp::new("^%([^\\w\\s=])")

///|
let macro_var_re : RegExp = RegExp::new(
  "^%[a-zA-Z_\\u009F-\\uFFFF][\\w\\u009F-\\uFFFF]*",
)

///|
let heredoc_re : RegExp = RegExp::new("^<<-('?)([A-Z]\\w*)\\1")

///|
let char_re : RegExp = RegExp::new(
  "^(?:[^']|\\\\(?:[befnrtv0'\"]|[0-7]{3}|u(?:[0-9a-fA-F]{4}|\\{[0-9a-fA-F]{1,6}\\})))",
)

///|
let hex_re : RegExp = RegExp::new("^[0-9a-fA-F_]+")

///|
let oct_re : RegExp = RegExp::new("^[0-7_]+")

///|
let bin_re : RegExp = RegExp::new("^[01_]+")

///|
let digit_re : RegExp = RegExp::new("^\\d")

///|
let number_rest_re : RegExp = RegExp::new(
  "^[\\d_]*(?:\\.[\\d_]+)?(?:[eE][+-]?\\d+)?",
)

///|
let open_re : RegExp = RegExp::new("[({[]")

///|
let indent_trim_re : RegExp = RegExp::new(
  "^\\s*(?:\\{%)?\\s*|\\s*(?:%\\})?\\s*$",
  flags="g",
)

///|
priv enum Tok {
  Base
  Nest(String, String?, String?, Bool)
  Macro(String, String, Bool)
  MacroDef
  FollowIdent
  FollowType
  Quote(String?, String, Bool)
  HereDoc(String, Bool)
}

///|
priv struct CrState {
  indent_unit : Int32
  tokenize : Array[Tok]
  mut current_indent : Int32
  mut last_token : String?
  mut last_style : String?
  blocks : Array[String]
}

///|
fn chain(tok : Tok, stream : @mode.StringStream, state : CrState) -> String? {
  state.tokenize.push(tok)
  run(tok, stream, state)
}

///|
fn set_top(state : CrState, tok : Tok) -> Unit {
  state.tokenize[state.tokenize.length() - 1] = tok
}

///|
fn token_base(stream : @mode.StringStream, state : CrState) -> String? {
  if stream.eat_space() {
    return None
  }
  // Macros
  if state.last_token != Some("\\") && stream.match_str("{%", consume=false) {
    return chain(Macro("%", "%", false), stream, state)
  }
  if state.last_token != Some("\\") && stream.match_str("{{", consume=false) {
    return chain(Macro("{", "}", false), stream, state)
  }
  // Comments
  if stream.peek() == Some("#") {
    stream.skip_to_end()
    return Some("comment")
  }
  // Variables and keywords
  if stream.matches(idents) {
    ignore(stream.eat_re(q_mark_re))
    let matched = stream.current()
    if stream.eat(":") is Some(_) {
      return Some("atom")
    } else if state.last_token == Some(".") {
      return Some("property")
    } else if keywords.matches(matched) {
      if indent_keywords.matches(matched) {
        if !(matched == "fun" && state.blocks.contains("lib")) &&
          !(matched == "def" && state.last_token == Some("abstract")) {
          state.blocks.push(matched)
          state.current_indent += 1
        }
      } else if (
          state.last_style == Some("operator") || state.last_style is None
        ) &&
        indent_expression_keywords.matches(matched) {
        state.blocks.push(matched)
        state.current_indent += 1
      } else if matched == "end" {
        ignore(state.blocks.pop())
        state.current_indent -= 1
      }
      match matched {
        "def" | "fun" => state.tokenize.push(FollowIdent)
        "macro" => state.tokenize.push(MacroDef)
        "class" | "module" | "struct" | "lib" | "enum" | "union" =>
          state.tokenize.push(FollowType)
        _ => ()
      }
      return Some("keyword")
    } else if atom_words.matches(matched) {
      return Some("atom")
    }
    return Some("variable")
  }
  // Class variables and instance variables or attributes
  if stream.eat("@") is Some(_) {
    if stream.peek() == Some("[") {
      return chain(Nest("[", Some("]"), Some("meta"), false), stream, state)
    }
    ignore(stream.eat("@"))
    ignore(stream.matches(idents) || stream.matches(types))
    return Some("variable-2")
  }
  // Constants and types
  if stream.matches(types) {
    return Some("tag")
  }
  // Symbols or ':' operator
  if stream.eat(":") is Some(_) {
    if stream.eat("\"") is Some(_) {
      return chain(Quote(Some("\""), "atom", false), stream, state)
    } else if stream.matches(idents) ||
      stream.matches(types) ||
      stream.matches(operators) ||
      stream.matches(conditional_operators) ||
      stream.matches(indexing_operators) {
      return Some("atom")
    }
    ignore(stream.eat(":"))
    return Some("operator")
  }
  // Strings
  if stream.eat("\"") is Some(_) {
    return chain(Quote(Some("\""), "string", true), stream, state)
  }
  // Strings or regexps or macro variables or '%' operator
  if stream.peek() == Some("%") {
    let mut style = "string"
    let mut embed = true
    let mut delim : String? = None
    if stream.match_str("%r") {
      // Regexps
      style = "string-2"
      delim = stream.next()
    } else if stream.match_str("%w") {
      embed = false
      delim = stream.next()
    } else if stream.match_str("%q") {
      embed = false
      delim = stream.next()
    } else {
      match stream.match_re(pct_delim_re) {
        Some(m) => delim = m.group(1)
        None =>
          if stream.matches(macro_var_re) {
            // Macro variables
            return Some("meta")
          } else if stream.eat("%") is Some(_) {
            // '%' operator
            return Some("operator")
          }
      }
    }
    match delim {
      Some(d) =>
        match matching(d) {
          Some(m) => delim = Some(m)
          None => ()
        }
      None => ()
    }
    return chain(Quote(delim, style, embed), stream, state)
  }
  // Here Docs
  match stream.match_re(heredoc_re) {
    Some(m) => {
      let q = m.group(1).unwrap_or("")
      return chain(HereDoc(m.group(2).unwrap_or(""), q == ""), stream, state)
    }
    None => ()
  }
  // Characters
  if stream.eat("'") is Some(_) {
    ignore(stream.matches(char_re))
    ignore(stream.eat("'"))
    return Some("atom")
  }
  // Numbers
  if stream.eat("0") is Some(_) {
    if stream.eat("x") is Some(_) {
      ignore(stream.matches(hex_re))
    } else if stream.eat("o") is Some(_) {
      ignore(stream.matches(oct_re))
    } else if stream.eat("b") is Some(_) {
      ignore(stream.matches(bin_re))
    }
    return Some("number")
  }
  if stream.eat_re(digit_re) is Some(_) {
    ignore(stream.matches(number_rest_re))
    return Some("number")
  }
  // Operators
  if stream.matches(operators) {
    ignore(stream.eat("=")) // Operators can follow assign symbol.
    return Some("operator")
  }
  if stream.matches(conditional_operators) || stream.matches(another_operators) {
    return Some("operator")
  }
  // Parens and braces
  match stream.match_re(open_re, consume=false) {
    Some(m) => {
      let matched = m.text()
      return chain(Nest(matched, matching(matched), None, false), stream, state)
    }
    None => ()
  }
  // Escapes
  if stream.eat("\\") is Some(_) {
    ignore(stream.next())
    return Some("meta")
  }
  ignore(stream.next())
  None
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : CrState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Nest(begin, end, style, started) => {
      if !started && stream.match_str(begin) {
        set_top(state, Nest(begin, end, style, true))
        state.current_indent += 1
        return style
      }
      let mut next_style = token_base(stream, state)
      if Some(stream.current()) == end {
        ignore(state.tokenize.pop())
        state.current_indent -= 1
        next_style = style
      }
      next_style
    }
    Macro(begin, end, started) => {
      if !started && stream.match_str("{" + begin) {
        state.current_indent += 1
        set_top(state, Macro(begin, end, true))
        return Some("meta")
      }
      if stream.match_str(end + "}") {
        state.current_indent -= 1
        ignore(state.tokenize.pop())
        return Some("meta")
      }
      token_base(stream, state)
    }
    MacroDef => {
      if stream.eat_space() {
        return None
      }
      match stream.match_re(idents) {
        Some(m) => {
          if m.text() == "def" {
            return Some("keyword")
          }
          ignore(stream.eat_re(q_mark_re))
        }
        None => ()
      }
      ignore(state.tokenize.pop())
      Some("def")
    }
    FollowIdent => {
      if stream.eat_space() {
        return None
      }
      if stream.matches(idents) {
        ignore(stream.eat_re(q_mark_re))
      } else {
        ignore(
          stream.matches(operators) ||
          stream.matches(conditional_operators) ||
          stream.matches(indexing_operators),
        )
      }
      ignore(state.tokenize.pop())
      Some("def")
    }
    FollowType => {
      if stream.eat_space() {
        return None
      }
      ignore(stream.matches(types))
      ignore(state.tokenize.pop())
      Some("def")
    }
    Quote(end, style, embed) => {
      let mut escaped = false
      while stream.peek() is Some(_) {
        if !escaped {
          if stream.match_str("{%", consume=false) {
            state.tokenize.push(Macro("%", "%", false))
            return Some(style)
          }
          if stream.match_str("{{", consume=false) {
            state.tokenize.push(Macro("{", "}", false))
            return Some(style)
          }
          if embed && stream.match_str("#{", consume=false) {
            state.tokenize.push(Nest("#{", Some("}"), Some("meta"), false))
            return Some(style)
          }
          let ch = stream.next()
          if ch == end {
            ignore(state.tokenize.pop())
            return Some(style)
          }
          escaped = embed && ch == Some("\\")
        } else {
          ignore(stream.next())
          escaped = false
        }
      }
      Some(style)
    }
    HereDoc(phrase, embed) => {
      if stream.sol() {
        ignore(stream.eat_space())
        if stream.match_str(phrase) {
          ignore(state.tokenize.pop())
          return Some("string")
        }
      }
      let mut escaped = false
      while stream.peek() is Some(_) {
        if !escaped {
          if stream.match_str("{%", consume=false) {
            state.tokenize.push(Macro("%", "%", false))
            return Some("string")
          }
          if stream.match_str("{{", consume=false) {
            state.tokenize.push(Macro("{", "}", false))
            return Some("string")
          }
          if embed && stream.match_str("#{", consume=false) {
            state.tokenize.push(Nest("#{", Some("}"), Some("meta"), false))
            return Some("string")
          }
          escaped = stream.next() == Some("\\") && embed
        } else {
          ignore(stream.next())
          escaped = false
        }
      }
      Some("string")
    }
  }
}

///|
impl @mode.ModeState for CrState with fn copy(self) {
  { ..self, tokenize: self.tokenize.copy(), blocks: self.blocks.copy(), }
}

///|
impl @mode.ModeState for CrState with fn token(self, stream) {
  let state = self
  let style = run(state.tokenize[state.tokenize.length() - 1], stream, state)
  let token = stream.current()
  match style {
    Some(s) if s != "comment" => {
      state.last_token = Some(token)
      state.last_style = style
    }
    _ => ()
  }
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("crystal", (config, _) => {
    let unit = config.indent_unit
    @mode.Mode::new(
      "crystal",
      _ => {
        let st : CrState = {
          indent_unit: unit,
          tokenize: [Base],
          current_indent: 0,
          last_token: None,
          last_style: None,
          blocks: [],
        }
        st
      },
      has_indent=true,
      electric_input=word_regexp(
        [..dedent_punctuals_array, ..dedent_keywords_array],
        end=true,
      ),
      line_comment="#",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-crystal", @mode.ModeSpec::new("crystal"))
}

///|
fn init {
  register()
}

///|
impl @mode.ModeState for CrState with fn indent(self, text_after, _line) {
  let text_after = indent_trim_re.replace(text_after, "")
  if dedent_keywords.matches(text_after) || dedent_punctuals.matches(text_after) {
    return Some(self.indent_unit * (self.current_indent - 1))
  }
  Some(self.indent_unit * self.current_indent)
}
