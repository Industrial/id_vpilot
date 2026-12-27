# id_vpilot

Drive the real interactive Claude Code from somewhere else. `vpilot daemon`
starts `claude` in a terminal it owns, types into it on your behalf, and reads
what happens from Claude Code's own structured channels:

- **input** goes through the PTY, as keys: the session is exactly a terminal
  session, the TUI you would get by typing `claude` yourself;
- **events** come from Claude Code's hooks (SessionStart, UserPromptSubmit,
  PreToolUse, PostToolUse, PermissionRequest, Notification, Stop, SessionEnd),
  which run `vpilot hook` and hand each event to the daemon;
- **output** is read from the session's transcript (`~/.claude/projects/…/<session>.jsonl`),
  never scraped off the screen. A vt100 screen model is kept only to get past
  the start-up dialogs (workspace trust, a project's MCP servers), to answer
  permission prompts with the right keys, and to show you the terminal.

Many sessions at once, all on one local Unix socket, with a small CLI client.

Written in [Voltaic](https://github.com/Industrial/voltaic) on
[id_effect](https://github.com/Industrial/id_effect): the core (`screen`,
`event`, `fsm`, `launch`, `api`, `fact`) is pure and tested against screens,
hook events and transcripts recorded from Claude Code 2.1.330; every session
is one acquire/use/release; whole sessions are tested against a scripted
terminal. No test starts claude.

## What vpilot adds to a session: nothing

vpilot adds no model calls, no MCP servers, no tools and no system-prompt text.
The command line is yours (`claude` and the arguments you pass after `--`)
plus one `--settings FILE`; that file holds hooks and nothing else; every hook
runs `vpilot hook`, which never writes to stdout (a hook's stdout can become
context). The environment is the daemon's, minus Claude Code's session
markers (`CLAUDECODE`, `CLAUDE_CODE_*`, …): inherited, they change the child's
behaviour (a child session does not save its transcript). Your own settings,
hooks, MCP servers and login apply as they always do.

At start-up vpilot accepts the workspace-trust dialog (you named the
directory), rejects a project's new MCP servers (it enables none) and declines
external CLAUDE.md imports (it adds no context). Any
other dialog waits for you: `vpilot screen` shows it, `vpilot keys` answers it.
Should the MCP dialog stay up (state `dialog:mcp`), `vpilot answer ID allow`
takes the servers (Enter) and `vpilot reject-mcp ID` (or `answer ID deny`)
rejects them all (Esc).

A turn that an API error ends (a rate limit, a refused credential, …) gets no
`Stop` hook: Claude Code fires `StopFailure` and shows `API Error: …` above the
input box. Either one puts the session back to `idle` with one `error` event
carrying the message, and a `turn_failed` fact.

## Use

```sh
vpilot daemon &                                    # or the NixOS user service, below
vpilot start ~/src/thing -- --model haiku          # → {"id":"v1798…-1",…}
vpilot ls                                          # ID  STATE  BACKEND  DIR
vpilot send v1798…-1 "reply with OK"
vpilot watch v1798…-1                              # events as JSON lines, until the session ends
vpilot answer v1798…-1 allow                       # or deny, when a permission prompt is up
vpilot screen v1798…-1                             # the terminal as it is
vpilot reject-mcp v1798…-1                         # the MCP dialog: Esc (answer … allow takes the servers)
vpilot keys v1798…-1 down enter                    # raw keys, for a dialog vpilot leaves to you
vpilot stop v1798…-1                               # /exit, then hang up after 10 s
```

`start DIR --branch B` runs the session in a new git worktree of `DIR` on
branch `B` (made from HEAD if it does not exist), under
`$XDG_STATE_HOME/vpilot/worktrees/`. The worktree stays when the session ends.

`start --slot N --branch B [--base REF] [--repo URL] [--export] [HOST_REPO]` runs
the session in [vagent](https://github.com/Industrial/id_vagent)'s microVM `N`,
on a new branch `B` of the guest's clone (`--export HOST_REPO`: vagent pushes
it from that host repository when the session ends). See *The VM backend*.

States: `starting` → `dialog:trust` / `dialog:mcp` → `idle` ⇄ `running` →
`awaiting-permission` → (`running` on allow, `idle` on deny) … → `stopped`.

## API

Newline-delimited JSON on a Unix socket, `$XDG_RUNTIME_DIR/vpilot/api.sock`
(0600 in a 0700 directory). One request line per connection; one response
line back, or, for `watch`, one line per event until the session ends.

| Request | Response |
|---|---|
| `{"op":"list"}` | `{"ok":true,"sessions":[{"id","dir","backend","branch","slot","state","claude_session","transcript","permission"}]}` |
| `{"op":"start","dir":D,"branch":B?,"backend":"host"?,"args":[…]?}` | `{"id","dir","backend"}` |
| `{"op":"start","slot":N,"branch":B,"backend":"vm"?,"base":REF?,"repo":URL?,"export":false?,"dir":HOST_REPO?,"args":[…]?}` | `{"id","dir","backend"}` (`vm` is the default when `slot` is given; `export` needs `dir`) |
| `{"op":"send","id":I,"text":T}` | `{"ok":true,"id"}` (refused unless `idle` or `running`) |
| `{"op":"answer","id":I,"allow":true\|false}` | `{"ok":true,"id","allow"}`: a permission prompt, or the MCP dialog (allow Enter, deny Esc); refused with neither up |
| `{"op":"keys","id":I,"keys":K}` | `{"ok":true,"id"}`: `K` is written as it is (the CLI turns the names below into bytes) |
| `{"op":"screen","id":I}` | `{"ok":true,"id","screen":TEXT}` |
| `{"op":"watch","id":I,"screen":false?}` | a stream of events (the history first) |
| `{"op":"stop","id":I}` | `{"ok":true,"id","stopped":true}` |

A refusal is `{"ok":false,"error":E}`. Events (`watch`) all carry
`session` and `at_ms`:

| `event` | fields |
|---|---|
| `state` | `state` |
| `hook` | `hook` (the hook event's name), `detail` (prompt, tool and what it asks, last message, …) |
| `reply` | `text`: the assistant's text, from the transcript |
| `error` | `message`: the API error that ended a turn (the state goes back to `idle`) |
| `screen` | `text`: the terminal's text (with `"screen":true` only; at most every 250 ms) |
| `end` | `reason` |

`vpilot keys ID KEY...` takes key names: `enter`, `esc`, `up`, `down`, `tab`,
`space`, `backspace`; any other word is typed as text. A backslash escape
(`'\e'`, `'\x1b'`, `'\n'`) is refused rather than typed as two characters.

With socat: `echo '{"op":"list"}' | socat - UNIX-CONNECT:$XDG_RUNTIME_DIR/vpilot/api.sock`.

## Backends and facts

A backend is a capability (`src/backend.vlt`): `spawn` gives a terminal (read,
write, hang up), `prepare` writes the hooks that reach the daemon, and
`transcript` reads the session's JSONL; `hooks` reads hook events a backend
relays through a file. `host` runs claude in a PTY here; `vm` runs it in a
microVM.

### The VM backend

`vpilot daemon --vagent PROG` (default `vagent` on PATH) and `start --slot N
--branch B`. The daemon runs, in its PTY,

```sh
vagent run --slot N --branch B [--base REF] [--repo URL] --tty \
  --command "cd /work/repo && exec claude ARGS --settings '{\"hooks\":…}'" \
  --info $XDG_RUNTIME_DIR/vpilot/sessions/ID/info.json [--export --host-repo DIR]
```

With `--tty` vagent's stdio is the guest's terminal, so the session is the
real TUI again; vagent tears the VM down however it ends (stop interrupts it
and gives it 90 s). The settings travel on the command line (`--settings`
takes JSON), so nothing is copied into the guest for them.

The guest has no vpilot and no socket to the host, so each hook appends its
event as one line to `/work/.vpilot/hooks.jsonl` (POSIX sh, jq, `flock` when
there; nothing on stdout; exit 0), and the daemon reads that file on the
slot's share (`work` in vagent's `--info`) every 100 ms. Transcript paths in
hook events are guest paths; only `/work/home/.claude/…` maps, to the share.
The share is the guest's, so it is untrusted: files are opened from the share's
root one component at a time with `O_NOFOLLOW` (no link is followed), only
regular files are read (`O_NONBLOCK`, so a FIFO cannot hang the daemon), in
bounded chunks, and hook lines over 1 MiB (transcript lines over 16 MiB) are
dropped. The agent can write that file too: a relayed event is a claim by the
guest, not proof.

The guest's model access is the slot's business (vagent's per-session bearer
and the host's gateway); vpilot passes no credential.

`--facts FILE` appends session facts as JSON lines: `session_started`
(`dir`, `backend`, `repo`, `branch`, `slot`), `turn_started`, `turn_ended`,
`turn_failed` (`error`), `tool_call`, `permission_requested`,
`permission_answered`, `session_ended`, each with `session` and `at_ms`. The
sink is a capability (`FactSink` in `src/fact.vlt`); the graph below is
another, and both can be on.

## The graph (for Atlas)

The daemon keeps every session's facts as a temporal statement graph
([id_effect_graph](https://github.com/Industrial/id_effect/tree/main/crates/id_effect_graph)),
in `--graph DIR` (default `$XDG_STATE_HOME/vpilot/graph`, i.e.
`~/.local/state/vpilot/graph/`, 0700; `--graph off`: none), and serves it to
one reader.

| | |
|---|---|
| endpoint | `ws://127.0.0.1:7817/rpc/ws` (`--graph-listen ADDR`; `off`: not served). Loopback by default; the Graph RPC service, version 1 (`transact`, `query`, `watch`), over one WebSocket |
| auth | `Authorization: Bearer TOKEN` on the upgrade request; anything else gets HTTP 401 |
| token | a new one at every daemon start: 32 random bytes as 64 hex characters, in `$XDG_RUNTIME_DIR/vpilot/graph.token` (`--graph-token FILE`), mode 0600 in the 0700 runtime directory; removed when the daemon stops. Read it again after a restart |
| principal | the token's bearer is `atlas.HOST` (HOST: the host name). It reads this host's space `vpilot.HOST/sessions` and every schema space, and writes only its own spaces (`atlas.HOST/*`); it declares no schema |
| writer | the daemon writes as `vpilot.HOST` into `vpilot.HOST/sessions`. Graph names allow letters, digits, `.`, `_` and `-`, so `.` stands where `@` would |

A client (Rust):

```rust
let mut req = "ws://127.0.0.1:7817/rpc/ws".into_client_request()?;
req.headers_mut().insert("authorization", format!("Bearer {token}").parse()?);
let graph = GraphClient::new(WsClient::connect_with(req, &WsClientConfig::default()).await?);
// graph.query(q), graph.watch(q, after_cursor): resume with the last Change's cursor
```

The schema (declared by the daemon at start; every statement is valid from
its fact's `at_ms`; an edge that stops holding is retracted, which closes its
valid interval, so `AsOf::valid_at(t)` answers "what was true at t"):

| Kind | Statements |
|---|---|
| `Host` | `name` (str) |
| `Slot` | `number` (int), `part_of` → Host |
| `Repository` | `path` (str: the directory a session was started from, or the guest's clone URL), `part_of` → Host |
| `Branch` | `name` (str), `part_of` → Repository |
| `Session` | `id` (str: vpilot's session id, as in `vpilot ls`), `dir`, `backend` (str); `runs_on` → Host (open while the session lives; property `via`: the backend); `runs_in` → Slot (VM sessions, open while it lives); `on_branch` → Branch; `working_on` → Turn (open while the turn runs); `waits_for` → PermissionRequest (open until answered; property `answered`: bool); `ended` (str: the reason; `daemon_stopped` for a session a killed daemon left) |
| `Turn` | `part_of` → Session, `prompt`, `reply` or `error` (str), `outcome` (`ended`, `failed`, `interrupted`) |
| `ToolCall` | `part_of` → Turn (or Session), `tool`, `tool_use_id` (str) |
| `PermissionRequest` | `session` → Session, `part_of` → Turn (or Session), `tool`, `what` (str), `allowed` (bool) |

Sessions now:

```rust
Query::find([v("id"), v("dir")])
  .when(kind(v("s"), "Session"))
  .when(edge(v("s"), "id", v("id")))
  .when(edge(v("s"), "runs_on", v("_host")))
  .when(edge(v("s"), "dir", v("dir")))
```

The graph needs id_effect_graph from git (its remote surface is not on
crates.io yet): the flake's package has it; the crates.io crate is built
without it (`bin/crates-io`), and there `--graph` does nothing.

## NixOS

```nix
{
  inputs.id_vpilot = {
    url = "github:Industrial/id_vpilot/v0.4.0";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  # in a host's configuration:
  imports = [inputs.id_vpilot.nixosModules.default];
  services.id_vpilot = {
    enable = true;
    autoStart = true;                          # with every user session
    claude = "${pkgs.claude-code}/bin/claude"; # default: "claude" on the service's PATH
    # facts = "%h/.local/state/vpilot/facts.jsonl";
    # graph = "%h/.local/state/vpilot/graph";   # the default; graphListen = "127.0.0.1:7817"
  };
}
```

That is a systemd *user* service, `vpilot.service`; without `autoStart`,
`systemctl --user start vpilot`. Options: `package`, `claude`, `vagent`, `socket`,
`hookSocket`, `facts`, `graph` (null: no graph), `graphListen` (null: not served),
`graphToken`, `path`, `autoStart`. Also `packages.<system>.default`
and `overlays.default` (`pkgs.id_vpilot`).

## Cargo

```sh
cargo install id_vpilot
```

The crates.io crate has no graph (its id_effect_graph dependency is git-only for
now); `cargo install --git https://github.com/Industrial/id_vpilot --tag v0.4.0`
or the flake has it.

## Development

[devenv](https://devenv.sh): `devenv shell`, then `check` (fmt, clippy, tests,
packaging) and `check-nix` (the flake's checks, including the NixOS VM test).
`devenv test` runs both, as CI does. See [AGENTS.md](AGENTS.md).

## License

MIT
