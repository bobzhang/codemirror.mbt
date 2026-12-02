// The document is represented as a B-tree of leaves (chunks of lines) and
// branches (up to ten leaves or other branches). The tree is used to go
// from line numbers to line objects and back, and to index by height.

///|
fn Chunk::leaf(lines : Array[Line]) -> Chunk {
  let c : Chunk = {
    is_leaf: true,
    lines,
    children: [],
    size: 0,
    height: 0.0,
    parent: None,
    owner: None,
  }
  let mut height = 0.0
  for l in lines {
    l.parent = Some(c)
    height += l.height
  }
  c.height = height
  c
}

///|
fn Chunk::branch(children : Array[Chunk]) -> Chunk {
  let c : Chunk = {
    is_leaf: false,
    lines: [],
    children,
    size: 0,
    height: 0.0,
    parent: None,
    owner: None,
  }
  let mut size = 0
  let mut height = 0.0
  for ch in children {
    size += ch.chunk_size()
    height += ch.height
    ch.parent = Some(c)
  }
  c.size = size
  c.height = height
  c
}

///|
fn Chunk::chunk_size(self : Chunk) -> Int32 {
  if self.is_leaf {
    self.lines.length()
  } else {
    self.size
  }
}

///|
fn Chunk::remove_inner(self : Chunk, at : Int32, n : Int32) -> Unit {
  if self.is_leaf {
    for i in at..<(at + n) {
      let line = self.lines[i]
      self.height -= line.height
      clean_up_line(line)
      signal_later_line(line, "delete", [])
    }
    let lines = self.lines
    let out = []
    for i, l in lines {
      if i < at || i >= at + n {
        out.push(l)
      }
    }
    self.lines = out
    return
  }
  self.size -= n
  let mut at = at
  let mut n = n
  let mut i = 0
  while i < self.children.length() {
    let child = self.children[i]
    let sz = child.chunk_size()
    if at < sz {
      let rm = imin(n, sz - at)
      let old_height = child.height
      child.remove_inner(at, rm)
      self.height -= old_height - child.height
      if sz == rm {
        self.children.remove(i) |> ignore
        i -= 1
        child.parent = None
      }
      n -= rm
      if n == 0 {
        break
      }
      at = 0
    } else {
      at -= sz
    }
    i += 1
  }
  // If the result is smaller than 25 lines, ensure that it is a single leaf
  // node.
  if self.size - n < 25 &&
    (self.children.length() > 1 || !self.children[0].is_leaf) {
    let lines = []
    self.collapse(lines)
    let leaf = Chunk::leaf(lines)
    let old = self.children
    self.children = [leaf]
    leaf.parent = Some(self)
    for c in old {
      c.release_subtree()
    }
  }
}

///|
/// Unlink a discarded subtree's chunks from each other. Its lines have moved
/// to another chunk, so nothing reaches it; on the native backend, which
/// counts references, its parent/child links would otherwise keep it alive.
fn Chunk::release_subtree(self : Chunk) -> Unit {
  self.parent = None
  if !self.is_leaf {
    for c in self.children {
      c.release_subtree()
    }
    self.children = []
  }
}

///|
fn Chunk::collapse(self : Chunk, lines : Array[Line]) -> Unit {
  if self.is_leaf {
    for l in self.lines {
      lines.push(l)
    }
  } else {
    for c in self.children {
      c.collapse(lines)
    }
  }
}

///|
fn Chunk::insert_inner(
  self : Chunk,
  at : Int32,
  lines : Array[Line],
  height : Double,
) -> Unit {
  if self.is_leaf {
    self.height += height
    let out = []
    for i in 0..<at {
      out.push(self.lines[i])
    }
    for l in lines {
      out.push(l)
    }
    for i in at..<self.lines.length() {
      out.push(self.lines[i])
    }
    self.lines = out
    for l in lines {
      l.parent = Some(self)
    }
    return
  }
  self.size += lines.length()
  self.height += height
  let mut at = at
  let mut i = 0
  while i < self.children.length() {
    let child = self.children[i]
    let sz = child.chunk_size()
    if at <= sz {
      child.insert_inner(at, lines, height)
      if child.is_leaf && child.lines.length() > 50 {
        // To avoid memory thrashing when child.lines is huge, small slices
        // are taken in order.
        let remaining = child.lines.length() % 25 + 25
        let mut pos = remaining
        while pos < child.lines.length() {
          let end = imin(pos + 25, child.lines.length())
          let leaf = Chunk::leaf(child.lines[pos:end].to_owned())
          pos = end
          child.height -= leaf.height
          i += 1
          self.children.insert(i, leaf)
          leaf.parent = Some(self)
        }
        child.lines = child.lines[0:remaining].to_owned()
        self.maybe_spill()
      }
      break
    }
    at -= sz
    i += 1
  }
}

///|
/// When a node has grown, check whether it should be split.
fn Chunk::maybe_spill(self : Chunk) -> Unit {
  if self.children.length() <= 10 {
    return
  }
  let mut me = self
  while true {
    let len = me.children.length()
    let spilled = me.children[len - 5:len].to_owned()
    me.children = me.children[0:len - 5].to_owned()
    let sibling = Chunk::branch(spilled)
    match me.parent {
      None => {
        // Become the parent node
        let copy = Chunk::branch(me.children)
        copy.parent = Some(me)
        me.children = [copy, sibling]
        me = copy
      }
      Some(p) => {
        me.size -= sibling.size
        me.height -= sibling.height
        let my_index = index_of_phys(p.children, me)
        p.children.insert(my_index + 1, sibling)
      }
    }
    sibling.parent = me.parent
    if me.children.length() <= 10 {
      break
    }
  }
  match me.parent {
    Some(p) => p.maybe_spill()
    None => ()
  }
}

///|
fn Chunk::any_line_length(
  self : Chunk,
  first : Int32,
  visit : (Int32, Int32) -> Bool,
) -> Bool {
  if self.is_leaf {
    for i, line in self.lines {
      if visit(first + i, line.text.length()) {
        return true
      }
    }
  } else {
    let mut n = first
    for child in self.children {
      if child.any_line_length(n, visit) {
        return true
      }
      n += child.chunk_size()
    }
  }
  false
}

///|
/// Iterate over `n` lines starting at offset `at`. Stops (returning true)
/// when `op` returns true.
fn Chunk::iter_n(
  self : Chunk,
  at : Int32,
  n : Int32,
  op : (Line) -> Bool,
) -> Bool {
  if self.is_leaf {
    for i in at..<(at + n) {
      if op(self.lines[i]) {
        return true
      }
    }
    return false
  }
  let mut at = at
  let mut n = n
  for child in self.children {
    let sz = child.chunk_size()
    if at < sz {
      let used = imin(n, sz - at)
      if child.iter_n(at, used, op) {
        return true
      }
      n -= used
      if n == 0 {
        break
      }
      at = 0
    } else {
      at -= sz
    }
  }
  false
}
