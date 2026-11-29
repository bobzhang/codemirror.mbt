// The clike dialects (MIME types) and the mode factory.

///|
fn dialect(
  keywords? : Words,
  types? : Words,
  builtin? : Words,
  block_keywords? : Words,
  def_keywords? : Words,
  atoms? : Words,
  chars? : Map[String, (Cursor, State) -> String??],
  token_hook? : (Cursor, State, String?) -> String??,
  indent_hook? : (State, Ctx, String, Int32) -> Int32?,
  multi_line_strings~ : Bool = false,
  indent_statements~ : Bool = true,
  namespace_separator? : String,
  is_punctuation_char? : UnitRule,
  number_start? : UnitRule,
  number? : Matcher,
  is_operator_char? : UnitRule,
  is_identifier_char? : UnitRule,
  is_reserved_identifier? : (String) -> Bool,
  type_first_definitions~ : Bool = false,
  style_defs~ : Bool = true,
  dont_indent_statements? : (String) -> Bool,
) -> Conf {
  {
    indent_unit: 2,
    statement_indent_unit: 2,
    dont_align_calls: false,
    allman_indentation: false,
    cur_punc: None,
    is_def_keyword: false,
    keywords: keywords.unwrap_or(no_words()),
    types: types.unwrap_or(no_words()),
    builtin: builtin.unwrap_or(no_words()),
    block_keywords: block_keywords.unwrap_or(no_words()),
    def_keywords: def_keywords.unwrap_or(no_words()),
    atoms: atoms.unwrap_or(no_words()),
    hooks: {
      chars: chars.unwrap_or(Map([])),
      token: token_hook,
      indent: indent_hook,
    },
    multi_line_strings,
    indent_statements,
    namespace_separator,
    is_punctuation_char: is_punctuation_char.unwrap_or(default_punctuation),
    number_start: number_start.unwrap_or(default_number_start),
    number: number.unwrap_or(default_number),
    is_operator_char: is_operator_char.unwrap_or(default_operator),
    is_identifier_char: is_identifier_char.unwrap_or(default_identifier),
    is_reserved_identifier,
    type_first_definitions,
    style_defs,
    dont_indent_statements,
  }
}

// ---- Shared hooks -------------------------------------------------------------

///|
fn c_types(identifier : String) -> Bool {
  match basic_c_words {
    Set(m) =>
      m.contains(identifier) ||
      (
        identifier.length() > 2 &&
        identifier.has_suffix("_t") &&
        !line_break(identifier[identifier.length() - 3])
      )
    _ => false
  }
}

///|
let basic_c_words : Words = words(basic_c_types)

///|
let basic_objc_words : Words = words(basic_objc_types)

///|
fn objc_types(identifier : String) -> Bool {
  c_types(identifier) || basic_objc_words.contains(identifier)
}

///|
fn cpp_hook(stream : Cursor, state : State) -> String?? {
  if !state.start_of_line {
    return None
  }
  let mut next = None
  while stream.peek() is Some(ch) {
    if ch == "\\" && stream.matches(last_nonbreak_unit) {
      next = Some(CppLine)
      break
    } else if ch == "/" && stream.matches(comment_start, consume=false) {
      break
    }
    ignore(stream.next())
  }
  state.tokenize = next
  Some(Some("meta"))
}

///|
fn pointer_hook(_stream : Cursor, state : State) -> String?? {
  if state.prev_token == Some("type") {
    Some(Some("type"))
  } else {
    None
  }
}

///|
/// For C and C++ (and ObjC): identifiers starting with __ or _ followed by
/// a capital letter are reserved for the compiler.
fn c_is_reserved_identifier(token : String) -> Bool {
  if token.length() < 2 {
    return false
  }
  if token[0] != '_' {
    return false
  }
  token[1] == '_' || has_lowercase(token, 1)
}

///|
fn cpp14_literal(stream : Cursor, _state : State) -> String?? {
  ignore(stream.eat_while(cpp14_literal_char))
  Some(Some("number"))
}

///|
fn cpp11_string_hook(stream : Cursor, state : State) -> String?? {
  stream.back_up(1)
  // Raw strings.
  if stream.matches(raw_prefix) {
    match stream.raw_delimiter() {
      None => return None
      Some(m) => {
        state.cpp11_raw_string_delim = m
        state.tokenize = Some(RawString)
        return Some(token_raw_string(stream, state))
      }
    }
  }
  // Unicode strings/chars.
  if stream.matches(unicode_prefix) {
    if stream.matches(quote_prefix, consume=false) {
      return Some(Some("string"))
    }
    return None
  }
  // Ignore this hook.
  ignore(stream.next())
  None
}

