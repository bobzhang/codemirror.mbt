///|
fn show(source : String) -> String {
  @syntax.render(source, @troff.mode().tokenizer().tokenize(source)[:])
}

///|
test "a man page" {
  inspect(
    show(
      (
        #|.TH TITLE 1
        #|.SH NAME
        #|.B bold
        #|\fBbold\fR \m[red]x\s+2y \(em \*(Tm
        #|.\" comment
        #|.PP
        #|Some \fIitalic
        #|text\fP and \h'1i' more \" trailing comment
        #|.  br
        #|text-word here
      ),
    ),
    content=(
      #|1|[keyword .TH] [heading TITLE 1]
      #|2|[keyword .SH] [heading NAME]
      #|3|[keyword .B] [strong bold]
      #|4|[escape \fB][strong bold][escape \fR] [escape \m[red]]x[escape \s+2]y [escape \(em] [escape \*(Tm]
      #|5|[comment .\" comment]
      #|6|[keyword .PP]
      #|7|Some [escape \fI][emphasis italic]
      #|8|[emphasis text][escape \fP] and [escape \h'1i'] more [comment \" trailing comment]
      #|9|[keyword .  br]
      #|10|text-word here
      #|
    ),
  )
}
