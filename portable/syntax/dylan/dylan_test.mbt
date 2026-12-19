///|
fn show(source : String) -> String {
  @syntax.render(source, @dylan.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|Module: hello-world
        #|Author: someone
        #|
        #|// Dylan sample
        #|define library hello-world
        #|  use common-dylan;
        #|end library;
        #|define sealed class <point> (<object>)
        #|  slot x :: <integer> = 0, init-keyword: x:;
        #|  constant slot y :: <float> = 1.5;
        #|end class <point>;
        #|define method distance (p :: <point>, #key q) => (d :: <float>)
        #|  let dx = p.x - q.x;
        #|  /* block /* nested */
        #|     comment */
        #|  if (dx > 0) sqrt(dx * dx) else -dx end if
        #|end method distance;
        #|define constant $origin = #"origin";
        #|  format-out("Hello, %s!\n", "world", #x1F, #t);
        #|  signal("multi\
        #|line");
      ),
    ),
    content=(
      #|1|[meta Module:] [string hello-world]
      #|2|[meta Author:] [string someone]
      #|3|
      #|4|[comment // Dylan sample]
      #|5|[keyword define] [keyword library] [meta+declaration hello-world]
      #|6|  [keyword use] [meta common-dylan][punctuation ;]
      #|7|[keyword end] [keyword library][punctuation ;]
      #|8|[keyword define] [keyword sealed] [keyword class] [type+declaration <point>] [punctuation (][type <object>][punctuation )]
      #|9|  [keyword slot] [property+declaration x] [punctuation ::] [type <integer>] [operator =] [number 0][punctuation ,] [variable+builtin+readonly init-keyword:] [variable+builtin+readonly x:][punctuation ;]
      #|10|  [keyword constant] [keyword slot] [property+declaration y] [punctuation ::] [type <float>] [operator =] [number 1.5][punctuation ;]
      #|11|[keyword end] [keyword class] [type <point>][punctuation ;]
      #|12|[keyword define] [keyword method] [function+declaration distance] [punctuation (][variable p] [punctuation ::] [type <point>][punctuation ,] [keyword #key] [variable q][punctuation )] [operator =>] [punctuation (][variable d] [punctuation ::] [type <float>][punctuation )]
      #|13|  [keyword let] [variable+declaration dx] [operator =] [variable p][punctuation .][property x] [operator -] [variable q][punctuation .][property x][punctuation ;]
      #|14|  [comment /* block /* nested */]
      #|15|[comment      comment */]
      #|16|  [keyword if] [punctuation (][variable dx] [operator >] [number 0][punctuation )] [function sqrt][punctuation (][variable dx] [operator *] [variable dx][punctuation )] [keyword else] [operator -][variable dx] [keyword end] [keyword if]
      #|17|[keyword end] [keyword method] [function distance][punctuation ;]
      #|18|[keyword define] [keyword constant] [variable+declaration+readonly $origin] [operator =] [variable+builtin+readonly #"origin"][punctuation ;]
      #|19|  [function format-out][punctuation (][string "Hello, %s!][escape \n][string "][punctuation ,] [string "world"][punctuation ,] [number #x1F][punctuation ,] [variable+builtin+readonly #t][punctuation );]
      #|20|  [function+builtin signal][punctuation (][string "multi][escape \]
      #|21|[string line"][punctuation );]
      #|
    ),
  )
}

///|
test "indented code without a header is code" {
  let out = show("  define method f ()\n    1 + 2\n  end method;")
  assert_true(out.contains("1|  [keyword define] [keyword method]"), msg=out)
  assert_true(out.contains("2|    [number 1]"), msg=out)
}
