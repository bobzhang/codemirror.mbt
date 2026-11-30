// Stylus mode (port of mode/stylus/stylus.js).

///|
fn key_set(words : Array[String]) -> Map[String, Unit] {
  let m = Map([])
  for w in words {
    m[w] = ()
  }
  m
}

///|
let tag_keywords : Map[String, Unit] = key_set(tag_keywords_list)

///|
let property_keywords : Map[String, Unit] = key_set(property_keywords_list)

///|
let non_standard_property_keywords : Map[String, Unit] = key_set(
  non_standard_property_keywords_list,
)

///|
let value_keywords : Map[String, Unit] = key_set(value_keywords_list)

///|
let color_keywords : Map[String, Unit] = key_set(color_keywords_list)

///|
let document_types : Map[String, Unit] = key_set(document_types_list)

///|
let media_features : Map[String, Unit] = key_set(media_features_list)

///|
let media_types : Map[String, Unit] = key_set(media_types_list)

///|
let font_properties : Map[String, Unit] = key_set(font_properties_list)

///|
let block_keywords : Map[String, Unit] = key_set(block_keywords_list)

///|
let common_atoms : Map[String, Unit] = key_set(common_atoms_list)

///|
/// The original tests membership with `in`, which also finds the
/// (lower-case) names inherited from `Object.prototype`.
fn has_in(set : Map[String, Unit], w : String) -> Bool {
  set.contains(w) || w == "constructor" || w == "__proto__"
}

///|
priv struct Line {
  mut first_word : String
  mut indent : Int32
}

///|
priv struct Ctx {
  type_ : String
  mut indent : Int32
  prev : Ctx?
  line : Line
}

///|
priv enum Tok {
  CComment
  Str(String)
  Parenthesized
}

///|
priv struct Conf {
  mut recent : Words?
  indent_unit : Int32
  /// The style override is shared by states created from the same editor mode.
  mut override_style : String?
}

///|
pub struct State {
  priv conf : Conf
  priv mut tokenize : Tok?
  priv mut state : String
  priv mut context : Ctx
}

///|
/// A token: style and type. A missing type is represented by "null" (which
/// is what the original's regexp tests see).
fn token_base(stream : Stream, state : State) -> (String?, String) {
  state.context.line.first_word = stream.line_word()
  state.context.line.indent = stream.indentation()
  let ch = stream.peek_str()
  // Line comment
  if stream.match_str("//") {
    stream.skip_to_end()
    return (Some("comment"), "comment")
  }
  // Block comment
  if stream.match_str("/*") {
    state.tokenize = Some(CComment)
    return run(CComment, stream, state)
  }
  // String
  if ch == "\"" || ch == "'" {
    ignore(stream.next())
    state.tokenize = Some(Str(ch))
    return run(Str(ch), stream, state)
  }
  // Def
  if ch == "@" {
    ignore(stream.next())
    stream.take_while(c => @lexer.ascii_word(c) || c is ('\\' | '-'))
    return (Some("def"), stream.current())
  }
  // ID selector or Hex color
  if ch == "#" {
    ignore(stream.next())
    // Hex color
    if stream.hex() {
      return (Some("atom"), "atom")
    }
    // ID selector
    if stream.matches(Id) {
      return (Some("builtin"), "hash")
    }
  }
  // Vendor prefixes
  if stream.matches(VendorPrefixes) {
    return (Some("meta"), "vendor-prefixes")
  }
  // Numbers
  if stream.matches(Number) {
    stream.take_while(c => c is ('a'..<='z' | 'A'..<='Z' | '%'))
    return (Some("number"), "unit")
  }
  // !important|optional
  if ch == "!" {
    ignore(stream.next())
    return (
      Some(if stream.matches(Important) { "keyword" } else { "operator" }),
      "important",
    )
  }
  // Class
  if ch == "." && stream.matches(Class) {
    return (Some("qualifier"), "qualifier")
  }
  // url url-prefix domain regexp
  if stream.keyword(document_types_list) {
    if stream.peek() == Some("(") {
      state.tokenize = Some(Parenthesized)
    }
    return (Some("property"), "word")
  }
  // Mixins / Functions
  if stream.matches(Mixin) {
    stream.back_up(1)
    return (Some("keyword"), "mixin")
  }
  // Block mixins
  if stream.matches(BlockMixin) {
    stream.back_up(1)
    return (Some("keyword"), "block-mixin")
  }
  // Parent Reference BEM naming
  if test_pattern(amp_start_re, stream.string) && stream.matches(Bem) {
    return (Some("qualifier"), "qualifier")
  }
  // / Root Reference & Parent Reference
  if stream.matches(Reference) {
    stream.back_up(1)
    return (Some("variable-3"), "reference")
  }
  if stream.matches(LoneAmp) {
    return (Some("variable-3"), "reference")
  }
  // Word operator
  if stream.keyword(word_operators) {
    return (Some("operator"), "operator")
  }
  // Word
  if stream.matches(Word) {
    // Variable
    if stream.matches(Member, consume=false) {
      if !word_is_tag(stream.current()) {
        ignore(stream.match_str("."))
        return (Some("variable-2"), "variable-name")
      }
    }
    return (Some("variable-2"), "word")
  }
  // Operators
  if stream.matches(Operators) {
    return (Some("operator"), stream.current())
  }
  // Delimiters
  if ch != "" && test_pattern(delimiter_re, ch) {
    ignore(stream.next())
    return (None, ch)
  }
  // Non-detected items
  ignore(stream.next())
  (None, "null")
}

