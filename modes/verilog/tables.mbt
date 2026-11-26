// GENERATED from mode/verilog/verilog.js. Do not edit.

///|
let is_operator_char_re : @js.RegExp = @js.RegExp::new(
  "[\\+\\-\\*\\/!~&|^%=?:<>]",
  flags="",
)

///|
let is_bracket_char_re : @js.RegExp = @js.RegExp::new("[\\[\\]{}()]", flags="")

///|
let unsigned_number_re : @js.RegExp = @js.RegExp::new("\\d[0-9_]*", flags="")

///|
let decimal_literal_re : @js.RegExp = @js.RegExp::new(
  "\\d*\\s*'s?d\\s*\\d[0-9_]*",
  flags="i",
)

///|
let binary_literal_re : @js.RegExp = @js.RegExp::new(
  "\\d*\\s*'s?b\\s*[xz01][xz01_]*",
  flags="i",
)

///|
let oct_literal_re : @js.RegExp = @js.RegExp::new(
  "\\d*\\s*'s?o\\s*[xz0-7][xz0-7_]*",
  flags="i",
)

///|
let hex_literal_re : @js.RegExp = @js.RegExp::new(
  "\\d*\\s*'s?h\\s*[0-9a-fxz?][0-9a-fxz?_]*",
  flags="i",
)

///|
let real_literal_re : @js.RegExp = @js.RegExp::new(
  "(\\d[\\d_]*(\\.\\d[\\d_]*)?E-?[\\d_]+)|(\\d[\\d_]*\\.\\d[\\d_]*)",
  flags="i",
)

///|
let closing_bracket_or_word_re : @js.RegExp = @js.RegExp::new(
  "^((`?\\w+)|[)}\\]])",
  flags="",
)

///|
let closing_bracket_re : @js.RegExp = @js.RegExp::new("[)}\\]]", flags="")

///|
let compiler_directive_regex_re : @js.RegExp = @js.RegExp::new(
  "^(`(?:ifdef|ifndef|elsif|else|endif|undef|undefineall|define|include|begin_keywords|celldefine|default|nettype|end_keywords|endcelldefine|line|nounconnected_drive|pragma|resetall|timescale|unconnected_drive))\\b",
  flags="",
)

///|
let compiler_directive_begin_regex_re : @js.RegExp = @js.RegExp::new(
  "^(`(?:ifdef|ifndef|elsif|else))\\b",
  flags="",
)

///|
let compiler_directive_end_regex_re : @js.RegExp = @js.RegExp::new(
  "^(`(?:elsif|else|endif))\\b",
  flags="",
)

///|
let tlv_ident_match_re : @js.RegExp = @js.RegExp::new(
  "^([~!@#\\$%\\^&\\*-\\+=\\?\\/\\\\\\|'\"<>]+)([\\d\\w_]*)",
  flags="",
)

///|
let tlv_first_level_indent_match_re : @js.RegExp = @js.RegExp::new(
  "^[! ]  ",
  flags="",
)

///|
let tlv_line_indentation_match_re : @js.RegExp = @js.RegExp::new(
  "^[! ] *",
  flags="",
)

///|
let tlv_comment_match_re : @js.RegExp = @js.RegExp::new(
  "^\\/[\\/\\*]",
  flags="",
)

///|
let keywords_str : String = "accept_on alias always always_comb always_ff always_latch and assert assign assume automatic before begin bind bins binsof bit break buf bufif0 bufif1 byte case casex casez cell chandle checker class clocking cmos config const constraint context continue cover covergroup coverpoint cross deassign default defparam design disable dist do edge else end endcase endchecker endclass endclocking endconfig endfunction endgenerate endgroup endinterface endmodule endpackage endprimitive endprogram endproperty endspecify endsequence endtable endtask enum event eventually expect export extends extern final first_match for force foreach forever fork forkjoin function generate genvar global highz0 highz1 if iff ifnone ignore_bins illegal_bins implements implies import incdir include initial inout input inside instance int integer interconnect interface intersect join join_any join_none large let liblist library local localparam logic longint macromodule matches medium modport module nand negedge nettype new nexttime nmos nor noshowcancelled not notif0 notif1 null or output package packed parameter pmos posedge primitive priority program property protected pull0 pull1 pulldown pullup pulsestyle_ondetect pulsestyle_onevent pure rand randc randcase randsequence rcmos real realtime ref reg reject_on release repeat restrict return rnmos rpmos rtran rtranif0 rtranif1 s_always s_eventually s_nexttime s_until s_until_with scalared sequence shortint shortreal showcancelled signed small soft solve specify specparam static string strong strong0 strong1 struct super supply0 supply1 sync_accept_on sync_reject_on table tagged task this throughout time timeprecision timeunit tran tranif0 tranif1 tri tri0 tri1 triand trior trireg type typedef union unique unique0 unsigned until until_with untyped use uwire var vectored virtual void wait wait_order wand weak weak0 weak1 while wildcard wire with within wor xnor xor"

///|
let tlv_identifier_style : Map[String, String] = {
  "|": "link",
  ">": "property",
  "$": "variable",
  "$$": "variable",
  "?$": "qualifier",
  "?*": "qualifier",
  "-": "hr",
  "/": "property",
  "/-": "property",
  "@": "variable-3",
  "@-": "variable-3",
  "@++": "variable-3",
  "@+=": "variable-3",
  "@+=-": "variable-3",
  "@--": "variable-3",
  "@-=": "variable-3",
  "%+": "tag",
  "%-": "tag",
  "%": "tag",
  ">>": "tag",
  "<<": "tag",
  "<>": "tag",
  "#": "tag",
  "^": "attribute",
  "^^": "attribute",
  "^!": "attribute",
  "*": "variable-2",
  "**": "variable-2",
  "\\": "keyword",
  "\"": "comment",
}

///|
let tlv_scope_prefix_chars : Map[String, String] = {
  "/": "beh-hier",
  ">": "beh-hier",
  "-": "phys-hier",
  "|": "pipe",
  "?": "when",
  "@": "stage",
  "\\": "keyword",
}
