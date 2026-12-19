// The lexer cases of openseek's MoonBit tokenizer
// (editor/syntax/lang_moonbit/lexer_test.mbt), rendered by this mode. The
// differences from openseek's expectations are listed in README.md.

///|
/// One `start-end tag text` line per token, in document offsets.
fn render_tokens(source : String) -> String {
  let tokens = @moonbit.mode().tokenizer().tokenize(source)
  let rendered : Array[String] = []
  let mut line_start = 0
  for i, line in @syntax.lines(source) {
    for token in tokens[i] {
      let text = line[token.start:token.end].to_owned()
      rendered.push(
        "\{line_start + token.start}-\{line_start + token.end} \{token.tag} \{text}",
      )
    }
    line_start += line.length() + 1
  }
  rendered.join("\n")
}

///|
/// Several one-line sources, each under a `> source` heading.
fn render_each(sources : Array[String]) -> String {
  sources.map(source => "> \{source}\n\{render_tokens(source)}").join("\n")
}

///|
test "openseek: compiler keywords and ordinary spellings" {
  let words = [
    "extenum", "enumview", "readonly", "throw", "letrec", "and", "proof_assert",
    "proof_let", "nocancel", "package", "_",
  ]
  inspect(
    render_each(
      words.iter().flat_map(word => [word, "\{word}_value"].iter()).collect(),
    ),
    content=(
      #|> extenum
      #|0-7 keyword extenum
      #|> extenum_value
      #|0-13 variable extenum_value
      #|> enumview
      #|0-8 keyword enumview
      #|> enumview_value
      #|0-14 variable enumview_value
      #|> readonly
      #|0-8 keyword readonly
      #|> readonly_value
      #|0-14 variable readonly_value
      #|> throw
      #|0-5 keyword throw
      #|> throw_value
      #|0-11 variable throw_value
      #|> letrec
      #|0-6 keyword letrec
      #|> letrec_value
      #|0-12 variable letrec_value
      #|> and
      #|0-3 keyword and
      #|> and_value
      #|0-9 variable and_value
      #|> proof_assert
      #|0-12 keyword proof_assert
      #|> proof_assert_value
      #|0-18 variable proof_assert_value
      #|> proof_let
      #|0-9 keyword proof_let
      #|> proof_let_value
      #|0-15 variable proof_let_value
      #|> nocancel
      #|0-8 keyword nocancel
      #|> nocancel_value
      #|0-14 variable nocancel_value
      #|> package
      #|0-7 keyword package
      #|> package_value
      #|0-13 variable package_value
      #|> _
      #|0-1 keyword _
      #|> __value
      #|0-7 variable __value
    ),
  )
  // Reserved words still lex as identifiers; removed aliases are not keywords.
  inspect(
    render_each(["not", "typealias", "traitalias", "fnalias", "await", "module"]),
    content=(
      #|> not
      #|0-3 variable not
      #|> typealias
      #|0-9 variable typealias
      #|> traitalias
      #|0-10 variable traitalias
      #|> fnalias
      #|0-7 variable fnalias
      #|> await
      #|0-5 variable await
      #|> module
      #|0-6 variable module
    ),
  )
}

///|
test "openseek: numeric literals and their boundaries follow the compiler lexer" {
  inspect(
    render_each([
      "0", "123_456", "42U", "42L", "42UL", "42N", "0xFFN", "0o77UL", "0b101N", "1.",
      "1.F", "3.14e-2F", "1.0e1_0", "0x1.fp+3", "0x1.p-2F", "0XAB.CDp1_2", "0x1.",
    ]),
    content=(
      #|> 0
      #|0-1 number 0
      #|> 123_456
      #|0-7 number 123_456
      #|> 42U
      #|0-3 number 42U
      #|> 42L
      #|0-3 number 42L
      #|> 42UL
      #|0-4 number 42UL
      #|> 42N
      #|0-3 number 42N
      #|> 0xFFN
      #|0-5 number 0xFFN
      #|> 0o77UL
      #|0-6 number 0o77UL
      #|> 0b101N
      #|0-6 number 0b101N
      #|> 1.
      #|0-2 number 1.
      #|> 1.F
      #|0-3 number 1.F
      #|> 3.14e-2F
      #|0-8 number 3.14e-2F
      #|> 1.0e1_0
      #|0-7 number 1.0e1_0
      #|> 0x1.fp+3
      #|0-8 number 0x1.fp+3
      #|> 0x1.p-2F
      #|0-8 number 0x1.p-2F
      #|> 0XAB.CDp1_2
      #|0-11 number 0XAB.CDp1_2
      #|> 0x1.
      #|0-4 number 0x1.
    ),
  )
  inspect(
    render_each(
      ["..", "..=", "..<", "..<=", "...", ">..", ">=.."].map(op => "1\{op}2"),
    ),
    content=(
      #|> 1..2
      #|0-1 number 1
      #|1-3 operator ..
      #|3-4 number 2
      #|> 1..=2
      #|0-1 number 1
      #|1-4 operator ..=
      #|4-5 number 2
      #|> 1..<2
      #|0-1 number 1
      #|1-4 operator ..<
      #|4-5 number 2
      #|> 1..<=2
      #|0-1 number 1
      #|1-5 operator ..<=
      #|5-6 number 2
      #|> 1...2
      #|0-1 number 1
      #|1-4 operator ...
      #|4-5 number 2
      #|> 1>..2
      #|0-1 number 1
      #|1-4 operator >..
      #|4-5 number 2
      #|> 1>=..2
      #|0-1 number 1
      #|1-5 operator >=..
      #|5-6 number 2
    ),
  )
  inspect(
    render_each(["0x1..=2", "tuple.0.1", "1ULL 0x_FF 1e3"]),
    content=(
      #|> 0x1..=2
      #|0-3 number 0x1
      #|3-6 operator ..=
      #|6-7 number 2
      #|> tuple.0.1
      #|0-5 variable tuple
      #|5-6 punctuation .
      #|6-7 number 0
      #|7-8 punctuation .
      #|8-9 number 1
      #|> 1ULL 0x_FF 1e3
      #|0-3 number 1UL
      #|3-4 type L
      #|5-6 number 0
      #|6-10 variable x_FF
      #|11-12 number 1
      #|12-14 variable e3
    ),
  )
}

