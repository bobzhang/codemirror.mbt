// Browser sniffing. Kludges for behaviour differences that can't be
// feature-detected.

///|
let user_agent : String = @js.user_agent()

///|
let platform : String = @js.platform()

///|
pub let gecko : Bool = @js.RegExp::new("gecko\\/\\d", flags="i").matches(
  user_agent,
)

///|
let edge : Bool = @js.RegExp::new("Edge\\/(\\d+)").matches(user_agent)

///|
pub let ie : Bool = @js.RegExp::new("MSIE \\d").matches(user_agent) ||
  @js.RegExp::new("Trident\\/(?:[7-9]|\\d{2,})\\..*rv:(\\d+)").matches(
    user_agent,
  ) ||
  edge

///|
pub let webkit : Bool = !edge &&
  @js.RegExp::new("WebKit\\/").matches(user_agent)

///|
pub let chrome : Bool = !edge &&
  @js.RegExp::new("Chrome\\/(\\d+)").matches(user_agent)

///|
pub let chrome_version : Int32 = match
  @js.RegExp::new("Chrome\\/(\\d+)").exec(user_agent) {
  Some(m) => @js.parse_int(m.group(1).unwrap_or("0"), 10).to_int()
  None => 0
}

///|
pub let presto : Bool = @js.RegExp::new("Opera\\/").matches(user_agent)

///|
pub let safari : Bool = @js.RegExp::new("Apple Computer").matches(@js.vendor())

///|
pub let mac_ge_mountain_lion : Bool = @js.RegExp::new(
  "Mac OS X 1\\d\\D([8-9]|\\d\\d)\\D",
).matches(user_agent)

///|
pub let phantom : Bool = @js.RegExp::new("PhantomJS").matches(user_agent)

///|
pub let ios : Bool = safari &&
  (
    @js.RegExp::new("Mobile\\/\\w+").matches(user_agent) ||
    @js.max_touch_points() > 2
  )

///|
pub let android : Bool = @js.RegExp::new("Android").matches(user_agent)

///|
pub let mobile : Bool = ios ||
  android ||
  @js.RegExp::new("webOS|BlackBerry|Opera Mini|Opera Mobi|IEMobile", flags="i").matches(
    user_agent,
  )

///|
pub let mac : Bool = ios || @js.RegExp::new("Mac").matches(platform)

///|
pub let chrome_os : Bool = @js.RegExp::new("\\bCrOS\\b").matches(user_agent)

///|
pub let windows : Bool = @js.RegExp::new("win", flags="i").matches(platform)

///|
pub let flip_ctrl_cmd : Bool = false

///|
pub let capture_right_click : Bool = gecko || ie
