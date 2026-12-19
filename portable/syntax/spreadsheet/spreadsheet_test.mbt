///|
fn show(source : String) -> String {
  @syntax.render(source, @spreadsheet.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|=SUM(A1:B2)+$C$3*2.5%-1E3
        #|='Sheet 1'!A1&"say ""hi"""&Sheet2!B$4
        #|=Table1[Col\]umn]+IF(A1>=0,TRUE,{1,2;3,4}) 12abc #N/A myName
      ),
    ),
    content=(
      #|1|[operator =][function+builtin SUM][punctuation (][variable A1][operator :][variable B2][punctuation )][operator +][variable $C$3][operator *][number 2.5%][operator -][number 1E3]
      #|2|[operator =][meta 'Sheet 1'][punctuation !][variable A1][operator &][string "say ][escape ""][string hi][escape ""][string "][operator &][meta Sheet2][punctuation !][variable B$4]
      #|3|[operator =][variable Table1][punctuation [][property Col][escape \]][property umn][punctuation ]][operator +][function+builtin IF][punctuation (][variable A1][operator >=][number 0][punctuation ,][keyword TRUE][punctuation ,{][number 1][punctuation ,][number 2][punctuation ;][number 3][punctuation ,][number 4][punctuation })] [invalid 12abc] [variable+builtin+readonly #N/A] [variable myName]
      #|
    ),
  )
}

///|
test "function and sheet names are not cell references" {
  let out = show(
    (
      #|=LOG10(A1)+DEC2HEX(255)+Q1_Sales!A1+$C
    ),
  )
  assert_true(out.contains("[function+builtin LOG10]"))
  assert_true(out.contains("[function+builtin DEC2HEX]"))
  assert_true(out.contains("[meta Q1_Sales]"))
  assert_true(out.contains("[variable $C]"))
}
