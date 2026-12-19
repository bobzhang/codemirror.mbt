///|
fn show(source : String) -> String {
  @syntax.render(source, @toml.mode().tokenizer().tokenize(source)[:])
}

///|
test "tables, keys and values" {
  inspect(
    show(
      (
        #|# comment
        #|title = "TOML \"x\" \u00e9"
        #|[owner.name] # table
        #|"quoted key".bare-key = 'C:\path'
        #|dob = 1979-05-27T07:32:00Z
        #|odt = 1979-05-27 07:32:00-08:00
        #|[[products]]
        #|ports = [ 8001, 0x1F, 1_000, -3.14e+2, inf ]
        #|point = { x = 1, y = { z = true } }
        #|nested = [
        #|  { name = "a" }, # first
        #|  [ false ],
        #|]
        #|text = """
        #|Roses are "red" \
        #|  violets"""
        #|raw = '''one
        #|two''' # done
        #|bad = nope
      ),
    ),
    content=(
      #|1|[comment # comment]
      #|2|[property title] [operator =] [string "TOML ][escape \"][string x][escape \"][string  ][escape \u00e9][string "]
      #|3|[punctuation [][heading owner.name][punctuation ]] [comment # table]
      #|4|[property "quoted key"][punctuation .][property bare-key] [operator =] [string 'C:\path']
      #|5|[property dob] [operator =] [number 1979-05-27T07:32:00Z]
      #|6|[property odt] [operator =] [number 1979-05-27 07:32:00-08:00]
      #|7|[punctuation [[][heading products][punctuation ]]]
      #|8|[property ports] [operator =] [punctuation [] [number 8001][punctuation ,] [number 0x1F][punctuation ,] [number 1_000][punctuation ,] [number -3.14e+2][punctuation ,] [number inf] [punctuation ]]
      #|9|[property point] [operator =] [punctuation {] [property x] [operator =] [number 1][punctuation ,] [property y] [operator =] [punctuation {] [property z] [operator =] [keyword true] [punctuation }] [punctuation }]
      #|10|[property nested] [operator =] [punctuation []
      #|11|  [punctuation {] [property name] [operator =] [string "a"] [punctuation },] [comment # first]
      #|12|  [punctuation [] [keyword false] [punctuation ],]
      #|13|[punctuation ]]
      #|14|[property text] [operator =] [string """]
      #|15|[string Roses are "red" ][escape \]
      #|16|[string   violets"""]
      #|17|[property raw] [operator =] [string '''one]
      #|18|[string two'''] [comment # done]
      #|19|[property bad] [operator =] [invalid nope]
      #|
    ),
  )
}

///|
test "a closed inline table leaves no trace in the state" {
  let tokenizer = @toml.mode().tokenizer()
  let (_, after_table) = tokenizer.tokenize_lines(
    @syntax.lines("a = { x = 1 }\nb = 2")[:],
    Abort,
  )
  let (_, after_value) = tokenizer.tokenize_lines(
    @syntax.lines("a = 1\nb = 2")[:],
    Abort,
  )
  assert_eq(after_table[1], after_value[1])
}