///|
fn cpp_looks_like_constructor(word : String) -> Bool {
  let mut end = word.length()
  let last = end
  while end > 0 && @lexer.ascii_word(word[end - 1]) {
    end -= 1
  }
  if end == last {
    return false
  }
  let right = end
  if end > 0 && word[end - 1] == '~' {
    end -= 1
  }
  if end < 2 || word[end - 2] != ':' || word[end - 1] != ':' {
    return false
  }
  end -= 2
  let left_end = end
  while end > 0 && @lexer.ascii_word(word[end - 1]) {
    end -= 1
  }
  left_end - end == last - right &&
  word.unsafe_range_equal(start=end, word, other_start=right, len=last - right)
}

///|
/// C#-style strings where "" escapes a quote.
fn token_at_string(stream : Cursor, state : State) -> String? {
  while stream.next() is Some(next) {
    if next == "\"" && stream.eat("\"") is None {
      state.tokenize = None
      break
    }
  }
  Some("string")
}

///|
/// C++11 raw string literal is <prefix>"<delim>( anything )<delim>", where
/// <delim> can be a string up to 16 characters long.
fn token_raw_string(stream : Cursor, state : State) -> String? {
  let start = slice_index(stream.line, stream.pos)
  let close = ")" + state.cpp11_raw_string_delim + "\""
  let mut i = start
  while i < stream.line.length() && !line_break(stream.line[i]) {
    if starts(stream.line, i, close) {
      stream.pos += i + close.length() - start
      state.tokenize = None
      return Some("string")
    }
    i += 1
  }
  stream.skip_to_end()
  Some("string")
}

///|
fn token_triple_string(stream : Cursor, state : State) -> String? {
  let mut escaped = false
  while !stream.eol() {
    if !escaped && stream.match_str("\"\"\"") {
      state.tokenize = None
      break
    }
    escaped = stream.next() == Some("\\") && !escaped
  }
  Some("string")
}

///|
fn token_nested_comment(
  depth : Int32,
  stream : Cursor,
  state : State,
) -> String? {
  let mut nesting = depth
  while stream.next() is Some(ch) {
    if ch == "*" && stream.eat("/") is Some(_) {
      nesting -= 1
      if nesting == 0 {
        break
      }
    } else if ch == "/" && stream.eat("*") is Some(_) {
      nesting += 1
    }
  }
  state.tokenize = if nesting == 0 {
    None
  } else {
    Some(NestedComment(nesting))
  }
  Some("comment")
}

///|
fn nested_comment_hook(stream : Cursor, state : State) -> String?? {
  if stream.eat("*") is None {
    return None
  }
  state.tokenize = Some(NestedComment(1))
  Some(token_nested_comment(1, stream, state))
}

///|
fn annotation_hook(stream : Cursor, _state : State) -> String?? {
  ignore(stream.eat_while(meta_word_char))
  Some(Some("meta"))
}

///|
fn token_kotlin_string(
  triple : Bool,
  stream : Cursor,
  state : State,
) -> String? {
  let mut escaped = false
  let mut end = false
  while !stream.eol() {
    if !triple && !escaped && stream.match_str("\"") {
      end = true
      break
    }
    if triple && stream.match_str("\"\"\"") {
      end = true
      break
    }
    let next = stream.next()
    if !escaped && next == Some("$") && stream.match_str("{") {
      ignore(stream.skip_to("}"))
    }
    escaped = !escaped && next == Some("\\") && !triple
  }
  if end || !triple {
    state.tokenize = None
  }
  Some("string")
}

///|
fn token_ceylon_string(ty : String, stream : Cursor, state : State) -> String? {
  let mut escaped = false
  let mut end = false
  while !stream.eol() {
    if !escaped &&
      stream.match_str("\"") &&
      (ty == "single" || stream.match_str("\"\"")) {
      end = true
      break
    }
    if !escaped && stream.match_str("``") {
      state.ceylon_resume.val = Some(CeylonString(ty))
      end = true
      break
    }
    let next = stream.next()
    escaped = ty == "single" && !escaped && next == Some("\\")
  }
  if end {
    state.tokenize = None
  }
  Some("string")
}

///|
fn cpp_token_hook(stream : Cursor, state : State, style : String?) -> String?? {
  if style == Some("variable") &&
    stream.peek() == Some("(") &&
    (
      state.prev_token == Some(";") ||
      state.prev_token is None ||
      state.prev_token == Some("}")
    ) &&
    cpp_looks_like_constructor(stream.current()) {
    Some(Some("def"))
  } else {
    None
  }
}

