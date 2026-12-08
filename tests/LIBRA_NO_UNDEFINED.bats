#!/usr/bin/env bats
#
# BATS tests for LIBRA_NO_UNDEFINED
#
# LIBRA_NO_UNDEFINED links the project's SHARED libraries with -Wl,-z,defs, so
# a library which uses a symbol none of its dependencies define fails to link
# instead of failing at load time. Skipped with LIBRA_SAN, since sanitizer
# runtimes leave symbols undefined in shared libraries by design. MODULE
# libraries (plugins) are not affected, since they resolve symbols from their
# host.
#
# sample_abi with LIBRA_TEST_UNDEFINED=ON builds a library calling a function
# nothing defines.
#

load test_helpers

setup() {
    setup_libra_test
}

# configure_sample [CMAKE_OPTIONS...]
#
# Configure sample_abi. Prints the build directory.
configure_sample() {
    run_libra_cmake_sample_test "sample_abi" -DLIBRA_SOVERSION=1 "$@"
}

@test "NO_UNDEFINED: Default (OFF) links a library with undefined symbols" {
    test_dir=$(configure_sample -DLIBRA_TEST_UNDEFINED=ON)
    run cmake --build "$test_dir"
    assert_success
}

@test "NO_UNDEFINED: ON fails to link a library with undefined symbols" {
    test_dir=$(configure_sample -DLIBRA_NO_UNDEFINED=ON \
        -DLIBRA_TEST_UNDEFINED=ON)
    run cmake --build "$test_dir"
    assert_failure
    assert_output --partial "sample_abi_missing"
}

@test "NO_UNDEFINED: ON links a library without undefined symbols" {
    test_dir=$(configure_sample -DLIBRA_NO_UNDEFINED=ON)
    run cmake --build "$test_dir"
    assert_success
}

@test "NO_UNDEFINED: ON adds -z defs to the library's link" {
    test_dir=$(configure_sample -DLIBRA_NO_UNDEFINED=ON)
    run grep -rl -- "-z,defs" "$test_dir/CMakeFiles"
    assert_success
    assert_output --partial "sample_abi.dir"
    refute_output --partial "sample_abi_app.dir"
}

@test "NO_UNDEFINED: ON is skipped with sanitizers" {
    test_dir=$(configure_sample -DLIBRA_NO_UNDEFINED=ON -DLIBRA_SAN=ASAN \
        -DLIBRA_TEST_UNDEFINED=ON)
    run cmake --build "$test_dir"
    assert_success

    run cmake "$test_dir"
    assert_output --partial "skipping -z defs because LIBRA_SAN=ASAN"
}

@test "NO_UNDEFINED: ON does not affect MODULE libraries" {
    test_dir=$(configure_sample -DLIBRA_NO_UNDEFINED=ON \
        -DLIBRA_TEST_LIBTYPE=MODULE -DLIBRA_TEST_UNDEFINED=ON)
    run cmake --build "$test_dir"
    assert_success
}
