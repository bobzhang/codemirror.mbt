// Compare the native APL, Brainfuck, Forth, Factor, GNU assembler, Z80,
// WebAssembly text, MUMPS, COBOL, Eiffel, Dylan and SAS modes with the
// CodeMirror snapshots of the same samples. The intended differences are
// reviewed in each mode's README under `portable/syntax/<language>/`.

///|
/// The sample `@corpus.all_cases` gives `language`.
fn lowlevel_sample(language : String) -> String {
  for case in @corpus.all_cases {
    if case.0 == language {
      return case.1
    }
  }
  abort("no golden case for \{language}")
}

///|
test "compare/apl" (it : @test.Test) {
  it.write(compare("apl", lowlevel_sample("apl")))
  it.snapshot(filename="compare-apl.txt")
}

///|
test "compare/brainfuck" (it : @test.Test) {
  it.write(compare("brainfuck", lowlevel_sample("brainfuck")))
  it.snapshot(filename="compare-brainfuck.txt")
}

///|
test "compare/forth" (it : @test.Test) {
  it.write(compare("forth", lowlevel_sample("forth")))
  it.snapshot(filename="compare-forth.txt")
}

///|
test "compare/factor" (it : @test.Test) {
  it.write(compare("factor", lowlevel_sample("factor")))
  it.snapshot(filename="compare-factor.txt")
}

///|
test "compare/gas" (it : @test.Test) {
  it.write(compare("gas", lowlevel_sample("gas")))
  it.snapshot(filename="compare-gas.txt")
}

///|
test "compare/z80" (it : @test.Test) {
  it.write(compare("z80", lowlevel_sample("z80")))
  it.snapshot(filename="compare-z80.txt")
}

///|
test "compare/ez80" (it : @test.Test) {
  it.write(compare("ez80", lowlevel_sample("ez80")))
  it.snapshot(filename="compare-ez80.txt")
}

///|
test "compare/wast" (it : @test.Test) {
  it.write(compare("wast", lowlevel_sample("wast")))
  it.snapshot(filename="compare-wast.txt")
}

///|
test "compare/mumps" (it : @test.Test) {
  it.write(compare("mumps", lowlevel_sample("mumps")))
  it.snapshot(filename="compare-mumps.txt")
}

///|
test "compare/cobol" (it : @test.Test) {
  it.write(compare("cobol", lowlevel_sample("cobol")))
  it.snapshot(filename="compare-cobol.txt")
}

///|
test "compare/eiffel" (it : @test.Test) {
  it.write(compare("eiffel", lowlevel_sample("eiffel")))
  it.snapshot(filename="compare-eiffel.txt")
}

///|
test "compare/dylan" (it : @test.Test) {
  it.write(compare("dylan", lowlevel_sample("dylan")))
  it.snapshot(filename="compare-dylan.txt")
}

///|
test "compare/sas" (it : @test.Test) {
  it.write(compare("sas", lowlevel_sample("sas")))
  it.snapshot(filename="compare-sas.txt")
}
