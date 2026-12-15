#!/usr/bin/env bats
#
# BATS tests for the target-declaration API in cmake/libra/targets.cmake:
#
#   libra_add_library / libra_add_executable  -- keyword-form error paths
#   libra_get_targets / libra_target_registered -- target registry queries
#
# Positive use of both declaration forms is covered indirectly by every other
# suite (sample_build_info uses the positional form, sample_keywords the
# keyword form). This file covers the error paths and the query functions,
# which nothing else exercises.
#
# Sample project: sample_keywords, switched via LIBRA_TEST_* cache variables
# (see sample_keywords/cmake/project-local.cmake).

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
}

@test "TARGETS: libra_add_library(NAME) without a value is an error" {
    run libra_try_configure sample_keywords cxx -DLIBRA_TEST_MISSING_NAME=LIBRARY
    assert_failure
    assert_output --partial "libra_add_library: NAME missing"
}

@test "TARGETS: libra_add_executable(NAME) without a value is an error" {
    run libra_try_configure sample_keywords cxx -DLIBRA_TEST_MISSING_NAME=EXECUTABLE
    assert_failure
    assert_output --partial "libra_add_executable: NAME missing"
}

@test "TARGETS: libra_get_targets and libra_target_registered report registered targets" {
    # The assertions live in project-local.cmake; configure fails if any of
    # them does not hold.
    run libra_try_configure sample_keywords cxx -DLIBRA_TEST_TARGET_QUERIES=ON
    assert_success
}
