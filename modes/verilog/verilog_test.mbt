///|
fn first(line : String) -> (String, String?) {
  let token = @verilog.State::new().tokenize_line(line)[0]
  (line[token.start:token.end].to_owned(), token.style)
}

///|
test "based literals, exponent backtracking, directives and Unicode spans" {
  for
    (line, part, k) in [
      ("32 'sH f?XZ_!", "32 'sH f?XZ_", "number"),
      ("'b0101z", "'b0101z", "number"),
      ("8'sO7", "8'sO7", "number"),
      ("32 'd 123", "32 'd 123", "number"),
      ("236.123_763_e-12", "236.123_763_e-12", "number"),
      ("2e+3", "2", "number"),
      ("2e_", "2e_", "number"),
      ("#1.5", "#1.5", "def"),
      ("$$display", "$$display", "meta"),
      ("`ifdef X", "`ifdef", "def"),
      ("wire[2]", "wire", "keyword"),
    ] {
    assert_eq(first(line), (part, Some(k)))
  }
  assert_eq(first("😀module"), ("😀", None))
  assert_eq(@verilog.tokenize("module x;\r\n\n").length(), 3)
}

///|
test "SystemVerilog scopes, macros and configurable continued strings" {
  let st = @verilog.State::new(indent_unit=3)
  ignore(st.tokenize_line("module m;"))
  assert_eq(st.indent("x"), Some(3))
  assert_eq(st.indent("endmodule"), Some(0))
  ignore(st.tokenize_line("   `uvm_group_begin"))
  assert_eq(st.indent(""), Some(6))
  assert_eq(st.indent("`uvm_group_end"), Some(3))
  assert_eq(st.tokenize_line("/* starts")[0].style, Some("comment"))
  assert_eq(st.indent("x"), None)
  assert_eq(st.tokenize_line("*/")[0].end, 2)
  let str = @verilog.State::new(multi_line_strings=true)
  ignore(str.tokenize_line("\"open"))
  assert_eq(str.tokenize_line("still string\"")[0].style, Some("string"))
}

///|
test "TL-Verilog region switches, comments and fractional hierarchy levels" {
  let st = @verilog.State::new(tlv=true)
  ignore(st.tokenize_line("|p"))
  ignore(st.tokenize_line(" x"))
  ignore(st.tokenize_line(" >scope"))
  assert_eq(st.indent(""), Some(4))
  ignore(st.tokenize_line("\\SV"))
  assert_eq(st.tokenize_line("module x;")[0].style, Some("keyword"))
  ignore(st.tokenize_line("\\TLV"))
  assert_eq(st.tokenize_line("m4+name")[0].style, Some("tlv-m4-plus"))
  assert_eq(st.tokenize_line("/* starts")[0].style, Some("comment"))
  assert_eq(st.tokenize_line("ends */ x")[0].end, 7)
  let invalid = st.tokenize_line("!".repeat(8192) + "foo")
  assert_eq(invalid[0].end, 1)
  assert_eq(invalid[invalid.length() - 1].end, 8195)
}
