#!/usr/bin/env bats
#
# BATS tests for LIBRA_SUMMARY and the summary API in
# cmake/libra/summary.cmake (libra_config_summary,
# libra_config_summary_row).

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
}

@test "SUMMARY: default prints a hint instead of the summary" {
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX
    assert_success
    assert_output --partial "re-run with -DLIBRA_SUMMARY=YES"
    refute_output --partial "LIBRA Configuration Summary"
}

@test "SUMMARY: ON prints the configuration summary" {
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        -DLIBRA_SUMMARY=ON
    assert_success
    assert_output --partial "LIBRA Configuration Summary"
}

@test "SUMMARY: summary lists LIBRA feature variables" {
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        -DLIBRA_SUMMARY=ON
    assert_success
    assert_output --partial "LIBRA_TESTS"
    assert_output --partial "LIBRA_ANALYSIS"
}

@test "SUMMARY: libra_config_summary_row adds a project row" {
    run libra_try_configure sample_keywords cxx -DLIBRA_SUMMARY=ON \
        -DLIBRA_TEST_SUMMARY_ROW=ON
    assert_success
    assert_output --partial "Libra test custom row"
}

@test "SUMMARY: summary is printed once per configure" {
    run libra_try_configure sample_build_info cxx -DLIBRA_TEST_LANGUAGE=CXX \
        -DLIBRA_SUMMARY=ON
    assert_success
    run bash -c "grep -c 'LIBRA Configuration Summary' <<< \"\$1\"" _ "$output"
    assert_output "1"
}
