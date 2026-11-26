// CSS mode, with SCSS, Less and GSS dialects (port of mode/css/css.js).

///|
fn set_of(words : Array[String]) -> Map[String, Bool] {
  let m = Map([])
  for w in words {
    m[@js.to_lower(w)] = true
  }
  m
}

///|
let document_types : Map[String, Bool] = set_of(document_types_list)

///|
let media_types : Map[String, Bool] = set_of(media_types_list)

///|
let media_features : Map[String, Bool] = set_of(media_features_list)

///|
let media_value_keywords : Map[String, Bool] = set_of(media_value_keywords_list)

///|
let property_keywords : Map[String, Bool] = set_of(property_keywords_list)

///|
let non_standard_property_keywords : Map[String, Bool] = set_of(
  non_standard_property_keywords_list,
)

///|
let font_properties : Map[String, Bool] = set_of(font_properties_list)

///|
let counter_descriptors : Map[String, Bool] = set_of(counter_descriptors_list)

///|
let color_keywords : Map[String, Bool] = set_of(color_keywords_list)

///|
let value_keywords : Map[String, Bool] = set_of(value_keywords_list)

///|
/// All CSS keywords (used for completion).
pub fn all_words() -> Array[String] {
  let out = []
  for
    l in [
      document_types_list, media_types_list, media_features_list, media_value_keywords_list,
      property_keywords_list, non_standard_property_keywords_list, color_keywords_list,
      value_keywords_list,
    ] {
    for w in l {
      out.push(w)
    }
  }
  out
}

///|
#derive(Eq)
pub(all) enum Dialect {
  Css
  Scss
  Less
  Gss
}

///|
priv struct CssConf {
  dialect : Dialect
  inline : Bool
  indent_unit : Int32
  document_types : Map[String, Bool]
  media_types : Map[String, Bool]
  media_features : Map[String, Bool]
  media_value_keywords : Map[String, Bool]
  property_keywords : Map[String, Bool]
  non_standard_property_keywords : Map[String, Bool]
  font_properties : Map[String, Bool]
  counter_descriptors : Map[String, Bool]
  color_keywords : Map[String, Bool]
  value_keywords : Map[String, Bool]
  allow_nested : Bool
  line_comment : String?
  supports_at_component : Bool
  highlight_non_standard : Bool
  // Closure-level variables of the original parser.
  mut ty : String?
  mut override_ : String?
}

///|
#derive(Eq)
priv enum Tokenizer {
  Base
  Str(String)
  Parenthesized
  CComment
}

///|
priv struct Context {
  ty : String
  indent : Int32
  prev : Context?
}

///|
priv struct CssState {
  conf : CssConf
  mut tokenize : Tokenizer?
  mut state : String
  mut state_arg : String?
  mut context : Context
}

///|
fn re(s : String, flags~ : String = "") -> @js.RegExp {
  @js.RegExp::new(s, flags~)
}

///|
let word_chars_re : @js.RegExp = re("[\\w\\\\\\-]")

///|
let unit_re : @js.RegExp = re("[\\w.%]")

///|
let digit_re : @js.RegExp = re("\\d")

///|
let digit_dot_re : @js.RegExp = re("[\\d.]")

///|
let important_re : @js.RegExp = re("^\\s*\\w*")

///|
let var_re : @js.RegExp = re("^-[\\w\\\\\\-]*")

///|
let colon_after_re : @js.RegExp = re("^\\s*:")

///|
let meta_re : @js.RegExp = re("^\\w+-")

///|
let select_op_re : @js.RegExp = re("[,+>*\\/]")

///|
let qualifier_re : @js.RegExp = re("^-?[_a-z][_a-z0-9-]*", flags="i")

///|
let punct_re : @js.RegExp = re("[:;{}\\[\\]\\(\\)]")

///|
let callee_re : @js.RegExp = re("^[\\w-.]+(?=\\()")

///|
let url_re : @js.RegExp = re("^(url(-prefix)?|domain|regexp)$", flags="i")

