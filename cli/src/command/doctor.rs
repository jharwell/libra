// SPDX-License-Identifier: MIT
// Copyright 2026 John Harwell, All rights reserved.
/*!
 * Implementation of the doctor command.
 */

// Imports
use anyhow;
use clap;
use colored::Colorize;
use log::debug;
use semver::Version;
use which;

use crate::preset;
use crate::runner;

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------
#[derive(clap::Parser, Debug)]
pub struct DoctorArgs {}

/// Convenience struct representing a clibra/LIBRA tool to check.
struct Tool {
    /// The name of the binary as it would appear on PATH.
    name: &'static str,

    /// The minimum version of the tool required, if any.
    min_ver: Option<Version>,

    /// Is this tool optional, or required?
    optional: bool,
}

// traits

// ---------------------------------------------------------------------------
// Private API
// ---------------------------------------------------------------------------
fn normalize_version(v: &str) -> String {
    let parts: Vec<&str> = v.split('.').collect();
    match parts.len() {
        1 => format!("{}.0.0", parts[0]),
        2 => format!("{}.{}.0", parts[0], parts[1]),
        _ => v.to_string(),
    }
}

/// Pull a tool's version out of its `--version` output. Prefers the number
/// after the word "version" ("clang version 18.1.3", "cmake version 3.31.6");
/// otherwise the first dotted number, so a copyright year ("(C) 2024") or a
/// tool name containing digits isn't mistaken for the version. Distro suffixes
/// (`13.3.0-6ubuntu2`) are dropped.
fn parse_tool_version(output: &str) -> Option<Version> {
    let after_word = regex::Regex::new(r"(?i)\bversion:?\s+v?(\d+(?:\.\d+){0,2})").ok()?;
    let dotted = regex::Regex::new(r"(?:^|[^\w.])v?(\d+\.\d+(?:\.\d+)?)").ok()?;
    let raw = after_word
        .captures(output)
        .or_else(|| dotted.captures(output))
        .map(|c| c[1].to_string())?;
    Version::parse(&normalize_version(&raw)).ok()
}

fn check_tool(tool: &Tool, ok: &mut u32, warn: &mut u32, fail: &mut u32) {
    let Ok(path) = which::which(tool.name) else {
        if tool.optional {
            println!(
                "  {} {} not found (optional)",
                "⚠".bold().yellow(),
                tool.name
            );
            *warn += 1;
        } else {
            println!("  {} {} not found", "✗".bold().red(), tool.name);
            *fail += 1;
        }
        return;
    };

    let Some(min_ver) = &tool.min_ver else {
        println!(
            "  {} {} -> {} (present)",
            "✓".bold().green(),
            tool.name,
            path.display()
        );
        *ok += 1;
        return;
    };

    // Some tools print their version on stderr.
    let parsed_ver = std::process::Command::new(&path)
        .arg("--version")
        .output()
        .ok()
        .and_then(|o| {
            let mut text = String::from_utf8_lossy(&o.stdout).into_owned();
            text.push('\n');
            text.push_str(&String::from_utf8_lossy(&o.stderr));
            parse_tool_version(&text)
        });
    debug!(
        "Check tool {}: min_ver='{}',parsed='{:?}'",
        tool.name, min_ver, parsed_ver
    );

    match parsed_ver {
        Some(v) if v >= *min_ver => {
            println!(
                "  {} {} -> {} ({} >= {})",
                "✓".bold().green(),
                tool.name,
                path.display(),
                v,
                min_ver
            );
            *ok += 1;
        }
        found => {
            let found = found.map_or("an unknown version".to_string(), |v| v.to_string());
            if tool.optional {
                // An optional tool that's too old is as good as missing: the
                // features needing it are unavailable, nothing else breaks.
                println!(
                    "  {} {} -> found {} but need >= {} (optional)",
                    "⚠".bold().yellow(),
                    tool.name,
                    found,
                    min_ver
                );
                *warn += 1;
            } else {
                println!(
                    "  {} {} -> found {} but need >= {}",
                    "✗".bold().red(),
                    tool.name,
                    found,
                    min_ver
                );
                *fail += 1;
            }
        }
    }
}

