///|
fn show(source : String) -> String {
  @syntax.render(source, @forth.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|: square ( n -- n*n ) dup * ;
        #|VARIABLE x 10 x !  42 CONSTANT answer
        #|\ comment
        #|.( hello) S" str" 0x1F 12 $FF %101 'a' foo
        #|square IF ELSE THEN
        #|] [ ' square ['] dup
        #|: hi ." Hello, world" cr ;
      ),
    ),
    content=(
      #|1|[keyword :] [function+declaration square] [comment ( n -- n*n )] [function+builtin dup] [function+builtin *] [keyword ;]
      #|2|[keyword VARIABLE] [variable+declaration x] [number 10] [variable x] [function+builtin !]  [number 42] [keyword CONSTANT] [variable+declaration+readonly answer]
      #|3|[comment \ comment]
      #|4|[string .( hello)] [string S" str"] [number 0x1F] [number 12] [number $FF] [number %101] [number 'a'] [variable foo]
      #|5|[variable square] [keyword IF] [keyword ELSE] [keyword THEN]
      #|6|[keyword ]] [keyword [] [keyword '] [function square] [keyword [']] [function+builtin dup]
      #|7|[keyword :] [function+declaration hi] [string ." Hello, world"] [function+builtin cr] [keyword ;]
      #|
    ),
  )
}
