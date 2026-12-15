#!/usr/bin/env bats
#
# BATS tests for `clibra test`.
#
# Label mapping and flag forwarding use --dry-run.
# Cold-start test performs a real build against sample_cli.
#

load test_helpers

setup() {
    setup_cli_test
}

# ==============================================================================
# Flag forwarding (--dry-run, fast)
# ==============================================================================

@test "TEST: invokes ctest" {
    assert_dry_run_contains "ctest" test --preset debug
}

@test "TEST: passes --preset to ctest" {
    assert_dry_run_contains "--preset debug" test --preset debug
}

@test "TEST: --preset flag is forwarded to ctest" {
    assert_dry_run_contains "--preset release" test --preset release
}

@test "TEST: --parallel is forwarded to ctest" {
    assert_dry_run_contains "--parallel 2" test --parallel=2 --preset debug
}

@test "TEST: --stop-on-failure is forwarded to ctest" {
    assert_dry_run_contains "--stop-on-failure" test --stop-on-failure --preset debug
}

@test "TEST: --filter is forwarded as --tests-regex" {
    assert_dry_run_contains "--tests-regex mytest" test --filter=mytest --preset debug
}

@test "TEST: --rerun-failed is forwarded to ctest" {
    assert_dry_run_contains "--rerun-failed" test --rerun-failed --preset debug
}
@test "TEST: --valgrind is translated to ctest" {
    assert_dry_run_contains "-T memcheck" test --valgrind --preset debug
}
@test "TEST: --test-dir is translated to ctest" {
    assert_dry_run_contains "--test-dir" test --valgrind --preset debug
}

# ==============================================================================
# ctest label mapping
# ==============================================================================

@test "TEST: --type=unit passes -L unit to ctest" {
    assert_dry_run_contains "-L unit" test --type=unit --preset debug
}

@test "TEST: --type=integration passes -L integration to ctest" {
    assert_dry_run_contains "-L integration" test --type=integration --preset debug
}

@test "TEST: --type=regression passes -L regression to ctest" {
    assert_dry_run_contains "-L regression" test --type=regression --preset debug
}

@test "TEST: --type=all passes no -L flag to ctest" {
    run_clibra --dry-run test --type=all --preset debug
    assert_success
    refute_output --partial " -L "
}

@test "TEST: default type (no --type) passes no -L flag to ctest" {
    run_clibra --dry-run test --preset debug
    assert_success
    refute_output --partial " -L "
}

@test "TEST: -L unit and -L integration are separate flags not combined" {
    run_clibra --dry-run test --type=unit --preset debug
    assert_success
    assert_output --partial "-L unit"
    refute_output --partial "-Lunit"
}

# ==============================================================================
# --no-build
# ==============================================================================

@test "TEST: --no-build skips cmake --build invocation" {
    run_clibra --dry-run test --no-build --preset debug
    assert_success
    refute_output --partial "cmake --build"
}

@test "TEST: without --no-build cmake --build is invoked" {
    run_clibra --dry-run test --preset debug
    assert_success
    assert_output --partial "cmake --build"
}

# ==============================================================================
# --reconfigure
# ==============================================================================

@test "TEST: --reconfigure invokes configure step" {
    assert_dry_run_contains "cmake --preset" test --reconfigure --preset debug
}

@test "TEST: -D defines forwarded to configure step with --reconfigure" {
    assert_dry_run_contains "-DFOO=BAR" test --reconfigure -DFOO=BAR --preset debug
}

# ==============================================================================
# Feature gate — LIBRA_TESTS (real build required)
# ==============================================================================

@test "TEST: fails with clear error when LIBRA_TESTS not enabled in preset" {
    skip_if_compiler_missing gnu c
    # 'release' preset does not have LIBRA_TESTS=ON
    run_clibra build --preset release $CLI_CMAKE_DEFINES
    assert_success
    run_clibra test --preset release
    assert_failure
    assert_output --partial "LIBRA_TESTS"
}

@test "TEST: error message names the preset when LIBRA_TESTS disabled" {
    skip_if_compiler_missing gnu c
    run_clibra build --preset release $CLI_CMAKE_DEFINES
    assert_success
    run_clibra test --preset release
    assert_failure
    assert_output --partial "release"
}

@test "TEST: error message suggests fix when LIBRA_TESTS disabled" {
    skip_if_compiler_missing gnu c
    run_clibra build --preset release $CLI_CMAKE_DEFINES
    assert_success
    run_clibra test --preset release
    assert_failure
    assert_output --partial "LIBRA_TESTS=ON"
}

# ==============================================================================
# --preset is required (no per-command default)
# ==============================================================================

@test "TEST: fails with actionable error when no preset can be resolved" {
    # 'test' has no per-command default preset, unlike ci/analyze/coverage/docs
    python3 -c "
import json
with open('CMakePresets.json') as f: d = json.load(f)
d.pop('vendor', None)
print(json.dumps(d))
" > CMakePresets.json.tmp && mv CMakePresets.json.tmp CMakePresets.json
    rm -f CMakeUserPresets.json
    run_clibra test --dry-run
    assert_failure
    assert_output --partial "no preset"
}

# ==============================================================================
# Cold start (real cmake)
# ==============================================================================

@test "TEST: cold start configures and builds before running ctest" {
    skip_if_compiler_missing gnu c
    run_clibra test --preset debug $CLI_CMAKE_DEFINES
    assert_success
    assert_build_dir_exists "debug"
}

# ==============================================================================
# Failure
# ==============================================================================

@test "TEST: non-existent preset causes failure" {
    run_clibra test --preset no_such_preset_xyzzy
    assert_failure
}

# ==============================================================================
# --valgrind policies and --verbose
# ==============================================================================

# Usage: _valgrind_opts POLICY  -> prints the MemoryCheckCommandOptions value
_valgrind_opts() {
    run_clibra --dry-run --preset debug test "--valgrind=$1"
    assert_success
    grep -o 'MemoryCheckCommandOptions=[^+]*' <<< "$output" | head -1
}

@test "TEST: bare --valgrind means strict" {
    run_clibra --dry-run --preset debug test --valgrind
    assert_success
    assert_output --partial "--errors-for-leak-kinds=all"
    assert_output --partial "--error-exitcode=1"
}

@test "TEST: --valgrind=report never fails on findings" {
    run _valgrind_opts report
    assert_output --partial "--errors-for-leak-kinds=none"
    refute_output --partial "--error-exitcode"
}

@test "TEST: --valgrind=errors fails on errors, not leaks" {
    run _valgrind_opts errors
    assert_output --partial "--errors-for-leak-kinds=none"
    assert_output --partial "--error-exitcode=1"
}

@test "TEST: --valgrind=definite fails on definite and indirect leaks" {
    run _valgrind_opts definite
    assert_output --partial "--errors-for-leak-kinds=definite,indirect "
}

@test "TEST: --valgrind=leaks adds possible leaks" {
    run _valgrind_opts leaks
    assert_output --partial "--errors-for-leak-kinds=definite,indirect,possible"
}

@test "TEST: --valgrind=strict fails on all leak kinds" {
    run _valgrind_opts strict
    assert_output --partial "--errors-for-leak-kinds=all"
}

@test "TEST: --valgrind with an unknown policy is rejected" {
    run_clibra --dry-run --preset debug test --valgrind=bogus
    assert_failure
}

@test "TEST: --verbose is forwarded to build and ctest" {
    run_clibra --dry-run --preset debug test --verbose
    assert_success
    assert_output --regexp "cmake --build .*--verbose"
    assert_output --regexp "ctest .*--verbose"
}