///|
let paren_quote_re : @js.RegExp = re("^\\s*[\\\"\\')]")

///|
let brace_after_re : @js.RegExp = re("^\\s*\\{")

///|
let ident_re : @js.RegExp = re("^[\\w-]+")

///|
let less_at_re : @js.RegExp = re(
  "^(charset|document|font-face|import|(-(moz|ms|o|webkit)-)?keyframes|media|namespace|page|supports)\\b",
  flags="i",
)

///|
fn ret(st : CssState, style : String?, tp : String?) -> String? {
  st.conf.ty = tp
  style
}

///|
/// Result of a dialect token hook: None means "not handled".
fn token_hook(
  ch : String,
  stream : @mode.StringStream,
  st : CssState,
) -> (String?, String?)? {
  match (st.conf.dialect, ch) {
    (Css | Gss, "/") =>
      if stream.eat("*") is None {
        None
      } else {
        st.tokenize = Some(CComment)
        Some(token_c_comment(stream, st))
      }
    (Scss | Less, "/") =>
      if stream.eat("/") is Some(_) {
        stream.skip_to_end()
        Some((Some("comment"), Some("comment")))
      } else if stream.eat("*") is Some(_) {
        st.tokenize = Some(CComment)
        Some(token_c_comment(stream, st))
      } else {
        Some((Some("operator"), Some("operator")))
      }
    (Scss, ":") =>
      if stream.matches(brace_after_re, consume=false) {
        Some((None, None))
      } else {
        None
      }
    (Scss, "$") => {
      ignore(stream.match_re(ident_re))
      if stream.matches(colon_after_re, consume=false) {
        Some((Some("variable-2"), Some("variable-definition")))
      } else {
        Some((Some("variable-2"), Some("variable")))
      }
    }
    (Scss, "#") =>
      if stream.eat("{") is None {
        None
      } else {
        Some((None, Some("interpolation")))
      }
    (Less, "@") =>
      if stream.eat("{") is Some(_) {
        Some((None, Some("interpolation")))
      } else if stream.matches(less_at_re, consume=false) {
        None
      } else {
        ignore(stream.eat_while_re(word_chars_re))
        if stream.matches(colon_after_re, consume=false) {
          Some((Some("variable-2"), Some("variable-definition")))
        } else {
          Some((Some("variable-2"), Some("variable")))
        }
      }
    (Less, "&") => Some((Some("atom"), Some("atom")))
    _ => None
  }
}

///|
fn token_c_comment(
  stream : @mode.StringStream,
  st : CssState,
) -> (String?, String?) {
  let mut maybe_end = false
  while stream.next() is Some(ch) {
    if maybe_end && ch == "/" {
      st.tokenize = None
      break
    }
    maybe_end = ch == "*"
  }
  (Some("comment"), Some("comment"))
}

