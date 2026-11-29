// The PHP dialect of clike (the `phpConfig` of mode/php/php.js). The
// HTML-embedding "php" mode itself is in modes/php.

///|
/// The steps of the two interpolation sequences: patterns (regexp or
/// literal string) and their styles.
priv enum SeqPattern {
  Lit(String)
  Re(Matcher)
}

///|
let php_sequences : Array[Array[Array[(SeqPattern, String?)]]] = [
  // Array operator
  [
    [(Lit("["), None)],
    [
      (Re(php_index_number), Some("number")),
      (Re(php_variable), Some("variable-2")),
      (Re(php_index_word), Some("variable")),
    ],
    [(Lit("]"), None)],
  ],
  // Object operator
  [[(Lit("->"), None)], [(Re(php_member), Some("variable"))]],
]

///|
fn php_match_sequence(
  kind : Int32,
  step : Int32,
  closing : String,
  escapes : Bool,
  stream : Cursor,
  state : State,
) -> String? {
  let list = php_sequences[kind]
  if step >= list.length() {
    return php_string(stream, state, closing, true)
  }
  for pattern in list[step] {
    let (pat, style) = pattern
    let matched = match pat {
      Lit(s) => stream.match_str(s)
      Re(r) => stream.matches(r)
    }
    if matched {
      // The original drops `escapes` for the following steps.
      state.tokenize = Some(
        if step + 1 >= list.length() {
          PhpString(closing, true)
        } else {
          PhpSeq(kind, step + 1, closing, true)
        },
      )
      return style
    }
  }
  state.tokenize = Some(PhpString(closing, escapes))
  Some("string")
}

///|
fn php_string(
  stream : Cursor,
  state : State,
  closing : String,
  escapes : Bool,
) -> String? {
  // "Complex" syntax
  if (escapes && stream.match_str("${", consume=false)) ||
    stream.match_str("{$", consume=false) {
    state.tokenize = None
    return Some("string")
  }
  // Simple syntax
  if escapes && stream.matches(php_variable) {
    // After the variable name there may appear array or object operator.
    if stream.match_str("[", consume=false) {
      // Match array operator
      state.tokenize = Some(PhpSeq(0, 0, closing, escapes))
    }
    if stream.matches(php_object_access, consume=false) {
      // Match object operator
      state.tokenize = Some(PhpSeq(1, 0, closing, escapes))
    }
    return Some("variable-2")
  }
  let mut escaped = false
  // Normal string
  while !stream.eol() &&
        (
          escaped ||
          !escapes ||
          (
            !stream.match_str("{$", consume=false) &&
            !stream.matches(php_interpolation, consume=false)
          )
        ) {
    if !escaped && stream.match_str(closing) {
      state.tokenize = None
      ignore(state.tok_stack.pop())
      break
    }
    escaped = stream.next() == Some("\\") && !escaped
  }
  Some("string")
}

///|
fn php_skip_line_comment(stream : Cursor) -> Unit {
  while !stream.eol() && !stream.match_str("?>", consume=false) {
    ignore(stream.next())
  }
}

///|
fn php_dialect() -> Conf {
  dialect(
    keywords=words(php_keywords),
    block_keywords=words(
      "catch do else elseif for foreach if switch try while finally",
    ),
    def_keywords=words("class enum function interface namespace trait"),
    atoms=words(php_atoms),
    builtin=words(php_builtin),
    multi_line_strings=true,
    chars={
      "$": (stream, _state) => {
        ignore(stream.eat_while(php_identifier_char))
        Some(Some("variable-2"))
      },
      "<": (stream, state) => {
        match stream.match_length(heredoc_start) {
          Some(before) => {
            let quoted = stream.eat_if(quote_char)
            ignore(stream.eat_while(heredoc_word_char))
            let delim = stream.current_from(
              before + (if quoted is Some(_) { 2 } else { 1 }),
            )
            match quoted {
              Some(q) => ignore(stream.eat(q))
              None => ()
            }
            if delim != "" {
              state.tok_stack.push((delim, 0))
              state.tokenize = Some(PhpString(delim, quoted != Some("'")))
              return Some(Some("string"))
            }
          }
          None => ()
        }
        None
      },
      "#": (stream, _state) => {
        php_skip_line_comment(stream)
        Some(Some("comment"))
      },
      "/": (stream, _state) => {
        if stream.eat("/") is Some(_) {
          php_skip_line_comment(stream)
          return Some(Some("comment"))
        }
        None
      },
      "\"": (_stream, state) => {
        state.tok_stack.push(("\"", 0))
        state.tokenize = Some(PhpString("\"", true))
        Some(Some("string"))
      },
      "{": (_stream, state) => {
        match state.tok_stack.last() {
          Some((d, n)) =>
            state.tok_stack[state.tok_stack.length() - 1] = (d, n + 1)
          None => ()
        }
        None
      },
      "}": (_stream, state) => {
        match state.tok_stack.last() {
          Some((d, n)) => {
            state.tok_stack[state.tok_stack.length() - 1] = (d, n - 1)
            if n - 1 == 0 {
              state.tokenize = Some(PhpString(d, true))
            }
          }
          None => ()
        }
        None
      },
    },
  )
}
