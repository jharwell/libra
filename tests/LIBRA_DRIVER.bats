#!/usr/bin/env bats
#
# BATS tests for LIBRA_DRIVER. SELF (default) is exercised by every other
# suite; these cover forcing CONAN on the command line without Conan, which
# is how a Conan build looks to LIBRA when detection is bypassed.

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
}

@test "DRIVER: default is SELF" {
    test_dir=$(run_libra_cmake_test "cxx")

    assert_cache_value "$test_dir" "LIBRA_DRIVER" "SELF"
}

@test "DRIVER: CONAN is reported at configure time" {
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        -DLIBRA_DRIVER=CONAN
    assert_success
    assert_output --partial "using LIBRA_DRIVER=CONAN"
}

@test "DRIVER: CONAN skips LIBRA's packaging modules" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_DRIVER=CONAN)

    assert_target_absent "$test_dir" "uninstall"
}

@test "DRIVER: CONAN enables tests unless BUILD_TESTING=OFF" {
    test_dir=$(run_libra_testing_cmake_test -DLIBRA_DRIVER=CONAN)
    assert_target_exists "$test_dir" "unit-tests"

    test_dir=$(run_libra_testing_cmake_test -DLIBRA_DRIVER=CONAN -DBUILD_TESTING=OFF)
    assert_target_absent "$test_dir" "unit-tests"
}
