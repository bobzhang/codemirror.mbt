///|
fn show(source : String) -> String {
  @syntax.render(source, @yacas.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|// comment
        #|/* block
        #|   comment */ f(x) := x^2 + 1.5e3;
        #|Integrate(x) Sin(x); square (y) := y*y;
        #|While(i < 10) [ i++; ];
        #|10 # g(_n) <-- n!;
        #|20 # g(n_IsInteger) <-- 0;
        #|"str\"ing
        #|  on two lines"
      ),
    ),
    content=(
      #|1|[comment // comment]
      #|2|[comment /* block]
      #|3|[comment    comment */] [function f][punctuation (][variable x][punctuation )] [operator :=] [variable x][operator ^][number 2] [operator +] [number 1.5e3][punctuation ;]
      #|4|[function+builtin Integrate][punctuation (][variable x][punctuation )] [function+builtin Sin][punctuation (][variable x][punctuation );] [function square] [punctuation (][variable y][punctuation )] [operator :=] [variable y][operator *][variable y][punctuation ;]
      #|5|[function+builtin While][punctuation (][variable i] [operator <] [number 10][punctuation )] [punctuation [] [variable i][operator ++][punctuation ;] [punctuation ];]
      #|6|[meta 10 #] [function g][punctuation (][operator _][variable+declaration n][punctuation )] [operator <--] [variable n][operator !][punctuation ;]
      #|7|[meta 20 #] [function g][punctuation (][variable+declaration n][operator _][function IsInteger][punctuation )] [operator <--] [number 0][punctuation ;]
      #|8|[string "str][escape \"][string ing]
      #|9|[string   on two lines"]
      #|
    ),
  )
}

///|
test "operators stop before comments, numbers and patterns" {
  let out = show(
    (
      #|x=/* block
      #|comment */ y
      #|x=// note
      #|-.5 f(x) :=_n
    ),
  )
  assert_true(out.contains("[comment /* block]"))
  assert_true(out.contains("[comment comment */] [variable y]"))
  assert_true(out.contains("[comment // note]"))
  assert_true(out.contains("[number .5]"))
  assert_true(out.contains("[variable+declaration n]"))
}
