///|
fn show(source : String) -> String {
  @syntax.render(source, @ecl.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|#option ('x', true);
        #|// comment
        #|Person := RECORD
        #|  STRING20 name;
        #|  unsigned4 age;
        #|END;
        #|ds := DATASET('file\'s', Person, THOR);
        #|/* block
        #|   comment */
        #|OUTPUT(SORT(ds, age), NAMED('x')) : PERSIST('p');
        #|IF(TRUE, 1.5, 0FFx) + myFunc(2) <> 3;
        #|s := 'continued \
        #|  string';
      ),
    ),
    content=(
      #|1|[meta #option] [punctuation (][string 'x'][punctuation ,] [keyword true][punctuation );]
      #|2|[comment // comment]
      #|3|[variable+declaration Person] [operator :=] [keyword RECORD]
      #|4|  [type+builtin STRING20] [variable+declaration name][punctuation ;]
      #|5|  [type+builtin unsigned4] [variable+declaration age][punctuation ;]
      #|6|[keyword END][punctuation ;]
      #|7|[variable+declaration ds] [operator :=] [function+builtin DATASET][punctuation (][string 'file][escape \'][string s'][punctuation ,] [variable Person][punctuation ,] [keyword THOR][punctuation );]
      #|8|[comment /* block]
      #|9|[comment    comment */]
      #|10|[function+builtin OUTPUT][punctuation (][function+builtin SORT][punctuation (][variable ds][punctuation ,] [variable age][punctuation ),] [keyword NAMED][punctuation (][string 'x'][punctuation ))] [punctuation :] [keyword PERSIST][punctuation (][string 'p'][punctuation );]
      #|11|[function+builtin IF][punctuation (][keyword TRUE][punctuation ,] [number 1.5][punctuation ,] [number 0FFx][punctuation )] [operator +] [function myFunc][punctuation (][number 2][punctuation )] [operator <>] [number 3][punctuation ;]
      #|12|[variable+declaration s] [operator :=] [string 'continued ][escape \]
      #|13|[string   string'][punctuation ;]
      #|
    ),
  )
}

///|
test "an empty line ends a continued string" {
  let out = show(
    (
      #|s := 'hello \
      #|
      #|x := 1;
    ),
  )
  assert_true(out.contains("3|[variable+declaration x]"))
}