///|
fn token_base(
  stream : @mode.StringStream,
  st : CssState,
) -> (String?, String?)? {
  let ch = stream.next().unwrap_or("")
  match token_hook(ch, stream, st) {
    Some(r) => return Some(r)
    None => ()
  }
  let r = if ch == "@" {
    ignore(stream.eat_while_re(word_chars_re))
    ret(st, Some("def"), Some(stream.current()))
  } else if ch == "=" ||
    ((ch == "~" || ch == "|") && stream.eat("=") is Some(_)) {
    ret(st, None, Some("compare"))
  } else if ch == "\"" || ch == "'" {
    st.tokenize = Some(Str(ch))
    return run_tokenizer(stream, st)
  } else if ch == "#" {
    ignore(stream.eat_while_re(word_chars_re))
    ret(st, Some("atom"), Some("hash"))
  } else if ch == "!" {
    ignore(stream.match_re(important_re))
    ret(st, Some("keyword"), Some("important"))
  } else if digit_re.matches(ch) ||
    (ch == "." && stream.eat_re(digit_re) is Some(_)) {
    ignore(stream.eat_while_re(unit_re))
    ret(st, Some("number"), Some("unit"))
  } else if ch == "-" {
    if digit_dot_re.matches(stream.peek_str()) {
      ignore(stream.eat_while_re(unit_re))
      ret(st, Some("number"), Some("unit"))
    } else if stream.matches(var_re) {
      ignore(stream.eat_while_re(word_chars_re))
      if stream.matches(colon_after_re, consume=false) {
        ret(st, Some("variable-2"), Some("variable-definition"))
      } else {
        ret(st, Some("variable-2"), Some("variable"))
      }
    } else if stream.matches(meta_re) {
      ret(st, Some("meta"), Some("meta"))
    } else {
      // Like the original, falls through returning undefined with the
      // previous type.
      None
    }
  } else if select_op_re.matches(ch) {
    ret(st, None, Some("select-op"))
  } else if ch == "." && stream.matches(qualifier_re) {
    ret(st, Some("qualifier"), Some("qualifier"))
  } else if punct_re.matches(ch) {
    ret(st, None, Some(ch))
  } else if stream.matches(callee_re) {
    if url_re.matches(stream.current()) {
      st.tokenize = Some(Parenthesized)
    }
    ret(st, Some("variable callee"), Some("variable"))
  } else if word_chars_re.matches(ch) {
    ignore(stream.eat_while_re(word_chars_re))
    ret(st, Some("property"), Some("word"))
  } else {
    ret(st, None, None)
  }
  Some((r, st.conf.ty))
}

///|
fn token_string(
  quote : String,
  stream : @mode.StringStream,
  st : CssState,
) -> String? {
  let mut escaped = false
  let mut last : String? = None
  while stream.next() is Some(ch) {
    last = Some(ch)
    if ch == quote && !escaped {
      if quote == ")" {
        stream.back_up(1)
      }
      break
    }
    escaped = !escaped && ch == "\\"
  }
  if last == Some(quote) || (!escaped && quote != ")") {
    st.tokenize = None
  }
  ret(st, Some("string"), Some("string"))
}

///|
fn token_parenthesized(stream : @mode.StringStream, st : CssState) -> String? {
  ignore(stream.next()) // Must be '('
  if !stream.matches(paren_quote_re, consume=false) {
    st.tokenize = Some(Str(")"))
  } else {
    st.tokenize = None
  }
  ret(st, None, Some("("))
}

///|
/// Run the current tokenizer, returning (style, type).
fn run_tokenizer(
  stream : @mode.StringStream,
  st : CssState,
) -> (String?, String?)? {
  match st.tokenize {
    None | Some(Base) => token_base(stream, st)
    Some(Str(q)) => {
      let s = token_string(q, stream, st)
      Some((s, st.conf.ty))
    }
    Some(Parenthesized) => {
      let s = token_parenthesized(stream, st)
      Some((s, st.conf.ty))
    }
    Some(CComment) => Some(token_c_comment(stream, st))
  }
}

// Context management

///|
fn push_context(
  st : CssState,
  stream : @mode.StringStream,
  ty : String,
  indent~ : Bool = true,
) -> String {
  st.context = {
    ty,
    indent: stream.indentation() +
    (if indent { st.conf.indent_unit } else { 0 }),
    prev: Some(st.context),
  }
  ty
}

///|
fn pop_context(st : CssState) -> String {
  match st.context.prev {
    Some(p) => st.context = p
    None => ()
  }
  st.context.ty
}

///|
fn pass(ty : String?, stream : @mode.StringStream, st : CssState) -> String {
  run_state(st.context.ty, ty, stream, st)
}

///|
fn pop_and_pass(
  ty : String?,
  stream : @mode.StringStream,
  st : CssState,
  n~ : Int32 = 1,
) -> String {
  for _ in 0..<n {
    match st.context.prev {
      Some(p) => st.context = p
      None => ()
    }
  }
  pass(ty, stream, st)
}