///|
test "openseek: regex text resumes after nested string interpolation" {
  inspect(
    render_each([
      (
        #|re"^\{f("x")}\w+$"
      ),
      (
        #|re"unfinished
      ),
    ]),
    content=(
      #|> re"^\{f("x")}\w+$"
      #|0-4 regexp re"^
      #|4-6 escape \{
      #|6-7 function f
      #|7-8 punctuation (
      #|8-11 string "x"
      #|11-12 punctuation )
      #|12-15 escape }\w
      #|15-18 regexp +$"
      #|> re"unfinished
      #|0-13 regexp re"unfinished
    ),
  )
}

///|
test "openseek: literal escapes consume their full spelling" {
  inspect(
    render_each([
      (
        #|"\x41\u0042\u{1F31F}\o101
      ),
      (
        #|b"\x41\u0042\u{1F31F}\o101
      ),
      (
        #|$|\x41\u0042\u{1F31F}\o101
      ),
      (
        #|#|\u{41}\{x}
      ),
      (
        #|'\u{1F31F}' b'\x41'
      ),
    ]),
    content=(
      #|> "\x41\u0042\u{1F31F}\o101
      #|0-1 string "
      #|1-25 escape \x41\u0042\u{1F31F}\o101
      #|> b"\x41\u0042\u{1F31F}\o101
      #|0-2 string b"
      #|2-26 escape \x41\u0042\u{1F31F}\o101
      #|> $|\x41\u0042\u{1F31F}\o101
      #|0-2 string $|
      #|2-26 escape \x41\u0042\u{1F31F}\o101
      #|> #|\u{41}\{x}
      #|0-12 string #|\u{41}\{x}
      #|> '\u{1F31F}' b'\x41'
      #|0-11 string '\u{1F31F}'
      #|12-19 string b'\x41'
    ),
  )
}

///|
test "openseek: call lookahead respects keywords constructors and member names" {
  inspect(
    render_each([
      "fn parse(x : Int) { parse ? (x) }", "@pkg.match!() extend () Some(1) if (ok)",
      "obj.let value~ value~~ fn_name // call()", "1..match",
    ]),
    content=(
      #|> fn parse(x : Int) { parse ? (x) }
      #|0-2 keyword fn
      #|3-8 function+declaration parse
      #|8-9 punctuation (
      #|9-10 variable x
      #|11-12 punctuation :
      #|13-16 type+builtin Int
      #|16-17 punctuation )
      #|18-19 punctuation {
      #|20-25 function parse
      #|26-27 operator ?
      #|28-29 punctuation (
      #|29-30 variable x
      #|30-31 punctuation )
      #|32-33 punctuation }
      #|> @pkg.match!() extend () Some(1) if (ok)
      #|0-4 meta @pkg
      #|4-5 punctuation .
      #|5-10 function match
      #|10-11 operator !
      #|11-13 punctuation ()
      #|14-20 function extend
      #|21-23 punctuation ()
      #|24-28 type+builtin Some
      #|28-29 punctuation (
      #|29-30 number 1
      #|30-31 punctuation )
      #|32-34 keyword if
      #|35-36 punctuation (
      #|36-38 variable ok
      #|38-39 punctuation )
      #|> obj.let value~ value~~ fn_name // call()
      #|0-3 variable obj
      #|3-4 punctuation .
      #|4-7 property let
      #|8-14 attribute value~
      #|15-21 attribute value~
      #|21-22 operator ~
      #|23-30 variable fn_name
      #|31-40 comment // call()
      #|> 1..match
      #|0-1 number 1
      #|1-3 operator ..
      #|3-8 keyword match
    ),
  )
}

