// Shell mode (port of mode/shell/shell.js).

///|
using @js {type RegExp}

///|
fn re(s : String) -> RegExp {
  RegExp::new(s)
}

///|
let common_atoms : Array[String] = ["true", "false"]

///|
let common_keywords : Array[String] = [
  "if", "then", "do", "else", "elif", "while", "until", "for", "in", "esac", "fi",
  "fin", "fil", "done", "exit", "set", "unset", "export", "function",
]

///|
let common_commands : Array[String] = [
  "ab", "awk", "bash", "beep", "cat", "cc", "cd", "chown", "chmod", "chroot", "clear",
  "cp", "curl", "cut", "diff", "echo", "find", "gawk", "gcc", "get", "git", "grep",
  "hg", "kill", "killall", "ln", "ls", "make", "mkdir", "openssl", "mv", "nc", "nl",
  "node", "npm", "ping", "ps", "restart", "rm", "rmdir", "sed", "service", "sh",
  "shopt", "shred", "source", "sort", "sleep", "ssh", "start", "stop", "su", "sudo",
  "svn", "tee", "telnet", "top", "touch", "vi", "vim", "wall", "wc", "wget", "who",
  "write", "yes", "zsh",
]

///|
let words : Map[String, String] = {
  let m = Map([])
  for w in common_atoms {
    m[w] = "atom"
  }
  for w in common_keywords {
    m[w] = "keyword"
  }
  for w in common_commands {
    m[w] = "builtin"
  }
  m
}

///|
priv enum Tok {
  Str(String, String)
  StrStart(String, String)
  Dollar
  Heredoc(String)
}

///|
priv struct ShellState {
  tokens : Array[Tok]
}

///|
let heredoc_re : RegExp = re("^<-?\\s*['\"]?([^'\"]*)['\"]?")

///|
let digit_re : RegExp = re("\\d")

///|
let word_char_re : RegExp = re("\\w")

///|
let word_dash_re : RegExp = re("[\\w-]")

///|
let word_re : RegExp = re("\\w+")

///|
let quote_re : RegExp = re("['\"]")

///|
let dollar_open_re : RegExp = re("['\"({]")

///|
fn token_base(stream : @mode.StringStream, state : ShellState) -> String? {
  if stream.eat_space() {
    return None
  }
  let sol = stream.sol()
  let ch = stream.next().unwrap_or("")
  if ch == "\\" {
    ignore(stream.next())
    return None
  }
  if ch == "'" || ch == "\"" || ch == "`" {
    state.tokens.insert(0, Str(ch, if ch == "`" { "quote" } else { "string" }))
    return tokenize(stream, state)
  }
  if ch == "#" {
    if sol && stream.eat("!") is Some(_) {
      stream.skip_to_end()
      return Some("meta")
    }
    stream.skip_to_end()
    return Some("comment")
  }
  if ch == "$" {
    state.tokens.insert(0, Dollar)
    return tokenize(stream, state)
  }
  if ch == "+" || ch == "=" {
    return Some("operator")
  }
  if ch == "-" {
    ignore(stream.eat("-"))
    ignore(stream.eat_while_re(word_char_re))
    return Some("attribute")
  }
  if ch == "<" {
    if stream.match_str("<<") {
      return Some("operator")
    }
    match stream.match_re(heredoc_re) {
      Some(m) => {
        state.tokens.insert(0, Heredoc(m.group(1).unwrap_or("")))
        return Some("string-2")
      }
      None => ()
    }
  }
  if digit_re.matches(ch) {
    ignore(stream.eat_while_re(digit_re))
    if stream.eol() || !word_char_re.matches(stream.peek().unwrap_or("")) {
      return Some("number")
    }
  }
  ignore(stream.eat_while_re(word_dash_re))
  let cur = stream.current()
  if stream.peek() == Some("=") && word_re.matches(cur) {
    return Some("def")
  }
  words.get(cur)
}

///|
fn token_string(
  quote : String,
  style : String,
  stream : @mode.StringStream,
  state : ShellState,
) -> String? {
  let close = if quote == "(" {
    ")"
  } else if quote == "{" {
    "}"
  } else {
    quote
  }
  let mut escaped = false
  while stream.next() is Some(next) {
    if next == close && !escaped {
      ignore(state.tokens.remove(0))
      break
    } else if next == "$" &&
      !escaped &&
      quote != "'" &&
      stream.peek() != Some(close) {
      escaped = true
      stream.back_up(1)
      state.tokens.insert(0, Dollar)
      break
    } else if !escaped && quote != close && next == quote {
      state.tokens.insert(0, Str(quote, style))
      return tokenize(stream, state)
    } else if !escaped && quote_re.matches(next) && !quote_re.matches(quote) {
      state.tokens.insert(0, StrStart(next, "string"))
      stream.back_up(1)
      break
    }
    escaped = !escaped && next == "\\"
  }
  Some(style)
}

///|
fn token_dollar(stream : @mode.StringStream, state : ShellState) -> String? {
  if state.tokens.length() > 1 {
    ignore(stream.eat("$"))
  }
  let ch = stream.next().unwrap_or("")
  if dollar_open_re.matches(ch) {
    state.tokens[0] = Str(
      ch,
      if ch == "(" {
        "quote"
      } else if ch == "{" {
        "def"
      } else {
        "string"
      },
    )
    return tokenize(stream, state)
  }
  if !digit_re.matches(ch) {
    ignore(stream.eat_while_re(word_char_re))
  }
  ignore(state.tokens.remove(0))
  Some("def")
}

///|
fn tokenize(stream : @mode.StringStream, state : ShellState) -> String? {
  match state.tokens.get(0) {
    None => token_base(stream, state)
    Some(Str(q, style)) => token_string(q, style, stream, state)
    Some(StrStart(q, style)) => {
      state.tokens[0] = Str(q, style)
      ignore(stream.next())
      tokenize(stream, state)
    }
    Some(Dollar) => token_dollar(stream, state)
    Some(Heredoc(delim)) => {
      if stream.sol() && stream.string == delim {
        ignore(state.tokens.remove(0))
      }
      stream.skip_to_end()
      Some("string-2")
    }
  }
}

///|
impl @mode.ModeState for ShellState with fn copy(self) {
  { tokens: self.tokens.copy(), }
}

///|
impl @mode.ModeState for ShellState with fn token(self, stream) {
  tokenize(stream, self)
}

///|
impl @mode.ModeState for ShellState with fn get(self, key) {
  match key {
    "tokens" => Json::number(self.tokens.length().to_double())
    _ => Json::null()
  }
}

///|
pub fn shell_mode(
  _config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  @mode.Mode::new(
    "shell",
    _ => {
      let st : ShellState = { tokens: [], }
      st
    },
    line_comment="#",
    props={
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "fold": Json::string("brace"),
    },
  )
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for list in [common_atoms, common_keywords, common_commands] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "shell", hint)
  @mode.define_mode("shell", shell_mode)
  @mode.define_mime("text/x-sh", @mode.ModeSpec::new("shell"))
  @mode.define_mime("application/x-sh", @mode.ModeSpec::new("shell"))
}

///|
fn init {
  register()
}