///|
fn word_as_value(stream : @mode.StringStream, st : CssState) -> Unit {
  let word = @js.to_lower(stream.current())
  st.conf.override_ = Some(
    if st.conf.value_keywords.contains(word) {
      "atom"
    } else if st.conf.color_keywords.contains(word) {
      "keyword"
    } else {
      "variable"
    },
  )
}

///|
fn add_error(st : CssState) -> Unit {
  st.conf.override_ = Some(
    match st.conf.override_ {
      Some(o) => o + " error"
      None => "null error"
    },
  )
}

///|
let at_component_re : @js.RegExp = re("@component", flags="i")

///|
let at_document_re : @js.RegExp = re("^@(-moz-)?document$", flags="i")

///|
let at_block_re : @js.RegExp = re(
  "^@(media|supports|(-moz-)?document|import)$",
  flags="i",
)

///|
let at_restricted_re : @js.RegExp = re("^@(font-face|counter-style)", flags="i")

///|
let at_keyframes_re : @js.RegExp = re(
  "^@(-(moz|ms|o|webkit)-)?keyframes$",
  flags="i",
)

///|
let prop_colon_re : @js.RegExp = re("^\\s*:(?:\\s|$)")

///|
let hex_color_re : @js.RegExp = re(
  "^#([0-9a-fA-F]{3,4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$",
)

