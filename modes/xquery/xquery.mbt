// XQuery mode (port of mode/xquery/xquery.js).

///|
using @js {type RegExp}

///|
priv enum Tok {
  Base
  XmlComment
  Cdata
  PreProcessing
  Tag(String, Bool)
  Attribute
  Str(String, Tok?)
  Variable
  Comment
}

///|
priv struct Frame {
  type_ : String
  name : String?
  tokenize : Tok?
}

///|
priv struct XqState {
  mut tokenize : Tok
  stack : Array[Frame]
}

///|
let tag_char_re : RegExp = RegExp::new("[^\\s\\u00a0=<>\\\"\\'\\/?]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("^\\d*(?:\\.\\d*)?(?:E[+\\-]?\\d+)?")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_-]")

///|
let paren_ahead_re : RegExp = RegExp::new("^[ \\t]*\\(")

///|
let eqname_dq_re : RegExp = RegExp::new("^[^\\\"]+\\\"\\:")

///|
let eqname_sq_re : RegExp = RegExp::new("^[^\\\"]+\\'\\:")

///|
let attr_start_re : RegExp = RegExp::new("[a-zA-Z_:]")

///|
let attr_re : RegExp = RegExp::new("[-a-zA-Z0-9_:.]")

///|
fn is_in(state : XqState, type_ : String) -> Bool {
  match state.stack.last() {
    Some(f) => f.type_ == type_
    None => false
  }
}

///|
fn push_frame(
  state : XqState,
  type_ : String,
  name? : String,
  tokenize? : Tok,
) -> Unit {
  state.stack.push({ type_, name, tokenize, })
}

///|
fn pop_frame(state : XqState) -> Unit {
  ignore(state.stack.pop())
  state.tokenize = match state.stack.last() {
    Some({ tokenize: Some(t), .. }) => t
    _ => Base
  }
}

///|
fn chain(stream : @mode.StringStream, state : XqState, f : Tok) -> String? {
  state.tokenize = f
  run(f, stream, state)
}

///|
fn is_eqname_ahead(stream : @mode.StringStream) -> Bool {
  let cur = stream.current()
  if cur == "\"" {
    stream.matches(eqname_dq_re, consume=false)
  } else if cur == "'" {
    stream.matches(eqname_sq_re, consume=false)
  } else {
    false
  }
}

///|
/// Consume up to and including `quote` (the original loops forever when the
/// quote is missing; this stops at the end of the line).
fn skip_past(stream : @mode.StringStream, quote : String) -> Unit {
  while stream.next() is Some(c) {
    if c == quote {
      return
    }
  }
}

///|
fn token_base(stream : @mode.StringStream, state : XqState) -> String? {
  let ch = stream.next().unwrap_or("")
  let is_eqname = is_eqname_ahead(stream)
  if ch == "<" {
    // an XML tag (if not in some sub, chained tokenizer)
    if stream.match_str("!--") {
      return chain(stream, state, XmlComment)
    }
    if stream.match_str("![CDATA", consume=false) {
      state.tokenize = Cdata
      return Some("tag")
    }
    if stream.match_str("?", consume=false) {
      return chain(stream, state, PreProcessing)
    }
    let isclose = stream.eat("/") is Some(_)
    ignore(stream.eat_space())
    let mut tag_name = ""
    while stream.eat_re(tag_char_re) is Some(c) {
      tag_name += c
    }
    return chain(stream, state, Tag(tag_name, isclose))
  } else if ch == "{" {
    // start code block
    push_frame(state, "codeblock")
    return None
  } else if ch == "}" {
    // end code block
    pop_frame(state)
    return None
  } else if is_in(state, "tag") {
    // if we're in an XML block
    if ch == ">" {
      return Some("tag")
    } else if ch == "/" && stream.eat(">") is Some(_) {
      pop_frame(state)
      return Some("tag")
    } else {
      return Some("variable")
    }
  } else if digit_re.matches(ch) {
    // if a number
    ignore(stream.match_re(number_re))
    return Some("atom")
  } else if ch == "(" && stream.eat(":") is Some(_) {
    // comment start
    push_frame(state, "comment")
    return chain(stream, state, Comment)
  } else if !is_eqname && (ch == "\"" || ch == "'") {
    // quoted string
    return chain(stream, state, Str(ch, None))
  } else if ch == "$" {
    // variable
    return chain(stream, state, Variable)
  } else if ch == ":" && stream.eat("=") is Some(_) {
    // assignment
    return Some("keyword")
  } else if ch == "(" {
    push_frame(state, "paren")
    return None
  } else if ch == ")" {
    pop_frame(state)
    return None
  } else if ch == "[" {
    push_frame(state, "bracket")
    return None
  } else if ch == "]" {
    pop_frame(state)
    return None
  }
  let mut known = keywords.get(ch)
  // if there's a EQName ahead, consume the rest of the string portion, it's
  // likely a function
  if is_eqname && (ch == "\"" || ch == "'") {
    skip_past(stream, ch)
  }
  // gobble up a word if the character is not known
  if known is None {
    ignore(stream.eat_while_re(word_re))
  }
  // gobble a colon in the case that is a lib func type call fn:doc
  let found_colon = stream.eat(":") is Some(_)
  // if there's not a second colon, gobble another word. Otherwise, it's
  // probably an axis specifier which should get matched as a keyword
  if stream.eat(":") is None && found_colon {
    ignore(stream.eat_while_re(word_re))
  }
  // if the next non whitespace character is an open paren, this is probably
  // a function (if not a keyword of other sort)
  let might_be_function = stream.matches(paren_ahead_re, consume=false)
  // is the word a keyword?
  let word = stream.current()
  known = keywords.get(word)
  // if we think it's a function call but not yet known, set style to
  // variable for now for lack of something better
  if might_be_function && known is None {
    known = Some(("function_call", "variable def"))
  }
  // if the previous word was element, attribute, axis specifier, this word
  // should be the name of that
  if is_in(state, "xmlconstructor") {
    pop_frame(state)
    return Some("variable")
  }
  if word == "element" ||
    word == "attribute" ||
    (known is Some((t, _)) && t == "axis_specifier") {
    push_frame(state, "xmlconstructor")
  }
  match known {
    Some((_, style)) => if style == "" { None } else { Some(style) }
    None => Some("variable")
  }
}

