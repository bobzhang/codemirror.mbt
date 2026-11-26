// Pig Latin mode (port of mode/pig/pig.js).

///|
using @js {type RegExp}

///|
let p_builtins : String = "ABS ACOS ARITY ASIN ATAN AVG BAGSIZE BINSTORAGE BLOOM BUILDBLOOM CBRT CEIL " +
  "CONCAT COR COS COSH COUNT COUNT_STAR COV CONSTANTSIZE CUBEDIMENSIONS DIFF DISTINCT DOUBLEABS " +
  "DOUBLEAVG DOUBLEBASE DOUBLEMAX DOUBLEMIN DOUBLEROUND DOUBLESUM EXP FLOOR FLOATABS FLOATAVG " +
  "FLOATMAX FLOATMIN FLOATROUND FLOATSUM GENERICINVOKER INDEXOF INTABS INTAVG INTMAX INTMIN " +
  "INTSUM INVOKEFORDOUBLE INVOKEFORFLOAT INVOKEFORINT INVOKEFORLONG INVOKEFORSTRING INVOKER " +
  "ISEMPTY JSONLOADER JSONMETADATA JSONSTORAGE LAST_INDEX_OF LCFIRST LOG LOG10 LOWER LONGABS " +
  "LONGAVG LONGMAX LONGMIN LONGSUM MAX MIN MAPSIZE MONITOREDUDF NONDETERMINISTIC OUTPUTSCHEMA  " +
  "PIGSTORAGE PIGSTREAMING RANDOM REGEX_EXTRACT REGEX_EXTRACT_ALL REPLACE ROUND SIN SINH SIZE " +
  "SQRT STRSPLIT SUBSTRING SUM STRINGCONCAT STRINGMAX STRINGMIN STRINGSIZE TAN TANH TOBAG " +
  "TOKENIZE TOMAP TOP TOTUPLE TRIM TEXTLOADER TUPLESIZE UCFIRST UPPER UTF8STORAGECONVERTER "

///|
let p_keywords : String = "VOID IMPORT RETURNS DEFINE LOAD FILTER FOREACH ORDER CUBE DISTINCT COGROUP " +
  "JOIN CROSS UNION SPLIT INTO IF OTHERWISE ALL AS BY USING INNER OUTER ONSCHEMA PARALLEL " +
  "PARTITION GROUP AND OR NOT GENERATE FLATTEN ASC DESC IS STREAM THROUGH STORE MAPREDUCE " +
  "SHIP CACHE INPUT OUTPUT STDERROR STDIN STDOUT LIMIT SAMPLE LEFT RIGHT FULL EQ GT LT GTE LTE " +
  "NEQ MATCHES TRUE FALSE DUMP"

///|
let p_types : String = "BOOLEAN INT LONG FLOAT DOUBLE CHARARRAY BYTEARRAY BAG TUPLE MAP "

///|
fn word_object(s : String) -> Json {
  let o : Map[String, Json] = Map([])
  for w in @js.str_split(s, " ") {
    o[w] = Json::boolean(true)
  }
  Json::object(o)
}

///|
fn spec_set(spec : @mode.ModeSpec, key : String) -> Map[String, Unit]? {
  match spec.get(key) {
    Some(Object(o)) => {
      let m = Map([])
      for k, _ in o {
        m[k] = ()
      }
      Some(m)
    }
    _ => None
  }
}

///|
let operator_re : RegExp = RegExp::new("[*+\\-%<>=&?:\\/!|]")

///|
let punc_re : RegExp = RegExp::new("[\\[\\]{}\\(\\),;\\.]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_]")

///|
priv struct Conf {
  keywords : Map[String, Unit]?
  builtins : Map[String, Unit]?
  types : Map[String, Unit]?
  multi_line_strings : Bool
}

///|
priv enum Tok {
  Base
  Comment
  Str(String)
}

///|
priv struct PigState {
  conf : Conf
  mut tokenize : Tok
}

///|
fn has(set : Map[String, Unit]?, w : String) -> Bool {
  match set {
    Some(m) => m.contains(w)
    None => false
  }
}

///|
fn chain(stream : @mode.StringStream, state : PigState, f : Tok) -> String? {
  state.tokenize = f
  run(f, stream, state)
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : PigState) -> String? {
  match tok {
    Comment => {
      let mut is_end = false
      while stream.next() is Some(ch) {
        if ch == "/" && is_end {
          state.tokenize = Base
          break
        }
        is_end = ch == "*"
      }
      Some("comment")
    }
    Str(quote) => {
      let mut escaped = false
      let mut end = false
      while stream.next() is Some(next) {
        if next == quote && !escaped {
          end = true
          break
        }
        escaped = !escaped && next == "\\"
      }
      if end || !(escaped || state.conf.multi_line_strings) {
        state.tokenize = Base
      }
      Some("error")
    }
    Base => {
      let conf = state.conf
      let ch = stream.next().unwrap_or("")
      if ch == "\"" || ch == "'" {
        chain(stream, state, Str(ch))
      } else if punc_re.matches(ch) {
        None
      } else if digit_re.matches(ch) {
        ignore(stream.eat_while_re(number_re))
        Some("number")
      } else if ch == "/" {
        if stream.eat("*") is Some(_) {
          chain(stream, state, Comment)
        } else {
          ignore(stream.eat_while_re(operator_re))
          Some("operator")
        }
      } else if ch == "-" {
        if stream.eat("-") is Some(_) {
          stream.skip_to_end()
          Some("comment")
        } else {
          ignore(stream.eat_while_re(operator_re))
          Some("operator")
        }
      } else if operator_re.matches(ch) {
        ignore(stream.eat_while_re(operator_re))
        Some("operator")
      } else {
        ignore(stream.eat_while_re(word_re))
        let upper = @js.to_upper(stream.current())
        if has(conf.keywords, upper) {
          // keywords can be used as variables like flatten(group), group.$0
          if stream.eat(")") is None && stream.eat(".") is None {
            return Some("keyword")
          }
        }
        let upper = @js.to_upper(stream.current())
        if has(conf.builtins, upper) {
          return Some("variable-2")
        }
        if has(conf.types, upper) {
          return Some("variable-3")
        }
        Some("variable")
      }
    }
  }
}

///|
impl @mode.ModeState for PigState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for PigState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pig", (_, spec) => {
    let conf : Conf = {
      keywords: spec_set(spec, "keywords"),
      builtins: spec_set(spec, "builtins"),
      types: spec_set(spec, "types"),
      multi_line_strings: spec.get_bool("multiLineStrings"),
    }
    @mode.Mode::new("pig", _ => {
      let st : PigState = { conf, tokenize: Base, }
      st
    })
  })
  @mode.define_mime("text/x-pig", {
    name: "pig",
    options: {
      "builtins": word_object(p_builtins),
      "keywords": word_object(p_keywords),
      "types": word_object(p_types),
    },
  })
  let hint = @js.JsVal::array()
  for w in @js.str_split(p_builtins + p_types + p_keywords, " ") {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "pig", hint)
}

///|
fn init {
  register()
}
