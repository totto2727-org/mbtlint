///|
/// The host decides how lint failures map to a process exit code.
pub(all) suberror LintFailed {
  LintFailed(Int32)
}

///|
/// Return an Admiral app, not a new command-line runner.
/// `discover` supplies the project files when no paths are given.
/// Override the default user cache directory with `cache_dir`.
// mbtlint-ignore-next-line prefer-labelled-parameters -- Keep the existing positional Config argument.
pub fn engine(
  config : Config,
  emit~ : (Diagnostic) -> Unit = d => println(d),
  cache_dir? : String,
  discover? : async () -> Array[String],
) -> @admiral.CliApp {
  let files = @admiral.position_strings(
    "files",
    required=discover is None,
    description="MoonBit source paths (defaults to the project when configured)",
  )
  let fix = @admiral.bool(
    "fix",
    description="Apply one pass of non-overlapping fixes",
  )
  let no_cache = @admiral.bool(
    "no-cache",
    description="Do not read or write the lint result cache",
  )
  @admiral.CliApp(
    name="lint",
    description="Lint MoonBit source files",
    options=[fix, no_cache],
    positionals=[files],
    run=Some(ctx => {
      let selected = ctx.get_strings(files)
      let paths = match (selected, discover) {
        ([], Some(discover)) => discover()
        _ => selected.iter().to_array()
      }
      let write = ctx.get_bool(fix)
      let cache = if write || ctx.get_bool(no_cache) {
        None
      } else {
        LintCache::open(config, cache_dir)
      }
      let errors = for path in paths; total = 0 {
        guard path.has_suffix(".mbt") ||
          path.has_suffix(".mbtx") ||
          path.has_suffix(".mbtp") ||
          path.has_suffix(".mbt.md") else {
          fail("Expected a .mbt, .mbtx, .mbtp, or .mbt.md source file: \{path}")
        }
        let bytes = @fs.read_file_to_bytes(path) catch {
          IOError(reason) => fail("Cannot read \{path}: \{reason}")
        }
        let source = @utf8.decode(bytes) catch {
          _ => fail("Invalid UTF-8: \{path}")
        }
        let diagnostics = if write {
          let result = config.fix(path~, source~)
          if result.rejected {
            fail("Refusing to write \{path}: a rule produced invalid syntax")
          }
          if result.source != source {
            if @fs.read_file_to_bytes(path) != bytes {
              fail("Refusing to overwrite changed file: \{path}")
            }
            @fs.write_bytes_to_file(path, @utf8.encode(result.source)) catch {
              IOError(reason) => fail("Cannot write \{path}: \{reason}")
            }
          }
          result.diagnostics
        } else if cache is Some(cache) {
          cache.lint(config~, path~, source~, bytes~)
        } else {
          config.lint(path~, source~)
        }
        let next = for d in diagnostics; count = total {
          emit(d)
          continue count + (if d.severity == Error { 1 } else { 0 })
        } nobreak {
          count
        }
        continue next
      } nobreak {
        total
      }
      if errors > 0 {
        raise LintFailed(errors)
      }
    }),
  )
}
