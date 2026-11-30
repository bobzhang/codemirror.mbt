///|
fn overlay_token(stream : Cursor) -> String? {
  if stream.matches(Strong) && stream.matches(NonWordOrEnd, consume=false) {
    return Some("strong")
  }
  if stream.matches(Emphasis) && stream.matches(NonWordOrEnd, consume=false) {
    return Some("em")
  }
  if stream.matches(Literal) && stream.matches(NonWordOrEnd, consume=false) {
    return Some("string-2")
  }
  if stream.matches(Number) {
    return Some("number")
  }
  if stream.matches(Positive) {
    return Some("positive")
  }
  if stream.matches(Negative) {
    return Some("negative")
  }
  if stream.matches(Uri) {
    return Some("link")
  }
  while stream.next() is Some(_) {
    if stream.matches(Strong, consume=false) ||
      stream.matches(Emphasis, consume=false) ||
      stream.matches(Literal, consume=false) ||
      stream.matches(Number, consume=false) ||
      stream.matches(Positive, consume=false) ||
      stream.matches(Negative, consume=false) ||
      stream.matches(Uri, consume=false) {
      break
    }
  }
  None
}

// rst-base

///|
/// The multi-token constructs, identified by their regexp in the original.
#derive(Eq)
priv enum Phase {
  RolePre
  RoleSuf
  Role
  SubstitutionRef
  LinkRef2
  Substitution
  Directive
  Link
}

///|
priv enum Tok {
  Normal
  Explicit
  Comment
  Verbatim
  ToMode
}

///|
priv enum Language {
  Python
  Tex
}

///|
priv struct Ctx[L] {
  phase : Phase?
  stage : Int32
  inner : L?
}

///|
pub struct Base[L] {
  priv start_inner : (Language) -> L
  priv mut tok : Tok
  priv mut ctx : Ctx[L]
  priv mut tmp : L?
  priv mut tmp_stex : Bool
  priv mut tmp_py : Bool
}

///|
fn[L] Base::new(start_inner : (Language) -> L) -> Base[L] {
  {
    start_inner,
    tok: Normal,
    ctx: { phase: None, stage: 0, inner: None, },
    tmp: None,
    tmp_stex: false,
    tmp_py: false,
  }
}

///|
fn[L] context(phase : Phase, stage : Int32) -> Ctx[L] {
  { phase: Some(phase), stage, inner: None, }
}

///|
fn[L] change(state : Base[L], tok : Tok, ctx? : Ctx[L]) -> Unit {
  state.tok = tok
  state.ctx = ctx.unwrap_or({ phase: None, stage: 0, inner: None, })
}

///|
fn[L] change_mode(state : Base[L], lang : Language) -> Unit {
  change(state, ToMode, ctx={
    phase: None,
    stage: 0,
    inner: Some((state.start_inner)(lang)),
  })
}

///|
fn[L] stage(state : Base[L]) -> Int32 {
  state.ctx.stage
}

///|
fn[L] in_phase(
  state : Base[L],
  stream : Cursor,
  p : Phase,
  r : Pattern,
) -> Bool {
  state.ctx.phase == Some(p) || stream.matches(r, consume=false)
}

///|
fn peek_non_word(stream : Cursor) -> Bool {
  stream.pos >= stream.line.length() ||
  (stream.line.get(stream.pos) is Some(c) && !@lexer.ascii_word(c))
}

