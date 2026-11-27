// Stylus mode (port of mode/stylus/stylus.js).

///|
using @js {type RegExp}

///|
fn re(s : String) -> RegExp {
  RegExp::new(s)
}

///|
fn rei(s : String) -> RegExp {
  RegExp::new(s, flags="i")
}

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
let tag_variables_re : RegExp = rei("^(a|b|i|s|col|em)$")

///|
let document_types_re : RegExp = re(document_types_re_src)

///|
let operators_re : RegExp = re(
  (
    #|^\s*([.]{2,3}|&&|\|\||\*\*|[?!=:]?=|[-+*\/%<>]=?|\?:|\~)
  ),
)

///|
let word_operator_re : RegExp = re(word_operator_re_src)

///|
let vendor_prefixes_re : RegExp = rei(
  (
    #|^\-(moz|ms|o|webkit)-
  ),
)

///|
let first_word_re : RegExp = re(
  (
    #|(^[\w-]+\s*=\s*$)|(^\s*[\w-]+\s*=\s*[\w-])|(^\s*(\.|#|@|\$|\&|\[|\d|\+|::?|\{|\>|~|\/)?\s*[\w-]*([a-z0-9-]|\*|\/\*)(\(|,)?)
  ),
)

///|
let leading_space_re : RegExp = re("^\\s*")

///|
let def_re : RegExp = re(
  (
    #|[\w\\-]
  ),
)

///|
let hex_re : RegExp = rei(
  (
    #|^[0-9a-f]{3}([0-9a-f]([0-9a-f]{2}){0,2})?\b(?!-)
  ),
)

///|
let id_re : RegExp = rei(
  (
    #|^[a-z][\w-]*
  ),
)

///|
let number_re : RegExp = re(
  (
    #|^-?[0-9]?\.?[0-9]
  ),
)

///|
let unit_re : RegExp = rei("[a-z%]")

///|
let important_re : RegExp = rei("^(important|optional)")

///|
let class_re : RegExp = rei(
  (
    #|^\.[a-z][\w-]*
  ),
)

///|
let mixin_re : RegExp = rei(
  (
    #|^[a-z][\w-]*\(
  ),
)

///|
let block_mixin_re : RegExp = rei(
  (
    #|^(\+|-)[a-z][\w-]*\(
  ),
)

///|
let amp_start_re : RegExp = re(
  (
    #|^\s*&
  ),
)

///|
let bem_re : RegExp = re(
  (
    #|^[-_]+[a-z][\w-]*
  ),
)

///|
let reference_re : RegExp = re(
  (
    #|^(\/|&)(-|_|:|\.|#|[a-z])
  ),
)

///|
let lone_amp_re : RegExp = re(
  (
    #|^&{1}\s*$
  ),
)

///|
let word_re : RegExp = rei(
  (
    #|^\$?[-_]*[a-z0-9]+[\w-]*
  ),
)

///|
let member_re : RegExp = rei(
  (
    #|^(\.|\[)[\w-\'\"\]]+
  ),
)

///|
let delimiter_re : RegExp = re(
  (
    #|[:;,{}\[\]\(\)]
  ),
)

///|
let paren_quote_re : RegExp = re(
  (
    #|\s*[\"\')]
  ),
)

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
  indent_unit : Int32
  indent_unit_string : String
  /// The style override, a closure variable of the original.
  mut override : String?
}

///|
priv struct StylusState {
  conf : Conf
  mut tokenize : Tok?
  mut state : String
  mut context : Ctx
}

