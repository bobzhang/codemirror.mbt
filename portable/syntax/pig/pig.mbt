///|
/// Pig Latin as a `Mode[State]`.
///
/// Keywords, types and built-in functions are case-insensitive, matched by
/// their upper-case spelling. A name before `=` defines a relation, a name
/// after `DEFINE` a function or macro, and a name before `(` is a call.
/// Strings are single-quoted (double quotes are accepted too) and end at
/// the line end. The state is whether a `/* */` comment is open.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("pig", initial=Code, tokenize_line~)
}

///|
/// The Pig mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Whether the next line starts inside a block comment.
#derive(Eq, Hash, Debug)
enum State {
  Code
  Comment
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let builtin_type : @syntax.Tag = @syntax.Tag::new(Type).add(Builtin)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
fn words(list : String) -> Set[String] {
  Set::from_iter(list.split(" ").filter(w => w != "").map(w => w.to_owned()))
}

///|
let keywords : Set[String] = words(
  (
    #|ALL AND ARRANGE AS ASC ASSERT BY CACHE CASE COGROUP CROSS CUBE DEFINE DESC
    #|DESCRIBE DISTINCT DUMP ELSE END EQ EXEC EXPLAIN FILTER FLATTEN FOREACH FULL
    #|GENERATE GROUP GT GTE IF ILLUSTRATE IMPORT IN INNER INPUT INTO IS JOIN LEFT
    #|LIMIT LOAD LT LTE MAPREDUCE MATCHES NEQ NOT ONSCHEMA OR ORDER OTHERWISE OUTER
    #|OUTPUT PARALLEL PARTITION RANK REGISTER RETURNS RIGHT ROLLUP RUN SAMPLE SET
    #|SHIP SPLIT STDERROR STDIN STDOUT STORE STREAM THEN THROUGH UNION USING VOID
    #|WHEN
  ).replace_all(old="\n", new=" "),
)

///|
let types : Set[String] = words(
  "BOOLEAN INT LONG FLOAT DOUBLE BIGINTEGER BIGDECIMAL DATETIME CHARARRAY BYTEARRAY BAG TUPLE MAP",
)

///|
let builtins : Set[String] = words(
  (
    #|ABS ACOS ARITY ASIN ATAN AVG BAGSIZE BINSTORAGE BLOOM BUILDBLOOM CBRT CEIL
    #|CONCAT COR COS COSH COUNT COUNT_STAR COV CONSTANTSIZE CUBEDIMENSIONS DIFF
    #|DOUBLEABS DOUBLEAVG DOUBLEBASE DOUBLEMAX DOUBLEMIN DOUBLEROUND DOUBLESUM EXP
    #|FLOOR FLOATABS FLOATAVG FLOATMAX FLOATMIN FLOATROUND FLOATSUM GENERICINVOKER
    #|INDEXOF INTABS INTAVG INTMAX INTMIN INTSUM INVOKEFORDOUBLE INVOKEFORFLOAT
    #|INVOKEFORINT INVOKEFORLONG INVOKEFORSTRING INVOKER ISEMPTY JSONLOADER
    #|JSONMETADATA JSONSTORAGE LAST_INDEX_OF LCFIRST LOG LOG10 LOWER LONGABS LONGAVG
    #|LONGMAX LONGMIN LONGSUM MAX MIN MAPSIZE MONITOREDUDF NONDETERMINISTIC
    #|OUTPUTSCHEMA PIGSTORAGE PIGSTREAMING RANDOM REGEX_EXTRACT REGEX_EXTRACT_ALL
    #|REPLACE ROUND SIN SINH SIZE SQRT STRSPLIT SUBSTRING SUM STRINGCONCAT STRINGMAX
    #|STRINGMIN STRINGSIZE TAN TANH TOBAG TOKENIZE TOMAP TOP TOTUPLE TRIM TEXTLOADER
    #|TUPLESIZE UCFIRST UPPER UTF8STORAGECONVERTER
  ).replace_all(old="\n", new=" "),
)

///|
/// The rest of a quoted string from `at`, up to the closing `quote` or the
/// end of the line. `$name` is a parameter, substituted in strings too.
fn quoted(
  line : StringView,
  at : Int32,
  quote : UInt16,
  sink : @syntax.TokenSink,
) -> Int32 {
  for at = at {
    if at >= line.length() {
      break at
    }
    let c = line[at]
    if c == quote {
      sink.push(at, at + 1, string)
      break at + 1
    }
    if c == '$' {
      let n = lexmatch line[at:] {
        (re"^\$[a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) => s.length()
        _ => 0
      }
      if n > 0 {
        sink.push(at, at + n, variable)
        continue at + n
      }
    }
    if c == '\\' {
      let n = lexmatch line[at:] {
        (re"^\\(?:u[0-9a-fA-F]{4}|.)" as s, after=_) => s.length()
        _ => 1
      }
      sink.push(at, at + n, escape)
      continue at + n
    }
    let mut end = at + 1
    while end < line.length() &&
          !(line[end] == quote || line[end] is ('\\' | '$')) {
      end += 1
    }
    sink.push(at, end, string)
    continue end
  }
}

///|
/// Whether `rest` starts with `=` but not `==`, after blanks: the name
/// before it is being defined.
fn before_assignment(rest : StringView) -> Bool {
  lexmatch rest {
    (re"^[ \t]*=", after=after) => !after.has_prefix("=")
    _ => false
  }
}

///|
fn before_call(rest : StringView) -> Bool {
  lexmatch rest {
    (re"^[ \t]*\(", after=_) => true
    _ => false
  }
}

///|
fn code(line : StringView, at : Int32, sink : @syntax.TokenSink) -> State {
  // What the keyword before the current word makes of it.
  let mut after_define = false
  let mut after_parameter = false
  let mut after_using = false
  for at = at, view = line[at:] {
    lexmatch view {
      re"^$" => break Code
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^--.*" as s, after=_) => {
        sink.push(at, at + s.length(), comment)
        break Code
      }
      (re"^/[*]", after=_) =>
        match line[at + 2:].find("*/") {
          Some(i) => {
            let end = at + 2 + i + 2
            sink.push(at, end, comment)
            continue end, line[end:]
          }
          None => {
            sink.push(at, line.length(), comment)
            break Comment
          }
        }
      (re"^[\"']", after=_) => {
        sink.push(at, at + 1, string)
        let end = quoted(line, at + 1, line[at], sink)
        continue end, line[end:]
      }
      (re"^\$[a-zA-Z0-9_]+" as s, after=rest) => {
        sink.push(at, at + s.length(), variable)
        continue at + s.length(), rest
      }
      (re"^%(?:declare|default)" as s, after=rest) => {
        sink.push(at, at + s.length(), meta)
        after_parameter = true
        continue at + s.length(), rest
      }
      (
        re"^(?:[0-9]+(?:\.[0-9]*)?(?:[eE][+\-]?[0-9]+)?|\.[0-9]+(?:[eE][+\-]?[0-9]+)?)[lLfF]?" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), number)
        continue at + s.length(), rest
      }
      (re"^(?:==|!=|<=|>=|::|[=<>+\-*/%?:#])" as s, after=rest) => {
        sink.push(at, at + s.length(), operator)
        continue at + s.length(), rest
      }
      (re"^[(){}\[\],;.]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^[a-zA-Z_][a-zA-Z0-9_]*" as w, after=rest) => {
        let end = at + w.length()
        let upper = w.to_upper().to_owned()
        let defining = after_define || after_parameter
        let qualified = at > 0 && line[at - 1] == '.'
        let declared = if after_parameter { variable } else { function }
        after_parameter = false
        let used = after_using
        after_define = false
        after_using = false
        let tag = if defining {
          declared.add(Declaration)
        } else if before_assignment(rest) {
          variable.add(Declaration)
        } else if keywords.contains(upper) {
          after_define = upper == "DEFINE"
          after_using = upper == "USING"
          keyword
        } else if upper is ("TRUE" | "FALSE" | "NULL") {
          constant
        } else if types.contains(upper) {
          builtin_type
        } else if !qualified &&
          builtins.contains(upper) &&
          (used || before_call(rest)) {
          function.add(Builtin)
        } else if used || before_call(rest) {
          function
        } else {
          variable
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  match state {
    Code => code(line, 0, sink)
    Comment =>
      match line.find("*/") {
        Some(i) => {
          sink.push(0, i + 2, comment)
          code(line, i + 2, sink)
        }
        None => {
          sink.push(0, line.length(), comment)
          Comment
        }
      }
  }
}
