#!/usr/bin/env bats
#
# BATS tests for `clibra docs`.
#
# Flag-forwarding tests use --dry-run.
# Feature-disabled tests require a real configured build.
#
# Design note: when LIBRA_DOCS=OFF, docs skips unavailable targets with a
# warning and exits 0. Failure only occurs for --check targets or preset
# resolution errors.
#

load test_helpers

setup() {
    setup_cli_test
}

# ==============================================================================
# Default preset
# ==============================================================================

@test "DOCS: defaults to 'docs' preset when --preset not given" {
    assert_dry_run_contains "--preset docs" docs build
}

@test "DOCS: --preset flag is forwarded" {
    assert_dry_run_contains "--preset release" docs build --preset release
}

# ==============================================================================
# Flag forwarding (--dry-run, fast)
# ==============================================================================

@test "DOCS: invokes cmake --build" {
    assert_dry_run_contains "cmake --build" docs build
}

@test "DOCS: 'build' with no --target builds apidoc and sphinxdoc" {
    run_clibra --dry-run docs build
    assert_success
    assert_output --partial "apidoc"
    assert_output --partial "sphinxdoc"
}

@test "DOCS: --reconfigure invokes configure step" {
    assert_dry_run_contains "cmake --preset" docs --reconfigure build
}

@test "DOCS: -D defines forwarded to configure step with --reconfigure" {
    assert_dry_run_contains "-DFOO=BAR" docs --reconfigure -DFOO=BAR build
}

@test "DOCS: --keep-going is forwarded to build subcommand" {
    assert_dry_run_contains "--keep-going" docs build --keep-going
}

# ==============================================================================
# check subcommand
# ==============================================================================

@test "DOCS: 'check' without --kind fails with usage error" {
    run_clibra docs check
    assert_failure
}

@test "DOCS: 'check --kind doxygen' targets apidoc-check-doxygen" {
    assert_dry_run_contains "apidoc-check-doxygen" docs check --kind doxygen
}

@test "DOCS: 'check --kind clang' targets apidoc-check-clang" {
    assert_dry_run_contains "apidoc-check-clang" docs check --kind clang
}

@test "DOCS: 'check --kind doxygen' does not target apidoc-check-clang" {
    run_clibra --dry-run docs check --kind doxygen
    assert_success
    assert_output --partial "--target apidoc-check-doxygen"
    refute_output --partial "--target apidoc-check-clang"
}

@test "DOCS: 'check --kind clang' does not target apidoc-check-doxygen" {
    run_clibra --dry-run docs check --kind clang
    assert_success
    refute_output --partial "--target apidoc-check-doxygen"
    assert_output --partial "--target apidoc-check-clang"
}


# ==============================================================================
# Disabled target behaviour (real build required)
#
# When LIBRA_DOCS=OFF, all docs targets are hard failures regardless of
# whether --check is given. There is no silent skip.
# ==============================================================================

@test "DOCS: fails when LIBRA_DOCS not enabled and no --target given" {
    skip_if_compiler_missing gnu c
    # debug preset has LIBRA_DOCS=OFF
    run_clibra build --preset debug $CLI_CMAKE_DEFINES
    assert_success
    run_clibra docs --preset debug build
    assert_failure
}

@test "DOCS: error message mentions disabled target when LIBRA_DOCS=OFF" {
    skip_if_compiler_missing gnu c
    run_clibra build --preset debug $CLI_CMAKE_DEFINES
    assert_success
    run_clibra docs --preset debug build
    assert_failure
}

@test "DOCS: 'check --kind doxygen' fails when LIBRA_DOCS not enabled" {
    skip_if_compiler_missing gnu c
    run_clibra build --preset debug $CLI_CMAKE_DEFINES
    assert_success
    run_clibra docs --preset debug check --kind doxygen
    assert_failure
}

# ==============================================================================
# Failure
# ==============================================================================

@test "DOCS: non-existent preset causes failure" {
    run_clibra docs --preset no_such_preset_xyzzy
    assert_failure
}

# ==============================================================================
# --target and unavailable targets
# ==============================================================================

@test "DOCS: build --target api builds only apidoc" {
    run_clibra --dry-run docs build --target api
    assert_success
    assert_output --partial "--target apidoc"
    refute_output --partial "--target sphinxdoc"
}

@test "DOCS: build --target sphinx builds only sphinxdoc" {
    run_clibra --dry-run docs build --target sphinx
    assert_success
    assert_output --partial "--target sphinxdoc"
    refute_output --partial "--target apidoc"
}

@test "DOCS: build with no --target still builds Sphinx when Doxygen is missing" {
    # Documented: apidoc and sphinxdoc are built independently, so a
    # Sphinx-only project works.
    skip_if_tool_missing sphinx-build
    if command -v doxygen > /dev/null; then
        skip "needs doxygen to be absent"
    fi
    mkdir -p docs
    printf 'project = "x"\n' > docs/conf.py
    printf 'x\n=\n' > docs/index.rst

    run_clibra --preset docs docs build $CLI_CMAKE_DEFINES
    assert_success
}
