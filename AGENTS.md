# Agent instructions

id_vpilot is one small tool in its own repository: a crate (`id_vpilot`,
binary `vpilot`) and a flake (package, overlay, NixOS module, checks). It is
part of a set of `id_v*` tools kept on each other's latest releases by
[equilibrium](https://github.com/Industrial/equilibrium).

`vpilot daemon` drives the real interactive `claude` in PTYs it owns: input as
keys, events from Claude Code's hooks (`vpilot hook`), output from the session
transcript. The other subcommands are clients of its Unix-socket API.

## Layout

| Path | What |
|------|------|
| `src/common.vlt` | The error type |
| `src/screen.vlt` | Pure: dialog recognisers over the vt100 screen's text, the keys that answer them |
| `src/event.vlt` | Pure: hook events, transcript lines, the hook envelope |
| `src/fsm.vlt` | Pure: the session state machine (inputs → state, actions) |
| `src/launch.vlt` | Pure: the claude command line, the clean environment, vpilot's hooks-only settings |
| `src/api.vlt` | Pure: the API's request, response and event lines |
| `src/fact.vlt` | Facts and the `FactSink` capability (none, JSONL, fan-out, recorded) |
| `src/transcript.vlt` | Pure: each transcript line as facts (messages, thinking, tool calls and results, todos, usage, commits and pull requests), through a per-session tally |
| `src/branch.vlt` | Pure but for the copy: fork, resume, retry and edit as plans over a transcript (where to cut it, what to resume, what to type) |
| `src/graph.vlt` | Pure: the graph's schema, and each fact as a plan of statements over keys |
| `src/store.vlt` | Feature `graph`: the id_effect_graph file store, the `GraphFacts` sink, the Graph RPC service for Atlas (bearer token) |
| `src/store_off.vlt` | The same API without the graph: the crates.io build |
| `bin/crates-io` | A cargo command on the crates.io manifest (the graph's git dependencies stripped) |
| `src/backend.vlt` | The `Backend` and `Terminal` capabilities: host (PTY) and scripted |
| `src/vm.vlt` | The VM backend: `vagent run --tty` in the PTY, hooks relayed through a file on the guest's share, the share read without following links |
| `src/daemon.vlt` | Sessions as acquire/use/release; every request; tests against the scripted backend |
| `src/server.vlt` | The API and hook sockets; the client's connection |
| `src/cli.vlt`, `src/app.vlt` | Options and `USAGE`; the program and `main_code` |
| `src/fixtures/` | Screens, hook events and transcripts recorded from Claude Code 2.1.330 (paths anonymised) |
| `spec/model.vlt` | The interaction model: every way into vpilot (subcommands, options, graph queries, API requests, hook events, graph facts, screens, mesh procedures), one entry each |
| `spec/lint.vlt` | The model against the sources: a missing or stale entry fails the tests |
| `spec/bdd.vlt` | The BDD types, Driver capability, runner and coverage (DESIGN §2), until id_vbdd v0.1.0 replaces them |
| `spec/driver.vlt` | The vpilot Driver: the built binary against a throwaway daemon with stand-in `claude` and `vagent` |
| `spec/standin/`, `spec/play/` | The stand-ins (shell), and the scripts they play |
| `spec/scenarios.vlt` | The scenario tree, run with the Driver; prints e2e coverage |
| `tests/bdd.rs` | `include!`s of the generated spec Rust (feature `graph` only) |
| `src/lib.rs`, `src/main.rs` | `include!`s of the generated Rust, and the entry point |
| `build.rs` | Compiles `src/*.vlt` into `OUT_DIR` with `voltaic-driver` |
| `nix/package.nix`, `nix/module.nix`, `nix/test.nix` | The package (from `Cargo.lock` alone), the user service, its VM test |
| `devenv.nix` | The development environment; `flake.nix` never imports it |

## Commands

Run everything through devenv; nothing else is assumed on PATH.

```sh
devenv shell -- check       # fmt, clippy -D warnings, tests (under coverage), cargo package
devenv shell -- coverage    # the tests under cargo-llvm-cov: target/coverage/table.md, the gate
devenv shell -- check-nix   # alejandra, nix flake check (package with tests, VM test)
devenv test                 # both: the CI gate
```

Line coverage is gated (`bin/coverage`, the CI job `coverage`, feature
`graph`): the gate is the last baseline rounded down, so it cannot drop; the
target is 95%. Generated Rust has no line map, so each `OUT_DIR/X.rs` counts as
`src/X.vlt`, and `#[cfg(test)]` items (test blocks, test helpers) are left
out. Raise the gate in `bin/coverage` when tests lift the total; never lower it.

## Rules

- Source is Voltaic (`.vlt`) on id_effect. Do not add hand-written Rust beyond
  the `include!`s; `rust` blocks inside `.vlt` are for the async I/O edges
  (tokio sockets, the PTY, the graph and its server) only. No hand-rolled
  threads, loops or retries: use
  id_effect's effects, resources, schedules and streams.
- Voltaic and id_effect are pinned exactly (`=x.y.z`). Bump them deliberately
  and run the full gate.
- `Cargo.lock` is committed and is what Nix builds from.
- The graph's dependencies are git-only (id_effect_graph's remote surface is not
  on crates.io): they sit between `# >>> graph` and `# <<< graph` in Cargo.toml,
  with the `[patch.crates-io]` that puts every id_effect crate on the same rev.
  crates.io gets the manifest without that block (`bin/crates-io cargo publish`);
  `check` runs clippy, the tests and `cargo package` on both.
- Behaviour changes need a test in the `.vlt` file they touch. Tests run
  against recorded fixtures and the scripted backend: nothing in the test
  suite may start claude or call a model.
- The usage criterion: vpilot adds no model calls, MCP servers, tools or
  system-prompt text to a session. The settings file holds hooks only; `vpilot
  hook` never writes to stdout. `src/launch.vlt`'s tests pin this; keep them.
- Fixtures come from real sessions with paths and names anonymised. Never
  commit a transcript's `api-request-blob` lines: they hold the system prompt.
- Commits are conventional (`feat:`, `fix:`, `chore:` …): equilibrium picks the
  next release version from them.

## Releases

A tag `vX.Y.Z` is a release. equilibrium cuts them: after its own work merges, it
opens a release pull request (`chore(release): vX.Y.Z`: Cargo.toml's version,
Cargo.lock, CHANGELOG.md), and once that merges it pushes the tag. `publish.yml`
then checks the tag against Cargo.toml's version, creates the GitHub Release,
attaches the binary, .crate and SBOM, and publishes to crates.io. Tags are not
signed. Flake consumers pin the tag (`github:Industrial/id_vpilot/vX.Y.Z`), and
equilibrium moves that pin.