///|
fn run(tok : Tok, stream : Stream, state : State) -> (String?, String) {
  match tok {
    CComment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if maybe_end && ch == "/" {
          state.tokenize = None
          break
        }
        maybe_end = ch == "*"
      }
      (Some("comment"), "comment")
    }
    Str(quote) => {
      let mut escaped = false
      // `ch` after the loop: the quote when it broke out, else undefined.
      let mut ch : String? = None
      while stream.next() is Some(c) {
        if c == quote && !escaped {
          if quote == ")" {
            stream.back_up(1)
          }
          ch = Some(c)
          break
        }
        escaped = !escaped && c == "\\"
      }
      if ch == Some(quote) || (!escaped && quote != ")") {
        state.tokenize = None
      }
      (Some("string"), "string")
    }
    Parenthesized => {
      ignore(stream.next()) // Must be "("
      if !stream.matches(ParenQuote, consume=false) {
        state.tokenize = Some(Str(")"))
      } else {
        state.tokenize = None
      }
      (None, "(")
    }
  }
}

// Context management

///|
fn push_context(
  state : State,
  stream : Stream,
  type_ : String,
  indent? : Int32,
) -> String {
  let indent = match indent {
    Some(i) if i >= 0 => i
    _ => state.conf.indent_unit
  }
  state.context = {
    type_,
    indent: stream.indentation() + indent,
    prev: Some(state.context),
    line: { first_word: "", indent: 0, },
  }
  type_
}

///|
fn pop_context(state : State, current_indent~ : Bool = false) -> String {
  let context_indent = state.context.indent - state.conf.indent_unit
  match state.context.prev {
    Some(p) => state.context = p
    None => ()
  }
  if current_indent {
    state.context.indent = context_indent
  }
  state.context.type_
}

///|
fn pass(type_ : String, stream : Stream, state : State) -> String {
  call_state(state.context.type_, type_, stream, state)
}

///|
fn pop_and_pass(type_ : String, stream : Stream, state : State) -> String {
  match state.context.prev {
    Some(p) => state.context = p
    None => ()
  }
  pass(type_, stream, state)
}

// Parser

///|
fn word_is_tag(word : String) -> Bool {
  has_in(tag_keywords, lower(word))
}

///|
fn word_is_property(word : String) -> Bool {
  let word = lower(word)
  has_in(property_keywords, word) || has_in(font_properties, word)
}

///|
fn word_is_block(word : String) -> Bool {
  has_in(block_keywords, lower(word))
}

///|
fn word_is_vendor_prefix(word : String) -> Bool {
  test_pattern(vendor_prefixes_re, lower(word))
}

///|
fn word_as_value(word : String) -> String {
  let word_lc = lower(word)
  if has_in(tag_keywords, word_lc) {
    "tag"
  } else if has_in(block_keywords, word_lc) {
    "block-keyword"
  } else if has_in(property_keywords, word_lc) ||
    has_in(font_properties, word_lc) {
    "property"
  } else if has_in(value_keywords, word_lc) || has_in(common_atoms, word_lc) {
    "atom"
  } else if word_lc == "return" || has_in(color_keywords, word_lc) {
    "keyword"
  } else if test_pattern(upper_start_re, word) {
    // Font family
    "string"
  } else {
    "variable-2"
  }
}

