///|
fn show(source : String) -> String {
  @syntax.render(source, @modelica.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|// comment
        #|model Foo "doc \"quoted\"
        #|  over two lines"
        #|  parameter Real x = 1.5e3, y[3];
        #|  Integer 'quoted id';
        #|  Modelica.SIunits.Voltage v(start = 0) /* block
        #|  comment */;
        #|equation
        #|  der(x) := -x .* sin(2) <> 3;
        #|  if x > 0 then connect(a.p, b.n); end if;
        #|end Foo;
      ),
    ),
    content=(
      #|1|[comment // comment]
      #|2|[keyword model] [type+declaration Foo] [string "doc ][escape \"][string quoted][escape \"]
      #|3|[string   over two lines"]
      #|4|  [keyword parameter] [type+builtin Real] [variable+declaration x] [operator =] [number 1.5e3][punctuation ,] [variable y][punctuation [][number 3][punctuation ];]
      #|5|  [type+builtin Integer] [variable+declaration 'quoted id'][punctuation ;]
      #|6|  [variable Modelica][punctuation .][variable SIunits][punctuation .][type Voltage] [variable+declaration v][punctuation (][variable start] [operator =] [number 0][punctuation )] [comment /* block]
      #|7|[comment   comment */][punctuation ;]
      #|8|[keyword equation]
      #|9|  [keyword der][punctuation (][variable x][punctuation )] [operator :=] [operator -][variable x] [operator .*] [function+builtin sin][punctuation (][number 2][punctuation )] [operator <>] [number 3][punctuation ;]
      #|10|  [keyword if] [variable x] [operator >] [number 0] [keyword then] [keyword connect][punctuation (][variable a][punctuation .][variable p][punctuation ,] [variable b][punctuation .][variable n][punctuation );] [keyword end] [keyword if][punctuation ;]
      #|11|[keyword end] [type Foo][punctuation ;]
      #|
    ),
  )
}

///|
test "array dimensions keep the component declaration" {
  let out = show(
    (
      #|  Real[3] x;
      #|  Real[n, 2] y;
    ),
  )
  assert_true(out.contains("[variable+declaration x]"))
  assert_true(out.contains("[variable n]"))
  assert_true(out.contains("[variable+declaration y]"))
}
