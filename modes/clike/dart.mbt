// The Dart dialect of clike (port of mode/dart/dart.js).

///|
let dart_keywords : String = "this super static final const abstract class extends external factory " +
  "implements mixin get native set typedef with enum throw rethrow assert break case " +
  "continue default in return new deferred async await covariant try catch finally " +
  "do else for if switch while import library export part of show hide is as extension " +
  "on yield late required sealed base interface when"

///|
let dart_block_keywords : String = "try catch finally do else for if switch while"

///|
let dart_atoms : String = "true false null"

///|
let dart_builtins : String = "void bool num int double dynamic var String Null Never"

///|
let dart_meta_re : RegExp = re("[\\w\\$_\\.]")

///|
let dart_ident_re : RegExp = re("[\\w_]")

///|
let dart_upper_re : RegExp = re("^[_$]*[A-Z][a-zA-Z0-9_$]*$")

///|
fn dart_token_string(
  quote : String,
  stream : @mode.StringStream,
  state : CState,
  raw : Bool,
) -> String? {
  let mut triple = false
  if stream.eat(quote) is Some(_) {
    if stream.eat(quote) is Some(_) {
      triple = true
    } else {
      //empty string
      return Some("string")
    }
  }
  state.tokenize = Some(DartString(quote, raw, triple))
  dart_string_helper(quote, raw, triple, stream, state)
}

///|
fn dart_string_helper(
  quote : String,
  raw : Bool,
  triple : Bool,
  stream : @mode.StringStream,
  state : CState,
) -> String? {
  let mut escaped = false
  while !stream.eol() {
    if !raw && !escaped && stream.peek() == Some("$") {
      state.interpolation_stack.push(state.tokenize)
      state.tokenize = Some(DartInterpolation)
      return Some("string")
    }
    let next = stream.next()
    if next == Some(quote) &&
      !escaped &&
      (!triple || stream.match_str(quote + quote)) {
      state.tokenize = None
      break
    }
    escaped = !raw && !escaped && next == Some("\\")
  }
  Some("string")
}

///|
fn dart_interpolation(stream : @mode.StringStream, state : CState) -> String? {
  ignore(stream.eat("$"))
  if stream.eat("{") is Some(_) {
    // let clike handle the content of ${...}, we take over again when "}"
    // appears (see hooks).
    state.tokenize = None
  } else {
    state.tokenize = Some(DartInterpolationIdentifier)
  }
  None
}

///|
fn dart_interpolation_identifier(
  stream : @mode.StringStream,
  state : CState,
) -> String? {
  ignore(stream.eat_while_re(dart_ident_re))
  state.tokenize = state.interpolation_stack.pop().unwrap_or(None)
  Some("variable")
}

///|
fn dart_dialect() -> Dialect {
  dialect(
    keywords=words(dart_keywords),
    block_keywords=words(dart_block_keywords),
    builtin=words(dart_builtins),
    atoms=words(dart_atoms),
    // clike numbers without the suffixes, and with '_' separators.
    number=re(
      "^(?:0x[a-f\\d_]+|(?:[\\d_]+\\.?[\\d_]*|\\.[\\d_]+)(?:e[-+]?[\\d_]+)?)",
      flags="i",
    ),
    chars={
      "@": (stream, _state) => {
        ignore(stream.eat_while_re(dart_meta_re))
        Some(Some("meta"))
      },
      // custom string handling to deal with triple-quoted strings and string
      // interpolation
      "'": (stream, state) => Some(dart_token_string("'", stream, state, false)),
      "\"": (stream, state) => {
        Some(dart_token_string("\"", stream, state, false))
      },
      "r": (stream, state) => {
        let peek = stream.peek()
        if peek == Some("'") || peek == Some("\"") {
          let q = stream.next().unwrap()
          return Some(dart_token_string(q, stream, state, true))
        }
        None
      },
      "}": (_stream, state) => {
        // "}" is end of interpolation, if interpolation stack is non-empty
        if state.interpolation_stack.length() > 0 {
          state.tokenize = state.interpolation_stack.pop().unwrap_or(None)
          return Some(None)
        }
        None
      },
      "/": nested_comment_hook,
    },
    token_hook=(stream, _state, style) => {
      // Assume uppercase symbols are classes using variable-2
      if style == Some("variable") && dart_upper_re.matches(stream.current()) {
        Some(Some("variable-2"))
      } else {
        None
      }
    },
  )
}

///|
fn register_dart() -> Unit {
  let hint = JsVal::array()
  for list in [dart_keywords, dart_atoms, dart_builtins] {
    for w in @js.str_split(list, " ") {
      hint.push(JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "application/dart", hint)
  @mode.define_mime("application/dart", {
    name: "clike",
    options: { "dialect": Json::string("dart") },
  })
  // This is needed to make loading through meta.js work.
  @mode.define_mode("dart", (config, _) => {
    @mode.get_mode(config, @mode.ModeSpec::new("application/dart"))
  })
}
