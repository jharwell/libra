// SPDX-License-Identifier: MIT
// Copyright 2026 John Harwell, All rights reserved.

// ---------------------------------------------------------------------------
// Imports
// ---------------------------------------------------------------------------
use std::io::Write;

use anyhow::Context;
use log::debug;
use regex::Regex;

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------
#[derive(Debug)]
pub struct ResolvedVersion {
    /// Full version, including any prerelease and build metadata
    /// (`LIBRA_PROJECT_VERSION`).
    pub full: semver::Version,
    /// Numeric component only -- major.minor.patch, no prerelease
    /// (`LIBRA_PROJECT_VERSION_NUMERIC`).
    pub numeric: semver::Version,
    /// Prerelease component alone, e.g. `dev.3` or `rc.1`, empty if none
    /// (`LIBRA_PROJECT_VERSION_PRERELEASE`).
    pub prerelease: String,
}

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------
pub fn num_cpus() -> u32 {
    std::thread::available_parallelism()
        .map(|n| n.get() as u32)
        .unwrap_or(4)
}

/// Parse the `VERSION*=` lines emitted by the cmake script into a
/// [`ResolvedVersion`]. Split out from [`resolve_self`] so it can be unit-tested
/// without invoking cmake. Only for retrieving LIBRA's own version.
pub fn versioning_parse_cmake_output(stderr: &str) -> anyhow::Result<ResolvedVersion> {
    // Anchored so a substring like "MY_VERSION=" can't match the numeric line.
    let numeric_re = Regex::new(r"(?m)^VERSION_NUMERIC=(.*)$")?;
    let full_re = Regex::new(r"(?m)^VERSION=(.*)$")?;

    let full_str = full_re
        .captures(stderr)
        .map(|c| c[1].trim().to_owned())
        .context("cmake output missing VERSION= line")?;

    let numeric_str = numeric_re
        .captures(stderr)
        .map(|c| c[1].trim().to_owned())
        .context("cmake output missing VERSION_NUMERIC= line")?;

    let full = semver::Version::parse(&full_str)
        .with_context(|| format!("cmake VERSION was not valid semver: {full_str:?}"))?;
    let numeric = semver::Version::parse(&numeric_str)
        .with_context(|| format!("cmake VERSION_NUMERIC was not valid semver: {numeric_str:?}"))?;

    let prerelease = full.pre.as_str().to_owned();
    Ok(ResolvedVersion {
        full,
        numeric,
        prerelease,
    })
}

/// Find the LIBRA checkout containing `start`: the nearest directory at or
/// above it with `cmake/libra/version.cmake`.
pub fn versioning_find_libra_root(start: &std::path::Path) -> Option<std::path::PathBuf> {
    let start = std::path::absolute(start).ok()?;
    start
        .ancestors()
        .find(|d| d.join("cmake/libra/version.cmake").is_file())
        .map(std::path::Path::to_path_buf)
}

/// Shell out to cmake to resolve LIBRA's current version via
/// `libra_extract_version()`, for the LIBRA checkout at `libra_root`. cmake
/// runs in that directory, so git is queried there whatever clibra's own
/// working directory is.
pub fn versioning_resolve_self(libra_root: &std::path::Path) -> anyhow::Result<ResolvedVersion> {
    let module_dir = libra_root.join("cmake");
    anyhow::ensure!(
        module_dir.join("libra/version.cmake").is_file(),
        "{} is not a LIBRA checkout (no cmake/libra/version.cmake)",
        libra_root.display()
    );
    let script = format!(
        r#"list(APPEND CMAKE_MODULE_PATH "{}")
include(libra/version)
libra_extract_version()
# Distinctive prefixes so we can pick our lines out of any STATUS/WARNING noise.
message("VERSION_NUMERIC=${{LIBRA_PROJECT_VERSION_NUMERIC}}")
message("VERSION=${{LIBRA_PROJECT_VERSION}}")"#,
        module_dir.to_string_lossy().replace('\\', "/")
    );

    // Removed when `temp` is dropped, after cmake has run.
    let mut temp = tempfile::Builder::new().suffix(".cmake").tempfile()?;
    write!(temp, "{}", script)?;
    temp.flush()?;

    let output = std::process::Command::new("cmake")
        .arg("-P")
        .arg(temp.path())
        .current_dir(libra_root)
        .output()
        .context("running cmake to resolve LIBRA's version")?;
    debug!(
        "CMake output for self version extraction: stdout={},stderr={}",
        String::from_utf8_lossy(&output.stdout),
        String::from_utf8_lossy(&output.stderr)
    );
    anyhow::ensure!(
        output.status.success(),
        "cmake version extraction failed: {}",
        String::from_utf8_lossy(&output.stderr).trim()
    );

    // cmake message()s go to stderr, not stdout.
    let stderr = String::from_utf8_lossy(&output.stderr);
    versioning_parse_cmake_output(&stderr)
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------
#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_picks_lines_out_of_noise() {
        let out = "-- some status\nCMake Warning: blah\nVERSION_NUMERIC=1.2.3\nVERSION=1.2.3\n";
        let v = versioning_parse_cmake_output(out).unwrap();
        assert_eq!(v.full, semver::Version::new(1, 2, 3));
        assert_eq!(v.numeric, semver::Version::new(1, 2, 3));
    }

    #[test]
    fn parse_prerelease_version() {
        let out = "VERSION_NUMERIC=1.2.3\nVERSION=1.2.3-rc.1\n";
        let v = versioning_parse_cmake_output(out).unwrap();
        assert_eq!(v.full.to_string(), "1.2.3-rc.1");
        assert_eq!(v.numeric, semver::Version::new(1, 2, 3));
    }

    /// The field is the prerelease component alone.
    #[test]
    fn parse_fills_prerelease_field() {
        let out = "VERSION_NUMERIC=1.2.3\nVERSION=1.2.3-rc.1\n";
        assert_eq!(versioning_parse_cmake_output(out).unwrap().prerelease, "rc.1");
    }

    #[test]
    fn parse_is_anchored() {
        // Only prefixed lines are present: both must be rejected.
        let out = "MY_VERSION=9.9.9\nX_VERSION_NUMERIC=9.9.9\n";
        assert!(versioning_parse_cmake_output(out).is_err());
    }

    #[test]
    fn parse_trims_whitespace() {
        let out = "VERSION_NUMERIC= 0.4.0 \nVERSION=0.4.0\r\n";
        assert_eq!(
            versioning_parse_cmake_output(out).unwrap().full,
            semver::Version::new(0, 4, 0)
        );
    }

    #[test]
    fn parse_missing_lines_are_errors() {
        let e = versioning_parse_cmake_output("VERSION_NUMERIC=1.0.0\n").unwrap_err();
        assert!(e.to_string().contains("VERSION="), "{e}");
        let e = versioning_parse_cmake_output("VERSION=1.0.0\n").unwrap_err();
        assert!(e.to_string().contains("VERSION_NUMERIC="), "{e}");
    }

    #[test]
    fn parse_invalid_semver_is_error() {
        let e = versioning_parse_cmake_output("VERSION_NUMERIC=1.0\nVERSION=1.0.0\n").unwrap_err();
        assert!(e.to_string().contains("not valid semver"), "{e}");
    }
}
