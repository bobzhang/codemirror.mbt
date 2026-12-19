///|
fn show(source : String) -> String {
  @syntax.render(source, @idl.mode().tokenizer().tokenize(source)[:])
}

///|
test "a procedure" {
  inspect(
    show(
      (
        #|; comment
        #|pro hello, x, title=title
        #|  compile_opt idl2
        #|  print, 'Hello ''world''', "dq" ; trailing
        #|  y = SIN(x) + 1.5e3 - 0x1F + 3L + 2.0d0 + "17
        #|  if x gt 0 and y ne 2 then begin
        #|    plot, x, /nodata, title='t', $
        #|      color=!p.color
        #|    obj->draw, s.tag[0]
        #|    myproc, x
        #|  endif
        #|end
        #|function Point::init, x
        #|  return, 1
        #|end
      ),
    ),
    content=(
      #|1|[comment ; comment]
      #|2|[keyword pro] [function+declaration hello][punctuation ,] [variable x][punctuation ,] [attribute title][operator =][variable title]
      #|3|  [keyword compile_opt] [variable idl2]
      #|4|  [function+builtin print][punctuation ,] [string 'Hello ][escape ''][string world][escape ''][string '][punctuation ,] [string "dq"] [comment ; trailing]
      #|5|  [variable y] [operator =] [function+builtin SIN][punctuation (][variable x][punctuation )] [operator +] [number 1.5e3] [operator -] [number 0x1F] [operator +] [number 3L] [operator +] [number 2.0d0] [operator +] [number "17]
      #|6|  [keyword if] [variable x] [operator gt] [number 0] [operator and] [variable y] [operator ne] [number 2] [keyword then] [keyword begin]
      #|7|    [function+builtin plot][punctuation ,] [variable x][punctuation ,] [attribute /nodata][punctuation ,] [attribute title][operator =][string 't'][punctuation ,] [operator $]
      #|8|      [variable color][operator =][variable+builtin !p][punctuation .][property color]
      #|9|    [variable obj][operator ->][function draw][punctuation ,] [variable s][punctuation .][property tag][punctuation [][number 0][punctuation ]]
      #|10|    [function myproc][punctuation ,] [variable x]
      #|11|  [keyword endif]
      #|12|[keyword end]
      #|13|[keyword function] [type Point][punctuation ::][function+declaration init][punctuation ,] [variable x]
      #|14|  [keyword return][punctuation ,] [number 1]
      #|15|[keyword end]
      #|
    ),
  )
}

///|
test "review: a lone `:` after `pro` stays in the line" {
  for token in @idl.mode().tokenizer().tokenize("pro :")[0] {
    assert_true(token.end <= 5)
  }
  inspect(
    show("pro :"),
    content=(
      #|1|[keyword pro] [punctuation :]
      #|
    ),
  )
}

///|
test "review: a closed string starting with digits is a string" {
  inspect(
    show(
      (
        #|print, "2026-12-19", x
        #|y = "17 + 1
      ),
    ),
    content=(
      #|1|[function+builtin print][punctuation ,] [string "2026-12-19"][punctuation ,] [variable x]
      #|2|[variable y] [operator =] [number "17] [operator +] [number 1]
      #|
    ),
  )
}
