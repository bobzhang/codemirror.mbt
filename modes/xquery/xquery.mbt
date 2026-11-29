///|
#derive(Eq)
priv enum Context {
  CodeBlock
  Element
  Paren
  InComment
  Bracket
  Constructor
  InString
  InAttribute
}

///|
priv enum Tok {
  Base
  XmlComment
  Cdata
  PreProcessing
  Tag(Bool)
  Attribute
  Str(UInt16, Tok?)
  Variable
  Comment
}

///|
priv struct Frame {
  type_ : Context
  tokenize : Tok?
}

///|
pub struct State {
  priv mut tokenize : Tok
  priv stack : Array[Frame]
}

///|
fn is_in(state : State, type_ : Context) -> Bool {
  match state.stack.last() {
    Some(f) => f.type_ == type_
    None => false
  }
}

///|
fn push_frame(state : State, type_ : Context, tokenize? : Tok) -> Unit {
  state.stack.push({ type_, tokenize, })
}

///|
fn pop_frame(state : State) -> Unit {
  ignore(state.stack.pop())
  state.tokenize = match state.stack.last() {
    Some({ tokenize: Some(t), .. }) => t
    _ => Base
  }
}

///|
fn chain(stream : Cursor, state : State, f : Tok) -> String? {
  state.tokenize = f
  run(f, stream, state)
}

///|
fn is_eqname_ahead(stream : Cursor) -> Bool {
  let q = stream.current_unit()
  guard q is Some('\'' | '"') else { return false }
  let from = index(stream.line, stream.pos)
  let stop = stream.find("\"", from).unwrap_or(stream.line.length())
  if q == Some('"') {
    stop > from && stream.line.get(stop + 1) == Some(':')
  } else {
    // This is [^"]+': in the original, so intervening single quotes count.
    stream.find("':", (from + 1).min(stream.line.length())) is Some(i) &&
    i < stop
  }
}

///|
/// Consume up to and including `quote` (the original loops forever when the
/// quote is missing; this stops at the end of the line).
fn skip_past(stream : Cursor, quote : UInt16) -> Unit {
  while stream.next() is Some(c) {
    if c == quote {
      return
    }
  }
}

///|
fn token_base(stream : Cursor, state : State) -> String? {
  let ch = stream.next().unwrap_or(0xFFFF)
  let is_eqname = is_eqname_ahead(stream)
  if ch == '<' {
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
    let isclose = stream.eat('/') is Some(_)
    ignore(stream.eat_space())
    ignore(stream.skip(tag_char))
    return chain(stream, state, Tag(isclose))
  } else if ch == '{' {
    // start code block
    push_frame(state, CodeBlock)
    return None
  } else if ch == '}' {
    // end code block
    pop_frame(state)
    return None
  } else if is_in(state, Element) {
    // if we're in an XML block
    if ch == '>' {
      return Some("tag")
    } else if ch == '/' && stream.eat('>') is Some(_) {
      pop_frame(state)
      return Some("tag")
    } else {
      return Some("variable")
    }
  } else if ch is ('0'..<='9') {
    // if a number
    stream.number_tail()
    return Some("atom")
  } else if ch == '(' && stream.eat(':') is Some(_) {
    // comment start
    push_frame(state, InComment)
    return chain(stream, state, Comment)
  } else if !is_eqname && (ch == '"' || ch == '\'') {
    // quoted string
    return chain(stream, state, Str(ch, None))
  } else if ch == '$' {
    // variable
    return chain(stream, state, Variable)
  } else if ch == ':' && stream.eat('=') is Some(_) {
    // assignment
    return Some("keyword")
  } else if ch == '(' {
    push_frame(state, Paren)
    return None
  } else if ch == ')' {
    pop_frame(state)
    return None
  } else if ch == '[' {
    push_frame(state, Bracket)
    return None
  } else if ch == ']' {
    pop_frame(state)
    return None
  }
  let mut known = if ch <= 127 {
    keywords.get(ch.to_int().unsafe_to_char().to_string())
  } else {
    None
  }
  // if there's a EQName ahead, consume the rest of the string portion, it's
  // likely a function
  if is_eqname && (ch == '"' || ch == '\'') {
    skip_past(stream, ch)
  }
  // gobble up a word if the character is not known
  if known is None {
    ignore(stream.skip(word))
  }
  // gobble a colon in the case that is a lib func type call fn:doc
  let found_colon = stream.eat(':') is Some(_)
  // if there's not a second colon, gobble another word. Otherwise, it's
  // probably an axis specifier which should get matched as a keyword
  if stream.eat(':') is None && found_colon {
    ignore(stream.skip(word))
  }
  // if the next non whitespace character is an open paren, this is probably
  // a function (if not a keyword of other sort)
  let might_be_function = stream.paren_ahead()
  // is the word a keyword?
  let word = stream.keyword_text()
  known = keywords.get(word)
  // if we think it's a function call but not yet known, set style to
  // variable for now for lack of something better
  if might_be_function && known is None {
    known = Some(("function_call", "variable def"))
  }
  // if the previous word was element, attribute, axis specifier, this word
  // should be the name of that
  if is_in(state, Constructor) {
    pop_frame(state)
    return Some("variable")
  }
  if word == "element" ||
    word == "attribute" ||
    (known is Some((t, _)) && t == "axis_specifier") {
    push_frame(state, Constructor)
  }
  match known {
    Some((_, style)) => if style == "" { None } else { Some(style) }
    None => Some("variable")
  }
}