///|
fn[L] to_normal(
  stream : Cursor,
  state : Base[L],
  read_inner : (L, Cursor) -> String?,
) -> String? {
  let mut token = None
  if stream.sol() && stream.matches(Examples, consume=false) {
    change_mode(state, Python)
  } else if stream.sol() && stream.matches(Explicit) {
    change(state, Explicit)
    token = Some("meta")
  } else if stream.sol() && stream.matches(Section) {
    change(state, Normal)
    token = Some("header")
  } else if in_phase(state, stream, RolePre, RolePre) {
    match stage(state) {
      0 => {
        change(state, Normal, ctx=context(RolePre, 1))
        ignore(stream.matches(Colon))
        token = Some("meta")
      }
      1 => {
        change(state, Normal, ctx=context(RolePre, 2))
        ignore(stream.matches(Name))
        token = Some("keyword")
        if stream.current_starts("math") || stream.current_starts("latex") {
          state.tmp_stex = true
        }
      }
      2 => {
        change(state, Normal, ctx=context(RolePre, 3))
        ignore(stream.matches(ColonTick))
        token = Some("meta")
      }
      3 => {
        if state.tmp_stex {
          state.tmp_stex = false
          state.tmp = Some((state.start_inner)(Tex))
        }
        match state.tmp {
          Some(tmp) =>
            if stream.line.get(stream.pos) == Some('`') {
              change(state, Normal, ctx=context(RolePre, 4))
              state.tmp = None
            } else {
              token = read_inner(tmp, stream)
            }
          None => {
            change(state, Normal, ctx=context(RolePre, 4))
            ignore(stream.matches(Text2))
            token = Some("string")
          }
        }
      }
      4 => {
        change(state, Normal, ctx=context(RolePre, 5))
        ignore(stream.matches(Tick))
        token = Some("meta")
      }
      5 => {
        change(state, Normal, ctx=context(RolePre, 6))
        ignore(stream.matches(Tail))
      }
      _ => change(state, Normal)
    }
  } else if in_phase(state, stream, RoleSuf, RoleSuf) {
    match stage(state) {
      0 => {
        change(state, Normal, ctx=context(RoleSuf, 1))
        ignore(stream.matches(Tick))
        token = Some("meta")
      }
      1 => {
        change(state, Normal, ctx=context(RoleSuf, 2))
        ignore(stream.matches(Text2))
        token = Some("string")
      }
      2 => {
        change(state, Normal, ctx=context(RoleSuf, 3))
        ignore(stream.matches(TickColon))
        token = Some("meta")
      }
      3 => {
        change(state, Normal, ctx=context(RoleSuf, 4))
        ignore(stream.matches(Name))
        token = Some("keyword")
      }
      4 => {
        change(state, Normal, ctx=context(RoleSuf, 5))
        ignore(stream.matches(Colon))
        token = Some("meta")
      }
      5 => {
        change(state, Normal, ctx=context(RoleSuf, 6))
        ignore(stream.matches(Tail))
      }
      _ => change(state, Normal)
    }
  } else if in_phase(state, stream, Role, Role) {
    match stage(state) {
      0 => {
        change(state, Normal, ctx=context(Role, 1))
        ignore(stream.matches(Colon))
        token = Some("meta")
      }
      1 => {
        change(state, Normal, ctx=context(Role, 2))
        ignore(stream.matches(Name))
        token = Some("keyword")
      }
      2 => {
        change(state, Normal, ctx=context(Role, 3))
        ignore(stream.matches(Colon))
        token = Some("meta")
      }
      3 => {
        change(state, Normal, ctx=context(Role, 4))
        ignore(stream.matches(Tail))
      }
      _ => change(state, Normal)
    }
  } else if in_phase(state, stream, SubstitutionRef, SubstitutionRef) {
    match stage(state) {
      0 => {
        change(state, Normal, ctx=context(SubstitutionRef, 1))
        ignore(stream.matches(SubstitutionText))
        token = Some("variable-2")
      }
      1 => {
        change(state, Normal, ctx=context(SubstitutionRef, 2))
        if stream.matches(Underscores) {
          token = Some("link")
        }
      }
      _ => change(state, Normal)
    }
  } else if stream.matches(FootnoteRef) {
    change(state, Normal)
    token = Some("quote")
  } else if stream.matches(CitationRef) {
    change(state, Normal)
    token = Some("quote")
  } else if stream.match_reference() {
    change(state, Normal)
    if peek_non_word(stream) {
      token = Some("link")
    }
  } else if in_phase(state, stream, LinkRef2, LinkRef2) {
    match stage(state) {
      0 =>
        if peek_non_word(stream) {
          change(state, Normal, ctx=context(LinkRef2, 1))
        } else {
          ignore(stream.matches(LinkRef2))
        }
      1 => {
        change(state, Normal, ctx=context(LinkRef2, 2))
        ignore(stream.matches(Tick))
        token = Some("link")
      }
      2 => {
        change(state, Normal, ctx=context(LinkRef2, 3))
        ignore(stream.matches(Text2))
      }
      3 => {
        change(state, Normal, ctx=context(LinkRef2, 4))
        ignore(stream.matches(TickUnderscore))
        token = Some("link")
      }
      _ => change(state, Normal)
    }
  } else if stream.matches(Verbatim) {
    change(state, Verbatim)
  } else if stream.next() is Some(_) {
    change(state, Normal)
  }
  token
}

