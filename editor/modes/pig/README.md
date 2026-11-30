Pig Latin word lookup uses the Unicode 18 default full uppercase mapping in
the editor and in the standalone tokenizer. Custom dictionaries can therefore
recognize words differently from CodeMirror 5 on a host with older Unicode
data. For example, U+0277 (ɷ) matches the uppercase dictionary key
U+A7DD (꟝) on every MoonBit backend.
