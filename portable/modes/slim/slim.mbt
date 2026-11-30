// Slim template tokenization, shared by the browser and standalone backends.

///|
let embedded : Array[(String, String)] = [
  ("ruby", "ruby"),
  ("javascript", "javascript"),
  ("css", "text/css"),
  ("sass", "text/x-sass"),
  ("scss", "text/x-scss"),
  ("less", "text/x-less"),
  ("styl", "text/x-styl"), // no highlighting so far
  ("coffee", "coffeescript"),
  ("asciidoc", "text/x-asciidoc"),
  ("markdown", "text/x-markdown"),
  ("textile", "text/x-textile"), // no highlighting so far
  ("creole", "text/x-creole"), // no highlighting so far
  ("wiki", "text/x-wiki"), // no highlighting so far
  ("mediawiki", "text/x-mediawiki"), // no highlighting so far
  ("rdoc", "text/x-rdoc"), // no highlighting so far
  ("builder", "text/x-builder"), // no highlighting so far
  ("nokogiri", "text/x-nokogiri"), // no highlighting so far
  ("erb", "application/x-erb"),
]

///|
fn map_style(style : String?) -> String? {
  match style {
    Some("commentLine") => Some("comment")
    Some("slimSwitch") => Some("operator special")
    Some("slimTag") => Some("tag")
    Some("slimId") => Some("attribute def")
    Some("slimClass") => Some("attribute qualifier")
    Some("slimAttribute") => Some("attribute")
    Some("slimSubmode") => Some("keyword special")
    Some("closeAttributeTag" | "slimDoctype" | "lineContinuation") => None
    s => s
  }
}

///|
fn closing(c : String) -> String? {
  match c {
    "{" => Some("}")
    "[" => Some("]")
    "(" => Some(")")
    _ => None
  }
}

///|
/// The tokenizer functions. Those with data stand for closures of the
/// original, and are compared by identity (`physical_equal`) like them.
priv enum Tok[T] {
  Slim
  SlimTag
  SlimTagExtras
  SlimClass
  SlimAttribute
  SlimAttributeAssign
  SlimAttributeValue
  SlimAttributeSymbols
  SlimContent
  Ruby
  Html
  Comment
  AttributeWrapper
  AttributeWrapperAssign
  AttributeWrapperValue
  Sub
  FirstSub
  DoctypeLine
  Backup(Int32, Tok[T], String?)
  Restore(Int32, Tok[T], String?)
  LineContinuable(Int32, Tok[T])
  CommaContinuable(Int32, Tok[T])
  RubyInQuote(String, Tok[T])
  StartRubySplat(Ref[T?], Tok[T])
  RunSplat(Ref[T?], Tok[T])
  StartHtmlLine(Tok[T])
  ReadQuoted(String, String, Bool, Bool, Tok[T])
}

///|
priv struct Stack[T] {
  parent : Stack[T]?
  style : String
  indented : Int32
  tokenize : Tok[T]
  line : Tok[T]?
  end_quote : String?
}

///|
priv struct Conf[T] {
  fresh : (String) -> T
  filter : (String) -> T
  at_base : (T) -> Bool
  has_parent : (T) -> Bool
}

///|
/// Slim scanner with host-provided language states and filter readers.
pub struct SlimState[T] {
  priv conf : Conf[T]
  priv html_state : T
  priv mut ruby_state : T
  priv mut sub_state : T?
  priv mut stack : Stack[T]?
  priv mut sub_offset : Int32
  priv mut tokenize : Tok[T]
  priv mut line : Tok[T]
  priv mut indented : Int32
  priv mut start_of_line : Bool
}

///|
fn[T] push_stack(
  state : SlimState[T],
  style : String,
  indented : Int32,
  tokenize : Tok[T],
  line? : Tok[T],
  end_quote? : String,
) -> Unit {
  state.stack = Some({
    parent: state.stack,
    style,
    indented,
    tokenize,
    line,
    end_quote,
  })
}

