///|
/// GNU Octave (and the MATLAB language it shares) as a `Mode[State]`.
///
/// The state is the depth of open block comments. A block comment opens
/// with a line holding only `%{` or `#{` and closes with a line holding
/// only `%}` or `#}`; block comments nest. Everything else ends at a line
/// end.
///
/// Within a line, `'` after a value is the transpose operator and anywhere
/// else opens a string; the names `function` defines are declarations.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("octave", initial=State(0), tokenize_line~)
}

///|
/// The Octave mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let constant : @syntax.Tag = variable.add(Builtin).add(Readonly)

///|
fn is_keyword(word : StringView) -> Bool {
  word
  is ("break"
  | "case"
  | "catch"
  | "classdef"
  | "continue"
  | "do"
  | "else"
  | "elseif"
  | "end"
  | "end_try_catch"
  | "end_unwind_protect"
  | "endclassdef"
  | "endenumeration"
  | "endevents"
  | "endfor"
  | "endfunction"
  | "endif"
  | "endmethods"
  | "endparfor"
  | "endproperties"
  | "endswitch"
  | "endwhile"
  | "enumeration"
  | "events"
  | "for"
  | "function"
  | "global"
  | "if"
  | "methods"
  | "otherwise"
  | "parfor"
  | "persistent"
  | "pkg"
  | "properties"
  | "return"
  | "switch"
  | "try"
  | "until"
  | "unwind_protect"
  | "unwind_protect_cleanup"
  | "while")
}

///|
/// Functions the language provides (a common subset), or constants.
fn builtin(word : StringView) -> @syntax.Tag? {
  match word {
    "NaN" | "nan" | "Inf" | "inf" | "NA" => Some(number)
    "pi"
    | "eps"
    | "true"
    | "false"
    | "realmax"
    | "realmin"
    | "intmax"
    | "intmin" => Some(constant)
    "abs"
    | "acos"
    | "all"
    | "any"
    | "arrayfun"
    | "asin"
    | "atan"
    | "atan2"
    | "ceil"
    | "cell"
    | "cellfun"
    | "clear"
    | "cos"
    | "cosh"
    | "cov"
    | "cumsum"
    | "det"
    | "diag"
    | "disp"
    | "eig"
    | "error"
    | "eval"
    | "exp"
    | "expm"
    | "eye"
    | "fft"
    | "find"
    | "fliplr"
    | "flipud"
    | "floor"
    | "fprintf"
    | "grid"
    | "ifft"
    | "input"
    | "inv"
    | "isempty"
    | "ismember"
    | "isnan"
    | "length"
    | "legend"
    | "linspace"
    | "log"
    | "log10"
    | "logm"
    | "max"
    | "mean"
    | "mesh"
    | "meshgrid"
    | "min"
    | "mod"
    | "norm"
    | "num2str"
    | "numel"
    | "ones"
    | "plot"
    | "printf"
    | "prod"
    | "rand"
    | "rank"
    | "rem"
    | "repmat"
    | "reshape"
    | "round"
    | "sign"
    | "sin"
    | "sinh"
    | "size"
    | "sort"
    | "sprintf"
    | "sqrt"
    | "sqrtm"
    | "std"
    | "strcat"
    | "struct"
    | "sum"
    | "tan"
    | "text"
    | "title"
    | "trace"
    | "warning"
    | "xlabel"
    | "ylabel"
    | "zeros" => Some(function.add(Builtin))
    _ => None
  }
}

///|
/// Where a line stands on a block comment marker: `1` for a line of only
/// `%{` or `#{`, `-1` for `%}` or `#}`, else `0`.
fn block_marker(line : StringView) -> Int32 {
  lexmatch line {
    re"^[ \t]*[%#][{][ \t]*$" => 1
    re"^[ \t]*[%#][}][ \t]*$" => -1
    _ => 0
  }
}

///|
/// What the next identifier means after `function`.
priv enum Expect {
  Nothing
  /// Before the function's name: outputs come first, before `=`.
  FunctionName
}

///|
/// The depth of open block comments at a line start.
#derive(Eq, Hash, Debug)
struct State(Int32)

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  State(tokenize_depth(line, state.0, sink))
}

