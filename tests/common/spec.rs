// The spec's modules, shared by tests/bdd.rs and tests/vbdd.rs: spec/*.vlt,
// one module per area (spec/features/), and the change files (changes/).
macro_rules! spec {
    ($name:ident) => {
        pub mod $name {
            include!(concat!(env!("OUT_DIR"), "/spec/", stringify!($name), ".rs"));
        }
    };
}

spec!(model);
spec!(lint);
spec!(driver);
spec!(steps);
spec!(suite);

pub mod features {
    include!(concat!(env!("OUT_DIR"), "/spec/features/mod.rs"));
}

pub mod changes {
    include!(concat!(env!("OUT_DIR"), "/changes/mod.rs"));
}
