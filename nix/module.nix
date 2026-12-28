# services.id_vpilot: the vpilot daemon as a systemd *user* service.
#
# Every user session gets `vpilot.service` (enable it for the operator with
# `systemctl --user enable --now vpilot`, or set `autoStart`). It serves the
# API on `socket` (default `$XDG_RUNTIME_DIR/vpilot/api.sock`) and starts
# `claude` in PTYs of its own, as the user, with the user's own Claude Code
# login and settings; or, with `start --slot N`, in vagent's microVM N.
self: {
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.id_vpilot;
  args =
    [
      "daemon"
      "--socket"
      cfg.socket
      "--hook-socket"
      cfg.hookSocket
      "--claude"
      cfg.claude
      "--vagent"
      cfg.vagent
    ]
    ++ lib.optionals (cfg.facts != null) ["--facts" cfg.facts]
    ++ [
      "--graph"
      (
        if cfg.graph == null
        then "off"
        else cfg.graph
      )
    ]
    ++ [
      "--graph-listen"
      (
        if cfg.graphListen == null
        then "off"
        else cfg.graphListen
      )
    ]
    ++ ["--graph-token" cfg.graphToken]
    ++ lib.optionals (cfg.host != null) ["--host" cfg.host]
    ++ lib.optionals (cfg.mesh.listen != null) (
      ["--mesh-listen" cfg.mesh.listen]
      ++ lib.optionals (cfg.mesh.dir != null) ["--mesh-dir" cfg.mesh.dir]
      ++ lib.optionals (cfg.mesh.operators != []) [
        "--operators"
        "${pkgs.writeText "vpilot-operators" (lib.concatLines cfg.mesh.operators)}"
      ]
    );
in {
  options.services.id_vpilot = {
    enable = lib.mkEnableOption "vpilot, a daemon that drives interactive Claude Code sessions for its user";

    package = lib.mkOption {
      type = lib.types.package;
      inherit (self.packages.${pkgs.stdenv.hostPlatform.system}) default;
      defaultText = lib.literalExpression "id_vpilot.packages.\${system}.default";
      description = "The id_vpilot package (binary `vpilot`).";
    };

    claude = lib.mkOption {
      type = lib.types.str;
      default = "claude";
      example = lib.literalExpression ''"''${pkgs.claude-code}/bin/claude"'';
      description = "The `claude` program the daemon starts: a name looked up on the service's PATH, or an absolute path.";
    };

    vagent = lib.mkOption {
      type = lib.types.str;
      default = "vagent";
      description = "The `vagent` program `start --slot N` (the vm backend) runs: a name on the service's PATH (a host's wrapper with absolute tool paths, as nixos-dotfiles' agent-vm installs), or an absolute path.";
    };

    socket = lib.mkOption {
      type = lib.types.str;
      default = "%t/vpilot/api.sock";
      description = "The API socket (`%t` is the user's runtime directory). Only the user can reach it (0600 in a 0700 directory).";
    };

    hookSocket = lib.mkOption {
      type = lib.types.str;
      default = "%t/vpilot/hook.sock";
      description = "The socket the sessions' hooks (`vpilot hook`) write their events to.";
    };

    facts = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "%h/.local/state/vpilot/facts.jsonl";
      description = "A JSONL file the daemon appends session facts to (sessions, turns, tool calls, permission requests). Null: no facts.";
    };

    graph = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "%h/.local/state/vpilot/graph";
      description = "The directory of the daemon's graph (id_effect_graph, file journal): every session's facts as statements in the space `vpilot.HOST/sessions`. Null: no graph.";
    };

    graphListen = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "127.0.0.1:7817";
      description = "Where the graph is served (the Graph RPC service over WebSocket, `ws://ADDR/rpc/ws`) to the bearer of `graphToken`. Null: not served.";
    };

    graphToken = lib.mkOption {
      type = lib.types.str;
      default = "%t/vpilot/graph.token";
      description = "The file the daemon writes the graph's bearer token to at every start (0600). Its bearer is the principal `atlas.HOST`: it reads this host's sessions and writes only its own spaces.";
    };

    host = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "drakkar";
      description = "This host's name in the graph (`Host`, the writer `vpilot.HOST`, sessions' `HOST/ID`) and on the mesh (`vpilot@HOST`). Null: the kernel's hostname.";
    };

    mesh = {
      listen = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "100.64.0.7:7818";
        description = "Where the daemon serves its API and graph to other hosts over id_effect's mesh (QUIC, mutual TLS with pinned certificates, the cluster cookie). Loopback or tailnet addresses only (100.64.0.0/10, fd7a:115c:a1e0::/48); anything else fails the start. Null: off.";
      };

      dir = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "%h/.local/state/vpilot/mesh";
        description = "The mesh's directory: `cookie` (the fleet's shared secret, 32 bytes or more), `peers` (the pinned SHA-256 certificate fingerprints, one per line, from `vpilot mesh-id` on each host), and the node's own `node.crt`/`node.key` (made on first use). Null: STATE_DIR/mesh.";
      };

      operators = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        example = ["ssh-ed25519 AAAA... tom@drakkar"];
        description = "The operators' SSH public keys (authorized_keys lines, e.g. fleet.nix's operatorKey). A mesh caller acts (start, send, answer, stop ...) only with a request signed by one of them; every other pinned peer only reads. Empty: MESH_DIR/operators, or nobody.";
      };
    };

    path = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "/run/wrappers/bin"
        "%h/.nix-profile/bin"
        "/etc/profiles/per-user/%u/bin"
        "/nix/var/nix/profiles/default/bin"
        "/run/current-system/sw/bin"
      ];
      description = "The service's PATH: what claude and its tools find, as in the user's own shell.";
    };

    autoStart = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Start the daemon with every user session (`default.target`).";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [cfg.package];

    systemd.user.services.vpilot = {
      description = "vpilot: drive interactive Claude Code sessions";
      wantedBy = lib.optionals cfg.autoStart ["default.target"];
      environment.PATH = lib.mkForce (lib.concatStringsSep ":" cfg.path);
      serviceConfig = {
        Type = "simple";
        ExecStart = "${lib.getExe cfg.package} ${lib.escapeShellArgs args}";
        # vpilot stops its sessions (and removes its sockets) on SIGINT, and
        # exits 130 for it (id_effect_cli's exit for an interrupt): a clean stop.
        KillSignal = "SIGINT";
        SuccessExitStatus = "130";
        TimeoutStopSec = "30s";
        Restart = "on-failure";
        RestartSec = "5s";
        UMask = "0077";
      };
    };
  };
}
