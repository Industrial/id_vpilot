# The vpilot binary, built from Cargo.lock alone: no generated Cargo.nix,
# so a dependency bump (equilibrium's, or anyone's) needs no regeneration step.
{
  lib,
  rustPlatform,
  aws-lc,
  pkg-config,
  # The git revision `vpilot --version` prints after the version ("": none).
  rev ? "",
}: let
  manifest = (lib.importTOML ../Cargo.toml).package;
in
  rustPlatform.buildRustPackage {
    pname = manifest.name;
    inherit (manifest) version;
    src = lib.fileset.toSource {
      root = ../.;
      fileset = lib.fileset.unions [../Cargo.toml ../Cargo.lock ../build.rs ../src];
    };
    cargoLock = {
      lockFile = ../Cargo.lock;
      # The graph's id_effect crates come from git at the rev Cargo.lock pins.
      allowBuiltinFetchGit = true;
    };
    # aws-lc + pkg-config: rustls's crypto (the graph's WebSocket client, through
    # id_effect_rpc). nixpkgs' cargo hook sets AWS_LC_SYS_USE_SYSTEM=1, so
    # aws-lc-sys links this one.
    nativeBuildInputs = [pkg-config];
    buildInputs = [aws-lc];
    # The tests are the Voltaic `test` blocks: the pure core against recorded
    # screens, hooks and transcripts, and whole sessions against a scripted
    # terminal. Nothing starts claude.
    doCheck = true;
    env.VPILOT_GIT_REV = rev;
    meta = {
      inherit (manifest) description;
      homepage = manifest.repository;
      license = lib.licenses.mit;
      platforms = lib.platforms.linux;
      mainProgram = "vpilot";
    };
  }
