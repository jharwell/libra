#!/usr/bin/env bats
#
# BATS tests for `clibra abi`.
#
# Flag-forwarding tests use --dry-run. The fixture has no "abi" preset and
# real ABI targets need libabigail and a shared library, so the only real run
# checks the LIBRA_ABI gate.

load test_helpers

setup() {
    setup_cli_test
}

@test "ABI: dump defaults to the 'abi' preset" {
    assert_dry_run_contains "cmake --build --preset abi" abi dump
}

@test "ABI: dump targets abi-dump" {
    assert_dry_run_contains "--target abi-dump" abi dump
}

@test "ABI: check targets abi-check" {
    assert_dry_run_contains "--target abi-check" abi check
}

@test "ABI: --preset is forwarded" {
    assert_dry_run_contains "cmake --build --preset debug" --preset debug abi check
}

@test "ABI: cold start configures first" {
    assert_dry_run_contains "cmake --preset abi" abi dump
}

@test "ABI: -D defines forwarded to configure step with --reconfigure" {
    assert_dry_run_contains "-DLIBRA_ABI=ON" abi dump --reconfigure -DLIBRA_ABI=ON
}

@test "ABI: --keep-going is forwarded" {
    assert_dry_run_contains "--keep-going" abi dump --keep-going
}

@test "ABI: dump --target <lib> builds that library's dump target" {
    # LIBRA creates abi-dump-<lib> per library; --target names the library.
    run_clibra --dry-run abi --target sample_cli dump
    assert_success
    assert_output --partial "--target abi-dump-sample_cli"
}

@test "ABI: check --target <lib> builds that library's check target" {
    run_clibra --dry-run abi --target sample_cli check
    assert_success
    assert_output --partial "--target abi-check-sample_cli"
}

@test "ABI: fails with clear error when LIBRA_ABI not enabled in preset" {
    run_clibra --preset debug abi dump $CLI_CMAKE_DEFINES
    assert_failure
    assert_output --partial "LIBRA_ABI"
}
