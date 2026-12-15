// SPDX-License-Identifier: MIT
// Copyright 2026 John Harwell, All rights reserved.
/*!
 * CMake utility functions.
 */

// Imports
use anyhow::Context;
use log::{debug, warn};

use crate::command::info;
use crate::preset;
use crate::runner;

// ---------------------------------------------------------------------------
// Private API
// ---------------------------------------------------------------------------
#[derive(PartialEq)]
pub enum TargetStatus {
    /// The target is available in the build system.
    Available,

    /// The target is not available, with a string explaining why.
    Unavailable(String),
}

// Traits

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------
/// Options controlling the CMake configure step, shared by every subcommand
/// that may need to configure before running.
#[derive(clap::Args, Debug, Clone, Default)]
pub struct ConfigureArgs {
    /// Forward -DVAR=VALUE to the CMake configure step when active. An error
    /// if the build directory exists and neither --reconfigure nor --fresh
    /// is given, since the values would not be applied.
    #[arg(short = 'D', value_name = "VAR=VALUE", global = true)]
    pub defines: Vec<String>,

    /// Force the configure step even if the build directory exists.
    #[arg(short, long, global = true)]
    pub reconfigure: bool,

    /// Reconfigure with a --fresh cmake build directory.
    #[arg(short, long, global = true)]
    pub fresh: bool,
}


/// Expand the CMake preset macros clibra supports in a `binaryDir` value:
/// `${sourceDir}`, `${sourceDirName}`, `${presetName}` and `$env{VAR}` (from
/// clibra's environment). Any other macro is an error rather than a wrong
/// path. clibra runs from the project root, so that is the source dir.
pub fn expand_binary_dir(raw: &str, preset: &str) -> anyhow::Result<std::path::PathBuf> {
    let source_dir = std::env::current_dir()?;
    let mut out = String::new();
    let mut rest = raw;
    while let Some(pos) = rest.find('$') {
        out.push_str(&rest[..pos]);
        let tail = &rest[pos..];
        let (prefix, is_env) = if tail.starts_with("$env{") {
            ("$env{", true)
        } else if tail.starts_with("${") {
            ("${", false)
        } else {
            anyhow::bail!(
                "binaryDir '{raw}' of preset '{preset}': clibra supports only \
                 ${{sourceDir}}, ${{sourceDirName}}, ${{presetName}} and $env{{...}}"
            );
        };
        let close = tail[prefix.len()..]
            .find('}')
            .ok_or_else(|| anyhow::anyhow!("binaryDir '{raw}': unterminated macro"))?;
        let name = &tail[prefix.len()..prefix.len() + close];
        let value = if is_env {
            std::env::var(name).unwrap_or_default()
        } else {
            match name {
                "sourceDir" => source_dir.to_string_lossy().into_owned(),
                "sourceDirName" => source_dir
                    .file_name()
                    .map(|n| n.to_string_lossy().into_owned())
                    .unwrap_or_default(),
                "presetName" => preset.to_string(),
                _ => anyhow::bail!(
                    "binaryDir '{raw}' of preset '{preset}': ${{{name}}} isn't supported \
                     by clibra (only ${{sourceDir}}, ${{sourceDirName}}, ${{presetName}} \
                     and $env{{...}})"
                ),
            }
        };
        out.push_str(&value);
        rest = &tail[prefix.len() + close + 1..];
    }
    out.push_str(rest);
    Ok(std::path::PathBuf::from(out))
}
// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------

/// Get the value of a variable in the CMake cache, given the build
/// directory. If the cache doesn't exist, that is not an error. If the cache
/// DOES exist, but the value isn't found, that is treated as an error.
pub fn cache_value(bdir: &std::path::Path, variable: &str) -> anyhow::Result<Option<String>> {
    let cache = bdir.join("CMakeCache.txt");
    if !cache.exists() {
        return Ok(None);
    }
    let content = std::fs::read_to_string(&cache)?;
    let value = content
        .lines()
        .find(|l| l.starts_with(&format!("{}:", variable)))
        .and_then(|l| l.split_once('=').map(|x| x.1.to_string()));
    Ok(value)
}

