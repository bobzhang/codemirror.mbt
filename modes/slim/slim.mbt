// Slim mode (port of mode/slim/slim.js).

///|
using @js {type RegExp}

///|
fn re(s : String) -> RegExp {
  RegExp::new(s)
}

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
let embedded_re : RegExp = re("^(" + embedded.map(e => e.0).join("|") + "):")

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
let name_start_char : String = "_a-zA-Z\\u00C0-\\u00D6\\u00D8-\\u00F6\\u00F8-\\u02FF\\u0370-\\u037D\\u037F-\\u1FFF\\u200C-\\u200D\\u2070-\\u218F\\u2C00-\\u2FEF\\u3001-\\uD7FF\\uF900-\\uFDCF\\uFDF0-\\uFFFD"

///|
let name_char : String = name_start_char +
  "\\-0-9\\u00B7\\u0300-\\u036F\\u203F-\\u2040"

///|
let name_re : RegExp = re(
  "^[:" + name_start_char + "](?::[" + name_char + "]|[" + name_char + "]*)",
)

///|
let attribute_name_re : RegExp = re(
  "^[:" + name_start_char + "][:\\." + name_char + "]*(?=\\s*=)",
)

///|
let wrapped_attribute_name_re : RegExp = re(
  "^[:" + name_start_char + "][:\\." + name_char + "]*",
)

///|
let class_name_re : RegExp = re("^\\.-?[_a-zA-Z]+[\\w\\-]*")

///|
let class_id_re : RegExp = re("^#[_a-zA-Z]+[\\w\\-]*")

///|
let backslash_eol_re : RegExp = re("^\\\\$")

///|
let trailing_backslash_re : RegExp = re("(?:^|[^\\\\])(?:\\\\\\\\)*\\\\$")

///|
let trailing_comma_re : RegExp = re(",$")

///|
let interp_re : RegExp = re("^#\\{")

///|
let interp_unescaped_re : RegExp = re("[^\\\\]#\\{")

///|
let assign_re : RegExp = re("^==?")

///|
let bool_re : RegExp = re("^(true|false|nil)\\b")

///|
let pipe_re : RegExp = re("^[|']")

///|
let comment_re : RegExp = re("^\\/(!|\\[\\w+])?")

///|
let switch_re : RegExp = re("^(-|==?[<>]?)")

///|
let doctype_re : RegExp = re("^doctype\\b")

///|
let whitespace_re : RegExp = re("^(<>?|><?)")

///|
let open_bracket_re : RegExp = re("^([\\[\\{\\(])")

///|
let symbol_re : RegExp = re("^[^\\s],(?=:)")

///|
let close_hint_re : RegExp = re("^\\/$")

///|
let colon_re : RegExp = re("^:")

///|
/// The tokenizer functions. Those with data stand for closures of the
/// original, and are compared by identity (`physical_equal`) like them.
priv enum Tok {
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
  Backup(Int32, Tok, String?)
  Restore(Int32, Tok, String?)
  LineContinuable(Int32, Tok)
  CommaContinuable(Int32, Tok)
  RubyInQuote(String, Tok)
  StartRubySplat(Ref[&@mode.ModeState?], Tok)
  RunSplat(Ref[&@mode.ModeState?], Tok)
  StartHtmlLine(Tok)
  ReadQuoted(String, String, Bool, Bool, Tok)
}

///|
priv struct Stack {
  parent : Stack?
  style : String
  indented : Int32
  tokenize : Tok
  line : Tok?
  end_quote : String?
}

///|
priv struct Conf {
  config : @mode.ModeConfig
  html_mode : @mode.Mode
  ruby_mode : @mode.Mode
  modes : Map[String, @mode.Mode]
}

///|
priv struct SlimState {
  conf : Conf
  html_state : &@mode.ModeState
  mut ruby_state : &@mode.ModeState
  mut sub_mode : @mode.Mode?
  mut sub_state : &@mode.ModeState?
  mut stack : Stack?
  mut sub_offset : Int32
  mut tokenize : Tok
  mut line : Tok
  mut indented : Int32
  mut start_of_line : Bool
}

