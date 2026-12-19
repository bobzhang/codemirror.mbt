///|
fn show(source : String) -> String {
  @syntax.render(source, @mirc.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|; comment
        #|alias test {
        #|  var %x = $nick
        #|  if ($me == %x) { echo -a hi ; not a comment | /msg $chan done }
        #|  /* block
        #|     comment */
        #|  set &bin 12.5 $calc(1+2) $myalias(3) $!
        #|}
        #|on *:TEXT:hello*:#:{ notice $nick Hi! }
      ),
    ),
    content=(
      #|1|[comment ; comment]
      #|2|[keyword alias] [function+declaration test] [punctuation {]
      #|3|  [keyword var] [variable %x] [operator =] [variable+builtin $nick]
      #|4|  [keyword if] [punctuation (][variable+builtin $me] [operator ==] [variable %x][punctuation )] [punctuation {] [keyword echo] [attribute -a] hi ; not a comment [punctuation |] [keyword /msg] [variable+builtin $chan] done [punctuation }]
      #|5|  [comment /* block]
      #|6|[comment      comment */]
      #|7|  [keyword set] [variable &bin] [number 12.5] [function+builtin $calc][punctuation (][number 1][operator +][number 2][punctuation )] [function $myalias][punctuation (][number 3][punctuation )] [variable+builtin $!]
      #|8|[punctuation }]
      #|9|[keyword on] [operator *]:TEXT:hello[operator *]:#:[punctuation {] [keyword notice] [variable+builtin $nick] Hi[operator !] [punctuation }]
      #|
    ),
  )
}

///|
test "condition operators and else" {
  let out = show(
    (
      #|if (%a eq %b && $nick ison $chan) { echo -a yes } else { echo -a no }
    ),
  )
  assert_true(out.contains("[keyword eq]"))
  assert_true(out.contains("[keyword ison]"))
  assert_true(out.contains("[keyword else]"))
}

///|
test "identifiers stop at operators" {
  let out = show(
    (
      #|echo -a $calc($a+$b) Hi $nick!
    ),
  )
  assert_true(out.contains("[variable $a][operator +][variable $b]"))
  assert_true(out.contains("[variable+builtin $nick][operator !]"))
}
