// APL mode (port of mode/apl/apl.js).

///|
using @js {type RegExp}

///|
fn builtin_op(ch : String) -> String {
  match ch {
    "." => "innerProduct"
    "\\" => "scan"
    "/" => "reduce"
    "⌿" => "reduce1Axis"
    "⍀" => "scan1Axis"
    "¨" => "each"
    "⍣" => "power"
    _ => "undefined"
  }
}

///|
/// Monadic and dyadic names of the built-in functions ("null" where the
/// original has none, as string concatenation there produces).
let builtin_funcs : Map[String, (String, String)] = {
  "+": ("conjugate", "add"),
  "−": ("negate", "subtract"),
  "×": ("signOf", "multiply"),
  "÷": ("reciprocal", "divide"),
  "⌈": ("ceiling", "greaterOf"),
  "⌊": ("floor", "lesserOf"),
  "∣": ("absolute", "residue"),
  "⍳": ("indexGenerate", "indexOf"),
  "?": ("roll", "deal"),
  "⋆": ("exponentiate", "toThePowerOf"),
  "⍟": ("naturalLog", "logToTheBase"),
  "○": ("piTimes", "circularFuncs"),
  "!": ("factorial", "binomial"),
  "⌹": ("matrixInverse", "matrixDivide"),
  "<": ("null", "lessThan"),
  "≤": ("null", "lessThanOrEqual"),
  "=": ("null", "equals"),
  ">": ("null", "greaterThan"),
  "≥": ("null", "greaterThanOrEqual"),
  "≠": ("null", "notEqual"),
  "≡": ("depth", "match"),
  "≢": ("null", "notMatch"),
  "∈": ("enlist", "membership"),
  "⍷": ("null", "find"),
  "∪": ("unique", "union"),
  "∩": ("null", "intersection"),
  "∼": ("not", "without"),
  "∨": ("null", "or"),
  "∧": ("null", "and"),
  "⍱": ("null", "nor"),
  "⍲": ("null", "nand"),
  "⍴": ("shapeOf", "reshape"),
  ",": ("ravel", "catenate"),
  "⍪": ("null", "firstAxisCatenate"),
  "⌽": ("reverse", "rotate"),
  "⊖": ("axis1Reverse", "axis1Rotate"),
  "⍉": ("transpose", "null"),
  "↑": ("first", "take"),
  "↓": ("null", "drop"),
  "⊂": ("enclose", "partitionWithAxis"),
  "⊃": ("diclose", "pick"),
  "⌷": ("null", "index"),
  "⍋": ("gradeUp", "null"),
  "⍒": ("gradeDown", "null"),
  "⊤": ("encode", "null"),
  "⊥": ("decode", "null"),
  "⍕": ("format", "formatByExample"),
  "⍎": ("execute", "null"),
  "⊣": ("stop", "left"),
  "⊢": ("pass", "right"),
}

///|
let is_operator : RegExp = RegExp::new("[\\.\\/⌿⍀¨⍣]")

///|
let is_niladic : RegExp = RegExp::new("⍬")

///|
let is_function : RegExp = RegExp::new(
  "[\\+−×÷⌈⌊∣⍳\\?⋆⍟○!⌹<≤=>≥≠≡≢∈⍷∪∩∼∨∧⍱⍲⍴,⍪⌽⊖⍉↑↓⊂⊃⌷⍋⍒⊤⊥⍕⍎⊣⊢]",
)

///|
let is_arrow : RegExp = RegExp::new("←")

///|
let is_comment : RegExp = RegExp::new("[⍝#].*$")

///|
let open_re : RegExp = RegExp::new("[\\[{\\(]")

///|
let close_re : RegExp = RegExp::new("[\\]}\\)]")

///|
let number_start_re : RegExp = RegExp::new("[¯\\d]")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_]")

///|
priv struct AplState {
  mut prev : Bool
  mut func : Bool
}

///|
impl @mode.ModeState for AplState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for AplState with fn token(self, stream) {
  let state = self
  if stream.eat_space() {
    return None
  }
  let ch = stream.next().unwrap_or("")
  if ch == "\"" || ch == "'" {
    ignore(stream.eat_while_fn(c => c != ch))
    ignore(stream.next())
    state.prev = true
    return Some("string")
  }
  if open_re.matches(ch) {
    state.prev = false
    return None
  }
  if close_re.matches(ch) {
    state.prev = true
    return None
  }
  if is_niladic.matches(ch) {
    state.prev = false
    return Some("niladic")
  }
  if number_start_re.matches(ch) {
    if state.func {
      state.func = false
      state.prev = false
    } else {
      state.prev = true
    }
    ignore(stream.eat_while_re(number_re))
    return Some("number")
  }
  if is_operator.matches(ch) {
    return Some("operator apl-" + builtin_op(ch))
  }
  if is_arrow.matches(ch) {
    return Some("apl-arrow")
  }
  if is_function.matches(ch) {
    let mut func_name = "apl-"
    match builtin_funcs.get(ch) {
      Some((monadic, dyadic)) =>
        func_name += if state.prev { dyadic } else { monadic }
      None => ()
    }
    state.func = true
    state.prev = false
    return Some("function " + func_name)
  }
  if is_comment.matches(ch) {
    stream.skip_to_end()
    return Some("comment")
  }
  if ch == "∘" && stream.peek() == Some(".") {
    ignore(stream.next())
    return Some("function jot-dot")
  }
  ignore(stream.eat_while_re(word_re))
  state.prev = true
  Some("keyword")
}

///|
pub fn register() -> Unit {
  @mode.define_mode("apl", (_, _) => {
    @mode.Mode::new("apl", _ => {
      let st : AplState = { prev: false, func: false, }
      st
    })
  })
  @mode.define_mime("text/apl", @mode.ModeSpec::new("apl"))
}

///|
fn init {
  register()
}
