// Tiki wiki mode (port of mode/tiki/tiki.js).
//
// The original also runs a small parser over the tokens, but its plugin
// open/close token types are never produced, so it can only grow a context
// list whose entries are all skipped when indenting: indentation is always
// 0 and styles are never overridden. That inert part is left out here.

///|
let plugin_name_re : @js.RegExp = @js.RegExp::new("[^\\s\\u00a0=\\\"\\'\\/?(}]")

///|
let keyword_re : @js.RegExp = @js.RegExp::new("[^\\s\\u00a0=\\\"\\'\\/?]")

///|
let quote_re : @js.RegExp = @js.RegExp::new("[\\'\\\"]")

///|
let attr_end_re : @js.RegExp = @js.RegExp::new("[ )}]")

///|
priv enum Tok {
  Text
  /// `inBlock(style, terminator, returnTokenizer)`; the flag says whether a
  /// return tokenizer (always `inText`) was given.
  Block(String, String, Bool)
  Line(String)
  Plugin
  Attribute(String)
  AttributeNoQuote
}

///|
priv struct TikiState {
  mut tokenize : Tok
}

///|
fn chain(stream : @mode.StringStream, state : TikiState, t : Tok) -> String? {
  state.tokenize = t
  run(t, stream, state)
}

///|
fn in_text(stream : @mode.StringStream, state : TikiState) -> String? {
  let sol = stream.sol()
  let ch = stream.next().unwrap_or("")
  // non start of line
  match ch {
    "{" => {
      // plugin
      ignore(stream.eat("/"))
      ignore(stream.eat_space())
      ignore(stream.eat_while_re(plugin_name_re))
      state.tokenize = Plugin
      return Some("tag")
    }
    "_" =>
      // bold
      if stream.eat("_") is Some(_) {
        return chain(stream, state, Block("strong", "__", true))
      }
    "'" =>
      // italics
      if stream.eat("'") is Some(_) {
        return chain(stream, state, Block("em", "''", true))
      }
    "(" =>
      // Wiki Link
      if stream.eat("(") is Some(_) {
        return chain(stream, state, Block("variable-2", "))", true))
      }
    "[" =>
      // Weblink
      return chain(stream, state, Block("variable-3", "]", true))
    "|" =>
      // table
      if stream.eat("|") is Some(_) {
        return chain(stream, state, Block("comment", "||", false))
      }
    "-" =>
      if stream.eat("=") is Some(_) {
        // titleBar
        return chain(stream, state, Block("header string", "=-", true))
      } else if stream.eat("-") is Some(_) {
        // deleted
        return chain(stream, state, Block("error tw-deleted", "--", true))
      }
    "=" =>
      // underline
      if stream.match_str("==") {
        return chain(stream, state, Block("tw-underline", "===", true))
      }
    ":" =>
      if stream.eat(":") is Some(_) {
        return chain(stream, state, Block("comment", "::", false))
      }
    "^" =>
      // box
      return chain(stream, state, Block("tw-box", "^", false))
    "~" =>
      // np
      if stream.match_str("np~") {
        return chain(stream, state, Block("meta", "~/np~", false))
      }
    _ => ()
  }
  // start of line types
  if sol {
    match ch {
      "!" => {
        // header at start of line
        ignore(
          stream.match_str("!!!!!") ||
          stream.match_str("!!!!") ||
          stream.match_str("!!!") ||
          stream.match_str("!!"),
        )
        return chain(stream, state, Line("header string"))
      }
      "*" | "#" | "+" =>
        // list line item, or <li /> at start of line
        return chain(stream, state, Line("tw-listitem bracket"))
      _ => ()
    }
  }
  None
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : TikiState) -> String? {
  match tok {
    Text => in_text(stream, state)
    Block(style, terminator, return_tokenizer) => {
      while !stream.eol() {
        if stream.match_str(terminator) {
          state.tokenize = Text
          break
        }
        ignore(stream.next())
      }
      if return_tokenizer {
        state.tokenize = Text
      }
      Some(style)
    }
    Line(style) => {
      stream.skip_to_end()
      state.tokenize = Text
      Some(style)
    }
    Plugin => {
      let ch = stream.next().unwrap_or("")
      let mut peek = stream.peek()
      if ch == "}" {
        state.tokenize = Text
        Some("tag")
      } else if ch == "(" || ch == ")" {
        Some("bracket")
      } else if ch == "=" {
        if peek == Some(">") {
          ignore(stream.next())
          peek = stream.peek()
        }
        // here we detect values directly after equal character with no quotes
        if !quote_re.matches(peek.unwrap_or("undefined")) {
          state.tokenize = AttributeNoQuote
        }
        Some("operator")
      } else if quote_re.matches(ch) {
        state.tokenize = Attribute(ch)
        run(state.tokenize, stream, state)
      } else {
        ignore(stream.eat_while_re(keyword_re))
        Some("keyword")
      }
    }
    Attribute(quote) => {
      while !stream.eol() {
        if stream.next() == Some(quote) {
          state.tokenize = Plugin
          break
        }
      }
      Some("string")
    }
    AttributeNoQuote => {
      while !stream.eol() {
        let ch = stream.next()
        let peek = stream.peek().unwrap_or("undefined")
        if ch == Some(" ") || ch == Some(",") || attr_end_re.matches(peek) {
          state.tokenize = Plugin
          break
        }
      }
      Some("string")
    }
  }
}

///|
impl @mode.ModeState for TikiState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for TikiState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
impl @mode.ModeState for TikiState with fn indent(self, _text_after, _line) {
  ignore(self)
  Some(0)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("tiki", (_, _) => {
    @mode.Mode::new(
      "tiki",
      _ => {
        let st : TikiState = { tokenize: Text, }
        st
      },
      has_indent=true,
      electric_chars="/",
    )
  })
  @mode.define_mime("text/tiki", @mode.ModeSpec::new("tiki"))
}

///|
fn init {
  register()
}
