// SPDX-License-Identifier: MIT
// Copyright 2026 John Harwell, All rights reserved.
/*!
 * Integration with and handling of CMake presets.
 */

// Imports
use log::{debug, trace};

// ---------------------------------------------------------------------------
// Private API
// ---------------------------------------------------------------------------

/// Load configure presets from the CMake{Presets,UserPresets}.json files in
/// the specified directory and merge them. This is required when walking the
/// inheritance chain to resolve fields, because the chain can span both files,
/// and searching in each individually gives wrong results.
///
/// Presets files that `include` others are an error: clibra would otherwise
/// resolve values from an incomplete set of presets.
fn load_configure_presets(dir: &std::path::PathBuf) -> anyhow::Result<Vec<serde_json::Value>> {
    let mut all_presets = Vec::new();

    for filename in &["CMakePresets.json", "CMakeUserPresets.json"] {
        let path = dir.join(filename);
        if !path.exists() {
            continue;
        }
        let content = std::fs::read_to_string(&path)?;
        let value: serde_json::Value = serde_json::from_str(&content)
            .map_err(|e| anyhow::anyhow!("{}: invalid JSON: {e}", path.display()))?;

        anyhow::ensure!(
            value.get("include").is_none(),
            "{}: presets 'include' isn't supported by clibra yet",
            path.display()
        );

        if let Some(presets) = value.get("configurePresets").and_then(|a| a.as_array()) {
            all_presets.extend(presets.iter().cloned());
        }
    }

    Ok(all_presets)
}

fn find_preset<'a>(presets: &'a [serde_json::Value], name: &str) -> Option<&'a serde_json::Value> {
    presets
        .iter()
        .find(|p| p.get("name").and_then(|n| n.as_str()) == Some(name))
}

fn parents(preset: &serde_json::Value) -> Vec<String> {
    match preset.get("inherits") {
        Some(serde_json::Value::String(s)) => vec![s.clone()],
        Some(serde_json::Value::Array(arr)) => arr
            .iter()
            .filter_map(|p| p.as_str().map(str::to_owned))
            .collect(),
        _ => vec![],
    }
}

/// The presets a preset's values come from, highest priority first: the
/// preset itself, then each parent's whole chain in `inherits` order. That's
/// CMake's rule; a breadth-first walk would let a later parent beat an earlier
/// parent's ancestors. Unknown names are skipped; cycles terminate.
fn inheritance_chain<'a>(
    presets: &'a [serde_json::Value],
    preset_name: &str,
) -> Vec<&'a serde_json::Value> {
    fn visit<'a>(
        presets: &'a [serde_json::Value],
        name: &str,
        visited: &mut std::collections::HashSet<String>,
        out: &mut Vec<&'a serde_json::Value>,
    ) {
        if !visited.insert(name.to_string()) {
            return;
        }
        let Some(preset) = find_preset(presets, name) else {
            trace!("{} does not exist in configure preset list", name);
            return;
        };
        out.push(preset);
        for parent in parents(preset) {
            visit(presets, &parent, visited, out);
        }
    }
    let mut out = Vec::new();
    visit(presets, preset_name, &mut std::collections::HashSet::new(), &mut out);
    out
}

// Public API

/// Die with an actionable message if the project structure is not usable.
pub fn ensure_project_root(ctx: &crate::runner::Context) -> anyhow::Result<()> {
    anyhow::ensure!(
        std::path::Path::new("CMakeLists.txt").exists(),
        "No CMakeLists.txt found. Run clibra from the project root."
    );
    debug!("CMakelists.txt found");
    let has_presets = std::path::Path::new("CMakePresets.json").exists()
        || std::path::Path::new("CMakeUserPresets.json").exists();

    anyhow::ensure!(
        has_presets || ctx.preset.is_some(),
        "no CMakePresets.json or CMakeUserPresets.json found.\n\
         clibra requires CMake presets to function. Options:\n\
           - Create CMakePresets.json manually\n\
           - Use 'clibra init' to scaffold a full preset hierarchy"
    );
    debug!("CMakelists.txt and one of {{CMakePresets.json,CMakeUserPresets}} found");
    Ok(())
}

