// The PHP dialect of clike (the `phpConfig` of mode/php/php.js). The
// HTML-embedding "php" mode itself is in modes/php.

///|
let php_var_re : RegExp = re("^\\$[a-zA-Z_][a-zA-Z0-9_]*")

///|
let php_obj_op_re : RegExp = re("^->\\w")

///|
let php_interp_re : RegExp = re("^(\\$[a-zA-Z_][a-zA-Z0-9_]*|\\$\\{)")

///|
/// The steps of the two interpolation sequences: patterns (regexp or
/// literal string) and their styles.
priv enum SeqPattern {
  Lit(String)
  Re(RegExp)
}

///|
let php_sequences : Array[Array[Array[(SeqPattern, String?)]]] = [
  // Array operator
  [
    [(Lit("["), None)],
    [
      (Re(re("^\\d[\\w\\.]*")), Some("number")),
      (Re(re("^\\$[a-zA-Z_][a-zA-Z0-9_]*")), Some("variable-2")),
      (Re(re("^[\\w\\$]+")), Some("variable")),
    ],
    [(Lit("]"), None)],
  ],
  // Object operator
  [[(Lit("->"), None)], [(Re(re("^[\\w]+")), Some("variable"))]],
]

///|
fn php_match_sequence(
  kind : Int32,
  step : Int32,
  closing : String,
  escapes : Bool,
  stream : @mode.StringStream,
  state : CState,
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
  stream : @mode.StringStream,
  state : CState,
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
  if escapes && stream.matches(php_var_re) {
    // After the variable name there may appear array or object operator.
    if stream.match_str("[", consume=false) {
      // Match array operator
      state.tokenize = Some(PhpSeq(0, 0, closing, escapes))
    }
    if stream.matches(php_obj_op_re, consume=false) {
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
            !stream.matches(php_interp_re, consume=false)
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
let heredoc_start_re : RegExp = re("^<<\\s*")

///|
let quote_char_re : RegExp = re("['\"]")

///|
let heredoc_word_re : RegExp = re("[\\w\\.]")

///|
let php_ident_re : RegExp = re("[\\w\\$_]")

///|
fn php_skip_line_comment(stream : @mode.StringStream) -> Unit {
  while !stream.eol() && !stream.match_str("?>", consume=false) {
    ignore(stream.next())
  }
}

///|
fn php_dialect() -> Dialect {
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
        ignore(stream.eat_while_re(php_ident_re))
        Some(Some("variable-2"))
      },
      "<": (stream, state) => {
        match stream.match_re(heredoc_start_re) {
          Some(before) => {
            let quoted = stream.eat_re(quote_char_re)
            ignore(stream.eat_while_re(heredoc_word_re))
            let cur = stream.current()
            let delim = @js.str_slice(
              cur,
              before.text().length() + (if quoted is Some(_) { 2 } else { 1 }),
              cur.length(),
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

///|
fn register_php() -> Unit {
  let hint = JsVal::array()
  for list in [php_keywords, php_atoms, php_builtin] {
    for w in @js.str_split(list, " ") {
      hint.push(JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "php", hint)
  @mode.register_helper("wordChars", "php", re("[\\w$]").to_jsval())
  @mode.define_mime("text/x-php", {
    name: "clike",
    options: {
      "dialect": Json::string("php"),
      "helperType": Json::string("php"),
    },
  })
}
