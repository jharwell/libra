#!/usr/bin/env bats
#
# BATS tests for the help-targets build target (help_targets.cmake,
# help.cmake). Existing suites only check that features register themselves;
# this runs the target.

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
}

@test "HELP_TARGETS: target runs and lists LIBRA targets" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ANALYSIS=ON)

    run build_target "$test_dir" help-targets
    assert_success
    assert_output --partial "analyze"
}