///|
/// A token: style and type. A missing type is represented by "null" (which
/// is what the original's regexp tests see).
fn token_base(
  stream : @mode.StringStream,
  state : StylusState,
) -> (String?, String) {
  state.context.line.first_word = match first_word_re.match_str(stream.string) {
    Some(m) => leading_space_re.replace(m.text(), "")
    None => ""
  }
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
    ignore(stream.eat_while_re(def_re))
    return (Some("def"), stream.current())
  }
  // ID selector or Hex color
  if ch == "#" {
    ignore(stream.next())
    // Hex color
    if stream.matches(hex_re) {
      return (Some("atom"), "atom")
    }
    // ID selector
    if stream.matches(id_re) {
      return (Some("builtin"), "hash")
    }
  }
  // Vendor prefixes
  if stream.matches(vendor_prefixes_re) {
    return (Some("meta"), "vendor-prefixes")
  }
  // Numbers
  if stream.matches(number_re) {
    ignore(stream.eat_while_re(unit_re))
    return (Some("number"), "unit")
  }
  // !important|optional
  if ch == "!" {
    ignore(stream.next())
    return (
      Some(if stream.matches(important_re) { "keyword" } else { "operator" }),
      "important",
    )
  }
  // Class
  if ch == "." && stream.matches(class_re) {
    return (Some("qualifier"), "qualifier")
  }
  // url url-prefix domain regexp
  if stream.matches(document_types_re) {
    if stream.peek() == Some("(") {
      state.tokenize = Some(Parenthesized)
    }
    return (Some("property"), "word")
  }
  // Mixins / Functions
  if stream.matches(mixin_re) {
    stream.back_up(1)
    return (Some("keyword"), "mixin")
  }
  // Block mixins
  if stream.matches(block_mixin_re) {
    stream.back_up(1)
    return (Some("keyword"), "block-mixin")
  }
  // Parent Reference BEM naming
  if amp_start_re.matches(stream.string) && stream.matches(bem_re) {
    return (Some("qualifier"), "qualifier")
  }
  // / Root Reference & Parent Reference
  if stream.matches(reference_re) {
    stream.back_up(1)
    return (Some("variable-3"), "reference")
  }
  if stream.matches(lone_amp_re) {
    return (Some("variable-3"), "reference")
  }
  // Word operator
  if stream.matches(word_operator_re) {
    return (Some("operator"), "operator")
  }
  // Word
  if stream.matches(word_re) {
    // Variable
    if stream.matches(member_re, consume=false) {
      if !word_is_tag(stream.current()) {
        ignore(stream.match_str("."))
        return (Some("variable-2"), "variable-name")
      }
    }
    return (Some("variable-2"), "word")
  }
  // Operators
  if stream.matches(operators_re) {
    return (Some("operator"), stream.current())
  }
  // Delimiters
  if ch != "" && delimiter_re.matches(ch) {
    ignore(stream.next())
    return (None, ch)
  }
  // Non-detected items
  ignore(stream.next())
  (None, "null")
}

