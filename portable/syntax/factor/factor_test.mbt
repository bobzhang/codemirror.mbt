///|
fn show(source : String) -> String {
  @syntax.render(source, @factor.tokenizer.tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|USING: kernel math
        #|  sequences ;
        #|IN: foo
        #|! comment
        #|: sq ( x -- y ) dup * ; inline
        #|"str\" ing\n" 12 3.5 -1/2 0xff t f
        #|[ 1 + ] map H{ { 1 2 } }
        #|TUPLE: point
        #|  x { y integer initial: 0 } ;
        #|M: point foo x>> ;
        #|"multi
        #|line" print
        #|STRING: banner
        #|Hello
        #|;
        #|SBUF" buffer" drop
      ),
    ),
    content=(
      #|1|[keyword USING:] [meta kernel] [meta math]
      #|2|  [meta sequences] [keyword ;]
      #|3|[keyword IN:] [meta foo]
      #|4|[comment ! comment]
      #|5|[keyword :] [function+declaration sq] [punctuation (] [variable x] [operator --] [variable y] [punctuation )] [variable dup] [operator *] [keyword ;] [keyword inline]
      #|6|[string "str][escape \"][string  ing][escape \n][string "] [number 12] [number 3.5] [number -1/2] [number 0xff] [keyword t] [keyword f]
      #|7|[punctuation [] [number 1] [operator +] [punctuation ]] [variable map] [punctuation H{] [punctuation {] [number 1] [number 2] [punctuation }] [punctuation }]
      #|8|[keyword TUPLE:] [type+declaration point]
      #|9|  [property x] [punctuation {] [property y] [type integer] [keyword initial:] [number 0] [punctuation }] [keyword ;]
      #|10|[keyword M:] [type point] [function+declaration foo] [property x>>] [keyword ;]
      #|11|[string "multi]
      #|12|[string line"] [variable print]
      #|13|[keyword STRING:] [variable+declaration+readonly banner]
      #|14|[string Hello]
      #|15|[keyword ;]
      #|16|[keyword SBUF][string " buffer"] [variable drop]
      #|

    ),
  )
}
