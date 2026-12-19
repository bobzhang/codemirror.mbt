///|
/// Special forms and the standard macros.
fn keyword_word(word : StringView) -> Bool {
  keyword_words.contains(word)
}

///|
let keyword_words : @syntax.WordSet = @syntax.WordSet::new([
  "=>", "and", "assert", "begin", "case", "case-lambda", "cond", "cond-expand", "define",
  "define-library", "define-macro", "define-record-type", "define-syntax", "define-values",
  "defmacro", "delay", "delay-force", "do", "else", "export", "fluid-let", "guard",
  "if", "import", "include", "lambda", "let", "let*", "let*-values", "let-syntax",
  "let-values", "let/ec", "letrec", "letrec*", "letrec-syntax", "library", "module",
  "named-lambda", "opt-lambda", "or", "parameterize", "provide", "quasiquote", "quote",
  "receive", "require", "set!", "syntax", "syntax-case", "syntax-error", "syntax-rules",
  "unless", "unquote", "unquote-splicing", "when", "with-syntax", "λ",
])

///|
/// The standard procedures.
fn builtin_word(word : StringView) -> Bool {
  builtin_words.contains(word)
}

///|
let builtin_words : @syntax.WordSet = @syntax.WordSet::new([
  "+", "-", "*", "/", "=", "<", ">", "<=", ">=", "#t", "abs", "acos", "angle", "append",
  "apply", "asin", "assoc", "assq", "assv", "atan", "boolean?", "caar", "cadr", "call-with-current-continuation",
  "call-with-input-file", "call-with-output-file", "call-with-values", "call/cc",
  "car", "cdddar", "cddddr", "cdr", "ceiling", "char->integer", "char-alphabetic?",
  "char-ci<=?", "char-ci<?", "char-ci=?", "char-ci>=?", "char-ci>?", "char-downcase",
  "char-lower-case?", "char-numeric?", "char-ready?", "char-upcase", "char-upper-case?",
  "char-whitespace?", "char<=?", "char<?", "char=?", "char>=?", "char>?", "char?",
  "class", "close-input-port", "close-output-port", "complex?", "cons", "cos", "current-input-port",
  "current-output-port", "define-class", "denominator", "display", "dynamic-wind",
  "eof-object?", "eq?", "equal?", "eqv?", "eval", "even?", "exact->inexact", "exact?",
  "exit-handler", "exp", "expt", "field", "floor", "for-each", "force", "gcd", "imag-part",
  "inexact->exact", "inexact?", "inherit", "init-field", "input-port?", "integer->char",
  "integer?", "interaction-environment", "interface", "lcm", "length", "list", "list->string",
  "list->vector", "list-ref", "list-tail", "list?", "load", "log", "magnitude", "make-polar",
  "make-rectangular", "make-string", "make-vector", "map", "max", "member", "memq",
  "memv", "min", "mixin", "modulo", "negative?", "newline", "not", "null-environment",
  "null?", "number->string", "number?", "numerator", "odd?", "open-input-file", "open-output-file",
  "output-port?", "override", "pair?", "peek-char", "port?", "positive?", "procedure?",
  "protect", "public", "quotient", "rational?", "rationalize", "read", "read-char",
  "real-part", "real?", "remainder", "rename", "require-for-syntax", "reverse", "round",
  "scheme-report-environment", "set-car!", "set-cdr!", "sin", "sqrt", "string", "string->list",
  "string->number", "string->symbol", "string-append", "string-ci<=?", "string-ci<?",
  "string-ci=?", "string-ci>=?", "string-ci>?", "string-copy", "string-fill!", "string-length",
  "string-ref", "string-set!", "string<=?", "string<?", "string=?", "string>=?",
  "string>?", "string?", "substring", "symbol->string", "symbol?", "tan", "transcript-off",
  "transcript-on", "truncate", "unit/sig", "values", "vector", "vector->list", "vector-fill!",
  "vector-length", "vector-ref", "vector-set!", "with-input-from-file", "with-output-to-file",
  "write", "write-char", "zero?",
])
