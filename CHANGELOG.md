# Changelog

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
