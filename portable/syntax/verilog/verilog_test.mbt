///|
fn show(source : String) -> String {
  @syntax.render(source, @verilog.mode().tokenizer().tokenize(source)[:])
}

///|
fn show_sv(source : String) -> String {
  @syntax.render(
    source,
    @verilog.mode(systemverilog=true).tokenizer().tokenize(source)[:],
  )
}

///|
test "golden sample" {
  inspect(
    show(
      (
        #|module foo #(parameter W = 8) (input wire [W-1:0] a, output reg b);
        #|  `define X 1
        #|  `ifdef X
        #|  always @(posedge clk) begin
        #|    b <= 8'hFF + 4'b1010 + 3.5e2;
        #|    $display("%d", a);
        #|  end
        #|  `endif
        #|  `uvm_object_utils_begin(foo)
        #|  `uvm_object_utils_end
        #|endmodule
      ),
    ),
    content=(
      #|1|[keyword module] [type+declaration foo] [operator #][punctuation (][keyword parameter] [variable+declaration W] [operator =] [number 8][punctuation )] [punctuation (][keyword input] [type+builtin wire] [punctuation [][variable W][operator -][number 1][punctuation :][number 0][punctuation ]] [variable+declaration a][punctuation ,] [keyword output] [type+builtin reg] [variable+declaration b][punctuation );]
      #|2|  [meta `define] [meta+declaration X] [number 1]
      #|3|  [meta `ifdef] [meta X]
      #|4|  [keyword always] [operator @][punctuation (][keyword posedge] [variable clk][punctuation )] [keyword begin]
      #|5|    [variable b] [operator <=] [number 8'hFF] [operator +] [number 4'b1010] [operator +] [number 3.5e2][punctuation ;]
      #|6|    [meta $display][punctuation (][string "%d"][punctuation ,] [variable a][punctuation );]
      #|7|  [keyword end]
      #|8|  [meta `endif]
      #|9|  [meta `uvm_object_utils_begin][punctuation (][variable foo][punctuation )]
      #|10|  [meta `uvm_object_utils_end]
      #|11|[keyword endmodule]
      #|
    ),
  )
}