fn check_project_structure(ok: &mut u32, warn: &mut u32, err: &mut u32) {
    for thing in [
        "CMakePresets.json",
        "CMakeUserPresets.json",
        "src",
        "include",
        "tests",
        "docs",
        "docs/Doxyfile.in",
        "docs/conf.py",
    ] {
        let path = std::path::PathBuf::from(thing);
        if path.exists() {
            println!(
                "  {} {}{} exists",
                "✓".bold().green(),
                thing,
                if path.is_dir() { "/" } else { "" }
            );
            *ok += 1;
        } else {
            *warn += 1;
            println!(
                "  {} {}{} does not exist",
                "⚠".bold().yellow(),
                thing,
                if path.is_dir() { "/" } else { "" }
            );
        }
    }
    // Check that a CMake presets file is valid. Currently, this just checks if it
    // is valid JSON. We COULD also check against the current CMake schema, but
    // that's rather brittle: it is (somewhat) version-dependent, and requires
    // baking in config from the CMake repo into this binary.
    for thing in ["CMakePresets.json", "CMakeUserPresets.json"] {
        let path = std::path::PathBuf::from(thing);
        if path.exists() {
            let contents = std::fs::read_to_string(path).unwrap_or_default();
            if serde_json::from_str::<serde_json::Value>(&contents).is_ok() {
                *ok += 1;
                println!("  {} {} is valid JSON", "✓".bold().green(), thing);
            } else {
                println!("  {} {} is not valid JSON", "✗".bold().red(), thing);
                *err += 1;
            }
        }
    }
}

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------
pub fn run(ctx: &runner::Context, _args: DoctorArgs) -> anyhow::Result<()> {
    preset::ensure_project_root(ctx)?;

    println!("Checking LIBRA environment...\n");
    println!("Tools:");
    let mut ok_count: u32 = 0;
    let mut warn_count: u32 = 0;
    let mut err_count: u32 = 0;

    let tools = [
        Tool {
            name: "cmake",
            min_ver: Some(Version::new(3, 31, 0)),
            optional: false,
        },
        Tool {
            name: "ninja",
            min_ver: None,
            optional: true,
        },
        Tool {
            name: "make",
            min_ver: None,
            optional: true,
        },
        Tool {
            name: "valgrind",
            min_ver: None,
            optional: true,
        },
        Tool {
            name: "gcc",
            min_ver: Some(Version::new(9, 0, 0)),
            optional: true,
        },
        Tool {
            name: "g++",
            min_ver: Some(Version::new(9, 0, 0)),
            optional: true,
        },
        Tool {
            name: "clang",
            min_ver: Some(Version::new(14, 0, 0)),
            optional: true,
        },
        Tool {
            name: "clang++",
            min_ver: Some(Version::new(14, 0, 0)),
            optional: true,
        },
        Tool {
            name: "icx",
            min_ver: Some(Version::new(2025, 0, 0)),
            optional: true,
        },
        Tool {
            name: "icpx",
            min_ver: Some(Version::new(2025, 0, 0)),
            optional: true,
        },
        Tool {
            name: "gcovr",
            min_ver: Some(Version::new(5, 0, 0)),
            optional: true,
        },
        Tool {
            name: "lcov",
            min_ver: Some(Version::new(2, 0, 0)),
            optional: true,
        },
        Tool {
            name: "cppcheck",
            min_ver: Some(Version::new(2, 1, 0)),
            optional: true,
        },
        Tool {
            name: "clang-tidy",
            min_ver: Some(Version::new(14, 0, 0)),
            optional: true,
        },
        Tool {
            name: "clang-check",
            min_ver: Some(Version::new(14, 0, 0)),
            optional: true,
        },
        Tool {
            name: "clang-format",
            min_ver: Some(Version::new(14, 0, 0)),
            optional: true,
        },
        Tool {
            name: "llvm-cov",
            min_ver: Some(Version::new(14, 0, 0)),
            optional: true,
        },
        Tool {
            name: "llvm-profdata",
            min_ver: Some(Version::new(14, 0, 0)),
            optional: true,
        },
        Tool {
            name: "ccache",
            min_ver: None,
            optional: true,
        },
        Tool {
            name: "cmake-format",
            min_ver: Some(Version::new(0, 6, 0)),
            optional: true,
        },
        Tool {
            name: "bats",
            min_ver: None,
            optional: true,
        },
        Tool {
            name: "doxygen",
            min_ver: None,
            optional: true,
        },
        Tool {
            name: "genhtml",
            min_ver: None,
            optional: true,
        },
    ];
    for tool in tools {
        check_tool(&tool, &mut ok_count, &mut warn_count, &mut err_count);
    }

    println!("\nProject structure:\n");
    check_project_structure(&mut ok_count, &mut warn_count, &mut err_count);

    println!(
        "\nChecked {} items: {} errors, {} warnings, {} ok",
        ok_count + warn_count + err_count,
        err_count,
        warn_count,
        ok_count
    );
    anyhow::ensure!(err_count == 0, "doctor found errors!");
    Ok(())
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------
#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalize_version_pads_to_three_parts() {
        assert_eq!(normalize_version("4"), "4.0.0");
        assert_eq!(normalize_version("3.31"), "3.31.0");
        assert_eq!(normalize_version("13.3.0"), "13.3.0");
    }

    #[test]
    fn normalized_versions_parse_and_compare() {
        let v = |s: &str| Version::parse(&normalize_version(s)).unwrap();
        assert!(v("3.31") >= v("3.31.0"));
        assert!(v("4") > v("3.31.6"));
        assert!(v("3.9") < v("3.10"));
    }

    #[test]
    fn tool_version_after_the_word_version() {
        assert_eq!(
            parse_tool_version("Ubuntu clang version 18.1.3 (1ubuntu1)"),
            Some(Version::new(18, 1, 3))
        );
        assert_eq!(
            parse_tool_version("cmake version 3.31.6\n\nCMake suite maintained"),
            Some(Version::new(3, 31, 6))
        );
    }

    #[test]
    fn tool_version_skips_copyright_year() {
        // A year before the version used to be taken as the version.
        assert_eq!(
            parse_tool_version("Copyright (C) 2024 Someone\nfoo 1.2.3\n"),
            Some(Version::new(1, 2, 3))
        );
    }

    #[test]
    fn tool_version_drops_distro_suffix() {
        assert_eq!(
            parse_tool_version("gcc (Ubuntu 13.3.0-6ubuntu2~24.04) 13.3.0"),
            Some(Version::new(13, 3, 0))
        );
    }

    #[test]
    fn tool_version_unparseable_is_none() {
        assert_eq!(parse_tool_version("no numbers here"), None);
    }
}
