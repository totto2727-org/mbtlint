///|
#derive(FromJson)
priv struct CheckSummary {
  moon_errors : Int32
  diagnostic_errors : Int32
}

///|
#derive(FromJson)
priv struct CheckReport {
  version : Int32
  summary : CheckSummary
}

///|
#derive(FromJson)
priv struct CheckMetadata {
  packages : Array[Json]
}

///|
fn read_json(path : String) -> Json raise {
  @json.parse(@fs.read_file_to_string(path)) catch {
    error => fail("Cannot read Moon check metadata at \{path}: \{error}")
  }
}

///|
fn CheckMetadata::collect(
  self : CheckMetadata,
  paths : Set[String],
) -> Unit raise {
  for pkg in self.packages {
    guard pkg is Object(fields) &&
      fields.get("is-third-party") is Some(True | False) else {
      fail("Invalid package in Moon check metadata")
    }
    if fields.get("is-third-party") is Some(False) {
      let source_paths : Set[String] = Set([])
      for key in ["files", "wbtest-files", "test-files", "mbt-md-files"] {
        guard fields.get(key) is Some(Object(files)) else {
          fail("Invalid \{key} in Moon check metadata")
        }
        for path, _ in files {
          source_paths.insert(path)
        }
      }
      for key in ["check-command", "wbtest-check-command", "test-check-command"] {
        match fields.get(key) {
          Some(Array(args)) =>
            for arg in args {
              if arg is String(path) && source_paths.contains(path) {
                paths.insert(path)
              }
            }
          Some(Null) => ()
          _ => fail("Invalid \{key} in Moon check metadata")
        }
      }
    }
  }
}

///|
/// Return the local source files selected by `moon check` in the current project.
/// Ordinary compiler diagnostics do not prevent linting the selected files.
pub async fn check_sources() -> Array[String] {
  let (status, stdout, stderr) = @process.collect_output("moon", [
    "check", "--json", "--no-mbti", "--target-dir", "_build",
  ])
  let report : CheckReport = @json.from_json(@json.parse(stdout.text())) catch {
    _ =>
      fail(
        "Cannot read the moon check report (exit \{status}): \{stderr.text()}",
      )
  }
  guard report.version == 1 &&
    (
      status == 0 ||
      (report.summary.moon_errors == 0 && report.summary.diagnostic_errors > 0)
    ) else {
    fail(
      "Cannot discover Moon check sources (exit \{status}):\n\{stdout.text()}\n\{stderr.text()}",
    )
  }
  let backends : Array[String] = @json.from_json(read_json("_build/index.json"))
  let paths : Set[String] = Set([])
  for backend in backends {
    guard ["wasm", "wasm-gc", "js", "native", "llvm"].contains(backend) else {
      fail("Unexpected Moon check backend: \{backend}")
    }
    let meta : CheckMetadata = @json.from_json(
      read_json("_build/\{backend}/debug/check/packages.json"),
    )
    meta.collect(paths)
  }
  let cwd = @env.current_dir().unwrap_or("")
  let files = paths
    .iter()
    .map(path => {
      let prefix = if path.has_prefix(cwd + "\\") {
        cwd + "\\"
      } else {
        cwd + "/"
      }
      if path.has_prefix(prefix) && !cwd.is_empty() {
        path[prefix.length():].to_owned()
      } else {
        path
      }
    })
    .to_array()
  files.sort()
  files
}
