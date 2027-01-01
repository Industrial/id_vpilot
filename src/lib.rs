//! vpilot: drive the real interactive Claude Code (`claude`) in a terminal it
//! owns. The source is Voltaic (`src/*.vlt`); `build.rs` compiles it into
//! `OUT_DIR` and these `include!`s are the only Rust in the library.
//!
//! The pure core: `screen` (dialog recognisers over the vt100 screen),
//! `event` (hook events, transcript lines), `fsm` (the session state
//! machine), `launch` (the command line, environment and hooks-only
//! settings), `api` (the socket's lines), `fact` (facts and their sink),
//! `branch` (forks, resumes, retries and edits as plans over a transcript) and
//! `sysinfo` (the host's load, CPU, memory, disk, IO and network: parsers over
//! the kernel's files, and a sampler over a small capability, for vpilot's
//! Host node and for any other program that wants this machine's figures).
//!
//! Around it: `backend` (the Backend and Terminal capabilities, host and
//! scripted), `vm` (vagent's microVMs as a backend), `daemon` (sessions as
//! acquire/use/release, every request),
//! `server` (the sockets), `mesh` (the API and graph to other hosts over
//! id_effect's process mesh), `cli` (options) and `app` (the program).

// Lints on the *shape* of Voltaic's emitted Rust, not on decisions in the
// source (the set the id_v* tools share).
#![allow(
    clippy::match_like_matches_macro,
    clippy::assign_op_pattern,
    clippy::no_effect,
    clippy::unused_unit,
    clippy::collapsible_if,
    clippy::collapsible_else_if,
    clippy::manual_flatten,
    clippy::just_underscores_and_digits,
    clippy::redundant_closure,
    clippy::needless_borrow,
    clippy::needless_borrows_for_generic_args,
    clippy::field_reassign_with_default,
    clippy::single_match,
    clippy::type_complexity
)]

macro_rules! voltaic {
    ($name:ident) => {
        pub mod $name {
            include!(concat!(env!("OUT_DIR"), "/", stringify!($name), ".rs"));
        }
    };
    ($name:ident, $file:literal) => {
        pub mod $name {
            include!(concat!(env!("OUT_DIR"), "/", $file, ".rs"));
        }
    };
}

voltaic!(common);
voltaic!(screen);
voltaic!(dirs);
voltaic!(event);
voltaic!(sysinfo);
voltaic!(fact);
voltaic!(transcript);
voltaic!(branch);
voltaic!(graph);
voltaic!(fsm);
voltaic!(launch);
voltaic!(api);
voltaic!(backend);
voltaic!(vm);
// The graph: id_effect_graph with feature `graph`, nothing without.
#[cfg(feature = "graph")]
voltaic!(store);
#[cfg(not(feature = "graph"))]
voltaic!(store, "store_off");
voltaic!(daemon);
voltaic!(server);
// The mesh: id_effect's mesh RPC with feature `graph`, nothing without.
#[cfg(feature = "graph")]
voltaic!(mesh);
#[cfg(not(feature = "graph"))]
voltaic!(mesh, "mesh_off");
voltaic!(bestof);
voltaic!(run);
voltaic!(cli);
voltaic!(app);
