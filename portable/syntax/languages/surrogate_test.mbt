// A token may not start or end between the two halves of a character
// outside the Basic Multilingual Plane, wherever such a character appears.

///|
fn split_at(language : String, source : String) -> String? {
  guard @languages.tokenizer(language) is Some(tokenizer) else {
    return Some("no \{language}")
  }
  let texts = @syntax.lines(source)
  for i, tokens in tokenizer.tokenize(source) {
    let text = texts[i]
    for token in tokens {
      for at in [token.start, token.end] {
        if at > 0 && at < text.length() && text[at].is_trailing_surrogate() {
          return Some(
            "\{language}: token at \{token.start}..\{token.end} splits a character in \{text}",
          )
        }
      }
    }
  }
  None
}

///|
test "HTML-family modes never split a surrogate pair" {
  let samples = [
    (
      "slim", "a:b c\np#i.c(x=1 y=\"2\") t #{z}\n= link_to x\nstyl:\n  a\n    color red",
    ),
    ("slim", "a b=c d=[1] e={f: 2} *g text\n| text\n/ comment\n- if x\n  p"),
    ("haml", "%p.a#b{c: 1}(d=\"e\") t\n- x = 1\n= y\n/ c\n  d\n-# e\n!!! 5"),
    (
      "pug", "p.a#b(c=\"d\", e=f+1) t #{g}\n- var x = 1\n+m(1, 2)\nscript.\n  var y\n:markdown\n  # h",
    ),
    (
      "pug", "if a\n  p= b\neach x in xs\n  | t\n<div a=\"b\">\ncase z\n  when 1: p",
    ),
    (
      "htmlmixed", "<p a=\"b\" c=d>&amp; t</p>\n<script type=\"x\">var a</script>\n<style>a{b:c}</style>",
    ),
    ("htmlembedded", "<p><% if (a) { %>b<%= c %><%-- d --%></p>"),
    ("ejs", "<p><% if (a) { %>b<%= c %></p>"),
    ("erb", "<p><% if a %>b<%= c %></p>"),
    (
      "vue", "<template><p :a=\"b\">{{ c }}</p></template>\n<script>var d</script>\n<style lang=\"scss\">$e: 1;</style>",
    ),
    ("yaml-frontmatter", "---\na: b\n---\n# c\n*d*"),
  ]
  let found = []
  for sample in samples {
    let (language, source) = sample
    for at in 0..<=source.length() {
      let text = source[:at].to_owned() + "😀" + source[at:].to_owned()
      if split_at(language, text) is Some(message) {
        found.push(message)
        break
      }
    }
  }
  inspect(found.join("\n"), content="")
}

///|
test "HTML-family modes never split a surrogate pair in random text" {
  let alphabet = "\"'`#{}()[]<>/\\%=:.,-|!*+&; \tabpdivx1\n\n"
  let words = [
    "😀", "😀", "😀", "<script>", "</script>", "<style>", "</style>", "<%",
    "%>", "<%=", "{{", "}}", "#{", "---", "script.", "styl:", "javascript:", "markdown:",
    "%p", "- ", "= ", "+m(", "<template>", "</template>", "<!--", "-->", "/ ",
  ]
  let mut seed = 271828
  fn next() -> Int32 {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff
    seed
  }
  let found = []
  for
    language in [
      "htmlmixed", "htmlembedded", "ejs", "erb", "vue", "haml", "pug", "slim", "yaml-frontmatter",
    ] {
    for _ in 0..<500 {
      let buf = StringBuilder()
      for _ in 0..<(next() % 120) {
        if next() % 4 == 0 {
          buf.write_string(words[next() % words.length()])
        } else {
          buf.write_char(
            alphabet[next() % alphabet.length()].to_int().unsafe_to_char(),
          )
        }
      }
      if split_at(language, buf.to_string()) is Some(message) {
        found.push(message)
        break
      }
    }
  }
  inspect(found.join("\n"), content="")
}

///|
test "typst survives random input and splits no surrogate pair" {
  let words = [
    "😀", "😀", "#let ", "#set ", "#if ", " else ", "#for ", " in ", "#context ",
    "```", "```md\n", "`", "/*", "*/", "//", "http://a", "\\u{1f600}", "<a>", "@a[",
    "= ", "- ", "/ a: ", "...", "#f(", "#{", "#[", "$", "\"", "中文", "，", " 1.5em",
    ".b", "a", "\\",
  ]
  let alphabet = "#{}()[]<>$\"`*_=-+/\\.,:;@~ \tab1x\n\n\n"
  let mut seed = 314159
  fn next() -> Int32 {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff
    seed >> 8
  }
  for _ in 0..<2000 {
    let buf = StringBuilder()
    for _ in 0..<(next() % 120) {
      if next() % 3 == 0 {
        buf.write_string(words[next() % words.length()])
      } else {
        buf.write_char(
          alphabet[next() % alphabet.length()].to_int().unsafe_to_char(),
        )
      }
    }
    // The tokenizer aborts on tokens out of order or outside the line.
    assert_eq(split_at("typst", buf.to_string()), None)
  }
}
