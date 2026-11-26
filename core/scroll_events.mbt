// Mouse wheel handling. Since the delta values reported on mouse wheel
// events are unstandardized between browsers, this code starts by measuring
// the scroll effect that the first few mouse wheel events have, and, from
// that, detects the way it can convert deltas to pixel offsets afterwards.

///|
let wheel_samples : Ref[Int32] = { val: 0, }

///|
let wheel_pixels_per_unit : Ref[Double?] = {
  val: if ie {
    Some(-0.53)
  } else if gecko {
    Some(15.0)
  } else if chrome {
    Some(-0.7)
  } else if safari {
    Some(-1.0 / 3.0)
  } else {
    None
  },
}

///|
/// The pixel deltas of a wheel event.
pub fn wheel_event_pixels(e : @js.Event) -> (Double, Double) {
  let p = wheel_pixels_per_unit.val.unwrap_or(0.0)
  (e.wheel_delta_x() * p, e.wheel_delta_y() * p)
}

///|
fn on_scroll_wheel(cm : Editor, e : @js.Event) -> Unit {
  let mut dx = e.wheel_delta_x()
  let mut dy = e.wheel_delta_y()
  let mut pixels_per_unit = wheel_pixels_per_unit.val
  if e.has_delta() && e.delta_mode() == 0 {
    dx = e.delta_x()
    dy = e.delta_y()
    pixels_per_unit = Some(1.0)
  }
  let display = cm.display
  let scroll = display.scroller
  // Quit if there's nothing to scroll here
  let can_scroll_x = scroll.scroll_width() > scroll.client_width()
  let can_scroll_y = scroll.scroll_height() > scroll.client_height()
  if !((dx != 0.0 && can_scroll_x) || (dy != 0.0 && can_scroll_y)) {
    return
  }

  // Webkit browsers on OS X abort momentum scrolls when the target of the
  // scroll event is removed from the scrollable element. This hack (see
  // related code in patchDisplay) makes sure the element is kept around.
  if dy != 0.0 && mac && webkit {
    let mut cur : @js.Node? = Some(e.target())
    while cur is Some(c) && !(c == scroll) {
      let mut found = false
      for v in display.view {
        match v.node {
          Some(n) =>
            if n == c {
              cm.display.current_wheel_target = Some(c)
              found = true
              break
            }
          None => ()
        }
      }
      if found {
        break
      }
      cur = c.parent_node()
    }
  }

  // On some browsers, horizontal scrolling will cause redraws to happen
  // before the gutter has been realigned. When we have an estimated
  // pixels/delta value, we just handle horizontal scrolling entirely here.
  match pixels_per_unit {
    Some(ppu) =>
      if dx != 0.0 && !gecko && !presto {
        if dy != 0.0 && can_scroll_y {
          update_scroll_top(cm, dmax(0.0, scroll.scroll_top() + dy * ppu))
        }
        set_scroll_left(cm, dmax(0.0, scroll.scroll_left() + dx * ppu))
        // Only prevent default scrolling if vertical scrolling is actually
        // possible.
        if dy == 0.0 || can_scroll_y {
          e.prevent_default()
        }
        display.wheel_start_x = None // Abort measurement, if in progress
        return
      }
    None => ()
  }

  // 'Project' the visible viewport to cover the area that is being scrolled
  // into view (if we know enough to estimate it).
  match pixels_per_unit {
    Some(ppu) =>
      if dy != 0.0 {
        let pixels = dy * ppu
        let mut top = cm.doc.scroll_top
        let mut bot = top + display.wrapper.client_height()
        if pixels < 0.0 {
          top = dmax(0.0, top + pixels - 50.0)
        } else {
          bot = dmin(cm.doc.height(), bot + pixels + 50.0)
        }
        update_display_simple(
          cm,
          Some({ top: Some(top), bottom: Some(bot), ensure: None, }),
        )
      }
    None => ()
  }
  if wheel_samples.val < 20 && !(e.has_delta() && e.delta_mode() == 0) {
    match display.wheel_start_x {
      None => {
        display.wheel_start_x = Some(scroll.scroll_left())
        display.wheel_start_y = scroll.scroll_top()
        display.wheel_dx = dx
        display.wheel_dy = dy
        ignore(
          @js.set_timeout(
            () => {
              guard display.wheel_start_x is Some(sx) else { return }
              let moved_x = scroll.scroll_left() - sx
              let moved_y = scroll.scroll_top() - display.wheel_start_y
              let sample = if moved_y != 0.0 && display.wheel_dy != 0.0 {
                moved_y / display.wheel_dy
              } else if moved_x != 0.0 && display.wheel_dx != 0.0 {
                moved_x / display.wheel_dx
              } else {
                0.0
              }
              display.wheel_start_x = None
              if sample == 0.0 || sample.is_nan() {
                return
              }
              let n = wheel_samples.val.to_double()
              wheel_pixels_per_unit.val = Some(
                (wheel_pixels_per_unit.val.unwrap_or(0.0) * n + sample) /
                (n + 1.0),
              )
              wheel_samples.val += 1
            },
            200,
          ),
        )
      }
      Some(_) => {
        display.wheel_dx += dx
        display.wheel_dy += dy
      }
    }
  }
}
