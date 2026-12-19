# mbtlint development

## Repository structure

- `src/core/`: config, rule/listener API, parser walk, fixes, cache, and Admiral adapter
- `src/moon/`: local `moon check` source discovery
- `src/rule/`: built-in rule constructors (one file per rule ID)
- `src/preset/`: `@preset.recommended()` enabling all built-in rules
- `lint.mbtx`, `test/`, `bench/`: example script, isolated registry fixture, and cache benchmark
- `README.mbt.md`, `docs/`, `specs/`: consumer docs, rule reference, and FSL 5 specifications

## Development commands

Run from the repository root in `nix develop` or `nix develop .#ci`.
Read `mbt-coding` before editing production code and `mbt-test` before editing tests.

- Format check: `moon fmt --check` and `moon fmt --check README.mbt.md lint.mbtx test/*.mbtx bench/*.mbtx`
- Static check: `moon check --deny-warn`
- Behavior tests: `moon test` and `moon run --target native test/test_script.mbtx`
- Unreleased checkout: `script_home=$(moon run --target native test/test_script.mbtx -- prepare-home)` then `MOON_HOME="$script_home" moon run lint.mbtx`
- Package inspection: `moon info` and `moon package --list`

## Architecture

- Keep imports one-way (`preset -> rule -> core`), keep `moon` independent of `core`, and do not add a root re-export package.
- Keep `core` lint and fix logic pure in memory; isolate CLI parsing and disk cache I/O at the Admiral boundary.
- Call `app.run()` directly in lint scripts; do not catch `app.run()` errors or set an exit code manually.
- Publish `totto2727/mbtlint` as a Mooncakes library (not a CLI executable) and keep shared CI actions on `@main`.

## Task-specific documentation

- Cache behavior: [docs/cache.md](docs/cache.md), [specs/lint-cache.fsl](specs/lint-cache.fsl)
- Static-contract rules: [docs/static-contracts.md](docs/static-contracts.md), [specs/static-contracts.fsl](specs/static-contracts.fsl)
- Benchmarks: [docs/performance.md](docs/performance.md)

## MoonBit README maintenance

Keep `README.md` as a relative symlink to `README.mbt.md`, and verify it with `moon fmt --check README.mbt.md` and `moon test`.
