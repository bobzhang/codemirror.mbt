// The clike dialects (MIME types) and the mode factory.

///|
priv struct Dialect {
  keywords : Words
  types : Words
  builtin : Words
  block_keywords : Words
  def_keywords : Words
  atoms : Words
  hooks : Hooks
  multi_line_strings : Bool
  indent_statements : Bool
  indent_switch : Bool
  namespace_separator : String?
  is_punctuation_char : RegExp?
  number_start : RegExp?
  number : RegExp?
  is_operator_char : RegExp?
  is_identifier_char : RegExp?
  is_reserved_identifier : ((String) -> Bool)?
  type_first_definitions : Bool
  style_defs : Bool
  dont_indent_statements : RegExp?
  fold : Json?
  close_brackets : Json?
}

///|
fn dialect(
  keywords? : Words,
  types? : Words,
  builtin? : Words,
  block_keywords? : Words,
  def_keywords? : Words,
  atoms? : Words,
  chars? : Map[String, (@mode.StringStream, CState) -> String??],
  token_hook? : (@mode.StringStream, CState, String?) -> String??,
  indent_hook? : (CState, Ctx, String, Int32) -> Int32?,
  multi_line_strings~ : Bool = false,
  indent_statements~ : Bool = true,
  indent_switch~ : Bool = true,
  namespace_separator? : String,
  is_punctuation_char? : RegExp,
  number_start? : RegExp,
  number? : RegExp,
  is_operator_char? : RegExp,
  is_identifier_char? : RegExp,
  is_reserved_identifier? : (String) -> Bool,
  type_first_definitions~ : Bool = false,
  style_defs~ : Bool = true,
  dont_indent_statements? : RegExp,
  fold? : Json,
  close_brackets? : Json,
) -> Dialect {
  {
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
    indent_switch,
    namespace_separator,
    is_punctuation_char,
    number_start,
    number,
    is_operator_char,
    is_identifier_char,
    is_reserved_identifier,
    type_first_definitions,
    style_defs,
    dont_indent_statements,
    fold,
    close_brackets,
  }
}

// ---- Shared hooks -------------------------------------------------------------

///|
let ends_with_t_re : RegExp = re(".+_t$")

