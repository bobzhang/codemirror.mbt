///|
/// Copy the editor continuation stack. Lexical frames keep CodeMirror’s shared
/// alignment and argument position, and the mode retains its parser scratch state.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, cc: self.cc.copy(), }
}

///|
/// Read a raw UTF-16 token in the host's visible line.
pub fn State::read_raw(
  self : State,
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
  let style = self.read_token(cursor)
  (cursor.pos, style)
}

///|
/// JavaScript editor properties preserve raw token text, including names whose
/// UTF-16 boundaries were set by an enclosing editor mode.
#cfg(target="js")
pub fn State::get_property_for_editor(self : State, key : String) -> Json {
  match key {
    "lastType" => Json::string(self.last_type)
    "indented" => Json::number(self.indented.to_double())
    "tokenizeIsBase" => Json::boolean(self.tokenize == Base)
    "lexical" => lexical_json(self.lexical)
    // The scope chain (names only), read by the javascript hint addon.
    "localVars" => var_names_json(self.local_vars)
    "contextVars" => {
      let out = []
      let mut c = self.context
      while c is Some(cx) {
        out.push(var_names_json(cx.vars))
        c = cx.prev
      }
      Json::array(out)
    }
    // Side-effecting accessor backing the mode's `skipExpression` helper.
    "skipExpression" => {
      self.skip_expression()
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
