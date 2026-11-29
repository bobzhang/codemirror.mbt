///|
let globals : Set[String] = Set::from_array([
  "_g", "_version", "assert", "collectgarbage", "dofile", "error", "getfenv", "getmetatable",
  "ipairs", "load", "loadfile", "loadstring", "module", "next", "pairs", "pcall",
  "print", "rawequal", "rawget", "rawset", "require", "select", "setfenv", "setmetatable",
  "tonumber", "tostring", "type", "unpack", "xpcall", "close", "flush", "lines",
  "read", "seek", "setvbuf", "write",
])

///|
let libraries : Map[String, Set[String]] = {
  "coroutine": Set::from_array([
    "create", "resume", "running", "status", "wrap", "yield",
  ]),
  "debug": Set::from_array([
    "debug", "getfenv", "gethook", "getinfo", "getlocal", "getmetatable", "getregistry",
    "getupvalue", "setfenv", "sethook", "setlocal", "setmetatable", "setupvalue",
    "traceback",
  ]),
  "io": Set::from_array([
    "close", "flush", "input", "lines", "open", "output", "popen", "read", "stderr",
    "stdin", "stdout", "tmpfile", "type", "write",
  ]),
  "math": Set::from_array([
    "abs", "acos", "asin", "atan", "atan2", "ceil", "cos", "cosh", "deg", "exp",
    "floor", "fmod", "frexp", "huge", "ldexp", "log", "log10", "max", "min", "modf",
    "pi", "pow", "rad", "random", "randomseed", "sin", "sinh", "sqrt", "tan", "tanh",
  ]),
  "os": Set::from_array([
    "clock", "date", "difftime", "execute", "exit", "getenv", "remove", "rename",
    "setlocale", "time", "tmpname",
  ]),
  "package": Set::from_array([
    "cpath", "loaded", "loaders", "loadlib", "path", "preload", "seeall",
  ]),
  "string": Set::from_array([
    "byte", "char", "dump", "find", "format", "gmatch", "gsub", "len", "lower", "match",
    "rep", "reverse", "sub", "upper",
  ]),
  "table": Set::from_array(["concat", "insert", "maxn", "remove", "sort"]),
}
