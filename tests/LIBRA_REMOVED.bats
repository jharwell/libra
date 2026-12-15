#!/usr/bin/env bats
#
# BATS tests for removed LIBRA variables: setting one stops configure with an
# error naming its replacement, instead of being silently ignored.

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
}

_assert_removed() {
    local old="$1" new="$2"
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX "-D${old}=ON"
    assert_failure
    assert_output_flat "${old} was removed from LIBRA. Use ${new} instead"
    assert_output_flat "-U${old}"
}

@test "REMOVED: LIBRA_CODE_COV is an error naming LIBRA_COVERAGE" {
    _assert_removed LIBRA_CODE_COV LIBRA_COVERAGE
}

@test "REMOVED: LIBRA_CODE_COV_NATIVE is an error naming LIBRA_COVERAGE_NATIVE" {
    _assert_removed LIBRA_CODE_COV_NATIVE LIBRA_COVERAGE_NATIVE
}

@test "REMOVED: LIBRA_OPT_NO_EXCEPTIONS is an error naming LIBRA_NO_EXCEPTIONS" {
    _assert_removed LIBRA_OPT_NO_EXCEPTIONS LIBRA_NO_EXCEPTIONS
}

@test "REMOVED: LIBRA_OPT_NO_RTTI is an error naming LIBRA_NO_RTTI" {
    _assert_removed LIBRA_OPT_NO_RTTI LIBRA_NO_RTTI
}

@test "REMOVED: a removed name set in project-local.cmake is an error too" {
    src=$(libra_copy_sample sample_build_info)
    printf 'set(LIBRA_CODE_COV ON)\n' >> "$src/cmake/project-local.cmake"
    run libra_try_configure "$src" cxx -DLIBRA_TEST_LANGUAGE=CXX
    assert_failure
    assert_output_flat "LIBRA_CODE_COV was removed from LIBRA. Use LIBRA_COVERAGE instead"
    refute_output_flat "-ULIBRA_CODE_COV"
}

@test "REMOVED: LIBRA_FORTIFY is an error with no replacement" {
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX -DLIBRA_FORTIFY=ALL
    assert_failure
    assert_output_flat "LIBRA_FORTIFY was removed from LIBRA. There is no replacement"
}
