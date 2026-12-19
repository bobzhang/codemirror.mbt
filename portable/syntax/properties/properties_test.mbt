///|
fn show(source : String) -> String {
  @syntax.render(source, @properties.mode().tokenizer().tokenize(source)[:])
}

///|
test "entries, sections and continued values" {
  inspect(
    show(
      (
        #|# comment
        #|; ini comment
        #|[section.name] ; trailing
        #|key = value
        #|path: C:\\dir\u00e9
        #|multi = first \
        #|    second\
        #|  third
        #|bare
        #|escaped\=key = v
      ),
    ),
    content=(
      #|1|[comment # comment]
      #|2|[comment ; ini comment]
      #|3|[punctuation [][heading section.name][punctuation ]] [comment ; trailing]
      #|4|[property key] [operator =] [string value]
      #|5|[property path][punctuation :] [string C:][escape \\][string dir][escape \u00e9]
      #|6|[property multi] [operator =] [string first ][escape \]
      #|7|    [string second][escape \]
      #|8|  [string third]
      #|9|[property bare]
      #|10|[property escaped\=key] [operator =] [string v]
      #|
    ),
  )
}