/// Get a boolean value out of the CMake cache, given the build directory.
pub fn cache_bool(bdir: &std::path::Path, variable: &str) -> anyhow::Result<Option<bool>> {
    let value = cache_value(bdir, variable)?;
    Ok(value.map(|v| {
        let v = v.to_uppercase();
        matches!(v.as_str(), "ON" | "YES" | "TRUE" | "Y")
            || v.parse::<f64>().map_or(false, |n| n != 0.0)
    }))
}

/// Verify that a given LIBRA feature is enabled by checking the CMake cache.
/// Will fail if the build directory doesn't exist, or the necessary feature
/// isn't enabled.
pub fn ensure_libra_feature_enabled(
    ctx: &crate::runner::Context,
    preset: &str,
    bdir: &std::path::PathBuf,
    variable: &str,
) -> anyhow::Result<()> {
    if ctx.dry_run {
        return Ok(());
    }

    anyhow::ensure!(
        bdir.exists(),
        "Build directory '{}' does not exist for preset '{preset}'.\n\
         Run 'clibra build --preset {preset}' first.",
        bdir.display()
    );
    match cache_bool(&bdir, variable)? {
        // variable present and false — emit error
        Some(false) => anyhow::bail!(
            "Preset '{}' does not have {variable}=ON.\n\
                 Add {variable}=ON to your preset or use a preset that enables it.",
            preset
        ),
        // variable absent (non-LIBRA project) or true — proceed
        _ => Ok(()),
    }
}

/// Get the CMake generator in use, given the resolved preset. If the build
/// directory (and thus the CMake cache) doesn't exist yet, that's an error. If
/// the cache doesn't contain the `CMAKE_GENERATOR` field, that is also an error.
/// The generator a preset's build uses: from the CMake cache if the build
/// directory is configured, otherwise what configuring would pick (the
/// preset's `generator`, inherited, then `$CMAKE_GENERATOR`, then CMake's
/// default, Unix Makefiles on the platforms clibra supports).
pub fn generator(preset: &str) -> anyhow::Result<String> {
    let bdir = binary_dir(preset)
        .with_context(|| format!("Resolving binary directory for preset '{preset}'"))?;

    let cache = bdir.join("CMakeCache.txt");
    if cache.exists() {
        let content = std::fs::read_to_string(&cache)?;
        if let Some(g) = content
            .lines()
            .find(|l| l.starts_with("CMAKE_GENERATOR:"))
            .and_then(|l| l.split_once('=').map(|x| x.1))
        {
            return Ok(g.to_string());
        }
    }
    if let Some(g) =
        preset::read_configure_preset_field(std::path::PathBuf::from("."), preset, "generator")?
    {
        return Ok(g);
    }
    if let Ok(g) = std::env::var("CMAKE_GENERATOR") {
        if !g.is_empty() {
            return Ok(g);
        }
    }
    Ok("Unix Makefiles".to_string())
}

/// Resolve the build directory for `preset`: the `binaryDir` of the preset or
/// the nearest ancestor that sets one, falling back to `./build`. The result
/// is absolute, and the directory need not exist yet (e.g. on a cold start).
pub fn binary_dir(preset: &str) -> anyhow::Result<std::path::PathBuf> {
    let raw = preset::read_configure_preset_field(std::path::PathBuf::from("."), preset, "binaryDir")?
        .unwrap_or_else(|| "./build".to_string());
    Ok(std::path::absolute(expand_binary_dir(&raw, preset)?)?)
}

/// Get the status of a LIBRA target so that if it is missing, there's a reason
/// WHY.
pub fn target_status(
    target: &str,
    preset: &str,
    bdir: &std::path::PathBuf,
) -> anyhow::Result<TargetStatus> {
    anyhow::ensure!(
        bdir.exists(),
        "Build directory '{}' does not exist for preset '{preset}'.\n\
         Run 'clibra build --preset {preset}' first.",
        bdir.display()
    );

    let targets_json = bdir.join("libra_targets.json");
    let text = std::fs::read_to_string(&targets_json).with_context(|| {
        format!(
            "Reading {} (was the build directory configured with LIBRA?)",
            targets_json.display()
        )
    })?;
    let data: info::HelpTargets = serde_json::from_str(&text)
        .with_context(|| format!("Parsing {}", targets_json.display()))?;

    for t in data.targets {
        if t.name == target && t.available {
            return Ok(TargetStatus::Available);
        } else if t.name == target && !t.available {
            return Ok(TargetStatus::Unavailable(
                t.unavailable_reason
                    .unwrap_or_else(|| "no reason recorded".to_string()),
            ));
        }
    }

    Ok(TargetStatus::Unavailable("Unknown".to_string()))
}

