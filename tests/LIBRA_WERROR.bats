#!/usr/bin/env bats
#
# BATS tests for LIBRA_WERROR: when ON, -Werror is added to the diagnostic
# candidates for every LIBRA target; when OFF (default) it is not.
#
# The "builds cleanly" tests double as a check that LIBRA's own warning set
# does not break a minimal, warning-free project under -Werror.

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
}

@test "WERROR: GNU/C++ default does not add -Werror" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx")

    assert_compile_flag_absent "$test_dir" "cxx" "-Werror"
}

@test "WERROR: GNU/C++ ON adds -Werror" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_WERROR=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-Werror"
}

@test "WERROR: GNU/C ON adds -Werror" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_WERROR=ON)

    assert_compile_flag_present "$test_dir" "c" "-Werror"
}

@test "WERROR: clang/C++ ON adds -Werror" {
    COMPILER_TYPE=clang
    skip_if_compiler_missing clang cxx
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_WERROR=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-Werror"
}

@test "WERROR: LIBRA_NO_RTTI with -Werror builds C sources" {
    # -fno-rtti is C++-only; it must not reach C sources, where GCC warns
    # about it (fatal under -Werror).
    COMPILER_TYPE=gnu
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_WERROR=ON -DLIBRA_NO_RTTI=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run cmake --build "$test_dir"
    assert_success
}

@test "WERROR: cache variable persists and can be changed" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_WERROR=ON)
    assert_cache_value "$test_dir" "LIBRA_WERROR" "ON"

    reconfigure_libra_test "$test_dir" "cxx" -DLIBRA_WERROR=OFF
    assert_cache_value "$test_dir" "LIBRA_WERROR" "OFF"
    assert_compile_flag_absent "$test_dir" "cxx" "-Werror"
}
