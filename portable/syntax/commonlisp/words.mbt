///|
/// Special operators and the standard macros, by name and by the
/// prefixes and suffixes their families share.
fn keyword_word(word : StringView) -> Bool {
  keyword_words.contains(word) ||
  word.has_prefix("def") ||
  word.has_prefix("with-") ||
  word.has_prefix("do") ||
  word.has_prefix("prog") ||
  word.has_suffix("case") ||
  word.has_suffix("-bind") ||
  word is ("when" | "unless")
}

///|
let keyword_words : @syntax.WordSet = @syntax.WordSet::new([
  "block", "catch", "eval-when", "flet", "function", "go", "if", "labels", "lambda",
  "let", "let*", "load-time-value", "locally", "macrolet", "multiple-value-call",
  "multiple-value-prog1", "progn", "progv", "quote", "return", "return-from", "setf",
  "setq", "psetf", "psetq", "symbol-macrolet", "tagbody", "the", "throw", "unwind-protect",
  "and", "or", "cond", "loop", "declare", "in-package", "incf", "decf", "push", "pop",
  "assert", "check-type", "handler-case", "handler-bind", "ignore-errors", "restart-case",
])

///|
/// The standard functions.
fn builtin_word(word : StringView) -> Bool {
  builtin_words.contains(word)
}

///|
let builtin_words : @syntax.WordSet = @syntax.WordSet::new([
  "+", "-", "*", "/", "=", "/=", "<", ">", "<=", ">=", "1+", "1-", "abs", "append",
  "apply", "aref", "assoc", "atom", "car", "cdr", "caar", "cadr", "cdar", "cddr",
  "char", "coerce", "concatenate", "cons", "consp", "copy-list", "elt", "eq", "eql",
  "equal", "equalp", "error", "eval", "evenp", "every", "find", "first", "second",
  "third", "rest", "last", "floor", "ceiling", "round", "truncate", "format", "funcall",
  "gethash", "identity", "length", "list", "list*", "listp", "make-array", "make-hash-table",
  "make-instance", "mapc", "mapcar", "mapcan", "maphash", "max", "member", "min",
  "mod", "nreverse", "nth", "nthcdr", "null", "numberp", "not", "oddp", "plusp",
  "minusp", "zerop", "position", "princ", "prin1", "print", "terpri", "reduce", "remove",
  "remove-if", "remove-if-not", "reverse", "some", "sort", "string", "string=", "stringp",
  "subseq", "symbolp", "values", "vector", "write",
])
