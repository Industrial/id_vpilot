{
  description = "id_vpilot: drive the real interactive Claude Code in a terminal it owns, many sessions over a local socket";

  # Consumers set `inputs.nixpkgs.follows`, so this pin only matters for
  # building the repository on its own. The flake takes nothing from devenv:
  # devenv.nix is the development environment, this file is what consumers get.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  # The coverage gate's tool, for devenv.nix's `coverage` script, which reads
  # this input's pin from flake.lock. It is here, tag-pinned, so equilibrium
  # moves it like any other id_v* pin; the outputs below never use it.
  inputs.id_vcov = {
    url = "github:Industrial/id_vcov/v0.1.0";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = {
    self,
    nixpkgs,
    ...
  }: let
    # `vpilot --version`'s git revision (empty for a tree with none).
    rev = self.shortRev or self.dirtyShortRev or "";
    # PTYs, Unix sockets and systemd user services: Linux only.
    systems = ["x86_64-linux" "aarch64-linux"];
    forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
  in {
    packages = forAllSystems (pkgs: rec {
      id_vpilot = pkgs.callPackage ./nix/package.nix {inherit rev;};
      default = id_vpilot;
    });

    overlays.default = final: _prev: {
      id_vpilot = final.callPackage ./nix/package.nix {inherit rev;};
    };

    nixosModules.default = import ./nix/module.nix self;

    checks = forAllSystems (pkgs: {
      # The package builds with its tests on (nix/package.nix: doCheck).
      package = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      # The module on a VM: the user service, its socket, a session with a stand-in claude.
      module = pkgs.testers.runNixOSTest (import ./nix/test.nix self);
    });

    formatter = forAllSystems (pkgs: pkgs.alejandra);
  };
}
