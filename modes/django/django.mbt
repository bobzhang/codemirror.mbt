// Django templates mode (port of mode/django/django.js).

///|
using @js {type RegExp}

///|
fn alt_regexp(words : Array[String]) -> RegExp {
  RegExp::new("^\\b(" + words.join("|") + ")\\b")
}

///|
let keywords : RegExp = alt_regexp([
  "block", "endblock", "for", "endfor", "true", "false", "filter", "endfilter", "loop",
  "none", "self", "super", "if", "elif", "endif", "as", "else", "import", "with",
  "endwith", "without", "context", "ifequal", "endifequal", "ifnotequal", "endifnotequal",
  "extends", "include", "load", "comment", "endcomment", "empty", "url", "static",
  "trans", "blocktrans", "endblocktrans", "now", "regroup", "lorem", "ifchanged",
  "endifchanged", "firstof", "debug", "cycle", "csrf_token", "autoescape", "endautoescape",
  "spaceless", "endspaceless", "ssi", "templatetag", "verbatim", "endverbatim", "widthratio",
])

///|
let filters : RegExp = alt_regexp([
  "add", "addslashes", "capfirst", "center", "cut", "date", "default", "default_if_none",
  "dictsort", "dictsortreversed", "divisibleby", "escape", "escapejs", "filesizeformat",
  "first", "floatformat", "force_escape", "get_digit", "iriencode", "join", "last",
  "length", "length_is", "linebreaks", "linebreaksbr", "linenumbers", "ljust", "lower",
  "make_list", "phone2numeric", "pluralize", "pprint", "random", "removetags", "rjust",
  "safe", "safeseq", "slice", "slugify", "stringformat", "striptags", "time", "timesince",
  "timeuntil", "title", "truncatechars", "truncatechars_html", "truncatewords", "truncatewords_html",
  "unordered_list", "upper", "urlencode", "urlize", "urlizetrunc", "wordcount", "wordwrap",
  "yesno",
])

///|
let operators : RegExp = alt_regexp(["==", "!=", "<", ">", "<=", ">="])

///|
let word_operators : RegExp = alt_regexp(["in", "not", "or", "and"])

///|
let open_re : RegExp = RegExp::new("\\{[{%#]")

///|
let dot_nonword_re : RegExp = RegExp::new("\\.\\W+")

///|
let word_re : RegExp = RegExp::new("\\b(\\w+)\\b")

///|
let number_re : RegExp = RegExp::new("\\b\\d+(\\.\\d+)?\\b")

///|
let comment_end_re : RegExp = RegExp::new("^.*?#\\}")

///|
let endcomment_re : RegExp = RegExp::new("\\{%\\s*endcomment\\s*%\\}")

///|
priv enum Tok {
  Base
  InVariable
  InTag
  InComment
  InBlockComment
  /// Delimiter, and whether the previous tokenizer was `InTag`.
  InString(String, Bool)
}

///|
priv struct DjangoState {
  mut tokenize : Tok
  mut escape_next : Bool
  mut wait_dot : Bool
  mut wait_pipe : Bool
  mut wait_property : Bool
  mut wait_filter : Bool
  mut block_comment_tag : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : DjangoState) -> String? {
  if stream.match_str("{{") {
    state.tokenize = InVariable
    return Some("tag")
  } else if stream.match_str("{%") {
    state.tokenize = InTag
    return Some("tag")
  } else if stream.match_str("{#") {
    state.tokenize = InComment
    return Some("comment")
  }
  while stream.next() is Some(_) && !stream.matches(open_re, consume=false) {

  }
  None
}