///|
test "verilog constructs" {
  inspect(
    show(
      (
        #|`timescale 1ns/1ps
        #|`include "defs.vh"
        #|`include <lib.vh>
        #|/** Doc */ /* plain */ /**/
        #|(* full_case, parallel_case *)
        #|module \top$1 (clk, rst_n, q);
        #|  input clk, rst_n;
        #|  output reg [7:0] q;
        #|  wire #5 w1, w2;
        #|  reg [7:0] mem [0:255];
        #|  integer i;
        #|  fifo #(.W(8), .D(4)) u_fifo (.clk(clk), .din(q), .dout());
        #|  and g1 (w1, clk, rst_n);
        #|  function automatic [7:0] inc;
        #|    input [7:0] x;
        #|    inc = x + 8'sd1;
        #|  endfunction
        #|  task send(input integer n);
        #|    #10 q = 'h1F; #(2) q = 12 'o7_7;
        #|  endtask
        #|  always @(*) q = {4{1'b0}};
        #|  always @* if (q == 8'bxx_zz) q <= \top$1 .q; else q <= 32'D1_000;
        #|  initial $monitor("t=%0t \"q\" %h\n", $time, q[3 +: 4]);
        #|  `define MAX(a, b) ((a) > (b) ? (a) : (b)) \
        #|    // continued
        #|  assign w1 = `MAX(w2, 1'b1) & ~|q; // comment
        #|endmodule
      ),
    ),
    content=(
      #|1|[meta `timescale] [number 1ns][operator /][number 1ps]
      #|2|[meta `include] [string "defs.vh"]
      #|3|[meta `include] [string <lib.vh>]
      #|4|[comment+doc /** Doc */] [comment /* plain */] [comment /**/]
      #|5|[meta (* full_case, parallel_case *)]
      #|6|[keyword module] [type+declaration \top$1] [punctuation (][variable clk][punctuation ,] [variable rst_n][punctuation ,] [variable q][punctuation );]
      #|7|  [keyword input] [variable+declaration clk][punctuation ,] [variable+declaration rst_n][punctuation ;]
      #|8|  [keyword output] [type+builtin reg] [punctuation [][number 7][punctuation :][number 0][punctuation ]] [variable+declaration q][punctuation ;]
      #|9|  [type+builtin wire] [operator #][number 5] [variable+declaration w1][punctuation ,] [variable+declaration w2][punctuation ;]
      #|10|  [type+builtin reg] [punctuation [][number 7][punctuation :][number 0][punctuation ]] [variable+declaration mem] [punctuation [][number 0][punctuation :][number 255][punctuation ];]
      #|11|  [type+builtin integer] [variable+declaration i][punctuation ;]
      #|12|  [type fifo] [operator #][punctuation (.][property W][punctuation (][number 8][punctuation ),] [punctuation .][property D][punctuation (][number 4][punctuation ))] [variable+declaration u_fifo] [punctuation (.][property clk][punctuation (][variable clk][punctuation ),] [punctuation .][property din][punctuation (][variable q][punctuation ),] [punctuation .][property dout][punctuation ());]
      #|13|  [keyword and] [variable+declaration g1] [punctuation (][variable w1][punctuation ,] [variable clk][punctuation ,] [variable rst_n][punctuation );]
      #|14|  [keyword function] [keyword automatic] [punctuation [][number 7][punctuation :][number 0][punctuation ]] [function+declaration inc][punctuation ;]
      #|15|    [keyword input] [punctuation [][number 7][punctuation :][number 0][punctuation ]] [variable+declaration x][punctuation ;]
      #|16|    [variable inc] [operator =] [variable x] [operator +] [number 8'sd1][punctuation ;]
      #|17|  [keyword endfunction]
      #|18|  [keyword task] [function+declaration send][punctuation (][keyword input] [type+builtin integer] [variable+declaration n][punctuation );]
      #|19|    [operator #][number 10] [variable q] [operator =] [number 'h1F][punctuation ;] [operator #][punctuation (][number 2][punctuation )] [variable q] [operator =] [number 12 'o7_7][punctuation ;]
      #|20|  [keyword endtask]
      #|21|  [keyword always] [operator @][punctuation (][operator *][punctuation )] [variable q] [operator =] [punctuation {][number 4][punctuation {][number 1'b0][punctuation }};]
      #|22|  [keyword always] [operator @*] [keyword if] [punctuation (][variable q] [operator ==] [number 8'bxx_zz][punctuation )] [variable q] [operator <=] [variable \top$1] [punctuation .][property q][punctuation ;] [keyword else] [variable q] [operator <=] [number 32'D1_000][punctuation ;]
      #|23|  [keyword initial] [meta $monitor][punctuation (][string "t=%0t ][escape \"][string q][escape \"][string  %h][escape \n][string "][punctuation ,] [meta $time][punctuation ,] [variable q][punctuation [][number 3] [operator +:] [number 4][punctuation ]);]
      #|24|  [meta `define] [meta+declaration MAX][punctuation (][variable a][punctuation ,] [variable b][punctuation )] [punctuation ((][variable a][punctuation )] [operator >] [punctuation (][variable b][punctuation )] [operator ?] [punctuation (][variable a][punctuation )] [punctuation :] [punctuation (][variable b][punctuation ))] [meta \]
      #|25|    [comment // continued]
      #|26|  [keyword assign] [variable w1] [operator =] [meta `MAX][punctuation (][variable w2][punctuation ,] [number 1'b1][punctuation )] [operator &] [operator ~|][variable q][punctuation ;] [comment // comment]
      #|27|[keyword endmodule]
      #|
    ),
  )
}

///|
test "verilog multi-line constructs" {
  inspect(
    show(
      (
        #|/* a
        #|   b */ wire x; /** c
        #|d */
        #|(* keep =
        #|   "true" *) reg r;
        #|initial $display("one \
        #|two", x);
        #|string s = "unterminated
        #|logic class;
      ),
    ),
    content=(
      #|1|[comment /* a]
      #|2|[comment    b */] [type+builtin wire] [variable+declaration x][punctuation ;] [comment+doc /** c]
      #|3|[comment+doc d */]
      #|4|[meta (* keep =]
      #|5|[meta    "true" *)] [type+builtin reg] [variable+declaration r][punctuation ;]
      #|6|[keyword initial] [meta $display][punctuation (][string "one ][escape \]
      #|7|[string two"][punctuation ,] [variable x][punctuation );]
      #|8|[type string] [variable+declaration s] [operator =] [string "unterminated]
      #|9|[type logic] [variable+declaration class][punctuation ;]
      #|
    ),
  )
}

