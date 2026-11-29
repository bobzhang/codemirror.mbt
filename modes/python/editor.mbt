///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, scopes: self.scopes.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, editor) {
  let stream : Stream = {
    line: editor.string,
    pos: editor.pos,
    start: editor.start,
    line_start: editor.line_start,
    width: _ => 1,
    slice: (start, end) => @js.str_slice(editor.string, start, end),
    indentation: () => editor.indentation(),
    column: Some(() => editor.column()),
  }
  let style = self.read(stream)
  editor.pos = stream.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _) {
  match self.tokenize {
    Base => ()
    Str(_, _, _) | FmtStr(_, _, _) => return None
    Nested(_, _) => return Some(0)
  }
  let scope = top(self)
  match scope.kind {
    Suite => {
      let closing = !self.dedent &&
        ["else:", "elif ", "except ", "finally:"].any(k => {
          text_after.has_prefix(k)
        })
      Some(scope.offset - (if closing { self.conf.hanging_indent } else { 0 }))
    }
    Bracket(closer, align) => {
      let closing = text_after.get(0) == Some(closer)
      Some(
        match align {
          Some(a) => a - (if closing { 1 } else { 0 })
          None =>
            scope.offset - (if closing { self.conf.hanging_indent } else { 0 })
        },
      )
    }
  }
}

///|
fn regexp_matcher(re : @js.RegExp) -> Matcher {
  let flags = re.flags()
  let anchored = @js.RegExp::new(
    re.source(),
    flags=if flags.contains_code_unit('y') { flags } else { flags + "y" },
  )
  (line, pos) => {
    anchored.set_last_index(0)
    let tail = @js.str_slice(line, pos, line.length())
    match anchored.exec(tail) {
      Some(m) if m.index == 0 => Some(m.text().length())
      _ => None
    }
  }
}

///|
extern "js" fn is_regexp(value : @js.JsVal) -> Bool =
  #| value => {
  #|   try {
  #|     Object.getOwnPropertyDescriptor(RegExp.prototype, "source").get.call(value)
  #|     return true
  #|   } catch { return false }
  #| }

///|
fn pattern(spec : @mode.ModeSpec, key : String) -> Matcher? {
  match spec.get(key) {
    Some(String(s)) => Some(regexp_matcher(@js.RegExp::new(s)))
    Some(v) =>
      match @mode.foreign_value(v) {
        Some(raw) if is_regexp(raw) =>
          Some(regexp_matcher(@js.RegExp::from_jsval(raw)))
        _ => None
      }
    None => None
  }
}

///|
fn extra_words(spec : @mode.ModeSpec, key : String) -> Array[String] {
  match spec.get(key) {
    Some(Array(a)) =>
      a.filter_map(x => if x is String(s) { Some(s) } else { None })
    _ => []
  }
}

///|
fn word_pattern(words : Array[String]) -> Matcher {
  if words.all(w => {
      !w.is_empty() && @lexer.take_while(w, 0, @lexer.ascii_word) == w.length()
    }) {
    return vocabulary(words)
  }
  regexp_matcher(@js.RegExp::new("^((" + words.join(")|(") + "))\\b"))
}

///|
/// Create a browser Python mode with CodeMirror's options for indentation,
/// string errors, regular expression overrides, and additional word patterns.
pub fn python_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let version = match spec.get("version") {
    Some(Number(n, ..)) => n
    Some(String(s)) => @js.parse_float(s)
    _ => 3.0
  }
  let py3 = !(version < 3.0)
  let base = Config::standard(
    if py3 {
      Python3
    } else {
      Python2
    },
    config.indent_unit,
    spec.get_int("hangingIndent").unwrap_or(config.indent_unit),
    spec.get_bool("singleLineStringErrors"),
  )
  let ops = []
  for
    key in [
      "singleOperators", "doubleOperators", "doubleDelimiters", "tripleDelimiters",
    ] {
    if pattern(spec, key) is Some(p) {
      ops.push(p)
    }
  }
  ops.push(pattern(spec, "operators").unwrap_or(operator_length))
  let keywords = extra_words(spec, "extra_keywords")
  let builtins = extra_words(spec, "extra_builtins")
  let conf = {
    ..base,
    operators: ops,
    delimiters: pattern(spec, "delimiters").unwrap_or_else(() => {
      pattern(spec, "singleDelimiters").unwrap_or(base.delimiters)
    }),
    identifiers: pattern(spec, "identifiers").unwrap_or(base.identifiers),
    keywords: if keywords.is_empty() {
      base.keywords
    } else {
      word_pattern(keyword_list(py3, keywords))
    },
    builtins: if builtins.is_empty() {
      base.builtins
    } else {
      word_pattern(builtin_list(py3, builtins))
    },
  }
  @mode.Mode::new(
    "python",
    base => State::from_config(conf, base),
    has_indent=true,
    electric_input=@js.RegExp::new(
      "^\\s*([\\}\\]\\)]|else:|elif |except |finally:)$",
    ),
    line_comment="#",
    props={
      "fold": Json::string("indent"),
      "closeBrackets": { "triples": Json::string("'\"") },
    },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("python", python_mode)
  @mode.define_mime("text/x-python", @mode.ModeSpec::new("python"))
  @mode.define_mime(
    "text/x-cython",
    @mode.ModeSpec::new("python", options={
      "extra_keywords": Json::array(cython_keywords.map(Json::string)),
    }),
  )
}

///|
fn init {
  register()
}