pub fn reconf(
    ctx: &runner::Context,
    preset: &str,
    fresh: bool,
    defines: &[String],
) -> anyhow::Result<()> {
    let mut cmd = base_conf(preset);
    cmd.args(defines.iter().map(|d| format!("-D{}", d)));
    if fresh {
        cmd.arg("--fresh");
    }
    ctx.run(&mut cmd)?;
    Ok(())
}

pub fn base_build(preset: &str) -> std::process::Command {
    let mut cmd = std::process::Command::new("cmake");
    cmd.args(["--build", "--preset", preset]);
    cmd
}
pub fn base_conf(preset: &str) -> std::process::Command {
    let mut cmd = std::process::Command::new("cmake");
    cmd.args(["--preset", preset]);
    cmd
}
pub fn base_test(preset: &str) -> std::process::Command {
    let mut cmd = std::process::Command::new("ctest");
    cmd.args(["--preset", preset]);
    cmd
}
pub fn base_workflow(preset: &str) -> std::process::Command {
    let mut cmd = std::process::Command::new("cmake");
    cmd.args(["--workflow", "--preset", preset]);
    cmd
}

pub fn with_keep_going(
    mut cmd: std::process::Command,
    preset: &str,
) -> anyhow::Result<std::process::Command> {
    let generator = generator(preset).unwrap_or_else(|e| {
        warn!("Failed to detect CMake generator: {e}, defaulting to Unix Makefiles");
        "Unix Makefiles".to_string()
    });

    if generator == "Ninja" || generator == "Ninja Multi-Config" {
        cmd.args(["--", "-k0"]);
    } else if generator == "Unix Makefiles" {
        cmd.args(["--", "--keep-going"]);
    } else {
        anyhow::bail!("--keep-going only supported with {{Ninja, Unix Makefiles}} generators");
    }
    Ok(cmd)
}

/// The scaffold's CMakeLists.txt, pinned to the LIBRA release clibra was
/// built from.
pub fn cmakelists_template(name: &str) -> String {
    let full = env!("LIBRA_VERSION");
    let numeric = semver::Version::parse(full)
        .map(|v| format!("{}.{}.{}", v.major, v.minor, v.patch))
        .unwrap_or_else(|_| full.to_string());
    include_str!("templates/CMakeLists.txt")
        .replace("{{PROJECT_NAME}}", name)
        .replace("{{LIBRA_VERSION_NUMERIC}}", &numeric)
        .replace("{{LIBRA_VERSION}}", full)
}

/// CMakeUserPresets.json for a new project: the per-developer default preset
/// clibra uses when --preset isn't given (CMakePresets.json's vendor field is
/// deliberately ignored).
pub fn cmakeuserpresets_template() -> &'static str {
    "{\n    \"version\": 6,\n    \"vendor\": {\n        \"libra\": {\n            \"defaultConfigurePreset\": \"debug\"\n        }\n    }\n}\n"
}

/// Placeholder header and source so a fresh scaffold has something to build.
/// `name` is made into a C++ identifier for the namespace.
pub fn starter_sources(name: &str) -> (String, String) {
    let ident: String = name
        .chars()
        .map(|c| if c.is_ascii_alphanumeric() { c } else { '_' })
        .collect();
    let ident = if ident.starts_with(|c: char| c.is_ascii_digit()) {
        format!("_{ident}")
    } else {
        ident
    };
    let header = format!(
        "// Placeholder generated by clibra init; replace with your own API.\n\
         #pragma once\n\n\
         namespace {ident} {{\n\
         int answer();\n\
         }} // namespace {ident}\n"
    );
    let source = format!(
        "// Placeholder generated by clibra init; replace with your own code.\n\
         #include \"{name}/{name}.hpp\"\n\n\
         namespace {ident} {{\n\
         int answer() {{ return 42; }}\n\
         }} // namespace {ident}\n"
    );
    (header, source)
}