///|
fn ruby_depth(state : SlimState) -> Int32 {
  match state.ruby_state.get("tokenize") {
    Array(a) => a.length()
    _ => 0
  }
}

///|
fn ruby_has_prev(state : SlimState) -> Bool {
  state.ruby_state.get("context.prev") is True
}

///|
fn push_stack(
  state : SlimState,
  style : String,
  indented : Int32,
  tokenize : Tok,
  line? : Tok,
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
fn maybe_backup(
  stream : @mode.StringStream,
  state : SlimState,
  pat : RegExp,
  offset : Int32,
  style : String?,
) -> String? {
  let cur = stream.current()
  match pat.match_str(cur) {
    Some(m) => {
      let idx = m.index
      state.tokenize = Backup(stream.pos, state.tokenize, style)
      stream.back_up(cur.length() - idx - offset)
    }
    None => ()
  }
  style
}

///|
fn continue_line(state : SlimState, column : Int32) -> Unit {
  push_stack(state, "continuation", column, state.line)
  state.line = state.tokenize
}

///|
fn finish_continue(state : SlimState) -> Unit {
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
fn ruby(stream : @mode.StringStream, state : SlimState) -> String? {
  state.ruby_state.token(stream)
}

///|
fn html(stream : @mode.StringStream, state : SlimState) -> String? {
  if stream.matches(interp_re) {
    state.tokenize = RubyInQuote("}", state.tokenize)
    return None
  }
  let style = state.html_state.token(stream)
  maybe_backup(stream, state, interp_unescaped_re, 1, style)
}

///|
fn html_line(stream : @mode.StringStream, state : SlimState) -> String? {
  if stream.matches(backslash_eol_re) {
    return Some("lineContinuation")
  }
  html(stream, state)
}

///|
fn start_html_mode(
  stream : @mode.StringStream,
  state : SlimState,
  offset : Int32,
) -> String? {
  // pipe + space
  push_stack(state, "html", stream.column() + offset, state.line)
  state.line = Html
  state.tokenize = state.line
  None
}

///|
fn comment(stream : @mode.StringStream, state : SlimState) -> String? {
  stream.skip_to_end()
  match state.stack {
    Some(s) => Some(s.style)
    None => None
  }
}

///|
fn comment_mode(stream : @mode.StringStream, state : SlimState) -> String? {
  push_stack(state, "comment", state.indented + 1, state.line)
  state.line = Comment
  comment(stream, state)
}

///|
fn start_attribute_wrapper_mode(
  state : SlimState,
  end_quote : String?,
  tokenize : Tok,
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
fn create_mode(conf : Conf, mode : String) -> @mode.Mode {
  let query = match embedded.search_by(e => e.0 == mode) {
    Some(i) => embedded[i].1
    None => "undefined"
  }
  match @mode.mime_spec(query) {
    Some(spec) => @mode.get_mode(conf.config, spec)
    None =>
      if @mode.has_mode(query) {
        @mode.get_mode(conf.config, @mode.ModeSpec::new(query))
      } else {
        @mode.get_mode(conf.config, @mode.ModeSpec::new("null"))
      }
  }
}

///|
fn get_sub_mode(conf : Conf, mode : String) -> @mode.Mode {
  match conf.modes.get(mode) {
    Some(m) => m
    None => {
      let m = create_mode(conf, mode)
      conf.modes[mode] = m
      m
    }
  }
}

///|
fn start_sub_mode(mode : String, state : SlimState) -> String? {
  let sub_mode = get_sub_mode(state.conf, mode)
  state.sub_mode = Some(sub_mode)
  state.sub_state = Some(@mode.start_state(sub_mode))
  push_stack(state, "sub", state.indented + 1, state.line)
  state.line = FirstSub
  state.tokenize = state.line
  Some("slimSubmode")
}

///|
fn start_line(stream : @mode.StringStream, state : SlimState) -> String? {
  let ch = stream.peek()
  if ch == Some("<") {
    state.tokenize = StartHtmlLine(state.tokenize)
    return run(state.tokenize, stream, state)
  }
  if stream.matches(pipe_re) {
    return start_html_mode(stream, state, 1)
  }
  if stream.matches(comment_re) {
    return comment_mode(stream, state)
  }
  if stream.matches(switch_re) {
    state.tokenize = LineContinuable(
      stream.column(),
      CommaContinuable(stream.column(), Ruby),
    )
    return Some("slimSwitch")
  }
  if stream.matches(doctype_re) {
    state.tokenize = DoctypeLine
    return Some("keyword")
  }
  match stream.match_re(embedded_re) {
    Some(m) => return start_sub_mode(m.group(1).unwrap_or(""), state)
    None => ()
  }
  run(SlimTag, stream, state)
}

///|
fn splat(tok : Tok) -> Tok {
  StartRubySplat({ val: None, }, tok)
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : SlimState) -> String? {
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
      if stream.matches(backslash_eol_re) {
        continue_line(state, column)
        return Some("lineContinuation")
      }
      let style = run(tokenize, stream, state)
      if stream.eol() && trailing_backslash_re.matches(stream.current()) {
        stream.back_up(1)
      }
      style
    }
    CommaContinuable(column, tokenize) => {
      finish_continue(state)
      let style = run(tokenize, stream, state)
      if stream.eol() && trailing_comma_re.matches(stream.current()) {
        continue_line(state, column)
      }
      style
    }
    RubyInQuote(end_quote, tokenize) => {
      // TODO: add multi line support
      let ch = stream.peek()
      if ch == Some(end_quote) && ruby_depth(state) == 1 {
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
      state.ruby_state = @mode.start_state(state.conf.ruby_mode)
      state.tokenize = RunSplat(saved, tokenize)
      ruby(stream, state)
    }
    RunSplat(saved, tokenize) => {
      if ruby_depth(state) == 1 && !ruby_has_prev(state) {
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
      if stream.matches(wrapped_attribute_name_re) {
        state.tokenize = AttributeWrapperAssign
        return Some("slimAttribute")
      }
      ignore(stream.next())
      None
    }
    AttributeWrapperAssign => {
      if stream.matches(assign_re) {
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
      if stream.matches(bool_re) {
        state.tokenize = AttributeWrapper
        return Some("keyword")
      }
      run(splat(AttributeWrapper), stream, state)
    }
    Sub => {
      if stream.matches(interp_re) {
        state.tokenize = RubyInQuote("}", state.tokenize)
        return None
      }
      let offset = state.sub_offset
      let sub_stream = @mode.StringStream::new(
        @js.str_slice(stream.string, offset, stream.string.length()),
        tab_size=stream.tab_size,
      )
      sub_stream.pos = stream.pos - offset
      sub_stream.start = stream.start - offset
      let style = state.sub_state.unwrap().token(sub_stream)
      stream.pos = sub_stream.pos + offset
      style
    }
    FirstSub => {
      let indented = if state.start_of_line {
        state.indented
      } else {
        stream.column()
      }
      state.stack = Some({ ..state.stack.unwrap(), indented, })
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
      if stream.matches(name_re) {
        state.tokenize = SlimTagExtras
        return Some("slimTag")
      }
      run(SlimClass, stream, state)
    }
    SlimTagExtras => {
      if stream.matches(whitespace_re) {
        state.tokenize = SlimClass
        return None
      }
      run(SlimClass, stream, state)
    }
    SlimClass => {
      if stream.matches(class_id_re) {
        state.tokenize = SlimClass
        return Some("slimId")
      }
      if stream.matches(class_name_re) {
        state.tokenize = SlimClass
        return Some("slimClass")
      }
      run(SlimAttribute, stream, state)
    }
    SlimAttribute => {
      match stream.match_re(open_bracket_re) {
        Some(m) =>
          return start_attribute_wrapper_mode(
            state,
            closing(m.group(1).unwrap_or("")),
            SlimAttribute,
          )
        None => ()
      }
      if stream.matches(attribute_name_re) {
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
      if stream.matches(assign_re) {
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
      if stream.matches(bool_re) {
        state.tokenize = SlimAttribute
        return Some("keyword")
      }
      run(splat(SlimAttribute), stream, state)
    }
    SlimAttributeSymbols => {
      stream.back_up(1)
      if stream.matches(symbol_re) {
        state.tokenize = splat(SlimAttributeSymbols)
        return None
      }
      ignore(stream.next())
      run(SlimAttribute, stream, state)
    }
    ReadQuoted(quote, style, embed, unescaped, next_tokenize) => {
      finish_continue(state)
      let fresh = stream.current().length() == 0
      if stream.matches(backslash_eol_re, consume=fresh) {
        if !fresh {
          return Some(style)
        }
        continue_line(state, state.indented)
        return Some("lineContinuation")
      }
      if stream.matches(interp_re, consume=fresh) {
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
      if stream.matches(assign_re) {
        state.tokenize = Ruby
        return Some("slimSwitch")
      }
      if stream.matches(close_hint_re) {
        // tag close hint
        state.tokenize = Slim
        return None
      }
      if stream.matches(colon_re) {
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
impl @mode.ModeState for SlimState with fn copy(self) {
  {
    ..self,
    html_state: @mode.copy_state(self.html_state),
    ruby_state: @mode.copy_state(self.ruby_state),
    sub_state: match self.sub_state {
      Some(s) => Some(@mode.copy_state(s))
      None => None
    },
  }
}

///|
impl @mode.ModeState for SlimState with fn token(self, stream) {
  let state = self
  // A containing mode can delegate at the physical or visible line start.
  let sol = stream.pos == 0 || stream.sol()
  let space = stream.eat_space()
  if sol {
    // Only the visible leading whitespace contributes to Slim indentation.
    // Count the hidden prefix so a tab still lands on its physical tab stop.
    let prefix = stream.string.clamped_view(end=stream.pos).to_owned()
    let visible_start = stream.line_start.min(stream.pos)
    let hidden = @mode.count_column(prefix, end=visible_start, stream.tab_size)
    state.indented = @mode.count_column(
        prefix,
        end=stream.pos,
        stream.tab_size,
        start_index=visible_start,
        start_value=hidden,
      ) -
      hidden
    state.start_of_line = true
    state.tokenize = state.line
    while state.stack is Some(s) &&
          s.indented > state.indented &&
          !(state.line is FirstSub) {
      state.line = s.tokenize
      state.tokenize = state.line
      state.stack = s.parent
      state.sub_mode = None
      state.sub_state = None
    }
    if state.line is Sub && state.stack is Some(block) {
      state.sub_offset = @mode.find_column(
        prefix,
        hidden + block.indented,
        stream.tab_size,
      )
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
impl @mode.ModeState for SlimState with fn blank_line(self) {
  match self.sub_state {
    Some(s) if self.sub_mode is Some(_) => s.blank_line()
    _ => None
  }
}

///|
impl @mode.ModeState for SlimState with fn inner_mode(self) {
  match (self.sub_mode, self.sub_state) {
    (Some(m), Some(s)) => Some((m, s))
    _ => None
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("slim", (config, _) => {
    let html_mode = @mode.get_mode(config, @mode.ModeSpec::new("htmlmixed"))
    let ruby_mode = @mode.get_mode(config, @mode.ModeSpec::new("ruby"))
    let conf : Conf = {
      config,
      html_mode,
      ruby_mode,
      modes: { "html": html_mode, "ruby": ruby_mode },
    }
    @mode.Mode::new(
      "slim",
      _ => {
        let st : SlimState = {
          conf,
          html_state: @mode.start_state(html_mode),
          ruby_state: @mode.start_state(ruby_mode),
          sub_mode: None,
          sub_state: None,
          stack: None,
          sub_offset: 0,
          tokenize: Slim,
          line: Slim,
          indented: 0,
          start_of_line: false,
        }
        st
      },
      has_inner_mode=true,
    )
  })
  @mode.define_mime("text/x-slim", @mode.ModeSpec::new("slim"))
  @mode.define_mime("application/x-slim", @mode.ModeSpec::new("slim"))
}

///|
fn init {
  register()
}