///|
fn cpp_chars(
  base : Map[String, (Cursor, State) -> String??],
) -> Map[String, (Cursor, State) -> String??] {
  let m = base.copy()
  for c in ["u", "U", "L", "R"] {
    m[c] = cpp11_string_hook
  }
  for d in 0..<=9 {
    m[d.to_string()] = cpp14_literal
  }
  m
}

///|
fn kotlin_indent(
  state : State,
  ctx : Ctx,
  text_after : String,
  indent_unit : Int32,
) -> Int32? {
  let first_char = first_text(text_after)
  let pt = state.prev_token
  if (pt == Some("}") || pt == Some(")")) && text_after == "" {
    return Some(state.indented)
  }
  if (pt == Some("operator") && text_after != "}" && state.context.type_ != "}") ||
    (pt == Some("variable") && first_char == ".") ||
    ((pt == Some("}") || pt == Some(")")) && first_char == ".") {
    return Some(indent_unit * 2 + ctx.indented)
  }
  if ctx.align == Some(true) && ctx.type_ == "}" {
    return Some(
      ctx.indented +
      (if state.context.type_ == first_char { 0 } else { indent_unit }),
    )
  }
  None
}

///|
let dialects : Map[String, Conf] = {
  let c_chars : Map[String, (Cursor, State) -> String??] = {
    "#": cpp_hook,
    "*": pointer_hook,
  }
  {
    "c": dialect(
      keywords=words(c_keywords),
      types=Pred(c_types),
      block_keywords=words(c_block_keywords),
      def_keywords=words(c_def_keywords),
      type_first_definitions=true,
      atoms=words(c_atoms),
      is_reserved_identifier=c_is_reserved_identifier,
      chars=c_chars,
    ),
    "cpp": dialect(
      keywords=words(cpp_keywords),
      types=Pred(c_types),
      block_keywords=words(cpp_block_keywords),
      def_keywords=words(cpp_def_keywords),
      type_first_definitions=true,
      atoms=words(cpp_atoms),
      dont_indent_statements=s => s == "template",
      is_identifier_char=(s, p) => {
        default_identifier(s, p) || s.get(p) == Some('~')
      },
      is_reserved_identifier=c_is_reserved_identifier,
      chars=cpp_chars(c_chars),
      token_hook=cpp_token_hook,
      namespace_separator="::",
    ),
    "java": dialect(
      keywords=words(java_keywords),
      types=words(java_types),
      block_keywords=words(java_block_keywords),
      def_keywords=words(java_def_keywords),
      type_first_definitions=true,
      atoms=words(java_atoms),
      number=java_number,
      chars={
        "@": (stream, state) => {
          // Don't match the @interface keyword.
          if stream.match_str("interface", consume=false) {
            return None
          }
          annotation_hook(stream, state)
        },
        "\"": (stream, state) => {
          if !stream.matches(triple_quote_end) {
            return None
          }
          state.tokenize = Some(TripleString)
          Some(token_triple_string(stream, state))
        },
      },
    ),
    "csharp": dialect(
      keywords=words(csharp_keywords),
      types=words(csharp_types),
      block_keywords=words(csharp_block_keywords),
      def_keywords=words(csharp_def_keywords),
      type_first_definitions=true,
      atoms=words(csharp_atoms),
      chars={
        "@": (stream, state) => {
          if stream.eat("\"") is Some(_) {
            state.tokenize = Some(AtString)
            return Some(token_at_string(stream, state))
          }
          annotation_hook(stream, state)
        },
      },
    ),
    "scala": dialect(
      keywords=words(scala_keywords),
      types=words(scala_types),
      multi_line_strings=true,
      block_keywords=words(scala_block_keywords),
      def_keywords=words(scala_def_keywords),
      atoms=words(scala_atoms),
      indent_statements=false,
      is_operator_char=one_of("+-*&%=<>!?|/#:@"),
      chars={
        "@": annotation_hook,
        "\"": (stream, state) => {
          if !stream.match_str("\"\"") {
            return None
          }
          state.tokenize = Some(TripleString)
          Some(token_triple_string(stream, state))
        },
        "'": (stream, _state) => {
          if stream.matches(scala_char) {
            return Some(Some("string-2"))
          }
          ignore(stream.eat_while(identifier_char))
          Some(Some("atom"))
        },
        "=": (stream, state) => {
          let cx = state.context
          if cx.type_ == "}" &&
            cx.align == Some(true) &&
            stream.eat(">") is Some(_) {
            state.context = { ..cx, align: None, }
            Some(Some("operator"))
          } else {
            None
          }
        },
        "/": nested_comment_hook,
      },
    ),
    "kotlin": dialect(
      keywords=words(kotlin_keywords),
      types=words(kotlin_types),
      indent_statements=false,
      multi_line_strings=true,
      number=kotlin_number,
      block_keywords=words(kotlin_block_keywords),
      def_keywords=words(kotlin_def_keywords),
      atoms=words(kotlin_atoms),
      chars={
        "@": annotation_hook,
        "*": (_stream, state) => {
          Some(
            Some(
              if state.prev_token == Some(".") {
                "variable"
              } else {
                "operator"
              },
            ),
          )
        },
        "\"": (stream, state) => {
          let tok = KotlinString(stream.match_str("\"\""))
          state.tokenize = Some(tok)
          Some(run_tok(tok, stream, state))
        },
        "/": nested_comment_hook,
      },
      indent_hook=kotlin_indent,
    ),
    "shader": dialect(
      keywords=words(shader_keywords),
      types=words(shader_types),
      block_keywords=words(shader_block_keywords),
      builtin=words(shader_builtin),
      atoms=words(shader_atoms),
      chars={ "#": cpp_hook },
    ),
    "nesc": dialect(
      keywords=words(nesc_keywords),
      types=Pred(c_types),
      block_keywords=words(nesc_block_keywords),
      atoms=words(nesc_atoms),
      chars={ "#": cpp_hook },
    ),
    "objectivec": dialect(
      keywords=words(objectivec_keywords),
      types=Pred(objc_types),
      builtin=words(objectivec_builtin),
      block_keywords=words(objectivec_block_keywords),
      def_keywords=words(objectivec_def_keywords),
      dont_indent_statements=annotation_indent,
      type_first_definitions=true,
      atoms=words(objectivec_atoms),
      is_reserved_identifier=c_is_reserved_identifier,
      chars=c_chars,
    ),
    "objectivecpp": dialect(
      keywords=words(objectivecpp_keywords),
      types=Pred(objc_types),
      builtin=words(objectivecpp_builtin),
      block_keywords=words(objectivecpp_block_keywords),
      def_keywords=words(objectivecpp_def_keywords),
      dont_indent_statements=s => s == "template" || annotation_indent(s),
      type_first_definitions=true,
      atoms=words(objectivecpp_atoms),
      is_reserved_identifier=c_is_reserved_identifier,
      chars=cpp_chars(c_chars),
      token_hook=cpp_token_hook,
      namespace_separator="::",
    ),
    "squirrel": dialect(
      keywords=words(squirrel_keywords),
      types=Pred(c_types),
      block_keywords=words(squirrel_block_keywords),
      def_keywords=words(squirrel_def_keywords),
      type_first_definitions=true,
      atoms=words(squirrel_atoms),
      chars={ "#": cpp_hook },
    ),
    "php": php_dialect(),
    "dart": dart_dialect(),
    "ceylon": dialect(
      keywords=words(ceylon_keywords),
      types=Pred(
        // In Ceylon all identifiers that start with an uppercase are types
        word => has_lowercase(word, 0) && !has_uppercase(word, 0),
      ),
      block_keywords=words(ceylon_block_keywords),
      def_keywords=words(ceylon_def_keywords),
      builtin=words(ceylon_builtin),
      is_punctuation_char=one_of("[]{}(),;:.`"),
      is_operator_char=one_of("+-*&%=<>!?|^~:/"),
      number_start=(s, p) => s.get(p) is Some('0'..<='9' | '#' | '$'),
      number=ceylon_number,
      multi_line_strings=true,
      type_first_definitions=true,
      atoms=words(ceylon_atoms),
      style_defs=false,
      chars={
        "@": annotation_hook,
        "\"": (stream, state) => {
          let tok = CeylonString(
            if stream.match_str("\"\"") {
              "triple"
            } else {
              "single"
            },
          )
          state.tokenize = Some(tok)
          Some(run_tok(tok, stream, state))
        },
        "`": (stream, state) => {
          match state.ceylon_resume.val {
            Some(tok) if stream.match_str("`") => {
              state.tokenize = Some(tok)
              state.ceylon_resume.val = None
              Some(run_tok(tok, stream, state))
            }
            _ => None
          }
        },
        "'": (stream, _state) => {
          ignore(stream.eat_while(identifier_char))
          Some(Some("atom"))
        },
      },
      token_hook=(_stream, state, style) => {
        if (style == Some("variable") || style == Some("type")) &&
          state.prev_token == Some(".") {
          Some(Some("variable-2"))
        } else {
          None
        }
      },
    ),
  }
}
