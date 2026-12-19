///|
test "review: C# interpolation holes with colons and strings" {
  inspect(
    show(
      @clike.csharp,
      (
        #|var a = $"{(ok ? "{" : "}")}";
        #|var b = $@"{(ok ? "{" : "}")}
        #|  more";
        #|var c = $"{Foo(a: 1)} {global::System.Math.PI} {x:D2}";
        #|var d = 1;
      ),
    ),
    content=(
      #|1|[keyword var] [variable+declaration a] [operator =] [string $"][escape {][punctuation (][variable ok] [operator ?] [string "{"] [punctuation :] [string "}"][punctuation )][escape }][string "][punctuation ;]
      #|2|[keyword var] [variable+declaration b] [operator =] [string $@"][escape {][punctuation (][variable ok] [operator ?] [string "{"] [punctuation :] [string "}"][punctuation )][escape }]
      #|3|[string   more"][punctuation ;]
      #|4|[keyword var] [variable+declaration c] [operator =] [string $"][escape {][function Foo][punctuation (][variable a][punctuation :] [number 1][punctuation )][escape }][string  ][escape {][keyword global][punctuation ::][type System][punctuation .][property Math][punctuation .][property+readonly PI][escape }][string  ][escape {][variable x][string :D2][escape }][string "][punctuation ;]
      #|5|[keyword var] [variable+declaration d] [operator =] [number 1][punctuation ;]
      #|
    ),
  )
}

///|
test "review: block comment after a directive" {
  inspect(
    show(
      @clike.c,
      (
        #|#pragma foo /* multi-line
        #|comment */
        #|int x;
      ),
    ),
    content=(
      #|1|[meta #pragma] [meta foo] [comment /* multi-line]
      #|2|[comment comment */]
      #|3|[type+builtin int] [variable+declaration x][punctuation ;]
      #|
    ),
  )
}

///|
test "review: comment inside a multi-line interpolation" {
  inspect(
    show(
      @clike.csharp,
      (
        #|var s = $"""
        #|  {x /* note
        #|  */ }
        #|  """;
        #|var a = 1;
      ),
    ),
    content=(
      #|1|[keyword var] [variable+declaration s] [operator =] [string $"""]
      #|2|[string   ][escape {][variable x] [comment /* note]
      #|3|[string   */ }]
      #|4|[string   """][punctuation ;]
      #|5|[keyword var] [variable+declaration a] [operator =] [number 1][punctuation ;]
      #|
    ),
  )
}

///|
test "review: generic method declarations and calls" {
  inspect(
    show(
      @clike.csharp,
      (
        #|public void Swap<T>(ref T a, ref T b) {}
      ),
    ),
    content=(
      #|1|[keyword public] [type+builtin void] [function+declaration Swap][punctuation <][type T][punctuation >(][keyword ref] [type T] [variable+declaration a][punctuation ,] [keyword ref] [type T] [variable+declaration b][punctuation )] [punctuation {}]
      #|
    ),
  )
  inspect(
    show(
      @clike.dart,
      (
        #|void swap<T>(T a, T b) {}
      ),
    ),
    content=(
      #|1|[type+builtin void] [function+declaration swap][punctuation <][type T][punctuation >(][type T] [variable+declaration a][punctuation ,] [type T] [variable+declaration b][punctuation )] [punctuation {}]
      #|
    ),
  )
  inspect(
    show(
      @clike.cpp,
      (
        #|auto p = std::make_unique<my_type>(x);
      ),
    ),
    content=(
      #|1|[keyword auto] [variable+declaration p] [operator =] [meta std][punctuation ::][function make_unique][punctuation <][type my_type][punctuation >(][variable x][punctuation );]
      #|
    ),
  )
}

///|
test "review: Scala dollar escape" {
  inspect(
    show(
      @clike.scala,
      (
        #|val a = s"$$foo $${expr} $bar"
        #|val b = 1
      ),
    ),
    content=(
      #|1|[keyword val] [variable+declaration a] [operator =] [string s"][escape $$][string foo ][escape $$][string {expr} ][escape $][variable bar][string "]
      #|2|[keyword val] [variable+declaration b] [operator =] [number 1]
      #|
    ),
  )
}
