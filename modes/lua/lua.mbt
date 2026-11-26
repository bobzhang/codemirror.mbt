// Lua mode (port of mode/lua/lua.js).

///|
using @js {type RegExp}

///|
fn prefix_re(words : Array[String]) -> RegExp {
  RegExp::new("^(?:" + words.join("|") + ")", flags="i")
}

///|
fn word_re(words : Array[String]) -> RegExp {
  RegExp::new("^(?:" + words.join("|") + ")$", flags="i")
}

///|
let builtins : RegExp = word_re([
  "_G", "_VERSION", "assert", "collectgarbage", "dofile", "error", "getfenv", "getmetatable",
  "ipairs", "load", "loadfile", "loadstring", "module", "next", "pairs", "pcall",
  "print", "rawequal", "rawget", "rawset", "require", "select", "setfenv", "setmetatable",
  "tonumber", "tostring", "type", "unpack", "xpcall", "coroutine.create", "coroutine.resume",
  "coroutine.running", "coroutine.status", "coroutine.wrap", "coroutine.yield", "debug.debug",
  "debug.getfenv", "debug.gethook", "debug.getinfo", "debug.getlocal", "debug.getmetatable",
  "debug.getregistry", "debug.getupvalue", "debug.setfenv", "debug.sethook", "debug.setlocal",
  "debug.setmetatable", "debug.setupvalue", "debug.traceback", "close", "flush",
  "lines", "read", "seek", "setvbuf", "write", "io.close", "io.flush", "io.input",
  "io.lines", "io.open", "io.output", "io.popen", "io.read", "io.stderr", "io.stdin",
  "io.stdout", "io.tmpfile", "io.type", "io.write", "math.abs", "math.acos", "math.asin",
  "math.atan", "math.atan2", "math.ceil", "math.cos", "math.cosh", "math.deg", "math.exp",
  "math.floor", "math.fmod", "math.frexp", "math.huge", "math.ldexp", "math.log",
  "math.log10", "math.max", "math.min", "math.modf", "math.pi", "math.pow", "math.rad",
  "math.random", "math.randomseed", "math.sin", "math.sinh", "math.sqrt", "math.tan",
  "math.tanh", "os.clock", "os.date", "os.difftime", "os.execute", "os.exit", "os.getenv",
  "os.remove", "os.rename", "os.setlocale", "os.time", "os.tmpname", "package.cpath",
  "package.loaded", "package.loaders", "package.loadlib", "package.path", "package.preload",
  "package.seeall", "string.byte", "string.char", "string.dump", "string.find", "string.format",
  "string.gmatch", "string.gsub", "string.len", "string.lower", "string.match", "string.rep",
  "string.reverse", "string.sub", "string.upper", "table.concat", "table.insert",
  "table.maxn", "table.remove", "table.sort",
])

///|
let keywords : RegExp = word_re([
  "and", "break", "elseif", "false", "nil", "not", "or", "return", "true", "function",
  "end", "if", "then", "else", "do", "while", "repeat", "until", "for", "in", "local",
])

///|
let indent_tokens : RegExp = word_re([
  "function", "if", "repeat", "do", "\\(", "{",
])

///|
let dedent_tokens : RegExp = word_re(["end", "until", "\\)", "}"])

///|
let dedent_partial : RegExp = prefix_re([
  "end", "until", "\\)", "}", "else", "elseif",
])

///|
let bracket_open_re : RegExp = RegExp::new("[\\[=]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w.%]")

///|
let ident_start_re : RegExp = RegExp::new("[\\w_]")

///|
let ident_re : RegExp = RegExp::new("[\\w\\\\\\-_.]")

///|
priv enum Cur {
  Normal
  Bracketed(Int32, String)
  Str(String)
}

///|
priv struct LuaState {
  indent_unit : Int32
  specials : RegExp
  basecol : Int32
  mut indent_depth : Int32
  mut cur : Cur
}

///|
fn read_bracket(stream : @mode.StringStream) -> Int32 {
  let mut level = 0
  while stream.eat("=") is Some(_) {
    level += 1
  }
  ignore(stream.eat("["))
  level
}

///|
fn run(cur : Cur, stream : @mode.StringStream, state : LuaState) -> String? {
  match cur {
    Normal => {
      let ch = stream.next().unwrap_or("")
      if ch == "-" && stream.eat("-") is Some(_) {
        if stream.eat("[") is Some(_) && stream.eat("[") is Some(_) {
          let c = Bracketed(read_bracket(stream), "comment")
          state.cur = c
          return run(c, stream, state)
        }
        stream.skip_to_end()
        return Some("comment")
      }
      if ch == "\"" || ch == "'" {
        state.cur = Str(ch)
        return run(Str(ch), stream, state)
      }
      if ch == "[" &&
        bracket_open_re.matches(stream.peek().unwrap_or("undefined")) {
        let c = Bracketed(read_bracket(stream), "string")
        state.cur = c
        return run(c, stream, state)
      }
      if digit_re.matches(ch) {
        ignore(stream.eat_while_re(number_re))
        return Some("number")
      }
      if ident_start_re.matches(ch) {
        ignore(stream.eat_while_re(ident_re))
        return Some("variable")
      }
      None
    }
    Bracketed(level, style) => {
      let mut curlev = -1
      while stream.next() is Some(ch) {
        if curlev == -1 {
          if ch == "]" {
            curlev = 0
          }
        } else if ch == "=" {
          curlev += 1
        } else if ch == "]" && curlev == level {
          state.cur = Normal
          break
        } else {
          curlev = -1
        }
      }
      Some(style)
    }
    Str(quote) => {
      let mut escaped = false
      while stream.next() is Some(ch) {
        if ch == quote && !escaped {
          break
        }
        escaped = !escaped && ch == "\\"
      }
      if !escaped {
        state.cur = Normal
      }
      Some("string")
    }
  }
}

///|
impl @mode.ModeState for LuaState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for LuaState with fn token(self, stream) {
  let state = self
  if stream.eat_space() {
    return None
  }
  let mut style = run(state.cur, stream, state)
  let word = stream.current()
  if style == Some("variable") {
    if keywords.matches(word) {
      style = Some("keyword")
    } else if builtins.matches(word) {
      style = Some("builtin")
    } else if state.specials.matches(word) {
      style = Some("variable-2")
    }
  }
  if style != Some("comment") && style != Some("string") {
    if indent_tokens.matches(word) {
      state.indent_depth += 1
    } else if dedent_tokens.matches(word) {
      state.indent_depth -= 1
    }
  }
  style
}

///|
impl @mode.ModeState for LuaState with fn indent(self, text_after, _line) {
  let closing = dedent_partial.matches(text_after)
  Some(
    self.basecol +
    self.indent_unit * (self.indent_depth - (if closing { 1 } else { 0 })),
  )
}

///|
pub fn lua_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let specials = word_re(
    match spec.get("specials") {
      Some(Array(a)) =>
        a.filter_map(x => if x is String(s) { Some(s) } else { None })
      _ => []
    },
  )
  @mode.Mode::new(
    "lua",
    basecol => {
      let st : LuaState = {
        indent_unit: config.indent_unit,
        specials,
        basecol,
        indent_depth: 0,
        cur: Normal,
      }
      st
    },
    has_indent=true,
    electric_input=RegExp::new("^\\s*(?:end|until|else|\\)|\\})$"),
    line_comment="--",
    block_comment_start="--[[",
    block_comment_end="]]",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("lua", lua_mode)
  @mode.define_mime("text/x-lua", @mode.ModeSpec::new("lua"))
}

///|
fn init {
  register()
}
