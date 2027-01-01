# id_vpilot

Drive the real interactive Claude Code from somewhere else. `vpilot daemon`
starts `claude` in a terminal it owns, types into it on your behalf, and reads
what happens from Claude Code's own structured channels:

- **input** goes through the PTY, as keys: the session is exactly a terminal
  session, the TUI you would get by typing `claude` yourself;
- **events** come from Claude Code's hooks (SessionStart, UserPromptSubmit,
  PreToolUse, PostToolUse, PermissionRequest, Notification, MessageDisplay,
  Stop, StopFailure, SessionEnd),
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

These answers are vpilot's own, on purpose, within a second of the dialog
showing: a session started in a repository with a `.mcp.json` (as a VM
session's clone often is) has its MCP dialog rejected by vpilot without
anyone running `vpilot answer`. Each answer is a `dialog_answered` fact
(`dialog`: trust, mcp, imports; `answer`: accepted, rejected, declined;
`by`: `policy`, or `operator` for `vpilot answer` / `reject-mcp`) and a
`dialog` statement on the session in the graph (`mcp: rejected by policy`),
listed by `vpilot graph sessions` as `dialogs` (0.8.4).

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
vpilot answer v1798…-1 allow                       # or always, or deny, when a permission prompt is up
vpilot answer v1798…-1 deny use probe2.txt instead # no, and Claude is told why (the turn goes on)
vpilot screen v1798…-1                             # the terminal as it is
vpilot reject-mcp v1798…-1                         # the MCP dialog: Esc (answer … allow takes the servers)
vpilot keys v1798…-1 down enter                    # raw keys, for a dialog vpilot leaves to you
vpilot stop v1798…-1                               # /exit, then hang up after 10 s
vpilot --version                                   # vpilot 0.8.4 (GIT REV), the rev where the build knew it
vpilot turns v1798…-1                              # its turns: {"turn": prompt uuid, "prompt"}, oldest first
vpilot fork v1798…-1 TURN                          # a new session with the conversation up to and including TURN
vpilot edit v1798…-1 TURN say CHERRY instead       # a new session up to the turn before TURN, the new prompt typed
vpilot retry v1798…-1 TURN                         # the same, TURN's own prompt typed again
vpilot resume v1798…-1                             # an ended session's Claude Code session, again
```

`start DIR --branch B` runs the session in a new git worktree of `DIR` on
branch `B` (made from HEAD if it does not exist), under
`$XDG_STATE_HOME/vpilot/worktrees/`. The worktree stays when the session ends.

`start --slot N --branch B [--base REF] [--repo URL] [--export] [HOST_REPO]` runs
the session in [vagent](https://github.com/Industrial/id_vagent)'s microVM `N`,
on a new branch `B` of the guest's clone. `HOST_REPO` goes to vagent as
`--host-repo`, and without `--repo` the guest clones its `origin` remote (an
ssh URL in its https form); `--export`: vagent pushes the branch from that host
repository when the session ends. A `HOST_REPO` with no origin the guest can
clone (https, or ssh in its https form) and no `--repo` is refused (0.8.4,
#52): vagent would otherwise clone its own default repository. See *The VM backend*.

States: `starting` → `dialog:trust` / `dialog:mcp` → `idle` ⇄ `running` →
`awaiting-permission` → (`running` on allow, `idle` on deny; `idle` on allow too when a background
subagent asked while the session was idle) … → `stopped`.

### best-of: N tries of one task

```sh
vpilot best-of ~/src/thing --n 2 --gate 'cargo test' --mode acceptEdits -- fix the failing test
# run bo-1798…  base 3f2a…  gate cargo test
# SESSION        GATE  DIFF  TOKENS  SECS  BRANCH
# v1798…-1       pass  14    5210    48    best-of/bo-1798…-1
# v1798…-2       pass  6     4980    51    best-of/bo-1798…-2   *
# winner v1798…-2 in …/worktrees/v1798…-2 on best-of/bo-1798…-2 (still running); 1 losing worktree(s) kept: …
vpilot best-of --clean                             # removed 1 worktree(s) of 1 run(s)
```

`best-of DIR --n N --gate CMD [--branch-prefix P] [--timeout SECS] [--mode M] -- PROMPT`
starts N host sessions (N from 1 to 8; each real session costs 1.5–2 GB), each
in a new worktree of `DIR` on branch `P-I` (default `best-of/RUN-I`), types the
same prompt into each, and waits for each turn to end (`--timeout`, default
1800 s). It then runs the gate, `sh -c CMD`, in each worktree whose turn ended,
one at a time (its output in `STATE_DIR/best-of/RUN/I.gate.log`), and picks the
winner: of the passing candidates, the smallest diff against `DIR`'s HEAD
(changed, added and untracked lines), ties to the fewest tokens (input, output
and cache writes from the transcript), then the first. `--mode M` starts claude
with `--permission-mode M`, so a candidate is not left at a permission prompt.

The winner keeps running; the losers are stopped and their worktrees kept until
`best-of --clean` removes them (and their branches). No passing candidate fails
the command after its table. The graph says the run as a `BestOf` (its task and
gate), each candidate's `tried_in`, `gate_passed` and `diff_lines`, and the
winner as the run's `picked`, so vatlas shows them (API: `{"op":"tried",…}`).
VM candidates (`--slot`) are not supported yet (#65).

### run: one task, headless

```sh
vpilot run ~/src/thing --brief-file task.md --timeout 5100 -- --permission-mode dontAsk --settings settings.json
# The build passed.                               (its last message; exit 0)
```

`run DIR (--brief TEXT | --brief-file F) [--timeout SECS] [--settle SECS] [--branch B] [--backend host] [-- CLAUDE_ARGS...]`
is `claude -p` as an ordinary vpilot session, for scripts and equilibrium's agent
command. It starts a host session in `DIR` (as `start`, `--branch` too), labels it
`run`, types the brief once the input box is there, and waits for its turn, and for
any turn the session starts by itself within `--settle` seconds (default 10) of
going idle (a background task's result). Then it prints the last assistant message
and exits 0. Nobody is there to allow a tool, so a permission prompt is answered no,
with that as the reason: give claude the permissions it needs (`--settings`,
`--permission-mode`). Past `--timeout` it prints what it has and exits 124; a failed
turn, a session that ended or never got to its input box, or a start the daemon
refused exit 1 with the reason on stderr; SIGTERM 143, SIGINT 130. However it
ends, the session is stopped, and it stays in the graph (`label`: `run`). A
SIGKILL leaves the session running, so keep `--timeout` under a caller's own limit.

An operator's `--settings` (a file or inline JSON) is merged into the session's
settings file, with vpilot's hooks added to the operator's. Claude Code reads only
the last `--settings` it is given.
## Added directories

```sh
vpilot add-dir v1 ~/src/other      # {"ok":true,"id":"v1","dir":"/home/op/src/other","path":"/home/op/src/other"}
```

`add-dir ID PATH` gives a running session another directory, with Claude
Code's own `/add-dir`. `PATH` is always a directory of the daemon's host (`~`
is the daemon's home). What is typed into the session is the path the
*session* has it at:

- a host session: the directory itself (its real path, links resolved);
- a VM session: a clone of the directory's repository on the guest's share,
  `/work/dirs/NAME` (`NAME` the directory's name; `NAME-2`, … when taken), on
  the session's branch, its `origin` the https form of the host repository's.
  It is a copy, as `/work/repo` is: changes come back by push; the host's
  directory is never mounted. vagent runs no command in a guest that is up,
  so the daemon makes the clone: beside the share (where the guest cannot
  reach), then moved onto it whole, without following or replacing anything
  the guest put there. A directory that is no repository with an https or
  ssh `origin` is refused, and nothing is typed.

Claude Code (2.1.330) asks about a directory it can add ("Add directory to
workspace"); vpilot takes "Yes, for this session" (a `dialog_answered` fact,
`add-dir`). No hook fires for a local command, so the transcript is what
confirms it: vpilot reads it until Claude Code's line about the directory is
there (`Added PATH as a working directory …`, or why not: `Path PATH was not
found.`). Only then is the directory the session's:

- `list` gives each session `added_dirs` (`[{"dir": the host's, "path": the
  session's}]`) and `dir_refused` (`{"at_ms","dir","reason"}`, the last add
  Claude Code refused, in its words; null after the next `add-dir`);
- the facts `dirs_added` (`dirs`: all of them) and `dir_refused` (`dir`,
  `reason`), and on the graph's `Session` `added_dirs` (one line a directory,
  `HOST_DIR<tab>PATH`) and `dir_refused` (`AT_MS<tab>HOST_DIR<tab>REASON`),
  both in `vpilot graph sessions`.

A directory asked for while a turn runs is queued like a prompt; one asked
for again while it is being added is refused; one never answered within two
minutes is refused, saying so.
## API

Newline-delimited JSON on a Unix socket, `$XDG_RUNTIME_DIR/vpilot/api.sock`
(0600 in a 0700 directory). One request line per connection; one response
line back, or, for `watch`, one line per event until the session ends.

| Request | Response |
|---|---|
| `{"op":"list"}` | `{"ok":true,"sessions":[{"id","dir","backend","branch","slot","state","claude_session","transcript","permission"}]}` (`permission`: `{"tool","what","options","always_rule"}` while a prompt is up, `options` its labels as drawn, `always_rule` the rule its always option offers (`cargo test *`; null when it names none)) |
| `{"op":"start","dir":D,"branch":B?,"backend":"host"?,"args":[…]?}` | `{"id","dir","backend"}` |
| `{"op":"start","slot":N,"branch":B,"backend":"vm"?,"base":REF?,"repo":URL?,"export":false?,"dir":HOST_REPO?,"args":[…]?}` | `{"id","dir","backend"}` (`vm` is the default when `slot` is given; `export` needs `dir`) |
| `{"op":"send","id":I,"text":T}` | `{"ok":true,"id"}` when `idle`; `{"ok":true,"id","queued":N}` while a turn runs or waits for a permission: held, and typed when the input box is back (a `Pending` in the graph); refused otherwise |
| `{"op":"input","id":I,"text":T,"attachments":[PATH…]?}` | as `send`, each path added as an `@PATH` mention (Claude Code attaches files and images that way) |
| `{"op":"tried","id":I,"run":R,"task":T?,"gate":G?,"passed":B?,"diff":N?,"picked":B?}` | a best-of verdict on a running session, for the graph (`best-of` sends it) |
| `{"op":"label","id":I,"label":L}` | `{"ok":true,"id","label"}`: a word for a running session, kept in the graph (the Session's `label`; `run` sends `run`) |
| `{"op":"add-dir","id":I,"path":P}` | `{"ok":true,"id","dir","path"}`: `P` is a directory of the daemon's host (`dir`: it, absolute), `path` where the session has it; `"queued":N` while a turn runs, `"added":true` when the session has it already; see *Added directories* (0.12) |
| `{"op":"interrupt","id":I}` | `{"ok":true,"id"}`: Esc; the turn ends as `interrupted` (refused with no turn running) |
| `{"op":"answer","id":I,"allow":true\|false,"always":true?,"reason":R?}` | `{"ok":true,"id","allow","always"?,"reason"?}`: a permission prompt, or the MCP dialog (allow Enter, deny Esc); refused with neither up. On a permission prompt, `always` takes its "Yes, and always allow …" / "Yes, and don't ask again …" option (straight or curly apostrophe, with or without `for:`) and `reason` (with `allow:false`) its "No", amended (Tab) with the reason: Claude gets it as the tool's result and the turn goes on. The keys are read off the prompt as drawn (`vpilot ls` lists its `options`); refused when it has no such option |
| `{"op":"keys","id":I,"keys":K}` | `{"ok":true,"id"}`: `K` is written as it is (the CLI turns the names below into bytes) |
| `{"op":"screen","id":I}` | `{"ok":true,"id","screen":TEXT}` |
| `{"op":"watch","id":I,"screen":false?}` | a stream of events (the history first) |
| `{"op":"stop","id":I}` | `{"ok":true,"id","stopped":true}` (a running turn or a pending prompt is interrupted first, Esc: the prompt is never answered by the stop; 0.8.3) |
| `{"op":"turns","id":I}` | `{"ok":true,"id","turns":[{"turn","prompt"}]}`: a session's turns (running or ended), oldest first, `turn` the prompt's transcript uuid (0.7) |
| `{"op":"fork","id":I,"turn":T?,"slot":N?,"branch":B?}` | `{"ok":true,"id","from","how","at","redoes"}`: a new session (`id`) with session `I`'s conversation, all of it or up to and including turn `T` (0.7); a VM session's in slot `N` on branch `B` (0.7.1; both chosen when absent); see *Branches* |
| `{"op":"retry","id":I,"turn":T}`, `{"op":"edit","id":I,"turn":T,"text":X}` | as `fork`, up to the turn before `T`; `T`'s prompt (retry) or `X` (edit) is queued and typed once the new session is idle |
| `{"op":"resume","id":I}` | as `fork`, but the same Claude Code session goes on (`claude --resume`, no fork); refused while `I` still runs |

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
| `partial` | `text` (the assistant message so far), `message_id`, `final`, `source` (`hook` or `screen`): see the graph section |

The daemon says on stderr (the journal, for the user service) when a session
starts, ends and is removed from `ls`, and which sessions it stops when it
ends itself: a session gone from `ls` is explained there (0.8.4). A restart
of the daemon (a deploy restarting `vpilot.service`) ends every session.
A client whose output is closed early (`vpilot watch ID | head`) exits 0, quietly.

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
  --info $XDG_RUNTIME_DIR/vpilot/sessions/ID/info.json [--host-repo DIR] [--export]
```

With `--tty` vagent's stdio is the guest's terminal, so the session is the
real TUI again; vagent tears the VM down however it ends (stop interrupts it
and gives it 90 s). The settings travel on the command line (`--settings`
takes JSON), so nothing is copied into the guest for them.

The guest has no vpilot and no socket to the host, so each hook appends its
event as one line to `/work/.vpilot/hooks-ID.jsonl`, ID the vpilot session's id (POSIX sh, jq, `flock` when
there; nothing on stdout; exit 0), and the daemon reads that file on the
slot's share (`work` in vagent's `--info`) every 100 ms. Transcript paths in
hook events are guest paths; only `/work/home/.claude/…` maps, to the share.
The file is the session's own (0.8.4, #33): a session reads nothing the
slot's previous session left on the share (its hooks, and so its transcript),
also when vagent fails before the share is reset.
The guest's Claude Code writes its transcript 0600; the relay makes it (and
its subagents' transcripts beside it) group-readable (`chmod g+r`, at every hook) so the daemon, a member of the
share's group, can read it. A transcript the daemon cannot read is said
once per session on stderr.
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
`permission_answered` (`allow`, `always`, `reason`), `permission_offered` (`always_rule`: the rule the pending prompt's always option offers, as drawn; 0.8.1), `session_ended`, `turn_interrupted`, and from the
transcript `mode_set` (`mode`), `model_set` (`model`, `effort`), `said` (`role`, `text`), `thought`, `tool_used` (`input`),
`tool_output` (`status`, `output`, `exit`), `spawned`, `todos`, `usage`,
`committed`, `pushed`, `opened`, `prompted` (`prompt_uuid`: a prompt line's transcript uuid); `dialog_answered` (`dialog`, `answer`, `by`; 0.8.4); `forked` (`from`, `at`, `how`, `turn`: a branch's origin, see *Branches*); `queued` / `dequeued`; and, about the host and no session, `host_sampled` (`props`, `gone`; see *The host's figures*); each with `session` and
`at_ms` (a transcript fact's is its line's own time). The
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
| `Host` | `name` (str); its figures `sys.*` (str, one open each; see *The host's figures*) |
| `Slot` | `number` (int), `part_of` → Host |
| `Repository` | `path` (str: the directory a session was started from, or the guest's clone URL), `part_of` → Host |
| `Branch` | `name` (str), `part_of` → Repository |
| `Session` | `id` (str: vpilot's session id), `uid` (str: `HOST/ID`, as in `vpilot ls`, unique across hosts; 0.8), `part_of` → Host (for good; 0.8), `dir`, `backend` (str); from the transcript (0.6): `permission_mode` (`default`, `acceptEdits`, `plan`, `auto`, …), `model`, `effort` (str; one open value each, replaced when it changes); `runs_on` → Host (open while the session lives; property `via`: the backend); `runs_in` → Slot (VM sessions, open while it lives); `on_branch` → Branch; `working_on` → Turn (open while the turn runs); `waits_for` → PermissionRequest (open until answered or given up: the turn or the session over; property `answered`: bool); `forked_from` → Turn (the last turn it keeps), or → Session (a branch with no turn of it kept, or of a session older than 0.7); `resumed_from` → Session (0.7: see *Branches*); `dialog` (str, one per start-up dialog answered: `mcp: rejected by policy`; 0.8.4); `label` (str: a word a client gave it, `run` for `vpilot run`'s; one value, replaced; 0.13); `ended` (str: the reason; `daemon_stopped` for a session a killed daemon left) |
| `Turn` | `part_of` → Session, `prompt`, `reply` or `error` (str), `outcome` (`ended`, `failed`, `interrupted`); `prompt_uuid` (str: its prompt line's transcript uuid, 0.7); `edits` / `retries` → Turn (a branch's first turn: the turn it redoes, 0.7) |
| `ToolCall` | `part_of` → Turn (or Session), `tool`, `tool_use_id` (str); from the transcript: `input` or `input_ref` (its JSON), `output` or `output_ref`, `status` (`ok`, `error`, `interrupted`), `exit` (int, Bash); `read` / `edited` → File, `ran` → Command, `fetched` → URL, `spawned` → Subagent |
| `PermissionRequest` | `session` → Session, `part_of` → Turn (or Session), `tool`, `what` (str), `allowed` (bool), `always` (bool, true: the "always allow" option; 0.6), `reason` (str: what a no with a reason told Claude; 0.6), `always_rule` (str: the rule the prompt's always option offers, exactly as Claude Code draws it, e.g. `cargo test *` from "Yes, and don’t ask again for: cargo test *": the label for an always button; said while the request is pending, once the option is drawn; absent when the option names none; 0.8.1), `status` (str: `abandoned`, given up unanswered: its turn interrupted or over, a new request, or the session ended; 0.8.3) |

From the transcript (0.5): the daemon reads each session's Claude Code
transcript (the path the SessionStart hook names; a VM session's from the
guest's share) as it grows, at every tool call's end, at Stop and at the
end, and writes the whole conversation in:

| Kind | Statements |
|---|---|
| `Message` | `part_of` → Turn, `role` (`user`, `assistant`), `text` or `text_ref`, `at` |
| `Thinking` | `part_of` → Turn, `duration_ms` (since the line before it), `text` or `text_ref` (often absent: Claude Code keeps a signature only), `at` |
| `ToolResult` | `result_of` → ToolCall, `status`, `text` or `text_ref`, `at` |
| `Subagent` | `part_of` → Turn, `description`, `agent_type`, `text` or `text_ref` (its prompt), `agent_id`; `spawned` from its Task/Agent ToolCall. Its own transcript (0.6) is read like the session's: its `Message`, `Thinking`, `ToolCall` (with their `ToolResult`s, `File`s, `Command`s, …) and `Usage` are `part_of` the Subagent, not the Turn (a subagent inside a subagent is `part_of` its parent Subagent) |
| `Todo` | `part_of` → Session, `items` (the TodoWrite list, JSON), `done`, `total` (int; the latest list: each one replaces the last) |
| `Usage` | `part_of` → Turn, `model`, `input_tokens`, `output_tokens`, `cache_read_tokens`, `cache_write_tokens`, `cost_micros` (an estimate at list prices, in millionths of a dollar; absent for a model vpilot has no price for). One per turn, each model call counted once |
| `File` | `path`, `part_of` → Repository (the longest repository path it is under). `path` is the host's: a VM session's guest clone path `/work/repo/REL` is stored as `REPO/REL`, REPO its Repository's `path` (HOST_REPO, the host directory; or, started without one, the clone URL), so host and VM sessions of one repository share their File entities (0.6) |
| `Command` | `text` or `text_ref` (a Bash command; the same text is the same Command) |
| `URL` | `url` |
| `Commit` | `sha`, `subject`; `Session` `committed` / `pushed` → Commit (read off `git commit` / `git push` output) |
| `PullRequest` | `url`, `number`; `Session` `opened` → PullRequest (read off `gh pr create` output) |
| `Pending` | `part_of` → Session, `text` or `text_ref`, `status` (`sent`; `unsent`: the session ended first, 0.8.3); `Session` `queued` → Pending, open until it is sent or the session ends |
| `BestOf` | `name` (the run), `task` or `task_ref` (the prompt), `gate` (the command), `picked` → Session (the winner); `Session` `tried_in` → BestOf, `gate_passed`, `diff_lines` |

`at` is milliseconds since the epoch, the transcript line's own time (and
the statements' valid time). `File`, `Command`, `URL`, `Commit` and
`PullRequest` are the host's: every session that touches one links to the
same entity. A message the transcript writes after the Stop hook still
lands in its turn.

A subagent's transcript is `<session>/subagents/agent-<agentId>.jsonl`, found
from the first hook its tool calls fire (their input names the agent) or
from its Task/Agent result, matched to its call by its opening prompt, and
read at every tool call's end like the session's; its tool calls make no
hook `ToolCall` (the transcript says them, inside the Subagent), and a
background subagent working on does not make an idle session `running`.
Its facts carry `agent` (the call's tool_use_id) in `--facts`.

### The host's figures

From its start and every 2 seconds after, the daemon samples the host it runs
on and says what changed as a fact about no session (`host_sampled`, `session`
`""`: `props`, the figures that changed with their new values, and `gone`,
the names of those that can no longer be read). In the graph each figure is
one open statement on the `Host` (made at the first sample, before any
session), replaced when its value changes, so a watch on the Host sees every
change and `AsOf::valid_at(t)` gives the host as it was. Every value is a
string:

| Statement | |
|---|---|
| `sys.at` | the sample's time, ms since the epoch |
| `sys.cores` | logical CPUs |
| `sys.load1`, `sys.load5`, `sys.load15` | `/proc/loadavg`, two decimals |
| `sys.cpu` | busy % since the sample before (0 to 100, one decimal; busy = total − idle − iowait of `/proc/stat`) |
| `sys.mem_used`, `sys.mem_total` | bytes; used = MemTotal − MemAvailable |
| `sys.swap_used`, `sys.swap_total` | bytes |
| `sys.disk_used`, `sys.disk_total`, `sys.disk_mount` | the filesystem holding `$HOME` (statvfs), in bytes, and its mount point |
| `sys.io_read`, `sys.io_write` | bytes/second since the sample before, whole disks only (`/sys/block` less `loop*`, `ram*`, `zram*`, `dm-*`, `md*`) |
| `sys.net_rx`, `sys.net_tx` | bytes/second since the sample before, over the interfaces with `/sys/class/net/IF/device` (no `lo`, no virtual ones) |
| `sys.uptime` | seconds |

The first sample has no rates (`sys.cpu`, `sys.io_*`, `sys.net_*`). A figure
that cannot be read is left out; a counter that went back gives no rate. A
daemon that starts closes the figures the one before it left open, and says
its own.

The parsers and the sampler are the crate's `sysinfo` module (`id_vpilot::sysinfo`:
`HostProbe`, `sampler_of`, `sampled`, `props_of`), for any program that
wants its own machine's figures by the same names.
### Branches

A branch is a new session made from another one's conversation (0.7), in
the same directory and backend, with the same claude arguments:

| `how` | claude | the new Session | its first Turn |
|---|---|---|---|
| `fork` | `--resume S --fork-session`: the whole conversation, or a copy of the transcript cut after turn `T` | `forked_from` → turn `T` (no `T`: the last turn) | |
| `retry` | `--resume COPY --fork-session`, the copy cut before turn `T`; `T`'s prompt typed | `forked_from` → the turn before `T` (`T` the first turn: a fresh session, `forked_from` → the Session) | `retries` → `T` |
| `edit` | the same, the new text typed | the same | `edits` → `T` |
| `resume` | `--resume S`: the same Claude Code session goes on (an ended session only) | `resumed_from` → the Session | |

So Atlas draws a branch off the turn it forked at, and an edit or retry side
by side with the turn it redoes. Turns are named by their prompt's transcript
uuid (`Turn` `prompt_uuid`; `vpilot turns ID`); Claude Code keeps those
uuids in a fork's copy of the history, which the daemon does not read
again, so the branch's own turns are only the new ones. A branch can be of
a running session (not a resume) or of an ended one: the daemon keeps an
ended session's origin (directory, backend, arguments, Claude Code session
and transcript) in `STATE_DIR/origins/ID.json` (0600). The copy is a new
session file beside the transcript (0600), removed once the branch has its
own session. Claude Code's `--resume-session-at` would cut the
conversation itself, but it is read in `--print` mode only.

A VM session's branch (0.7.1) runs in a VM too: in the slot given as `slot`,
else the source's when it is free, else the lowest slot none of the daemon's
running sessions holds; on a new branch (`branch`, else
`SOURCE-BRANCH-HOW-MS`) of the same repository (the source's clone URL and
HOST_REPO) **from the same base as the source**, not from the source's own
branch: the guest clones from the remote, and the source's work lives in its
own guest until it is exported (to `agent/<session>` in HOST_REPO, which the
new guest does not see). So a branch has the conversation but the base's
tree; push the source's branch and start from it to carry its work. The cut
transcript (or the whole one, for a fork of all of it or a resume) is written
to `RUNTIME_DIR/branches/UUID.jsonl` (0600), handed to vagent as
`--input vpilot-branch.jsonl=…`, and copied in the guest to
`/work/home/.claude/projects/-work-repo/UUID.jsonl` before `claude --resume
UUID` starts. A branch is never exported. An ended VM session's transcript is
kept by the daemon at its end in `STATE_DIR/origins/ID.jsonl` (0600; the
slot's share is the next session's), and its branches read that.
`vpilot graph sessions` prints each session's `forked_from` (a session id),
`forked_at` (a turn) and `resumed_from`; `vpilot graph turns ID` each turn's
`turn`, `edits` and `retries`. `vpilot graph permissions ID` prints each of a session's
permission requests: `request`, `tool`, `what`, `always_rule`, `allowed`, `always`, `reason`,
`status` and `waiting` (true while the session waits for it; 0.8.3).
`vpilot graph facts ID` prints what a session's turns did: each tool call (`kind: tool`:
`call`, `tool`, `status`, `exit` for Bash), each turn's tokens (`kind: usage`: `model`, the
token counts, `cost_micros`), and the session's latest todo list (`kind: todos`: `items` as
JSON, `done`, `total`).

Text over 1024 bytes is not in the graph: it is kept beside it,
content-addressed, in `blobs/` next to the graph's directory
(`~/.local/state/vpilot/blobs/HEX`, 0600 files in a 0700 directory), and the
statement is `PRED_ref` with the SHA-256 as hex. The same bearer fetches one:

```
GET http://127.0.0.1:7817/blobs/HEX      Authorization: Bearer TOKEN
→ 200 text/plain (the text) | 404 | 401
```

Partial text is not a statement: while an assistant message streams, `watch`
sends `{"event":"partial","session":ID,"text":T,"message_id":M,"final":B,"source":S}`,
`text` the message so far. Two sources:

| Source | What | Latency |
|---|---|---|
| `hook` (0.6) | Claude Code's MessageDisplay hook: the exact text (markdown as written, no wrapping), in batches of whole lines as they complete, every text message of the turn under its own `message_id`; `final` on the last batch | each completed line, as Claude Code draws it (one hook process per batch; a VM session adds the relay's 100 ms poll). Live (haiku, 2.1.330): a line every 150 to 250 ms, the first 1.3 s before Stop |
| `screen` | the terminal: the last `● ` block above the input box that is not a tool's row, wrapped where the terminal wrapped it and markdown as drawn; only the last text block of a turn | at most every 100 ms while it changes. Live: the first partial of a 200-word reply 1.7 s before Stop |

Once a session's Claude Code has sent a MessageDisplay batch, partials come
from the hook only (its batches are not `hook` events); the screen is the fallback for a Claude Code without it.
The transcript is no source of streamed text: it gets each content block
whole, when it is done (the `reply` event and the Message). `--output-format
stream-json --include-partial-messages` streams tokens, but only with
`--print`, not in the TUI vpilot drives. vpilot's hook prints nothing, so
what Claude Code displays is unchanged.

A turn's conversation, in order (`vpilot graph messages ID` prints it):

```rust
Query::find([v("at"), v("role"), v("text")])
  .when(kind(v("m"), "Message"))
  .when(edge(v("m"), "part_of", v("t")))
  .when(edge(v("t"), "part_of", v("s")))
  .when(edge(v("s"), "id", "v1798381120541-1"))
  .when(edge(v("m"), "at", v("at")))
  .when(edge(v("m"), "role", v("role")))
  .when(edge(v("m"), "text", v("text")))  // and a second query for text_ref
```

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

## The mesh (other hosts)

With `--mesh-listen IP:PORT` (off by default), the daemon also serves its API
and its graph to other hosts, over id_effect's process mesh
([id_effect_node](https://github.com/Industrial/id_effect/tree/main/crates/id_effect_node)
and id_effect_rpc's mesh transport). One Atlas, or one `vpilot --remote`, then
reaches every host's daemon. The address must be loopback or on the tailnet
(`100.64.0.0/10`, `fd7a:115c:a1e0::/48`); anything else, `0.0.0.0` included,
fails the start.

Every host names itself: `--host NAME` (default: the kernel's hostname). The
graph's writer is `vpilot.HOST`, so its ids (`vpilot.HOST@hlc#n`) never clash
with another host's. Every session is `part_of` its Host and carries a `uid`
`HOST/ID`. `ls` lists sessions by `HOST/ID`, and every command takes `ID` or
`HOST/ID` (another host's id is refused). Merging several daemons' graphs
gives hosts → slots → sessions.

| | |
|---|---|
| transport | QUIC with mutual TLS. Each node's self-signed certificate is `MESH_DIR/node.crt` and `node.key` (made on first use, 0600 in a 0700 directory; `MESH_DIR` is `--mesh-dir`, default `STATE_DIR/mesh`). A peer's certificate must be pinned by its SHA-256 in `MESH_DIR/peers` (one fingerprint per line, from `vpilot mesh-id` on that host), in both directions |
| cookie | then id_effect's cluster handshake with `MESH_DIR/cookie`, the fleet's shared secret (32 bytes or more) |
| reader | every peer that got in. It lists sessions, reads screens and turns, and queries and watches the graph |
| operator | a request signed with an SSH key listed in `--operators FILE` (default `MESH_DIR/operators`; authorized_keys lines, e.g. fleet.nix's `operatorKey`) acts: start, send, answer, keys, interrupt, stop, fork, resume, retry, edit. The signature is an SSHSIG in namespace `vpilot` over `vpilot-act/1`, the target host, the time, a nonce and the request. It is taken within 2 minutes of the daemon's clock, and only once per nonce |
| authorization | id_effect_authz RBAC: `reader` has `sessions.read`, and `operator` inherits it and adds `sessions.act` |

The service is `vpilot.HOST`, served by node `vpilot@HOST`. Every payload is a
JSON string:

| Procedure | Kind | Takes | Gives |
|---|---|---|---|
| `Pilot.hello` | query | `""` | `{"host","node"}` |
| `Pilot.read` | query | an API request line (list, screen, turns) | its answer; an acting request is refused |
| `Pilot.act` | mutation | `{"request","host","at_ms","nonce","signature"}` | the request's answer |
| `Pilot.query` | query | an id_effect_graph `Query` | `Rows` |
| `Pilot.watch` | subscription | a `Query` | `Change`s, resumable after a cursor |

The client (`ssh-keygen` signs, so the key may be in the agent):

```sh
vpilot mesh-id                                   # this node's fingerprint, for the others' peers
vpilot --remote muninn ls                        # muninn:7818
vpilot --remote muninn start ~/code/x -- --model haiku
vpilot --remote muninn send muninn/v1 hello      # signed with --key (~/.ssh/id_ed25519)
vpilot --remote muninn answer muninn/v1 allow
vpilot --remote muninn stop muninn/v1
```

`watch` is not served over the mesh. Watch the graph instead (`Pilot.watch`).

## NixOS

```nix
{
  inputs.id_vpilot = {
    url = "github:Industrial/id_vpilot/v0.9.0";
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
now); `cargo install --git https://github.com/Industrial/id_vpilot --tag v0.9.0`
or the flake has it.

## Development

[devenv](https://devenv.sh): `devenv shell`, then `check` (fmt, clippy, tests,
packaging) and `check-nix` (the flake's checks, including the NixOS VM test).
`devenv test` runs both, as CI does. See [AGENTS.md](AGENTS.md).

### The interaction model and the scenarios

`spec/model.vlt` lists every way into vpilot, one entry each: every
subcommand and option (`cli.…`), what `vpilot graph` reads (`cli.graph.…`),
every API request (`api.…`), every hook event (`hook.…`), every fact the
daemon writes to its graph (`graph.…`), every screen the parser recognises
(`screen.…`) and every mesh procedure (`mesh.…`). A lint (`spec/lint.vlt`)
reads the same from the sources and fails the tests when the model misses
one or names one that is gone.

The scenario tree (feature, rule, scenario, steps) is written with
[id_vbdd](https://github.com/Industrial/id_vbdd), one file per area in
`spec/features/`, and run by id_vbdd's runner. The Driver
(`spec/driver.vlt`, id_vbdd's `Driver` capability) runs the built `vpilot`
against a throwaway daemon of its own (its own sockets, graph port and
directories), whose `claude` and `vagent` are stand-ins (`spec/standin/`)
playing a script (`spec/play/NAME.play`: screens to draw, hook events to
send, transcript lines to write, keys to expect). Each `when` names the model
entries it exercises; the run reports the e2e coverage of the whole model:

```sh
devenv shell -- bdd                 # every scenario, the report and the coverage
devenv shell -- bdd run --filter stop
devenv shell -- bdd tree
```

New work starts with a change file (`devenv shell -- bdd change new SLUG`,
`changes/`): its scenarios run expected-fail until it is implemented.

## License

MIT