///|
fn run_state(
  name : String,
  ty : String?,
  stream : @mode.StringStream,
  st : CssState,
) -> String {
  let conf = st.conf
  let t = ty.unwrap_or("")
  let tis = (s : String) => ty == Some(s)
  match name {
    "top" =>
      if tis("{") {
        push_context(st, stream, "block")
      } else if tis("}") && st.context.prev is Some(_) {
        pop_context(st)
      } else if conf.supports_at_component &&
        ty is Some(_) &&
        at_component_re.matches(t) {
        push_context(st, stream, "atComponentBlock")
      } else if ty is Some(_) && at_document_re.matches(t) {
        push_context(st, stream, "documentTypes")
      } else if ty is Some(_) && at_block_re.matches(t) {
        push_context(st, stream, "atBlock")
      } else if ty is Some(_) && at_restricted_re.matches(t) {
        st.state_arg = ty
        "restricted_atBlock_before"
      } else if ty is Some(_) && at_keyframes_re.matches(t) {
        "keyframes"
      } else if ty is Some(_) && @js.str_char_at(t, 0) == "@" {
        push_context(st, stream, "at")
      } else if tis("hash") {
        conf.override_ = Some("builtin")
        st.context.ty
      } else if tis("word") {
        conf.override_ = Some("tag")
        st.context.ty
      } else if tis("variable-definition") {
        "maybeprop"
      } else if tis("interpolation") {
        push_context(st, stream, "interpolation")
      } else if tis(":") {
        "pseudo"
      } else if conf.allow_nested && tis("(") {
        push_context(st, stream, "parens")
      } else {
        st.context.ty
      }
    "block" =>
      if tis("word") {
        let word = @js.to_lower(stream.current())
        if conf.property_keywords.contains(word) {
          conf.override_ = Some("property")
          "maybeprop"
        } else if conf.non_standard_property_keywords.contains(word) {
          conf.override_ = Some(
            if conf.highlight_non_standard {
              "string-2"
            } else {
              "property"
            },
          )
          "maybeprop"
        } else if conf.allow_nested {
          conf.override_ = Some(
            if stream.matches(prop_colon_re, consume=false) {
              "property"
            } else {
              "tag"
            },
          )
          "block"
        } else {
          add_error(st)
          "maybeprop"
        }
      } else if tis("meta") {
        "block"
      } else if !conf.allow_nested && (tis("hash") || tis("qualifier")) {
        conf.override_ = Some("error")
        "block"
      } else {
        run_state("top", ty, stream, st)
      }
    "maybeprop" =>
      if tis(":") {
        push_context(st, stream, "prop")
      } else {
        pass(ty, stream, st)
      }
    "prop" =>
      if tis(";") {
        pop_context(st)
      } else if tis("{") && conf.allow_nested {
        push_context(st, stream, "propBlock")
      } else if tis("}") || tis("{") {
        pop_and_pass(ty, stream, st)
      } else if tis("(") {
        push_context(st, stream, "parens")
      } else {
        if tis("hash") && !hex_color_re.matches(stream.current()) {
          add_error(st)
        } else if tis("word") {
          word_as_value(stream, st)
        } else if tis("interpolation") {
          return push_context(st, stream, "interpolation")
        }
        "prop"
      }
    "propBlock" =>
      if tis("}") {
        pop_context(st)
      } else if tis("word") {
        conf.override_ = Some("property")
        "maybeprop"
      } else {
        st.context.ty
      }
    "parens" =>
      if tis("{") || tis("}") {
        pop_and_pass(ty, stream, st)
      } else if tis(")") {
        pop_context(st)
      } else if tis("(") {
        push_context(st, stream, "parens")
      } else if tis("interpolation") {
        push_context(st, stream, "interpolation")
      } else {
        if tis("word") {
          word_as_value(stream, st)
        }
        "parens"
      }
    "pseudo" =>
      if tis("meta") {
        "pseudo"
      } else if tis("word") {
        conf.override_ = Some("variable-3")
        st.context.ty
      } else {
        pass(ty, stream, st)
      }
    "documentTypes" =>
      if tis("word") && conf.document_types.contains(stream.current()) {
        conf.override_ = Some("tag")
        st.context.ty
      } else {
        run_state("atBlock", ty, stream, st)
      }
    "atBlock" =>
      if tis("(") {
        push_context(st, stream, "atBlock_parens")
      } else if tis("}") || tis(";") {
        pop_and_pass(ty, stream, st)
      } else if tis("{") {
        ignore(pop_context(st))
        push_context(
          st,
          stream,
          if conf.allow_nested {
            "block"
          } else {
            "top"
          },
        )
      } else if tis("interpolation") {
        push_context(st, stream, "interpolation")
      } else {
        if tis("word") {
          let word = @js.to_lower(stream.current())
          conf.override_ = Some(
            if word == "only" || word == "not" || word == "and" || word == "or" {
              "keyword"
            } else if conf.media_types.contains(word) {
              "attribute"
            } else if conf.media_features.contains(word) {
              "property"
            } else if conf.media_value_keywords.contains(word) {
              "keyword"
            } else if conf.property_keywords.contains(word) {
              "property"
            } else if conf.non_standard_property_keywords.contains(word) {
              if conf.highlight_non_standard {
                "string-2"
              } else {
                "property"
              }
            } else if conf.value_keywords.contains(word) {
              "atom"
            } else if conf.color_keywords.contains(word) {
              "keyword"
            } else {
              "error"
            },
          )
        }
        st.context.ty
      }
    "atComponentBlock" =>
      if tis("}") {
        pop_and_pass(ty, stream, st)
      } else if tis("{") {
        ignore(pop_context(st))
        push_context(
          st,
          stream,
          if conf.allow_nested {
            "block"
          } else {
            "top"
          },
          indent=false,
        )
      } else {
        if tis("word") {
          conf.override_ = Some("error")
        }
        st.context.ty
      }
    "atBlock_parens" =>
      if tis(")") {
        pop_context(st)
      } else if tis("{") || tis("}") {
        pop_and_pass(ty, stream, st, n=2)
      } else {
        run_state("atBlock", ty, stream, st)
      }
    "restricted_atBlock_before" =>
      if tis("{") {
        push_context(st, stream, "restricted_atBlock")
      } else if tis("word") && st.state_arg == Some("@counter-style") {
        conf.override_ = Some("variable")
        "restricted_atBlock_before"
      } else {
        pass(ty, stream, st)
      }
    "restricted_atBlock" =>
      if tis("}") {
        st.state_arg = None
        pop_context(st)
      } else if tis("word") {
        let w = @js.to_lower(stream.current())
        conf.override_ = Some(
          if (
              st.state_arg == Some("@font-face") &&
              !conf.font_properties.contains(w)
            ) ||
            (
              st.state_arg == Some("@counter-style") &&
              !conf.counter_descriptors.contains(w)
            ) {
            "error"
          } else {
            "property"
          },
        )
        "maybeprop"
      } else {
        "restricted_atBlock"
      }
    "keyframes" =>
      if tis("word") {
        conf.override_ = Some("variable")
        "keyframes"
      } else if tis("{") {
        push_context(st, stream, "top")
      } else {
        pass(ty, stream, st)
      }
    "at" =>
      if tis(";") {
        pop_context(st)
      } else if tis("{") || tis("}") {
        pop_and_pass(ty, stream, st)
      } else {
        if tis("word") {
          conf.override_ = Some("tag")
        } else if tis("hash") {
          conf.override_ = Some("builtin")
        }
        "at"
      }
    "interpolation" =>
      if tis("}") {
        pop_context(st)
      } else if tis("{") || tis(";") {
        pop_and_pass(ty, stream, st)
      } else {
        if tis("word") {
          conf.override_ = Some("variable")
        } else if !tis("variable") && !tis("(") && !tis(")") {
          conf.override_ = Some("error")
        }
        "interpolation"
      }
    _ => st.context.ty
  }
}

