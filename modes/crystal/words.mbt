///|
fn keyword(word : StringView) -> Bool {
  match word {
    "abstract"
    | "alias"
    | "as"
    | "asm"
    | "begin"
    | "break"
    | "case"
    | "class"
    | "def"
    | "do"
    | "else"
    | "elsif"
    | "end"
    | "ensure"
    | "enum"
    | "extend"
    | "for"
    | "fun"
    | "if"
    | "include"
    | "instance_sizeof"
    | "lib"
    | "macro"
    | "module"
    | "next"
    | "of"
    | "out"
    | "pointerof"
    | "private"
    | "protected"
    | "rescue"
    | "return"
    | "require"
    | "select"
    | "sizeof"
    | "struct"
    | "super"
    | "then"
    | "type"
    | "typeof"
    | "uninitialized"
    | "union"
    | "unless"
    | "until"
    | "when"
    | "while"
    | "with"
    | "yield"
    | "__DIR__"
    | "__END_LINE__"
    | "__FILE__"
    | "__LINE__" => true
    _ => false
  }
}

///|
fn indent_word(word : StringView) -> Bool {
  match word {
    "def"
    | "fun"
    | "macro"
    | "class"
    | "module"
    | "struct"
    | "lib"
    | "enum"
    | "union"
    | "do"
    | "for" => true
    _ => false
  }
}

///|
fn expression_word(word : StringView) -> Bool {
  match word {
    "if" | "unless" | "case" | "while" | "until" | "begin" | "then" => true
    _ => false
  }
}