///|
fn type_is_block(type_ : String, stream : Stream) -> Bool {
  (
    end_of_line(stream) &&
    (type_ == "{" || type_ == "]" || type_ == "hash" || type_ == "qualifier")
  ) ||
  type_ == "block-mixin"
}

///|
fn type_is_interpolation(type_ : String, stream : Stream) -> Bool {
  type_ == "{" && stream.matches(Interpolation, consume=false)
}

///|
fn type_is_pseudo(type_ : String, stream : Stream) -> Bool {
  type_ == ":" && stream.matches(Pseudo, consume=false)
}

///|
fn start_of_line(stream : Stream) -> Bool {
  stream.sol() || stream.matches_leading_token()
}

///|
fn end_of_line(stream : Stream) -> Bool {
  stream.eol() || stream.matches(BlankRest, consume=false)
}

///|
fn first_word_of_line(line : String) -> String {
  first_word(line[:], simple=true)
}

///|
fn set_override(state : State, s : String) -> Unit {
  state.conf.override_style = Some(s)
}

///|
fn override_is(state : State, s : String) -> Bool {
  state.conf.override_style == Some(s)
}

///|
fn block_state(type_ : String, stream : Stream, state : State) -> String {
  if (type_ == "comment" && start_of_line(stream)) ||
    (type_ == "," && end_of_line(stream)) ||
    type_ == "mixin" {
    return push_context(state, stream, "block", indent=0)
  }
  if type_is_interpolation(type_, stream) {
    return push_context(state, stream, "interpolation")
  }
  if end_of_line(stream) && type_ == "]" {
    if !test_pattern(selector_start_re, stream.string) &&
      !word_is_tag(stream.simple_word()) {
      return push_context(state, stream, "block", indent=0)
    }
  }
  if type_is_block(type_, stream) {
    return push_context(state, stream, "block")
  }
  if type_ == "}" && end_of_line(stream) {
    return push_context(state, stream, "block", indent=0)
  }
  if type_ == "variable-name" {
    if test_pattern(placeholder_re, stream.string) ||
      word_is_block(stream.simple_word()) {
      return push_context(state, stream, "variableName")
    } else {
      return push_context(state, stream, "variableName", indent=0)
    }
  }
  if type_ == "=" {
    if !end_of_line(stream) && !word_is_block(stream.simple_word()) {
      return push_context(state, stream, "block", indent=0)
    }
    return push_context(state, stream, "block")
  }
  if type_ == "*" {
    if end_of_line(stream) || stream.matches(StarFollow, consume=false) {
      set_override(state, "tag")
      return push_context(state, stream, "block")
    }
  }
  if type_is_pseudo(type_, stream) {
    return push_context(state, stream, "pseudo")
  }
  if test_pattern(at_block_re, type_) {
    return push_context(
      state,
      stream,
      if end_of_line(stream) {
        "block"
      } else {
        "atBlock"
      },
    )
  }
  if test_pattern(keyframes_re, type_) {
    return push_context(state, stream, "keyframes")
  }
  if test_pattern(extend_re, type_) {
    return push_context(state, stream, "extend", indent=0)
  }
  if type_.get(0) == Some('@') {
    // Property Lookup
    let cur = stream.current()
    if stream.indentation() > 0 && word_is_property(cur[1:].to_owned()) {
      set_override(state, "variable-2")
      return "block"
    }
    if test_pattern(import_re, type_) {
      return push_context(state, stream, "block", indent=0)
    }
    return push_context(state, stream, "block")
  }
  if type_ == "reference" && end_of_line(stream) {
    return push_context(state, stream, "block")
  }
  if type_ == "(" {
    return push_context(state, stream, "parens")
  }
  if type_ == "vendor-prefixes" {
    return push_context(state, stream, "vendorPrefixes")
  }
  if type_ == "word" {
    let word = stream.current()
    set_override(state, word_as_value(word))
    if override_is(state, "property") {
      if start_of_line(stream) {
        return push_context(state, stream, "block", indent=0)
      } else {
        set_override(state, "atom")
        return "block"
      }
    }
    if override_is(state, "tag") {
      // tag is a css value
      if test_pattern(css_value_tag_re, word) {
        if word_is_property(stream.simple_word()) {
          set_override(state, "atom")
          return "block"
        }
      }
      // tag is an attribute
      if stream.bracket_word(word) {
        set_override(state, "atom")
        return "block"
      }
      // tag is a variable
      if test_pattern(tag_variables_re, word) {
        if (start_of_line(stream) && test_pattern(equals_re, stream.string)) ||
          (
            !start_of_line(stream) &&
            !test_pattern(tag_line_start_re, stream.string) &&
            !word_is_tag(stream.simple_word())
          ) {
          set_override(state, "variable-2")
          if word_is_block(stream.simple_word()) {
            return "block"
          }
          return push_context(state, stream, "block", indent=0)
        }
      }
      if end_of_line(stream) {
        return push_context(state, stream, "block")
      }
    }
    if override_is(state, "block-keyword") {
      set_override(state, "keyword")
      // Postfix conditionals
      if stream.current() != "" && !start_of_line(stream) {
        return "block"
      }
      return push_context(state, stream, "block")
    }
    if word == "return" {
      return push_context(state, stream, "block", indent=0)
    }
    // Placeholder selector
    if override_is(state, "variable-2") &&
      test_pattern(placeholder_re, stream.string) {
      return push_context(state, stream, "block")
    }
  }
  state.context.type_
}

