// Word groups from CodeMirror mode/vbscript/vbscript.js.

///|
let objects : Array[String] = [
  "wscript", "err", "debug", "regexp", "vbblack", "vbred", "vbgreen", "vbyellow",
  "vbblue", "vbmagenta", "vbcyan", "vbwhite", "vbbinarycompare", "vbtextcompare",
  "vbsunday", "vbmonday", "vbtuesday", "vbwednesday", "vbthursday", "vbfriday", "vbsaturday",
  "vbusesystemdayofweek", "vbfirstjan1", "vbfirstfourdays", "vbfirstfullweek", "vbgeneraldate",
  "vblongdate", "vbshortdate", "vblongtime", "vbshorttime", "vbobjecterror", "vbokonly",
  "vbokcancel", "vbabortretryignore", "vbyesnocancel", "vbyesno", "vbretrycancel",
  "vbcritical", "vbquestion", "vbexclamation", "vbinformation", "vbdefaultbutton1",
  "vbdefaultbutton2", "vbdefaultbutton3", "vbdefaultbutton4", "vbapplicationmodal",
  "vbsystemmodal", "vbok", "vbcancel", "vbabort", "vbretry", "vbignore", "vbyes",
  "vbno", "vbcr", "vbcrlf", "vbformfeed", "vblf", "vbnewline", "vbnullchar", "vbnullstring",
  "vbtab", "vbverticaltab", "vbusedefault", "vbtrue", "vbfalse", "vbempty", "vbnull",
  "vbinteger", "vblong", "vbsingle", "vbdouble", "vbcurrency", "vbdate", "vbstring",
  "vbobject", "vberror", "vbboolean", "vbvariant", "vbdataobject", "vbdecimal", "vbbyte",
  "vbarray",
]

///|
let builtins : Array[String] = [
  "abs", "array", "asc", "atn", "cbool", "cbyte", "ccur", "cdate", "cdbl", "chr",
  "cint", "clng", "cos", "csng", "cstr", "date", "dateadd", "datediff", "datepart",
  "dateserial", "datevalue", "day", "escape", "eval", "execute", "exp", "filter",
  "formatcurrency", "formatdatetime", "formatnumber", "formatpercent", "getlocale",
  "getobject", "getref", "hex", "hour", "inputbox", "instr", "instrrev", "int", "fix",
  "isarray", "isdate", "isempty", "isnull", "isnumeric", "isobject", "join", "lbound",
  "lcase", "left", "len", "loadpicture", "log", "ltrim", "rtrim", "trim", "maths",
  "mid", "minute", "month", "monthname", "msgbox", "now", "oct", "replace", "rgb",
  "right", "rnd", "round", "scriptengine", "scriptenginebuildversion", "scriptenginemajorversion",
  "scriptengineminorversion", "second", "setlocale", "sgn", "sin", "space", "split",
  "sqr", "strcomp", "string", "strreverse", "tan", "time", "timer", "timeserial",
  "timevalue", "typename", "ubound", "ucase", "unescape", "vartype", "weekday", "weekdayname",
  "year",
]

///|
let members : Array[String] = [
  "clear", "execute", "raise", "replace", "test", "write", "writeline", "close",
  "open", "state", "eof", "update", "addnew", "end", "createobject", "quit", "description",
  "firstindex", "global", "helpcontext", "helpfile", "ignorecase", "length", "number",
  "pattern", "source", "value", "count",
]

///|
let atoms : Array[String] = ["true", "false", "nothing", "empty", "null"]

///|
let keywords : Array[String] = [
  "dim", "redim", "then", "until", "randomize", "byval", "byref", "new", "property",
  "exit", "in", "const", "private", "public", "get", "set", "let", "stop", "call",
  "me",
]

///|
let closing : Array[String] = ["next", "loop", "wend"]

///|
let middle : Array[String] = ["else", "elseif", "case"]

///|
let opening : Array[String] = [
  "class", "sub", "select", "while", "if", "function", "property", "with", "for",
]

///|
let operators : Array[String] = [
  "and", "or", "not", "xor", "is", "mod", "eqv", "imp",
]

///|
let asp_members : Array[String] = [
  "addheader", "appendtolog", "binarywrite", "flush", "redirect", "binaryread", "remove",
  "removeall", "lock", "unlock", "abandon", "getlasterror", "htmlencode", "mappath",
  "transfer", "urlencode", "buffer", "cachecontrol", "charset", "contenttype", "expires",
  "expiresabsolute", "isclientconnected", "pics", "status", "clientcertificate",
  "cookies", "form", "querystring", "servervariables", "totalbytes", "contents",
  "staticobjects", "codepage", "lcid", "sessionid", "timeout", "scripttimeout",
]

///|
let asp_objects : Array[String] = [
  "server", "response", "request", "session", "application",
]
