// TiddlyWiki mode (port of mode/tiddlywiki/tiddlywiki.js).

///|
fn re(s : String, flags~ : String = "") -> @js.RegExp {
  @js.RegExp::new(s, flags~)
}

///|
let keywords : Array[String] = [
  "allTags", "closeAll", "list", "newJournal", "newTiddler", "permaview", "saveChanges",
  "search", "slider", "tabs", "tag", "tagging", "tags", "tiddler", "timeline", "today",
  "version", "option", "with", "filter",
]

///|
let is_space_name : @js.RegExp = re("[\\w_\\-]", flags="i")

///|
let re_hr : @js.RegExp = re("^\\-\\-\\-\\-+$") // <hr>

///|
let re_wiki_comment_start : @js.RegExp = re("^\\/\\*\\*\\*$") // /***

///|
let re_wiki_comment_stop : @js.RegExp = re("^\\*\\*\\*\\/$") // ***/

///|
let re_block_quote : @js.RegExp = re("^<<<$")

///|
let re_js_code_start : @js.RegExp = re("^\\/\\/\\{\\{\\{$") // //{{{ js block start

///|
let re_js_code_stop : @js.RegExp = re("^\\/\\/\\}\\}\\}$") // //}}} js stop

///|
let re_xml_code_start : @js.RegExp = re("^<!--\\{\\{\\{-->$") // xml block start

///|
let re_xml_code_stop : @js.RegExp = re("^<!--\\}\\}\\}-->$") // xml stop

///|
let re_code_block_start : @js.RegExp = re("^\\{\\{\\{$") // {{{ TW text div block start

///|
let re_code_block_stop : @js.RegExp = re("^\\}\\}\\}$") // }}} TW text stop

///|
let re_until_code_stop : @js.RegExp = re(".*?\\}\\}\\}")

///|
let block_start_re : @js.RegExp = re("[<\\/\\*{}\\-]")

///|
let line_start_re : @js.RegExp = re("[\\/\\*!#;:>|]")

///|
let hf_re : @js.RegExp = re("[hf]", flags="i")

///|
let ti_re : @js.RegExp = re("[ti]", flags="i")

///|
let link_re : @js.RegExp = re(
  (
    #|\b(ttps?|tp|ile):\/\/[\-A-Z0-9+&@#\/%?=~_|$!:,.;]*[A-Z0-9+&@#\/%=~_|$]
  ),
  flags="i",
)

///|
let bracket_re : @js.RegExp = re("[\\[\\]]")

///|
let digit_re : @js.RegExp = re("\\d")

///|
let word_re : @js.RegExp = re("[\\w\\$_]")

///|
priv enum Tok {
  Base
  Comment
  Strong
  Code
  Em
  Underline
  Strike
  Macro
}

///|
priv struct TwState {
  mut tokenize : Tok
  mut block : Bool
}

///|
fn chain(stream : @mode.StringStream, state : TwState, f : Tok) -> String? {
  state.tokenize = f
  run(f, stream, state)
}