///|
fn[T] maybe_backup(
  stream : Stream[T],
  state : SlimState[T],
  style : String?,
) -> String? {
  let cur = stream.current()
  for i in 1..<cur.length() {
    if cur[i - 1] != '\\' && cur[i] == '#' && cur.get(i + 1) == Some('{') {
      state.tokenize = Backup(stream.pos, state.tokenize, style)
      stream.back_up(cur.length() - i)
      break
    }
  }
  style
}

///|
fn[T] continue_line(state : SlimState[T], column : Int32) -> Unit {
  push_stack(state, "continuation", column, state.line)
  state.line = state.tokenize
}

///|
fn[T] finish_continue(state : SlimState[T]) -> Unit {
  if physical_equal(state.line, state.tokenize) {
    match state.stack {
      Some(s) => {
        state.line = s.tokenize
        state.stack = s.parent
      }
      None => ()
    }
  }
}

///|
fn[T] ruby(stream : Stream[T], state : SlimState[T]) -> String? {
  (stream.child)(state.ruby_state, stream, None)
}

///|
fn[T] html(stream : Stream[T], state : SlimState[T]) -> String? {
  if stream.matches(Interp) {
    state.tokenize = RubyInQuote("}", state.tokenize)
    return None
  }
  let style = (stream.child)(state.html_state, stream, None)
  maybe_backup(stream, state, style)
}

///|
fn[T] html_line(stream : Stream[T], state : SlimState[T]) -> String? {
  if stream.matches(BackslashEol) {
    return Some("lineContinuation")
  }
  html(stream, state)
}

///|
fn[T] start_html_mode(
  stream : Stream[T],
  state : SlimState[T],
  offset : Int32,
) -> String? {
  // pipe + space
  push_stack(state, "html", stream.column() + offset, state.line)
  state.line = Html
  state.tokenize = state.line
  None
}

///|
fn[T] comment(stream : Stream[T], state : SlimState[T]) -> String? {
  stream.skip_to_end()
  match state.stack {
    Some(s) => Some(s.style)
    None => None
  }
}

///|
fn[T] comment_mode(stream : Stream[T], state : SlimState[T]) -> String? {
  push_stack(state, "comment", state.indented + 1, state.line)
  state.line = Comment
  comment(stream, state)
}

///|
fn[T] start_attribute_wrapper_mode(
  state : SlimState[T],
  end_quote : String?,
  tokenize : Tok[T],
) -> String? {
  push_stack(
    state,
    "wrapper",
    state.indented + 1,
    tokenize,
    line=state.line,
    end_quote?,
  )
  state.line = AttributeWrapper
  state.tokenize = state.line
  None
}

///|
fn[T] start_sub_mode(mode : String, state : SlimState[T]) -> String? {
  state.sub_state = Some((state.conf.filter)(mode))
  push_stack(state, "sub", state.indented + 1, state.line)
  state.line = FirstSub
  state.tokenize = state.line
  Some("slimSubmode")
}

///|
fn[T] start_line(stream : Stream[T], state : SlimState[T]) -> String? {
  let ch = stream.peek()
  if ch == Some("<") {
    state.tokenize = StartHtmlLine(state.tokenize)
    return run(state.tokenize, stream, state)
  }
  if stream.matches(Pipe) {
    return start_html_mode(stream, state, 1)
  }
  if stream.matches(CommentPrefix) {
    return comment_mode(stream, state)
  }
  if stream.matches(Switch) {
    state.tokenize = LineContinuable(
      stream.column(),
      CommaContinuable(stream.column(), Ruby),
    )
    return Some("slimSwitch")
  }
  if stream.matches(Doctype) {
    state.tokenize = DoctypeLine
    return Some("keyword")
  }
  match stream.filter_name() {
    Some(name) => return start_sub_mode(name, state)
    None => ()
  }
  run(SlimTag, stream, state)
}

///|
fn[T] splat(tok : Tok[T]) -> Tok[T] {
  StartRubySplat({ val: None, }, tok)
}