///|
fn token_string(
  quote : UInt16,
  f : Tok?,
  stream : Cursor,
  state : State,
) -> String? {
  if is_in(state, InString) && stream.current_unit() == Some(quote) {
    pop_frame(state)
    match f {
      Some(t) => state.tokenize = t
      None => ()
    }
    return Some("string")
  }
  push_frame(state, InString, tokenize=Str(quote, f))
  // if we're in a string and in an XML block, allow an embedded code block
  if stream.match_str("{", consume=false) && is_in(state, InAttribute) {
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
    } else if stream.match_str("{", consume=false) && is_in(state, InAttribute) {
      // allow an embedded code block in an attribute
      state.tokenize = Base
      return Some("string")
    }
  }
  Some("string")
}

///|
fn run(tok : Tok, stream : Cursor, state : State) -> String? {
  match tok {
    Base => token_base(stream, state)
    Comment => {
      let mut maybe_end = false
      let mut maybe_nested = false
      let mut nested_count = 0
      while stream.next() is Some(ch) {
        if ch == ')' && maybe_end {
          if nested_count > 0 {
            nested_count -= 1
          } else {
            pop_frame(state)
            break
          }
        } else if ch == ':' && maybe_nested {
          nested_count += 1
        }
        maybe_end = ch == ':'
        maybe_nested = ch == '('
      }
      Some("comment")
    }
    Str(quote, f) => token_string(quote, f, stream, state)
    Variable => {
      // a variable may start with a quoted EQName so if the next character
      // is quote, consume to the next quote
      if stream.eat('"') is Some(_) {
        skip_past(stream, '"')
        ignore(stream.eat(':'))
      } else {
        ignore(stream.skip(word))
        if !stream.match_str(":=", consume=false) {
          ignore(stream.eat(':'))
        }
      }
      ignore(stream.skip(word))
      state.tokenize = Base
      Some("variable")
    }
    Tag(isclose) => {
      ignore(stream.eat_space())
      if isclose && stream.eat('>') is Some(_) {
        pop_frame(state)
        state.tokenize = Base
        return Some("tag")
      }
      // self closing tag without attributes?
      if stream.eat('/') is None {
        push_frame(state, Element, tokenize=Base)
      }
      if stream.eat('>') is None {
        state.tokenize = Attribute
        return Some("tag")
      } else {
        state.tokenize = Base
      }
      Some("tag")
    }
    Attribute => {
      let ch = stream.next().unwrap_or(0xFFFF)
      if ch == '/' && stream.eat('>') is Some(_) {
        if is_in(state, InAttribute) {
          pop_frame(state)
        }
        if is_in(state, Element) {
          pop_frame(state)
        }
        return Some("tag")
      }
      if ch == '>' {
        if is_in(state, InAttribute) {
          pop_frame(state)
        }
        return Some("tag")
      }
      if ch == '=' {
        return None
      }
      // quoted string
      if ch == '"' || ch == '\'' {
        return chain(stream, state, Str(ch, Some(Attribute)))
      }
      if !is_in(state, InAttribute) {
        push_frame(state, InAttribute, tokenize=Attribute)
      }
      ignore(stream.eat_if(attr_start))
      ignore(stream.skip(attr_char))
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
        if ch == '-' && stream.match_str("->") {
          state.tokenize = Base
          return Some("comment")
        }
      }
      None
    }
    Cdata => {
      while stream.next() is Some(ch) {
        if ch == ']' && stream.match_str("]") {
          state.tokenize = Base
          return Some("comment")
        }
      }
      None
    }
    PreProcessing => {
      while stream.next() is Some(ch) {
        if ch == '?' && stream.match_str(">") {
          state.tokenize = Base
          return Some("comment meta")
        }
      }
      None
    }
  }
}

///|
pub fn State::new() -> State {
  { tokenize: Base, stack: [], }
}

///|
fn State::read(self : State, stream : Cursor) -> String? {
  if stream.eat_space() {
    None
  } else {
    run(self.tokenize, stream, self)
  }
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let hits : Map[String, (Int32, Int32?)] = Map([])
  let cursor : Cursor = {
    line,
    start: 0,
    pos: 0,
    search: (needle, from) => {
      match hits.get(needle) {
        Some((lo, hit)) if lo <= from && from <= hit.unwrap_or(line.length()) =>
          hit
        _ => {
          let hit = find_at(line, needle, from)
          hits[needle] = (from, hit)
          hit
        }
      }
    },
  }
  @lexer.spans_from_code_units(line, pos => {
    cursor.start = pos
    cursor.pos = pos
    let style = self.read(cursor)
    (cursor.pos, style)
  })
}

///|
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
