///|
fn State::indent_after(self : State, text_after : String) -> Int32? {
  let conf = self.conf
  if self.tokenize == Comment || self.tokenize == Quasi {
    return None
  }
  if self.tokenize != Base {
    return Some(0)
  }
  let first_char = text_after.get(0)
  let mut lexical = self.lexical
  // Kludge to prevent 'maybelse' from blocking lexical scope pops
  if !word_at(text_after, @tokenizer.whitespace_end(text_after, 0), "else") {
    for i = self.cc.length() - 1; i >= 0; i = i - 1 {
      let c = self.cc[i]
      if c is PopLex {
        match lexical.prev {
          Some(p) => lexical = p
          None => ()
        }
      } else if !(c is MaybeElse) && !(c is PopContext) {
        break
      }
    }
  }
  while (lexical.ty == "stat" || lexical.ty == "form") &&
        (
          first_char == Some('}') ||
          (
            (match self.cc.last() {
              Some(MaybeOperatorComma | MaybeOperatorNoComma) => true
              _ => false
            }) &&
            !(first_char
            is Some(',' | '.' | '=' | '+' | '-' | '*' | ':' | '?' | '[' | '('))
          )
        ) {
    match lexical.prev {
      Some(p) => lexical = p
      None => break
    }
  }
  if conf.statement_indent is Some(_) && lexical.ty == ")" {
    match lexical.prev {
      Some(p) if p.ty == "stat" => lexical = p
      _ => ()
    }
  }
  let ty = lexical.ty
  let closing = ty.length() == 1 && first_char == ty.get(0)
  let iu = conf.indent_unit
  Some(
    if ty == "vardef" {
      lexical.indented +
      (if self.last_type == "operator" || self.last_type == "," {
        lexical.info.unwrap_or("").length() + 1
      } else {
        0
      })
    } else if ty == "form" && first_char == Some('{') {
      lexical.indented
    } else if ty == "form" {
      lexical.indented + iu
    } else if ty == "stat" {
      lexical.indented +
      (if is_continued_statement(self, text_after) {
        conf.statement_indent.unwrap_or(iu)
      } else {
        0
      })
    } else if lexical.info == Some("switch") &&
      !closing &&
      conf.double_indent_switch {
      lexical.indented +
      (if word_at(text_after, 0, "case") || word_at(text_after, 0, "default") {
        iu
      } else {
        2 * iu
      })
    } else if lexical.align == Some(true) {
      lexical.column + (if closing { 0 } else { 1 })
    } else {
      lexical.indented + (if closing { 0 } else { iu })
    },
  )
}