///|
fn[T] run(tok : Tok[T], stream : Stream[T], state : SlimState[T]) -> String? {
  match tok {
    Backup(pos, tokenize, style) => {
      state.tokenize = Restore(pos, tokenize, style)
      run(tokenize, stream, state)
    }
    Restore(pos, tokenize, style) => {
      state.tokenize = tokenize
      if stream.pos < pos {
        stream.pos = pos
        return style
      }
      run(state.tokenize, stream, state)
    }
    LineContinuable(column, tokenize) => {
      finish_continue(state)
      if stream.matches(BackslashEol) {
        continue_line(state, column)
        return Some("lineContinuation")
      }
      let style = run(tokenize, stream, state)
      if stream.eol() && odd_trailing_backslash(stream.current()) {
        stream.back_up(1)
      }
      style
    }
    CommaContinuable(column, tokenize) => {
      finish_continue(state)
      let style = run(tokenize, stream, state)
      if stream.eol() && stream.current().has_suffix(",") {
        continue_line(state, column)
      }
      style
    }
    RubyInQuote(end_quote, tokenize) => {
      // TODO: add multi line support
      let ch = stream.peek()
      if ch == Some(end_quote) && (state.conf.at_base)(state.ruby_state) {
        // step out of ruby context as it seems to complete processing all
        // the braces
        ignore(stream.next())
        state.tokenize = tokenize
        Some("closeAttributeTag")
      } else {
        ruby(stream, state)
      }
    }
    StartRubySplat(saved, tokenize) => {
      saved.val = Some(state.ruby_state)
      state.ruby_state = (state.conf.fresh)("ruby")
      state.tokenize = RunSplat(saved, tokenize)
      ruby(stream, state)
    }
    RunSplat(saved, tokenize) => {
      if (state.conf.at_base)(state.ruby_state) &&
        !(state.conf.has_parent)(state.ruby_state) {
        stream.back_up(1)
        if stream.eat_space() {
          state.ruby_state = saved.val.unwrap()
          state.tokenize = tokenize
          return run(tokenize, stream, state)
        }
        ignore(stream.next())
      }
      ruby(stream, state)
    }
    Ruby => ruby(stream, state)
    Html => html(stream, state)
    StartHtmlLine(last_tokenize) => {
      let style = html_line(stream, state)
      if stream.eol() {
        state.tokenize = last_tokenize
      }
      style
    }
    Comment => comment(stream, state)
    AttributeWrapper => {
      let end_quote = match state.stack {
        Some(s) => s.end_quote
        None => None
      }
      if end_quote is Some(q) && stream.eat(q) is Some(_) {
        let s = state.stack.unwrap()
        state.line = s.line.unwrap_or(Slim)
        state.tokenize = s.tokenize
        state.stack = s.parent
        return None
      }
      if stream.matches(WrappedAttribute) {
        state.tokenize = AttributeWrapperAssign
        return Some("slimAttribute")
      }
      ignore(stream.next())
      None
    }
    AttributeWrapperAssign => {
      if stream.matches(Assign) {
        state.tokenize = AttributeWrapperValue
        return None
      }
      run(AttributeWrapper, stream, state)
    }
    AttributeWrapperValue => {
      let ch = stream.peek()
      match ch {
        Some("\"" | "'" as q) => {
          state.tokenize = ReadQuoted(
            q,
            "string",
            true,
            false,
            AttributeWrapper,
          )
          ignore(stream.next())
          return run(state.tokenize, stream, state)
        }
        Some("[") => return run(splat(AttributeWrapper), stream, state)
        _ => ()
      }
      if stream.matches(BoolWord) {
        state.tokenize = AttributeWrapper
        return Some("keyword")
      }
      run(splat(AttributeWrapper), stream, state)
    }
    Sub => {
      if stream.matches(Interp) {
        state.tokenize = RubyInQuote("}", state.tokenize)
        return None
      }
      (stream.child)(state.sub_state.unwrap(), stream, Some(state.sub_offset))
    }
    FirstSub => {
      state.stack = Some({ ..state.stack.unwrap(), indented: stream.column(), })
      state.sub_offset = stream.start
      state.line = Sub
      state.tokenize = state.line
      run(state.tokenize, stream, state)
    }
    DoctypeLine => {
      stream.skip_to_end()
      Some("slimDoctype")
    }
    Slim =>
      if state.start_of_line {
        start_line(stream, state)
      } else {
        run(SlimTag, stream, state)
      }
    SlimTag => {
      if stream.eat("*") is Some(_) {
        state.tokenize = splat(SlimTagExtras)
        return None
      }
      if stream.matches(TagName) {
        state.tokenize = SlimTagExtras
        return Some("slimTag")
      }
      run(SlimClass, stream, state)
    }
    SlimTagExtras => {
      if stream.matches(Angle) {
        state.tokenize = SlimClass
        return None
      }
      run(SlimClass, stream, state)
    }
    SlimClass => {
      if stream.matches(Id) {
        state.tokenize = SlimClass
        return Some("slimId")
      }
      if stream.matches(Class) {
        state.tokenize = SlimClass
        return Some("slimClass")
      }
      run(SlimAttribute, stream, state)
    }
    SlimAttribute => {
      match stream.open_bracket() {
        Some(m) =>
          return start_attribute_wrapper_mode(state, closing(m), SlimAttribute)
        None => ()
      }
      if stream.matches(Attribute) {
        state.tokenize = SlimAttributeAssign
        return Some("slimAttribute")
      }
      if stream.peek() == Some("*") {
        ignore(stream.next())
        state.tokenize = splat(SlimContent)
        return None
      }
      run(SlimContent, stream, state)
    }
    SlimAttributeAssign => {
      if stream.matches(Assign) {
        state.tokenize = SlimAttributeValue
        return None
      }
      // should never happen, because of forward lookup
      run(SlimAttribute, stream, state)
    }
    SlimAttributeValue => {
      let ch = stream.peek()
      match ch {
        Some("\"" | "'" as q) => {
          state.tokenize = ReadQuoted(q, "string", true, false, SlimAttribute)
          ignore(stream.next())
          return run(state.tokenize, stream, state)
        }
        Some("[") => return run(splat(SlimAttribute), stream, state)
        Some(":") => return run(splat(SlimAttributeSymbols), stream, state)
        _ => ()
      }
      if stream.matches(BoolWord) {
        state.tokenize = SlimAttribute
        return Some("keyword")
      }
      run(splat(SlimAttribute), stream, state)
    }
    SlimAttributeSymbols => {
      stream.back_up(1)
      if stream.matches(Symbol) {
        state.tokenize = splat(SlimAttributeSymbols)
        return None
      }
      ignore(stream.next())
      run(SlimAttribute, stream, state)
    }
    ReadQuoted(quote, style, embed, unescaped, next_tokenize) => {
      finish_continue(state)
      let fresh = stream.current().length() == 0
      if stream.matches(BackslashEol, consume=fresh) {
        if !fresh {
          return Some(style)
        }
        continue_line(state, state.indented)
        return Some("lineContinuation")
      }
      if stream.matches(Interp, consume=fresh) {
        if !fresh {
          return Some(style)
        }
        state.tokenize = RubyInQuote("}", state.tokenize)
        return None
      }
      let mut escaped = false
      while stream.next() is Some(ch) {
        if ch == quote && (unescaped || !escaped) {
          state.tokenize = next_tokenize
          break
        }
        if embed && ch == "#" && !escaped {
          if stream.eat("{") is Some(_) {
            stream.back_up(2)
            break
          }
        }
        escaped = !escaped && ch == "\\"
      }
      if stream.eol() && escaped {
        stream.back_up(1)
      }
      Some(style)
    }
    SlimContent => {
      if stream.matches(Assign) {
        state.tokenize = Ruby
        return Some("slimSwitch")
      }
      if stream.matches(CloseHint) {
        // tag close hint
        state.tokenize = Slim
        return None
      }
      if stream.matches(Colon) {
        // inline tag
        state.tokenize = SlimTag
        return Some("slimSwitch")
      }
      ignore(start_html_mode(stream, state, 0))
      run(state.tokenize, stream, state)
    }
  }
}

