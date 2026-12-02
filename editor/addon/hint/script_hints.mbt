// JavaScript and CoffeeScript hints (port of
// addon/hint/javascript-hint.js).

///|
/// A token as the hint code sees it (a mutable copy).
priv struct HintToken {
  mut start : Int32
  mut end : Int32
  mut string : String
  mut type_ : String?
  mut state : &@mode.ModeState
}

///|
fn hint_token(t : @model.Token) -> HintToken {
  {
    start: t.start,
    end: t.end,
    string: t.string,
    type_: t.type_,
    state: t.state,
  }
}

///|
let string_comment_re : RegExp = RegExp::new("\\b(?:string|comment)\\b")

///|
let word_token_re : RegExp = RegExp::new("^[\\w$_]*$")

///|
fn script_hint(
  editor : Editor,
  keywords : Array[String],
  get_token : (Editor, Pos) -> HintToken,
  options : JsVal,
) -> JsVal {
  // Find the token at the cursor
  let cur = editor.get_cursor()
  let mut token = get_token(editor, cur)
  if string_comment_re.matches(token.type_.unwrap_or("null")) {
    return JsVal::undefined()
  }
  let (inner_mode, inner_state) = @mode.inner_mode(
    editor.get_mode(),
    token.state,
  )
  if inner_mode.helper_type == Some("json") {
    return JsVal::undefined()
  }
  token.state = inner_state
  // If it's not a 'word-style' token, ignore the token.
  if !word_token_re.matches(token.string) {
    token = {
      start: cur.ch,
      end: cur.ch,
      string: "",
      state: token.state,
      type_: if token.string == "." {
        Some("property")
      } else {
        None
      },
    }
  } else if token.end > cur.ch {
    token.end = cur.ch
    token.string = @js.str_slice(token.string, 0, cur.ch - token.start)
  }
  let mut tprop = token
  let mut context : Array[HintToken]? = None
  // If it is a property, find out what it is a property of.
  while tprop.type_ == Some("property") {
    tprop = get_token(editor, Pos::new(cur.line, tprop.start))
    if tprop.string != "." {
      return JsVal::undefined()
    }
    tprop = get_token(editor, Pos::new(cur.line, tprop.start))
    match context {
      None => context = Some([tprop])
      Some(c) => c.push(tprop)
    }
  }
  result_js(
    get_completions(token, context, keywords, options),
    Pos::new(cur.line, token.start),
    Pos::new(cur.line, token.end),
  )
}

///|
let javascript_keywords : Array[String] = @js.str_split(
  "break case catch class const continue debugger default delete do else export extends false finally for function if in import instanceof new null return super switch this throw true try typeof var void while with yield",
  " ",
)

///|
let coffeescript_keywords : Array[String] = @js.str_split(
  "and break catch class continue delete do else extends false finally for if in instanceof isnt new no not null of off on or return switch then throw true try typeof until void while with yes",
  " ",
)

///|
/// Complete JavaScript names (from scope, globals and keywords).
pub fn javascript_hint(editor : Editor, options : JsVal) -> JsVal {
  script_hint(
    editor,
    javascript_keywords,
    (e, cur) => hint_token(e.get_token_at(cur)),
    options,
  )
}

///|
let dot_word_re : RegExp = RegExp::new("^\\.[\\w$_]*$")

///|
/// The CoffeeScript token, imitating the javascript mode's: "." is its own
/// token and the word after it a "property".
fn get_coffee_script_token(editor : Editor, cur : Pos) -> HintToken {
  let token = hint_token(editor.get_token_at(cur))
  if cur.ch == token.start + 1 && @js.str_char_at(token.string, 0) == "." {
    token.end = token.start
    token.string = "."
    token.type_ = Some("property")
  } else if dot_word_re.matches(token.string) {
    token.type_ = Some("property")
    token.start += 1
    token.string = @js.str_slice(token.string, 1, token.string.length())
  }
  token
}

///|
/// Complete CoffeeScript names.
pub fn coffeescript_hint(editor : Editor, options : JsVal) -> JsVal {
  script_hint(editor, coffeescript_keywords, get_coffee_script_token, options)
}

