///|
fn Ctx::to_json(self : Ctx) -> Json {
  let o : Map[String, Json] = {
    "indented": Json::number(self.indented.to_double()),
    "column": Json::number(self.column.to_double()),
    "type": Json::string(self.type_),
    "info": match self.info {
      Some(s) => Json::string(s)
      None => Json::null()
    },
    "align": match self.align {
      Some(b) => Json::boolean(b)
      None => Json::null()
    },
    "prev": match self.prev {
      Some(p) => p.to_json()
      None => Json::null()
    },
  }
  Json::object(o)
}

///|
/// Read a named CodeMirror C-like state property.
pub fn State::property(self : State, key : String) -> Json {
  match key {
    "tokenize" =>
      match self.tokenize {
        None => Json::null()
        Some(_) => Json::string("tokenize")
      }
    "__cmClikeAtTop" => Json::boolean(self.at_top())
    "context" => self.context.to_json()
    "indented" => Json::number(self.indented.to_double())
    "startOfLine" => Json::boolean(self.start_of_line)
    "prevToken" =>
      match self.prev_token {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    "typeAtEndOfLine" => Json::boolean(self.type_at_end_of_line)
    "cpp11RawStringDelim" => Json::string(self.cpp11_raw_string_delim)
    "tokStack" => {
      let a = []
      for e in self.tok_stack {
        a.push(Json::string(e.0))
        a.push(Json::number(e.1.to_double()))
      }
      Json::array(a)
    }
    _ => Json::null()
  }
}

///|
/// Apply a writable CodeMirror C-like state property.
pub fn State::set_property(self : State, key : String, value : Json) -> Unit {
  match (key, value) {
    ("indented", Number(n, ..)) => self.indented = n.to_int()
    ("startOfLine", True) => self.start_of_line = true
    ("startOfLine", False) => self.start_of_line = false
    ("prevToken", String(s)) => self.prev_token = Some(s)
    ("prevToken", Null) => self.prev_token = None
    ("typeAtEndOfLine", v) => self.type_at_end_of_line = v is True
    ("cpp11RawStringDelim", String(s)) => self.cpp11_raw_string_delim = s
    _ => ()
  }
}

///|
/// Copy the editor's token stacks while sharing the existing context frames'
/// alignment, the mode's punctuation and definition markers, and the Ceylon
/// interpolation continuation.
pub fn State::copy_for_editor(self : State) -> State {
  {
    ..self,
    tok_stack: self.tok_stack.copy(),
    interpolation_stack: self.interpolation_stack.copy(),
  }
}

///|
// The original editor dialect shares this continuation across mode instances.
let ceylon_editor_resume : Ref[Tok?] = Ref(None)

///|
fn Words::entries(self : Words) -> Iter[String] {
  match self {
    Set(m) => m.keys()
    Pred(_) => Iter::empty()
  }
}

///|
/// Whether a user-installed scanner is active.
pub fn State::has_continuation(self : State) -> Bool {
  self.tokenize is Some(External)
}

///|
/// Install an external tokenizer or return to the base tokenizer.
pub fn State::set_continuation(self : State, active : Bool) -> Unit {
  self.tokenize = if active { Some(External) } else { None }
}

///|
/// Completion words exposed by a built-in dialect, in registration order.
pub fn hint_words(name : String) -> Iter[String] {
  match name {
    "php" =>
      [php_keywords, php_atoms, php_builtin]
      .iter()
      .flat_map(s => s.split(" ").map(v => v.to_owned()))
    "dart" =>
      [dart_keywords, dart_atoms, dart_builtins]
      .iter()
      .flat_map(s => s.split(" ").map(v => v.to_owned()))
    _ => {
      guard dialects.get(name) is Some(d) else { return Iter::empty() }
      [d.keywords, d.types, d.builtin, d.atoms].iter().flat_map(Words::entries)
    }
  }
}

///|
fn custom_hooks(names : Array[String]) -> Hooks {
  let chars = Map([])
  let mut token = None
  for name in names {
    if name == "token" {
      token = Some((c : Cursor, _, style) => c.dispatch(After(style)))
    } else {
      chars[name] = (c : Cursor, _) => c.dispatch(Character(name))
    }
  }
  { chars, token, indent: None, }
}

///|
/// Configure a C-like editor mode with optional dialect rule overrides.
/// Each document has its own base indentation. Documents share the mode's
/// temporary token markers. Ceylon editor modes share their interpolation
/// continuation across mode instances.
pub fn editor_state_factory(
  name : String,
  indent_unit~ : Int32,
  statement_indent_unit? : Int32,
  dont_align_calls~ : Bool = false,
  words~ : (String) -> ((String) -> Bool)? = _ => None,
  units~ : (String) -> ((String, Int32) -> Bool)? = _ => None,
  number? : (String, Int32) -> Int32?,
  reserved_identifier? : (String) -> Bool,
  hook_names? : Array[String],
  multi_line_strings? : Bool,
  indent_statements? : Bool,
  namespace_separator? : String,
  type_first_definitions? : Bool,
  style_defs? : Bool,
  allman_indentation~ : Bool = false,
  dont_indent_statements? : (String) -> Bool,
) -> (Int32) -> State {
  let d = dialects.get(name).unwrap_or_else(() => dialect())
  let resolve = (key, fallback) => {
    words(key).map(f => Words::Pred(f)).unwrap_or(fallback)
  }
  let conf : Conf = {
    indent_unit,
    statement_indent_unit: match statement_indent_unit {
      Some(n) if n != 0 => n
      _ => indent_unit
    },
    dont_align_calls,
    keywords: resolve("keywords", d.keywords),
    types: resolve("types", d.types),
    builtin: resolve("builtin", d.builtin),
    block_keywords: resolve("blockKeywords", d.block_keywords),
    def_keywords: resolve("defKeywords", d.def_keywords),
    atoms: resolve("atoms", d.atoms),
    hooks: hook_names.map(custom_hooks).unwrap_or(d.hooks),
    multi_line_strings: multi_line_strings.unwrap_or(d.multi_line_strings),
    indent_statements: indent_statements.unwrap_or(d.indent_statements),
    namespace_separator: match namespace_separator {
      Some(_) as v => v
      None => d.namespace_separator
    },
    is_punctuation_char: units("isPunctuationChar").unwrap_or(
      d.is_punctuation_char,
    ),
    number_start: units("numberStart").unwrap_or(d.number_start),
    number: match number {
      Some(rule) =>
        (line, pos) => {
          match rule(line, pos) {
            Some(n) if n > 0 && n <= line.length() - pos => Some(n)
            _ => None
          }
        }
      None => d.number
    },
    is_operator_char: units("isOperatorChar").unwrap_or(d.is_operator_char),
    is_identifier_char: units("isIdentifierChar").unwrap_or(
      d.is_identifier_char,
    ),
    is_reserved_identifier: match reserved_identifier {
      Some(_) as v => v
      None => d.is_reserved_identifier
    },
    type_first_definitions: type_first_definitions.unwrap_or(
      d.type_first_definitions,
    ),
    style_defs: style_defs.unwrap_or(d.style_defs),
    allman_indentation,
    dont_indent_statements: match dont_indent_statements {
      Some(_) as v => v
      None => d.dont_indent_statements
    },
    cur_punc: None,
    is_def_keyword: false,
  }
  base => new_state(conf, base, ceylon_editor_resume)
}

///|
/// Read one raw UTF-16 token. Hooks receive and return the token start and
/// current offset. A hook can move either offset when delegating to a child.
pub fn State::read_code_unit(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  line_start~ : Int32,
  slice~ : (Int32, Int32) -> String,
  column~ : () -> Int32,
  indentation~ : () -> Int32,
  whitespace_start~ : (Int32) -> Int32,
  hook? : (HookCall, Int32, Int32) -> (Int32, Int32, String??),
) -> (Int32, Int32, String?) {
  let c : Cursor = {
    line,
    physical: line[:],
    start,
    pos,
    line_start,
    slice,
    column,
    indentation,
    whitespace_start,
    hook: hook.map(f => {
      (cursor, event) => {
        let (start, pos, style) = f(event, cursor.start, cursor.pos)
        cursor.start = start
        cursor.pos = pos
        style
      }
    }),
  }
  let style = self.read(c)
  (c.start, c.pos, style)
}
