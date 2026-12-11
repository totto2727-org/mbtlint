///|
/// A half-open UTF-16 range in the exact source passed to lint.
pub struct Edit {
  start : Int32
  end : Int32
  replacement : String
}

///|
/// The result of one fix pass, including findings left after the edits.
pub struct FixResult {
  source : String
  applied : Int32
  diagnostics : Array[Diagnostic]
  rejected : Bool
}

///|
/// Parser locations count Unicode scalars, while String slices use UTF-16.
priv struct LazyOffsets(Ref[Array[Int32]?])

///|
fn LazyOffsets::range(
  self : LazyOffsets,
  path~ : String,
  source~ : String,
  loc~ : @basic.Location,
) -> (Int32, Int32)? {
  guard loc.start.fname == path &&
    loc.end.fname == path &&
    loc.start.lnum > 0 &&
    loc.start.cnum >= 0 &&
    loc.start.cnum <= loc.end.cnum else {
    return None
  }
  let table = match self.0.val {
    Some(table) => table
    None => {
      let table = [0]
      for ch in source; pos = 0 {
        let next = pos + (if ch.to_int() >= 0x10000 { 2 } else { 1 })
        table.push(next)
        continue next
      }
      self.0.val = Some(table)
      table
    }
  }
  guard loc.end.cnum < table.length() else { return None }
  Some((table[loc.start.cnum], table[loc.end.cnum]))
}

///|
/// Apply one deterministic pass in memory. Reject the whole batch if it breaks parsing.
pub fn Config::fix(
  self : Config,
  path~ : String,
  source~ : String,
) -> FixResult {
  let diagnostics = self.lint(path~, source~)
  let edits : Array[(Int32, Edit)] = []
  for i, d in diagnostics {
    if d.fix is Some(e) && source[e.start:e.end] != e.replacement[:] {
      edits.push((i, e))
    }
  }
  edits.sort_by_key(entry => (entry.1.start, entry.0))
  let out = StringBuilder()
  let (cursor, applied) = for
    (_, e) in edits
    cursor = 0, last_start = -1, applied = 0 {
    if e.start < cursor || e.start == last_start {
      continue
    }
    out.write_view(source[cursor:e.start])
    out.write_string(e.replacement)
    continue e.end, e.start, applied + 1
  } nobreak {
    (cursor, applied)
  }
  if applied == 0 {
    return { source, diagnostics, applied, rejected: false, }
  }
  out.write_view(source[cursor:])
  let updated = out.to_string()
  let remaining = self.lint(path~, source=updated)
  if remaining.any(d => d.rule_id is None) {
    { source, diagnostics, applied: 0, rejected: true, }
  } else {
    { source: updated, diagnostics: remaining, applied, rejected: false, }
  }
}
