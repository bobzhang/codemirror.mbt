// The whole-document fold pass with real tokenizers, on what they mark
// specially: quoted names, escapes, interpolations, embedded languages.

///|
fn ranges(language : String, text : String) -> String {
  let tokenizer = @languages.tokenizer(language).unwrap()
  @fold.collect(tokenizer, text).ranges
  .map(r => {
    let kind = match r.kind {
      Brackets => "Brackets"
      BlockComment => "BlockComment"
    }
    "\{kind} \{key(r.from)}-\{key(r.to)}"
  })
  .join("\n")
}

///|
test "brackets in quoted names and escapes do not count" {
  inspect(
    ranges("json", "{\n  \"}\": 1,\n  \"x\": 2\n}"),
    content="Brackets 0:1-3:0",
  )
  inspect(
    ranges("postgres", "CREATE TABLE t (\n  \")\" int\n);"),
    content="Brackets 0:16-2:0",
  )
  inspect(
    ranges("mssql", "SELECT [a)b] FROM (\n  SELECT 1\n) t"),
    content="Brackets 0:19-2:0",
  )
  inspect(
    ranges("css", ".a\\}b {\n  color: red;\n}"),
    content="Brackets 0:7-2:0",
  )
}

///|
test "brackets in an embedded language do not count" {
  inspect(
    ranges(
      "moonbit",
      (
        #|fn f() {
        #|  // language = javascript
        #|  let js = #|const x = "}"
        #|  println(js)
        #|}
      ),
    ),
    content="Brackets 0:8-4:0",
  )
}

///|
test "a comment the tokenizer leaves does not stay open" {
  inspect(
    ranges(
      "csharp",
      (
        #|var s = $@"{1 /*
        #|*/}";
        #|Use(s);
        #|/* next
        #|*/
      ),
    ),
    content=(
      #|BlockComment 3:2-4:0
    ),
  )
}

///|
test "block comments in ASN.1, FCL and TTCN configuration" {
  for language in ["asn1", "fcl", "ttcn-cfg"] {
    assert_eq(ranges(language, "/* x\n y */"), "BlockComment 0:2-1:3")
  }
  inspect(ranges("fcl", "(* x\n y *)"), content="BlockComment 0:2-1:3")
}

///|
test "MoonBit's mode folds without a resolver too" {
  inspect(
    @fold.collect(@moonbit.mode().tokenizer(), "fn f() {\n  1\n}").ranges.length(),
    content="1",
  )
}
