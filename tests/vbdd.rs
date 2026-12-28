//! The BDD runner (spec/suite.vlt): `cargo test --test vbdd` runs the whole
//! tree and reports coverage; `cargo test --test vbdd -- vbdd ARGS` is
//! id_vbdd's `vbdd ARGS`. The source is Voltaic, compiled by build.rs; this
//! file is `include!`s and the one-line main. Feature `graph` only (the
//! target is declared in Cargo.toml's graph block; without it this is empty).
#![cfg(feature = "graph")]
// Lints on the shape of Voltaic's emitted Rust (as in src/lib.rs).
// Without libtest (harness = false) the Voltaic `test` blocks and their
// imports are compiled out, which leaves those imports unused here.
#![allow(
    dead_code,
    unused_imports,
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

include!("common/spec.rs");

fn main() -> std::process::ExitCode {
    suite::main_code()
}
