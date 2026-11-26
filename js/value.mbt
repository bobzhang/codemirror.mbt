// Generic JavaScript value helpers.

///|
/// An arbitrary JavaScript value.
#external
pub type JsVal

///|
pub extern "js" fn JsVal::is_nullish(self : JsVal) -> Bool = "(x) => x == null"

///|
pub extern "js" fn JsVal::null() -> JsVal = "() => null"

///|
pub extern "js" fn JsVal::undefined() -> JsVal = "() => undefined"

///|
pub extern "js" fn JsVal::object() -> JsVal = "() => ({})"

///|
pub extern "js" fn JsVal::array() -> JsVal = "() => []"

///|
pub extern "js" fn JsVal::get(self : JsVal, key : String) -> JsVal = "(o, k) => o[k]"

///|
pub extern "js" fn JsVal::set(self : JsVal, key : String, v : JsVal) -> Unit = "(o, k, v) => { o[k] = v }"

///|
pub extern "js" fn JsVal::has(self : JsVal, key : String) -> Bool = "(o, k) => o != null && Object.prototype.hasOwnProperty.call(o, k)"

///|
pub extern "js" fn JsVal::delete(self : JsVal, key : String) -> Unit = "(o, k) => { delete o[k] }"

///|
pub extern "js" fn JsVal::index(self : JsVal, i : Int32) -> JsVal = "(o, i) => o[i]"

///|
pub extern "js" fn JsVal::set_index(self : JsVal, i : Int32, v : JsVal) -> Unit = "(o, i, v) => { o[i] = v }"

///|
pub extern "js" fn JsVal::push(self : JsVal, v : JsVal) -> Unit = "(o, v) => { o.push(v) }"

///|
pub extern "js" fn JsVal::length(self : JsVal) -> Int32 = "(o) => o.length"

///|
extern "js" fn keys_raw(o : JsVal) -> FixedArray[String] = "(o) => Object.keys(o)"

///|
pub fn JsVal::keys(self : JsVal) -> Array[String] {
  Array::from_fixed_array(keys_raw(self))
}

///|
pub extern "js" fn JsVal::type_of(self : JsVal) -> String = "(x) => x === null ? 'null' : Array.isArray(x) ? 'array' : typeof x"

///|
pub extern "js" fn JsVal::is_array(self : JsVal) -> Bool = "(x) => Array.isArray(x)"

///|
pub extern "js" fn JsVal::is_string(self : JsVal) -> Bool = "(x) => typeof x == 'string'"

///|
pub extern "js" fn JsVal::is_number(self : JsVal) -> Bool = "(x) => typeof x == 'number'"

///|
pub extern "js" fn JsVal::is_bool(self : JsVal) -> Bool = "(x) => typeof x == 'boolean'"

///|
pub extern "js" fn JsVal::is_function(self : JsVal) -> Bool = "(x) => typeof x == 'function'"

///|
pub extern "js" fn JsVal::truthy(self : JsVal) -> Bool = "(x) => !!x"

///|
pub extern "js" fn JsVal::from_string(s : String) -> JsVal = "(x) => x"

///|
pub extern "js" fn JsVal::from_int(i : Int32) -> JsVal = "(x) => x"

///|
pub extern "js" fn JsVal::from_double(d : Double) -> JsVal = "(x) => x"

///|
pub extern "js" fn JsVal::from_bool(b : Bool) -> JsVal = "(x) => x"

///|
pub extern "js" fn JsVal::as_string(self : JsVal) -> String = "(x) => String(x)"

///|
pub extern "js" fn JsVal::as_int(self : JsVal) -> Int32 = "(x) => x | 0"

///|
pub extern "js" fn JsVal::as_double(self : JsVal) -> Double = "(x) => +x"

///|
pub extern "js" fn JsVal::as_bool(self : JsVal) -> Bool = "(x) => !!x"

///|
pub extern "js" fn JsVal::strict_eq(self : JsVal, other : JsVal) -> Bool = "(a, b) => a === b"

///|
pub extern "js" fn JsVal::call0(self : JsVal) -> JsVal = "(f) => f()"

