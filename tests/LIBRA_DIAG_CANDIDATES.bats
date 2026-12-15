#!/usr/bin/env bats
#
# BATS tests for LIBRA_C_DIAG_CANDIDATES / LIBRA_CXX_DIAG_CANDIDATES: a
# user-supplied list replaces LIBRA's default warning set (each candidate is
# still checked for compiler support before use).

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
}

@test "DIAG_CANDIDATES: GNU/C++ default set includes -Wall and -Wextra" {
    test_dir=$(run_libra_cmake_test "cxx")

    assert_compile_flag_present "$test_dir" "cxx" "-Wall"
    assert_compile_flag_present "$test_dir" "cxx" "-Wextra"
}

@test "DIAG_CANDIDATES: GNU/C++ override replaces the default set" {
    test_dir=$(run_libra_cmake_test "cxx" "-DLIBRA_CXX_DIAG_CANDIDATES=-Wshadow")

    assert_compile_flag_present "$test_dir" "cxx" "-Wshadow"
    assert_compile_flag_absent "$test_dir" "cxx" "-Wextra"
}

@test "DIAG_CANDIDATES: GNU/C override replaces the default set" {
    test_dir=$(run_libra_cmake_test "c" "-DLIBRA_C_DIAG_CANDIDATES=-Wshadow")

    assert_compile_flag_present "$test_dir" "c" "-Wshadow"
    assert_compile_flag_absent "$test_dir" "c" "-Wstrict-prototypes"
}

@test "DIAG_CANDIDATES: unsupported candidates are dropped, not passed through" {
    test_dir=$(run_libra_cmake_test "cxx" \
        "-DLIBRA_CXX_DIAG_CANDIDATES=-Wshadow;-Wlibra-not-a-real-warning")

    assert_compile_flag_present "$test_dir" "cxx" "-Wshadow"
    assert_compile_flag_absent "$test_dir" "cxx" "-Wlibra-not-a-real-warning"
}