///|
test "openseek: package paths attributes and Unicode identifiers keep token boundaries" {
  inspect(
    render_each([
      "@my-org/core-utils.run() @pkg/", "#doc.ui(value)", "let\u{3000}值🌟 = A值 + 🌟x2; ∀ ∃ → $",
    ]),
    content=(
      #|> @my-org/core-utils.run() @pkg/
      #|0-18 meta @my-org/core-utils
      #|18-19 punctuation .
      #|19-22 function run
      #|22-24 punctuation ()
      #|25-29 meta @pkg
      #|29-30 operator /
      #|> #doc.ui(value)
      #|0-7 meta #doc.ui
      #|7-8 punctuation (
      #|8-13 variable value
      #|13-14 punctuation )
      #|> let　值🌟 = A值 + 🌟x2; ∀ ∃ → $
      #|0-3 keyword let
      #|4-7 variable+declaration 值🌟
      #|8-9 operator =
      #|10-12 type A值
      #|13-14 operator +
      #|15-19 variable 🌟x2
      #|19-20 punctuation ;
      #|21-22 operator ∀
      #|23-24 operator ∃
      #|25-26 operator →
      #|27-28 punctuation $
    ),
  )
}

///|
test "openseek: fixture errors.mbt token stream" {
  inspect(
    render_tokens(
      (
        #|///|
        #|suberror FixtureError String
        #|
        #|///|
        #|fn risky_step(flag : Bool) -> Int raise FixtureError {
        #|  if flag {
        #|    raise FixtureError("fixture failure")
        #|  }
        #|  1
        #|}
      ),
    ),
    content=(
      #|0-4 comment+doc ///|
      #|5-13 keyword suberror
      #|14-26 type+declaration FixtureError
      #|27-33 type+builtin String
      #|35-39 comment+doc ///|
      #|40-42 keyword fn
      #|43-53 function+declaration risky_step
      #|53-54 punctuation (
      #|54-58 variable flag
      #|59-60 punctuation :
      #|61-65 type+builtin Bool
      #|65-66 punctuation )
      #|67-69 operator ->
      #|70-73 type+builtin Int
      #|74-79 keyword raise
      #|80-92 type FixtureError
      #|93-94 punctuation {
      #|97-99 keyword if
      #|100-104 variable flag
      #|105-106 punctuation {
      #|111-116 keyword raise
      #|117-129 type FixtureError
      #|129-130 punctuation (
      #|130-147 string "fixture failure"
      #|147-148 punctuation )
      #|151-152 punctuation }
      #|155-156 number 1
      #|157-158 punctuation }
    ),
  )
}

///|
test "openseek: string interpolation and escapes" {
  inspect(
    render_tokens(
      (
        #|let s = "count \{n + 1} done\n"
      ),
    ),
    content=(
      #|0-3 keyword let
      #|4-5 variable+declaration s
      #|6-7 operator =
      #|8-15 string "count 
      #|15-17 escape \{
      #|17-18 variable n
      #|19-20 operator +
      #|21-22 number 1
      #|22-23 escape }
      #|23-28 string  done
      #|28-30 escape \n
      #|30-31 string "
    ),
  )
}

///|
test "openseek: line-local modes track nested interpolation braces" {
  inspect(
    render_tokens(
      (
        #|let s = "\{{ "x": 1 }}"
      ),
    ),
    content=(
      #|0-3 keyword let
      #|4-5 variable+declaration s
      #|6-7 operator =
      #|8-9 string "
      #|9-11 escape \{
      #|11-12 punctuation {
      #|13-16 string "x"
      #|16-17 punctuation :
      #|18-19 number 1
      #|20-21 punctuation }
      #|21-22 escape }
      #|22-23 string "
    ),
  )
}

///|
test "openseek: multiline string lines" {
  inspect(
    render_tokens(
      (
        #|let text =
        #|  #|plain "line"
        #|  $|sum \{1 + 2} tail
      ),
    ),
    content=(
      #|0-3 keyword let
      #|4-8 variable+declaration text
      #|9-10 operator =
      #|13-27 string #|plain "line"
      #|30-36 string $|sum 
      #|36-38 escape \{
      #|38-39 number 1
      #|40-41 operator +
      #|42-43 number 2
      #|43-44 escape }
      #|44-49 string  tail
    ),
  )
}

