#!/usr/bin/env bats
#
# BATS tests for LIBRA_NO_PACKAGING: when ON, LIBRA does not load its
# packaging modules (components, install, deploy, uninstall) even for the
# top-level project.

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
}

@test "NO_PACKAGING: default creates the uninstall target" {
    test_dir=$(run_libra_cmake_test "cxx")

    assert_target_exists "$test_dir" "uninstall"
}

@test "NO_PACKAGING: ON does not create the uninstall target" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_PACKAGING=ON)

    assert_target_absent "$test_dir" "uninstall"
}

@test "NO_PACKAGING: ON reports that packaging is disabled" {
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        -DLIBRA_NO_PACKAGING=ON
    assert_success
    assert_output --partial "Disable packaging capabilities"
}

@test "NO_PACKAGING: ON leaves libra_install_* undefined" {
    # With add_subdirectory, LIBRA's own CMakeLists.txt has already loaded the
    # packaging modules (CMake functions are global), so they're defined
    # whatever this project sets.
    if [[ "$LIBRA_CONSUME_MODE" == "add_subdirectory" ]]; then
        skip "LIBRA's CMakeLists.txt defines them in add_subdirectory mode"
    fi
    run libra_try_configure sample_keywords cxx -DLIBRA_NO_PACKAGING=ON
    assert_failure
    assert_output --partial "libra_configure_exports"
}