pub fn cmakepresets_template() -> &'static str {
    include_str!("templates/CMakePresets.json")
}
pub fn projectlocal_template() -> &'static str {
    include_str!("templates/project-local.cmake")
}
pub fn ensure_binary_dir(preset: &str) -> anyhow::Result<std::path::PathBuf> {
    let bdir = binary_dir(preset)
        .with_context(|| format!("Resolving binary directory for preset '{preset}'"))?;
    Ok(bdir)
}

pub fn ensure_configured(
    ctx: &runner::Context,
    preset: &str,
    bdir: &std::path::PathBuf,
    args: &ConfigureArgs,
) -> anyhow::Result<()> {
    let ignored_defines = bdir.exists()
        && !ctx.dry_run
        && !args.defines.is_empty()
        && !args.reconfigure
        && !args.fresh;

    anyhow::ensure!(
        !ignored_defines,
        "{} -D values given but build directory '{}' exists for preset\n\
{preset} and no --reconfigure; values will not be applied. This is probably\n\
 a configuration error.",
        args.defines.len(),
        bdir.display()
    );

    if args.reconfigure || args.fresh || !bdir.exists() {
        debug!("Begin reconfigure");
        reconf(ctx, preset, args.fresh, &args.defines)?;
    }
    Ok(())
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------
#[cfg(test)]
mod tests {
    use super::*;

    fn cwd() -> String {
        std::env::current_dir().unwrap().to_string_lossy().into_owned()
    }

    // -- expand_binary_dir --------------------------------------------------

    fn expand(raw: &str, preset: &str) -> std::path::PathBuf {
        expand_binary_dir(raw, preset).unwrap()
    }

    #[test]
    fn expand_preset_name() {
        assert_eq!(
            expand("build/${presetName}", "debug"),
            std::path::PathBuf::from("build/debug")
        );
    }

    #[test]
    fn expand_source_dir() {
        assert_eq!(
            expand("${sourceDir}/build", "p"),
            std::path::PathBuf::from(format!("{}/build", cwd()))
        );
    }

    #[test]
    fn expand_source_dir_name() {
        let name = std::env::current_dir()
            .unwrap()
            .file_name()
            .unwrap()
            .to_string_lossy()
            .into_owned();
        assert_eq!(
            expand("/tmp/${sourceDirName}-${presetName}", "p"),
            std::path::PathBuf::from(format!("/tmp/{name}-p"))
        );
    }

    #[test]
    fn expand_leaves_plain_paths_alone() {
        assert_eq!(expand("out", "p"), std::path::PathBuf::from("out"));
    }

    #[test]
    fn expand_env_macro() {
        let home = std::env::var("HOME").expect("HOME set");
        assert_eq!(
            expand("$env{HOME}/build", "p"),
            std::path::PathBuf::from(format!("{home}/build"))
        );
    }

    #[test]
    fn expand_unsupported_macro_is_an_error() {
        let e = expand_binary_dir("${sourceParentDir}/build", "p").unwrap_err();
        assert!(e.to_string().contains("sourceParentDir"), "{e}");
        assert!(expand_binary_dir("$penv{HOME}/b", "p").is_err());
    }

    // -- cache_value / cache_bool -------------------------------------------

    fn cache_dir(content: &str) -> tempfile::TempDir {
        let dir = tempfile::tempdir().unwrap();
        std::fs::write(dir.path().join("CMakeCache.txt"), content).unwrap();
        dir
    }

    #[test]
    fn cache_value_no_cache_is_none() {
        let dir = tempfile::tempdir().unwrap();
        assert_eq!(cache_value(dir.path(), "X").unwrap(), None);
    }

    #[test]
    fn cache_value_reads_typed_entry() {
        let dir = cache_dir("// comment\nLIBRA_TESTS:BOOL=ON\n");
        assert_eq!(cache_value(dir.path(), "LIBRA_TESTS").unwrap().as_deref(), Some("ON"));
    }

    #[test]
    fn cache_value_absent_variable_is_none() {
        let dir = cache_dir("OTHER:BOOL=ON\n");
        assert_eq!(cache_value(dir.path(), "LIBRA_TESTS").unwrap(), None);
    }

    #[test]
    fn cache_value_ignores_advanced_and_prefix_entries() {
        let dir = cache_dir(
            "LIBRA_TESTS-ADVANCED:INTERNAL=1\nLIBRA_TESTS_EXTRA:BOOL=OFF\nLIBRA_TESTS:BOOL=ON\n",
        );
        assert_eq!(cache_value(dir.path(), "LIBRA_TESTS").unwrap().as_deref(), Some("ON"));
    }

    #[test]
    fn cache_value_keeps_equals_in_value() {
        let dir = cache_dir("FLAGS:STRING=-DA=1 -DB=2\n");
        assert_eq!(
            cache_value(dir.path(), "FLAGS").unwrap().as_deref(),
            Some("-DA=1 -DB=2")
        );
    }

    #[test]
    fn cache_value_internal_entry() {
        let dir = cache_dir("CMAKE_GENERATOR:INTERNAL=Ninja\n");
        assert_eq!(
            cache_value(dir.path(), "CMAKE_GENERATOR").unwrap().as_deref(),
            Some("Ninja")
        );
    }

    #[test]
    fn cache_bool_truthiness_matches_cmake() {
        let cases = [
            ("ON", true),
            ("on", true),
            ("YES", true),
            ("TRUE", true),
            ("Y", true),
            ("1", true),
            ("2", true),
            ("0.5", true),
            ("OFF", false),
            ("NO", false),
            ("FALSE", false),
            ("N", false),
            ("0", false),
            ("", false),
            ("IGNORE", false),
            ("lcov-NOTFOUND", false),
        ];
        for (raw, expected) in cases {
            let dir = cache_dir(&format!("V:STRING={raw}\n"));
            assert_eq!(
                cache_bool(dir.path(), "V").unwrap(),
                Some(expected),
                "value {raw:?}"
            );
        }
    }

    #[test]
    fn cache_bool_absent_is_none() {
        let dir = cache_dir("OTHER:BOOL=ON\n");
        assert_eq!(cache_bool(dir.path(), "V").unwrap(), None);
    }

    // -- target_status ------------------------------------------------------

    fn targets_dir() -> tempfile::TempDir {
        let dir = tempfile::tempdir().unwrap();
        std::fs::write(
            dir.path().join("libra_targets.json"),
            r#"{"schema_version":1,"project":"p","targets":[
                {"name":"analyze","available":true,"category":"analysis"},
                {"name":"gcovr-check","available":false,
                 "unavailable_reason":"gcovr not found","category":"coverage"}
            ]}"#,
        )
        .unwrap();
        dir
    }

    #[test]
    fn target_status_available() {
        let dir = targets_dir();
        assert!(
            target_status("analyze", "p", &dir.path().to_path_buf()).unwrap()
                == TargetStatus::Available
        );
    }

    #[test]
    fn target_status_unavailable_with_reason() {
        let dir = targets_dir();
        assert!(
            target_status("gcovr-check", "p", &dir.path().to_path_buf()).unwrap()
                == TargetStatus::Unavailable("gcovr not found".to_string())
        );
    }

    #[test]
    fn target_status_unknown_target() {
        let dir = targets_dir();
        assert!(
            target_status("nope", "p", &dir.path().to_path_buf()).unwrap()
                == TargetStatus::Unavailable("Unknown".to_string())
        );
    }

    #[test]
    fn target_status_missing_build_dir_is_error() {
        let err = match target_status("analyze", "p", &std::path::PathBuf::from("/nonexistent/libra")) {
            Ok(_) => panic!("expected an error for a missing build dir"),
            Err(e) => e.to_string(),
        };
        assert!(err.contains("does not exist"), "{err}");
    }

    // -- templates ----------------------------------------------------------

    #[test]
    fn cmakelists_template_substitutes_name() {
        let t = cmakelists_template("myproj");
        assert!(t.contains("myproj"));
        assert!(!t.contains("{{PROJECT_NAME}}"));
    }

    #[test]
    fn cmakepresets_template_is_valid_json() {
        serde_json::from_str::<serde_json::Value>(cmakepresets_template()).unwrap();
    }
}
