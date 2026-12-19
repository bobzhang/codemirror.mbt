///|
fn show(source : String) -> String {
  @syntax.render(source, @mbox.mode().tokenizer().tokenize(source)[:])
}

///|
test "two messages with folded headers" {
  inspect(
    show(
      (
        #|From user@example.com Mon Jan 1 00:00:00 2017
        #|From: Me Myself <me@example.com>, you@example.org
        #|Subject: Hello
        #|  folded
        #|X-Custom: value
        #|
        #|Body text
        #|Subject: not a header
        #|
        #|From other@example.com Tue Jan 2 00:00:00 2017
        #|To: a@b.c
      ),
    ),
    content=(
      #|1|[meta From] [link user@example.com] [meta Mon Jan 1 00:00:00 2017]
      #|2|[property From][punctuation :] [string Me Myself] [link <me@example.com>][punctuation ,] [link you@example.org]
      #|3|[property Subject][punctuation :] [heading Hello]
      #|4|  [heading folded]
      #|5|[property X-Custom][punctuation :] [string value]
      #|6|
      #|7|Body text
      #|8|Subject: not a header
      #|9|
      #|10|[meta From] [link other@example.com] [meta Tue Jan 2 00:00:00 2017]
      #|11|[property To][punctuation :] [link a@b.c]
      #|
    ),
  )
}

///|
test "a single message without an envelope" {
  inspect(
    show(
      (
        #|Date: Mon, 1 Jan 2017 00:00:00 +0000
        #|Note: not standard, but in the headers
        #|
        #|Note: body text
      ),
    ),
    content=(
      #|1|[property Date][punctuation :] [string Mon, 1 Jan 2017 00:00:00 +0000]
      #|2|[property Note][punctuation :] [string not standard, but in the headers]
      #|3|
      #|4|Note: body text
      #|
    ),
  )
}
