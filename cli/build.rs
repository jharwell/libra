// SPDX-License-Identifier: MIT
// Copyright 2026 John Harwell, All rights reserved.
/*!
 * Internal build-time machinery.
 */

// Imports
include!("src/utils.rs");

// ---------------------------------------------------------------------------
// Private API
// ---------------------------------------------------------------------------

// Public API
fn main() {
    // The LIBRA checkout this crate lives in, wherever Cargo.toml is.
    let manifest_dir =
        std::path::PathBuf::from(std::env::var("CARGO_MANIFEST_DIR").unwrap_or_else(|_| ".".into()));
    let root = versioning_find_libra_root(&manifest_dir);
    let from_git = match &root {
        Some(r) => versioning_resolve_self(r),
        None => Err(anyhow::anyhow!("no LIBRA checkout above {}", manifest_dir.display())),
    };

    let resolved = from_git.ok().unwrap_or_else(|| {
        // Fallback: parse CARGO_PKG_VERSION, or 0.0.0 if that fails/absent.
        let v = std::env::var("CARGO_PKG_VERSION")
            .ok()
            .and_then(|s| semver::Version::parse(&s).ok())
            .unwrap_or_else(|| semver::Version::new(0, 0, 0));

        ResolvedVersion {
            numeric: semver::Version::new(v.major, v.minor, v.patch),
            prerelease: v.pre.as_str().to_owned(),
            full: v,
        }
    });

    println!("build.rs: full version={}", resolved.full);
    println!("build.rs: numeric version={}", resolved.numeric);

    eprintln!("build.rs: resolved version={}", resolved.full);
    println!("cargo:rustc-env=LIBRA_VERSION={}", resolved.full);
    if let Some(r) = &root {
        for f in [".git/HEAD", ".git/refs", ".git/packed-refs"] {
            println!("cargo:rerun-if-changed={}", r.join(f).display());
        }
    }
}