///|
fn parens_state(type_ : String, stream : Stream, state : State) -> String {
  if type_ == "(" {
    return push_context(state, stream, "parens")
  }
  if type_ == ")" {
    if state.context.prev is Some(p) && p.type_ == "parens" {
      return pop_context(state)
    }
    let fw = stream.simple_word()
    if (test_pattern(paren_mixin_re, stream.string) && end_of_line(stream)) ||
      word_is_block(fw) ||
      test_pattern(selector_chars_re, fw) ||
      (!test_pattern(assign_line_re, stream.string) && word_is_tag(fw)) {
      return push_context(state, stream, "block")
    }
    if test_pattern(assign_line2_re, stream.string) ||
      test_pattern(paren_num_re, stream.string) ||
      test_pattern(indented_call_re, stream.string) ||
      test_pattern(indented_word_re, stream.string) {
      return push_context(state, stream, "block", indent=0)
    }
    if end_of_line(stream) {
      return push_context(state, stream, "block")
    } else {
      return push_context(state, stream, "block", indent=0)
    }
  }
  if type_.get(0) == Some('@') {
    let cur = stream.current()
    if word_is_property(cur[1:].to_owned()) {
      set_override(state, "variable-2")
    }
  }
  if type_ == "word" {
    let word = stream.current()
    set_override(state, word_as_value(word))
    if override_is(state, "tag") && test_pattern(tag_variables_re, word) {
      set_override(state, "variable-2")
    }
    if override_is(state, "property") || word == "to" {
      set_override(state, "atom")
    }
  }
  if type_ == "variable-name" {
    return push_context(state, stream, "variableName")
  }
  if type_is_pseudo(type_, stream) {
    return push_context(state, stream, "pseudo")
  }
  state.context.type_
}

///|
fn at_block_state(type_ : String, stream : Stream, state : State) -> String {
  if type_ == "(" {
    return push_context(state, stream, "atBlock_parens")
  }
  if type_is_block(type_, stream) {
    return push_context(state, stream, "block")
  }
  if type_is_interpolation(type_, stream) {
    return push_context(state, stream, "interpolation")
  }
  if type_ == "word" {
    let word = lower(stream.current())
    let o = if test_pattern(logic_re, word) {
      "keyword"
    } else if document_types.contains(word) {
      "tag"
    } else if media_types.contains(word) {
      "attribute"
    } else if media_features.contains(word) {
      "property"
    } else if non_standard_property_keywords.contains(word) {
      "string-2"
    } else {
      word_as_value(stream.current())
    }
    set_override(state, o)
    if override_is(state, "tag") && end_of_line(stream) {
      return push_context(state, stream, "block")
    }
  }
  if type_ == "operator" && test_pattern(logic_op_re, stream.current()) {
    set_override(state, "keyword")
  }
  state.context.type_
}

