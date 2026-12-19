///|
fn show(source : String) -> String {
  @syntax.render(source, @z80.mode().tokenizer().tokenize(source)[:])
}

///|
fn show_ez80(source : String) -> String {
  @syntax.render(source, @z80.mode(ez80=true).tokenizer().tokenize(source)[:])
}

///|
test "z80" {
  inspect(
    show(
      (
        #|start:  ld a, (hl)
        #|        jp nz, loop ; comment
        #|        ld b, 0FFh
        #|        .org 100h
        #|#define X 3
        #|        db "str\"", 'a', $1F, %0101
        #|        ld ixh, 1
        #|        ex af, af'
        #|        ret c
        #|count   equ $ - start
      ),
    ),
    content=(
      #|1|[variable+declaration start][punctuation :]  [keyword ld] [variable+builtin a][punctuation ,] [punctuation (][variable+builtin hl][punctuation )]
      #|2|        [keyword jp] [keyword nz][punctuation ,] [variable loop] [comment ; comment]
      #|3|        [keyword ld] [variable+builtin b][punctuation ,] [number 0FFh]
      #|4|        [meta .org] [number 100h]
      #|5|[meta #define] [variable+declaration X] [number 3]
      #|6|        [meta db] [string "str\""][punctuation ,] [number 'a'][punctuation ,] [number $1F][punctuation ,] [number %0101]
      #|7|        [keyword ld] [variable+builtin ixh][punctuation ,] [number 1]
      #|8|        [keyword ex] [variable+builtin af][punctuation ,] [variable+builtin af']
      #|9|        [keyword ret] [keyword c]
      #|10|[variable+declaration count]   [meta equ] [variable+builtin $] [operator -] [variable start]
      #|
    ),
  )
}

///|
test "ez80" {
  inspect(
    show_ez80(
      (
        #|        ld.sil a, (ix+1)
        #|        call.lil func
        #|        lea ix, iy+2
        #|        ld mb, a
      ),
    ),
    content=(
      #|1|        [keyword ld.sil] [variable+builtin a][punctuation ,] [punctuation (][variable+builtin ix][operator +][number 1][punctuation )]
      #|2|        [keyword call.lil] [variable func]
      #|3|        [keyword lea] [variable+builtin ix][punctuation ,] [variable+builtin iy][operator +][number 2]
      #|4|        [keyword ld] [variable+builtin mb][punctuation ,] [variable+builtin a]
      #|
    ),
  )
}

///|
test "ez80: conditions after suffixed jumps" {
  let out = show_ez80("  jp.lil nz, loop\n  ret.l c")
  assert_true(out.contains("[keyword jp.lil] [keyword nz]"), msg=out)
  assert_true(out.contains("[keyword ret.l] [keyword c]"), msg=out)
}
