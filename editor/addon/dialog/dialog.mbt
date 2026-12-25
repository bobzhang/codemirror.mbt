// Simple dialogs at the top or bottom of the editor (port of
// addon/dialog/dialog.js).

///|
using @js {type Node, type Event, type JsVal}

///|
using @core {type Editor}

///|
/// What to show in a dialog: HTML source or a (detached) DOM element.
pub(all) enum Template {
  Html(String)
  Element(Node)
}

///|
/// Closes a dialog. Given a string, it sets the dialog input's value
/// instead (like the original's `close(newVal)`).
pub type Close = (String?) -> Unit

///|
pub struct DialogOptions {
  bottom : Bool
  value : String?
  select_value_on_open : Bool
  on_input : ((Event, String, Close) -> Unit)?
  on_key_up : ((Event, String, Close) -> Unit)?
  /// Returns true to suppress the default key handling.
  on_key_down : ((Event, String, Close) -> Bool)?
  close_on_enter : Bool
  close_on_blur : Bool
  on_close : ((Node) -> Unit)?
}

///|
#alias(new, pending_deprecated="Use `DialogOptions(...)` instead")
pub fn DialogOptions::DialogOptions(
  bottom~ : Bool = false,
  value? : String,
  select_value_on_open~ : Bool = true,
  on_input? : (Event, String, Close) -> Unit,
  on_key_up? : (Event, String, Close) -> Unit,
  on_key_down? : (Event, String, Close) -> Bool,
  close_on_enter~ : Bool = true,
  close_on_blur~ : Bool = true,
  on_close? : (Node) -> Unit,
) -> DialogOptions {
  {
    bottom,
    value,
    select_value_on_open,
    on_input,
    on_key_up,
    on_key_down,
    close_on_enter,
    close_on_blur,
    on_close,
  }
}

///|
extern "js" fn first_by_tag(n : Node, tag : String) -> JsVal =
  #|(n, t) => n.getElementsByTagName(t)[0] || null

///|
extern "js" fn all_by_tag(n : Node, tag : String) -> JsVal =
  #|(n, t) => Array.from(n.getElementsByTagName(t))

///|
extern "js" fn related_target_is_null(e : Event) -> Bool =
  #|(e) => e.relatedTarget === null

///|
fn dialog_div(cm : Editor, template : Template, bottom : Bool) -> Node {
  let wrap = cm.get_wrapper_element()
  let dialog = wrap.append_child(@js.create_element(@js.document(), "div"))
  dialog.set_class_name(
    if bottom {
      "CodeMirror-dialog CodeMirror-dialog-bottom"
    } else {
      "CodeMirror-dialog CodeMirror-dialog-top"
    },
  )
  match template {
    Html(s) => dialog.set_inner_html(s)
    Element(n) => ignore(dialog.append_child(n))
  }
  @core.add_class(wrap, "dialog-opened")
  dialog
}

///|
let notification_key : String = "currentNotificationClose"

///|
fn close_notification(cm : Editor, new_val : (() -> Unit)?) -> Unit {
  let ext = cm.state().ext()
  match ext.get(notification_key) {
    Some(f) => {
      let f : () -> Unit = f.unsafe_cast()
      f()
    }
    None => ()
  }
  match new_val {
    Some(f) => ext[notification_key] = JsVal::wrap(f)
    None => ext.remove(notification_key)
  }
}

///|
fn remove_dialog(dialog : Node) -> Unit {
  match dialog.parent_node() {
    Some(p) => {
      @core.rm_class(p, "dialog-opened")
      ignore(p.remove_child(dialog))
    }
    None => ()
  }
}