///|
fn call_state(
  name : String,
  type_ : String,
  stream : Stream,
  state : State,
) -> String {
  match name {
    "block" => block_state(type_, stream, state)
    "parens" => parens_state(type_, stream, state)
    "vendorPrefixes" => {
      if type_ == "word" {
        set_override(state, "property")
        return push_context(state, stream, "block", indent=0)
      }
      pop_context(state)
    }
    "pseudo" => {
      if !word_is_property(stream.simple_word()) {
        ignore(stream.matches(Pseudo))
        set_override(state, "variable-3")
        if end_of_line(stream) {
          return push_context(state, stream, "block")
        }
        return pop_context(state)
      }
      pop_and_pass(type_, stream, state)
    }
    "atBlock" => at_block_state(type_, stream, state)
    "atBlock_parens" => {
      if type_ == "{" || type_ == "}" {
        return state.context.type_
      }
      if type_ == ")" {
        if end_of_line(stream) {
          return push_context(state, stream, "block")
        } else {
          return push_context(state, stream, "atBlock")
        }
      }
      if type_ == "word" {
        let word = lower(stream.current())
        set_override(state, word_as_value(word))
        if test_pattern(max_min_re, word) {
          set_override(state, "property")
        }
        if override_is(state, "tag") {
          set_override(
            state,
            if test_pattern(tag_variables_re, word) {
              "variable-2"
            } else {
              "atom"
            },
          )
        }
        return state.context.type_
      }
      at_block_state(type_, stream, state)
    }
    "keyframes" => {
      if stream.indentation() == 0 &&
        (
          (type_ == "}" && start_of_line(stream)) ||
          type_ == "]" ||
          type_ == "hash" ||
          type_ == "qualifier" ||
          word_is_tag(stream.current())
        ) {
        return pop_and_pass(type_, stream, state)
      }
      if type_ == "{" {
        return push_context(state, stream, "keyframes")
      }
      if type_ == "}" {
        if start_of_line(stream) {
          return pop_context(state, current_indent=true)
        } else {
          return push_context(state, stream, "keyframes")
        }
      }
      if type_ == "unit" && test_pattern(percent_re, stream.current()) {
        return push_context(state, stream, "keyframes")
      }
      if type_ == "word" {
        set_override(state, word_as_value(stream.current()))
        if override_is(state, "block-keyword") {
          set_override(state, "keyword")
          return push_context(state, stream, "keyframes")
        }
      }
      if test_pattern(at_block_re, type_) {
        return push_context(
          state,
          stream,
          if end_of_line(stream) {
            "block"
          } else {
            "atBlock"
          },
        )
      }
      if type_ == "mixin" {
        return push_context(state, stream, "block", indent=0)
      }
      state.context.type_
    }
    "interpolation" => {
      if type_ == "{" {
        if pop_context(state) != "" {
          ignore(push_context(state, stream, "block"))
        }
      }
      if type_ == "}" {
        if test_pattern(interp_close_re, stream.string) ||
          (
            test_pattern(alpha_start_re, stream.string) &&
            word_is_tag(stream.simple_word())
          ) {
          return push_context(state, stream, "block")
        }
        if !test_pattern(brace_amp_re, stream.string) ||
          stream.matches(WordFollow, consume=false) {
          return push_context(state, stream, "block", indent=0)
        }
        return push_context(state, stream, "block")
      }
      if type_ == "variable-name" {
        return push_context(state, stream, "variableName", indent=0)
      }
      if type_ == "word" {
        set_override(state, word_as_value(stream.current()))
        if override_is(state, "tag") {
          set_override(state, "atom")
        }
      }
      state.context.type_
    }
    "extend" => {
      if type_ == "[" || type_ == "=" {
        return "extend"
      }
      if type_ == "]" {
        return pop_context(state)
      }
      if type_ == "word" {
        set_override(state, word_as_value(stream.current()))
        return "extend"
      }
      pop_context(state)
    }
    "variableName" => {
      if type_ == "string" ||
        type_ == "[" ||
        type_ == "]" ||
        test_pattern(var_member_re, stream.current()) {
        if test_pattern(dot_word_re, stream.current()) {
          set_override(state, "variable-2")
        }
        return "variableName"
      }
      pop_and_pass(type_, stream, state)
    }
    _ => state.context.type_
  }
}

///|
fn State::read(self : State, stream : Stream) -> String? {
  let state = self
  if state.tokenize is None && stream.eat_space() {
    return None
  }
  let (style, type_) = match state.tokenize {
    Some(t) => run(t, stream, state)
    None => token_base(stream, state)
  }
  state.conf.override_style = style
  state.state = call_state(state.state, type_, stream, state)
  state.conf.override_style
}