///|
test "openseek: doc comments attributes numbers and package refs" {
  inspect(
    render_tokens(
      (
        #|///| Doc heading
        #|#external("js", "x")
        #|// plain comment
        #|let mask = 0xFF_a0 + 0b1010 + 3.14e-2 + 42U
        #|let v = @core.Range(1, 2)
      ),
    ),
    content=(
      #|0-16 comment+doc ///| Doc heading
      #|17-26 meta #external
      #|26-27 punctuation (
      #|27-31 string "js"
      #|31-32 punctuation ,
      #|33-36 string "x"
      #|36-37 punctuation )
      #|38-54 comment // plain comment
      #|55-58 keyword let
      #|59-63 variable+declaration mask
      #|64-65 operator =
      #|66-73 number 0xFF_a0
      #|74-75 operator +
      #|76-82 number 0b1010
      #|83-84 operator +
      #|85-92 number 3.14e-2
      #|93-94 operator +
      #|95-98 number 42U
      #|99-102 keyword let
      #|103-104 variable+declaration v
      #|105-106 operator =
      #|107-112 meta @core
      #|112-113 punctuation .
      #|113-118 type Range
      #|118-119 punctuation (
      #|119-120 number 1
      #|120-121 punctuation ,
      #|122-123 number 2
      #|123-124 punctuation )
    ),
  )
}

///|
test "openseek: tokenization ignores incoming state and resets at line end" {
  // An unterminated string does not reach the next line: MoonBit strings
  // never span lines, so every line ends in the initial state.
  let source =
    #|let s = "open
    #|let t = 1
  let tokenizer = @moonbit.mode().tokenizer()
  let (_, states) = tokenizer.tokenize_lines(@syntax.lines(source)[:], Abort)
  for state in states {
    assert_eq(state, tokenizer.initial)
  }
  inspect(
    render_tokens(source),
    content=(
      #|0-3 keyword let
      #|4-5 variable+declaration s
      #|6-7 operator =
      #|8-13 string "open
      #|14-17 keyword let
      #|18-19 variable+declaration t
      #|20-21 operator =
      #|22-23 number 1
    ),
  )
}

///|
test "openseek: word classification distinguishes keywords from identifiers" {
  inspect(
    render_tokens(
      "let letter = true; let trueish = self selfless; typealias Type",
    ),
    content=(
      #|0-3 keyword let
      #|4-10 variable+declaration letter
      #|11-12 operator =
      #|13-17 keyword true
      #|17-18 punctuation ;
      #|19-22 keyword let
      #|23-30 variable+declaration trueish
      #|31-32 operator =
      #|33-37 variable+builtin self
      #|38-46 variable selfless
      #|46-47 punctuation ;
      #|48-57 variable typealias
      #|58-62 type Type
    ),
  )
}

///|
test "openseek: defer and errdefer classify as keywords" {
  inspect(
    render_tokens("defer close(); errdefer rollback(); let deferred = 1"),
    content=(
      #|0-5 keyword defer
      #|6-11 function close
      #|11-14 punctuation ();
      #|15-23 keyword errdefer
      #|24-32 function rollback
      #|32-35 punctuation ();
      #|36-39 keyword let
      #|40-48 variable+declaration deferred
      #|49-50 operator =
      #|51-52 number 1
    ),
  )
}

///|
test "openseek: emoji identifiers preserve UTF-16 offsets" {
  inspect(
    render_tokens("🌟"),
    content=(
      #|0-2 variable 🌟
    ),
  )
}

///|
test "openseek: extend and var classify as keywords" {
  inspect(
    render_tokens("extend trait Show for Int; var total = 0"),
    content=(
      #|0-6 keyword extend
      #|7-12 keyword trait
      #|13-17 type+declaration Show
      #|18-21 keyword for
      #|22-25 type+builtin Int
      #|25-26 punctuation ;
      #|27-30 keyword var
      #|31-36 variable total
      #|37-38 operator =
      #|39-40 number 0
    ),
  )
}

///|
test "openseek: import classifies as a keyword in script import blocks" {
  inspect(
    render_tokens("import { \"moonbitlang/async\" }"),
    content=(
      #|0-6 keyword import
      #|7-8 punctuation {
      #|9-28 string "moonbitlang/async"
      #|29-30 punctuation }
    ),
  )
}

///|
test "openseek: lexscan and lexmatch classify as keywords" {
  inspect(
    render_tokens("lexscan lexmatch; let lexer = 0"),
    content=(
      #|0-7 keyword lexscan
      #|8-16 keyword lexmatch
      #|16-17 punctuation ;
      #|18-21 keyword let
      #|22-27 variable+declaration lexer
      #|28-29 operator =
      #|30-31 number 0
    ),
  )
}
