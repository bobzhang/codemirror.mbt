///|
fn show(source : String) -> String {
  @syntax.render(source, @vbscript.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|' comment
        #|Option Explicit
        #|Dim x, y(10) : Const Max = &H1F
        #|Class Account
        #|  Private balance
        #|  Public Property Get Total()
        #|    Total = balance * 1.5e2
        #|  End Property
        #|End Class
        #|Function F(ByVal a, b)
        #|  F = Len(a) Mod 2 + b.Count
        #|  MsgBox "Hello ""q""", vbOKOnly, #1/1/2000#
        #|  If Err.Number <> 0 And Not IsEmpty(x) Then WScript.Echo "unterminated
        #|End Function
        #|REM another comment
        #|Set o = CreateObject("Scripting.Dictionary") : o.Add "k", Nothing
      ),
    ),
    content=(
      #|1|[comment ' comment]
      #|2|[keyword Option] [keyword Explicit]
      #|3|[keyword Dim] [variable+declaration x][punctuation ,] [variable+declaration y][punctuation (][number 10][punctuation )] [punctuation :] [keyword Const] [variable+declaration Max] [operator =] [number &H1F]
      #|4|[keyword Class] [type+declaration Account]
      #|5|  [keyword Private] [variable+declaration balance]
      #|6|  [keyword Public] [keyword Property] [keyword Get] [property+declaration Total][punctuation ()]
      #|7|    [variable Total] [operator =] [variable balance] [operator *] [number 1.5e2]
      #|8|  [keyword End] [keyword Property]
      #|9|[keyword End] [keyword Class]
      #|10|[keyword Function] [function+declaration F][punctuation (][keyword ByVal] [variable+declaration a][punctuation ,] [variable+declaration b][punctuation )]
      #|11|  [variable F] [operator =] [function+builtin Len][punctuation (][variable a][punctuation )] [operator Mod] [number 2] [operator +] [variable b][punctuation .][property Count]
      #|12|  [function+builtin MsgBox] [string "Hello ][escape ""][string q][escape ""][string "][punctuation ,] [variable+builtin+readonly vbOKOnly][punctuation ,] [number #1/1/2000#]
      #|13|  [keyword If] [variable+builtin Err][punctuation .][property Number] [operator <>] [number 0] [operator And] [operator Not] [function+builtin IsEmpty][punctuation (][variable x][punctuation )] [keyword Then] [variable+builtin WScript][punctuation .][property Echo] [string "unterminated]
      #|14|[keyword End] [keyword Function]
      #|15|[comment REM another comment]
      #|16|[keyword Set] [variable o] [operator =] [function+builtin CreateObject][punctuation (][string "Scripting.Dictionary"][punctuation )] [punctuation :] [variable o][punctuation .][property Add] [string "k"][punctuation ,] [keyword Nothing]
      #|
    ),
  )
}

///|
test "asp objects" {
  let asp = @vbscript.mode(asp=true).tokenizer()
  let source = "Response.Write Request(\"q\")"
  inspect(
    @syntax.render(source, asp.tokenize(source)[:]),
    content=(
      #|1|[variable+builtin Response][punctuation .][property Write] [variable+builtin Request][punctuation (][string "q"][punctuation )]
      #|
    ),
  )
}

///|
test "review: & concatenates, &O is octal, Rem after . is a member" {
  inspect(
    show(
      (
        #|s = "id="&123 & &O17 & &H1F
        #|x = obj.Rem + 1 : Rem done
      ),
    ),
    content=(
      #|1|[variable s] [operator =] [string "id="][operator &][number 123] [operator &] [number &O17] [operator &] [number &H1F]
      #|2|[variable x] [operator =] [variable obj][punctuation .][property Rem] [operator +] [number 1] [punctuation :] [comment Rem done]
      #|
    ),
  )
}