///|
fn[T] SlimState::token(self : SlimState[T], stream : Stream[T]) -> String? {
  let state = self
  // A containing mode may delegate before consuming its hidden prefix.
  if stream.pos < stream.line_start {
    stream.pos = stream.line_start.min(stream.string.length())
    return None
  }
  let sol = stream.sol()
  let space = stream.eat_space()
  if sol {
    // Only the visible leading whitespace contributes to Slim indentation.
    // Count the hidden prefix so a tab still lands on its physical tab stop.
    state.indented = (stream.column_at)(stream.pos)
    state.start_of_line = true
    state.tokenize = state.line
    while state.stack is Some(s) &&
          s.indented > state.indented &&
          !(state.line is FirstSub) {
      state.line = s.tokenize
      state.tokenize = state.line
      state.stack = s.parent
      state.sub_state = None
    }
    if state.line is Sub && state.stack is Some(block) {
      state.sub_offset = (stream.find_column)(stream.pos, block.indented)
    }
  }
  if space {
    return None
  }
  let style = run(state.tokenize, stream, state)
  state.start_of_line = false
  map_style(style)
}

///|
fn[T] SlimState::new(conf : Conf[T]) -> SlimState[T] {
  {
    conf,
    html_state: (conf.fresh)("html"),
    ruby_state: (conf.fresh)("ruby"),
    sub_state: None,
    stack: None,
    sub_offset: 0,
    tokenize: Slim,
    line: Slim,
    indented: 0,
    start_of_line: false,
  }
}

