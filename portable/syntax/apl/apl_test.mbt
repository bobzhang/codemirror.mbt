///|
fn show(source : String) -> String {
  @syntax.render(source, @apl.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|⍝ comment
        #|X←⍳10
        #|+/X×2
        #|'it''s' "dq"
        #|(⍴X)⍴¯1.5 ⍬ 2E¯3 1J2
        #|A∘.×B ⌽⊖X # c
        #|avg←{(+/⍵)÷≢⍵}
        #|:If ⎕IO=1 ⋄ →0 ⋄ :EndIf
      ),
    ),
    content=(
      #|1|[comment ⍝ comment]
      #|2|[variable+declaration X][operator ←][function+builtin ⍳][number 10]
      #|3|[function+builtin +][operator /][variable X][function+builtin ×][number 2]
      #|4|[string 'it''s'] [string "dq"]
      #|5|[punctuation (][function+builtin ⍴][variable X][punctuation )][function+builtin ⍴][number ¯1.5] [variable+builtin+readonly ⍬] [number 2E¯3] [number 1J2]
      #|6|[variable A][operator ∘.][function+builtin ×][variable B] [function+builtin ⌽⊖][variable X] [comment # c]
      #|7|[variable+declaration avg][operator ←][punctuation {(][function+builtin +][operator /][variable+builtin ⍵][punctuation )][function+builtin ÷≢][variable+builtin ⍵][punctuation }]
      #|8|[keyword :If] [variable+builtin ⎕IO][function+builtin =][number 1] [punctuation ⋄] [operator →][number 0] [punctuation ⋄] [keyword :EndIf]
      #|
    ),
  )
}
