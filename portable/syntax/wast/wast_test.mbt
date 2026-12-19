///|
fn show(source : String) -> String {
  @syntax.render(source, @wast.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|;; WebAssembly text sample
        #|(module
        #|  (type $t0 (func (param i32 i32) (result i32)))
        #|  (import "env" "log" (func $log (param i32)))
        #|  (data (i32.const 0) "hello\00\n\u{1F600}")
        #|  (func $add (export "add") (type $t0) (param $a i32) (param $b i32) (result i32)
        #|    local.get $a
        #|    call $log
        #|    i32.load offset=4 align=4)
        #|  (; outer (; nested ;)
        #|     still comment ;) (func $f (result f64)
        #|    (f64.mul (f64.const 1.5e3) (f64.const -0x1p-2)) (f64.const nan:0x7f) inf)
        #|  (block $done (br_if $done (i32.const 1_000))))
      ),
    ),
    content=(
      #|1|[comment ;; WebAssembly text sample]
      #|2|[punctuation (][keyword module]
      #|3|  [punctuation (][keyword type] [type+declaration $t0] [punctuation (][keyword func] [punctuation (][keyword param] [type+builtin i32] [type+builtin i32][punctuation )] [punctuation (][keyword result] [type+builtin i32][punctuation )))]
      #|4|  [punctuation (][keyword import] [string "env"] [string "log"] [punctuation (][keyword func] [function+declaration $log] [punctuation (][keyword param] [type+builtin i32][punctuation )))]
      #|5|  [punctuation (][keyword data] [punctuation (][keyword i32.const] [number 0][punctuation )] [string "hello][escape \00\n\u{1F600}][string "][punctuation )]
      #|6|  [punctuation (][keyword func] [function+declaration $add] [punctuation (][keyword export] [string "add"][punctuation )] [punctuation (][keyword type] [type $t0][punctuation )] [punctuation (][keyword param] [variable+declaration $a] [type+builtin i32][punctuation )] [punctuation (][keyword param] [variable+declaration $b] [type+builtin i32][punctuation )] [punctuation (][keyword result] [type+builtin i32][punctuation )]
      #|7|    [keyword local.get] [variable $a]
      #|8|    [keyword call] [function $log]
      #|9|    [keyword i32.load] [keyword offset][operator =][number 4] [keyword align][operator =][number 4][punctuation )]
      #|10|  [comment (; outer (; nested ;)]
      #|11|[comment      still comment ;)] [punctuation (][keyword func] [function+declaration $f] [punctuation (][keyword result] [type+builtin f64][punctuation )]
      #|12|    [punctuation (][keyword f64.mul] [punctuation (][keyword f64.const] [number 1.5e3][punctuation )] [punctuation (][keyword f64.const] [number -0x1p-2][punctuation ))] [punctuation (][keyword f64.const] [number nan:0x7f][punctuation )] [number inf][punctuation )]
      #|13|  [punctuation (][keyword block] [variable+declaration $done] [punctuation (][keyword br_if] [variable $done] [punctuation (][keyword i32.const] [number 1_000][punctuation ))))]
      #|
    ),
  )
}
