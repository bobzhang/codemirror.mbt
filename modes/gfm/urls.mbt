///|
// URI schemes recognized by the pinned GFM mode.
let schemes : Set[String] = Set::from_array([
  "aaa", "aaas", "about", "acap", "adiumxtra", "afp", "afs", "aim", "apt", "attachment",
  "aw", "beshare", "bitcoin", "bolo", "callto", "cap", "chrome", "chrome-extension",
  "cid", "coap", "com-eventbrite-attendee", "content", "crid", "cvs", "data", "dav",
  "dict", "dlna-playcontainer", "dlna-playsingle", "dns", "doi", "dtn", "dvb", "ed2k",
  "facetime", "feed", "file", "finger", "fish", "ftp", "geo", "gg", "git", "gizmoproject",
  "go", "gopher", "gtalk", "h323", "hcp", "http", "https", "iax", "icap", "icon",
  "im", "imap", "info", "ipn", "ipp", "irc", "irc6", "ircs", "iris", "iris.beep",
  "iris.lwz", "iris.xpc", "iris.xpcs", "itms", "jar", "javascript", "jms", "keyparc",
  "lastfm", "ldap", "ldaps", "magnet", "mailto", "maps", "market", "message", "mid",
  "mms", "ms-help", "msnim", "msrp", "msrps", "mtqp", "mumble", "mupdate", "mvn",
  "news", "nfs", "ni", "nih", "nntp", "notes", "oid", "opaquelocktoken", "palm",
  "paparazzi", "platform", "pop", "pres", "proxy", "psyc", "query", "res", "resource",
  "rmi", "rsync", "rtmp", "rtsp", "secondlife", "service", "session", "sftp", "sgn",
  "shttp", "sieve", "sip", "sips", "skype", "smb", "sms", "snmp", "soap.beep", "soap.beeps",
  "soldat", "spotify", "ssh", "steam", "svn", "tag", "teamspeak", "tel", "telnet",
  "tftp", "things", "thismessage", "tip", "tn3270", "tv", "udp", "unreal", "urn",
  "ut2004", "vemmi", "ventrilo", "view-source", "webcal", "ws", "wss", "wtai", "wyciwyg",
  "xcon", "xcon-userid", "xfire", "xmlrpc.beep", "xmlrpc.beeps", "xmpp", "xri", "ymsgr",
  "z39.50", "z39.50r", "z39.50s",
])

///|
let max_scheme_length : Int32 = {
  let mut max_length = 0
  for scheme in schemes {
    max_length = max_length.max(scheme.length())
  }
  max_length
}

///|
fn letter(c : UInt16) -> Bool {
  c is ('A'..<='Z' | 'a'..<='z')
}

///|
fn number(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn domain_unit(c : UInt16) -> Bool {
  letter(c) || number(c) || c is ('-' | '.')
}

///|
fn body_unit(c : UInt16) -> Bool {
  !@tokenizer.is_space(c) && !(c is ('(' | ')' | '<' | '>'))
}

///|
fn terminal(c : UInt16) -> Bool {
  !(c
  is ('`'
  | '*'
  | '!'
  | '['
  | ']'
  | '{'
  | '}'
  | ';'
  | ':'
  | '\''
  | '"'
  | '.'
  | ','
  | '?'
  | '«'
  | '»'
  | '“'
  | '”'
  | '‘'
  | '’'))
}

///|
/// URL body atoms are either single code units or a balanced parenthesized
/// group. At least one body atom must precede a valid final atom.
fn url_body(line : String, start : Int32) -> Int32? {
  let mut last = None
  for i = start; i < line.length(); {
    let c = line[i]
    if c == '(' {
      let close = @lexer.take_while(line, i + 1, body_unit)
      if line.get(close) != Some(')') {
        break
      }
      if i > start {
        last = Some(close + 1)
      }
      continue close + 1
    }
    if !body_unit(c) {
      break
    }
    if i > start && terminal(c) {
      last = Some(i + 1)
    }
    continue i + 1
  }
  last
}

///|
fn GfmOverlay::url_end(
  self : GfmOverlay,
  line : String,
  pos : Int32,
  immutable : Bool,
  hint : Int32,
) -> Int32? {
  guard line.get(pos) is Some(first) && domain_unit(first) else { return None }
  if first is ('W' | 'w') &&
    line.get(pos + 1) is Some('W' | 'w') &&
    line.get(pos + 2) is Some('W' | 'w') {
    let mut i = pos + 3
    while i < pos + 6 && line.get(i) is Some(n) && number(n) {
      i += 1
    }
    if line.get(i) == Some('.') && url_body(line, i + 1) is Some(end) {
      return Some(end)
    }
  }
  // Only a bare hostname can still match after the longest registered scheme.
  let cap = pos + max_scheme_length.min(line.length() - pos)
  let mut stop = pos + 1
  while stop < cap && domain_unit(line[stop]) {
    stop += 1
  }
  if line.get(stop) is Some(c) && domain_unit(c) {
    // Raw editor callbacks can re-enter the same long word at every offset.
    // Carry a miss only into the immediately following callback in that run.
    // A new line, a different word or a rewind begins an independent search.
    // A host can also change a suffix in place, so validate the slash again.
    let until = hint
    if stop < until &&
      (
        immutable ||
        (
          until <= line.length() &&
          !(line.get(until) is Some(c) && (domain_unit(c) || c == '/')) &&
          line.unsafe_view(start=stop, end=until).find_code_unit('/') is None
        )
      ) {
      self.host_next = pos + 1
      self.host_end = until
      return None
    }
    stop = @lexer.take_while(line, stop + 1, domain_unit)
    if line.get(stop) != Some('/') {
      self.host_next = pos + 1
      self.host_end = stop
    }
  }
  match line.get(stop) {
    Some(':') if stop - pos <= max_scheme_length &&
      letter(first) &&
      line.get(stop + 1) is Some(next) &&
      (next == '/' || next == '%' || letter(next) || number(next)) => {
      // Even when the colon is followed by up to three slashes, the regex
      // can give all but the first back to its mandatory body atoms.
      let scheme = line.unsafe_view(start=pos, end=stop).to_owned().to_lower()
      if schemes.contains(scheme) {
        url_body(line, stop + 2)
      } else {
        None
      }
    }
    Some('/') => {
      let mut i = stop
      while i > pos && stop - i < 4 && letter(line[i - 1]) {
        i -= 1
      }
      if stop - i >= 2 && i > pos + 1 && line[i - 1] == '.' {
        url_body(line, stop + 1)
      } else {
        None
      }
    }
    _ => None
  }
}
