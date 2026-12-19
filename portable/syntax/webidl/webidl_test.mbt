///|
fn show(source : String) -> String {
  @syntax.render(source, @webidl.mode().tokenizer().tokenize(source)[:])
}

///|
test "definitions" {
  inspect(
    show(
      (
        #|// comment
        #|[Constructor, Exposed=(Window,Worker),
        #| LegacyFactoryFunction=Image(DOMString src)]
        #|interface Foo : Bar {
        #|  attribute unsigned long x;
        #|  readonly attribute DOMString? name;
        #|  Promise<undefined> f(optional boolean b = true, any... rest);
        #|  const double PI = 3.14e0;
        #|  [SameObject] getter Node? item(unsigned long index);
        #|  /* multi
        #|  line */
        #|};
        #|typedef sequence<long> Longs;
        #|dictionary Options { required long size = -0x1F; double max = -Infinity; };
        #|enum Mode { "a", "b" };
        #|Foo includes Baz;
      ),
    ),
    content=(
      #|1|[comment // comment]
      #|2|[punctuation [][meta Constructor][punctuation ,] [meta Exposed][operator =][punctuation (][variable Window][punctuation ,][variable Worker][punctuation ),]
      #|3| [meta LegacyFactoryFunction][operator =][type Image][punctuation (][type+builtin DOMString] [variable src][punctuation )]]
      #|4|[keyword interface] [type+declaration Foo] [punctuation :] [type Bar] [punctuation {]
      #|5|  [keyword attribute] [type+builtin unsigned] [type+builtin long] [variable x][punctuation ;]
      #|6|  [keyword readonly] [keyword attribute] [type+builtin DOMString][operator ?] [variable name][punctuation ;]
      #|7|  [type+builtin Promise][punctuation <][type+builtin undefined][punctuation >] [function+declaration f][punctuation (][keyword optional] [type+builtin boolean] [variable b] [operator =] [variable+builtin+readonly true][punctuation ,] [type+builtin any][operator ...] [variable rest][punctuation );]
      #|8|  [keyword const] [type+builtin double] [variable+declaration+readonly PI] [operator =] [number 3.14e0][punctuation ;]
      #|9|  [punctuation [][meta SameObject][punctuation ]] [keyword getter] [type Node][operator ?] [function+declaration item][punctuation (][type+builtin unsigned] [type+builtin long] [variable index][punctuation );]
      #|10|  [comment /* multi]
      #|11|[comment   line */]
      #|12|[punctuation };]
      #|13|[keyword typedef] [type+builtin sequence][punctuation <][type+builtin long][punctuation >] [type+declaration Longs][punctuation ;]
      #|14|[keyword dictionary] [type+declaration Options] [punctuation {] [keyword required] [type+builtin long] [variable size] [operator =] [number -0x1F][punctuation ;] [type+builtin double] [variable max] [operator =] [variable+builtin+readonly -Infinity][punctuation ;] [punctuation };]
      #|15|[keyword enum] [type+declaration Mode] [punctuation {] [string "a"][punctuation ,] [string "b"] [punctuation };]
      #|16|[type Foo] [keyword includes] [type Baz][punctuation ;]
      #|
    ),
  )
}

///|
test "review: an unmatched `)` does not break later attributes" {
  inspect(
    show(
      (
        #|[A),
        #| B]
      ),
    ),
    content=(
      #|1|[punctuation [][meta A][punctuation ),]
      #|2| [meta B][punctuation ]]
      #|
    ),
  )
}

///|
test "review: unbalanced parentheses in an open list intern few states" {
  let source = "[A\n" + "(\n".repeat(200) + ")\n".repeat(200)
  let tokenizer = @webidl.mode().tokenizer()
  let _ = tokenizer.tokenize(source)
  assert_true(tokenizer.state_count() <= 20)
}
