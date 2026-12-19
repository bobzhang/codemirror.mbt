///|
fn show(source : String) -> String {
  @syntax.render(source, @moonbit.mode().tokenizer().tokenize(source)[:])
}

///|
test "definitions" {
  inspect(
    show(
      (
        #|pub(all) struct Line[T] {
        #|  text~ : String
        #|}
        #|fn[T : Eq] Columns::at(self : Columns, x? : Int) -> Int32 {
        #|  let mut extra = @list.empty().length() + self.0
        #|  const MAX = 0x7f
        #|  Map::new(capacity=3).get("a\{b + c}\n").unwrap()
        #|}
      ),
    ),
    content=(
      #|1|[keyword pub][punctuation (][variable all][punctuation )] [keyword struct] [type+declaration Line][punctuation [][type T][punctuation ]] [punctuation {]
      #|2|  [attribute text~] [punctuation :] [type+builtin String]
      #|3|[punctuation }]
      #|4|[keyword fn][punctuation [][type T] [punctuation :] [type Eq][punctuation ]] [type Columns][punctuation ::][function+declaration at][punctuation (][variable+builtin self] [punctuation :] [type Columns][punctuation ,] [attribute x?] [punctuation :] [type+builtin Int][punctuation )] [operator ->] [type+builtin Int32] [punctuation {]
      #|5|  [keyword let] [keyword mut] [variable+declaration extra] [operator =] [meta @list][punctuation .][function empty][punctuation ().][function length][punctuation ()] [operator +] [variable+builtin self][punctuation .][number 0]
      #|6|  [keyword const] [variable+declaration+readonly MAX] [operator =] [number 0x7f]
      #|7|  [type+builtin Map][punctuation ::][function new][punctuation (][variable capacity][operator =][number 3][punctuation ).][function get][punctuation (][string "a][escape \{][variable b] [operator +] [variable c][escape }\n][string "][punctuation ).][function unwrap][punctuation ()]
      #|8|[punctuation }]
      #|
    ),
  )
}

///|
test "option types are not labels" {
  inspect(
    show(
      (
        #|fn f(x? : Int, y~ : String?) -> Int32? { x }
      ),
    ),
    content=(
      #|1|[keyword fn] [function+declaration f][punctuation (][attribute x?] [punctuation :] [type+builtin Int][punctuation ,] [attribute y~] [punctuation :] [type+builtin String][operator ?][punctuation )] [operator ->] [type+builtin Int32][operator ?] [punctuation {] [variable x] [punctuation }]
      #|
    ),
  )
}