///|
fn tokenize_depth(
  line : StringView,
  depth : Int32,
  sink : @syntax.TokenSink,
) -> Int32 {
  let marker = block_marker(line)
  if depth > 0 || marker == 1 {
    sink.push(0, line.length(), comment)
    return depth + marker
  }
  let mut expect = Nothing
  // Whether the token before is a value, after which `'` transposes.
  let mut value = false
  for at = 0, view = line {
    if value && view is ['\'', ..] {
      sink.push(at, at + 1, operator)
      continue at + 1, view[1:]
    }
    value = false
    lexmatch view {
      re"^$" => break depth
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^(?:[%#]|\.\.\.).*" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, comment)
        continue end, rest
      }
      (re"^\.'", after=rest) => {
        value = true
        sink.push(at, at + 2, operator)
        continue at + 2, rest
      }
      (re"^['\"]", after=_) => {
        value = true
        let end = quoted(line, at, line[at], sink)
        continue end, line[end:]
      }
      (
        re"^(?:0[xX][0-9a-fA-F]+|(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eEdD][+\-]?[0-9]+)?)[ij]?" as s,
        after=rest,
      ) => {
        value = true
        // `1./x`, `2.^n`, `3.'`: the dot belongs to the elementwise operator.
        let size = if s is [.., '.'] &&
          rest is ['*' | '/' | '\\' | '^' | '\'', ..] {
          s.length() - 1
        } else {
          s.length()
        }
        let end = at + size
        sink.push(at, end, number)
        continue end, line[end:]
      }
      (re"^[A-Za-z_][A-Za-z0-9_]*" as s, after=rest) => {
        let end = at + s.length()
        if is_keyword(s) {
          sink.push(at, end, keyword)
          expect = if s == "function" { FunctionName } else { Nothing }
          // `x(end)'` transposes.
          value = s == "end"
          continue end, rest
        }
        value = true
        if expect is FunctionName {
          let output = lexmatch rest {
            (re"^[ \t]*=[^=]", after=_) => true
            (re"^[ \t]*[,\]]", after=_) => true
            _ => false
          }
          if output {
            sink.push(at, end, variable)
          } else {
            sink.push(at, end, function.add(Declaration))
            expect = Nothing
          }
          continue end, rest
        }
        sink.push(at, end, builtin(s).unwrap_or(variable))
        continue end, rest
      }
      (re"^[)\]}]", after=rest) => {
        value = true
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^[(\[{,;]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (
        re"^(?:==|~=|!=|<=|>=|&&|\|\||\+\+|--|[+\-*/\\^]=|\.[*/\\^]|[+\-*/\\^<>=&|~!@:.])" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, operator)
        continue end, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        sink.push(at, end, invalid)
        continue end, rest
      }
    }
  }
}

///|
/// Write the string that opens with `q` at `start` and return its end.
/// A doubled quote stands for itself; double-quoted strings also take
/// backslash escapes. A string still open at the line end is invalid.
fn quoted(
  line : StringView,
  start : Int32,
  q : UInt16,
  sink : @syntax.TokenSink,
) -> Int32 {
  guard string_end(line, start, q) is Some(end) else {
    sink.push(start, line.length(), invalid)
    return line.length()
  }
  let mut run = start
  for i = start + 1; i < end - 1; {
    let c = line[i]
    if c == q || (q == '"' && c == '\\') {
      sink.push(run, i, string)
      sink.push(i, i + 2, escape)
      run = i + 2
      continue i + 2
    }
    continue i + 1
  }
  sink.push(run, end, string)
  end
}

///|
/// Where the string opening with `q` at `start` ends, after its closing
/// quote, or `None` when the line ends first.
fn string_end(line : StringView, start : Int32, q : UInt16) -> Int32? {
  for i = start + 1; i < line.length(); {
    let c = line[i]
    if c == q {
      if i + 1 < line.length() && line[i + 1] == q {
        continue i + 2
      }
      return Some(i + 1)
    }
    if q == '"' && c == '\\' && i + 1 < line.length() {
      continue i + 2
    }
    continue i + 1
  }
  None
}
