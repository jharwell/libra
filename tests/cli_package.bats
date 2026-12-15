#!/usr/bin/env bats
#
# BATS tests for `clibra package`. All use --dry-run: the fixture does not
# call libra_configure_cpack(), so it has no package target.

load test_helpers

setup() {
    setup_cli_test
}

@test "PACKAGE: targets the package target" {
    assert_dry_run_contains "--target package" --preset release package
}

@test "PACKAGE: --preset is forwarded" {
    assert_dry_run_contains "cmake --build --preset release" --preset release package
}

@test "PACKAGE: cold start configures first" {
    assert_dry_run_contains "cmake --preset release" --preset release package
}

@test "PACKAGE: -D defines forwarded to configure step with --reconfigure" {
    assert_dry_run_contains "-DFOO=1" --preset release package --reconfigure -DFOO=1
}

@test "PACKAGE: --fresh passes --fresh to configure" {
    assert_dry_run_contains "--fresh" --preset release package --fresh
}

@test "PACKAGE: has no per-command default preset" {
    run_clibra --dry-run package
    assert_failure
    assert_output --partial "no preset specified"
}

@test "PACKAGE: fails outside a project root" {
    cd "$BATS_TEST_TMPDIR"
    run_clibra --dry-run --preset release package
    assert_failure
}
