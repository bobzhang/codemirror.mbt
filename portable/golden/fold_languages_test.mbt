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
      LineComments => "LineComments"
      Region => "Region"
      Indentation => "Indentation"
      Heading => "Heading"
      Declaration => "Declaration"
      String => "String"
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
    content=(
      #|Declaration 0:8-4:0
    ),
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

///|
test "regions in each language's own markers" {
  inspect(
    ranges("javascript", "// #region setup\nlet a = 1\n// #endregion"),
    content="Region 0:16-2:13",
  )
  inspect(
    ranges("csharp", "#region Fields\nint a;\n#endregion"),
    content="Region 0:14-2:10",
  )
  inspect(
    ranges("cpp", "#pragma region A\nint a;\n#pragma endregion"),
    content="Region 0:16-2:17",
  )
  inspect(
    ranges("python", "# region\nx = 1\n# endregion"),
    content="Region 0:8-2:11",
  )
  // Not in a string.
  inspect(ranges("python", "s = '''\n# region\n'''\n# endregion"), content="")
}

///|
test "MoonBit: runs of plain comments, not doc comments" {
  inspect(
    ranges(
      "moonbit",
      (
        #|// Copyright
        #|// License
        #|
        #|///|
        #|/// Doc
        #|/// more
        #|fn f() -> Unit {
        #|  // a
        #|  // b
        #|}
      ),
    ),
    content=(
      #|LineComments 0:12-1:10
      #|Declaration 6:16-9:0
      #|LineComments 7:6-8:6
    ),
  )
}

///|
test "Markdown sections, by heading level" {
  inspect(
    ranges(
      "markdown",
      (
        #|# A
        #|text
        #|## B
        #|more
        #|C
        #|=
        #|end
      ),
    ),
    content=(
      #|Heading 0:3-3:4
      #|Heading 2:4-3:4
      #|Heading 4:1-6:3
    ),
  )
  // A `#` in a fence is no heading.
  inspect(
    ranges("markdown", "# A\n```\n# not\n```\n# B\nx"),
    content=(
      #|Heading 0:3-3:3
      #|Heading 4:3-5:1
    ),
  )
}

///|
test "Python by indentation, as CodeMirror 5 folds it" {
  inspect(
    ranges("python", "def f():\n    x = 1\n\n    return x\n\ny = 2"),
    content="Indentation 0:8-3:12",
  )
}

///|
test "indentation skips comment lines, as CodeMirror 5 does" {
  inspect(
    ranges("python", "def f():\n    a()\n# disabled\n    b()\n# after"),
    content="Indentation 0:8-3:7",
  )
}

///|
test "no markers in strings, embedded languages or block comments" {
  inspect(
    ranges(
      "javascript",
      (
        #|// #region
        #|function f() {
        #|  const s = `
        #|    // #endregion
        #|  `;
        #|}
        #|// #endregion
      ),
    ),
    content=(
      #|Region 0:10-6:13
      #|Brackets 1:14-5:0
    ),
  )
  inspect(
    ranges(
      "markdown",
      (
        #|## A
        #|~~~html
        #|<!-- #region -->
        #|~~~
        #|# B
        #|<!-- #endregion -->
        #|end
      ),
    ),
    content=(
      #|Heading 0:4-3:3
      #|Heading 4:3-6:3
    ),
  )
  inspect(
    ranges("coffeescript", "###\n# region\n###\nx = 1\n# endregion"),
    content="BlockComment 0:3-2:0",
  )
  inspect(
    ranges("ruby", "=begin\n# a\n# b\n=end"),
    content="BlockComment 0:6-3:0",
  )
}

///|
test "a comment run holds only comments" {
  inspect(ranges("asn1", "-- fields\n-- value -- foo INTEGER"), content="")
  inspect(
    ranges("asn1", "-- fields\n-- value -- -- more"),
    content="LineComments 0:9-1:19",
  )
}