///|
fn token_base(stream : @mode.StringStream, state : TwState) -> String? {
  let sol = stream.sol()
  let ch = stream.peek_str()
  state.block = false // indicates the start of a code block.
  // check start of blocks
  if sol && block_start_re.matches(ch) {
    if stream.matches(re_code_block_start) {
      state.block = true
      return chain(stream, state, Code)
    }
    if stream.matches(re_block_quote) {
      return Some("quote")
    }
    if stream.matches(re_wiki_comment_start) ||
      stream.matches(re_wiki_comment_stop) {
      return Some("comment")
    }
    if stream.matches(re_js_code_start) ||
      stream.matches(re_js_code_stop) ||
      stream.matches(re_xml_code_start) ||
      stream.matches(re_xml_code_stop) {
      return Some("comment")
    }
    if stream.matches(re_hr) {
      return Some("hr")
    }
  }
  ignore(stream.next())
  if sol && line_start_re.matches(ch) {
    match ch {
      "!" => {
        // tw header
        stream.skip_to_end()
        return Some("header")
      }
      "*" | "#" | ";" | ":" => {
        // tw lists
        ignore(stream.eat_while(ch))
        return Some("comment")
      }
      ">" => {
        // single line quote
        ignore(stream.eat_while(">"))
        return Some("quote")
      }
      "|" => return Some("header")
      _ => ()
    }
  }
  if ch == "{" && stream.match_str("{{") {
    return chain(stream, state, Code)
  }
  // rudimentary html:// file:// link matching. TW knows much more ...
  if hf_re.matches(ch) &&
    ti_re.matches(stream.peek().unwrap_or("undefined")) &&
    stream.matches(link_re) {
    return Some("link")
  }
  // just a little string indicator, don't want to have the whole string covered
  if ch == "\"" {
    return Some("string")
  }
  if ch == "~" {
    // _no_ CamelCase indicator should be bold
    return Some("brace")
  }
  if bracket_re.matches(ch) && stream.match_str(ch) {
    // check for [[..]]
    return Some("brace")
  }
  if ch == "@" {
    // check for space link. TODO fix @@...@@ highlighting
    ignore(stream.eat_while_re(is_space_name))
    return Some("link")
  }
  if digit_re.matches(ch) {
    // numbers
    ignore(stream.eat_while_re(digit_re))
    return Some("number")
  }
  if ch == "/" {
    // tw invisible comment
    if stream.eat("%") is Some(_) {
      return chain(stream, state, Comment)
    } else if stream.eat("/") is Some(_) {
      return chain(stream, state, Em)
    }
  }
  if ch == "_" && stream.eat("_") is Some(_) {
    // tw underline
    return chain(stream, state, Underline)
  }
  // strikethrough and mdash handling
  if ch == "-" && stream.eat("-") is Some(_) {
    // if strikethrough looks ugly, change CSS.
    if stream.peek() != Some(" ") {
      return chain(stream, state, Strike)
    }
    // mdash
    return Some("brace")
  }
  if ch == "'" && stream.eat("'") is Some(_) {
    // tw bold
    return chain(stream, state, Strong)
  }
  if ch == "<" && stream.eat("<") is Some(_) {
    // tw macro
    return chain(stream, state, Macro)
  }
  // core macro handling (the original's `textwords` table is empty)
  ignore(stream.eat_while_re(word_re))
  None
}

///|
/// Reads up to a doubled closing character `end` (or `close` after
/// `before`), returning to the base tokenizer when found.
fn until_pair(
  stream : @mode.StringStream,
  state : TwState,
  before : String,
  close : String,
  style : String,
) -> String? {
  let mut maybe_end = false
  while stream.next() is Some(ch) {
    if ch == close && maybe_end {
      state.tokenize = Base
      break
    }
    maybe_end = ch == before
  }
  Some(style)
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : TwState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Comment => until_pair(stream, state, "%", "/", "comment")
    Strong => until_pair(stream, state, "'", "'", "strong")
    Em => until_pair(stream, state, "/", "/", "em")
    Underline => until_pair(stream, state, "_", "_", "underlined")
    Strike => until_pair(stream, state, "-", "-", "strikethrough")
    Code => {
      let sb = state.block
      if sb && stream.current() != "" {
        return Some("comment")
      }
      if !sb && stream.matches(re_until_code_stop) {
        state.tokenize = Base
        return Some("comment")
      }
      if sb && stream.sol() && stream.matches(re_code_block_stop) {
        state.tokenize = Base
        return Some("comment")
      }
      ignore(stream.next())
      Some("comment")
    }
    Macro => {
      if stream.current() == "<<" {
        return Some("macro")
      }
      match stream.next() {
        None => {
          state.tokenize = Base
          return None
        }
        Some(">") =>
          if stream.peek() == Some(">") {
            ignore(stream.next())
            state.tokenize = Base
            return Some("macro")
          }
        Some(_) => ()
      }
      ignore(stream.eat_while_re(word_re))
      if keywords.contains(stream.current()) {
        Some("keyword")
      } else {
        None
      }
    }
  }
}

///|
impl @mode.ModeState for TwState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for TwState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("tiddlywiki", (_, _) => {
    @mode.Mode::new("tiddlywiki", _ => {
      let st : TwState = { tokenize: Base, block: false, }
      st
    })
  })
  @mode.define_mime("text/x-tiddlywiki", @mode.ModeSpec::new("tiddlywiki"))
}

///|
fn init {
  register()
}
