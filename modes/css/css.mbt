///|
priv enum Tokenizer {
  Str(UInt16)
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
pub struct State {
  priv conf : CssConf
  priv mut override_ : String?
  priv mut tokenize : Tokenizer?
  priv mut state : String
  priv mut state_arg : String?
  priv mut context : Context
}

// Context management

///|
fn push_context(
  st : State,
  stream : Stream,
  ty : String,
  indent~ : Bool = true,
) -> String {
  st.context = {
    ty,
    indent: (stream.indentation)() +
    (if indent { st.conf.indent_unit } else { 0 }),
    prev: Some(st.context),
  }
  ty
}

///|
fn pop_context(st : State) -> String {
  match st.context.prev {
    Some(p) => st.context = p
    None => ()
  }
  st.context.ty
}

///|
fn pass(ty : String?, stream : Stream, st : State) -> String {
  run_state(st.context.ty, ty, stream, st)
}

///|
fn pop_and_pass(
  ty : String?,
  stream : Stream,
  st : State,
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
fn word_as_value(stream : Stream, st : State) -> Unit {
  let word = stream.lower_word()
  st.override_ = Some(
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
fn add_error(st : State) -> Unit {
  st.override_ = Some(
    match st.override_ {
      Some(o) => o + " error"
      // The lexical fall-through on a lone '-' returns undefined in CodeMirror.
      None => "undefined error"
    },
  )
}

///|
fn run_state(
  name : String,
  ty : String?,
  stream : Stream,
  st : State,
) -> String {
  let conf = st.conf
  let t = ty.unwrap_or("")
  let tis = (s : String) => ty == Some(s)
  match name {
    "top" => {
      let lower = t.to_lower()
      if tis("{") {
        push_context(st, stream, "block")
      } else if tis("}") && st.context.prev is Some(_) {
        pop_context(st)
      } else if conf.supports_at_component &&
        ty is Some(_) &&
        lower.contains("@component") {
        push_context(st, stream, "atComponentBlock")
      } else if ty is Some(_) && lower is ("@document" | "@-moz-document") {
        push_context(st, stream, "documentTypes")
      } else if ty is Some(_) && lower is ("@media" | "@supports" | "@import") {
        push_context(st, stream, "atBlock")
      } else if ty is Some(_) &&
        (lower.has_prefix("@font-face") || lower.has_prefix("@counter-style")) {
        st.state_arg = ty
        "restricted_atBlock_before"
      } else if ty is Some(_) &&
        lower
        is ("@keyframes"
        | "@-moz-keyframes"
        | "@-ms-keyframes"
        | "@-o-keyframes"
        | "@-webkit-keyframes") {
        "keyframes"
      } else if ty is Some(_) && t.get(0) == Some('@') {
        push_context(st, stream, "at")
      } else if tis("hash") {
        st.override_ = Some("builtin")
        st.context.ty
      } else if tis("word") {
        st.override_ = Some("tag")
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
    }
    "block" =>
      if tis("word") {
        let word = stream.lower_word()
        if conf.property_keywords.contains(word) {
          st.override_ = Some("property")
          "maybeprop"
        } else if conf.non_standard_property_keywords.contains(word) {
          st.override_ = Some(
            if conf.highlight_non_standard {
              "string-2"
            } else {
              "property"
            },
          )
          "maybeprop"
        } else if conf.allow_nested {
          st.override_ = Some(
            if stream.property_colon() {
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
        st.override_ = Some("error")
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
        if tis("hash") && !hex_color(stream.current()) {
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
        st.override_ = Some("property")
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
        st.override_ = Some("variable-3")
        st.context.ty
      } else {
        pass(ty, stream, st)
      }
    "documentTypes" =>
      if tis("word") && conf.document_types.contains(stream.current()) {
        st.override_ = Some("tag")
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
          let word = stream.lower_word()
          st.override_ = Some(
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
          st.override_ = Some("error")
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
        st.override_ = Some("variable")
        "restricted_atBlock_before"
      } else {
        pass(ty, stream, st)
      }
    "restricted_atBlock" =>
      if tis("}") {
        st.state_arg = None
        pop_context(st)
      } else if tis("word") {
        let w = stream.lower_word()
        st.override_ = Some(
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
        st.override_ = Some("variable")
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
          st.override_ = Some("tag")
        } else if tis("hash") {
          st.override_ = Some("builtin")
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
          st.override_ = Some("variable")
        } else if !tis("variable") && !tis("(") && !tis(")") {
          st.override_ = Some("error")
        }
        "interpolation"
      }
    _ => st.context.ty
  }
}

///|
fn State::read(self : State, stream : Stream) -> String? {
  if self.tokenize is None && stream.eat_space() {
    return None
  }
  let (style, ty) = run_tokenizer(stream, self)
  self.conf.ty = ty
  self.override_ = style
  if ty != Some("comment") {
    self.state = run_state(self.state, ty, stream, self)
  }
  self.override_
}

///|
/// Return the visual indentation for the next line.
pub fn State::indent(self : State, text_after : String) -> Int32 {
  let mut cx = self.context
  let ch = text_after.get(0)
  let mut indent = cx.indent
  if cx.ty == "prop" && (ch == Some('}') || ch == Some(')')) {
    match cx.prev {
      Some(p) => cx = p
      None => ()
    }
  }
  match cx.prev {
    Some(p) =>
      if ch == Some('}') &&
        (
          cx.ty == "block" ||
          cx.ty == "top" ||
          cx.ty == "interpolation" ||
          cx.ty == "restricted_atBlock"
        ) {
        // Resume indentation from parent context.
        indent = p.indent
      } else if (
          ch == Some(')') && (cx.ty == "parens" || cx.ty == "atBlock_parens")
        ) ||
        (ch == Some('{') && (cx.ty == "at" || cx.ty == "atBlock")) {
        // Dedent relative to current context.
        indent = (cx.indent - self.conf.indent_unit).max(0)
      }
    None => ()
  }
  indent
}

///|
fn State::from_config(conf : CssConf, base : Int32) -> State {
  let initial = if conf.inline { "block" } else { "top" }
  {
    conf,
    override_: None,
    tokenize: None,
    state: initial,
    state_arg: None,
    context: { ty: initial, indent: base, prev: None, },
  }
}

///|
/// Start a CSS, SCSS, Less, or GSS document. Inline mode starts in a declaration block.
pub fn State::new(
  dialect~ : Dialect = Css,
  inline~ : Bool = false,
  indent_unit~ : Int32 = 2,
  base~ : Int32 = 0,
  allow_nested~ : Bool = false,
  highlight_non_standard~ : Bool = true,
) -> State {
  State::from_config(
    configuration(
      dialect, inline, indent_unit, allow_nested, highlight_non_standard,
    ),
    base,
  )
}

///|
/// Start a fresh parser using the same CSS mode configuration. Rule callbacks
/// in that configuration retain their mode-level token history.
pub fn State::fresh(self : State, base~ : Int32 = 0) -> State {
  State::from_config(self.conf, base)
}

///|
/// Highlight a line and retain its string, comment, and CSS parser state.
/// Tabs expand to eight columns by default.
///
/// ```mbt check
/// test {
///   let state = @css.State::new(indent_unit=4)
///   assert_eq(state.tokenize_line("body {")[0].style, Some("tag"))
///   assert_eq(state.indent("color:"), 4)
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(
    line,
    self.line_reader(@tokenizer.Line::new(line, tab_size~)),
  ).collect()
}

///|
/// Read one token at a scalar-aligned UTF-16 offset in an immutable line.
/// An embedded mode can begin in the middle of the line and stop at its closing tag.
pub fn State::line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32) -> (Int32, String?) {
  let read = self.reader(source, @tokenizer.scalar_width)
  pos => {
    let (end, style) = read(pos, pos)
    if end == pos && pos < source.text.length() {
      read(pos, pos)
    } else {
      (end, style)
    }
  }
}

///|
/// Read one child transition at the current UTF-16 position while retaining
/// the enclosing token start. A transition can return an empty token.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  self.reader(source, _ => 1)
}

///|
fn State::reader(
  self : State,
  source : @tokenizer.Line,
  width : (UInt16) -> Int32,
) -> (Int32, Int32) -> (Int32, String?) {
  let line = source.text
  let stream : Stream = {
    line,
    start: 0,
    pos: 0,
    width,
    slice: (start, end) => {
      let i = if start < 0 {
        (line.length() + start).max(0)
      } else {
        start.min(line.length())
      }
      let j = if end < 0 {
        (line.length() + end).max(0)
      } else {
        end.min(line.length())
      }
      guard j > i else { return "" }
      // A raw callback can start or end inside a scalar. Preserve the unmatched
      // unit as a replacement for word lookup without constructing invalid UTF-16.
      let split_start = line[i].is_trailing_surrogate()
      let split_end = j < line.length() && line[j].is_trailing_surrogate()
      if split_start || split_end {
        let lo = if split_start { i + 1 } else { i }
        let hi = if split_end { j - 1 } else { j }
        (if split_start { "�" } else { "" }) +
        line[lo:hi].to_owned() +
        (if split_end { "�" } else { "" })
      } else {
        line[i:j].to_owned()
      }
    },
    lowercase: w => w.to_lower(),
    indentation: () => source.indentation(),
  }
  (start, pos) => {
    stream.start = start
    stream.pos = pos
    let style = self.read(stream)
    (stream.pos, style)
  }
}

///|
/// Highlight a document with scalar-aligned UTF-16 spans relative to each line.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @css.tokenize("$v: red;", dialect=Scss)[0][0].style,
///     Some("variable-2"),
///   )
/// }
/// ```
pub fn tokenize(
  text : String,
  dialect~ : Dialect = Css,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(dialect~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