///|
/// The part shared by variables and tags: property/filter chains, spaces,
/// numbers and strings. `None` means no match.
fn token_common(
  stream : @mode.StringStream,
  state : DjangoState,
  in_tag : Bool,
) -> String?? {
  if state.wait_dot {
    state.wait_dot = false
    if stream.peek() != Some(".") {
      return Some(Some("null"))
    }
    if stream.matches(dot_nonword_re) {
      return Some(Some("error"))
    } else if stream.eat(".") is Some(_) {
      state.wait_property = true
      return Some(Some("null"))
    }
  }
  if state.wait_pipe {
    state.wait_pipe = false
    if stream.peek() != Some("|") {
      return Some(Some("null"))
    }
    if stream.matches(dot_nonword_re) {
      return Some(Some("error"))
    } else if stream.eat("|") is Some(_) {
      state.wait_filter = true
      return Some(Some("null"))
    }
  }
  if state.wait_property {
    state.wait_property = false
    if stream.matches(word_re) {
      state.wait_dot = true // A property can be followed by another property
      state.wait_pipe = true // A property can be followed by a filter
      return Some(Some("property"))
    }
  }
  if state.wait_filter {
    state.wait_filter = false
    if stream.matches(filters) {
      return Some(Some("variable-2"))
    }
  }
  if stream.eat_space() {
    state.wait_property = false
    return Some(Some("null"))
  }
  if stream.matches(number_re) {
    return Some(Some("number"))
  }
  if stream.match_str("'") {
    state.tokenize = InString("'", in_tag)
    return Some(Some("string"))
  } else if stream.match_str("\"") {
    state.tokenize = InString("\"", in_tag)
    return Some(Some("string"))
  }
  None
}

///|
fn reset_waits(state : DjangoState) -> Unit {
  state.wait_property = false
  state.wait_filter = false
  state.wait_dot = false
  state.wait_pipe = false
}

///|
fn in_variable(stream : @mode.StringStream, state : DjangoState) -> String? {
  match token_common(stream, state, false) {
    Some(r) => return r
    None => ()
  }
  if stream.matches(word_re) {
    state.wait_dot = true
    state.wait_pipe = true // A property can be followed by a filter
    return Some("variable")
  }
  if stream.match_str("}}") {
    reset_waits(state)
    state.tokenize = Base
    return Some("tag")
  }
  ignore(stream.next())
  Some("null")
}

///|
fn in_tag(stream : @mode.StringStream, state : DjangoState) -> String? {
  match token_common(stream, state, true) {
    Some(r) => return r
    None => ()
  }
  if stream.matches(operators) {
    return Some("operator")
  }
  if stream.matches(word_operators) {
    return Some("keyword")
  }
  match stream.match_re(keywords) {
    Some(m) => {
      if m.text() == "comment" {
        state.block_comment_tag = true
      }
      return Some("keyword")
    }
    None => ()
  }
  if stream.matches(word_re) {
    state.wait_dot = true
    state.wait_pipe = true // A property can be followed by a filter
    return Some("variable")
  }
  if stream.match_str("%}") {
    reset_waits(state)
    if state.block_comment_tag {
      state.block_comment_tag = false // Release the "lock"
      state.tokenize = InBlockComment
    } else {
      state.tokenize = Base
    }
    return Some("tag")
  }
  ignore(stream.next())
  Some("null")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : DjangoState) -> String? {
  match tok {
    Base => token_base(stream, state)
    InVariable => in_variable(stream, state)
    InTag => in_tag(stream, state)
    InComment => {
      if stream.matches(comment_end_re) {
        state.tokenize = Base
      } else {
        stream.skip_to_end()
      }
      Some("comment")
    }
    InBlockComment =>
      if stream.matches(endcomment_re, consume=false) {
        state.tokenize = InTag
        ignore(stream.match_str("{%"))
        Some("tag")
      } else {
        ignore(stream.next())
        Some("comment")
      }
    InString(delimiter, prev_is_tag) => {
      if !state.escape_next && stream.eat(delimiter) is Some(_) {
        state.tokenize = if prev_is_tag { InTag } else { InVariable }
      } else {
        if state.escape_next {
          state.escape_next = false
        }
        if stream.next() == Some("\\") {
          state.escape_next = true
        }
      }
      Some("string")
    }
  }
}

///|
impl @mode.ModeState for DjangoState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for DjangoState with fn token(self, stream) {
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("django:inner", (_, _) => {
    @mode.Mode::new(
      "django:inner",
      _ => {
        let st : DjangoState = {
          tokenize: Base,
          escape_next: false,
          wait_dot: false,
          wait_pipe: false,
          wait_property: false,
          wait_filter: false,
          block_comment_tag: false,
        }
        st
      },
      block_comment_start="{% comment %}",
      block_comment_end="{% endcomment %}",
    )
  })
  @mode.define_mode("django", (config, _) => {
    @mode.overlay_mode(
      @mode.get_mode(config, @mode.ModeSpec::new("text/html")),
      @mode.get_mode(config, @mode.ModeSpec::new("django:inner")),
    )
  })
  @mode.define_mime("text/x-django", @mode.ModeSpec::new("django"))
}

///|
fn init {
  register()
}
