///|
fn show(source : String) -> String {
  @syntax.render(source, @gas.mode().tokenizer().tokenize(source)[:])
}

///|
fn show_arm(source : String) -> String {
  @syntax.render(
    source,
    @gas.mode(architecture=Arm).tokenizer().tokenize(source)[:],
  )
}

///|
test "x86" {
  inspect(
    show(
      (
        #|# comment
        #|.section .text
        #|.globl main
        #|main:
        #|  movl $0x1F, %eax   # trailing
        #|  pushq %rbp; popq %rbp
        #|  leaq 8(%rsp,%rax,4), %rdi
        #|  /* block
        #|  */ call printf@PLT
        #|  .ascii "str\"ing\n"
        #|x = 5
        #|.L1: jmp .L1
      ),
    ),
    content=(
      #|1|[comment # comment]
      #|2|[meta .section] [variable .text]
      #|3|[meta .globl] [variable main]
      #|4|[variable+declaration main][punctuation :]
      #|5|  [keyword movl] [operator $][number 0x1F][punctuation ,] [variable+builtin %eax]   [comment # trailing]
      #|6|  [keyword pushq] [variable+builtin %rbp][punctuation ;] [keyword popq] [variable+builtin %rbp]
      #|7|  [keyword leaq] [number 8][punctuation (][variable+builtin %rsp][punctuation ,][variable+builtin %rax][punctuation ,][number 4][punctuation ),] [variable+builtin %rdi]
      #|8|  [comment /* block]
      #|9|[comment   */] [keyword call] [variable printf@PLT]
      #|10|  [meta .ascii] [string "str][escape \"][string ing][escape \n][string "]
      #|11|[variable+declaration x] [operator =] [number 5]
      #|12|[variable+declaration .L1][punctuation :] [keyword jmp] [variable .L1]
      #|
    ),
  )
}

///|
test "arm" {
  inspect(
    show_arm(
      (
        #|@ comment
        #|.syntax unified
        #|start:
        #|  mov r0, #10
        #|  ldr r1, =label   @ load
        #|  push {r4, lr}
        #|  ldr r2, [sp, #-4]!
        #|  bx lr
      ),
    ),
    content=(
      #|1|[comment @ comment]
      #|2|[meta .syntax] [variable unified]
      #|3|[variable+declaration start][punctuation :]
      #|4|  [keyword mov] [variable+builtin r0][punctuation ,] [number #10]
      #|5|  [keyword ldr] [variable+builtin r1][punctuation ,] [operator =][variable label]   [comment @ load]
      #|6|  [keyword push] [punctuation {][variable+builtin r4][punctuation ,] [variable+builtin lr][punctuation }]
      #|7|  [keyword ldr] [variable+builtin r2][punctuation ,] [punctuation [][variable+builtin sp][punctuation ,] [number #-4][punctuation ]!]
      #|8|  [keyword bx] [variable+builtin lr]
      #|
    ),
  )
}

///|
test "/*/ opens a comment rather than closing it" {
  let out = show("/*/\n  movl $1, %eax\n*/")
  assert_true(out.contains("2|[comment   movl $1, %eax]"), msg=out)
}

///|
test "arm: @ after a register starts a comment" {
  let out = show_arm("  mov r0, r1@ copy arg")
  assert_true(
    out.contains("[variable+builtin r1][comment @ copy arg]"),
    msg=out,
  )
}
