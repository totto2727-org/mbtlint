# mbtlint

mbtlint is a programmable MoonBit source linter for projects that configure rules in `lint.mbtx`.
It runs through Moon and does not install a separate executable.

## Usage

Use the [example `lint.mbtx`](lint.mbtx) as your starting point.
Run this command from the project root:

```console
$ moon run lint.mbtx
```

The script lints the local package sources and tests that `moon check` selects, including executable blocks in `.mbt.md` files.
The script does not lint dependencies or standalone scripts in project mode.
For proof syntax that the parser does not support, the script reports a warning. Moon still checks the proof file.
Run `moon run lint.mbtx -- --fix` to apply available fixes, or `moon run lint.mbtx -- --no-cache` to run without the cache.
The script does not change Markdown files.

## Key features

- Enable all 31 built-in rules with `@preset.recommended()`.
- Add MoonBit rules that inspect the official parser's syntax tree.
- Apply supported fixes on request and reuse diagnostics through a [local cache](docs/cache.md).

## Prerequisites

- **MoonBit**: The example is verified with Moon `0.1.20261126`.
- **Nix**: Optional. Run `nix develop` to use the toolchain from the overlay in `flake.lock`.

## Setup

For a MoonBit module, add the library as a dependency:

```bash
moon add totto2727/mbtlint
```

A standalone `.mbtx` script instead uses versioned imports in its header, such as `"totto2727/mbtlint@0.1.0/preset"`.
Moon resolves these imports through Mooncakes, not through a neighboring `moon.work`.
To try an unreleased checkout, follow the [local script instructions](./AGENTS.md#try-an-unreleased-checkout).

## API

| Package | What it provides |
| --- | --- |
| [`totto2727/mbtlint/core`](src/core/) | Configuration, diagnostics, rule authoring, and the Admiral adapter |
| [`totto2727/mbtlint/moon`](src/moon/) | Project source selection for `moon check` |
| [`totto2727/mbtlint/rule`](src/rule/) | One constructor per built-in rule, such as `@rule.no_mut()` |
| [`totto2727/mbtlint/preset`](src/preset/) | The single built-in preset, `@preset.recommended()`, with every rule enabled |

### Configure rules

The preset enables the [safety](docs/safety.md), [collection](docs/collections.md), [convention](docs/conventions.md), [simplification](docs/simplifications.md), and [static contract](docs/static-contracts.md) checks.
Collection suggestions and the two rules for record field and argument label shorthand are warnings.
The other rules report errors.

Use `config.without_rule("no-mut")` to remove a rule or `config.with_rule(@rule.no_mut(), severity=Warning)` to change its severity.
Both return a new config and leave the original unchanged.
`@core.Config()` builds an empty configuration for callers who need to assemble one themselves.

### Ignore a rule on one line

Put `// mbtlint-ignore-next-line <rule-id>` immediately before the line to ignore, or append `// mbtlint-ignore-line <rule-id>` to that line.
Use one exact rule ID in an ordinary `//` comment.
Add ` -- <reason>` to explain why the exception is necessary.
For a documented declaration, put the next-line comment after the `///` documentation and directly before the declaration.
The next-line form stays on the intended declaration if the formatter wraps its signature.

```mbt
///|
/// Computes the score for legacy callers.
// mbtlint-ignore-next-line prefer-labelled-parameters -- Keep the existing public signature.
pub fn score(a : Int32, b : Int32, c : Int32, d : Int32) -> Int32 {
  a + b + c + d
}
```

The comment suppresses diagnostics and their suggested fixes only when the rule ID and the diagnostic's start line match.
The next-line form targets the next physical line, even if it is blank.
No directive can suppress parser errors, and wildcards, ranges, and file-wide ignores are not supported.

| Rule | When a project may need an exception |
| --- | --- |
| `no-mut`, `no-unsafe-operations` | An in-place algorithm or a hot loop with a separately established bounds invariant may require mutation or unchecked access. |
| `no-panic`, `no-try-bang`, `no-unsafe-unwrap` | A program may deliberately fail fast when it detects a broken invariant. The unwrap rule can also report a custom method with the same name. |
| `catch-hides-failure`, `pure-name-is-pure`, `safe-name-is-safe` | Best-effort cleanup may return a literal fallback, or a parser may deliberately log. These rules infer intent from syntax and names, not behavior. |
| `prefer-collection-*` | A custom iterable may not offer the suggested method. Verify evaluation order and allocation before rewriting a loop. These suggestions are warnings and do not offer fixes. |
| `prefer-labelled-parameters`, `require-public-docs` | Changing positional parameters can break a public API, and generated public declarations may have no source documentation to edit. |

### Run the linter

`@core.engine(config~)` returns an Admiral `CliApp`.
Set `discover=@moon.check_sources` to use Moon's source selection when there are no path arguments.
Call `app.run()` directly to use the process arguments.
Do not catch errors from `app.run()` or set an exit code in the script.
The [example script](lint.mbtx) prints diagnostics and lets Moon report a command failure.

Use `config.lint(path~, source~)` for diagnostics without filesystem access.
Use `config.fix(path~, source~)` to get revised source, the edit count, and remaining diagnostics without writing to disk.
The engine skips overlapping edits and rejects the edit batch if the result does not parse.
It does not type-check fixes.

### Write a rule

Create a rule with `@core.Rule` and return a fresh `@core.Listener` for each file.
`on_decl` sees top-level declarations before their children, and `on_expr` sees nested expressions in preorder.
Both receive [official MoonBit parser nodes](https://github.com/moonbitlang/parser).
Use `ctx.text(loc)` for the exact source spelling, `(ctx.report)(loc, message)` to report a finding, or `(ctx.report_fix)(loc, message, replacement)` to offer an edit.
Give deterministic rules a `revision` and change it whenever their behavior or captured inputs change.
An unversioned rule disables disk cache reuse for that configuration.

## Development

For project structure, local acceptance tests, and benchmark commands, see [AGENTS.md](./AGENTS.md) and the [performance guide](docs/performance.md).

## License

[MIT](./LICENSE)

_This README was generated from the [share-artifact skill](https://raw.githubusercontent.com/totto2727-org/agent/refs/heads/main/plugins/totto2727-coding/skills/share-artifact/SKILL.md) and [README template](https://raw.githubusercontent.com/totto2727-org/agent/refs/heads/main/plugins/totto2727-coding/skills/share-artifact/readme/template.md)._
