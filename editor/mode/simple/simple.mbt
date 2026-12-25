// Declarative modes defined by state machines of regexp rules (port of
// addon/mode/simple.js).

///|
using @js {type RegExp, type Match}

///|
/// The token of a rule: none, one style, one style per regexp group, or a
/// function of the match.
pub(all) enum Token {
  NoToken
  Style(String)
  Styles(Array[String?])
  Func((Match) -> String?)
}

///|
/// A nested mode entered by a rule.
pub(all) struct LocalMode {
  spec : @mode.ModeSpec
  end : RegExp?
  end_scan : RegExp?
  persistent : Bool
}

///|
pub(all) struct Rule {
  regex : RegExp
  token : Token
  sol : Bool
  next : String?
  push : String?
  pop : Bool
  indent : Bool
  dedent : Bool
  dedent_if_line_start : Bool
  mode : LocalMode?
}

///|
/// Build a regexp as the original's `toRegex` does: anchored at the start
/// unless `caret` is false; an empty source matches the empty string.
pub fn to_regex(
  source : String?,
  flags~ : String = "",
  caret~ : Bool = true,
) -> RegExp {
  match source {
    None | Some("") => RegExp::new("(?:)")
    Some(src) =>
      RegExp::new((if caret { "^" } else { "" }) + "(?:" + src + ")", flags~)
  }
}

///|
fn dots(s : String) -> String {
  dot_re.replace(s, " ")
}

///|
let dot_re : RegExp = RegExp::new("\\.", flags="g")

///|
/// Create a rule. `regex` is a regexp source (as `RegExp.source`); token
/// styles may use dots for spaces, as in the original.
pub fn rule(
  regex? : String,
  flags~ : String = "",
  token~ : Token = NoToken,
  sol~ : Bool = false,
  next? : String,
  push? : String,
  pop~ : Bool = false,
  indent~ : Bool = false,
  dedent~ : Bool = false,
  dedent_if_line_start~ : Bool = true,
  mode? : @mode.ModeSpec,
  mode_end? : String,
  mode_end_flags~ : String = "",
  persistent~ : Bool = false,
  force_end~ : Bool = true,
) -> Rule {
  let token = match token {
    Style(s) => if s == "" { NoToken } else { Style(dots(s)) }
    Styles(a) => Styles(a.map(s => s.map(dots)))
    t => t
  }
  {
    regex: to_regex(regex, flags~),
    token,
    sol,
    next,
    push,
    pop,
    indent,
    dedent,
    dedent_if_line_start,
    mode: mode.map(spec => {
      spec,
      end: mode_end.map(e => to_regex(Some(e), flags=mode_end_flags)),
      end_scan: if force_end {
        mode_end.map(e => to_regex(Some(e), flags=mode_end_flags, caret=false))
      } else {
        None
      },
      persistent,
    }),
  }
}

///|
/// Mode-level settings (the original's `meta` state).
pub(all) struct Meta {
  dont_indent_states : Array[String]
  electric_input : RegExp?
  electric_chars : String?
  line_comment : String?
  block_comment_start : String?
  block_comment_end : String?
  block_comment_lead : String?
  /// Other mode properties (fold, closeBrackets, ...).
  props : Map[String, Json]
}

///|
#alias(new, pending_deprecated="Use `Meta(...)` instead")
pub fn Meta::Meta(
  dont_indent_states~ : Array[String] = [],
  electric_input? : RegExp,
  electric_chars? : String,
  line_comment? : String,
  block_comment_start? : String,
  block_comment_end? : String,
  block_comment_lead? : String,
  props~ : Map[String, Json] = Map([]),
) -> Meta {
  {
    dont_indent_states,
    electric_input,
    electric_chars,
    line_comment,
    block_comment_start,
    block_comment_end,
    block_comment_lead,
    props,
  }
}

///|
priv struct Engine {
  config : @mode.ModeConfig
  states : Map[String, Array[Rule]]
  meta : Meta
}

