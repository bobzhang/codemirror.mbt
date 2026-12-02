// The character classes on every target (JavaScript's own expressions on
// JavaScript, the portable versions elsewhere).

///|
test "character classes" {
  let words = ["a", "_", "é", "ß", "日", "-", " ", "", "-é", "ab", "\u{80}"]
  debug_inspect(
    words.map(@commands.is_word_char_basic),
    content=(
      #|[
      #|  true,
      #|  true,
      #|  true,
      #|  true,
      #|  true,
      #|  false,
      #|  false,
      #|  false,
      #|  false,
      #|  true,
      #|  false,
      #|]
    ),
  )
  let marks = ["\u{301}", "a\u{301}", "\u{301}a", "a", "", "\u{FE0F}"]
  debug_inspect(
    marks.map(@commands.is_extending_char),
    content=(
      #|[true, false, true, false, false, true]
    ),
  )
  let spaces = [" ", "\t", "\u{A0}", "\u{FEFF}", "\u{2028}", "x", "", "x y"]
  debug_inspect(
    spaces.map(@commands.is_space_char),
    content=(
      #|[true, true, true, true, true, false, false, true]
    ),
  )
  debug_inspect(
    ["  x", "x", "", "\t \u{A0}", "\u{3000}y"].map(@commands.first_non_space),
    content=(
      #|[2, 0, -1, -1, 1]
    ),
  )
}

///|
test "skipping extending characters" {
  let s = "e\u{301}\u{302}x"
  debug_inspect(
    [
      @commands.skip_extending_chars(s, 1, 1),
      @commands.skip_extending_chars(s, 2, -1),
      @commands.skip_extending_chars(s, 3, 1),
      @commands.skip_extending_chars(s, 4, 1),
      @commands.skip_extending_chars(s, -1, 1),
    ],
    content=(
      #|[3, 0, 3, 4, -1]
    ),
  )
}
