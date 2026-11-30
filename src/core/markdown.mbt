///|
priv struct MarkdownFence {
  marker : Char
  width : Int32
  info : StringView
}

///|
fn markdown_fence(line : StringView) -> MarkdownFence? {
  let line = line.trim_start()
  guard line.iter().head() is Some('`' | '~' as marker) else { return None }
  let width = line.iter().take_while(ch => ch == marker).count()
  guard width >= 3 else { return None }
  Some({ marker, width, info: line[width:].trim(), })
}

///|
fn MarkdownFence::is_executable(self : MarkdownFence) -> Bool {
  let tags = self.info.to_owned().replace_all(old="\t", new=" ").split(" ")
  guard tags.filter(tag => !tag.is_empty()).to_array()
    is ["mbt" | "moonbit", "check", ..] else {
    return false
  }
  true
}

///|
fn checked_markdown_source(source : String) -> String {
  let lines = source.split("\n").to_array()
  let included = Array::make(lines.length(), false)
  for index, line in lines; open = None {
    let fence = markdown_fence(line)
    match (open, fence) {
      (None, Some(fence)) => continue Some((index, fence))
      (Some((start, opening)), Some(closing)) if closing.marker ==
        opening.marker &&
        closing.width >= opening.width &&
        closing.info.is_empty() => {
        if opening.is_executable() {
          for content in (start + 1)..<index {
            included[content] = true
          }
        }
        continue None
      }
      _ => continue open
    }
  }
  let checked = StringBuilder()
  for index, line in lines {
    if index != 0 {
      checked.write_char('\n')
    }
    if included[index] {
      checked.write_view(line)
    } else {
      for _ in line {
        checked.write_char(' ')
      }
    }
  }
  checked.to_string()
}
