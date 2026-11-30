///|
fn line_ignore(comment : StringView, line : Int32) -> (Int32, String)? {
  guard comment is ['/', '/', .. text] else { return None }
  guard text.trim_start().split_once(" ") is Some((command, rest)) else {
    return None
  }
  let target = match command {
    "mbtlint-ignore-next-line" => line + 1
    "mbtlint-ignore-line" => line
    _ => return None
  }
  let id = match rest.split_once(" -- ") {
    Some((id, reason)) if !reason.is_blank() => id.trim()
    Some(_) => return None
    None => rest.trim()
  }
  guard !id.is_empty() &&
    id != "*" &&
    !id.iter().any(c => c.is_whitespace()) &&
    !text.contains("\u{2028}") &&
    !text.contains("\u{2029}") else {
    return None
  }
  Some((target, id.to_owned()))
}

///|
fn collect_line_ignores(
  path : String,
  source : String,
) -> Set[(Int32, String)]? {
  // Skip the second lexer pass on files with no possible directive.
  guard source.contains("mbtlint-ignore-") else { return None }
  let lexed = if path.has_suffix(".mbtx") {
    let split = @frontmatter.split(source, name=path)
    @lexer.tokens_from_string(
      source[split.body_offset:],
      name=path,
      start_pos=split.body_start,
      comment=true,
    )
  } else {
    @lexer.tokens_from_string(source[:], name=path, comment=true)
  }
  let ignores = Set([])
  for (token, start, _) in lexed.tokens {
    if token is @tokens.COMMENT(comment) &&
      line_ignore(comment.content[:], start.lnum) is Some(ignore_) {
      ignores.insert(ignore_)
    }
  }
  if ignores.is_empty() {
    None
  } else {
    Some(ignores)
  }
}
