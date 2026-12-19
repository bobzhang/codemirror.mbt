///|
fn show(source : String) -> String {
  @syntax.render(source, @asterisk.mode().tokenizer().tokenize(source)[:])
}

///|
test "dialplan" {
  inspect(
    show(
      (
        #|[globals]
        #|TRUNK=SIP/provider ; outbound
        #|
        #|[internal](!)
        #|exten => _1XX,1,NoOp(Call to ${EXTEN:1})
        #| same => n(dial),Dial(${TRUNK}/${EXTEN},30,tT)
        #| same => n,GotoIf($[${DIALSTATUS} = BUSY]?busy)
        #| same => hint,Set(X="a\;b")
        #|exten => s,1,Custom(x)
        #|include => default
        #|#include "users.conf"
      ),
    ),
    content=(
      #|1|[heading [globals]]
      #|2|[property TRUNK][operator =]SIP/provider [comment ; outbound]
      #|3|
      #|4|[heading [internal]][punctuation (]![punctuation )]
      #|5|[keyword exten] [operator =>] [variable+declaration _1XX][punctuation ,][number 1][punctuation ,][function+builtin NoOp][punctuation (]Call to [variable ${EXTEN:1}][punctuation )]
      #|6| [keyword same] [operator =>] [variable+builtin+readonly n][punctuation (][variable+declaration dial][punctuation ),][function+builtin Dial][punctuation (][variable ${TRUNK}]/[variable ${EXTEN}][punctuation ,][number 30][punctuation ,]tT[punctuation )]
      #|7| [keyword same] [operator =>] [variable+builtin+readonly n][punctuation ,][function+builtin GotoIf][punctuation ($[][variable ${DIALSTATUS}] [operator =] BUSY[punctuation ]]?busy[punctuation )]
      #|8| [keyword same] [operator =>] [variable+builtin+readonly hint][punctuation ,][function+builtin Set][punctuation (]X=[string "a\;b"][punctuation )]
      #|9|[keyword exten] [operator =>] [variable+declaration s][punctuation ,][number 1][punctuation ,][function Custom][punctuation (]x[punctuation )]
      #|10|[keyword include] [operator =>] [variable default]
      #|11|[meta #include] [string "users.conf"]
      #|
    ),
  )
}

///|
test "block comments span lines" {
  inspect(
    show(
      (
        #|exten => 1,1,Answer() ;-- start
        #|still a comment
        #|--; exten => 2,1,Hangup()
      ),
    ),
    content=(
      #|1|[keyword exten] [operator =>] [variable+declaration 1][punctuation ,][number 1][punctuation ,][function+builtin Answer][punctuation ()] [comment ;-- start]
      #|2|[comment still a comment]
      #|3|[comment --;] [keyword exten] [operator =>] [variable+declaration 2][punctuation ,][number 1][punctuation ,][function+builtin Hangup][punctuation ()]
      #|
    ),
  )
}

///|
test "review: an escaped astral character before a block comment" {
  inspect(
    show(
      (
        #|exten => 1,1,NoOp(\😀;-- block
        #|still comment
        #|--;
      ),
    ),
    content=(
      #|1|[keyword exten] [operator =>] [variable+declaration 1][punctuation ,][number 1][punctuation ,][function+builtin NoOp][punctuation (][escape \😀][comment ;-- block]
      #|2|[comment still comment]
      #|3|[comment --;]
      #|
    ),
  )
}

///|
test "review: a statement after a one-line block comment" {
  inspect(
    show(
      (
        #|;-- note --; exten => 2,1,Hangup()
      ),
    ),
    content=(
      #|1|[comment ;-- note --;] [keyword exten] [operator =>] [variable+declaration 2][punctuation ,][number 1][punctuation ,][function+builtin Hangup][punctuation ()]
      #|
    ),
  )
}