/// Resolve a preset name or return an actionable error.
///
/// Priority: --preset flag > CMakeUserPresets.json vendor field
///           (`vendor.libra.defaultConfigurePreset`) > per-subcommand
///           default > die. A vendor field in CMakePresets.json is ignored:
///           the default preset is a per-developer choice.
pub fn resolve(ctx: &crate::runner::Context, default: Option<&str>) -> anyhow::Result<String> {
    let preset = if let Some(preset) = &ctx.preset {
        debug!("Preset={} resolved via --preset", preset);
        preset.clone()
    } else if let Some(preset) = has_preset(
        "CMakeUserPresets.json",
        "vendor.libra.defaultConfigurePreset",
    )? {
        debug!("Preset={} resolved via CMakeUserPresets.json", preset);
        preset
    } else if let Some(d) = default {
        debug!("Preset resolved via default={}", default.unwrap());
        d.to_string()
    } else {
        anyhow::bail!(
            "no preset specified and no defaultConfigurePreset found.\n\
             Options:\n\
               - Pass --preset=<n> explicitly\n\
               - Add vendor.libra.defaultConfigurePreset to CMakeUserPresets.json\n\
               - Use 'clibra preset default <n>'"
        );
    };

    Ok(preset)
}

/// Read <preset> from a preset file, if present.
///
/// Returns Ok(None) if the file doesn't exist or the field is absent.
/// Returns Err if the file exists but is not valid JSON.
pub fn has_preset(path: &str, preset: &str) -> anyhow::Result<Option<String>> {
    let p = std::path::Path::new(path);
    if !p.exists() {
        return Ok(None);
    }

    let content = std::fs::read_to_string(p)?;
    let value: serde_json::Value =
        serde_json::from_str(&content).map_err(|e| anyhow::anyhow!("{path}: invalid JSON: {e}"))?;

    let mut current = &value;
    for component in preset.split(".") {
        match current.get(component) {
            Some(v) => current = v,
            None => return Ok(None),
        }
    }
    let result = current.as_str().map(str::to_owned);
    Ok(result)
}

/// Read a field from a configure preset.
///
/// If the preset exists, but `field` isn't found in it, walk the inheritance
/// chain until you find a parent element which does contain it, or you run out
/// of parent elements.
///
/// # Arguments
///
/// * `dir` - Directory name to search for the the preset files.
///
/// * `preset_name` - The name of the preset to lookup.
///
/// * `field` - The field within the preset to lookup.
///
pub fn read_configure_preset_field(
    dir: std::path::PathBuf,
    preset_name: &str,
    field: &str,
) -> anyhow::Result<Option<String>> {
    let presets = load_configure_presets(&dir)?;
    if presets.is_empty() {
        trace!("No preset JSON files found in {:?}", &dir);
        return Ok(None);
    }
    debug!("Walking presets JSON to resolve {}.{}", preset_name, field);

    for preset in inheritance_chain(&presets, preset_name) {
        if let Some(val) = preset.get(field).and_then(|v| v.as_str()) {
            trace!(
                "Found {}.{}={}",
                preset["name"].as_str().unwrap_or_default(),
                field,
                val
            );
            return Ok(Some(val.to_owned()));
        }
    }
    debug!("{}.{} not found", preset_name, field);
    Ok(None)
}

/// Whether a configure preset with this name exists in the project's preset
/// files (includes followed).
pub fn configure_preset_exists(dir: std::path::PathBuf, preset_name: &str) -> anyhow::Result<bool> {
    let presets = load_configure_presets(&dir)?;
    Ok(find_preset(&presets, preset_name).is_some())
}

