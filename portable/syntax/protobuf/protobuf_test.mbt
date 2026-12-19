///|
fn show(source : String) -> String {
  @syntax.render(source, @protobuf.mode().tokenizer().tokenize(source)[:])
}

///|
test "sample" {
  inspect(
    show(
      (
        #|syntax = "proto3";
        #|package foo.bar.v1;
        #|import "google/protobuf/timestamp.proto";
        #|option java_package = "com.example\t\x41";
        #|/** A message
        #|    spanning lines. */
        #|message Foo {
        #|  required int32 id = 1 [default = -0x1F, (my.opt) = true];
        #|  repeated Bar bars = 2; // trailing
        #|  google.protobuf.Timestamp at = 3;
        #|  map<string, Bar> index = 4;
        #|  oneof choice { string name = 5; bytes b = 6; }
        #|  reserved 7 to max;
        #|  enum Kind { KIND_UNSPECIFIED = 0; KIND_A = 1; }
        #|}
        #|service S { rpc Get(stream Foo) returns (Foo); }
      ),
    ),
    content=(
      #|1|[keyword syntax] [operator =] [string "proto3"][punctuation ;]
      #|2|[keyword package] [variable foo][punctuation .][variable bar][punctuation .][variable v1][punctuation ;]
      #|3|[keyword import] [string "google/protobuf/timestamp.proto"][punctuation ;]
      #|4|[keyword option] [property java_package] [operator =] [string "com.example][escape \t\x41][string "][punctuation ;]
      #|5|[comment+doc /** A message]
      #|6|[comment+doc     spanning lines. */]
      #|7|[keyword message] [type+declaration Foo] [punctuation {]
      #|8|  [keyword required] [type+builtin int32] [property+declaration id] [operator =] [number 1] [punctuation [][keyword default] [operator =] [operator -][number 0x1F][punctuation ,] [punctuation (][property my][punctuation .][property opt][punctuation )] [operator =] [keyword true][punctuation ];]
      #|9|  [keyword repeated] [type Bar] [property+declaration bars] [operator =] [number 2][punctuation ;] [comment // trailing]
      #|10|  [type google][punctuation .][type protobuf][punctuation .][type Timestamp] [property+declaration at] [operator =] [number 3][punctuation ;]
      #|11|  [keyword map][punctuation <][type+builtin string][punctuation ,] [type Bar][punctuation >] [property+declaration index] [operator =] [number 4][punctuation ;]
      #|12|  [keyword oneof] [property+declaration choice] [punctuation {] [type+builtin string] [property+declaration name] [operator =] [number 5][punctuation ;] [type+builtin bytes] [property+declaration b] [operator =] [number 6][punctuation ;] [punctuation }]
      #|13|  [keyword reserved] [number 7] [keyword to] [keyword max][punctuation ;]
      #|14|  [keyword enum] [type+declaration Kind] [punctuation {] [property+declaration KIND_UNSPECIFIED] [operator =] [number 0][punctuation ;] [property+declaration KIND_A] [operator =] [number 1][punctuation ;] [punctuation }]
      #|15|[punctuation }]
      #|16|[keyword service] [type+declaration S] [punctuation {] [keyword rpc] [function+declaration Get][punctuation (][keyword stream] [type Foo][punctuation )] [keyword returns] [punctuation (][type Foo][punctuation );] [punctuation }]
      #|
    ),
  )
}

///|
test "review: a bare /** opens a doc comment" {
  inspect(
    show(
      (
        #|/**
        #| * Message doc.
        #| */
        #|/**/ /***/
      ),
    ),
    content=(
      #|1|[comment+doc /**]
      #|2|[comment+doc  * Message doc.]
      #|3|[comment+doc  */]
      #|4|[comment /**/] [comment+doc /***/]
      #|
    ),
  )
}
