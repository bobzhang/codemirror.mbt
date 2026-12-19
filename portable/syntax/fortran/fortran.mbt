///|
/// Free-form Fortran as a `Mode[State]`.
///
/// The state between lines is a string continued with `&` and whether the
/// line ended with `&` inside a declaration's list of names, so that
/// `integer :: a, &` declares the names on the next line too.
///
/// Keywords are case-insensitive. The name after `program`, `module`,
/// `subroutine`, `function` and `type` is a declaration, as are the names
/// a type declaration statement declares (`real(8) :: x = 1.5d0`).
/// Intrinsic procedures are built-in functions, the name after `call` is a
/// function, a name after `%` is a component, `.eq.` and the other dotted
/// operators are operators and `.true.` and `.false.` are keywords.
/// Lines starting with `#` are preprocessor directives.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "fortran",
    initial={ quote: 0, declaring: false, },
    tokenize_line~,
  )
}

///|
/// The Fortran mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What carries over a line end.
#derive(Eq, Hash, Debug)
struct State {
  /// The quote of a string continued with `&`, or 0.
  quote : UInt16
  /// The line ended with `&` in a declaration's list of names.
  declaring : Bool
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
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
/// What a lowercased word is.
priv enum Word {
  Plain
  Keyword
  /// `program`, `module` and the other keywords that name a unit.
  Unit(@syntax.Tag)
  /// A type that starts a type declaration statement.
  TypeKeyword
  Intrinsic
}

///|
fn classify(w : String) -> Word {
  match w {
    "program" | "module" | "submodule" | "block" | "interface" | "entry" =>
      Unit(variable)
    "subroutine" | "function" | "procedure" => Unit(function)
    "type" => Unit(type_)
    "extends" | "endfunction" | "endsubroutine" | "endmodule" | "endprogram" =>
      Keyword
    "abstract"
    | "accept"
    | "allocatable"
    | "allocate"
    | "array"
    | "assign"
    | "asynchronous"
    | "backspace"
    | "bind"
    | "byte"
    | "call"
    | "case"
    | "class"
    | "close"
    | "common"
    | "contains"
    | "continue"
    | "cycle"
    | "data"
    | "deallocate"
    | "decode"
    | "deferred"
    | "dimension"
    | "do"
    | "elemental"
    | "else"
    | "encode"
    | "end"
    | "endif"
    | "enumerator"
    | "equivalence"
    | "exit"
    | "external"
    | "extrinsic"
    | "final"
    | "forall"
    | "format"
    | "generic"
    | "go"
    | "goto"
    | "if"
    | "implicit"
    | "import"
    | "include"
    | "inquire"
    | "intent"
    | "intrinsic"
    | "namelist"
    | "non_intrinsic"
    | "non_overridable"
    | "none"
    | "nopass"
    | "nullify"
    | "open"
    | "optional"
    | "options"
    | "parameter"
    | "pass"
    | "pause"
    | "pointer"
    | "print"
    | "private"
    | "protected"
    | "public"
    | "pure"
    | "read"
    | "recursive"
    | "result"
    | "return"
    | "rewind"
    | "save"
    | "select"
    | "sequence"
    | "stop"
    | "target"
    | "then"
    | "to"
    | "use"
    | "value"
    | "volatile"
    | "where"
    | "while"
    | "write" => Keyword
    "c_bool"
    | "c_char"
    | "c_double"
    | "c_double_complex"
    | "c_float"
    | "c_float_complex"
    | "c_funptr"
    | "c_int"
    | "c_int16_t"
    | "c_int32_t"
    | "c_int64_t"
    | "c_int8_t"
    | "c_int_fast16_t"
    | "c_int_fast32_t"
    | "c_int_fast64_t"
    | "c_int_fast8_t"
    | "c_int_least16_t"
    | "c_int_least32_t"
    | "c_int_least64_t"
    | "c_int_least8_t"
    | "c_intmax_t"
    | "c_intptr_t"
    | "c_long"
    | "c_long_double"
    | "c_long_double_complex"
    | "c_long_long"
    | "c_ptr"
    | "c_short"
    | "c_signed_char"
    | "c_size_t"
    | "character"
    | "complex"
    | "double"
    | "integer"
    | "logical"
    | "precision"
    | "real" => TypeKeyword
    "abort"
    | "abs"
    | "access"
    | "achar"
    | "acos"
    | "adjustl"
    | "adjustr"
    | "aimag"
    | "aint"
    | "alarm"
    | "all"
    | "allocated"
    | "alog"
    | "amax"
    | "amin"
    | "amod"
    | "and"
    | "anint"
    | "any"
    | "asin"
    | "associated"
    | "atan"
    | "besj"
    | "besjn"
    | "besy"
    | "besyn"
    | "bit_size"
    | "btest"
    | "c_alert"
    | "c_associated"
    | "c_backspace"
    | "c_carriage_return"
    | "c_f_pointer"
    | "c_form_feed"
    | "c_funloc"
    | "c_horizontal_tab"
    | "c_loc"
    | "c_new_line"
    | "c_null_char"
    | "c_null_funptr"
    | "c_null_ptr"
    | "c_vertical_tab"
    | "cabs"
    | "ccos"
    | "ceiling"
    | "cexp"
    | "char"
    | "chdir"
    | "chmod"
    | "clog"
    | "cmplx"
    | "command_argument_count"
    | "conjg"
    | "cos"
    | "cosh"
    | "count"
    | "cpu_time"
    | "cshift"
    | "csin"
    | "csqrt"
    | "ctime"
    | "dabs"
    | "dacos"
    | "dasin"
    | "datan"
    | "date_and_time"
    | "dbesj"
    | "dbesjn"
    | "dbesy"
    | "dbesyn"
    | "dble"
    | "dcos"
    | "dcosh"
    | "ddim"
    | "derf"
    | "derfc"
    | "dexp"
    | "digits"
    | "dim"
    | "dint"
    | "dlog"
    | "dmax"
    | "dmin"
    | "dmod"
    | "dnint"
    | "dot_product"
    | "dprod"
    | "dsign"
    | "dsin"
    | "dsinh"
    | "dsqrt"
    | "dtan"
    | "dtanh"
    | "dtime"
    | "eoshift"
    | "epsilon"
    | "erf"
    | "erfc"
    | "etime"
    | "exp"
    | "exponent"
    | "extends_type_of"
    | "fdate"
    | "fget"
    | "fgetc"
    | "float"
    | "floor"
    | "flush"
    | "fnum"
    | "fput"
    | "fputc"
    | "fraction"
    | "fseek"
    | "fstat"
    | "ftell"
    | "gerror"
    | "get_command"
    | "get_command_argument"
    | "get_environment_variable"
    | "getarg"
    | "getcwd"
    | "getenv"
    | "getgid"
    | "getlog"
    | "getpid"
    | "getuid"
    | "gmtime"
    | "hostnm"
    | "huge"
    | "iabs"
    | "iachar"
    | "iand"
    | "iargc"
    | "ibclr"
    | "ibits"
    | "ibset"
    | "ichar"
    | "idate"
    | "idim"
    | "idint"
    | "idnint"
    | "ieor"
    | "ierrno"
    | "ifix"
    | "imag"
    | "imagpart"
    | "index"
    | "int"
    | "ior"
    | "irand"
    | "is_iostat_end"
    | "is_iostat_eor"
    | "isatty"
    | "ishft"
    | "ishftc"
    | "isign"
    | "iso_c_binding"
    | "itime"
    | "kill"
    | "kind"
    | "lbound"
    | "len"
    | "len_trim"
    | "lge"
    | "lgt"
    | "link"
    | "lle"
    | "llt"
    | "lnblnk"
    | "loc"
    | "log"
    | "long"
    | "lshift"
    | "lstat"
    | "ltime"
    | "matmul"
    | "max"
    | "maxexponent"
    | "maxloc"
    | "maxval"
    | "mclock"
    | "merge"
    | "min"
    | "minexponent"
    | "minloc"
    | "minval"
    | "mod"
    | "modulo"
    | "move_alloc"
    | "mvbits"
    | "nearest"
    | "new_line"
    | "nint"
    | "not"
    | "or"
    | "pack"
    | "perror"
    | "present"
    | "product"
    | "radix"
    | "rand"
    | "random_number"
    | "random_seed"
    | "range"
    | "realpart"
    | "rename"
    | "repeat"
    | "reshape"
    | "rrspacing"
    | "rshift"
    | "same_type_as"
    | "scale"
    | "scan"
    | "second"
    | "selected_int_kind"
    | "selected_real_kind"
    | "set_exponent"
    | "shape"
    | "short"
    | "sign"
    | "signal"
    | "sin"
    | "sinh"
    | "sleep"
    | "sngl"
    | "spacing"
    | "spread"
    | "sqrt"
    | "srand"
    | "stat"
    | "sum"
    | "symlnk"
    | "system"
    | "system_clock"
    | "tan"
    | "tanh"
    | "time"
    | "tiny"
    | "transfer"
    | "transpose"
    | "trim"
    | "ttynam"
    | "ubound"
    | "umask"
    | "unlink"
    | "unpack"
    | "verify"
    | "xor"
    | "zabs"
    | "zcos"
    | "zexp"
    | "zlog"
    | "zsin"
    | "zsqrt" => Intrinsic
    _ => Plain
  }
}

///|
/// What the next name means.
#derive(Eq)
priv enum Expect {
  Nothing
  /// A name being declared with this tag, or referred to after `end`.
  Named(@syntax.Tag)
  /// After `call`.
  Call
  /// After `use`.
  Module
}

///|
fn skip_spaces(line : StringView, pos : Int32) -> Int32 {
  let mut i = pos
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// The first non-blank code unit at or after `pos`, or 0 at the end.
fn next_char(line : StringView, pos : Int32) -> UInt16 {
  let i = skip_spaces(line, pos)
  if i < line.length() {
    line[i]
  } else {
    0
  }
}

///|
/// Whether the line's last non-blank code unit is `&`. Only called on the
/// tail of a line inside an unclosed string, where `!` is text.
fn continues(line : StringView, from : Int32) -> Bool {
  let mut last : UInt16 = 0
  for i = from; i < line.length(); i = i + 1 {
    match line[i] {
      ' ' | '\t' => ()
      c => last = c
    }
  }
  last == '&'
}

///|
/// Scan a string body from `from` to its closing `quote`. Returns the end
/// and whether the string closed.
fn string_body(
  line : StringView,
  start : Int32,
  from : Int32,
  quote : UInt16,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  let mut run = start
  let mut i = from
  while i < n {
    if line[i] == quote {
      if i + 1 < n && line[i + 1] == quote {
        sink.push(run, i, string)
        sink.push(i, i + 2, escape)
        i += 2
        run = i
        continue
      }
      sink.push(run, i + 1, string)
      return (i + 1, true)
    }
    i += 1
  }
  sink.push(run, n, string)
  (n, false)
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut pos = 0
  if state.quote != 0 {
    // A continued string resumes after the next line's optional `&`.
    let lead = skip_spaces(line, 0)
    let from = if lead < n && line[lead] == '&' { lead + 1 } else { 0 }
    if from > 0 {
      sink.push(lead, from, punctuation)
    }
    let (end, closed) = string_body(line, from, from, state.quote, sink)
    if !closed {
      return { quote: state.quote, declaring: false, }
    }
    pos = end
  }
  if state.quote == 0 && line[skip_spaces(line, 0):] is ['#', ..] {
    sink.push(skip_spaces(line, 0), n, meta)
    return { quote: 0, declaring: false, }
  }
  let mut expect = if state.declaring { Named(variable) } else { Nothing }
  // In a type declaration statement: the names after `::` or after the type
  // and its kind are declared.
  let mut declaring = state.declaring
  let mut statement_start = state.quote == 0 && !state.declaring
  let mut after_end = false
  let mut defining_type = false
  let mut depth = 0
  while pos < n {
    let c = line[pos]
    if c is (' ' | '\t') {
      pos += 1
      continue
    }
    let rest = line[pos:]
    let at_start = statement_start
    statement_start = false
    let was_end = after_end
    after_end = false
    lexmatch rest {
      (re"^!.*", after=_) => {
        sink.push(pos, n, comment)
        break
      }
      (re"^[bBoOzZ](?:'[0-9a-fA-F]*'|\"[0-9a-fA-F]*\")" as s, after=_) => {
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
        continue
      }
      (re"^['\"]", after=_) => {
        let (end, closed) = string_body(line, pos, pos + 1, c, sink)
        if !closed && continues(line, pos + 1) {
          return { quote: c, declaring: false, }
        }
        pos = end
        if expect != Named(variable) || !declaring {
          expect = Nothing
        }
        continue
      }
      (
        re"^(?:[0-9]+\.[0-9]+|[0-9]+\.?|\.[0-9]+)(?:[eEdDqQ][+\-]?[0-9]+)?(?:_[a-zA-Z0-9_]+)?" as s,
        after=_,
      ) => {
        let mut size = s.length()
        // `1.and.` is `1` then `.and.`.
        if s.has_suffix(".") &&
          line[pos + size:] is ['a'..<='z' | 'A'..<='Z', ..] {
          size -= 1
        }
        sink.push(pos, pos + size, number)
        pos += size
        // A statement label leaves the statement start in place.
        statement_start = at_start
        continue
      }
      (
        re"^\.(?:[tT][rR][uU][eE]|[fF][aA][lL][sS][eE])\.(?:_[a-zA-Z0-9_]+)?" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), keyword)
        pos += s.length()
        continue
      }
      (re"^\.[a-zA-Z]+\." as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
        continue
      }
      (re"^[a-zA-Z][a-zA-Z0-9_$]*" as s, after=_) => {
        let end = pos + s.length()
        let after_percent = pos > 0 && line[pos - 1] == '%'
        let next = next_char(line, end)
        let word = if after_percent {
          Plain
        } else {
          classify(s.to_owned().to_lower())
        }
        // `type(point) :: p` and `class(*)` use the type, `type :: point`
        // and `type point` define one.
        let word = match word {
          Unit(_) if s.to_owned().to_lower() == "type" && next == '(' =>
            TypeKeyword
          Unit(_) if s.to_owned().to_lower() == "procedure" && next == '(' =>
            Keyword
          w => w
        }
        match word {
          Unit(_) if !was_end && next is (',' | ':') => {
            // `type, extends(base) :: point`: the name follows `::`.
            sink.push(pos, end, keyword)
            defining_type = true
            pos = end
            continue
          }
          Unit(tag) => {
            sink.push(pos, end, keyword)
            expect = if was_end {
              Named(tag)
            } else if tag == variable {
              Named(variable.add(Declaration))
            } else {
              Named(tag.add(Declaration))
            }
            pos = end
            continue
          }
          TypeKeyword => {
            sink.push(pos, end, type_.add(Builtin))
            if at_start || expect == Nothing {
              declaring = true
              let lower = s.to_owned().to_lower()
              expect = if next == '(' && lower is ("type" | "class") {
                // `type(point)`: the name in parentheses is a type.
                Named(type_)
              } else if next is ('(' | ',' | '*' | ':') {
                Nothing
              } else {
                Named(variable)
              }
            }
            pos = end
            continue
          }
          Keyword => {
            sink.push(pos, end, keyword)
            let lower = s.to_owned().to_lower()
            after_end = lower == "end"
            expect = match lower {
              "call" => Call
              "use" => Module
              "precision" if declaring => Named(variable)
              _ => Nothing
            }
            pos = end
            continue
          }
          _ => ()
        }
        let keyword_argument = depth > 0 &&
          next == '=' &&
          !line[skip_spaces(line, end):].has_prefix("==")
        let tag = match expect {
          _ if keyword_argument => variable
          Named(tag) if tag == variable && declaring && depth == 0 =>
            variable.add(Declaration)
          Named(tag) if tag != variable => tag
          Call if word is Intrinsic => function.add(Builtin)
          Call => function
          Module => variable
          _ if word is Intrinsic => function.add(Builtin)
          _ if after_percent => property
          _ => variable
        }
        if !(expect == Named(variable) && declaring && depth > 0) {
          expect = Nothing
        }
        sink.push(pos, end, tag)
        pos = end
        continue
      }
      (re"^::", after=_) => {
        sink.push(pos, pos + 2, punctuation)
        pos += 2
        if defining_type {
          expect = Named(type_.add(Declaration))
        } else if declaring {
          expect = Named(variable)
        }
        continue
      }
      (re"^(?:\*\*|//|==|/=|<=|>=|=>|[+\-*/=<>])" as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
        if !(declaring && depth > 0) {
          expect = Nothing
        }
        continue
      }
      (re"^[(\[]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        depth += 1
        continue
      }
      (re"^[)\]]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if depth > 0 {
          depth -= 1
        }
        // `real(8) x`: the names follow the kind.
        if declaring && depth == 0 && expect == Nothing {
          expect = Named(variable)
        }
        continue
      }
      (re"^,", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if declaring && depth == 0 {
          expect = Named(variable)
        }
        continue
      }
      (re"^;", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        declaring = false
        expect = Nothing
        statement_start = true
        continue
      }
      (re"^&", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        let after = skip_spaces(line, pos)
        if after >= n || line[after] == '!' {
          // The statement continues on the next line.
          sink.push(after, n, comment)
          return {
            quote: 0,
            declaring: declaring && expect == Named(variable),
          }
        }
        continue
      }
      _ => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if !(declaring && depth > 0) {
          expect = Nothing
        }
        continue
      }
    }
  }
  { quote: 0, declaring: false, }
}
