///|
test "review: multiplication is not a pointer type" {
  inspect(
    show(
      (
        #|n := width * height
        #|y := a * foo(b)
        #|z := a * pkg.Val
        #|var p *int
        #|func f(p *Point) *Point { return p }
      ),
    ),
    content=(
      #|1|[variable+declaration n] [operator :=] [variable width] [operator *] [variable height]
      #|2|[variable+declaration y] [operator :=] [variable a] [operator *] [function foo][punctuation (][variable b][punctuation )]
      #|3|[variable+declaration z] [operator :=] [variable a] [operator *] [variable pkg][punctuation .][property Val]
      #|4|[keyword var] [variable+declaration p] [operator *][type+builtin int]
      #|5|[keyword func] [function+declaration f][punctuation (][variable p] [operator *][type Point][punctuation )] [operator *][type Point] [punctuation {] [keyword return] [variable p] [punctuation }]
      #|
    ),
  )
}

///|
test "review: var with pointer and qualified types" {
  inspect(
    show(
      (
        #|var s *Server
        #|var r http.Request
        #|var q *http.Request
      ),
    ),
    content=(
      #|1|[keyword var] [variable+declaration s] [operator *][type Server]
      #|2|[keyword var] [variable+declaration r] [meta http][punctuation .][type Request]
      #|3|[keyword var] [variable+declaration q] [operator *][meta http][punctuation .][type Request]
      #|
    ),
  )
}

///|
test "review: short escapes do not swallow the closing quote" {
  inspect(
    show(
      (
        #|s := "\x0"; t := 1
      ),
    ),
    content=(
      #|1|[variable+declaration s] [operator :=] [string "][escape \x0][string "][punctuation ;] [variable+declaration t] [operator :=] [number 1]
      #|
    ),
  )
}
