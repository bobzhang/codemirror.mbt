///|
let block_keywords_str : String = "body catch class do else enum for foreach foreach_reverse if in interface mixin " +
  "out scope struct switch try union unittest version while with"

///|
let d_keywords_text : String = "abstract alias align asm assert auto break case cast cdouble cent cfloat const continue " +
  "debug default delegate delete deprecated export extern final finally function goto immutable " +
  "import inout invariant is lazy macro module new nothrow override package pragma private " +
  "protected public pure ref return shared short static super synchronized template this " +
  "throw typedef typeid typeof volatile __FILE__ __LINE__ __gshared __traits __vector __parameters " +
  block_keywords_str

///|
let d_builtin_text : String = "bool byte char creal dchar double float idouble ifloat int ireal long real short ubyte " +
  "ucent uint ulong ushort wchar wstring void size_t sizediff_t"

///|
let d_atoms_text : String = "exit failure success true false null"

///|
fn words(text : String) -> (String) -> Bool {
  let table : Map[String, Unit] = Map([])
  for word in text.split(" ") {
    table[word.to_owned()] = ()
  }
  w => table.contains(w)
}

///|
priv struct Rules {
  keywords : (String) -> Bool
  builtin : (String) -> Bool
  block_keywords : (String) -> Bool
  atoms : (String) -> Bool
  metadata : Bool
  multi_line_strings : Bool
}

///|
let d_rules : Rules = {
  keywords: words(d_keywords_text),
  builtin: words(d_builtin_text),
  block_keywords: words(block_keywords_str),
  atoms: words(d_atoms_text),
  metadata: true,
  multi_line_strings: false,
}
