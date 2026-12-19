///|
fn show(source : String) -> String {
  @syntax.render(source, @mathematica.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|(* a (* nested *)
        #|   comment *) f[x_, n : _Integer, y__Real] := Sin[x]^2 + 1.5`10*^3
        #|f::usage = "f[x] doubles \"x\"
        #|  over two lines"
        #|g[a_] := Module[{y = Pi}, #1 & /@ {a, $Version, 2^^101}]; f::err
        #|\[Gamma] In[1] list[[2]] System`Plus[1, 2]
      ),
    ),
    content=(
      #|1|[comment (* a (* nested *)]
      #|2|[comment    comment *)] [function f][punctuation [][variable+declaration x][operator _][punctuation ,] [variable+declaration n] [operator :] [operator _][type Integer][punctuation ,] [variable+declaration y][operator __][type Real][punctuation ]] [operator :=] [function+builtin Sin][punctuation [][variable x][punctuation ]][operator ^][number 2] [operator +] [number 1.5`10*^3]
      #|3|[meta f::usage] [operator =] [string "f[x] doubles ][escape \"][string x][escape \"]
      #|4|[string   over two lines"]
      #|5|[function g][punctuation [][variable+declaration a][operator _][punctuation ]] [operator :=] [function+builtin Module][punctuation [{][variable y] [operator =] [variable+builtin Pi][punctuation },] [variable #1] [operator &] [operator /@] [punctuation {][variable a][punctuation ,] [variable+builtin $Version][punctuation ,] [number 2^^101][punctuation }]][operator ;] [string f::err]
      #|6|[escape \[Gamma]] [function+builtin In][punctuation [][number 1][punctuation ]] [variable list][punctuation [[][number 2][punctuation ]]] [function+builtin System`Plus][punctuation [][number 1][punctuation ,] [number 2][punctuation ]]
      #|
    ),
  )
}

///|
test "operators stop before blanks, numbers and named characters" {
  let out = show(
    (
      #|f[x:_Integer] -.5 x+\[Gamma]
    ),
  )
  assert_true(
    out.contains("[variable+declaration x][operator :_][type Integer]"),
  )
  assert_true(out.contains("[number .5]"))
  assert_true(out.contains("[escape \\[Gamma]]"))
}
