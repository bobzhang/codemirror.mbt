///|
fn show(source : String) -> String {
  @syntax.render(source, @ttcn.mode().tokenizer().tokenize(source)[:])
}

///|
test "a module" {
  inspect(
    show(
      (
        #|// comment
        #|module Foo {
        #|  import from Bar all;
        #|  type record R { integer x, charstring s }
        #|  type record of integer Ints;
        #|  type port P message { inout R }
        #|  type MyInt Small (0..10);
        #|  const integer c_max := 10;
        #|  /* block
        #|     comment */
        #|  testcase tc() runs on C system S {
        #|    var integer i := 5;
        #|    var R r := { x := 1, s := "say ""hi""\n" };
        #|    timer t; t.start(1.5);
        #|    p.send('0101'B);
        #|    setverdict(pass);
        #|    @try { } @catch(e) { log(int2str(i)) }
        #|  }
        #|  #define X %macro
        #|}
      ),
    ),
    content=(
      #|1|[comment // comment]
      #|2|[keyword module] [meta+declaration Foo] [punctuation {]
      #|3|  [keyword import] [keyword from] [meta Bar] [keyword all][punctuation ;]
      #|4|  [keyword type] [keyword record] [type+declaration R] [punctuation {] [type+builtin integer] [variable x][punctuation ,] [type+builtin charstring] [variable s] [punctuation }]
      #|5|  [keyword type] [keyword record] [keyword of] [type+builtin integer] [type+declaration Ints][punctuation ;]
      #|6|  [keyword type] [keyword port] [type+declaration P] [keyword message] [punctuation {] [keyword inout] [variable R] [punctuation }]
      #|7|  [keyword type] [type MyInt] [type+declaration Small] [punctuation (][number 0][operator ..][number 10][punctuation );]
      #|8|  [keyword const] [type+builtin integer] [variable+declaration+readonly c_max] [operator :=] [number 10][punctuation ;]
      #|9|  [comment /* block]
      #|10|[comment      comment */]
      #|11|  [keyword testcase] [function+declaration tc][punctuation ()] [keyword runs] [keyword on] [variable C] [keyword system] [variable S] [punctuation {]
      #|12|    [keyword var] [type+builtin integer] [variable+declaration i] [operator :=] [number 5][punctuation ;]
      #|13|    [keyword var] [type R] [variable+declaration r] [operator :=] [punctuation {] [variable x] [operator :=] [number 1][punctuation ,] [variable s] [operator :=] [string "say ][escape ""][string hi][escape ""\n][string "] [punctuation };]
      #|14|    [type+builtin timer] [variable+declaration t][punctuation ;] [variable t][punctuation .][function+builtin start][punctuation (][number 1.5][punctuation );]
      #|15|    [variable p][punctuation .][function+builtin send][punctuation (][string '0101'B][punctuation );]
      #|16|    [function+builtin setverdict][punctuation (][variable+builtin+readonly pass][punctuation );]
      #|17|    [keyword @try] [punctuation {] [punctuation }] [keyword @catch][punctuation (][variable e][punctuation )] [punctuation {] [keyword log][punctuation (][function+builtin int2str][punctuation (][variable i][punctuation ))] [punctuation }]
      #|18|  [punctuation }]
      #|19|  [meta #define X %macro]
      #|20|[punctuation }]
      #|
    ),
  )
}
