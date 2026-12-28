//! Compile `src/*.vlt` into `OUT_DIR` with Voltaic as a library, so the Nix
//! build needs no `voltaic` binary. Adapted from Voltaic's `examples/cargo-project/build.rs`.

fn main() {
    let out = std::env::var("OUT_DIR").expect("cargo sets OUT_DIR for a build script");

    // `vpilot --version`'s git revision: VPILOT_GIT_REV when the builder sets
    // it (the flake does), else this checkout's HEAD when the crate is the
    // top of a git work tree (not a crates.io download inside another repository).
    println!("cargo::rerun-if-env-changed=VPILOT_GIT_REV");
    if let Some(rev) = git_rev() {
        println!("cargo::rustc-env=VPILOT_GIT_REV={rev}");
    }

    match voltaic_driver::compile_dir("src".as_ref(), out.as_ref()) {
        Ok(compiled) => {
            for directive in compiled.rerun_directives() {
                println!("{directive}");
            }
            // A `.vlt` added or removed is not covered by the per-file directives.
            println!("cargo::rerun-if-changed=src");
        }
        Err(diagnostics) => {
            eprint!("{}", voltaic_diag::render(&diagnostics, true));
            // Fail here, with the Voltaic error, not later at a missing include!.
            std::process::exit(1);
        }
    }

    // The BDD tree, for tests/bdd.rs and tests/vbdd.rs: spec/*.vlt (the
    // interaction model, its lint, the Driver, the suite), one file per area
    // in spec/features/, and the change files in changes/. Each of the last
    // two gets a `mod.rs` of its modules, so an area or a change is a file.
    let out = std::path::Path::new(&out);
    compile_spec("spec", &out.join("spec"));
    compile_spec("spec/features", &out.join("spec/features"));
    compile_spec("changes", &out.join("changes"));
    listed("spec/features", &out.join("spec/features"), "", None);
    listed("changes", &out.join("changes"), "c_", Some("change"));
}

fn compile_spec(dir: &str, into: &std::path::Path) {
    let _ = std::fs::create_dir_all(into);
    println!("cargo::rerun-if-changed={dir}");
    if !std::path::Path::new(dir).is_dir() {
        return;
    }
    match voltaic_driver::compile_dir(dir.as_ref(), into) {
        Ok(compiled) => {
            for directive in compiled.rerun_directives() {
                println!("{directive}");
            }
        }
        Err(diagnostics) => {
            eprint!("{}", voltaic_diag::render(&diagnostics, true));
            std::process::exit(1);
        }
    }
}

/// `into/mod.rs`: `pub mod PREFIXNAME { include!("NAME.rs"); }` for each
/// `dir/NAME.vlt` (dashes as underscores), in name order; with `each`, also
/// `pub fn all()`: every module's `each()`, in that order (the change files).
fn listed(dir: &str, into: &std::path::Path, prefix: &str, each: Option<&str>) {
    let mut names: Vec<String> = std::fs::read_dir(dir)
        .map(|entries| {
            entries
                .filter_map(|e| e.ok())
                .filter_map(|e| e.file_name().to_str().map(str::to_string))
                .filter_map(|n| n.strip_suffix(".vlt").map(str::to_string))
                .collect()
        })
        .unwrap_or_default();
    names.sort();
    let module = |n: &String| format!("{prefix}{}", n.replace('-', "_"));
    let mut text: String = names
        .iter()
        .map(|n| {
            let rs = into.join(format!("{n}.rs"));
            format!(
                "pub mod {} {{\n    include!({:?});\n}}\n",
                module(n),
                rs.display().to_string()
            )
        })
        .collect();
    if let Some(each) = each {
        let calls: Vec<String> = names
            .iter()
            .map(|n| format!("{}::{each}()", module(n)))
            .collect();
        text.push_str(&format!(
            "pub fn all() -> Vec<id_vbdd::change::Change> {{\n    vec![{}]\n}}\n",
            calls.join(", ")
        ));
    }
    std::fs::write(into.join("mod.rs"), text).expect("OUT_DIR is writable");
}

fn git_rev() -> Option<String> {
    if let Ok(rev) = std::env::var("VPILOT_GIT_REV") {
        return Some(rev).filter(|r| !r.is_empty());
    }
    let dir = std::env::var("CARGO_MANIFEST_DIR").ok()?;
    let git = |args: &[&str]| -> Option<String> {
        let out = std::process::Command::new("git")
            .args(args)
            .current_dir(&dir)
            .output()
            .ok()?;
        out.status
            .success()
            .then(|| String::from_utf8_lossy(&out.stdout).trim().to_string())
    };
    let top = git(&["rev-parse", "--show-toplevel"])?;
    if std::fs::canonicalize(&top).ok()? != std::fs::canonicalize(&dir).ok()? {
        return None;
    }
    if let Some(head) = git(&["rev-parse", "--git-path", "HEAD"]) {
        println!(
            "cargo::rerun-if-changed={}",
            std::path::Path::new(&dir).join(head).display()
        );
    }
    git(&["rev-parse", "--short=12", "HEAD"]).filter(|r| !r.is_empty())
}
