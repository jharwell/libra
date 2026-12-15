#!/usr/bin/env bats
#
# BATS tests for `clibra init`, and for the project it scaffolds.
#
# The scaffolded CMakeLists.txt fetches LIBRA (and CPM itself) from the
# network. _localize_libra replaces that block with this checkout's cmake/
# directory, so the tests run offline against the LIBRA under test, and
# changes nothing else in the generated files.

load test_helpers

setup() {
    setup_cli_test
    PROJ="$BATS_TEST_TMPDIR/proj"
    mkdir -p "$PROJ"
    cd "$PROJ"
}

# Run `clibra init` in $PROJ; extra args are passed through.
_scaffold() {
    run_clibra init --name myproj "$@"
    assert_success
}

# Swap the CPM/download block for a module path to this LIBRA checkout.
_localize_libra() {
    python3 -I - "$PROJ/CMakeLists.txt" "$LIBRA_TESTS_DIR/../cmake" <<'PY'
import sys
path, cmake_dir = sys.argv[1], sys.argv[2]
text = open(path).read()
start = text.index("if(NOT EXISTS ${CMAKE_CURRENT_BINARY_DIR}/cmake/CPM.cmake)")
end = text.index("include(libra/version)")
text = (text[:start] + f'list(APPEND CMAKE_MODULE_PATH "{cmake_dir}")\n'
        + text[end:])
open(path, "w").write(text)
PY
}

# Print the configure preset names in $PROJ/CMakePresets.json.
_configure_presets() {
    python3 -I -c 'import json,sys
for p in json.load(open(sys.argv[1]))["configurePresets"]:
    print(p["name"])' "$PROJ/CMakePresets.json"
}

# ==============================================================================
# The init command itself
# ==============================================================================

@test "INIT: writes the scaffold files and directories" {
    _scaffold

    assert_file_exists CMakeLists.txt
    assert_file_exists CMakePresets.json
    assert_file_exists cmake/project-local.cmake
    for d in src include docs tests; do
        assert_dir_exists "$d"
    done
}

@test "INIT: --name is substituted into CMakeLists.txt" {
    _scaffold

    run grep -c '{{PROJECT_NAME}}' CMakeLists.txt
    assert_output "0"
    run grep -q 'myproj' CMakeLists.txt
    assert_success
}

@test "INIT: --dry-run writes nothing" {
    run_clibra --dry-run init --name myproj
    assert_success

    run ls -A "$PROJ"
    assert_output ""
}

@test "INIT: existing files are kept without --force" {
    echo "# mine" > CMakeLists.txt
    _scaffold

    run cat CMakeLists.txt
    assert_output "# mine"
}

@test "INIT: --force overwrites existing files" {
    echo "# mine" > CMakeLists.txt
    _scaffold --force

    run grep -q 'myproj' CMakeLists.txt
    assert_success
}

@test "INIT: --dry-run --force leaves existing files alone" {
    echo "# mine" > CMakeLists.txt
    run_clibra --dry-run init --name myproj --force
    assert_success

    run cat CMakeLists.txt
    assert_output "# mine"
}

# ==============================================================================
# The generated presets
# ==============================================================================

@test "INIT: generated presets are valid and cmake accepts them" {
    _scaffold

    run cmake --list-presets=all
    assert_success
}

@test "INIT: every build/test preset names an existing configure preset" {
    _scaffold

    run python3 -I -c 'import json,sys
d = json.load(open(sys.argv[1]))
names = {p["name"] for p in d["configurePresets"]}
bad = [(kind, p["name"]) for kind in ("buildPresets", "testPresets")
       for p in d.get(kind, []) if p.get("configurePreset") not in names]
print(bad); sys.exit(1 if bad else 0)' CMakePresets.json
    assert_success
}

@test "INIT: commands without a per-command default find a preset" {
    # The default is set in CMakePresets.json, which clibra ignores by
    # design; it must be somewhere clibra reads.
    _scaffold

    run_clibra --dry-run build
    assert_success
    assert_output --partial "cmake --build --preset"
}

@test "INIT: analyze default preset exists" {
    _scaffold
    run _configure_presets
    assert_line "analyze"
}

@test "INIT: coverage default preset exists" {
    _scaffold
    run _configure_presets
    assert_line "coverage"
}

@test "INIT: docs default preset exists" {
    _scaffold
    run _configure_presets
    assert_line "docs"
}

@test "INIT: ci default preset exists" {
    _scaffold
    run _configure_presets
    assert_line "ci"
}

@test "INIT: format default preset exists" {
    _scaffold
    run _configure_presets
    assert_line "format"
}

@test "INIT: abi default preset exists" {
    _scaffold
    run _configure_presets
    assert_line "abi"
}

@test "INIT: valgrind preset uses LIBRA_VALGRIND_COMPAT" {
    _scaffold

    run grep -c '"LIBRA_VALGRIND"' CMakePresets.json
    assert_output "0"
    run grep -q '"LIBRA_VALGRIND_COMPAT"' CMakePresets.json
    assert_success
}

@test "INIT: only LIBRA cache variables that exist are set" {
    # Every LIBRA_* name in the presets must be one LIBRA declares.
    _scaffold

    local name unknown=()
    for name in $(grep -o '"LIBRA_[A-Z0-9_]*"' CMakePresets.json | tr -d '"' | sort -u); do
        grep -rqw -- "$name" "$LIBRA_TESTS_DIR/../cmake" || unknown+=("$name")
    done
    run echo "${unknown[@]}"
    assert_output ""
}

# ==============================================================================
# The generated project
# ==============================================================================

@test "INIT: CMakeLists.txt calls cmake_minimum_required first" {
    # CMake 4 refuses to configure a top-level project without it.
    _scaffold

    run sed -n '/^[^#]/{p;q}' CMakeLists.txt
    assert_output --regexp '^cmake_minimum_required'
}

@test "INIT: fresh scaffold configures and builds" {
    _scaffold
    _localize_libra

    run_clibra build --preset debug
    assert_success
}

@test "INIT: scaffold with a source and a unit test builds and passes tests" {
    _scaffold
    _localize_libra
    echo 'int myproj_answer() { return 42; }' > src/answer.cpp
    echo 'int main() { return 0; }' > tests/answer-utest.cpp

    run_clibra build --preset debug
    assert_success
    run_clibra test --preset debug
    assert_success
    assert_output --partial "100% tests passed"
}
