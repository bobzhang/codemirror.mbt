///|
fn show(source : String) -> String {
  @syntax.render(source, @vb.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|' comment
        #|#Region "Main" ' note
        #|Imports System.Collections.Generic
        #|<Serializable()> Public Class Point(Of T) : Inherits Base
        #|  Private Shared Function Area(ByVal p As Point, Optional n As Integer = 0) As Double
        #|    Dim x As Integer = &H1F + 1.5F + 10L, y = #1/1/2000#
        #|    Dim items As New List(Of String)
        #|    If x > 0 AndAlso Not p Is Nothing Then
        #|      Console.WriteLine("Hello ""q""" & $"{x + 1} and {{x}}")
        #|    End If
        #|    Rem old style comment
        #|    Return Me.Width * p.Height
        #|  End Function
        #|  Dim s = "first
        #|second"
        #|End Class
      ),
    ),
    content=(
      #|1|[comment ' comment]
      #|2|[meta #Region "Main" ][comment ' note]
      #|3|[keyword Imports] [variable System][punctuation .][variable Collections][punctuation .][variable Generic]
      #|4|[meta <Serializable()>] [keyword Public] [keyword Class] [type+declaration Point][punctuation (][keyword Of] [type T][punctuation )] [punctuation :] [keyword Inherits] [type Base]
      #|5|  [keyword Private] [keyword Shared] [keyword Function] [function+declaration Area][punctuation (][keyword ByVal] [variable+declaration p] [keyword As] [type Point][punctuation ,] [keyword Optional] [variable+declaration n] [keyword As] [type+builtin Integer] [operator =] [number 0][punctuation )] [keyword As] [type+builtin Double]
      #|6|    [keyword Dim] [variable+declaration x] [keyword As] [type+builtin Integer] [operator =] [number &H1F] [operator +] [number 1.5F] [operator +] [number 10L][punctuation ,] [variable+declaration y] [operator =] [number #1/1/2000#]
      #|7|    [keyword Dim] [variable+declaration items] [keyword As] [keyword New] [type List][punctuation (][keyword Of] [type+builtin String][punctuation )]
      #|8|    [keyword If] [variable x] [operator >] [number 0] [operator AndAlso] [operator Not] [variable p] [operator Is] [keyword Nothing] [keyword Then]
      #|9|      [variable Console][punctuation .][function WriteLine][punctuation (][string "Hello ][escape ""][string q][escape ""][string "] [operator &] [string $"][escape {][variable x] [operator +] [number 1][escape }][string  and ][escape {{][string x][escape }}][string "][punctuation )]
      #|10|    [keyword End] [keyword If]
      #|11|    [comment Rem old style comment]
      #|12|    [keyword Return] [variable+builtin Me][punctuation .][property Width] [operator *] [variable p][punctuation .][property Height]
      #|13|  [keyword End] [keyword Function]
      #|14|  [keyword Dim] [variable+declaration s] [operator =] [string "first]
      #|15|[string second"]
      #|16|[keyword End] [keyword Class]
      #|
    ),
  )
}

///|
test "review: lambdas declare no function, Rem after . is a member" {
  inspect(
    show(
      (
        #|Dim f = Function(x As Integer) x + 1
        #|Dim a = Sub(y) Console.WriteLine(y)
        #|x = obj.Rem + 1 : Rem done
      ),
    ),
    content=(
      #|1|[keyword Dim] [variable+declaration f] [operator =] [keyword Function][punctuation (][variable+declaration x] [keyword As] [type+builtin Integer][punctuation )] [variable x] [operator +] [number 1]
      #|2|[keyword Dim] [variable+declaration a] [operator =] [keyword Sub][punctuation (][variable y][punctuation )] [variable Console][punctuation .][function WriteLine][punctuation (][variable y][punctuation )]
      #|3|[variable x] [operator =] [variable obj][punctuation .][property Rem] [operator +] [number 1] [punctuation :] [comment Rem done]
      #|
    ),
  )
}
