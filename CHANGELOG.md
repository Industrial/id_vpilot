# Changelog

## 0.14.2

### Fixes and other changes

- chore(deps): bump 4 dependencies to their latest releases (#94) (43ef5a7)

## 0.14.1

### Fixes and other changes

- chore(deps): bump 4 dependencies to their latest releases (#89) (b6d9cec)

## 0.14.0

### Features

- feat: a host session's cap, its own systemd scope (--memory-max, --nice, --unset-env) (#85) (f85f2f6)

## 0.13.0

### Features

- feat: vpilot run, one task headless in an ordinary session (#83) (004b77a)

## 0.12.0

### Features

- feat: add-dir, a host directory added to a running session, confirmed by Claude Code (#80) (03faef9)

## 0.11.1

### Fixes and other changes

- chore(deps): bump 2 dependencies to their latest releases (#78) (2e757e0)

## 0.11.0

### Features

- feat: the host's figures: sysinfo, the fact HostSampled and the graph's host_sampled (#75) (8d002ec)

## 0.10.3

### Fixes and other changes

- fix(deps): back to id_effect 0.13.0 (#73) (5419927)

## 0.10.2

### Fixes and other changes

- chore(deps): bump id_vbdd to v0.4.0 (#71) (03d91ca)

## 0.10.1

### Fixes and other changes

- chore(deps): bump 4 dependencies to their latest releases (#68) (bd16279)

## 0.10.0

### Features

- feat: vpilot best-of: N tries of one task with a gate (#66) (b3a0df9)
- feat: graph facts ID; BDD scenarios for dialogs, facts and cli (#59) (c2ab4b9)

### Fixes and other changes

- test: .vlt line coverage to 95% (2592/2723), gate ratcheted to 95 (#64) (69ada13)
- ci: gate .vlt line coverage with id_vcov at the 92% baseline (#63) (5f28629)
- test: scenarios for lifecycle, stop, vm and remote; every pair of those areas covered (#61) (080fda0)
- chore: id_vbdd by its tag v0.2.0, not the release commit's rev (#60) (ff7d9d2)
- test: BDD scenarios for turns and branch (#58) (2f36451)
- test: the BDD tree on id_vbdd 0.2.0, one file per area, and a bdd CI job (#57) (28a31c8)

## 0.9.0 (2026-12-28)

- A permission prompt that was allowed is recorded as allowed (#55). Before,
  a fast tool's hooks (PostToolUse, Stop) could arrive while vpilot was still
  typing the answer. The turn then ended in the graph first, and the graph
  showed the prompt as `abandoned` with `allowed: null`. vpilot now records
  the answer (`permission_answered`, and an operator's `dialog_answered`)
  before it types the keys.
- The interaction model and its scenarios (#55). `spec/model.vlt` lists every
  way into vpilot: 118 entries covering subcommands, options, graph queries,
  API requests, hook events, graph facts, screens and mesh procedures. A lint
  checks it against the sources in `cargo test`. The BDD Driver
  (`spec/driver.vlt`) runs the built binary against a throwaway daemon whose
  `claude` and `vagent` are stand-ins playing scripts. The first scenarios
  are: a permission prompt allowed; a stop at a pending prompt; a VM session
  whose vagent fails; `ls` over a loopback mesh. Line coverage went from
  80.4% to 91.1%, and the gate is now 90%.

## 0.8.4 (2026-12-28)

- `vpilot --version` (also `-V`, `version`) prints the version and the git
  revision the build was made from, when the build knew it (#44).
- A VM session reads only its own relay file, `/work/.vpilot/hooks-ID.jsonl`
  (#33). Before, a session whose vagent failed before the slot's share was
  reset read the previous session's `hooks.jsonl`. With it came that session's
  Claude Code session, its transcript and its kept origin.
- A VM session whose HOST_REPO has no remote the guest can clone, started
  without `--repo`, is refused: "a VM session needs a repo the guest can
  clone: … pass --repo URL" (#52). Before, vagent cloned its own default
  repository (nixos-dotfiles) and the agent worked in the wrong repository.
- A client whose output is closed early (`vpilot watch ID | head`,
  `vpilot graph sessions | head`) exits 0, quietly (#48). Before, `watch`
  hung after a panic and `graph` died with one.
- The start-up policy's dialog answers are recorded (#49). vpilot rejects a
  project's MCP servers by itself, as documented. Each answer is now a
  `dialog_answered` fact and a `dialog` statement on the Session
  (`mcp: rejected by policy`), and `vpilot graph sessions` lists them as
  `dialogs`. An operator's `answer` or `reject-mcp` is recorded `by operator`.
- The daemon writes to the journal when a session starts, ends and leaves
  `vpilot ls`, and which sessions it stops when it ends itself (#50).

## 0.8.3 (2026-12-28)

- A session stopped while a permission prompt was pending ends in the graph
  (#45). Before, the graph refused its end (`graph: session_ended: invalid
  transaction: statement … is already retracted`) and kept it waiting on the
  prompt, a ghost that Atlas counted in "needs you". Ending a session closes
  what is still open of it once each: the running turn (interrupted), the
  pending request (`status: abandoned`), queued prompts (`status: unsent`),
  `runs_on`, `runs_in`. No plan ends a statement twice or one that is not
  open, so no transaction fails that way again.
- `stop` no longer answers a pending prompt: it interrupts the turn (Esc)
  before typing `/exit`, whose Enter used to choose the prompt's "Yes".
- `vpilot graph permissions` prints each request's `status` and `waiting`.

## 0.8.2 (2026-12-28)

- The graph no longer refuses a turn's prompt uuid after a turn stopped at
  its permission prompt (`graph: prompted: schema: prompt_uuid allows one
  open statement per subject`, #41). Claude Code's `[Request interrupted by
  user…]` line is said, but it is not a prompt line, and `turns`, fork, retry
  and edit skip it. A turn's prompt uuid is said once, also when the next
  prompt line is read before its hook starts the turn.
- `always_rule` drawn again, changed, replaces the open one instead of being
  refused.

## 0.8.1 (2026-12-28)

- `answer ID always` works on Claude Code 2.1.330's `Yes, and don’t ask
  again for: RULE` option. The always option is found with a straight or
  curly apostrophe, with or without `for:` (#38).
- The rule that option offers (e.g. `cargo test *`) is published:
  `always_rule` on the pending `PermissionRequest` in the graph, a
  `permission_offered` fact, and `permission.always_rule` in `vpilot ls`.
  Atlas can label its always button with it.
- `vpilot graph permissions ID`: a session's permission requests, with the
  rule, the answer and the reason.

## 0.8.0 (2026-12-28)

- The mesh: `--mesh-listen IP:PORT` (off by default; loopback or tailnet
  only) serves the API and the graph to other hosts over id_effect's process
  mesh, as service `vpilot.HOST` (`Pilot.hello`, `read`, `act`, `query`,
  `watch`). It uses QUIC with mutual TLS: each peer's certificate is pinned
  in `MESH_DIR/peers` (from `vpilot mesh-id`), and the cluster cookie is
  `MESH_DIR/cookie`. Every pinned peer reads. Acting needs a request signed
  (SSHSIG, namespace `vpilot`) by a key in `--operators`, within 2 minutes
  and once per nonce (id_effect_authz roles `reader` and `operator`).
- Client: `vpilot --remote HOST[:PORT] ls|start|send|answer|…|graph …`.
  Acts are signed with `--key` (default `~/.ssh/id_ed25519`).
- Host identity: `--host NAME` (default: the hostname). In the graph, a
  `Session` has `uid` (`HOST/ID`) and `part_of` → Host. `ls` lists sessions
  as `HOST/ID`, and every command takes `ID` or `HOST/ID`.
- NixOS module: `host`, `mesh.listen`, `mesh.dir`, `mesh.operators`.

## 0.7.1 (2026-12-27)

- VM sessions can be branched: `fork`, `resume`, `retry` and `edit` of a VM
  session start a VM branch in a free slot (or `--slot N`), on a new branch
  (or `--branch B`) of the same repository from the source's base. The cut
  transcript goes to the guest as a vagent `--input` and is put in Claude
  Code's project directory before `claude --resume`. An ended VM session's
  transcript is kept in `STATE_DIR/origins/ID.jsonl`.

## 0.7.0 (2026-12-27)

- Branching conversations: `fork ID [TURN]`, `resume ID`, `retry ID TURN`
  and `edit ID TURN TEXT` (API ops and CLI verbs) start a new session from
  another one's conversation, running or ended, with
  `claude --resume … --fork-session`. A fork or redo at a turn resumes a copy
  of the transcript cut there; retry and edit type the prompt once the branch
  is idle. `turns ID` lists a session's turns by prompt uuid. Ended sessions
  keep their origin in `STATE_DIR/origins/`. VM sessions are not branched
  yet (#28).
- Graph: `Turn` `prompt_uuid`; `Session` `forked_from` → Turn (or Session)
  and `resumed_from` → Session; a branch's first Turn `edits` / `retries` →
  the Turn it redoes. Facts `prompted` and `forked`. `graph sessions` and
  `graph turns` show them.
- Fixed: a background subagent's permission prompt, allowed while its
  session was idle, left the session `running`.

## 0.6.2 (2026-12-27)

- Exact partial text: vpilot's hooks add Claude Code's MessageDisplay hook,
  and `partial` events carry the message so far as streamed (whole lines),
  with `message_id`, `final` and `source` (`hook`; `screen` for the
  fallback, a Claude Code without the hook).
- Fixed: a VM session's files carried the guest path (`/work/repo/…`) and no
  Repository. They are now stored under the session's Repository path (the
  host path for a HOST_REPO session), the same File a host session makes.

## 0.6.1 (2026-12-27)

- Subagent transcripts in the graph: a subagent's own transcript is read
  like the session's, and its messages, thinking, tool calls and usage are
  part of its Subagent. Its facts carry `agent` (the Task/Agent call). Its
  hooks make no ToolCall and no state change (a background subagent no
  longer makes an idle session `running`). The VM relay makes subagent
  transcripts group-readable too.

## 0.6.0 (2026-12-27)

- Session modes in the graph: the transcript's permission mode (`mode_set`),
  model and effort (`model_set`), each when it changes; `Session` keeps one
  open `permission_mode`, `model` and `effort`. `graph sessions` shows them.
- Permission answers for the composer: `answer` takes `always` (the prompt's
  "always allow" / "don't ask again" option) and `reason` with a no (Claude
  is told why and the turn goes on); CLI `answer ID always`,
  `answer ID deny REASON...`. The keys are read off the prompt as drawn, and
  `ls` lists its `options`. `PermissionRequest` gains `always` and `reason`,
  `permission_answered` its `always` and `reason`.

## 0.5.1 (2026-12-27)

- Fixed: VM sessions had no messages in the graph. The guest writes its
  transcript 0600, so the host daemon could not read it; the guest relay now
  makes it group-readable at every hook.
- A transcript the daemon cannot read is said on stderr once per session.

## 0.5.0 (2026-12-27)

- The whole transcript in the graph: each session's Claude Code transcript is
  read as it grows and written as statements: Message (role, text), Thinking,
  ToolResult, Subagent (from Task/Agent calls), Todo (the latest TodoWrite
  list), Usage per turn (tokens and a list-price cost estimate), File (read /
  edited, part of its Repository), Command (ran), URL (fetched), Commit
  (committed / pushed) and PullRequest (opened), read off `git commit`,
  `git push` and `gh pr create` output. ToolCall gains its input, output,
  status and Bash exit code. Existing kinds are unchanged.
- Long text (over 1024 bytes) is kept beside the graph by its SHA-256
  (`blobs/HEX`, `*_ref` statements) and served at `GET /blobs/HEX` behind the
  graph's bearer token.
- `partial` watch events: the assistant text the screen shows while a turn
  runs, at most every 100 ms.
- `interrupt` (op and verb): Esc; the turn ends as `interrupted`.
- A prompt sent while a turn runs is queued and typed when the input box is
  back (`{"queued":N}`, a Pending in the graph); `input` op and
  `send --attach PATH` add files as `@PATH` mentions.
- `vpilot graph messages ID`.
- Fixed: a VM session started from HOST_REPO cloned vagent's default
  repository. HOST_REPO now always goes to vagent as `--host-repo`, and
  without `--repo` the guest clones its origin remote (in https form).

## 0.4.0 (2026-12-27)

- The daemon's graph: every session's facts as statements in an
  id_effect_graph file store (`--graph DIR`, default
  `~/.local/state/vpilot/graph`; `off`), in the space `vpilot.HOST/sessions`:
  Host, Slot, Repository, Branch, Session, Turn, ToolCall, PermissionRequest;
  open edges (`runs_on`, `runs_in`, `working_on`, `waits_for`) retracted when
  they stop holding; statement properties `via` and `answered`. What a killed
  daemon left open is closed at the next start.
- The Graph RPC service over WebSocket on `--graph-listen` (default
  `127.0.0.1:7817`) for Atlas: bearer token new at every start in
  `--graph-token` (default `$XDG_RUNTIME_DIR/vpilot/graph.token`, 0600); its
  bearer is `atlas.HOST`, reading this host's sessions. NixOS options
  `graph`, `graphListen`, `graphToken`.
- `session_started` facts carry `repo`, `branch` and `slot`.
- The external CLAUDE.md imports dialog (a project under a CLAUDE.md that
  imports files outside it) is declined at start-up, like new MCP servers;
  before, the session waited in its start-up dialog. The multi-select MCP
  dialog is confirmed with none enabled after Esc clears it, and a start-up
  dialog's keys are typed again (a second apart, at most eight times) while
  the dialog they answer is still up: keys typed while it was drawing were lost.
- The graph's Session has `id` (vpilot's session id); a PermissionRequest has
  a `session` edge to its Session.
- id_effect comes from git (the rev with id_effect_graph's remote surface);
  the crates.io crate is built without the graph (`bin/crates-io`).

## 0.3.0 (2026-12-27)

- A turn that an API error ends is back to `idle`: the `StopFailure` hook
  (now installed) or a new `API Error: …` line above the input box gives one
  `error` event (`message`) and a `turn_failed` fact. Before, the session
  stayed `running`.
- `answer` works on the MCP-approval dialog (allow Enter, deny Esc);
  `vpilot reject-mcp ID` is `answer ID deny`.
- `vpilot keys`: `space` and `backspace` named; a backslash escape such as
  `'\e'` is refused instead of typed as text.

## 0.2.0 (2026-12-27)

- The VM backend: `start --slot N --branch B [--base REF] [--repo URL]
  [--export]` (API: `slot`, `base`, `repo`, `export`; `vm` is the default
  backend with a slot) runs the session in vagent's microVM N through
  `vagent run --tty`. Hooks relay through `/work/.vpilot/hooks.jsonl` on the
  guest's share; transcripts are read from the share. Everything on the share
  is untrusted: no link followed, regular files only, bounded lines.
- `vpilot daemon --vagent PROG`; the NixOS module's `vagent` option.
- `list` shows each session's `branch` and `slot`.
- The `Backend` capability gains `hooks` (a relayed backend's events), and
  `transcript` takes the launch.

## 0.1.0 (2026-12-27)

- `vpilot daemon`: starts the real interactive `claude` in PTYs it owns, gets
  past the workspace-trust and MCP-approval dialogs, types prompts and
  permission answers, reads hook events (`vpilot hook`) and the session
  transcript, and serves many sessions on a Unix socket
  (`$XDG_RUNTIME_DIR/vpilot/api.sock`, newline-delimited JSON).
- Client subcommands: `ls`, `start`, `send`, `answer`, `keys`, `screen`,
  `watch`, `stop`.
- Adds nothing to a session: one `--settings` file with hooks only, a hook
  that never writes to stdout, Claude Code's session markers scrubbed from the
  environment.
- Capabilities: `Backend` (host PTY now; a vagent VM backend later) and
  `FactSink` (none, or JSONL with `--facts`; a graph store later).
- The flake has `packages.<system>.default`, `overlays.default`
  (`pkgs.id_vpilot`), `nixosModules.default` (`services.id_vpilot`, a systemd
  user service) and `checks` (the package with its tests, a NixOS VM test).
