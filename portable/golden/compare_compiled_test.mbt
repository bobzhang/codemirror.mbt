// Native modes for compiled, hardware and .NET-family languages against the
// CodeMirror snapshots of the same samples. The intended differences are
// reviewed in each language's `portable/syntax/<lang>/README.md`.

///|
test "compare/d" (it : @test.Test) {
  it.write(compare("d", @corpus.sample_d))
  it.snapshot(filename="compare-d.txt")
}

///|
test "compare/pascal" (it : @test.Test) {
  it.write(compare("pascal", @corpus.sample_pascal))
  it.snapshot(filename="compare-pascal.txt")
}

///|
test "compare/fortran" (it : @test.Test) {
  it.write(compare("fortran", @corpus.sample_fortran))
  it.snapshot(filename="compare-fortran.txt")
}

///|
test "compare/verilog" (it : @test.Test) {
  it.write(compare("verilog", @corpus.sample_verilog))
  it.snapshot(filename="compare-verilog.txt")
}

///|
test "compare/vhdl" (it : @test.Test) {
  it.write(compare("vhdl", @corpus.sample_vhdl))
  it.snapshot(filename="compare-vhdl.txt")
}

///|
test "compare/crystal" (it : @test.Test) {
  it.write(compare("crystal", @corpus.sample_crystal))
  it.snapshot(filename="compare-crystal.txt")
}

///|
test "compare/groovy" (it : @test.Test) {
  it.write(compare("groovy", @corpus.sample_groovy))
  it.snapshot(filename="compare-groovy.txt")
}

///|
test "compare/haxe" (it : @test.Test) {
  it.write(compare("haxe", @corpus.sample_haxe))
  it.snapshot(filename="compare-haxe.txt")
}

///|
test "compare/hxml" (it : @test.Test) {
  it.write(compare("hxml", @corpus.sample_hxml))
  it.snapshot(filename="compare-hxml.txt")
}

///|
test "compare/protobuf" (it : @test.Test) {
  it.write(compare("protobuf", @corpus.sample_protobuf))
  it.snapshot(filename="compare-protobuf.txt")
}

///|
test "compare/powershell" (it : @test.Test) {
  it.write(compare("powershell", @corpus.sample_powershell))
  it.snapshot(filename="compare-powershell.txt")
}

///|
test "compare/vb" (it : @test.Test) {
  it.write(compare("vb", @corpus.sample_vb))
  it.snapshot(filename="compare-vb.txt")
}

///|
test "compare/vbscript" (it : @test.Test) {
  it.write(compare("vbscript", @corpus.sample_vbscript))
  it.snapshot(filename="compare-vbscript.txt")
}
