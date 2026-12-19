///|
fn show(source : String) -> String {
  @syntax.render(source, @cobol.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|000100 IDENTIFICATION DIVISION.
        #|000200 PROGRAM-ID. HELLO.
        #|      * comment line
        #|000250 DATA DIVISION.
        #|000260 01  WS-X PIC S9(5)V99 VALUE ZERO.
        #|000270 01  WS-NAME PICTURE IS X(10).
        #|000400 PROCEDURE DIVISION.
        #|000410 MAIN-PARA.
        #|           DISPLAY "Hello ""quoted""" 'x'. *> inline
        #|           MOVE 12.5 TO WS-X -3 +4.
        #|           COMPUTE WS-X = WS-X ** 2 + 1.
        #|           STOP RUN.                                            AAAAAAAA
      ),
    ),
    content=(
      #|1|[comment 000100] [keyword IDENTIFICATION] [keyword DIVISION][punctuation .]
      #|2|[comment 000200] [keyword PROGRAM-ID][punctuation .] [function+declaration HELLO][punctuation .]
      #|3|      [comment * comment line]
      #|4|[comment 000250] [keyword DATA] [keyword DIVISION][punctuation .]
      #|5|[comment 000260] [number 01]  [variable+declaration WS-X] [keyword PIC] [type S9(5)V99] [keyword VALUE] [variable+builtin+readonly ZERO][punctuation .]
      #|6|[comment 000270] [number 01]  [variable+declaration WS-NAME] [keyword PICTURE] [keyword IS] [type X(10)][punctuation .]
      #|7|[comment 000400] [keyword PROCEDURE] [keyword DIVISION][punctuation .]
      #|8|[comment 000410] [function+declaration MAIN-PARA][punctuation .]
      #|9|           [keyword DISPLAY] [string "Hello ][escape ""][string quoted][escape ""][string "] [string 'x'][punctuation .] [comment *> inline]
      #|10|           [keyword MOVE] [number 12.5] [keyword TO] [variable WS-X] [number -3] [number +4][punctuation .]
      #|11|           [keyword COMPUTE] [variable WS-X] [operator =] [variable WS-X] [operator **] [number 2] [operator +] [number 1][punctuation .]
      #|12|           [keyword STOP] [keyword RUN][punctuation .]                                            [variable AAAAAAAA]
      #|
    ),
  )
}
