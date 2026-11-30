///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, cc: self.cc.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let cursor : Cursor = {
    string: stream.string,
    pos: stream.pos,
    start: stream.start,
    physical: stream.string[:],
    line_start: stream.line_start,
    closing_delimiter: (needle, from) => {
      @tokenizer.closing_delimiter(stream.string, needle, from)
    },
    find_literal: (needle, from) => {
      stream.string
      .unsafe_view(start=from, end=stream.string.length())
      .find(needle[:])
      .map(i => from + i)
    },
    block_trivia_end: pos => @tokenizer.block_trivia_end(stream.string, pos),
    whitespace_end: () => @tokenizer.whitespace_end(stream.string, 0),
    column: () => stream.column(),
    indentation: () => stream.indentation(),
    width: _ => 1,
  }
  let style = self.read_token(cursor)
  stream.pos = cursor.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, after, _) {
  self.indent_after(after)
}

///|
impl @mode.ModeState for State with fn get(self, key) {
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
      ignore(parse_js(self, Some("atom"), "atom", "true", Cursor::empty()))
      Json::null()
    }
    _ => Json::null()
  }
}

///|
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

///|
/// Create a JavaScript mode. Options: `json`, `jsonld`, `typescript`,
/// `statementIndent`, `trackScope`, `doubleIndentSwitch`, `wordCharacters`
/// (a regexp source).
pub fn javascript_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let jsonld = spec.get_bool("jsonld")
  let json = spec.get_bool("json") || jsonld
  let dialect : Dialect = if spec.get_bool("typescript") {
    TypeScript
  } else if jsonld {
    JsonLd
  } else if json {
    Json
  } else {
    JavaScript
  }
  let conf = configuration(
    dialect,
    config.indent_unit,
    spec.get_int("statementIndent"),
    spec.get_bool("trackScope", default=true),
    spec.get_bool("doubleIndentSwitch", default=true),
    match spec.get_string("wordCharacters") {
      Some(src) => {
        let regex = @js.RegExp::new(src)
        (line, pos) => regex.matches(@js.str_char_at(line, pos))
      }
      None => default_word
    },
  )
  // TypeScript and JSON flags can also be combined by custom editor modes.
  let conf = { ..conf, json_mode: json, jsonld_mode: jsonld, }
  let m = @mode.Mode::new(
    "javascript",
    base => State::with_config(conf, base),
    has_indent=true,
    electric_input=@js.RegExp::new("^\\s*(?:case .*?:|default:|\\{|\\})$"),
    block_comment_start?=if json { None } else { Some("/*") },
    block_comment_end?=if json { None } else { Some("*/") },
    block_comment_continue?=if json { None } else { Some(" * ") },
    line_comment?=if json { None } else { Some("//") },
    helper_type=if json { "json" } else { "javascript" },
    props={
      "fold": Json::string("brace"),
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "jsonldMode": Json::boolean(jsonld),
      "jsonMode": Json::boolean(json),
    },
  )
  m.funcs["skipExpression"] = st => st.get("skipExpression")
  m.stream_funcs["expressionAllowed"] = (stream, st) => {
    Json::boolean(
      (
        st.get("tokenizeIsBase") is True &&
        (match st.get("lastType") {
          String(t) => allows_expression(t)
          _ => false
        })
      ) ||
      (
        st.get("lastType") == Json::string("quasi") &&
        follows_quasi_brace(stream.string, stream.pos)
      ),
    )
  }
  m
}

///|
pub fn register() -> Unit {
  @mode.define_mode("javascript", javascript_mode)
  @mode.register_helper(
    "wordChars",
    "javascript",
    @js.RegExp::new("[\\w$]").to_jsval(),
  )
  for
    mime in [
      "text/javascript", "text/ecmascript", "application/javascript", "application/x-javascript",
      "application/ecmascript",
    ] {
    @mode.define_mime(mime, @mode.ModeSpec::new("javascript"))
  }
  for
    mime in [
      "application/json", "application/x-json", "application/manifest+json",
    ] {
    @mode.define_mime(
      mime,
      @mode.ModeSpec::new("javascript", options={ "json": true }),
    )
  }
  @mode.define_mime(
    "application/ld+json",
    @mode.ModeSpec::new("javascript", options={ "jsonld": true }),
  )
  for mime in ["text/typescript", "application/typescript"] {
    @mode.define_mime(
      mime,
      @mode.ModeSpec::new("javascript", options={ "typescript": true }),
    )
  }
}

///|
fn init {
  register()
}

///|
fn Cursor::empty() -> Cursor {
  {
    string: "",
    physical: ""[:],
    pos: 0,
    start: 0,
    line_start: 0,
    find_literal: (_, _) => None,
    closing_delimiter: (_, _) => (None, false),
    block_trivia_end: _ => 0,
    whitespace_end: () => 0,
    column: () => 0,
    indentation: () => 0,
    width: _ => 1,
  }
}
