///|
fn show(source : String) -> String {
  @syntax.render(source, @d.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|module demo.app;
        #|import std.stdio, std.algorithm;
        #|/++ nested /+ doc +/ comment +/
        #|/** Doc */ /* plain */
        #|struct Point(T) { T x, y; @property T len() const pure nothrow @safe { return x + y; } }
        #|void main(string[] args) {
        #|  auto xs = [1, 2, 3].map!(a => a * 2).array;
        #|  immutable s = "dq\n" ~ `wysiwyg \n` ~ r"raw" ~ q{token {string}} ~ q"(a(b)c)";
        #|  ulong n = 0xFF_FFUL + 0b1010 + 1.5e3L + xs[1..$];
        #|  scope(exit) writeln("bye", x != y, x !is null);
        #|  char c = '\'';
        #|  string t = q"EOS
        #|heredoc "text"
        #|EOS";
        #|}
      ),
    ),
    content=(
      #|1|[keyword module] [variable demo][punctuation .][variable app][punctuation ;]
      #|2|[keyword import] [variable std][punctuation .][variable stdio][punctuation ,] [variable std][punctuation .][variable algorithm][punctuation ;]
      #|3|[comment+doc /++ nested /+ doc +/ comment +/]
      #|4|[comment+doc /** Doc */] [comment /* plain */]
      #|5|[keyword struct] [type+declaration Point][punctuation (][type T][punctuation )] [punctuation {] [type T] [variable+declaration x][punctuation ,] [variable y][punctuation ;] [meta @property] [type T] [function+declaration len][punctuation ()] [keyword const] [keyword pure] [keyword nothrow] [meta @safe] [punctuation {] [keyword return] [variable x] [operator +] [variable y][punctuation ;] [punctuation }] [punctuation }]
      #|6|[type+builtin void] [function+declaration main][punctuation (][type+builtin string][punctuation []] [variable+declaration args][punctuation )] [punctuation {]
      #|7|  [keyword auto] [variable+declaration xs] [operator =] [punctuation [][number 1][punctuation ,] [number 2][punctuation ,] [number 3][punctuation ].][function map][operator !][punctuation (][variable a] [operator =>] [variable a] [operator *] [number 2][punctuation ).][property array][punctuation ;]
      #|8|  [keyword immutable] [variable+declaration s] [operator =] [string "dq][escape \n][string "] [operator ~] [string `wysiwyg \n`] [operator ~] [string r"raw"] [operator ~] [string q{token {string}}] [operator ~] [string q"(a(b)c)"][punctuation ;]
      #|9|  [type+builtin ulong] [variable+declaration n] [operator =] [number 0xFF_FFUL] [operator +] [number 0b1010] [operator +] [number 1.5e3L] [operator +] [variable xs][punctuation [][number 1][operator ..$][punctuation ];]
      #|10|  [keyword scope][punctuation (][keyword exit][punctuation )] [function writeln][punctuation (][string "bye"][punctuation ,] [variable x] [operator !=] [variable y][punctuation ,] [variable x] [operator !][keyword is] [keyword null][punctuation );]
      #|11|  [type+builtin char] [variable+declaration c] [operator =] [string '][escape \'][string '][punctuation ;]
      #|12|  [type+builtin string] [variable+declaration t] [operator =] [string q"EOS]
      #|13|[string heredoc "text"]
      #|14|[string EOS"][punctuation ;]
      #|15|[punctuation }]
      #|
    ),
  )
}

///|
test "multi-line comments and strings" {
  inspect(
    show(
      (
        #|/+ a /+ b
        #|+/ still +/ int x;
        #|string s = "one
        #|two\t" ~ `x
        #|y`;
      ),
    ),
    content=(
      #|1|[comment /+ a /+ b]
      #|2|[comment +/ still +/] [type+builtin int] [variable+declaration x][punctuation ;]
      #|3|[type+builtin string] [variable+declaration s] [operator =] [string "one]
      #|4|[string two][escape \t][string "] [operator ~] [string `x]
      #|5|[string y`][punctuation ;]
      #|
    ),
  )
}

///|
test "review: non-nesting delimited strings keep one state" {
  let lines = @syntax.lines("auto s = q\"/a/b\nc/d\ne/\";")
  let (_, states) = @d.mode().tokenizer().tokenize_lines(lines[:], Abort)
  // Lines 2 and 3 start inside the same string.
  assert_eq(states[1], states[2])
}

///|
test "review: a nesting delimited string closes only at its quote" {
  inspect(
    show(
      (
        #|auto s = q"(a)b
        #|c)";
      ),
    ),
    content=(
      #|1|[keyword auto] [variable+declaration s] [operator =] [string q"(a)b]
      #|2|[string c)"][punctuation ;]
      #|
    ),
  )
}
