#!/usr/bin/env bats
#
# BATS tests for LIBRA_OPT_FAST_MATH
#
# All flags land in COMPILE_FLAGS in the generated build_info file.
# Build type: Release
#

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Release
}

# ------------------------------------------------------------------------------
# GNU compiler - C
# ------------------------------------------------------------------------------
@test "OPT_FAST_MATH: GNU/C ON adds -ffast-math" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_OPT_FAST_MATH=ON)

    assert_compile_flag_present "$test_dir" "c" "-ffast-math"
}

@test "OPT_FAST_MATH: GNU/C OFF does not add -ffast-math" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_OPT_FAST_MATH=OFF)

    assert_compile_flag_absent "$test_dir" "c" "-ffast-math"
}


# ------------------------------------------------------------------------------
# GNU compiler - C++
# ------------------------------------------------------------------------------
@test "OPT_FAST_MATH: GNU/C++ ON adds -ffast-math" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_OPT_FAST_MATH=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-ffast-math"
}

@test "OPT_FAST_MATH: GNU/C++ OFF does not add -ffast-math" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_OPT_FAST_MATH=OFF)

    assert_compile_flag_absent "$test_dir" "cxx" "-ffast-math"
}

# ------------------------------------------------------------------------------
# clang compiler - C
# ------------------------------------------------------------------------------
@test "OPT_FAST_MATH: clang/C ON adds -ffast-math" {
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_OPT_FAST_MATH=ON)

    assert_compile_flag_present "$test_dir" "c" "-ffast-math"
}

@test "OPT_FAST_MATH: clang/C OFF does not add -ffast-math" {
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_OPT_FAST_MATH=OFF)

    assert_compile_flag_absent "$test_dir" "c" "-ffast-math"
}


# ------------------------------------------------------------------------------
# clang compiler - C++
# ------------------------------------------------------------------------------
@test "OPT_FAST_MATH: clang/C++ ON adds -ffast-math" {
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_OPT_FAST_MATH=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-ffast-math"
}

@test "OPT_FAST_MATH: clang/C++ OFF does not add -ffast-math" {
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_OPT_FAST_MATH=OFF)

    assert_compile_flag_absent "$test_dir" "cxx" "-ffast-math"
}

# ------------------------------------------------------------------------------
# intel compiler - C
# ------------------------------------------------------------------------------
@test "OPT_FAST_MATH: intel/C ON adds -ffast-math" {
    skip_if_compiler_missing "intel" "c"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_OPT_FAST_MATH=ON)

    assert_compile_flag_present "$test_dir" "c" "-ffast-math"
}

@test "OPT_FAST_MATH: intel/C OFF does not add -ffast-math" {
    skip_if_compiler_missing "intel" "c"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_OPT_FAST_MATH=OFF)

    assert_compile_flag_absent "$test_dir" "c" "-ffast-math"
}


# ------------------------------------------------------------------------------
# intel compiler - C++
# ------------------------------------------------------------------------------
@test "OPT_FAST_MATH: intel/C++ ON adds -ffast-math" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_OPT_FAST_MATH=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-ffast-math"
}

@test "OPT_FAST_MATH: intel/C++ OFF does not add -ffast-math" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_OPT_FAST_MATH=OFF)

    assert_compile_flag_absent "$test_dir" "cxx" "-ffast-math"
}

# ==============================================================================
# Default, cache persistence, reconfiguration
#
# Every sibling LIBRA_OPT_* option has these; FAST_MATH is documented as a
# CACHE BOOL defaulting to OFF.
# ==============================================================================

@test "OPT_FAST_MATH: defaults to OFF in the cache" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c")

    assert_cache_value "$test_dir" "LIBRA_OPT_FAST_MATH" "OFF"
}

@test "OPT_FAST_MATH: value persists across reconfiguration" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_OPT_FAST_MATH=ON)

    reconfigure_libra_test "$test_dir" "c"
    assert_cache_value "$test_dir" "LIBRA_OPT_FAST_MATH" "ON"
    assert_compile_flag_present "$test_dir" "c" "-ffast-math"
}

@test "OPT_FAST_MATH: can be turned off on reconfiguration" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_OPT_FAST_MATH=ON)

    reconfigure_libra_test "$test_dir" "c" -DLIBRA_OPT_FAST_MATH=OFF
    assert_compile_flag_absent "$test_dir" "c" "-ffast-math"
}