///|
pub fn State::indent(
  self : State,
  text_after : String,
  line~ : String = "",
) -> Int32? {
  let state = self
  let indent_unit = state.conf.indent_unit
  let cx = state.context
  let ch = ascii_char(text_after.get(0))
  let mut indent = cx.indent
  let line_first_word = first_word_of_line(text_after)
  let mut line_indent = 0
  for i in 0..<@tokenizer.whitespace_end(line, 0) {
    line_indent += if line[i] == '\t' { indent_unit.max(0) } else { 1 }
  }
  let prev_line_first_word = match cx.prev {
    Some(p) => p.line.first_word
    None => ""
  }
  let prev_line_indent = match cx.prev {
    Some(p) => p.line.indent
    None => line_indent
  }
  if cx.prev is Some(_) &&
    (
      (
        ch == "}" &&
        (
          cx.type_ == "block" ||
          cx.type_ == "atBlock" ||
          cx.type_ == "keyframes"
        )
      ) ||
      (ch == ")" && (cx.type_ == "parens" || cx.type_ == "atBlock_parens")) ||
      (ch == "{" && cx.type_ == "at")
    ) {
    indent = cx.indent - indent_unit
  } else if !test_pattern(close_brace_re, ch) {
    if test_pattern(at_dollar_digit_re, ch) ||
      test_pattern(brace_start_re, text_after) ||
      test_pattern(comment_start_re, text_after) ||
      test_pattern(block_comment_start_re, prev_line_first_word) ||
      test_pattern(assignment_re, text_after) ||
      test_pattern(call_start_re, text_after) ||
      test_pattern(return_re, text_after) ||
      word_is_block(line_first_word) {
      indent = line_indent
    } else if test_pattern(selector_chars_re, ch) ||
      word_is_tag(line_first_word) {
      if test_pattern(trailing_comma_re, prev_line_first_word) {
        indent = prev_line_indent
      } else if test_pattern(leading_ws_re, line) &&
        (
          test_pattern(selector_chars_re, prev_line_first_word) ||
          word_is_tag(prev_line_first_word)
        ) {
        indent = if line_indent <= prev_line_indent {
          prev_line_indent
        } else {
          prev_line_indent + indent_unit
        }
      } else {
        indent = line_indent
      }
    } else if !test_pattern(trailing_comma_re, line) &&
      (
        word_is_vendor_prefix(line_first_word) ||
        word_is_property(line_first_word)
      ) {
      if word_is_block(prev_line_first_word) {
        indent = if line_indent <= prev_line_indent {
          prev_line_indent
        } else {
          prev_line_indent + indent_unit
        }
      } else if test_pattern(brace_start_re, prev_line_first_word) {
        indent = if line_indent <= prev_line_indent {
          line_indent
        } else {
          prev_line_indent + indent_unit
        }
      } else if word_is_vendor_prefix(prev_line_first_word) ||
        word_is_property(prev_line_first_word) {
        indent = if line_indent >= prev_line_indent {
          prev_line_indent
        } else {
          line_indent
        }
      } else if test_pattern(prev_selector_re, prev_line_first_word) ||
        test_pattern(trailing_equals_re, prev_line_first_word) ||
        word_is_tag(prev_line_first_word) ||
        test_pattern(prev_var_re, prev_line_first_word) {
        indent = prev_line_indent + indent_unit
      } else {
        indent = line_indent
      }
    }
  }
  Some(indent)
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : StringView,
  pos : Int32,
  start : Int32,
  line_start : Int32,
  indent : () -> Int32,
  slice : (Int32, Int32) -> String,
) -> (Int32, String?) {
  let stream : Stream = {
    string: line,
    words: self.conf.words(line),
    start,
    pos,
    line_start,
    indent,
    slice,
  }
  let style = self.read(stream)
  (stream.pos, style)
}

///|
/// Documents created by one editor mode share its word cache and style override.
pub fn editor_state_factory(indent_unit : Int32) -> (Int32) -> State {
  let conf : Conf = { indent_unit, override_style: None, recent: None, }
  base => new_state(conf, base)
}

///|
/// Copy the editor state while sharing its context chain, including the
/// current line's first word and indentation. The mode's word cache and
/// temporary style override are shared as well.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}