/// Get all cache variables for a configure preset.
///
/// Walk inheritance chain up to root to collect all parent fields.
///
/// # Arguments
///
/// * `dir` - Directory name to search for the the preset files.
///
/// * `preset_name` - The name of the preset to enumerate.
///
pub fn configure_preset_enumerate(
    dir: std::path::PathBuf,
    preset_name: &str,
) -> anyhow::Result<Option<serde_json::Map<String, serde_json::Value>>> {
    let presets = load_configure_presets(&dir)?;
    if presets.is_empty() {
        trace!("No preset JSON files found in {:?}", dir);
        return Ok(None);
    }
    debug!(
        "Walking presets {{CMake,CMakeUser}}Presets.json to enumerate {}",
        preset_name
    );

    let mut ret = serde_json::Map::new();
    for preset in inheritance_chain(&presets, preset_name) {
        if let Some(serde_json::Value::Object(vars)) = preset.get("cacheVariables") {
            for (k, v) in vars {
                // The chain is in priority order, so the first writer wins.
                ret.entry(k.clone()).or_insert_with(|| v.clone());
            }
        }
    }

    if ret.is_empty() {
        debug!("{} has no cache variables", preset_name);
        Ok(None)
    } else {
        Ok(Some(ret))
    }
}

pub fn workflow_preset_exists(path: &str, preset_name: &str) -> anyhow::Result<bool> {
    let p = std::path::Path::new(path);
    if !p.exists() {
        return Ok(false);
    }

    let content = std::fs::read_to_string(p)?;
    let value: serde_json::Value =
        serde_json::from_str(&content).map_err(|e| anyhow::anyhow!("{path}: invalid JSON: {e}"))?;

    let exists = value
        .get("workflowPresets")
        .and_then(|a| a.as_array())
        .map_or(false, |presets| {
            presets
                .iter()
                .any(|p| p.get("name").and_then(|n| n.as_str()) == Some(preset_name))
        });

    Ok(exists)
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------
#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    /// Write CMakePresets.json (and optionally CMakeUserPresets.json) into a
    /// fresh temp dir. Each argument is the full JSON document.
    fn presets_dir(
        project: Option<serde_json::Value>,
        user: Option<serde_json::Value>,
    ) -> tempfile::TempDir {
        let dir = tempfile::tempdir().unwrap();
        if let Some(p) = project {
            std::fs::write(dir.path().join("CMakePresets.json"), p.to_string()).unwrap();
        }
        if let Some(u) = user {
            std::fs::write(dir.path().join("CMakeUserPresets.json"), u.to_string()).unwrap();
        }
        dir
    }

    fn configure(presets: serde_json::Value) -> serde_json::Value {
        json!({ "version": 6, "configurePresets": presets })
    }

    fn field(dir: &tempfile::TempDir, preset: &str, f: &str) -> Option<String> {
        read_configure_preset_field(dir.path().to_path_buf(), preset, f).unwrap()
    }

    fn cache_vars(dir: &tempfile::TempDir, preset: &str) -> serde_json::Map<String, serde_json::Value> {
        configure_preset_enumerate(dir.path().to_path_buf(), preset)
            .unwrap()
            .unwrap_or_default()
    }

    // -- read_configure_preset_field ----------------------------------------

    #[test]
    fn field_no_preset_files_is_none() {
        let dir = presets_dir(None, None);
        assert_eq!(field(&dir, "debug", "binaryDir"), None);
    }

    #[test]
    fn field_unknown_preset_is_none() {
        let dir = presets_dir(Some(configure(json!([{"name": "a", "binaryDir": "x"}]))), None);
        assert_eq!(field(&dir, "nope", "binaryDir"), None);
    }

    #[test]
    fn field_on_the_preset_itself() {
        let dir = presets_dir(Some(configure(json!([{"name": "a", "binaryDir": "x"}]))), None);
        assert_eq!(field(&dir, "a", "binaryDir").as_deref(), Some("x"));
    }

    #[test]
    fn field_inherited_from_string_parent() {
        let dir = presets_dir(
            Some(configure(json!([
                {"name": "base", "binaryDir": "from-base"},
                {"name": "child", "inherits": "base"}
            ]))),
            None,
        );
        assert_eq!(field(&dir, "child", "binaryDir").as_deref(), Some("from-base"));
    }

    #[test]
    fn field_child_overrides_parent() {
        let dir = presets_dir(
            Some(configure(json!([
                {"name": "base", "binaryDir": "from-base"},
                {"name": "child", "inherits": "base", "binaryDir": "from-child"}
            ]))),
            None,
        );
        assert_eq!(field(&dir, "child", "binaryDir").as_deref(), Some("from-child"));
    }

    #[test]
    fn field_first_listed_parent_wins() {
        let dir = presets_dir(
            Some(configure(json!([
                {"name": "p1", "binaryDir": "from-p1"},
                {"name": "p2", "binaryDir": "from-p2"},
                {"name": "child", "inherits": ["p1", "p2"]}
            ]))),
            None,
        );
        assert_eq!(field(&dir, "child", "binaryDir").as_deref(), Some("from-p1"));
    }

    /// CMake searches each parent's whole chain before the next parent, so a
    /// value p1 inherits from gp beats a value set directly on p2.
    #[test]
    fn field_earlier_parent_chain_beats_later_parent() {
        let dir = presets_dir(
            Some(configure(json!([
                {"name": "gp", "binaryDir": "from-gp"},
                {"name": "p1", "inherits": "gp"},
                {"name": "p2", "binaryDir": "from-p2"},
                {"name": "child", "inherits": ["p1", "p2"]}
            ]))),
            None,
        );
        assert_eq!(field(&dir, "child", "binaryDir").as_deref(), Some("from-gp"));
    }

    #[test]
    fn field_circular_inheritance_terminates() {
        let dir = presets_dir(
            Some(configure(json!([
                {"name": "a", "inherits": "b"},
                {"name": "b", "inherits": "a"}
            ]))),
            None,
        );
        assert_eq!(field(&dir, "a", "binaryDir"), None);
    }

    #[test]
    fn field_chain_spans_user_and_project_files() {
        let dir = presets_dir(
            Some(configure(json!([{"name": "base", "binaryDir": "from-project"}]))),
            Some(configure(json!([{"name": "mine", "inherits": "base"}]))),
        );
        assert_eq!(field(&dir, "mine", "binaryDir").as_deref(), Some("from-project"));
    }

    #[test]
    fn field_non_string_value_is_none() {
        let dir = presets_dir(Some(configure(json!([{"name": "a", "binaryDir": 3}]))), None);
        assert_eq!(field(&dir, "a", "binaryDir"), None);
    }

    #[test]
    fn field_invalid_json_is_error() {
        let dir = tempfile::tempdir().unwrap();
        std::fs::write(dir.path().join("CMakePresets.json"), "{ not json").unwrap();
        let err = read_configure_preset_field(dir.path().to_path_buf(), "a", "binaryDir")
            .unwrap_err()
            .to_string();
        assert!(err.contains("invalid JSON"), "{err}");
    }

    /// Presets v4+ can pull presets from other files via `include`; clibra
    /// doesn't follow it yet, so it must say so instead of resolving from an
    /// incomplete set.
    #[test]
    fn include_is_an_error() {
        let dir = presets_dir(
            Some(json!({
                "version": 6,
                "include": ["more/presets.json"],
                "configurePresets": [{"name": "child", "inherits": "included"}]
            })),
            None,
        );
        let err = read_configure_preset_field(dir.path().to_path_buf(), "child", "binaryDir")
            .unwrap_err()
            .to_string();
        assert!(err.contains("include"), "{err}");
    }

    // -- configure_preset_enumerate -----------------------------------------

    #[test]
    fn enumerate_no_preset_files_is_none() {
        let dir = presets_dir(None, None);
        assert!(configure_preset_enumerate(dir.path().to_path_buf(), "a")
            .unwrap()
            .is_none());
    }

    #[test]
    fn enumerate_merges_chain_child_wins() {
        let dir = presets_dir(
            Some(configure(json!([
                {"name": "base", "cacheVariables": {"A": "base", "B": "base"}},
                {"name": "child", "inherits": "base", "cacheVariables": {"A": "child"}}
            ]))),
            None,
        );
        let vars = cache_vars(&dir, "child");
        assert_eq!(vars["A"], "child");
        assert_eq!(vars["B"], "base");
    }

    #[test]
    fn enumerate_keeps_non_string_values() {
        let dir = presets_dir(
            Some(configure(json!([
                {"name": "a", "cacheVariables": {"X": {"type": "BOOL", "value": "ON"}}}
            ]))),
            None,
        );
        assert_eq!(cache_vars(&dir, "a")["X"]["value"], "ON");
    }

    /// Same precedence rule as `field_earlier_parent_chain_beats_later_parent`.
    #[test]
    fn enumerate_earlier_parent_chain_beats_later_parent() {
        let dir = presets_dir(
            Some(configure(json!([
                {"name": "gp", "cacheVariables": {"X": "grandparent"}},
                {"name": "p1", "inherits": "gp"},
                {"name": "p2", "cacheVariables": {"X": "p2"}},
                {"name": "child", "inherits": ["p1", "p2"]}
            ]))),
            None,
        );
        assert_eq!(cache_vars(&dir, "child")["X"], "grandparent");
    }

    #[test]
    fn enumerate_circular_inheritance_terminates() {
        let dir = presets_dir(
            Some(configure(json!([
                {"name": "a", "inherits": "b", "cacheVariables": {"A": "1"}},
                {"name": "b", "inherits": "a", "cacheVariables": {"B": "1"}}
            ]))),
            None,
        );
        let vars = cache_vars(&dir, "a");
        assert_eq!(vars.len(), 2);
    }

    // -- has_preset ---------------------------------------------------------

    fn json_file(content: &str) -> (tempfile::TempDir, String) {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("p.json");
        std::fs::write(&path, content).unwrap();
        (dir, path.to_string_lossy().into_owned())
    }

    #[test]
    fn has_preset_reads_dotted_path() {
        let (_d, p) = json_file(r#"{"vendor":{"libra":{"defaultConfigurePreset":"dev"}}}"#);
        assert_eq!(
            has_preset(&p, "vendor.libra.defaultConfigurePreset").unwrap().as_deref(),
            Some("dev")
        );
    }

    #[test]
    fn has_preset_missing_component_is_none() {
        let (_d, p) = json_file(r#"{"vendor":{"other":{}}}"#);
        assert_eq!(has_preset(&p, "vendor.libra.defaultConfigurePreset").unwrap(), None);
    }

    #[test]
    fn has_preset_non_string_leaf_is_none() {
        let (_d, p) = json_file(r#"{"vendor":{"libra":{"defaultConfigurePreset":1}}}"#);
        assert_eq!(has_preset(&p, "vendor.libra.defaultConfigurePreset").unwrap(), None);
    }

    #[test]
    fn has_preset_missing_file_is_none() {
        assert_eq!(has_preset("/nonexistent/libra/p.json", "a").unwrap(), None);
    }

    #[test]
    fn has_preset_invalid_json_is_error() {
        let (_d, p) = json_file("{");
        assert!(has_preset(&p, "a").is_err());
    }

    // -- workflow_preset_exists ---------------------------------------------

    #[test]
    fn workflow_preset_exists_cases() {
        let (_d, p) = json_file(r#"{"workflowPresets":[{"name":"ci"}]}"#);
        assert!(workflow_preset_exists(&p, "ci").unwrap());
        assert!(!workflow_preset_exists(&p, "other").unwrap());

        let (_d2, p2) = json_file(r#"{"configurePresets":[]}"#);
        assert!(!workflow_preset_exists(&p2, "ci").unwrap());

        assert!(!workflow_preset_exists("/nonexistent/libra/p.json", "ci").unwrap());

        let (_d3, p3) = json_file("[");
        assert!(workflow_preset_exists(&p3, "ci").is_err());
    }

    // -- resolve ------------------------------------------------------------

    #[test]
    fn resolve_explicit_preset_wins_over_default() {
        let ctx = crate::runner::Context {
            preset: Some("explicit".to_string()),
            dry_run: true,
        };
        assert_eq!(resolve(&ctx, Some("fallback")).unwrap(), "explicit");
    }
}
