///|
fn show(source : String) -> String {
  @syntax.render(source, @eiffel.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|note
        #|  description: "Hello %"q%" %/65/"
        #|class HELLO
        #|inherit ANY redefine out end
        #|create make
        #|feature
        #|  make
        #|    local x: INTEGER; c: CHARACTER
        #|    do
        #|      x := 0x1F + 12 + 3.5 -- comment
        #|      c := '%N'
        #|      Result := x and then True or else Current.count /= Void
        #|      across 1 |..| 10 as i loop print (i.item) end
        #|      s := "[
        #|        verbatim "text"
        #|      ]"
        #|      t := "first %
        #|        %second"
        #|      a := <<1, 2>>
        #|    end
        #|end
      ),
    ),
    content=(
      #|1|[keyword note]
      #|2|  [variable description][punctuation :] [string "Hello ][escape %"][string q][escape %"][string  ][escape %/65/][string "]
      #|3|[keyword class] [type HELLO]
      #|4|[keyword inherit] [type ANY] [keyword redefine] [variable out] [keyword end]
      #|5|[keyword create] [variable make]
      #|6|[keyword feature]
      #|7|  [variable make]
      #|8|    [keyword local] [variable x][punctuation :] [type INTEGER][punctuation ;] [variable c][punctuation :] [type CHARACTER]
      #|9|    [keyword do]
      #|10|      [variable x] [operator :=] [number 0x1F] [operator +] [number 12] [operator +] [number 3.5] [comment -- comment]
      #|11|      [variable c] [operator :=] [string '][escape %N][string ']
      #|12|      [variable+builtin Result] [operator :=] [variable x] [keyword and] [keyword then] [keyword True] [keyword or] [keyword else] [variable+builtin Current][punctuation .][property count] [operator /=] [keyword Void]
      #|13|      [keyword across] [number 1] [operator |..|] [number 10] [keyword as] [variable i] [keyword loop] [variable print] [punctuation (][variable i][punctuation .][property item][punctuation )] [keyword end]
      #|14|      [variable s] [operator :=] [string "[]
      #|15|[string         verbatim "text"]
      #|16|      [string ]"]
      #|17|      [variable t] [operator :=] [string "first %]
      #|18|        [string %second"]
      #|19|      [variable a] [operator :=] [punctuation <<][number 1][punctuation ,] [number 2][punctuation >>]
      #|20|    [keyword end]
      #|21|[keyword end]
      #|
    ),
  )
}

///|
test "escapes in characters" {
  let out = show("c := '%N'")
  assert_true(out.contains("[string '][escape %N][string ']"), msg=out)
}
