#!/usr/bin/env bats
#
# BATS tests for clibra with the Ninja generator, which is what `clibra init`
# produces. setup_cli_test rewrites the fixture's generator when
# LIBRA_TEST_GENERATOR is set, so the whole CLI suite can also be run this
# way:
#
#   LIBRA_TEST_GENERATOR=Ninja bats cli_*.bats

load test_helpers

setup() {
    skip_if_tool_missing ninja
    export LIBRA_TEST_GENERATOR=Ninja
    setup_cli_test
}

@test "NINJA: fixture is configured with Ninja" {
    run_clibra --preset debug build $CLI_CMAKE_DEFINES
    assert_success
    run grep -q '^CMAKE_GENERATOR:INTERNAL=Ninja$' build/debug/CMakeCache.txt
    assert_success
}

@test "NINJA: build --keep-going uses -k0 once configured" {
    run_clibra --preset debug build $CLI_CMAKE_DEFINES
    assert_success

    run_clibra --dry-run --preset debug build --keep-going
    assert_success
    assert_output --partial -- "-- -k0"
    refute_output --partial -- "--keep-going"
}

@test "NINJA: analyze --keep-going uses -k0 once configured" {
    # Red until the fixture declares project() before include(libra/project)
    # or LIBRA stops assuming a target named ${PROJECT_NAME} (report §2.4,
    # §5.2): the analyze preset cannot configure sample_cli.
    run_clibra --preset analyze build $CLI_CMAKE_DEFINES
    assert_success

    run_clibra --dry-run analyze --keep-going --preset analyze
    assert_success
    assert_output --partial -- "-- -k0"
}

@test "NINJA: docs --keep-going uses -k0 once configured" {
    run_clibra --preset docs build $CLI_CMAKE_DEFINES
    assert_success

    run_clibra --dry-run docs build --target api --keep-going --preset docs
    assert_success
    assert_output --partial -- "-- -k0"
}

@test "NINJA: --keep-going on a cold start uses the preset's generator" {
    # No build dir yet: the generator should come from the preset, not
    # default to Unix Makefiles.
    run_clibra --dry-run --preset debug build --keep-going
    assert_success
    assert_output --partial -- "-- -k0"
}

@test "NINJA: test runs ctest against a Ninja build" {
    run_clibra --preset debug test $CLI_CMAKE_DEFINES
    assert_success
}
