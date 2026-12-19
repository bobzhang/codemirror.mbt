///|
fn show(source : String) -> String {
  @syntax.render(source, @q.mode().tokenizer().tokenize(source)[:])
}

///|
test "definitions, tables and literals" {
  inspect(
    show(
      (
        #|/ Trades
        #|trade:([] time:09:30:00.000 09:31:00.500; sym:`IBM`MSFT; px:101.5 99e; sz:100 200j)
        #|vwap:{[t;s] exec sz wavg px from t where sym=s}  / volume weighted
        #|.util.log:{-1 string[.z.p]," ",x;}
        #|r:select max px, n:count i by sym from trade where time within 09:30 10:00
        #|d:2024.01.31D12:00:00 2024.02m 0D00:00:01 0Nd 0w -0W 0x0aff 1011b "c"
        #|s:"tab\there \"quoted\" \012"
        #|f:sum each til each 1 2 3; g:+/[0;1 2 3]; h:{x,'y}/:[1 2;3 4]
        #|hopen `:localhost:5000
      ),
    ),
    content=(
      #|1|[comment / Trades]
      #|2|[variable+declaration trade][operator :][punctuation ([]] [variable time][operator :][number 09:30:00.000] [number 09:31:00.500][punctuation ;] [variable sym][operator :][variable+readonly `IBM`MSFT][punctuation ;] [variable px][operator :][number 101.5] [number 99e][punctuation ;] [variable sz][operator :][number 100] [number 200j][punctuation )]
      #|3|[function+declaration vwap][operator :][punctuation {[][variable t][punctuation ;][variable s][punctuation ]] [keyword exec] [variable sz] [function+builtin wavg] [variable px] [keyword from] [variable t] [keyword where] [variable sym][operator =][variable s][punctuation }]  [comment / volume weighted]
      #|4|[function+declaration .util.log][operator :][punctuation {][operator -][number 1] [function+builtin string][punctuation [][variable+builtin .z.p][punctuation ]][operator ,][string " "][operator ,][variable x][punctuation ;}]
      #|5|[variable+declaration r][operator :][keyword select] [function+builtin max] [variable px][operator ,] [variable n][operator :][function+builtin count] [variable i] [keyword by] [variable sym] [keyword from] [variable trade] [keyword where] [variable time] [function+builtin within] [number 09:30] [number 10:00]
      #|6|[variable+declaration d][operator :][number 2024.01.31D12:00:00] [number 2024.02m] [number 0D00:00:01] [number 0Nd] [number 0w] [operator -][number 0W] [number 0x0aff] [number 1011b] [string "c"]
      #|7|[variable+declaration s][operator :][string "tab][escape \t][string here ][escape \"][string quoted][escape \"][string  ][escape \012][string "]
      #|8|[variable+declaration f][operator :][function+builtin sum] [function+builtin each] [function+builtin til] [function+builtin each] [number 1] [number 2] [number 3][punctuation ;] [variable g][operator :+/][punctuation [][number 0][punctuation ;][number 1] [number 2] [number 3][punctuation ];] [variable h][operator :][punctuation {][variable x][operator ,'][variable y][punctuation }][operator /:][punctuation [][number 1] [number 2][punctuation ;][number 3] [number 4][punctuation ]]
      #|9|[function+builtin hopen] [variable+readonly `:localhost:5000]
      #|
    ),
  )
}

///|
test "comments, commands and strings span lines" {
  inspect(
    show(
      (
        #|\l lib/util.q
        #|\d .util
        #|msg:"first
        #|second"
        #|/
        #|  any text / here
        #|\
        #|x:1
        #|\
        #|everything after is a comment
      ),
    ),
    content=(
      #|1|[meta \l] lib/util.q
      #|2|[meta \d] .util
      #|3|[variable+declaration msg][operator :][string "first]
      #|4|[string second"]
      #|5|[comment /]
      #|6|[comment   any text / here]
      #|7|[comment \]
      #|8|[variable+declaration x][operator :][number 1]
      #|9|[comment \]
      #|10|[comment everything after is a comment]
      #|
    ),
  )
}