///|
impl @mode.ModeState for CssState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for CssState with fn token(self, stream) {
  if self.tokenize is None && stream.eat_space() {
    return None
  }
  let (style, ty) = match run_tokenizer(stream, self) {
    Some(r) => r
    // A tokenizer that returned nothing keeps the previous type.
    None => (None, self.conf.ty)
  }
  self.conf.ty = ty
  self.conf.override_ = style
  if ty != Some("comment") {
    self.state = run_state(self.state, ty, stream, self)
  }
  // The original appends " error" to a possibly-null override, giving
  // "null error"; CodeMirror renders that as classes "null" and "error".
  self.conf.override_
}

///|
impl @mode.ModeState for CssState with fn indent(self, text_after, _) {
  let mut cx = self.context
  let ch = @js.str_char_at(text_after, 0)
  let mut indent = cx.indent
  if cx.ty == "prop" && (ch == "}" || ch == ")") {
    match cx.prev {
      Some(p) => cx = p
      None => ()
    }
  }
  match cx.prev {
    Some(p) =>
      if ch == "}" &&
        (
          cx.ty == "block" ||
          cx.ty == "top" ||
          cx.ty == "interpolation" ||
          cx.ty == "restricted_atBlock"
        ) {
        // Resume indentation from parent context.
        indent = p.indent
      } else if (ch == ")" && (cx.ty == "parens" || cx.ty == "atBlock_parens")) ||
        (ch == "{" && (cx.ty == "at" || cx.ty == "atBlock")) {
        // Dedent relative to current context.
        indent = @cmp.maximum(0, cx.indent - self.conf.indent_unit)
      }
    None => ()
  }
  Some(indent)
}

