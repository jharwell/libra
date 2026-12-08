#!/usr/bin/env bats
#
# BATS tests for LIBRA_NO_RTTI, and its deprecated name LIBRA_OPT_NO_RTTI
#
# Build type: Release
#

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Release
}

# ------------------------------------------------------------------------------
# GNU compiler - C++
# ------------------------------------------------------------------------------

@test "NO_RTTI: GNU/C++ ON adds -fno-rtti" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_RTTI=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-fno-rtti"
}

@test "NO_RTTI: GNU/C++ OFF does not add -fno-rtti" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_RTTI=OFF)

    assert_compile_flag_absent "$test_dir" "cxx" "-fno-rtti"
}

# ------------------------------------------------------------------------------
# Clang compiler - C++
# ------------------------------------------------------------------------------

@test "NO_RTTI: Clang/C++ ON adds -fno-rtti" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_RTTI=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-fno-rtti"
}

@test "NO_RTTI: Clang/C++ OFF does not add -fno-rtti" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_RTTI=OFF)

    assert_compile_flag_absent "$test_dir" "cxx" "-fno-rtti"
}

# ------------------------------------------------------------------------------
# Intel compiler - C++
# ------------------------------------------------------------------------------

@test "NO_RTTI: Intel/C++ ON adds -fno-rtti" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_RTTI=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-fno-rtti"
}

@test "NO_RTTI: Intel/C++ OFF does not add -fno-rtti" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_RTTI=OFF)

    assert_compile_flag_absent "$test_dir" "cxx" "-fno-rtti"
}

# ------------------------------------------------------------------------------
# Default behaviour
# ------------------------------------------------------------------------------

@test "NO_RTTI: Default (unset) does not add -fno-rtti" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx")

    assert_compile_flag_absent "$test_dir" "cxx" "-fno-rtti"
}

@test "NO_RTTI: Cache variable persists across reconfiguration" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_RTTI=ON)

    assert_cache_value "$test_dir" "LIBRA_NO_RTTI" "ON"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_NO_RTTI" "ON"
}

@test "NO_RTTI: Can change value on reconfiguration" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_RTTI=ON)

    assert_cache_value "$test_dir" "LIBRA_NO_RTTI" "ON"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_NO_RTTI=OFF --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_NO_RTTI" "OFF"
}

# ------------------------------------------------------------------------------
# Deprecated name
# ------------------------------------------------------------------------------

@test "NO_RTTI: Deprecated LIBRA_OPT_NO_RTTI still works" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_OPT_NO_RTTI=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-fno-rtti"
    assert_cache_value "$test_dir" "LIBRA_NO_RTTI" "ON"
}

@test "NO_RTTI: Deprecated LIBRA_OPT_NO_RTTI warns and leaves the cache" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx")

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_OPT_NO_RTTI=ON
    assert_success
    assert_output --partial "LIBRA_OPT_NO_RTTI is deprecated"
    ! grep -q "^LIBRA_OPT_NO_RTTI:" "$test_dir/CMakeCache.txt"

    # Doesn't override the new name on later reconfigures
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_NO_RTTI=OFF
    assert_success
    refute_output --partial "LIBRA_OPT_NO_RTTI is deprecated"
    assert_cache_value "$test_dir" "LIBRA_NO_RTTI" "OFF"
}
