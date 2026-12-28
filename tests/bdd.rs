//! The BDD tree: the interaction model (spec/model.vlt), its lint against the
//! sources, the vpilot Driver and the scenarios, run against the `vpilot`
//! binary with stand-in `claude` and `vagent`. The source is Voltaic
//! (`spec/*.vlt`), compiled by build.rs; these `include!`s are the only Rust.
//! The graph and the mesh are feature `graph`: without it (the crates.io
//! build) there is nothing here to run.
#![cfg(feature = "graph")]
// Lints on the shape of Voltaic's emitted Rust (as in src/lib.rs).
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

macro_rules! spec {
    ($name:ident) => {
        pub mod $name {
            include!(concat!(env!("OUT_DIR"), "/spec/", stringify!($name), ".rs"));
        }
    };
}

spec!(bdd);
spec!(model);
spec!(lint);
spec!(driver);
spec!(scenarios);