///|
impl @mode.ModeState for CssState with fn get(self, key) {
  match key {
    "state" => Json::string(self.state)
    "context" => context_json(self.context)
    "stateArg" =>
      match self.state_arg {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
fn context_json(c : Context) -> Json {
  {
    "type": Json::string(c.ty),
    "indent": Json::number(c.indent.to_double()),
    "prev": match c.prev {
      Some(p) => context_json(p)
      None => Json::null()
    },
  }
}

///|
fn dialect_of(spec : @mode.ModeSpec) -> Dialect {
  match spec.get_string("dialect") {
    Some("scss") => Scss
    Some("less") => Less
    Some("gss") => Gss
    _ => Css
  }
}

///|
/// Create a CSS mode. The `dialect` option selects "css" (default),
/// "scss", "less" or "gss"; `inline` starts in a declaration block.
pub fn css_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let dialect = dialect_of(spec)
  let empty : Map[String, Bool] = Map([])
  let line_comment = match dialect {
    Scss | Less => Some("//")
    _ => spec.get_string("lineComment")
  }
  let conf : CssConf = {
    dialect,
    inline: spec.get_bool("inline"),
    indent_unit: config.indent_unit,
    document_types: if dialect is (Css | Gss) {
      document_types
    } else {
      empty
    },
    media_types,
    media_features,
    media_value_keywords: if dialect is Gss {
      empty
    } else {
      media_value_keywords
    },
    property_keywords,
    non_standard_property_keywords,
    font_properties,
    counter_descriptors: if dialect is (Css | Gss) {
      counter_descriptors
    } else {
      empty
    },
    color_keywords,
    value_keywords,
    allow_nested: dialect is (Scss | Less) || spec.get_bool("allowNested"),
    line_comment,
    supports_at_component: dialect is Gss,
    highlight_non_standard: match
      config.extra.get("highlightNonStandardPropertyKeywords") {
      Some(False) => false
      _ => true
    },
    ty: None,
    override_: None,
  }
  let initial = if conf.inline { "block" } else { "top" }
  @mode.Mode::new(
    "css",
    base => {
      let st : CssState = {
        conf,
        tokenize: None,
        state: initial,
        state_arg: None,
        context: { ty: initial, indent: base, prev: None, },
      }
      st
    },
    has_indent=true,
    electric_chars="}",
    block_comment_start="/*",
    block_comment_end="*/",
    block_comment_continue=" * ",
    line_comment?,
    helper_type?=match dialect {
      Scss => Some("scss")
      Less => Some("less")
      Gss => Some("gss")
      Css => None
    },
    props={ "fold": Json::string("brace") },
  )
}

///|
fn key_set_json(words : Array[String]) -> Json {
  let o : Map[String, Json] = Map([])
  for w in words {
    o[@js.to_lower(w)] = Json::boolean(true)
  }
  Json::object(o)
}

///|
/// MIME spec options, including the keyword tables (as in the original,
/// other modes such as Sass read them from the MIME spec).
fn mime_options(dialect : String, keys : Array[String]) -> Map[String, Json] {
  let o : Map[String, Json] = { "dialect": Json::string(dialect) }
  if dialect != "css" {
    o["helperType"] = Json::string(dialect)
  }
  for k in keys {
    o[k] = match k {
      "documentTypes" => key_set_json(document_types_list)
      "mediaTypes" => key_set_json(media_types_list)
      "mediaFeatures" => key_set_json(media_features_list)
      "mediaValueKeywords" => key_set_json(media_value_keywords_list)
      "propertyKeywords" => key_set_json(property_keywords_list)
      "nonStandardPropertyKeywords" =>
        key_set_json(non_standard_property_keywords_list)
      "fontProperties" => key_set_json(font_properties_list)
      "counterDescriptors" => key_set_json(counter_descriptors_list)
      "colorKeywords" => key_set_json(color_keywords_list)
      _ => key_set_json(value_keywords_list)
    }
  }
  o
}

///|
pub fn register() -> Unit {
  @mode.define_mode("css", css_mode)
  let common = [
    "mediaTypes", "mediaFeatures", "propertyKeywords", "nonStandardPropertyKeywords",
    "fontProperties", "colorKeywords", "valueKeywords",
  ]
  @mode.define_mime(
    "text/css",
    @mode.ModeSpec::new(
      "css",
      options=mime_options(
        "css",
        [..common, "documentTypes", "mediaValueKeywords", "counterDescriptors"],
      ),
    ),
  )
  @mode.define_mime(
    "text/x-scss",
    @mode.ModeSpec::new(
      "css",
      options=mime_options("scss", [..common, "mediaValueKeywords"]),
    ),
  )
  @mode.define_mime(
    "text/x-less",
    @mode.ModeSpec::new(
      "css",
      options=mime_options("less", [..common, "mediaValueKeywords"]),
    ),
  )
  @mode.define_mime(
    "text/x-gss",
    @mode.ModeSpec::new(
      "css",
      options=mime_options(
        "gss",
        [..common, "documentTypes", "counterDescriptors"],
      ),
    ),
  )
}

///|
fn init {
  register()
}
