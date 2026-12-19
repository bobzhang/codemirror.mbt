///|
/// IDL, the Interactive Data Language, as a `Mode[Unit]`: no IDL token
/// continues past a line end (`$` continues a statement, not a token).
///
/// IDL is case-insensitive. Keywords, word operators (`eq`, `and`, `mod`)
/// and the built-in routines are matched in lowercase. The name after `pro`
/// or `function` is a function declaration, a procedure called at the start
/// of a line is a function, `!pi` is a built-in variable, a keyword argument
/// (`/nodata`, `title=`) is an attribute, and the name after `->` is a
/// method.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("idl", initial=(), tokenize_line~)
}

///|
/// The IDL mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let builtin_function : @syntax.Tag = function.add(Builtin)

///|
let builtin_variable : @syntax.Tag = variable.add(Builtin)

///|
fn is_keyword(word : String) -> Bool {
  word
  is ("begin"
  | "end"
  | "endcase"
  | "endelse"
  | "endfor"
  | "endforeach"
  | "endif"
  | "endrep"
  | "endswitch"
  | "endwhile"
  | "break"
  | "case"
  | "common"
  | "compile_opt"
  | "continue"
  | "do"
  | "else"
  | "for"
  | "foreach"
  | "forward_function"
  | "function"
  | "goto"
  | "if"
  | "inherits"
  | "of"
  | "on_error"
  | "on_ioerror"
  | "pro"
  | "repeat"
  | "return"
  | "switch"
  | "then"
  | "until"
  | "while")
}

///|
fn is_word_operator(word : String) -> Bool {
  word
  is ("and"
  | "or"
  | "xor"
  | "not"
  | "mod"
  | "eq"
  | "ne"
  | "lt"
  | "le"
  | "gt"
  | "ge")
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '$')
}

///|
fn word_end(line : StringView, start : Int32) -> Int32 {
  let mut i = start
  while i < line.length() && is_word(line[i]) {
    // A `$` that ends the line continues the statement.
    if line[i] == '$' && i + 1 == line.length() {
      break
    }
    i += 1
  }
  i
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// The last character before `at` that is not a space, if any.
fn previous(line : StringView, at : Int32) -> UInt16? {
  let mut i = at - 1
  while i >= 0 && line[i] is (' ' | '\t') {
    i -= 1
  }
  if i >= 0 {
    Some(line[i])
  } else {
    None
  }
}

///|
/// A string from `start`, its opening quote; a doubled quote is an escape.
fn quoted(line : StringView, start : Int32, sink : @syntax.TokenSink) -> Int32 {
  let quote = line[start]
  let n = line.length()
  let mut i = start + 1
  let mut run = start
  while i < n {
    if line[i] == quote {
      if i + 1 < n && line[i + 1] == quote {
        sink.push(run, i, string)
        sink.push(i, i + 2, escape)
        i += 2
        run = i
        continue
      }
      sink.push(run, i + 1, string)
      return i + 1
    }
    i += 1
  }
  sink.push(run, n, string)
  n
}

///|
fn tokenize_line(
  line : StringView,
  _state : Unit,
  sink : @syntax.TokenSink,
) -> Unit {
  let n = line.length()
  let first = skip_spaces(line, 0)
  // The name after `pro` or `function` is being declared.
  let mut declaring = false
  let mut i = first
  while i < n {
    let c = line[i]
    match c {
      ' ' | '\t' => i += 1
      ';' => {
        sink.push(i, n, comment)
        break
      }
      '\'' | '"' => {
        // `"17` is an octal number when no quote closes it as a string.
        let end = lexmatch line[i:] {
          (re"^\"[0-7]+[bBsSlLuU]*" as s, after=rest) =>
            if rest.contains("\"") {
              0
            } else {
              s.length()
            }
          _ => 0
        }
        if end > 0 {
          sink.push(i, i + end, number)
          i += end
        } else {
          i = quoted(line, i, sink)
        }
      }
      '0'..<='9' | '.' if c != '.' || (i + 1 < n && line[i + 1] is ('0'..<='9')) => {
        let end = lexmatch line[i:] with longest {
          (re"^0[xX][0-9a-fA-F]+([uU]?[bBsSlL]?[lL]?)" as s, after=_) =>
            s.length()
          (
            re"^([0-9]+\.?[0-9]*|\.[0-9]+)([eEdD][+\-]?[0-9]+)?([uU]?[bBsSlL]?[lL]?|[dDeE])?" as s,
            after=_,
          ) => s.length()
          _ => 1
        }
        sink.push(i, i + end, number)
        i += end
      }
      '!' if i + 1 < n && line[i + 1] is ('a'..<='z' | 'A'..<='Z' | '_') => {
        let end = word_end(line, i + 1)
        sink.push(i, end, builtin_variable)
        i = end
      }
      '/' if i + 1 < n &&
        line[i + 1] is ('a'..<='z' | 'A'..<='Z' | '_') &&
        previous(line, i) is Some(',' | '(') => {
        // A keyword flag: `plot, x, /nodata`.
        let end = word_end(line, i + 1)
        sink.push(i, end, attribute)
        i = end
      }
      'a'..<='z' | 'A'..<='Z' | '_' => {
        let end = word_end(line, i)
        let word = line[i:end].to_lower().to_owned()
        let after = skip_spaces(line, end)
        let next = if after < n { Some(line[after]) } else { None }
        let tag = if declaring && line[end:] is [':', ':', ..] {
          // `pro Class::method`: the class, then the method.
          type_
        } else if declaring {
          declaring = false
          function.add(Declaration)
        } else if is_keyword(word) {
          declaring = word is ("pro" | "function") && i == first
          keyword
        } else if is_word_operator(word) {
          operator
        } else if i >= 2 && line[i - 1] == '>' && line[i - 2] == '-' {
          function
        } else if i >= 1 && line[i - 1] == '.' {
          property
        } else if next == Some('=') &&
          !(after + 1 < n && line[after + 1] == '=') &&
          previous(line, i) is Some(',' | '(') {
          attribute
        } else if builtins.contains(word) {
          builtin_function
        } else if i == first && next is (Some(',') | None) {
          // A procedure call: `name, arguments`.
          function
        } else {
          variable
        }
        sink.push(i, end, tag)
        i = end
      }
      ':' if line[i:] is [':', ':', ..] => {
        // `pro Class::method`.
        sink.push(i, i + 2, punctuation)
        i += 2
      }
      '@' => {
        // `@file` includes a batch file.
        let mut j = i + 1
        while j < n && !(line[j] is (' ' | '\t' | ';')) {
          j += 1
        }
        sink.push(i, j, meta)
        i = j
      }
      '-' if line[i:] is ['-', '>', ..] => {
        sink.push(i, i + 2, operator)
        i += 2
      }
      '+'
      | '-'
      | '*'
      | '/'
      | '^'
      | '='
      | '<'
      | '>'
      | '#'
      | '~'
      | '?'
      | '&'
      | '|'
      | '$' => {
        sink.push(i, i + 1, operator)
        i += 1
      }
      '(' | ')' | '[' | ']' | '{' | '}' | ',' | '.' | ':' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      _ => i += 1
    }
  }
}
