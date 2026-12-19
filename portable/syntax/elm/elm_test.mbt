///|
fn show(source : String) -> String {
  @syntax.render(source, @elm.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|module Main exposing (..)
        #|{-| The docs. -}
        #|import Html exposing (text)
        #|main =
        #|  text "Hello \"x\" \u{1F600}"
        #|type alias Model = { x : Int, y : Maybe String }
        #|f x = if x > 0x1F then 'c' else List.map ((+) 1) [1.5e3]
        #|shader = [glsl| void main() {
        #|} |]
        #|s = """multi {- not a comment
        #|line"""
      ),
    ),
    content=(
      #|1|[keyword module] [type Main] [keyword exposing] [punctuation (][operator ..][punctuation )]
      #|2|[comment+doc {-| The docs. -}]
      #|3|[keyword import] [type Html] [keyword exposing] [punctuation (][variable text][punctuation )]
      #|4|[variable+declaration main] [operator =]
      #|5|  [variable text] [string "Hello ][escape \"][string x][escape \"][string  ][escape \u{1F600}][string "]
      #|6|[keyword type] [keyword alias] [type+declaration Model] [operator =] [punctuation {] [variable x] [operator :] [type+builtin Int][punctuation ,] [variable y] [operator :] [type+builtin Maybe] [type+builtin String] [punctuation }]
      #|7|[variable+declaration f] [variable x] [operator =] [keyword if] [variable x] [operator >] [number 0x1F] [keyword then] [string 'c'] [keyword else] [meta List.][variable map] [punctuation ((][operator +][punctuation )] [number 1][punctuation )] [punctuation [][number 1.5e3][punctuation ]]
      #|8|[variable+declaration shader] [operator =] [string [glsl| void main() {]
      #|9|[string } |]]
      #|10|[variable+declaration s] [operator =] [string """multi {- not a comment]
      #|11|[string line"""]
      #|
    ),
  )
}