///|
fn[L] to_explicit(stream : Cursor, state : Base[L]) -> String? {
  let mut token = None
  if in_phase(state, stream, Substitution, Substitution) {
    match stage(state) {
      0 => {
        change(state, Explicit, ctx=context(Substitution, 1))
        ignore(stream.matches(SubstitutionText))
        token = Some("variable-2")
      }
      1 => {
        change(state, Explicit, ctx=context(Substitution, 2))
        ignore(stream.matches(SubstitutionSepa))
      }
      2 => {
        change(state, Explicit, ctx=context(Substitution, 3))
        ignore(stream.matches(SubstitutionName))
        token = Some("keyword")
      }
      3 => {
        change(state, Explicit, ctx=context(Substitution, 4))
        ignore(stream.matches(SubstitutionTail))
        token = Some("meta")
      }
      _ => change(state, Normal)
    }
  } else if in_phase(state, stream, Directive, Directive) {
    match stage(state) {
      0 => {
        change(state, Explicit, ctx=context(Directive, 1))
        ignore(stream.matches(DirectiveName))
        token = Some("keyword")
        if stream.current_starts("math") || stream.current_starts("latex") {
          state.tmp_stex = true
        } else if stream.current_starts("python") {
          state.tmp_py = true
        }
      }
      1 => {
        change(state, Explicit, ctx=context(Directive, 2))
        ignore(stream.matches(DirectiveTail))
        token = Some("meta")
        if stream.matches(LatexLine) || state.tmp_stex {
          state.tmp_stex = false
          change_mode(state, Tex)
        }
      }
      2 => {
        change(state, Explicit, ctx=context(Directive, 3))
        if stream.matches(PythonLine) || state.tmp_py {
          state.tmp_py = false
          change_mode(state, Python)
        }
      }
      _ => change(state, Normal)
    }
  } else if in_phase(state, stream, Link, Link) {
    match stage(state) {
      0 => {
        change(state, Explicit, ctx=context(Link, 1))
        ignore(stream.matches(LinkHead))
        ignore(stream.matches(LinkName))
        token = Some("link")
      }
      1 => {
        change(state, Explicit, ctx=context(Link, 2))
        ignore(stream.matches(LinkTail))
        token = Some("meta")
      }
      _ => change(state, Normal)
    }
  } else if stream.matches(Footnote) {
    change(state, Normal)
    token = Some("quote")
  } else if stream.matches(Citation) {
    change(state, Normal)
    token = Some("quote")
  } else {
    ignore(stream.eat_space())
    if stream.eol() {
      change(state, Normal)
    } else {
      stream.skip_to_end()
      change(state, Comment)
      token = Some("comment")
    }
  }
  token
}

///|
fn[L] as_block(stream : Cursor, state : Base[L], token : String) -> String? {
  if stream.eol() || stream.eat_space() {
    stream.skip_to_end()
    Some(token)
  } else {
    change(state, Normal)
    None
  }
}

///|
fn[L] to_mode(
  stream : Cursor,
  state : Base[L],
  read_inner : (L, Cursor) -> String?,
) -> String? {
  match state.ctx.inner {
    Some(inner) => {
      if stream.sol() {
        if !stream.eat_space() {
          change(state, Normal)
        }
        return None
      }
      read_inner(inner, stream)
    }
    None => {
      change(state, Normal)
      None
    }
  }
}

///|
fn[L] Base::read(
  self : Base[L],
  stream : Cursor,
  read_inner : (L, Cursor) -> String?,
) -> String? {
  match self.tok {
    Normal => to_normal(stream, self, read_inner)
    Explicit => to_explicit(stream, self)
    Comment => as_block(stream, self, "comment")
    Verbatim => as_block(stream, self, "meta")
    ToMode => to_mode(stream, self, read_inner)
  }
}

///|
pub fn[L] Base::with_modes(
  start_python : () -> L,
  start_tex : () -> L,
) -> Base[L] {
  Base::new(lang => {
    match lang {
      Python => start_python()
      Tex => start_tex()
    }
  })
}

///|
/// Copy the editor’s active and pending child modes and clear its temporary TeX and Python flags.
pub fn[L] Base::copy_for_editor(
  self : Base[L],
  copy_inner : (L) -> L,
) -> Base[L] {
  {
    ..self,
    ctx: { ..self.ctx, inner: self.ctx.inner.map(copy_inner), },
    tmp: self.tmp.map(copy_inner),
    tmp_stex: false,
    tmp_py: false,
  }
}

///|
pub fn[L] Base::active_inner(self : Base[L]) -> L? {
  match self.tmp {
    Some(_) as child => child
    None => self.ctx.inner
  }
}

///|
pub fn[L] Base::read_token(
  self : Base[L],
  line : String,
  start : Int32,
  pos : Int32,
  origin : Int32,
  names : Names,
  read_inner : (L, Int32) -> (Int32, String?),
) -> (Int32, String?) {
  let cursor : Cursor = { line, start, pos, origin, names, }
  let style = self.read(cursor, (inner, stream) => {
    let (end, style) = read_inner(inner, stream.pos)
    stream.pos = end
    style
  })
  (cursor.pos, style)
}

///|
pub fn Names::read_overlay(
  self : Names,
  line : String,
  start : Int32,
  pos : Int32,
  origin : Int32,
) -> (Int32, String?) {
  let cursor : Cursor = { line, start, pos, origin, names: self, }
  let style = overlay_token(cursor)
  (cursor.pos, style)
}