///|
fn run(
  tok : Tok,
  stream : @mode.StringStream,
  state : StylusState,
) -> (String?, String) {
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
      if !stream.matches(paren_quote_re, consume=false) {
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
  state : StylusState,
  stream : @mode.StringStream,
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
fn pop_context(state : StylusState, current_indent~ : Bool = false) -> String {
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
fn pass(
  type_ : String,
  stream : @mode.StringStream,
  state : StylusState,
) -> String {
  call_state(state.context.type_, type_, stream, state)
}

///|
fn pop_and_pass(
  type_ : String,
  stream : @mode.StringStream,
  state : StylusState,
) -> String {
  match state.context.prev {
    Some(p) => state.context = p
    None => ()
  }
  pass(type_, stream, state)
}

// Parser

///|
fn word_is_tag(word : String) -> Bool {
  has_in(tag_keywords, @js.to_lower(word))
}

///|
fn word_is_property(word : String) -> Bool {
  let word = @js.to_lower(word)
  has_in(property_keywords, word) || has_in(font_properties, word)
}

///|
fn word_is_block(word : String) -> Bool {
  has_in(block_keywords, @js.to_lower(word))
}

///|
fn word_is_vendor_prefix(word : String) -> Bool {
  vendor_prefixes_re.matches(@js.to_lower(word))
}

///|
let upper_start_re : RegExp = re("^[A-Z]")

///|
fn word_as_value(word : String) -> String {
  let word_lc = @js.to_lower(word)
  if word_is_tag(word) {
    "tag"
  } else if word_is_block(word) {
    "block-keyword"
  } else if word_is_property(word) {
    "property"
  } else if has_in(value_keywords, word_lc) || has_in(common_atoms, word_lc) {
    "atom"
  } else if word_lc == "return" || has_in(color_keywords, word_lc) {
    "keyword"
  } else if upper_start_re.matches(word) {
    // Font family
    "string"
  } else {
    "variable-2"
  }
}

///|
fn type_is_block(type_ : String, stream : @mode.StringStream) -> Bool {
  (
    end_of_line(stream) &&
    (type_ == "{" || type_ == "]" || type_ == "hash" || type_ == "qualifier")
  ) ||
  type_ == "block-mixin"
}

///|
let interpolation_re : RegExp = rei(
  (
    #|^\s*\$?[\w-]+
  ),
)

///|
fn type_is_interpolation(type_ : String, stream : @mode.StringStream) -> Bool {
  type_ == "{" && stream.matches(interpolation_re, consume=false)
}

///|
let pseudo_re : RegExp = re("^[a-z-]+")

///|
fn type_is_pseudo(type_ : String, stream : @mode.StringStream) -> Bool {
  type_ == ":" && stream.matches(pseudo_re, consume=false)
}

///|
let escape_re : RegExp = RegExp::new(
  (
    #|[-[\]{}()*+?.,\\^$|#\s]
  ),
  flags="g",
)

///|
extern "js" fn escape_regexp(re : RegExp, text : String) -> String =
  #|(r, t) => t.replace(r, "\\$&")

///|
fn start_of_line(stream : @mode.StringStream) -> Bool {
  stream.sol() ||
  re("^\\s*" + escape_regexp(escape_re, stream.current())).matches(
    stream.string,
  )
}

///|
let blank_rest_re : RegExp = re("^\\s*$")

///|
fn end_of_line(stream : @mode.StringStream) -> Bool {
  stream.eol() || stream.matches(blank_rest_re, consume=false)
}

///|
let first_word_of_line_re : RegExp = rei(
  (
    #|^\s*[-_]*[a-z0-9]+[\w-]*
  ),
)

///|
fn first_word_of_line(line : String) -> String {
  match first_word_of_line_re.match_str(line) {
    Some(m) => leading_space_re.replace(m.text(), "")
    None => ""
  }
}

///|
fn set_override(state : StylusState, s : String) -> Unit {
  state.conf.override = Some(s)
}

///|
fn override_is(state : StylusState, s : String) -> Bool {
  state.conf.override == Some(s)
}

///|
let selector_start_re : RegExp = re(
  (
    #|^\s*(\.|#|:|\[|\*|&)
  ),
)

///|
let placeholder_re : RegExp = re(
  (
    #|^\s?\$[\w-\.\[\]\'\"]+$
  ),
)

///|
let star_follow_re : RegExp = re(
  (
    #|\s*(,|\.|#|\[|:|{)
  ),
)

///|
let at_block_re : RegExp = re("@(font-face|media|supports|(-moz-)?document)")

///|
let keyframes_re : RegExp = re("@(-(moz|ms|o|webkit)-)?keyframes$")

///|
let extend_re : RegExp = re("@extends?")

///|
let import_re : RegExp = re("(@import|@require|@charset)")

///|
let css_value_tag_re : RegExp = re("embed|menu|pre|progress|sub|table")

///|
let tag_line_start_re : RegExp = re(
  (
    #|^(\s*\.|#|\&|\[|\/|>|\*)
  ),
)

///|
let equals_re : RegExp = re("=")

///|
fn block_state(
  type_ : String,
  stream : @mode.StringStream,
  state : StylusState,
) -> String {
  if (type_ == "comment" && start_of_line(stream)) ||
    (type_ == "," && end_of_line(stream)) ||
    type_ == "mixin" {
    return push_context(state, stream, "block", indent=0)
  }
  if type_is_interpolation(type_, stream) {
    return push_context(state, stream, "interpolation")
  }
  if end_of_line(stream) && type_ == "]" {
    if !selector_start_re.matches(stream.string) &&
      !word_is_tag(first_word_of_line(stream.string)) {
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
    if placeholder_re.matches(stream.string) ||
      word_is_block(first_word_of_line(stream.string)) {
      return push_context(state, stream, "variableName")
    } else {
      return push_context(state, stream, "variableName", indent=0)
    }
  }
  if type_ == "=" {
    if !end_of_line(stream) && !word_is_block(first_word_of_line(stream.string)) {
      return push_context(state, stream, "block", indent=0)
    }
    return push_context(state, stream, "block")
  }
  if type_ == "*" {
    if end_of_line(stream) || stream.matches(star_follow_re, consume=false) {
      set_override(state, "tag")
      return push_context(state, stream, "block")
    }
  }
  if type_is_pseudo(type_, stream) {
    return push_context(state, stream, "pseudo")
  }
  if at_block_re.matches(type_) {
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
  if keyframes_re.matches(type_) {
    return push_context(state, stream, "keyframes")
  }
  if extend_re.matches(type_) {
    return push_context(state, stream, "extend", indent=0)
  }
  if @js.str_char_at(type_, 0) == "@" {
    // Property Lookup
    let cur = stream.current()
    if stream.indentation() > 0 &&
      word_is_property(@js.str_slice(cur, 1, cur.length())) {
      set_override(state, "variable-2")
      return "block"
    }
    if import_re.matches(type_) {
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
      if css_value_tag_re.matches(word) {
        if word_is_property(first_word_of_line(stream.string)) {
          set_override(state, "atom")
          return "block"
        }
      }
      // tag is an attribute
      if re("\\[\\s*" + word + "|" + word + "\\s*\\]").matches(stream.string) {
        set_override(state, "atom")
        return "block"
      }
      // tag is a variable
      if tag_variables_re.matches(word) {
        if (start_of_line(stream) && equals_re.matches(stream.string)) ||
          (
            !start_of_line(stream) &&
            !tag_line_start_re.matches(stream.string) &&
            !word_is_tag(first_word_of_line(stream.string))
          ) {
          set_override(state, "variable-2")
          if word_is_block(first_word_of_line(stream.string)) {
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
    if override_is(state, "variable-2") && placeholder_re.matches(stream.string) {
      return push_context(state, stream, "block")
    }
  }
  state.context.type_
}

///|
let paren_mixin_re : RegExp = rei(
  (
    #|^[a-z][\w-]*\(
  ),
)

///|
let selector_chars_re : RegExp = re(
  (
    #|(\.|#|:|\[|\*|&|>|~|\+|\/)
  ),
)

///|
let assign_line_re : RegExp = re(
  (
    #|^-?[a-z][\w-\.\[\]\'\"]*\s*=
  ),
)

///|
let assign_line2_re : RegExp = re(
  (
    #|^[\$-]?[a-z][\w-\.\[\]\'\"]*\s*=
  ),
)

///|
let paren_num_re : RegExp = re(
  (
    #|^\s*(\(|\)|[0-9])
  ),
)

///|
let indented_call_re : RegExp = rei(
  (
    #|^\s+[a-z][\w-]*\(
  ),
)

///|
let indented_word_re : RegExp = rei(
  (
    #|^\s+[\$-]?[a-z]
  ),
)

///|
fn parens_state(
  type_ : String,
  stream : @mode.StringStream,
  state : StylusState,
) -> String {
  if type_ == "(" {
    return push_context(state, stream, "parens")
  }
  if type_ == ")" {
    if state.context.prev is Some(p) && p.type_ == "parens" {
      return pop_context(state)
    }
    let fw = first_word_of_line(stream.string)
    if (paren_mixin_re.matches(stream.string) && end_of_line(stream)) ||
      word_is_block(fw) ||
      selector_chars_re.matches(fw) ||
      (!assign_line_re.matches(stream.string) && word_is_tag(fw)) {
      return push_context(state, stream, "block")
    }
    if assign_line2_re.matches(stream.string) ||
      paren_num_re.matches(stream.string) ||
      indented_call_re.matches(stream.string) ||
      indented_word_re.matches(stream.string) {
      return push_context(state, stream, "block", indent=0)
    }
    if end_of_line(stream) {
      return push_context(state, stream, "block")
    } else {
      return push_context(state, stream, "block", indent=0)
    }
  }
  if @js.str_char_at(type_, 0) == "@" {
    let cur = stream.current()
    if word_is_property(@js.str_slice(cur, 1, cur.length())) {
      set_override(state, "variable-2")
    }
  }
  if type_ == "word" {
    let word = stream.current()
    set_override(state, word_as_value(word))
    if override_is(state, "tag") && tag_variables_re.matches(word) {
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
let logic_re : RegExp = re("^(only|not|and|or)$")

///|
let logic_op_re : RegExp = re("^(not|and|or)$")

///|
let max_min_re : RegExp = re("^(max|min)")

///|
fn at_block_state(
  type_ : String,
  stream : @mode.StringStream,
  state : StylusState,
) -> String {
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
    let word = @js.to_lower(stream.current())
    let o = if logic_re.matches(word) {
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
  if type_ == "operator" && logic_op_re.matches(stream.current()) {
    set_override(state, "keyword")
  }
  state.context.type_
}

///|
let percent_re : RegExp = re("^[0-9]+\\%$")

///|
let interp_close_re : RegExp = rei(
  (
    #|^\s*(\.|#|:|\[|\*|&|>|~|\+|\/)
  ),
)

///|
let alpha_start_re : RegExp = rei("^\\s*[a-z]")

///|
let brace_amp_re : RegExp = re(
  (
    #|^(\{|\s*\&)
  ),
)

///|
let word_follow_re : RegExp = re(
  (
    #|\s*[\w-]
  ),
)

///|
let var_member_re : RegExp = re(
  (
    #|^(\.|\$)
  ),
)

///|
let dot_word_re : RegExp = rei(
  (
    #|^\.[\w-]+
  ),
)

///|
fn call_state(
  name : String,
  type_ : String,
  stream : @mode.StringStream,
  state : StylusState,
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
      if !word_is_property(first_word_of_line(stream.string)) {
        ignore(stream.matches(pseudo_re))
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
        let word = @js.to_lower(stream.current())
        set_override(state, word_as_value(word))
        if max_min_re.matches(word) {
          set_override(state, "property")
        }
        if override_is(state, "tag") {
          set_override(
            state,
            if tag_variables_re.matches(word) {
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
      if type_ == "unit" && percent_re.matches(stream.current()) {
        return push_context(state, stream, "keyframes")
      }
      if type_ == "word" {
        set_override(state, word_as_value(stream.current()))
        if override_is(state, "block-keyword") {
          set_override(state, "keyword")
          return push_context(state, stream, "keyframes")
        }
      }
      if at_block_re.matches(type_) {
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
        if interp_close_re.matches(stream.string) ||
          (
            alpha_start_re.matches(stream.string) &&
            word_is_tag(first_word_of_line(stream.string))
          ) {
          return push_context(state, stream, "block")
        }
        if !brace_amp_re.matches(stream.string) ||
          stream.matches(word_follow_re, consume=false) {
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
        var_member_re.matches(stream.current()) {
        if dot_word_re.matches(stream.current()) {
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
impl @mode.ModeState for StylusState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for StylusState with fn token(self, stream) {
  let state = self
  if state.tokenize is None && stream.eat_space() {
    return None
  }
  let (style, type_) = match state.tokenize {
    Some(t) => run(t, stream, state)
    None => token_base(stream, state)
  }
  state.conf.override = style
  state.state = call_state(state.state, type_, stream, state)
  state.conf.override
}

///|
let tab_re : RegExp = RegExp::new("\\t", flags="g")

///|
let close_brace_re : RegExp = re("(\\})")

///|
let at_dollar_digit_re : RegExp = re("@|\\$|\\d")

///|
let brace_start_re : RegExp = re("^\\{")

///|
let comment_start_re : RegExp = re(
  (
    #|^\s*\/(\/|\*)
  ),
)

///|
let block_comment_start_re : RegExp = re(
  (
    #|^\s*\/\*
  ),
)

///|
let assignment_re : RegExp = rei(
  (
    #|^\s*[\w-\.\[\]\'\"]+\s*(\?|:|\+)?=
  ),
)

///|
let call_start_re : RegExp = rei(
  (
    #|^(\+|-)?[a-z][\w-]*\(
  ),
)

///|
let return_re : RegExp = re("^return")

///|
let trailing_comma_re : RegExp = re(",\\s*$")

///|
let leading_ws_re : RegExp = re("^\\s+")

///|
let prev_selector_re : RegExp = re(
  (
    #|^(\.|#|:|\[|\*|&|@|\+|\-|>|~|\/)
  ),
)

///|
let trailing_equals_re : RegExp = re("=\\s*$")

///|
let prev_var_re : RegExp = re(
  (
    #|^\$[\w-\.\[\]\'\"]
  ),
)

///|
impl @mode.ModeState for StylusState with fn indent(self, text_after, line) {
  let state = self
  let indent_unit = state.conf.indent_unit
  let cx = state.context
  let ch = @js.str_char_at(text_after, 0)
  let mut indent = cx.indent
  let line_first_word = first_word_of_line(text_after)
  let line_indent = match leading_space_re.match_str(line) {
    Some(m) => tab_re.replace(m.text(), state.conf.indent_unit_string).length()
    None => 0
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
  } else if !close_brace_re.matches(ch) {
    if at_dollar_digit_re.matches(ch) ||
      brace_start_re.matches(text_after) ||
      comment_start_re.matches(text_after) ||
      block_comment_start_re.matches(prev_line_first_word) ||
      assignment_re.matches(text_after) ||
      call_start_re.matches(text_after) ||
      return_re.matches(text_after) ||
      word_is_block(line_first_word) {
      indent = line_indent
    } else if selector_chars_re.matches(ch) || word_is_tag(line_first_word) {
      if trailing_comma_re.matches(prev_line_first_word) {
        indent = prev_line_indent
      } else if leading_ws_re.matches(line) &&
        (
          selector_chars_re.matches(prev_line_first_word) ||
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
    } else if !trailing_comma_re.matches(line) &&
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
      } else if brace_start_re.matches(prev_line_first_word) {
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
      } else if prev_selector_re.matches(prev_line_first_word) ||
        trailing_equals_re.matches(prev_line_first_word) ||
        word_is_tag(prev_line_first_word) ||
        prev_var_re.matches(prev_line_first_word) {
        indent = prev_line_indent + indent_unit
      } else {
        indent = line_indent
      }
    }
  }
  Some(indent)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("stylus", (config, _) => {
    let mut unit_string = ""
    while unit_string.length() < config.indent_unit {
      unit_string += " "
    }
    let conf : Conf = {
      indent_unit: config.indent_unit,
      indent_unit_string: unit_string,
      override: None,
    }
    @mode.Mode::new(
      "stylus",
      base => {
        let st : StylusState = {
          conf,
          tokenize: None,
          state: "block",
          context: {
            type_: "block",
            indent: base,
            prev: None,
            line: { first_word: "", indent: 0, },
          },
        }
        st
      },
      has_indent=true,
      electric_chars="}",
      block_comment_start="/*",
      block_comment_end="*/",
      block_comment_continue=" * ",
      line_comment="//",
      props={ "fold": "indent" },
    )
  })
  let hint = @js.JsVal::array()
  for w in hint_words_list {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "stylus", hint)
  @mode.define_mime("text/x-styl", @mode.ModeSpec::new("stylus"))
}

///|
fn init {
  register()
}