///|
/// Resolve the language name or MIME type selected by a built-in Slim filter.
pub fn filter_mode(name : String) -> String? {
  embedded.search_by(e => e.0 == name).map(i => embedded[i].1)
}

///|
pub fn[T] host_mode(
  fresh : (String) -> T,
  at_base : (T) -> Bool,
  has_parent : (T) -> Bool,
) -> () -> SlimState[T] {
  let conf : Conf[T] = { fresh, filter: fresh, at_base, has_parent, }
  () => SlimState::new(conf)
}

///|
/// Copy the active HTML, Ruby and filter child states. The editor shares saved tokenizer continuations, including Ruby splat state, and the persistent indentation stack.
pub fn[T] SlimState::copy_for_editor(
  self : SlimState[T],
  clone : (T) -> T,
) -> SlimState[T] {
  {
    ..self,
    html_state: clone(self.html_state),
    ruby_state: clone(self.ruby_state),
    sub_state: self.sub_state.map(clone),
  }
}

///|
pub fn[T] SlimState::filter_state(self : SlimState[T]) -> T? {
  self.sub_state
}

///|
/// Apply one transition with the host’s UTF-16 cursor, columns and embedded stream.
pub fn[T] SlimState::read_raw(
  self : SlimState[T],
  string : String,
  start : Int32,
  pos : Int32,
  line_start : Int32,
  slice~ : (Int32, Int32) -> String,
  token_column~ : (Int32) -> Int32,
  column_at~ : (Int32) -> Int32,
  find_column~ : (Int32, Int32) -> Int32,
  child~ : (T, Int32, Int32, Int32?) -> (Int32, Int32, String?),
) -> (Int32, String?) {
  let stream : Stream[T] = {
    string,
    start,
    pos,
    line_start,
    slice,
    token_column,
    column_at,
    find_column,
    child: (c, s, offset) => {
      let (start, pos, style) = child(c, s.start, s.pos, offset)
      s.start = start
      s.pos = pos
      style
    },
  }
  let style = self.token(stream)
  (stream.pos, style)
}
