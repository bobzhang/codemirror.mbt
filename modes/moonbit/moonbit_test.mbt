///|
/// Tokenize `text` line by line as "[style text]" runs (unstyled text bare).
fn tokens(text : String) -> String {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("moonbit"),
  )
  let state = @mode.start_state(mode)
  let out = []
  for line in text.split("\n") {
    let stream = @mode.StringStream::new(line.to_owned(), tab_size=4)
    let toks = []
    while !stream.eol() {
      let style = state.token(stream)
      let s = @js.str_slice(stream.string, stream.start, stream.pos)
      toks.push(
        match style {
          Some(st) => "[\{st} \{s}]"
          None => s
        },
      )
      stream.start = stream.pos
    }
    out.push(toks.join(""))
  }
  out.join("\n")
}

///|
fn indent_after(text : String) -> Int32 {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("moonbit"),
  )
  let state = @mode.start_state(mode)
  for line in text.split("\n") {
    let stream = @mode.StringStream::new(line.to_owned(), tab_size=4)
    while !stream.eol() {
      ignore(state.token(stream))
      stream.start = stream.pos
    }
  }
  state.indent("", "").unwrap_or(-1)
}

///|
test "definitions and keywords" {
  inspect(
    tokens(
      (
        #|///|
        #|pub fn[T : Show] Box::show(self : Box[T], x~ : Int, y? : String) -> Unit raise {
        #|  let mut n = 0x1F_FFL + 1.5e3 + 3
        #|  guard x is Some(v) else { return }
        #|}
      ),
    ),
    content=(
      #|[comment ///|]
      #|[keyword pub] [keyword fn][T : Show] [variable-3 Box::][def show]([builtin self] : [variable-3 Box][[variable-3 T]], [attribute x~] : [atom Int], [attribute y?] : [atom String]) [operator ->] [atom Unit] [keyword raise] {
      #|  [keyword let] [keyword mut ][def n] [operator =] [number 0x1F_FFL] [operator +] [number 1.5e3] [operator +] [number 3]
      #|  [keyword guard] [variable x] [keyword is] [builtin Some]([variable v]) [keyword else] { [keyword return] }
      #|}
    ),
  )
}

///|
test "types, attributes, packages, ranges" {
  inspect(
    tokens(
      (
        #|#deprecated
        #|struct Point { x : Double } derive(Eq)
        #|enum Shape { Circle(Double) }
        #|for i in 0..<10 { println(@json.stringify(xs[i])) }
        #|let f = x => x |> g
      ),
    ),
    content=(
      #|[meta #deprecated]
      #|[keyword struct] [def Point] { [variable x] : [atom Double] } [keyword derive]([variable-3 Eq])
      #|[keyword enum] [def Shape] { [variable-3 Circle]([atom Double]) }
      #|[keyword for] [variable i] [keyword in] [number 0][operator ..<][number 10] { [variable println]([meta @json].[variable stringify]([variable xs][[variable i]])) }
      #|[keyword let] [def f] [operator =] [variable x] [operator =>] [variable x] [operator |>] [variable g]
    ),
  )
}

///|
test "strings, chars and interpolation" {
  inspect(
    tokens(
      (
        #|let s = "a\n\{x + f("b\{1}")} c" + 'x' + '\n' + b"raw"
        #|let m =
        #|  #|raw "line" \{not}
        #|  $|hi \{ {a: 1}.a } there
        #|let t = "unterminated
        #|let u = 1
      ),
    ),
    content=(
      #|[keyword let] [def s] [operator =] [string "][string a][string-2 \n][string-2 \{][variable x] [operator +] [variable f]([string "][string b][string-2 \{][number 1][string-2 }][string "])[string-2 }][string  c][string "] [operator +] [string-2 'x'] [operator +] [string-2 '\n'] [operator +] [string b"][string raw][string "]
      #|[keyword let] [def m] [operator =]
      #|  [string #|raw "line" \{not}]
      #|  [string $|][string hi ][string-2 \{] {[variable a]: [number 1]}.[variable a] [string-2 }][string  there]
      #|[keyword let] [def t] [operator =] [string "][string unterminated]
      #|[keyword let] [def u] [operator =] [number 1]
    ),
  )
}

///|
test "indentation follows brackets" {
  inspect(indent_after("fn f() {\n  let x = [\n    1,"), content="4")
  inspect(indent_after("fn f() {\n  g(\n  )\n"), content="2")
  // Inside a string the mode passes (-1): keep the existing indentation.
  inspect(indent_after("let s = \"a {"), content="-1")
}
