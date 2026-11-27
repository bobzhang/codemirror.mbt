// reStructuredText mode (port of mode/rst/rst.js).

///|
fn re(s : String) -> @js.RegExp {
  @js.RegExp::new(s)
}

// The `rst` overlay: inline markup on top of `rst-base`.

///|
let non_word_or_end_re : @js.RegExp = re("\\W+|$")

///|
fn overlay_token(stream : @mode.StringStream) -> String? {
  if stream.matches(rx_strong) &&
    stream.matches(non_word_or_end_re, consume=false) {
    return Some("strong")
  }
  if stream.matches(rx_emphasis) &&
    stream.matches(non_word_or_end_re, consume=false) {
    return Some("em")
  }
  if stream.matches(rx_literal) &&
    stream.matches(non_word_or_end_re, consume=false) {
    return Some("string-2")
  }
  if stream.matches(rx_number) {
    return Some("number")
  }
  if stream.matches(rx_positive) {
    return Some("positive")
  }
  if stream.matches(rx_negative) {
    return Some("negative")
  }
  if stream.matches(rx_uri) {
    return Some("link")
  }
  while stream.next() is Some(_) {
    if stream.matches(rx_strong, consume=false) ||
      stream.matches(rx_emphasis, consume=false) ||
      stream.matches(rx_literal, consume=false) ||
      stream.matches(rx_number, consume=false) ||
      stream.matches(rx_positive, consume=false) ||
      stream.matches(rx_negative, consume=false) ||
      stream.matches(rx_uri, consume=false) {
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
#derive(Eq)
priv enum Tok {
  Normal
  Explicit
  Comment
  Verbatim
  ToMode
}

///|
priv struct Local {
  mode : @mode.Mode
  local : &@mode.ModeState
}

///|
priv struct Ctx {
  phase : Phase?
  stage : Int32
  inner : Local?
}

///|
priv struct Conf {
  python : @mode.Mode
  stex : @mode.Mode
}

///|
priv struct RstState {
  conf : Conf
  mut tok : Tok
  mut ctx : Ctx
  mut tmp : Local?
  mut tmp_stex : Bool
  mut tmp_py : Bool
}

///|
fn context(phase : Phase, stage : Int32) -> Ctx {
  { phase: Some(phase), stage, inner: None, }
}

///|
let empty_ctx : Ctx = { phase: None, stage: 0, inner: None, }

///|
fn change(state : RstState, tok : Tok, ctx? : Ctx) -> Unit {
  state.tok = tok
  state.ctx = ctx.unwrap_or(empty_ctx)
}

///|
fn change_mode(state : RstState, mode : @mode.Mode) -> Unit {
  change(state, ToMode, ctx={
    phase: None,
    stage: 0,
    inner: Some({ mode, local: @mode.start_state(mode), }),
  })
}

///|
fn stage(state : RstState) -> Int32 {
  state.ctx.stage
}

///|
fn in_phase(
  state : RstState,
  stream : @mode.StringStream,
  p : Phase,
  r : @js.RegExp,
) -> Bool {
  state.ctx.phase == Some(p) || stream.matches(r, consume=false)
}

///|
let colon_re : @js.RegExp = re("^:")

///|
let math_re : @js.RegExp = re("^(?:math|latex)")

///|
let colon_tick_re : @js.RegExp = re("^:`")

///|
let tick_re : @js.RegExp = re("^`")

///|
let tick_colon_re : @js.RegExp = re("^`:")

///|
let underscores_re : @js.RegExp = re("^_?_?")

///|
let non_word_re : @js.RegExp = re("^\\W$")

///|
let tick_underscore_re : @js.RegExp = re("^`_")

///|
let python_re : @js.RegExp = re("^python")

///|
let latex_line_re : @js.RegExp = re("^latex\\s*$")

///|
let python_line_re : @js.RegExp = re("^python\\s*$")

///|
fn peek_non_word(stream : @mode.StringStream) -> Bool {
  match stream.peek() {
    None => true
    Some(c) => non_word_re.matches(c)
  }
}

///|
fn to_normal(stream : @mode.StringStream, state : RstState) -> String? {
  let mut token = None
  if stream.sol() && stream.matches(rx_examples, consume=false) {
    change_mode(state, state.conf.python)
  } else if stream.sol() && stream.matches(rx_explicit) {
    change(state, Explicit)
    token = Some("meta")
  } else if stream.sol() && stream.matches(rx_section) {
    change(state, Normal)
    token = Some("header")
  } else if in_phase(state, stream, RolePre, rx_role_pre) {
    match stage(state) {
      0 => {
        change(state, Normal, ctx=context(RolePre, 1))
        ignore(stream.matches(colon_re))
        token = Some("meta")
      }
      1 => {
        change(state, Normal, ctx=context(RolePre, 2))
        ignore(stream.matches(rx_name))
        token = Some("keyword")
        if math_re.matches(stream.current()) {
          state.tmp_stex = true
        }
      }
      2 => {
        change(state, Normal, ctx=context(RolePre, 3))
        ignore(stream.matches(colon_tick_re))
        token = Some("meta")
      }
      3 => {
        if state.tmp_stex {
          state.tmp_stex = false
          state.tmp = Some({
            mode: state.conf.stex,
            local: @mode.start_state(state.conf.stex),
          })
        }
        match state.tmp {
          Some(tmp) =>
            if stream.peek() == Some("`") {
              change(state, Normal, ctx=context(RolePre, 4))
              state.tmp = None
            } else {
              token = tmp.local.token(stream)
            }
          None => {
            change(state, Normal, ctx=context(RolePre, 4))
            ignore(stream.matches(rx_text2))
            token = Some("string")
          }
        }
      }
      4 => {
        change(state, Normal, ctx=context(RolePre, 5))
        ignore(stream.matches(tick_re))
        token = Some("meta")
      }
      5 => {
        change(state, Normal, ctx=context(RolePre, 6))
        ignore(stream.matches(rx_tail))
      }
      _ => change(state, Normal)
    }
  } else if in_phase(state, stream, RoleSuf, rx_role_suf) {
    match stage(state) {
      0 => {
        change(state, Normal, ctx=context(RoleSuf, 1))
        ignore(stream.matches(tick_re))
        token = Some("meta")
      }
      1 => {
        change(state, Normal, ctx=context(RoleSuf, 2))
        ignore(stream.matches(rx_text2))
        token = Some("string")
      }
      2 => {
        change(state, Normal, ctx=context(RoleSuf, 3))
        ignore(stream.matches(tick_colon_re))
        token = Some("meta")
      }
      3 => {
        change(state, Normal, ctx=context(RoleSuf, 4))
        ignore(stream.matches(rx_name))
        token = Some("keyword")
      }
      4 => {
        change(state, Normal, ctx=context(RoleSuf, 5))
        ignore(stream.matches(colon_re))
        token = Some("meta")
      }
      5 => {
        change(state, Normal, ctx=context(RoleSuf, 6))
        ignore(stream.matches(rx_tail))
      }
      _ => change(state, Normal)
    }
  } else if in_phase(state, stream, Role, rx_role) {
    match stage(state) {
      0 => {
        change(state, Normal, ctx=context(Role, 1))
        ignore(stream.matches(colon_re))
        token = Some("meta")
      }
      1 => {
        change(state, Normal, ctx=context(Role, 2))
        ignore(stream.matches(rx_name))
        token = Some("keyword")
      }
      2 => {
        change(state, Normal, ctx=context(Role, 3))
        ignore(stream.matches(colon_re))
        token = Some("meta")
      }
      3 => {
        change(state, Normal, ctx=context(Role, 4))
        ignore(stream.matches(rx_tail))
      }
      _ => change(state, Normal)
    }
  } else if in_phase(state, stream, SubstitutionRef, rx_substitution_ref) {
    match stage(state) {
      0 => {
        change(state, Normal, ctx=context(SubstitutionRef, 1))
        ignore(stream.matches(rx_substitution_text))
        token = Some("variable-2")
      }
      1 => {
        change(state, Normal, ctx=context(SubstitutionRef, 2))
        if stream.matches(underscores_re) {
          token = Some("link")
        }
      }
      _ => change(state, Normal)
    }
  } else if stream.matches(rx_footnote_ref) {
    change(state, Normal)
    token = Some("quote")
  } else if stream.matches(rx_citation_ref) {
    change(state, Normal)
    token = Some("quote")
  } else if stream.matches(rx_link_ref1) {
    change(state, Normal)
    if peek_non_word(stream) {
      token = Some("link")
    }
  } else if in_phase(state, stream, LinkRef2, rx_link_ref2) {
    match stage(state) {
      0 =>
        if peek_non_word(stream) {
          change(state, Normal, ctx=context(LinkRef2, 1))
        } else {
          ignore(stream.matches(rx_link_ref2))
        }
      1 => {
        change(state, Normal, ctx=context(LinkRef2, 2))
        ignore(stream.matches(tick_re))
        token = Some("link")
      }
      2 => {
        change(state, Normal, ctx=context(LinkRef2, 3))
        ignore(stream.matches(rx_text2))
      }
      3 => {
        change(state, Normal, ctx=context(LinkRef2, 4))
        ignore(stream.matches(tick_underscore_re))
        token = Some("link")
      }
      _ => change(state, Normal)
    }
  } else if stream.matches(rx_verbatim) {
    change(state, Verbatim)
  } else if stream.next() is Some(_) {
    change(state, Normal)
  }
  token
}

///|
fn to_explicit(stream : @mode.StringStream, state : RstState) -> String? {
  let mut token = None
  if in_phase(state, stream, Substitution, rx_substitution) {
    match stage(state) {
      0 => {
        change(state, Explicit, ctx=context(Substitution, 1))
        ignore(stream.matches(rx_substitution_text))
        token = Some("variable-2")
      }
      1 => {
        change(state, Explicit, ctx=context(Substitution, 2))
        ignore(stream.matches(rx_substitution_sepa))
      }
      2 => {
        change(state, Explicit, ctx=context(Substitution, 3))
        ignore(stream.matches(rx_substitution_name))
        token = Some("keyword")
      }
      3 => {
        change(state, Explicit, ctx=context(Substitution, 4))
        ignore(stream.matches(rx_substitution_tail))
        token = Some("meta")
      }
      _ => change(state, Normal)
    }
  } else if in_phase(state, stream, Directive, rx_directive) {
    match stage(state) {
      0 => {
        change(state, Explicit, ctx=context(Directive, 1))
        ignore(stream.matches(rx_directive_name))
        token = Some("keyword")
        if math_re.matches(stream.current()) {
          state.tmp_stex = true
        } else if python_re.matches(stream.current()) {
          state.tmp_py = true
        }
      }
      1 => {
        change(state, Explicit, ctx=context(Directive, 2))
        ignore(stream.matches(rx_directive_tail))
        token = Some("meta")
        if stream.matches(latex_line_re) || state.tmp_stex {
          state.tmp_stex = false
          change_mode(state, state.conf.stex)
        }
      }
      2 => {
        change(state, Explicit, ctx=context(Directive, 3))
        if stream.matches(python_line_re) || state.tmp_py {
          state.tmp_py = false
          change_mode(state, state.conf.python)
        }
      }
      _ => change(state, Normal)
    }
  } else if in_phase(state, stream, Link, rx_link) {
    match stage(state) {
      0 => {
        change(state, Explicit, ctx=context(Link, 1))
        ignore(stream.matches(rx_link_head))
        ignore(stream.matches(rx_link_name))
        token = Some("link")
      }
      1 => {
        change(state, Explicit, ctx=context(Link, 2))
        ignore(stream.matches(rx_link_tail))
        token = Some("meta")
      }
      _ => change(state, Normal)
    }
  } else if stream.matches(rx_footnote) {
    change(state, Normal)
    token = Some("quote")
  } else if stream.matches(rx_citation) {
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
fn as_block(
  stream : @mode.StringStream,
  state : RstState,
  token : String,
) -> String? {
  if stream.eol() || stream.eat_space() {
    stream.skip_to_end()
    Some(token)
  } else {
    change(state, Normal)
    None
  }
}

///|
fn to_mode(stream : @mode.StringStream, state : RstState) -> String? {
  match state.ctx.inner {
    Some(inner) => {
      if stream.sol() {
        if !stream.eat_space() {
          change(state, Normal)
        }
        return None
      }
      inner.local.token(stream)
    }
    None => {
      change(state, Normal)
      None
    }
  }
}

///|
impl @mode.ModeState for RstState with fn copy(self) {
  let ctx = match self.ctx.inner {
    Some(inner) =>
      {
        phase: None,
        stage: 0,
        inner: Some({ mode: inner.mode, local: @mode.copy_state(inner.local), }),
      }
    None => self.ctx
  }
  let tmp = match self.tmp {
    Some(t) => Some({ mode: t.mode, local: @mode.copy_state(t.local), })
    None => None
  }
  // The original's copy keeps only `tok`, `ctx` and `tmp`.
  { ..self, ctx, tmp, tmp_stex: false, tmp_py: false, }
}

///|
impl @mode.ModeState for RstState with fn token(self, stream) {
  match self.tok {
    Normal => to_normal(stream, self)
    Explicit => to_explicit(stream, self)
    Comment => as_block(stream, self, "comment")
    Verbatim => as_block(stream, self, "meta")
    ToMode => to_mode(stream, self)
  }
}

///|
impl @mode.ModeState for RstState with fn inner_mode(self) {
  match (self.tmp, self.ctx.inner) {
    (Some(t), _) => Some((t.mode, t.local))
    (None, Some(i)) => Some((i.mode, i.local))
    _ => None
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("rst", (config, spec) => {
    let backdrop = match spec.get("backdrop") {
      Some(String(b)) if b != "" => @mode.ModeSpec::new(b)
      Some(Object(_) as j) => @mode.ModeSpec::from_json(j)
      _ => @mode.ModeSpec::new("rst-base")
    }
    @mode.overlay_mode(
      @mode.get_mode(config, backdrop),
      @mode.Mode::stateless("rst-overlay", overlay_token),
      combine=true,
    )
  })
  @mode.define_mode("rst-base", (config, _) => {
    let conf : Conf = {
      python: @mode.get_mode(config, @mode.ModeSpec::new("python")),
      stex: @mode.get_mode(config, @mode.ModeSpec::new("stex")),
    }
    @mode.Mode::new(
      "rst-base",
      _ => {
        let st : RstState = {
          conf,
          tok: Normal,
          ctx: empty_ctx,
          tmp: None,
          tmp_stex: false,
          tmp_py: false,
        }
        st
      },
      has_inner_mode=true,
    )
  })
  @mode.define_mime("text/x-rst", @mode.ModeSpec::new("rst"))
}

///|
fn init {
  register()
}
