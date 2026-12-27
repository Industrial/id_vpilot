# The vpilot binary, built from Cargo.lock alone: no generated Cargo.nix,
# so a dependency bump (equilibrium's, or anyone's) needs no regeneration step.
{
  lib,
  rustPlatform,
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
    # The tests are the Voltaic `test` blocks: the pure core against recorded
    # screens, hooks and transcripts, and whole sessions against a scripted
    # terminal. Nothing starts claude.
    doCheck = true;
    meta = {
      inherit (manifest) description;
      homepage = manifest.repository;
      license = lib.licenses.mit;
      platforms = lib.platforms.linux;
      mainProgram = "vpilot";
    };
  }
