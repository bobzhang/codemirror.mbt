///|
fn show(source : String) -> String {
  @syntax.render(source, @ttcn_cfg.mode().tokenizer().tokenize(source)[:])
}

///|
test "sections" {
  inspect(
    show(
      (
        #|# comment
        #|[LOGGING]
        #|LogFile := "log.txt" // trailing
        #|FileMask := TTCN_ERROR | TTCN_USER | MATCHING_DONE
        #|[MODULE_PARAMETERS]
        #|tsp_port := 5060
        #|tsp_name := "multi
        #|line"
        #|/* block
        #|   comment */
        #|[EXECUTE]
        #|Foo.tc 12 '01'B
      ),
    ),
    content=(
      #|1|[comment # comment]
      #|2|[punctuation [][heading LOGGING][punctuation ]]
      #|3|[keyword LogFile] [operator :=] [string "log.txt"] [comment // trailing]
      #|4|[keyword FileMask] [operator :=] [variable+builtin+readonly TTCN_ERROR] [operator |] [variable+builtin+readonly TTCN_USER] [operator |] [variable+builtin+readonly MATCHING_DONE]
      #|5|[punctuation [][heading MODULE_PARAMETERS][punctuation ]]
      #|6|[property tsp_port] [operator :=] [number 5060]
      #|7|[property tsp_name] [operator :=] [string "multi]
      #|8|[string line"]
      #|9|[comment /* block]
      #|10|[comment    comment */]
      #|11|[punctuation [][heading EXECUTE][punctuation ]]
      #|12|[variable Foo][punctuation .][variable tc] [number 12] [string '01'B]
      #|
    ),
  )
}