///|
extern "js" fn gather_completions(obj : JsVal, add : (String) -> Unit) -> Unit =
  #|(obj, add) => {
  #|  var stringProps = ("charAt charCodeAt indexOf lastIndexOf substring substr slice trim trimLeft trimRight " +
  #|                     "toUpperCase toLowerCase split concat match replace search").split(" ");
  #|  var arrayProps = ("length concat join splice push pop shift unshift slice reverse sort indexOf " +
  #|                    "lastIndexOf every some filter forEach map reduce reduceRight ").split(" ");
  #|  var funcProps = "prototype apply call bind".split(" ");
  #|  if (typeof obj == "string") stringProps.forEach(add);
  #|  else if (obj instanceof Array) arrayProps.forEach(add);
  #|  else if (obj instanceof Function) funcProps.forEach(add);
  #|  if (!Object.getOwnPropertyNames || !Object.getPrototypeOf) {
  #|    for (var name in obj) add(name)
  #|  } else {
  #|    for (var o = obj; o; o = Object.getPrototypeOf(o))
  #|      Object.getOwnPropertyNames(o).forEach(function(n) { add(n) })
  #|  }
  #|}

///|
extern "js" fn context_base(
  global : JsVal,
  string : String,
  ty : String,
  options : JsVal,
) -> JsVal =
  #|(global, string, type, options) => {
  #|  var base;
  #|  if (type && type.indexOf("variable") === 0) {
  #|    if (options && options.additionalContext) base = options.additionalContext[string];
  #|    if (!options || options.useGlobalScope !== false) base = base || global[string];
  #|  } else if (type == "string") {
  #|    base = "";
  #|  } else if (type == "atom") {
  #|    base = 1;
  #|  } else if (type == "function") {
  #|    if (global.jQuery != null && (string == '$' || string == 'jQuery') && (typeof global.jQuery == 'function'))
  #|      base = global.jQuery();
  #|    else if (global._ != null && (string == '_') && (typeof global._ == 'function'))
  #|      base = global._();
  #|  }
  #|  return base;
  #|}

///|
extern "js" fn prop_of(base : JsVal, name : String) -> JsVal = "(b, n) => b[n]"

///|
extern "js" fn js_window() -> JsVal = "() => window"

///|
fn get_completions(
  token : HintToken,
  context : Array[HintToken]?,
  keywords : Array[String],
  options : JsVal,
) -> Array[JsVal] {
  let found : Array[String] = []
  let start = token.string
  let global = if options.truthy() && options.get("globalScope").truthy() {
    options.get("globalScope")
  } else {
    js_window()
  }
  let maybe_add = (s : String) => {
    if @js.str_last_index_of(s, start, 0) == 0 && !found.contains(s) {
      found.push(s)
    }
  }
  match context {
    Some(context) if context.length() > 0 => {
      // If this is a property, see if it belongs to some object we can find
      // in the current environment.
      let obj = context.pop().unwrap()
      let mut base = context_base(
        global,
        obj.string,
        obj.type_.unwrap_or(""),
        options,
      )
      while !base.is_nullish() && context.length() > 0 {
        base = prop_of(base, context.pop().unwrap().string)
      }
      if !base.is_nullish() {
        gather_completions(base, maybe_add)
      }
    }
    _ => {
      // If not, just look in the global object, any local scope, and
      // optional additional-context (reading into JS mode internals to get
      // at the local and global variables)
      let state = token.state
      match state.get("localVars") {
        Array(a) =>
          for v in a {
            if v is String(n) {
              maybe_add(n)
            }
          }
        _ => ()
      }
      match state.get("contextVars") {
        Array(cs) =>
          for c in cs {
            if c is Array(a) {
              for v in a {
                if v is String(n) {
                  maybe_add(n)
                }
              }
            }
          }
        _ => ()
      }
      if options.truthy() && !options.get("additionalContext").is_nullish() {
        for key in for_in_keys(options.get("additionalContext")) {
          maybe_add(key)
        }
      }
      if !options.truthy() ||
        !options.get("useGlobalScope").strict_eq(JsVal::from_bool(false)) {
        gather_completions(global, maybe_add)
      }
      for k in keywords {
        maybe_add(k)
      }
    }
  }
  found.map(str_js)
}

///|
extern "js" fn for_in_keys_js(o : JsVal) -> JsVal = "(o) => { var r = []; for (var k in o) r.push(k); return r }"

///|
fn for_in_keys(o : JsVal) -> Array[String] {
  let k = for_in_keys_js(o)
  let out = []
  for i in 0..<k.length() {
    out.push(k.index(i).as_string())
  }
  out
}

///|
fn init {
  register_hint("javascript", javascript_hint)
  register_hint("coffeescript", coffeescript_hint)
}