///|
pub extern "js" fn JsVal::call1(self : JsVal, a : JsVal) -> JsVal = "(f, a) => f(a)"

///|
pub extern "js" fn JsVal::call2(self : JsVal, a : JsVal, b : JsVal) -> JsVal = "(f, a, b) => f(a, b)"

///|
pub extern "js" fn JsVal::call3(
  self : JsVal,
  a : JsVal,
  b : JsVal,
  c : JsVal,
) -> JsVal = "(f, a, b, c) => f(a, b, c)"

///|
pub extern "js" fn JsVal::apply(self : JsVal, args : JsVal) -> JsVal = "(f, args) => f.apply(null, args)"

///|
pub extern "js" fn JsVal::method_call(
  self : JsVal,
  name : String,
  args : JsVal,
) -> JsVal = "(o, n, args) => o[n].apply(o, args)"

///|
/// Wrap an arbitrary MoonBit value as an opaque JS value. Only safe to
/// unwrap with `unsafe_cast` at the same type.
pub fn[T] JsVal::wrap(x : T) -> JsVal = "%identity"

///|
pub fn[T] JsVal::unsafe_cast(self : JsVal) -> T = "%identity"

///|
pub extern "js" fn global_this() -> JsVal = "() => globalThis"

///|
pub extern "js" fn json_stringify(v : JsVal) -> String = "(v) => JSON.stringify(v)"

///|
pub extern "js" fn log(s : String) -> Unit = "(s) => console.log(s)"

///|
pub extern "js" fn log_val(v : JsVal) -> Unit = "(v) => console.log(v)"

///|
pub extern "js" fn warn(s : String) -> Unit = "(s) => console.warn(s)"

///|
/// Milliseconds since the epoch (`+new Date`).
pub extern "js" fn now() -> Double = "() => +new Date"

///|
pub extern "js" fn set_timeout(f : () -> Unit, ms : Int32) -> Int32 = "(f, ms) => setTimeout(f, ms)"

///|
pub extern "js" fn clear_timeout(id : Int32) -> Unit = "(id) => clearTimeout(id)"

///|
pub extern "js" fn set_interval(f : () -> Unit, ms : Int32) -> Int32 = "(f, ms) => setInterval(f, ms)"

///|
pub extern "js" fn clear_interval(id : Int32) -> Unit = "(id) => clearInterval(id)"

///|
pub extern "js" fn request_animation_frame(f : () -> Unit) -> Int32 = "(f) => (typeof requestAnimationFrame == 'function' ? requestAnimationFrame(f) : setTimeout(f, 16))"

///|
pub extern "js" fn math_random() -> Double = "() => Math.random()"

///|
/// Run `f`, swallowing any JavaScript exception. Returns false if it threw.
pub extern "js" fn try_js(f : () -> Unit) -> Bool = "(f) => { try { f(); return true } catch (e) { return false } }"

///|
pub extern "js" fn has_dom() -> Bool = "() => typeof document != 'undefined'"

///|
/// Run `body`, then always run `fin`, even if `body` throws a JavaScript
/// exception (which is then rethrown).
pub extern "js" fn try_finally(body : () -> Unit, fin : () -> Unit) -> Unit = "(b, f) => { try { b() } finally { f() } }"

///|
/// Set a non-enumerable property (invisible to JSON.stringify and for-in).
pub extern "js" fn JsVal::set_hidden(
  self : JsVal,
  key : String,
  v : JsVal,
) -> Unit = "(o, k, v) => Object.defineProperty(o, k, {value: v, writable: true, configurable: true, enumerable: false})"

///|
/// A shallow copy of an object, with arrays among its values copied too (as
/// `CodeMirror.copyState` does).
pub extern "js" fn copy_props(o : JsVal) -> JsVal = "(o) => { const r = {}; for (const k in o) { const v = o[k]; r[k] = Array.isArray(v) ? v.concat([]) : v } return r }"

///|
pub extern "js" fn JsVal::is_undefined(self : JsVal) -> Bool = "(x) => x === undefined"
