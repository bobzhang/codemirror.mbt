///|
/// Raw JavaScript editor state driven by the host's UTF-16 token boundaries.
pub struct EditorState {
  priv parser : State
}

///|
/// Prepare editor documents sharing the host's code-unit word predicate and parser configuration.
pub fn editor_factory(
  dialect~ : Dialect,
  indent_unit~ : Int32,
  statement_indent? : Int32,
  track_scope~ : Bool,
  double_indent_switch~ : Bool,
  json~ : Bool,
  jsonld~ : Bool,
  word_at? : (String, Int32) -> Bool,
) -> (Int32) -> EditorState {
  let conf = configuration(
    dialect,
    indent_unit,
    statement_indent,
    track_scope,
    double_indent_switch,
    word_at.unwrap_or(default_word),
  )
  let conf = { ..conf, json_mode: json, jsonld_mode: jsonld, }
  base => { parser: State::with_config(conf, base), }
}

///|
pub fn EditorState::indentation(self : EditorState, after : String) -> Int32? {
  self.parser.indentation(after)
}

///|
/// Copy the editor continuation stack. Lexical frames keep CodeMirror’s shared
/// alignment and argument position, and the mode retains its parser scratch state.
pub fn EditorState::copy_for_editor(self : EditorState) -> EditorState {
  { parser: { ..self.parser, cc: self.parser.cc.copy(), }, }
}

///|
/// Read a raw UTF-16 token in the host's visible line.
pub fn EditorState::read_raw(
  self : EditorState,
  line : String,
  start : Int32,
  pos : Int32,
  line_start~ : Int32,
  indentation~ : () -> Int32,
  column~ : () -> Int32,
) -> (Int32, String?) {
  let cursor : Cursor = {
    string: line,
    pos,
    start,
    physical: line[:],
    line_start,
    closing_delimiter: (needle, from) => {
      @tokenizer.closing_delimiter(line, needle, from)
    },
    find_literal: (needle, from) => {
      line
      .unsafe_view(start=from, end=line.length())
      .find(needle[:])
      .map(i => from + i)
    },
    block_trivia_end: pos => @tokenizer.block_trivia_end(line, pos),
    whitespace_end: () => @tokenizer.whitespace_end(line, 0),
    column,
    indentation,
    width: _ => 1,
  }
  let style = self.parser.read_token(cursor)
  (cursor.pos, style)
}

///|
/// JavaScript editor properties preserve raw token text, including names whose
/// UTF-16 boundaries were set by an enclosing editor mode.
#cfg(target="js")
pub fn EditorState::property(self : EditorState, key : String) -> Json {
  let state = self.parser
  match key {
    "lastType" => Json::string(state.last_type)
    "indented" => Json::number(state.indented.to_double())
    "tokenizeIsBase" => Json::boolean(state.tokenize == Base)
    "lexical" => lexical_json(state.lexical)
    // The scope chain (names only), read by the javascript hint addon.
    "localVars" => var_names_json(state.local_vars)
    "contextVars" => {
      let out = []
      let mut c = state.context
      while c is Some(cx) {
        out.push(var_names_json(cx.vars))
        c = cx.prev
      }
      Json::array(out)
    }
    // Side-effecting accessor backing the mode's `skipExpression` helper.
    "skipExpression" => {
      state.skip_expression()
      Json::null()
    }
    _ => Json::null()
  }
}

///|
#cfg(target="js")
fn var_names_json(v : Var?) -> Json {
  let out = []
  let mut v = v
  while v is Some(x) {
    out.push(Json::string(x.name))
    v = x.next
  }
  Json::array(out)
}

///|
#cfg(target="js")
fn lexical_json(l : Lexical) -> Json {
  let o : Json = {
    "indented": Json::number(l.indented.to_double()),
    "column": Json::number(l.column.to_double()),
    "type": Json::string(l.ty),
    "info": match l.info {
      Some(i) => Json::string(i)
      None => Json::null()
    },
    "prev": match l.prev {
      Some(p) => lexical_json(p)
      None => Json::null()
    },
  }
  // The argument position in call contexts (unset in the original until the
  // first comma), read by the tern addon.
  match o {
    Object(m) if l.pos > 0 => m["pos"] = Json::number(l.pos.to_double())
    _ => ()
  }
  o
}
