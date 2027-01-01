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
| `src/dirs.vlt` | Pure: `add-dir`: the line typed, a directory's name in a guest, what the transcript says Claude Code made of an `/add-dir` |
| `src/event.vlt` | Pure: hook events, transcript lines, the hook envelope |
| `src/fsm.vlt` | Pure: the session state machine (inputs → state, actions) |
| `src/launch.vlt` | Pure: the claude command line, the clean environment, vpilot's hooks-only settings |
| `src/api.vlt` | Pure: the API's request, response and event lines |
| `src/fact.vlt` | Facts and the `FactSink` capability (none, JSONL, fan-out, recorded) |
| `src/sysinfo.vlt` | The host's figures (`sys.*`): pure parsers over the kernel's files, the `Probe` capability (host, in memory), the sampler and its rates. A public module: other programs sample their own machine with it |
| `src/transcript.vlt` | Pure: each transcript line as facts (messages, thinking, tool calls and results, todos, usage, commits and pull requests), through a per-session tally |
| `src/branch.vlt` | Pure but for the copy: fork, resume, retry and edit as plans over a transcript (where to cut it, what to resume, what to type) |
| `src/graph.vlt` | Pure: the graph's schema, and each fact as a plan of statements over keys |
| `src/store.vlt` | Feature `graph`: the id_effect_graph file store, the `GraphFacts` sink, the Graph RPC service for Atlas (bearer token) |
| `src/store_off.vlt` | The same API without the graph: the crates.io build |
| `bin/crates-io` | A cargo command on the crates.io manifest (the graph's git dependencies stripped) |
| `src/backend.vlt` | The `Backend` and `Terminal` capabilities: host (PTY) and scripted |
| `src/vm.vlt` | The VM backend: `vagent run --tty` in the PTY, hooks relayed through a file on the guest's share, the share read without following links; a host directory cloned onto the share for `add-dir` |
| `src/daemon.vlt` | Sessions as acquire/use/release; every request; tests against the scripted backend |
| `src/server.vlt` | The API and hook sockets; the client's connection |
| `src/bestof.vlt` | `best-of`: N tries of one task, the gate, the smallest passing diff; the `Pilots` and `Workspace` capabilities (socket and host, in memory) |
| `src/run.vlt` | `run`: one task, headless, in a host session (the brief typed, its turns and any it starts itself waited for, permission prompts answered no, the last message out, exit 0/124/1/143); the `Runs` capability (socket, in memory) |
| `src/cli.vlt`, `src/app.vlt` | Options and `USAGE`; the program and `main_code` |
| `src/fixtures/` | Screens, hook events and transcripts recorded from Claude Code 2.1.330 (paths anonymised) |
| `spec/model.vlt` | The interaction model: every way into vpilot (subcommands, options, graph queries, API requests, hook events, graph facts, screens, mesh procedures), one entry each |
| `spec/lint.vlt` | The model against the sources: a missing or stale entry fails the tests |
| `spec/driver.vlt` | The vpilot Driver, an implementation of id_vbdd's `Driver` (and its factory): the built binary against a throwaway daemon with stand-in `claude` and `vagent` |
| `spec/standin/`, `spec/play/` | The stand-ins (shell), and the scripts they play |
| `spec/steps.vlt` | Step helpers over id_vbdd's tree: `act`, `refused`, `shows`, `facts`, `played`; `id@state` hits |
| `spec/features/AREA.vlt` | The scenario tree, one file per area (lifecycle, permissions, stop, turns, branch, dialogs, facts, vm, remote, cli); each exports `area` |
| `spec/suite.vlt` | The suite (model, areas, changes, drivers): one line per area; the runner's main |
| `changes/` | Change files (`NNNN-slug.vlt`); build.rs compiles them all, no list to edit |
| `tests/bdd.rs` | The spec's own tests: the lint, the Driver, the steps, the suite as written (feature `graph` only) |
| `tests/vbdd.rs` | The scenario runner (harness = false): the whole tree, or `-- vbdd ARGS` (feature `graph` only) |
| `src/lib.rs`, `src/main.rs` | `include!`s of the generated Rust, and the entry point |
| `build.rs` | Compiles `src/*.vlt` into `OUT_DIR` with `voltaic-driver` |
| `nix/package.nix`, `nix/module.nix`, `nix/test.nix` | The package (from `Cargo.lock` alone), the user service, its VM test |
| `devenv.nix` | The development environment; `flake.nix` never imports it |

## Commands

Run everything through devenv; nothing else is assumed on PATH.

```sh
devenv shell -- check       # fmt, clippy -D warnings, tests (under coverage), cargo package
devenv shell -- coverage    # line coverage of the .vlt source (id_vcov), gated by coverage.toml
devenv shell -- check-nix   # alejandra, nix flake check (package with tests, VM test)
devenv test                 # both: the CI gate
devenv shell -- bdd         # the scenarios (CI job `bdd`): report, coverage; fails on FAIL or XPASS
devenv shell -- bdd ARGS    # id_vbdd's `vbdd ARGS`: run --filter ID, coverage, tree, change new SLUG
devenv shell -- ci          # every job of .github/workflows/ci.yml, in order: run it before a push
```

The BDD tree is id_vbdd's ([Industrial/id_vbdd](https://github.com/Industrial/id_vbdd), a
tag-pinned git dev-dependency in the graph block). A new area is a file in `spec/features/` and one
line in `spec/suite.vlt`'s list; a new change is a file in `changes/`. Every `when` names the model
ids it exercises. e2e coverage of the model is reported and not yet gated (Phase C gates it at 100%).

## Coverage

Line coverage of the `.vlt` source is gated in CI (the `coverage` job, run by
[id_vcov](https://github.com/Industrial/id_vcov) at the pin of flake.nix's
`id_vcov` input) at the ratchet value in `coverage.toml` (`min = N`, nothing else).
The target is 95%. There are no exclusions and none may be added: no ignore
comments, no exclude list, no path filter. A path without a test seam gets a
capability with a live and an in-memory implementation, not an exception. The
value may only rise. The `coverage` check is not a required one.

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
