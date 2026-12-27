//! vpilot: drive the real interactive Claude Code (`claude`) in a terminal it
//! owns. The source is Voltaic (`src/*.vlt`); `build.rs` compiles it into
//! `OUT_DIR` and these `include!`s are the only Rust in the library.

macro_rules! voltaic {
    ($name:ident) => {
        pub mod $name {
            include!(concat!(env!("OUT_DIR"), "/", stringify!($name), ".rs"));
        }
    };
}

voltaic!(common);
