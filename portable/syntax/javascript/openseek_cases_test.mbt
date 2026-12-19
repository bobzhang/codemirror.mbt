// The lexer cases of openseek's JavaScript tokenizer
// (editor/syntax/lang_javascript/lexer_test.mbt), rendered by this mode.
// The differences from openseek's expectations are listed in README.md.

///|
/// One `start-end tag text` line per token, in document offsets.
fn render_tokens(source : String) -> String {
  let tokens = @javascript.mode().tokenizer().tokenize(source)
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
test "openseek: functions strings numbers and keywords" {
  inspect(
    render_tokens(
      (
        #|// bootstrap
        #|export async function start(name) {
        #|  const greeting = 'hello ' + name;
        #|  let total = 0xFF + 1_000n + .5e3;
        #|  return new Map([[greeting, total]]);
        #|}
      ),
    ),
    content=(
      #|0-12 comment // bootstrap
      #|13-19 keyword export
      #|20-25 keyword async
      #|26-34 keyword function
      #|35-40 function+declaration start
      #|40-41 punctuation (
      #|41-45 variable+declaration name
      #|45-46 punctuation )
      #|47-48 punctuation {
      #|51-56 keyword const
      #|57-65 variable+declaration greeting
      #|66-67 operator =
      #|68-76 string 'hello '
      #|77-78 operator +
      #|79-83 variable name
      #|83-84 punctuation ;
      #|87-90 keyword let
      #|91-96 variable+declaration total
      #|97-98 operator =
      #|99-103 number 0xFF
      #|104-105 operator +
      #|106-112 number 1_000n
      #|113-114 operator +
      #|115-119 number .5e3
      #|119-120 punctuation ;
      #|123-129 keyword return
      #|130-133 keyword new
      #|134-137 function Map
      #|137-140 punctuation ([[
      #|140-148 variable greeting
      #|148-149 punctuation ,
      #|150-155 variable total
      #|155-159 punctuation ]]);
      #|160-161 punctuation }
    ),
  )
}

///|
test "openseek: block and doc comments span lines" {
  inspect(
    render_tokens(
      (
        #|/** Doc
        #| * line
        #| */
        #|/* plain
        #|comment */ var x;
      ),
    ),
    content=(
      #|0-7 comment+doc /** Doc
      #|8-15 comment+doc  * line
      #|16-19 comment+doc  */
      #|20-28 comment /* plain
      #|29-39 comment comment */
      #|40-43 keyword var
      #|44-45 variable+declaration x
      #|45-46 punctuation ;
    ),
  )
}

///|
test "openseek: template literals span lines with interpolation" {
  inspect(
    render_tokens(
      (
        #|const msg = `head ${user.name + 1}
        #|tail line`;
      ),
    ),
    content=(
      #|0-5 keyword const
      #|6-9 variable+declaration msg
      #|10-11 operator =
      #|12-18 string `head 
      #|18-20 punctuation ${
      #|20-24 variable user
      #|24-25 punctuation .
      #|25-29 property name
      #|30-31 operator +
      #|32-33 number 1
      #|33-34 punctuation }
      #|35-45 string tail line`
      #|45-46 punctuation ;
    ),
  )
}

///|
test "openseek: template state carries across lines" {
  let tokenizer = @javascript.mode().tokenizer()
  let (_, states) = tokenizer.tokenize_lines(
    @syntax.lines("const t = `open\nclose`;")[:],
    Abort,
  )
  // `states[i]` is the state before line `i`: inside the template after
  // the first line, back to the start after the second.
  assert_true(states[1] != tokenizer.initial)
  assert_eq(states[2], tokenizer.initial)
}

///|
test "openseek: lines without mode transitions keep the state" {
  let tokenizer = @javascript.mode().tokenizer()
  let (_, states) = tokenizer.tokenize_lines(
    @syntax.lines("const answer = 42;")[:],
    Abort,
  )
  assert_eq(states[1], tokenizer.initial)
}
