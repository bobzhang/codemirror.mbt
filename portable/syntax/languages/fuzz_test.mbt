// Random text built from the delimiters the scripting modes track must
// tokenize without overlapping or out-of-range tokens.

///|
test "scripting modes survive random input" {
  let alphabet = "\"'`$#{}()[]<>/\\%?:=@!-|&;., \tabcqsmyEOTxr019_\n\n\n"
  let words = [
    "<?php", "?>", "<<EOT", "<<~EOT", "<<<EOT", "EOT", "=begin", "=end", "=pod",
    "=cut", "__END__", "--[[", "]]", "[==[", "\"\"\"", "'''", "f\"", "%w[", "s{",
    "q(", "$(", "${", "#{", "{$", "/*", "*/",
  ]
  let mut seed = 12345
  fn next() -> Int32 {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff
    seed
  }
  for language in ["python", "shell", "ruby", "lua", "perl", "php"] {
    let tokenizer = @languages.tokenizer(language).unwrap()
    for _ in 0..<500 {
      let buf = StringBuilder()
      for _ in 0..<(next() % 200) {
        if next() % 6 == 0 {
          buf.write_string(words[next() % words.length()])
        } else {
          buf.write_char(
            alphabet[next() % alphabet.length()].to_int().unsafe_to_char(),
          )
        }
      }
      let source = buf.to_string()
      let texts = @syntax.lines(source)
      for i, tokens in tokenizer.tokenize(source) {
        let mut last = 0
        for token in tokens {
          assert_true(token.start >= last && token.end <= texts[i].length())
          last = token.end
        }
      }
    }
  }
}
