///|
/// What a word is in ECL's vocabulary, from CodeMirror's word lists.
priv enum Word {
  /// A data type: `STRING`, `UNSIGNED`.
  Type
  /// A workflow service: `PERSIST`, `STORED`.
  Workflow
  /// A reserved word: `RECORD`, `END`, `NAMED`, `TRUE`.
  Reserved
  /// An action: `OUTPUT`, `BUILD`.
  Action
  /// A built-in function: `DATASET`, `SORT`, `IF`.
  Function
  /// Not in the vocabulary.
  Name
}

///|
/// `word` must be lowercase.
fn word_class(word : StringView) -> Word {
  word_classes.get(word).unwrap_or(Name)
}

///|
let word_classes : @syntax.WordMap[Word] = @syntax.WordMap::new([
  (["true", "false", "null", "record"], Reserved),
  (
    [
      "ascii", "big_endian", "boolean", "data", "decimal", "ebcdic", "integer", "pattern",
      "qstring", "real", "rule", "set", "of", "string", "token", "udecimal", "unicode",
      "unsigned", "varstring", "varunicode",
    ],
    Type,
  ),
  (
    [
      "checkpoint", "deprecated", "failcode", "failmessage", "failure", "global",
      "independent", "onwarning", "persist", "priority", "recovery", "stored", "success",
      "wait", "when",
    ],
    Workflow,
  ),
  (
    [
      "__compressed__", "all", "and", "any", "as", "atmost", "before", "beginc++",
      "best", "between", "case", "const", "counter", "csv", "descend", "encrypt",
      "end", "endc++", "endmacro", "except", "exclusive", "expire", "export", "extend",
      "few", "first", "flat", "from", "full", "function", "group", "header", "heading",
      "hole", "ifblock", "import", "in", "interface", "joined", "keep", "keyed",
      "last", "left", "limit", "load", "local", "locale", "lookup", "macro", "many",
      "maxcount", "maxlength", "min", "skew", "module", "named", "nocase", "noroot",
      "noscan", "nosort", "not", "only", "opt", "or", "outer", "overwrite", "packed",
      "partition", "penalty", "physicallength", "pipe", "quote", "relationship",
      "repeat", "return", "right", "scan", "self", "separator", "service", "shared",
      "skip", "sql", "store", "terminator", "thor", "threshold", "transform", "trim",
      "type", "unicodeorder", "unsorted", "validate", "virtual", "whole", "wild",
      "within", "xml", "xpath",
    ],
    Reserved,
  ),
  (
    [
      "apply", "assert", "build", "buildindex", "evaluate", "fail", "keydiff", "keypatch",
      "loadxml", "nothor", "notify", "output", "parallel", "sequential", "soapcall",
    ],
    Action,
  ),
  (
    [
      "abs", "acos", "allnodes", "asin", "asstring", "atan", "atan2", "ave", "choose",
      "choosen", "choosesets", "clustersize", "combine", "correlation", "cos", "cosh",
      "count", "covariance", "cron", "dataset", "dedup", "define", "denormalize",
      "distribute", "distributed", "distribution", "enth", "error", "event", "eventextra",
      "eventname", "exists", "exp", "fetch", "fromunicode", "getisvalid", "graph",
      "hash", "hash32", "hash64", "hashcrc", "hashmd5", "having", "if", "index",
      "intformat", "isvalid", "iterate", "join", "keyunicode", "length", "library",
      "ln", "log", "loop", "map", "matched", "matchlength", "matchposition", "matchtext",
      "matchunicode", "max", "merge", "mergejoin", "nolocal", "nonempty", "normalize",
      "parse", "power", "preload", "process", "project", "pull", "random", "range",
      "rank", "ranked", "realformat", "recordof", "regexfind", "regexreplace", "regroup",
      "rejected", "rollup", "round", "roundup", "row", "rowdiff", "sample", "sin",
      "sinh", "sizeof", "sort", "sorted", "sqrt", "stepped", "sum", "table", "tan",
      "tanh", "thisnode", "topn", "tounicode", "transfer", "truncate", "typeof",
      "ungroup", "variance", "which", "workunit", "xmldecode", "xmlencode", "xmltext",
      "xmlunicode",
    ],
    Function,
  ),
])
