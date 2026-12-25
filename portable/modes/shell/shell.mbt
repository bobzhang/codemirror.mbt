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
priv enum Phase {
  Quoted(UInt16, String)
  QuoteStart(UInt16)
  Dollar
  Heredoc(String)
}

///|
struct State {
  tokens : Array[Phase]
}

///|
/// Begin highlighting a shell script outside a quote or here-document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { tokens: [], }
}

///|
fn next(line : String, pos : Int32) -> Int32 {
  if pos < line.length() {
    pos + 1
  } else {
    pos
  }
}

///|
fn word_end(line : String, pos : Int32, dash~ : Bool = false) -> Int32 {
  if pos < 0 || pos >= line.length() {
    return pos
  }
  @lexer.take_while(line, pos, c => @lexer.ascii_word(c) || (dash && c == '-'))
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn word_style(line : String, start : Int32, end : Int32) -> String? {
  let from = slice_index(line, start)
  let until = slice_index(line, end)
  if until <= from {
    return None
  }
  if line.get(end) == Some('=') {
    for i in from..<until {
      if @lexer.ascii_word(line[i]) {
        return Some("def")
      }
    }
  }
  // Both raw boundaries must delimit an ASCII dictionary word. The editor may
  // start a token on either UTF-16 unit of a supplementary scalar.
  if line[from] is ('a'..<='z') && line[until - 1] is ('a'..<='z') {
    words.get(line[from:until].to_owned())
  } else {
    None
  }
}

///|
pub fn State::read_code_unit(
  self : State,
  line : String,
  start : Int32,
  token_start : Int32,
  sol : Bool,
) -> (Int32, String?) {
  let mut pos = start
  // A nested substitution can push many quote frames during a single token.
  // Tail transitions reuse this loop and the stack grows at its end.
  while true {
    match self.tokens.last() {
      Some(Heredoc(delimiter)) => {
        if sol && line == delimiter {
          ignore(self.tokens.pop())
        }
        return (line.length(), Some("string-2"))
      }
      Some(QuoteStart(quote)) => {
        self.tokens[self.tokens.length() - 1] = Quoted(quote, "string")
        pos = next(line, pos)
      }
      Some(Dollar) => {
        if self.tokens.length() > 1 && line.get(pos) == Some('$') {
          pos += 1
        }
        let c = line.get(pos)
        pos = next(line, pos)
        match c {
          Some('"' | '\'' | '(' | '{' as opener) => {
            let style = match opener {
              '(' => "quote"
              '{' => "def"
              _ => "string"
            }
            self.tokens[self.tokens.length() - 1] = Quoted(opener, style)
          }
          _ => {
            if !(c is Some('0'..<='9')) {
              pos = word_end(line, pos)
            }
            ignore(self.tokens.pop())
            return (pos, Some("def"))
          }
        }
      }
      Some(Quoted(quote, style)) => {
        let close : UInt16 = match quote {
          '(' => ')'
          '{' => '}'
          _ => quote
        }
        let mut escaped = false
        // Negative raw next() reads empty units until it reaches the buffer.
        pos = if pos < 0 { 0 } else { pos }
        while pos < line.length() {
          let before = pos
          let c = line[pos]
          pos += 1
          if !escaped {
            if c == close {
              ignore(self.tokens.pop())
              return (pos, Some(style))
            }
            if c == '$' && quote != '\'' && line.get(pos) != Some(close) {
              self.tokens.push(Dollar)
              return (before, Some(style))
            }
            if quote != close && c == quote {
              self.tokens.push(Quoted(quote, style))
              break
            }
            if c is ('\'' | '"') && !(quote is ('\'' | '"')) {
              self.tokens.push(QuoteStart(c))
              return (before, Some(style))
            }
          }
          escaped = !escaped && c == '\\'
        } nobreak {
          return (pos, Some(style))
        }
      }
      None => {
        let c = line.get(pos)
        let after = next(line, pos)
        match c {
          Some(c) if @tokenizer.is_space(c) =>
            return (@tokenizer.whitespace_end(line, pos), None)
          Some('\\') => return (next(line, after), None)
          Some('\'' | '"' | '`' as quote) => {
            self.tokens.push(
              Quoted(quote, if quote == '`' { "quote" } else { "string" }),
            )
            pos = after
          }
          Some('#') =>
            return (
              line.length(),
              Some(
                if sol && line.get(after) == Some('!') {
                  "meta"
                } else {
                  "comment"
                },
              ),
            )
          Some('$') => {
            self.tokens.push(Dollar)
            pos = after
          }
          Some('+' | '=') => return (after, Some("operator"))
          Some('-') => {
            let word = if line.get(after) == Some('-') {
              after + 1
            } else {
              after
            }
            return (word_end(line, word), Some("attribute"))
          }
          Some('<') if line.get(after) == Some('<') => {
            let mut from = after + 1
            if line.get(from) == Some('<') {
              return (from + 1, Some("operator"))
            }
            if line.get(from) == Some('-') {
              from += 1
            }
            from = @tokenizer.whitespace_end(line, from)
            if line.get(from) is Some('\'' | '"') {
              from += 1
            }
            let end = @lexer.take_while(line, from, u => !(u is ('\'' | '"')))
            self.tokens.push(Heredoc(line[from:end].to_owned()))
            return (
              if end < line.length() {
                end + 1
              } else {
                end
              },
              Some("string-2"),
            )
          }
          _ => {
            let mut end = after
            if c is Some('0'..<='9') {
              end = @lexer.take_while(line, after, c => c is ('0'..<='9'))
              if !(line.get(end) is Some(ch) && @lexer.ascii_word(ch)) {
                return (end, Some("number"))
              }
            }
            end = word_end(line, end, dash=true)
            return (end, word_style(line, token_start, end))
          }
        }
      }
    }
  } nobreak {
    abort("unreachable")
  }
}

///|
/// Highlight one shell input line, retaining quote and here-document state.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @shell.State::new().tokenize_line("echo ok")[0].style,
///     Some("builtin"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => {
    let (end, style) = self.read_code_unit(line, pos, pos, pos == 0)
    // An empty string token hands a substitution or nested quote to its
    // new top frame, which advances at the same position.
    if end == pos {
      self.read_code_unit(line, pos, pos, pos == 0)
    } else {
      (end, style)
    }
  })
}

///|
/// Highlight a shell script with line-relative UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@shell.tokenize("echo x\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let s = State::new()
  @tokenizer.lines(text).map(line => s.tokenize_line(line)).collect()
}

///|
/// Return the shell completion vocabulary in registration order.
pub fn hint_words() -> Iter[String] {
  common_atoms
  .iter()
  .concat(common_keywords.iter())
  .concat(common_commands.iter())
}

///|
/// Number of active quoting and substitution frames.
pub fn State::depth(self : State) -> Int32 {
  self.tokens.length()
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { tokens: self.tokens.copy(), }
}