///|
fn c_types(identifier : String) -> Bool {
  match basic_c_words {
    Set(m) => m.contains(identifier) || ends_with_t_re.matches(identifier)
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
let any_char_re : RegExp = re("^.$")

///|
fn cpp_hook(stream : @mode.StringStream, state : CState) -> String?? {
  if !state.start_of_line {
    return None
  }
  let mut next = None
  while stream.peek() is Some(ch) {
    if ch == "\\" && stream.matches(any_char_re) {
      next = Some(CppLine)
      break
    } else if ch == "/" && stream.matches(comment_start_re, consume=false) {
      break
    }
    ignore(stream.next())
  }
  state.tokenize = next
  Some(Some("meta"))
}

///|
fn pointer_hook(_stream : @mode.StringStream, state : CState) -> String?? {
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
  if @js.str_char_at(token, 0) != "_" {
    return false
  }
  let c1 = @js.str_char_at(token, 1)
  c1 == "_" || c1 != @js.to_lower(c1)
}

///|
let cpp14_literal_re : RegExp = re("[\\w\\.']")

///|
fn cpp14_literal(stream : @mode.StringStream, _state : CState) -> String?? {
  ignore(stream.eat_while_re(cpp14_literal_re))
  Some(Some("number"))
}

///|
let raw_prefix_re : RegExp = re("^(?:R|u8R|uR|UR|LR)")

///|
let raw_delim_re : RegExp = re("^\"([^\\s\\\\()]{0,16})\\(")

///|
let unicode_prefix_re : RegExp = re("^(?:u8|u|U|L)")

///|
let quote_re : RegExp = re("^[\"']")

///|
fn cpp11_string_hook(stream : @mode.StringStream, state : CState) -> String?? {
  stream.back_up(1)
  // Raw strings.
  if stream.matches(raw_prefix_re) {
    match stream.match_re(raw_delim_re) {
      None => return None
      Some(m) => {
        state.cpp11_raw_string_delim = m.group(1).unwrap_or("")
        state.tokenize = Some(RawString)
        return Some(token_raw_string(stream, state))
      }
    }
  }
  // Unicode strings/chars.
  if stream.matches(unicode_prefix_re) {
    if stream.matches(quote_re, consume=false) {
      return Some(Some("string"))
    }
    return None
  }
  // Ignore this hook.
  ignore(stream.next())
  None
}

///|
let constructor_re : RegExp = re("(\\w+)::~?(\\w+)$")

///|
fn cpp_looks_like_constructor(word : String) -> Bool {
  match constructor_re.exec(word) {
    Some(m) => m.group(1) == m.group(2)
    None => false
  }
}

///|
/// C#-style strings where "" escapes a quote.
fn token_at_string(stream : @mode.StringStream, state : CState) -> String? {
  while stream.next() is Some(next) {
    if next == "\"" && stream.eat("\"") is None {
      state.tokenize = None
      break
    }
  }
  Some("string")
}

///|
let regexp_special_re : RegExp = re("[^\\w\\s]", flags="g")

///|
/// C++11 raw string literal is <prefix>"<delim>( anything )<delim>", where
/// <delim> can be a string up to 16 characters long.
fn token_raw_string(stream : @mode.StringStream, state : CState) -> String? {
  // Escape characters that have special regex meanings.
  let delim = regexp_special_re.replace(state.cpp11_raw_string_delim, "\\$&")
  if stream.matches(re(".*?\\)" + delim + "\"")) {
    state.tokenize = None
  } else {
    stream.skip_to_end()
  }
  Some("string")
}

///|
fn token_triple_string(stream : @mode.StringStream, state : CState) -> String? {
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
  stream : @mode.StringStream,
  state : CState,
) -> String? {
  while stream.next() is Some(ch) {
    if ch == "*" && stream.eat("/") is Some(_) {
      if depth == 1 {
        state.tokenize = None
        break
      } else {
        state.tokenize = Some(NestedComment(depth - 1))
        return token_nested_comment(depth - 1, stream, state)
      }
    } else if ch == "/" && stream.eat("*") is Some(_) {
      state.tokenize = Some(NestedComment(depth + 1))
      return token_nested_comment(depth + 1, stream, state)
    }
  }
  Some("comment")
}

///|
fn nested_comment_hook(stream : @mode.StringStream, state : CState) -> String?? {
  if stream.eat("*") is None {
    return None
  }
  state.tokenize = Some(NestedComment(1))
  Some(token_nested_comment(1, stream, state))
}

///|
let meta_word_re : RegExp = re("[\\w\\$_]")

///|
fn annotation_hook(stream : @mode.StringStream, _state : CState) -> String?? {
  ignore(stream.eat_while_re(meta_word_re))
  Some(Some("meta"))
}

///|
let ident_char_re : RegExp = re("[\\w\\$_\\xa1-\\uffff]")

///|
fn token_kotlin_string(
  triple : Bool,
  stream : @mode.StringStream,
  state : CState,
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
/// Ceylon strings need to deal with interpolation.
let ceylon_string_tokenizer : Ref[Tok?] = { val: None, }

///|
fn token_ceylon_string(
  ty : String,
  stream : @mode.StringStream,
  state : CState,
) -> String? {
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
      ceylon_string_tokenizer.val = Some(CeylonString(ty))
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
fn cpp_token_hook(
  stream : @mode.StringStream,
  state : CState,
  style : String?,
) -> String?? {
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
  base : Map[String, (@mode.StringStream, CState) -> String??],
) -> Map[String, (@mode.StringStream, CState) -> String??] {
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
fn fold_list(names : Array[String]) -> Json {
  Json::array(names.map(n => Json::string(n)))
}

// ---- Dialects -----------------------------------------------------------------

///|
let java_number_re : RegExp = re(
  "^(?:0x[a-f\\d_]+|0b[01_]+|(?:[\\d_]+\\.?\\d*|\\.\\d+)(?:e[-+]?[\\d_]+)?)(u|ll?|l|f)?",
  flags="i",
)

///|
let triple_quote_end_re : RegExp = re("\"\"$")

///|
let scala_char_re : RegExp = re("^(\\\\[^'\\s]+|[^\\\\'])'")

///|
let kotlin_number_re : RegExp = re(
  "^(?:0x[a-f\\d_]+|0b[01_]+|(?:[\\d_]+(\\.\\d+)?|\\.\\d+)(?:e[-+]?[\\d_]+)?)(ul?|l|f)?",
  flags="i",
)

///|
let ceylon_number_re : RegExp = re(
  "^(?:#[\\da-fA-F_]+|\\$[01_]+|[\\d_]+[kMGTPmunpf]?|[\\d_]+\\.[\\d_]+(?:[eE][-+]?\\d+|[kMGTPmunpf]|)|)",
  flags="i",
)

///|
fn kotlin_indent(
  state : CState,
  ctx : Ctx,
  text_after : String,
  indent_unit : Int32,
) -> Int32? {
  let first_char = @js.str_char_at(text_after, 0)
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
let dialects : Map[String, Dialect] = {
  let c_chars : Map[String, (@mode.StringStream, CState) -> String??] = {
    "#": cpp_hook,
    "*": pointer_hook,
  }
  let include_fold = fold_list(["brace", "include"])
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
      fold=include_fold,
    ),
    "cpp": dialect(
      keywords=words(cpp_keywords),
      types=Pred(c_types),
      block_keywords=words(cpp_block_keywords),
      def_keywords=words(cpp_def_keywords),
      type_first_definitions=true,
      atoms=words(cpp_atoms),
      dont_indent_statements=re("^template$"),
      is_identifier_char=re("[\\w\\$_~\\xa1-\\uffff]"),
      is_reserved_identifier=c_is_reserved_identifier,
      chars=cpp_chars(c_chars),
      token_hook=cpp_token_hook,
      namespace_separator="::",
      fold=include_fold,
    ),
    "java": dialect(
      keywords=words(java_keywords),
      types=words(java_types),
      block_keywords=words(java_block_keywords),
      def_keywords=words(java_def_keywords),
      type_first_definitions=true,
      atoms=words(java_atoms),
      number=java_number_re,
      chars={
        "@": (stream, state) => {
          // Don't match the @interface keyword.
          if stream.match_str("interface", consume=false) {
            return None
          }
          annotation_hook(stream, state)
        },
        "\"": (stream, state) => {
          if !stream.matches(triple_quote_end_re) {
            return None
          }
          state.tokenize = Some(TripleString)
          Some(token_triple_string(stream, state))
        },
      },
      fold=fold_list(["brace", "import"]),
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
      indent_switch=false,
      is_operator_char=re("[+\\-*&%=<>!?|\\/#:@]"),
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
          if stream.matches(scala_char_re) {
            return Some(Some("string-2"))
          }
          ignore(stream.eat_while_re(ident_char_re))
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
      close_brackets={ "pairs": "()[]{}\"\"", "triples": "\"" },
    ),
    "kotlin": dialect(
      keywords=words(kotlin_keywords),
      types=words(kotlin_types),
      indent_switch=false,
      indent_statements=false,
      multi_line_strings=true,
      number=kotlin_number_re,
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
      close_brackets={ "triples": "\"" },
    ),
    "shader": dialect(
      keywords=words(shader_keywords),
      types=words(shader_types),
      block_keywords=words(shader_block_keywords),
      builtin=words(shader_builtin),
      atoms=words(shader_atoms),
      indent_switch=false,
      chars={ "#": cpp_hook },
      fold=include_fold,
    ),
    "nesc": dialect(
      keywords=words(nesc_keywords),
      types=Pred(c_types),
      block_keywords=words(nesc_block_keywords),
      atoms=words(nesc_atoms),
      chars={ "#": cpp_hook },
      fold=include_fold,
    ),
    "objectivec": dialect(
      keywords=words(objectivec_keywords),
      types=Pred(objc_types),
      builtin=words(objectivec_builtin),
      block_keywords=words(objectivec_block_keywords),
      def_keywords=words(objectivec_def_keywords),
      dont_indent_statements=re("^@.*$"),
      type_first_definitions=true,
      atoms=words(objectivec_atoms),
      is_reserved_identifier=c_is_reserved_identifier,
      chars=c_chars,
      fold=include_fold,
    ),
    "objectivecpp": dialect(
      keywords=words(objectivecpp_keywords),
      types=Pred(objc_types),
      builtin=words(objectivecpp_builtin),
      block_keywords=words(objectivecpp_block_keywords),
      def_keywords=words(objectivecpp_def_keywords),
      dont_indent_statements=re("^@.*$|^template$"),
      type_first_definitions=true,
      atoms=words(objectivecpp_atoms),
      is_reserved_identifier=c_is_reserved_identifier,
      chars=cpp_chars(c_chars),
      token_hook=cpp_token_hook,
      namespace_separator="::",
      fold=include_fold,
    ),
    "squirrel": dialect(
      keywords=words(squirrel_keywords),
      types=Pred(c_types),
      block_keywords=words(squirrel_block_keywords),
      def_keywords=words(squirrel_def_keywords),
      type_first_definitions=true,
      atoms=words(squirrel_atoms),
      chars={ "#": cpp_hook },
      fold=include_fold,
    ),
    "php": php_dialect(),
    "dart": dart_dialect(),
    "ceylon": dialect(
      keywords=words(ceylon_keywords),
      types=Pred(word => {
        // In Ceylon all identifiers that start with an uppercase are types
        let first = @js.str_char_at(word, 0)
        first == @js.str_to_upper(first) && first != @js.to_lower(first)
      }),
      block_keywords=words(ceylon_block_keywords),
      def_keywords=words(ceylon_def_keywords),
      builtin=words(ceylon_builtin),
      is_punctuation_char=re("[\\[\\]{}\\(\\),;\\:\\.`]"),
      is_operator_char=re("[+\\-*&%=<>!?|^~:\\/]"),
      number_start=re("[\\d#$]"),
      number=ceylon_number_re,
      multi_line_strings=true,
      type_first_definitions=true,
      atoms=words(ceylon_atoms),
      indent_switch=false,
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
          match ceylon_string_tokenizer.val {
            Some(tok) if stream.match_str("`") => {
              state.tokenize = Some(tok)
              ceylon_string_tokenizer.val = None
              Some(run_tok(tok, stream, state))
            }
            _ => None
          }
        },
        "'": (stream, _state) => {
          ignore(stream.eat_while_re(ident_char_re))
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
      fold=fold_list(["brace", "import"]),
      close_brackets={ "triples": "\"" },
    ),
  }
}

///|
/// The MIME types of each dialect.
let dialect_mimes : Array[(String, Array[String])] = [
  ("c", ["text/x-csrc", "text/x-c", "text/x-chdr"]),
  ("cpp", ["text/x-c++src", "text/x-c++hdr"]),
  ("java", ["text/x-java"]),
  ("csharp", ["text/x-csharp"]),
  ("scala", ["text/x-scala"]),
  ("kotlin", ["text/x-kotlin"]),
  ("shader", ["x-shader/x-vertex", "x-shader/x-fragment"]),
  ("nesc", ["text/x-nesc"]),
  ("objectivec", ["text/x-objectivec"]),
  ("objectivecpp", ["text/x-objectivec++"]),
  ("squirrel", ["text/x-squirrel"]),
  ("ceylon", ["text/x-ceylon"]),
]

// ---- Spec options -------------------------------------------------------------

///|
fn spec_words(spec : @mode.ModeSpec, key : String) -> Words? {
  match spec.get(key) {
    Some(Object(o) as j) =>
      match @mode.foreign_value(j) {
        Some(v) => Some(Foreign(v))
        None => {
          let m : Map[String, Unit] = Map([])
          for k, _ in o {
            m[k] = ()
          }
          Some(Set(m))
        }
      }
    _ => None
  }
}

///|
fn spec_regexp(spec : @mode.ModeSpec, key : String) -> RegExp? {
  match spec.get(key) {
    Some(j) =>
      match @mode.foreign_value(j) {
        Some(v) if v.is_regexp() => Some(RegExp::from_jsval(v))
        _ => None
      }
    None => None
  }
}

///|
fn spec_function(spec : @mode.ModeSpec, key : String) -> JsVal? {
  match spec.get(key) {
    Some(j) =>
      match @mode.foreign_value(j) {
        Some(v) if v.is_function() => Some(v)
        _ => None
      }
    None => None
  }
}

///|
/// Hooks given as a JavaScript object of functions.
fn foreign_hooks(obj : JsVal) -> Hooks {
  let chars : Map[String, (@mode.StringStream, CState) -> String??] = Map([])
  let mut token = None
  for k in obj.keys() {
    let f = obj.get(k)
    if !f.is_function() {
      continue
    }
    if k == "token" {
      token = Some(fn(
        stream : @mode.StringStream,
        state : CState,
        style : String?,
      ) -> String?? {
        let arg = match style {
          Some(s) => JsVal::from_string(s)
          None => JsVal::null()
        }
        let r = @mode.call_foreign(f, stream, state, [arg])
        if r.is_undefined() {
          None
        } else {
          Some(style_of_js(r))
        }
      })
    } else if k != "indent" {
      chars[k] = (stream, state) => {
        let r = @mode.call_foreign(f, stream, state, [])
        if r.is_bool() && !r.as_bool() {
          None
        } else {
          Some(style_of_js(r))
        }
      }
    }
  }
  { chars, token, indent: None, }
}

///|
let default_punctuation_re : RegExp = re("[\\[\\]{}\\(\\),;\\:\\.]")

///|
let default_number_start_re : RegExp = re("[\\d\\.]")

///|
let default_number_re : RegExp = re(
  "^(?:0x[a-f\\d]+|0b[01]+|(?:\\d+\\.?\\d*|\\.\\d+)(?:e[-+]?\\d+)?)(u|ll?|l|f)?",
  flags="i",
)

///|
let default_operator_re : RegExp = re("[+\\-*&%=<>!?|\\/]")

///|
let default_identifier_re : RegExp = re("[\\w\\$_\\xa1-\\uffff]")

///|
let electric_switch_re : RegExp = re("^\\s*(?:case .*?:|default:|\\{\\}?|\\})$")

///|
let electric_brace_re : RegExp = re("^\\s*[{}]$")

///|
/// Create a clike mode. The `dialect` option selects one of the built-in
/// dialects (as the MIME types do); the original's parser options override
/// it.
pub fn clike_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let d = match spec.get_string("dialect") {
    Some(name) => dialects.get(name).unwrap_or(dialect())
    None => dialect()
  }
  let indent_unit = config.indent_unit
  let hooks = match spec.get("hooks") {
    Some(j) =>
      match @mode.foreign_value(j) {
        Some(obj) => foreign_hooks(obj)
        None => d.hooks
      }
    None => d.hooks
  }
  let indent_switch = match spec.get("indentSwitch") {
    Some(False) => false
    Some(_) => true
    None => d.indent_switch
  }
  let conf : Conf = {
    indent_unit,
    statement_indent_unit: match spec.get_int("statementIndentUnit") {
      Some(n) if n != 0 => n
      _ => indent_unit
    },
    dont_align_calls: spec.get_bool("dontAlignCalls"),
    keywords: spec_words(spec, "keywords").unwrap_or(d.keywords),
    types: spec_words(spec, "types").unwrap_or(d.types),
    builtin: spec_words(spec, "builtin").unwrap_or(d.builtin),
    block_keywords: spec_words(spec, "blockKeywords").unwrap_or(
      d.block_keywords,
    ),
    def_keywords: spec_words(spec, "defKeywords").unwrap_or(d.def_keywords),
    atoms: spec_words(spec, "atoms").unwrap_or(d.atoms),
    hooks,
    multi_line_strings: spec.get_bool(
      "multiLineStrings",
      default=d.multi_line_strings,
    ),
    indent_statements: match spec.get("indentStatements") {
      Some(False) => false
      Some(_) => true
      None => d.indent_statements
    },
    namespace_separator: match spec.get_string("namespaceSeparator") {
      Some(s) => Some(s)
      None => d.namespace_separator
    },
    is_punctuation_char: pick_re(
      spec_regexp(spec, "isPunctuationChar"),
      d.is_punctuation_char,
      default_punctuation_re,
    ),
    number_start: pick_re(
      spec_regexp(spec, "numberStart"),
      d.number_start,
      default_number_start_re,
    ),
    number: pick_re(spec_regexp(spec, "number"), d.number, default_number_re),
    is_operator_char: pick_re(
      spec_regexp(spec, "isOperatorChar"),
      d.is_operator_char,
      default_operator_re,
    ),
    is_identifier_char: pick_re(
      spec_regexp(spec, "isIdentifierChar"),
      d.is_identifier_char,
      default_identifier_re,
    ),
    is_reserved_identifier: match spec_function(spec, "isReservedIdentifier") {
      Some(f) => Some(w => f.call1(JsVal::from_string(w)).truthy())
      None => d.is_reserved_identifier
    },
    type_first_definitions: spec.get_bool(
      "typeFirstDefinitions",
      default=d.type_first_definitions,
    ),
    style_defs: match spec.get("styleDefs") {
      Some(False) => false
      Some(_) => true
      None => d.style_defs
    },
    allman_indentation: spec.get_bool("allmanIndentation"),
    dont_indent_statements: pick_re_opt(
      spec_regexp(spec, "dontIndentStatements"),
      d.dont_indent_statements,
    ),
    cur_punc: None,
    is_def_keyword: false,
  }
  let props : Map[String, Json] = { "fold": Json::string("brace") }
  match d.fold {
    Some(f) => props["fold"] = f
    None => ()
  }
  match d.close_brackets {
    Some(c) => props["closeBrackets"] = c
    None => ()
  }
  @mode.Mode::new(
    "clike",
    basecolumn => {
      let st : CState = {
        conf,
        tokenize: None,
        context: {
          indented: basecolumn - indent_unit,
          column: 0,
          type_: "top",
          info: None,
          align: Some(false),
          prev: None,
        },
        indented: 0,
        start_of_line: true,
        prev_token: None,
        type_at_end_of_line: false,
        cpp11_raw_string_delim: "",
        tok_stack: [],
        interpolation_stack: [],
        extra: None,
      }
      st
    },
    has_indent=true,
    electric_input=if indent_switch {
      electric_switch_re
    } else {
      electric_brace_re
    },
    block_comment_start="/*",
    block_comment_end="*/",
    block_comment_continue=" * ",
    line_comment="//",
    props~,
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("clike", clike_mode)
  register_php()
  register_dart()
  for entry in dialect_mimes {
    let (name, mimes) = entry
    let d = dialects[name]
    let hint_words = []
    hint_words.append(d.keywords.list())
    hint_words.append(d.types.list())
    hint_words.append(d.builtin.list())
    hint_words.append(d.atoms.list())
    let options : Map[String, Json] = { "dialect": Json::string(name) }
    if hint_words.length() > 0 {
      options["helperType"] = Json::string(mimes[0])
      let arr = JsVal::array()
      for w in hint_words {
        arr.push(JsVal::from_string(w))
      }
      @mode.register_helper("hintWords", mimes[0], arr)
    }
    for mime in mimes {
      @mode.define_mime(mime, { name: "clike", options: options.copy(), })
    }
  }
}

///|
fn init {
  register()
}

///|
fn pick_re(a : RegExp?, b : RegExp?, default : RegExp) -> RegExp {
  match a {
    Some(r) => r
    None => b.unwrap_or(default)
  }
}

///|
fn pick_re_opt(a : RegExp?, b : RegExp?) -> RegExp? {
  match a {
    Some(_) => a
    None => b
  }
}
