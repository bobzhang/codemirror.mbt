///|
fn show(source : String) -> String {
  @syntax.render(source, @nsis.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|; comment
        #|!define VER "1.0"
        #|Name "App ${VER} in $INSTDIR$\r$\n"
        #|Var /GLOBAL counter
        #|Section "Main" SEC01
        #|  SetOutPath $INSTDIR
        #|  File /r "*.*"
        #|  ${If} $0 == 1
        #|    MessageBox MB_OK|MB_ICONINFORMATION 'hi'
        #|  ${EndIf}
        #|  ${GetParent} $R0 $1
        #|  Call .onDone
        #|SectionEnd
        #|/* block
        #| comment */
        #|Function .onInit
        #|  StrCpy $counter 0x1F
        #|  !insertmacro MUI_PAGE_WELCOME
        #|FunctionEnd
      ),
    ),
    content=(
      #|1|[comment ; comment]
      #|2|[meta !define] [variable+declaration VER] [string "1.0"]
      #|3|[keyword Name] [string "App ][variable ${VER}][string  in ][variable+builtin $INSTDIR][escape $\r$\n][string "]
      #|4|[keyword Var] [attribute /GLOBAL] [variable+declaration counter]
      #|5|[keyword Section] [string "Main"] [variable+declaration SEC01]
      #|6|  [keyword SetOutPath] [variable+builtin $INSTDIR]
      #|7|  [keyword File] [attribute /r] [string "*.*"]
      #|8|  [keyword ${If}] [variable+builtin $0] [operator ==] [number 1]
      #|9|    [keyword MessageBox] [variable+builtin+readonly MB_OK][operator |][variable+builtin+readonly MB_ICONINFORMATION] [string 'hi']
      #|10|  [keyword ${EndIf}]
      #|11|  [function+builtin ${GetParent}] [variable+builtin $R0] [variable+builtin $1]
      #|12|  [keyword Call] [function .onDone]
      #|13|[keyword SectionEnd]
      #|14|[comment /* block]
      #|15|[comment  comment */]
      #|16|[keyword Function] [function+declaration .onInit]
      #|17|  [keyword StrCpy] [variable $counter] [number 0x1F]
      #|18|  [meta !insertmacro] [function MUI_PAGE_WELCOME]
      #|19|[keyword FunctionEnd]
      #|
    ),
  )
}

///|
test "variable references stop at a quote" {
  let out = show(
    (
      #|MessageBox MB_OK "a ${" "b}"
      #|StrCpy $0 "a $(b" ; (c)
    ),
  )
  assert_true(out.contains("[string \"a ${\"] [string \"b}\"]"))
  assert_true(out.contains("[string \"a $(b\"] [comment ; (c)]"))
}
