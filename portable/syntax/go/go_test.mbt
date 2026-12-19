///|
fn show(source : String) -> String {
  @syntax.render(source, @go.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|package main
        #|
        #|import "fmt"
        #|
        #|// comment
        #|func main() {
        #|	x := []int{1, 0x1F, 017, 3.5e2, .5}
        #|	switch y := x[0]; y {
        #|	case 1:
        #|		fmt.Println(`raw
        #|string`, 'c', "s\"")
        #|	default:
        #|		/* block */ return
        #|	}
        #|}
      ),
    ),
    content=(
      #|1|[keyword package] [meta main]
      #|2|
      #|3|[keyword import] [string "fmt"]
      #|4|
      #|5|[comment // comment]
      #|6|[keyword func] [function+declaration main][punctuation ()] [punctuation {]
      #|7|	[variable+declaration x] [operator :=] [punctuation []][type+builtin int][punctuation {][number 1][punctuation ,] [number 0x1F][punctuation ,] [number 017][punctuation ,] [number 3.5e2][punctuation ,] [number .5][punctuation }]
      #|8|	[keyword switch] [variable+declaration y] [operator :=] [variable x][punctuation [][number 0][punctuation ];] [variable y] [punctuation {]
      #|9|	[keyword case] [number 1][punctuation :]
      #|10|		[variable fmt][punctuation .][function Println][punctuation (][string `raw]
      #|11|[string string`][punctuation ,] [string 'c'][punctuation ,] [string "s][escape \"][string "][punctuation )]
      #|12|	[keyword default][punctuation :]
      #|13|		[comment /* block */] [keyword return]
      #|14|	[punctuation }]
      #|15|[punctuation }]
      #|
    ),
  )
}

///|
test "lines that carry state" {
  inspect(
    show(
      (
        #|func (s *Server) Handle(w http.ResponseWriter, r *http.Request) error {
        #|	var count, total int
        #|	items := map[string][]*Item{}
        #|	return nil
        #|}
      ),
    ),
    content=(
      #|1|[keyword func] [punctuation (][variable+declaration s] [operator *][type Server][punctuation )] [function+declaration Handle][punctuation (][variable w] [meta http][punctuation .][type ResponseWriter][punctuation ,] [variable r] [operator *][meta http][punctuation .][type Request][punctuation )] [type+builtin error] [punctuation {]
      #|2|	[keyword var] [variable+declaration count][punctuation ,] [variable+declaration total] [type+builtin int]
      #|3|	[variable+declaration items] [operator :=] [keyword map][punctuation [][type+builtin string][punctuation ][]][operator *][type Item][punctuation {}]
      #|4|	[keyword return] [keyword nil]
      #|5|[punctuation }]
      #|
    ),
  )
}