///|
test "systemverilog constructs" {
  inspect(
    show_sv(
      (
        #|package pkg;
        #|  typedef enum logic [1:0] {IDLE, RUN = 2'b01} state_t;
        #|  typedef struct packed { logic [7:0] a; bit b; } pair_t;
        #|  typedef logic [7:0] byte_t;
        #|endpackage
        #|import pkg::*;
        #|interface bus_if #(parameter int W = 8) (input logic clk);
        #|  logic [W-1:0] data;
        #|  modport mp (input data);
        #|endinterface
        #|class Base #(type T = int) extends uvm_object implements Printable;
        #|  rand bit [3:0] len;
        #|  local string name;
        #|  virtual bus_if vif;
        #|  virtual interface bus_if.mp vif2;
        #|  constraint c_len { len inside {[1:8]}; }
        #|  function new(string name = "base");
        #|    super.new(name);
        #|    this.name = name;
        #|  endfunction
        #|  extern virtual function void Base::show(int unsigned n);
        #|  task automatic run();
        #|    int q[$];
        #|    q.push_back(int'(len));
        #|    pkg::state_t st = pkg::IDLE;
        #|    pair_t p = '{a: 8'hFF, b: '1};
        #|    uvm_config_db#(int)::set(null, "*", "w", 8);
        #|    foreach (q[i]) $display("%0d", q[i]);
        #|    fork #1ns; ##2 st = RUN; join_none
        #|  endtask
        #|endclass
        #|module top;
        #|  bus_if #(.W(16)) bus (.clk(clk));
        #|  always_ff @(posedge clk iff en or negedge rst_n) q <= '0;
        #|  property p_req; @(posedge clk) req |-> ##[1:3] ack; endproperty
        #|  assert property (p_req) else $error("no ack");
        #|  string m = """multi
        #|line "quoted" \t""";
        #|endmodule
      ),
    ),
    content=(
      #|1|[keyword package] [type+declaration pkg][punctuation ;]
      #|2|  [keyword typedef] [keyword enum] [type+builtin logic] [punctuation [][number 1][punctuation :][number 0][punctuation ]] [punctuation {][variable IDLE][punctuation ,] [variable RUN] [operator =] [number 2'b01][punctuation }] [type+declaration state_t][punctuation ;]
      #|3|  [keyword typedef] [keyword struct] [keyword packed] [punctuation {] [type+builtin logic] [punctuation [][number 7][punctuation :][number 0][punctuation ]] [variable+declaration a][punctuation ;] [type+builtin bit] [variable+declaration b][punctuation ;] [punctuation }] [type+declaration pair_t][punctuation ;]
      #|4|  [keyword typedef] [type+builtin logic] [punctuation [][number 7][punctuation :][number 0][punctuation ]] [type+declaration byte_t][punctuation ;]
      #|5|[keyword endpackage]
      #|6|[keyword import] [type pkg][punctuation ::][operator *][punctuation ;]
      #|7|[keyword interface] [type+declaration bus_if] [operator #][punctuation (][keyword parameter] [type+builtin int] [variable+declaration W] [operator =] [number 8][punctuation )] [punctuation (][keyword input] [type+builtin logic] [variable+declaration clk][punctuation );]
      #|8|  [type+builtin logic] [punctuation [][variable W][operator -][number 1][punctuation :][number 0][punctuation ]] [variable+declaration data][punctuation ;]
      #|9|  [keyword modport] [variable+declaration mp] [punctuation (][keyword input] [variable+declaration data][punctuation );]
      #|10|[keyword endinterface]
      #|11|[keyword class] [type+declaration Base] [operator #][punctuation (][keyword type] [type+declaration T] [operator =] [type+builtin int][punctuation )] [keyword extends] [type uvm_object] [keyword implements] [type Printable][punctuation ;]
      #|12|  [keyword rand] [type+builtin bit] [punctuation [][number 3][punctuation :][number 0][punctuation ]] [variable+declaration len][punctuation ;]
      #|13|  [keyword local] [type+builtin string] [variable+declaration name][punctuation ;]
      #|14|  [keyword virtual] [type bus_if] [variable+declaration vif][punctuation ;]
      #|15|  [keyword virtual] [keyword interface] [type bus_if][punctuation .][property mp] [variable+declaration vif2][punctuation ;]
      #|16|  [keyword constraint] [variable+declaration c_len] [punctuation {] [variable len] [keyword inside] [punctuation {[][number 1][punctuation :][number 8][punctuation ]};] [punctuation }]
      #|17|  [keyword function] [keyword new][punctuation (][type+builtin string] [variable+declaration name] [operator =] [string "base"][punctuation );]
      #|18|    [variable+builtin super][punctuation .][function new][punctuation (][variable name][punctuation );]
      #|19|    [variable+builtin this][punctuation .][property name] [operator =] [variable name][punctuation ;]
      #|20|  [keyword endfunction]
      #|21|  [keyword extern] [keyword virtual] [keyword function] [type+builtin void] [type Base][punctuation ::][function+declaration show][punctuation (][type+builtin int] [keyword unsigned] [variable+declaration n][punctuation );]
      #|22|  [keyword task] [keyword automatic] [function+declaration run][punctuation ();]
      #|23|    [type+builtin int] [variable+declaration q][punctuation [][operator $][punctuation ];]
      #|24|    [variable q][punctuation .][function push_back][punctuation (][type+builtin int][operator '][punctuation (][variable len][punctuation ));]
      #|25|    [type pkg][punctuation ::][type state_t] [variable+declaration st] [operator =] [type pkg][punctuation ::][variable IDLE][punctuation ;]
      #|26|    [type pair_t] [variable+declaration p] [operator =] [operator '][punctuation {][variable a][punctuation :] [number 8'hFF][punctuation ,] [variable b][punctuation :] [number '1][punctuation };]
      #|27|    [type uvm_config_db][operator #][punctuation (][type+builtin int][punctuation )::][function set][punctuation (][keyword null][punctuation ,] [string "*"][punctuation ,] [string "w"][punctuation ,] [number 8][punctuation );]
      #|28|    [keyword foreach] [punctuation (][variable q][punctuation [][variable i][punctuation ])] [meta $display][punctuation (][string "%0d"][punctuation ,] [variable q][punctuation [][variable i][punctuation ]);]
      #|29|    [keyword fork] [operator #][number 1ns][punctuation ;] [operator ##][number 2] [variable st] [operator =] [variable RUN][punctuation ;] [keyword join_none]
      #|30|  [keyword endtask]
      #|31|[keyword endclass]
      #|32|[keyword module] [type+declaration top][punctuation ;]
      #|33|  [type bus_if] [operator #][punctuation (.][property W][punctuation (][number 16][punctuation ))] [variable+declaration bus] [punctuation (.][property clk][punctuation (][variable clk][punctuation ));]
      #|34|  [keyword always_ff] [operator @][punctuation (][keyword posedge] [variable clk] [keyword iff] [variable en] [keyword or] [keyword negedge] [variable rst_n][punctuation )] [variable q] [operator <=] [number '0][punctuation ;]
      #|35|  [keyword property] [function+declaration p_req][punctuation ;] [operator @][punctuation (][keyword posedge] [variable clk][punctuation )] [variable req] [operator |->] [operator ##][punctuation [][number 1][punctuation :][number 3][punctuation ]] [variable ack][punctuation ;] [keyword endproperty]
      #|36|  [keyword assert] [keyword property] [punctuation (][variable p_req][punctuation )] [keyword else] [meta $error][punctuation (][string "no ack"][punctuation );]
      #|37|  [type+builtin string] [variable+declaration m] [operator =] [string """multi]
      #|38|[string line "quoted" ][escape \t][string """][punctuation ;]
      #|39|[keyword endmodule]
      #|
    ),
  )
}

///|
test "review: a bracket closing an earlier line's list does not go below zero" {
  inspect(
    show(
      (
        #|module foo (
        #|  input wire a
        #|); wire x, y;
      ),
    ),
    content=(
      #|1|[keyword module] [type+declaration foo] [punctuation (]
      #|2|  [keyword input] [type+builtin wire] [variable+declaration a]
      #|3|[punctuation );] [type+builtin wire] [variable+declaration x][punctuation ,] [variable+declaration y][punctuation ;]
      #|
    ),
  )
  inspect(
    show_sv(
      (
        #|typedef struct packed {
        #|  logic a;
        #|} pair_t;
      ),
    ),
    content=(
      #|1|[keyword typedef] [keyword struct] [keyword packed] [punctuation {]
      #|2|  [type+builtin logic] [variable+declaration a][punctuation ;]
      #|3|[punctuation }] [variable pair_t][punctuation ;]
      #|
    ),
  )
}