///|
priv struct Local {
  mode : @mode.Mode
  end : RegExp?
  end_scan : RegExp?
  end_token : String?
  /// Index into the persistent states when the local state is one of them.
  pers : Int32?
}

///|
priv struct Pers {
  mode : @mode.Mode
  spec : @mode.ModeSpec
  state : &@mode.ModeState
}

///|
priv struct SimpleState {
  engine : Engine
  mut state : String
  pending : Array[(String, String?)]
  mut inner : Local?
  mut local_state : &@mode.ModeState?
  indent : Array[Int32]?
  stack : Array[String]
  persistent : Array[Pers]
}

///|
fn first_style(t : Token) -> String? {
  match t {
    NoToken => None
    Style(s) => Some(s)
    Styles(a) => a.get(0).unwrap_or(None)
    Func(_) => None
  }
}

///|
fn enter_local_mode(
  state : SimpleState,
  spec : LocalMode,
  token : Token,
) -> Unit {
  let mut pers = None
  if spec.persistent {
    for i, p in state.persistent {
      if p.spec.to_json() == spec.spec.to_json() {
        pers = Some(i)
        break
      }
    }
  }
  let (mode, l_state, idx) = match pers {
    Some(i) => (state.persistent[i].mode, state.persistent[i].state, Some(i))
    None => {
      let mode = @mode.get_mode(state.engine.config, spec.spec)
      let st = @mode.start_state(mode)
      if spec.persistent {
        state.persistent.push({ mode, spec: spec.spec, state: st, })
        (mode, st, Some(state.persistent.length() - 1))
      } else {
        (mode, st, None)
      }
    }
  }
  state.local_state = Some(l_state)
  state.inner = Some({
    mode,
    end: spec.end,
    end_scan: spec.end_scan,
    end_token: match token {
      Styles(a) => a.last().unwrap_or(None)
      Style(s) => Some(s)
      _ => None
    },
    pers: idx,
  })
}

///|
impl @mode.ModeState for SimpleState with fn copy(self) {
  let local_state = match self.local_state {
    Some(ls) => Some(ls.copy())
    None => None
  }
  let local_pers = match self.inner {
    Some(l) => l.pers
    None => None
  }
  let persistent = self.persistent.mapi((i, p) => {
    ..p,
    state: if local_pers == Some(i) && local_state is Some(ls) {
      ls
    } else {
      p.state.copy()
    },
  })
  {
    ..self,
    pending: self.pending.copy(),
    local_state,
    indent: self.indent.map(a => a.copy()),
    stack: self.stack.copy(),
    persistent,
  }
}

///|
impl @mode.ModeState for SimpleState with fn token(self, stream) {
  let state = self
  let engine = self.engine
  if state.pending.length() > 0 {
    let (text, token) = state.pending.remove(0)
    stream.pos += text.length()
    return token
  }
  match (state.inner, state.local_state) {
    (Some(lm), Some(ls)) => {
      if lm.end is Some(end) && stream.matches(end) {
        let tok = lm.end_token
        state.inner = None
        state.local_state = None
        return tok
      }
      let tok = ls.token(stream)
      match lm.end_scan {
        Some(scan) =>
          match scan.exec(stream.current()) {
            Some(m) => stream.pos = stream.start + m.index
            None => ()
          }
        None => ()
      }
      return tok
    }
    _ => ()
  }
  let cur_state = engine.states.get(state.state).unwrap_or([])
  for rule in cur_state {
    if rule.sol && !stream.sol() {
      continue
    }
    guard stream.match_re(rule.regex) is Some(matches) else { continue }
    match rule.next {
      Some(n) => state.state = n
      None =>
        match rule.push {
          Some(p) => {
            state.stack.push(state.state)
            state.state = p
          }
          None =>
            if rule.pop && state.stack.length() > 0 {
              state.state = state.stack.pop().unwrap()
            }
        }
    }
    match rule.mode {
      Some(m) => enter_local_mode(state, m, rule.token)
      None => ()
    }
    if rule.indent {
      match state.indent {
        Some(a) => a.push(stream.indentation() + engine.config.indent_unit)
        None => ()
      }
    }
    if rule.dedent {
      match state.indent {
        Some(a) => ignore(a.pop())
        None => ()
      }
    }
    let groups = matches.groups
    match rule.token {
      Styles(styles) if groups.length() > 2 => {
        for j in 2..<groups.length() {
          match groups[j] {
            Some(text) if text != "" =>
              state.pending.push((text, styles.get(j - 1).unwrap_or(None)))
            _ => ()
          }
        }
        let g1 = groups[1].unwrap_or("")
        stream.back_up(matches.text().length() - g1.length())
        return styles.get(0).unwrap_or(None)
      }
      Func(f) => return f(matches)
      t => return first_style(t)
    }
  }
  ignore(stream.next())
  None
}

