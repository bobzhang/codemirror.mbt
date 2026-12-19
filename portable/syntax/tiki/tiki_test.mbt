///|
fn show(source : String) -> String {
  @syntax.render(source, @tiki.mode().tokenizer().tokenize(source)[:])
}

///|
test "markup" {
  inspect(
    show(
      (
        #|!!! Header
        #|* list item with __bold__
        #|#+ nested
        #|Some __bold__ and ''italic'' and ((WikiLink)) and [http://x.org|label].
        #|||table|row
        #|next|row||
        #|-=title bar=- and --deleted-- and ===underline=== and ::centered:: and ^box^ and -+mono+-
        #|~np~no __parse__~/np~ ~pp~pre
        #|formatted~/pp~
        #|{PLUGIN(name="value" other='x' bare=word, foo=>bar)}content{PLUGIN}
        #|{img src=foo.png}
        #|{DIV(class="a
        #|b")}x{DIV}
        #|::multi
        #|line::
        #|---
      ),
    ),
    content=(
      #|1|[heading !!! Header]
      #|2|[punctuation *] list item with [strong __bold__]
      #|3|[punctuation #+] nested
      #|4|Some [strong __bold__] and [emphasis ''italic''] and [link ((WikiLink))] and [link [http://x.org|label]].
      #|5|[punctuation ||]table[punctuation |]row
      #|6|next[punctuation |]row[punctuation ||]
      #|7|[heading -=title bar=-] and [deleted --deleted--] and [emphasis ===underline===] and [punctuation ::]centered[punctuation ::] and [punctuation ^]box[punctuation ^] and [string -+mono+-]
      #|8|[meta ~np~]no __parse__[meta ~/np~] [meta ~pp~][string pre]
      #|9|[string formatted][meta ~/pp~]
      #|10|[tag {PLUGIN][punctuation (][attribute name][operator =][string "value"] [attribute other][operator =][string 'x'] [attribute bare][operator =][string word][punctuation ,] [attribute foo][operator =>][string bar][punctuation )][tag }]content[tag {PLUGIN}]
      #|11|[tag {img] [attribute src][operator =][string foo.png][tag }]
      #|12|[tag {DIV][punctuation (][attribute class][operator =][string "a]
      #|13|[string b"][punctuation )][tag }]x[tag {DIV}]
      #|14|[punctuation ::]multi
      #|15|line[punctuation ::]
      #|16|[punctuation ---]
      #|
    ),
  )
}

///|
test "review: `::` and `^` leave the state alone" {
  let (_, states) = @tiki.mode()
    .tokenizer()
    .tokenize_lines(@syntax.lines("a :: b ^ c\nd")[:], Abort)
  assert_eq(states[1], states[0])
}