///|
/// Open a dialog. `callback` gets the input's value when Enter is pressed.
/// Returns a function that closes the dialog.
pub fn open_dialog(
  cm : Editor,
  template : Template,
  callback : (String, Event) -> Unit,
  options~ : DialogOptions = DialogOptions::new(),
) -> Close {
  close_notification(cm, None)
  let dialog = dialog_div(cm, template, options.bottom)
  let mut closed = false
  let inp_v = first_by_tag(dialog, "input")
  let close : Close = new_val => {
    match new_val {
      Some(v) => if !inp_v.is_nullish() { Node::from_jsval(inp_v).set_value(v) }
      None => {
        if closed {
          return
        }
        closed = true
        remove_dialog(dialog)
        cm.focus()
        match options.on_close {
          Some(f) => f(dialog)
          None => ()
        }
      }
    }
  }
  if !inp_v.is_nullish() {
    let inp = Node::from_jsval(inp_v)
    inp.focus()
    match options.value {
      Some(v) if v != "" => {
        inp.set_value(v)
        if options.select_value_on_open {
          inp.select_input()
        }
      }
      _ => ()
    }
    match options.on_input {
      Some(f) => inp.add_event_listener("input", e => f(e, inp.value(), close))
      None => ()
    }
    match options.on_key_up {
      Some(f) => inp.add_event_listener("keyup", e => f(e, inp.value(), close))
      None => ()
    }
    inp.add_event_listener("keydown", e => {
      match options.on_key_down {
        Some(f) => if f(e, inp.value(), close) { return }
        None => ()
      }
      if e.key_code() == 27 || (options.close_on_enter && e.key_code() == 13) {
        inp.blur()
        e.stop()
        close(None)
      }
      if e.key_code() == 13 {
        callback(inp.value(), e)
      }
    })
    if options.close_on_blur {
      dialog.add_event_listener("focusout", evt => {
        if !related_target_is_null(evt) {
          close(None)
        }
      })
    }
  } else {
    let button_v = first_by_tag(dialog, "button")
    if !button_v.is_nullish() {
      let button = Node::from_jsval(button_v)
      button.add_event_listener("click", _ => {
        close(None)
        cm.focus()
      })
      if options.close_on_blur {
        button.add_event_listener("blur", _ => close(None))
      }
      button.focus()
    }
  }
  close
}

///|
/// Open a dialog with buttons; clicking button `i` closes the dialog and
/// calls `callbacks[i]`.
pub fn open_confirm(
  cm : Editor,
  template : Template,
  callbacks : Array[((Editor) -> Unit)?],
  bottom~ : Bool = false,
) -> Unit {
  close_notification(cm, None)
  let dialog = dialog_div(cm, template, bottom)
  let buttons = all_by_tag(dialog, "button")
  let mut closed = false
  let mut blurring = 1
  let close = () => {
    if closed {
      return
    }
    closed = true
    remove_dialog(dialog)
    cm.focus()
  }
  Node::from_jsval(buttons.index(0)).focus()
  for i in 0..<buttons.length() {
    let b = Node::from_jsval(buttons.index(i))
    let callback = callbacks.get(i).unwrap_or(None)
    b.add_event_listener("click", e => {
      e.prevent_default()
      close()
      match callback {
        Some(f) => f(cm)
        None => ()
      }
    })
    b.add_event_listener("blur", _ => {
      blurring -= 1
      ignore(@js.set_timeout(() => if blurring <= 0 { close() }, 200))
    })
    b.add_event_listener("focus", _ => blurring += 1)
  }
}

///|
/// Open a notification, closed after `duration` milliseconds (default 5000;
/// 0 for never) or on click. Opening one closes the current one.
pub fn open_notification(
  cm : Editor,
  template : Template,
  bottom~ : Bool = false,
  duration~ : Int32 = 5000,
) -> () -> Unit {
  let mut closed = false
  let mut done_timer : Int32? = None
  let mut dialog : Node? = None
  let close = () => {
    if closed {
      return
    }
    closed = true
    match done_timer {
      Some(t) => @js.clear_timeout(t)
      None => ()
    }
    match dialog {
      Some(d) => remove_dialog(d)
      None => ()
    }
  }
  close_notification(cm, Some(close))
  let d = dialog_div(cm, template, bottom)
  dialog = Some(d)
  d.add_event_listener("click", e => {
    e.prevent_default()
    close()
  })
  if duration != 0 {
    done_timer = Some(@js.set_timeout(close, duration))
  }
  close
}