///|
impl @mode.ModeState for SimpleState with fn inner_mode(self) {
  match (self.inner, self.local_state) {
    (Some(l), Some(ls)) => Some((l.mode, ls))
    _ => None
  }
}

///|
impl @mode.ModeState for SimpleState with fn indent(self, text_after, line) {
  let engine = self.engine
  match (self.inner, self.local_state) {
    (Some(l), Some(ls)) if l.mode.has_indent =>
      return ls.indent(text_after, line)
    _ => ()
  }
  guard self.indent is Some(indent) else { return None }
  if self.inner is Some(_) ||
    engine.meta.dont_indent_states.contains(self.state) {
    return None
  }
  let mut pos = indent.length() - 1
  let rules = engine.states.get(self.state).unwrap_or([])
  let mut text = text_after
  let mut again = true
  while again {
    again = false
    for rule in rules {
      if rule.dedent && rule.dedent_if_line_start {
        match rule.regex.exec(text) {
          Some(m) if m.text() != "" => {
            pos -= 1
            text = @js.str_slice(text, m.text().length(), text.length())
            again = true
            break
          }
          _ => ()
        }
      }
    }
  }
  Some(if pos < 0 { 0 } else { indent[pos] })
}

///|
impl @mode.ModeState for SimpleState with fn get(self, key) {
  match key {
    "state" => Json::string(self.state)
    "stack" => Json::array(self.stack.map(s => Json::string(s)))
    "indent" =>
      match self.indent {
        Some(a) => Json::array(a.map(n => Json::number(n.to_double())))
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
/// Create a mode from a state machine. `states` must include "start".
pub fn simple_mode(
  config : @mode.ModeConfig,
  name : String,
  states : Array[(String, Array[Rule])],
  meta : Meta,
) -> @mode.Mode {
  let map : Map[String, Array[Rule]] = Map([])
  let mut has_indentation = false
  for entry in states {
    let (state_name, rules) = entry
    map[state_name] = rules
    for r in rules {
      if r.indent || r.dedent {
        has_indentation = true
      }
    }
  }
  if !map.contains("start") {
    abort("Undefined state start in simple mode")
  }
  let engine : Engine = { config, states: map, meta, }
  let indentation = has_indentation
  @mode.Mode::new(
    name,
    _ => {
      let st : SimpleState = {
        engine,
        state: "start",
        pending: [],
        inner: None,
        local_state: None,
        indent: if indentation {
          Some([])
        } else {
          None
        },
        stack: [],
        persistent: [],
      }
      st
    },
    has_inner_mode=true,
    has_indent=true,
    electric_input?=meta.electric_input.map(@mode.ElectricInput::from_regexp),
    electric_chars?=meta.electric_chars,
    line_comment?=meta.line_comment,
    block_comment_start?=meta.block_comment_start,
    block_comment_end?=meta.block_comment_end,
    block_comment_lead?=meta.block_comment_lead,
    props=meta.props,
  )
}

///|
/// Define a mode by name from a state machine.
pub fn define_simple_mode(
  name : String,
  states : Array[(String, Array[Rule])],
  meta~ : Meta = Meta::new(),
) -> Unit {
  @mode.define_mode(name, (config, _spec) => {
    simple_mode(config, name, states, meta)
  })
}
