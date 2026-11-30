// Focus handling.

///|
fn ensure_focus(cm : Editor) -> Unit {
  if !cm.has_focus() {
    cm.display.input.focus()
    if !cm.state.focused {
      on_focus(cm, None)
    }
  }
}

///|
fn delay_blur_event(cm : Editor) -> Unit {
  cm.state.delaying_blur_event = true
  ignore(
    @js.set_timeout(
      () => {
        if cm.state.delaying_blur_event {
          cm.state.delaying_blur_event = false
          if cm.state.focused {
            on_blur(cm, None)
          }
        }
      },
      100,
    ),
  )
}

///|
fn on_focus(cm : Editor, e : @js.Event?) -> Unit {
  if cm.state.delaying_blur_event && cm.state.dragging_text is None {
    cm.state.delaying_blur_event = false
  }
  if cm.options.read_only == "nocursor" {
    return
  }
  if !cm.state.focused {
    cm.emitter.signal("focus", [
      Ed(cm),
      match e {
        Some(e) => Ev(e)
        None => Null
      },
    ])
    cm.state.focused = true
    add_class(cm.display.wrapper, "CodeMirror-focused")
    // This test prevents this from firing when a context menu is closed
    // (since the input reset would kill the select-all detection hack)
    let same_sel = match cm.display.sel_for_context_menu {
      Some(s) => physical_equal(s, cm.doc.sel)
      None => false
    }
    if cm.cur_op is None && !same_sel {
      cm.display.input.reset(false)
      if webkit {
        ignore(@js.set_timeout(() => cm.display.input.reset(true), 20))
      }
    }
    cm.display.input.received_focus()
  }
  restart_blink(cm)
}

///|
fn on_blur(cm : Editor, e : @js.Event?) -> Unit {
  if cm.state.delaying_blur_event {
    return
  }
  if cm.state.focused {
    cm.emitter.signal("blur", [
      Ed(cm),
      match e {
        Some(e) => Ev(e)
        None => Null
      },
    ])
    cm.state.focused = false
    rm_class(cm.display.wrapper, "CodeMirror-focused")
  }
  @js.clear_interval(cm.display.blinker)
  ignore(
    @js.set_timeout(
      () => if !cm.state.focused { cm.display.shift = false },
      150,
    ),
  )
}