///|
fn token_string(
  quote : String,
  f : Tok?,
  stream : @mode.StringStream,
  state : XqState,
) -> String? {
  if is_in(state, "string") && stream.current() == quote {
    pop_frame(state)
    match f {
      Some(t) => state.tokenize = t
      None => ()
    }
    return Some("string")
  }
  push_frame(state, "string", name=quote, tokenize=Str(quote, f))
  // if we're in a string and in an XML block, allow an embedded code block
  if stream.match_str("{", consume=false) && is_in(state, "attribute") {
    state.tokenize = Base
    return Some("string")
  }
  while stream.next() is Some(ch) {
    if ch == quote {
      pop_frame(state)
      match f {
        Some(t) => state.tokenize = t
        None => ()
      }
      break
    } else if stream.match_str("{", consume=false) && is_in(state, "attribute") {
      // allow an embedded code block in an attribute
      state.tokenize = Base
      return Some("string")
    }
  }
  Some("string")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : XqState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Comment => {
      let mut maybe_end = false
      let mut maybe_nested = false
      let mut nested_count = 0
      while stream.next() is Some(ch) {
        if ch == ")" && maybe_end {
          if nested_count > 0 {
            nested_count -= 1
          } else {
            pop_frame(state)
            break
          }
        } else if ch == ":" && maybe_nested {
          nested_count += 1
        }
        maybe_end = ch == ":"
        maybe_nested = ch == "("
      }
      Some("comment")
    }
    Str(quote, f) => token_string(quote, f, stream, state)
    Variable => {
      // a variable may start with a quoted EQName so if the next character
      // is quote, consume to the next quote
      if stream.eat("\"") is Some(_) {
        skip_past(stream, "\"")
        ignore(stream.eat(":"))
      } else {
        ignore(stream.eat_while_re(word_re))
        if !stream.match_str(":=", consume=false) {
          ignore(stream.eat(":"))
        }
      }
      ignore(stream.eat_while_re(word_re))
      state.tokenize = Base
      Some("variable")
    }
    Tag(name, isclose) => {
      ignore(stream.eat_space())
      if isclose && stream.eat(">") is Some(_) {
        pop_frame(state)
        state.tokenize = Base
        return Some("tag")
      }
      // self closing tag without attributes?
      if stream.eat("/") is None {
        push_frame(state, "tag", name~, tokenize=Base)
      }
      if stream.eat(">") is None {
        state.tokenize = Attribute
        return Some("tag")
      } else {
        state.tokenize = Base
      }
      Some("tag")
    }
    Attribute => {
      let ch = stream.next().unwrap_or("")
      if ch == "/" && stream.eat(">") is Some(_) {
        if is_in(state, "attribute") {
          pop_frame(state)
        }
        if is_in(state, "tag") {
          pop_frame(state)
        }
        return Some("tag")
      }
      if ch == ">" {
        if is_in(state, "attribute") {
          pop_frame(state)
        }
        return Some("tag")
      }
      if ch == "=" {
        return None
      }
      // quoted string
      if ch == "\"" || ch == "'" {
        return chain(stream, state, Str(ch, Some(Attribute)))
      }
      if !is_in(state, "attribute") {
        push_frame(state, "attribute", tokenize=Attribute)
      }
      ignore(stream.eat_re(attr_start_re))
      ignore(stream.eat_while_re(attr_re))
      ignore(stream.eat_space())
      // the case where the attribute has not value and the tag was closed
      if stream.match_str(">", consume=false) ||
        stream.match_str("/", consume=false) {
        pop_frame(state)
        state.tokenize = Base
      }
      Some("attribute")
    }
    XmlComment => {
      while stream.next() is Some(ch) {
        if ch == "-" && stream.match_str("->") {
          state.tokenize = Base
          return Some("comment")
        }
      }
      None
    }
    Cdata => {
      while stream.next() is Some(ch) {
        if ch == "]" && stream.match_str("]") {
          state.tokenize = Base
          return Some("comment")
        }
      }
      None
    }
    PreProcessing => {
      while stream.next() is Some(ch) {
        if ch == "?" && stream.match_str(">") {
          state.tokenize = Base
          return Some("comment meta")
        }
      }
      None
    }
  }
}

///|
impl @mode.ModeState for XqState with fn copy(self) {
  { ..self, stack: self.stack.copy(), }
}

///|
impl @mode.ModeState for XqState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("xquery", (_, _) => {
    @mode.Mode::new(
      "xquery",
      _ => {
        let st : XqState = { tokenize: Base, stack: [], }
        st
      },
      block_comment_start="(:",
      block_comment_end=":)",
    )
  })
  @mode.define_mime("application/xquery", @mode.ModeSpec::new("xquery"))
}

///|
fn init {
  register()
}
