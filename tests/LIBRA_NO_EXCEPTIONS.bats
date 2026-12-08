#!/usr/bin/env bats
#
# BATS tests for LIBRA_NO_EXCEPTIONS, and its deprecated name LIBRA_OPT_NO_EXCEPTIONS
#
# Build type: Release
#

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Release
}

# ==============================================================================
# LIBRA_NO_EXCEPTIONS
# ==============================================================================

# ------------------------------------------------------------------------------
# GNU compiler - C++
# ------------------------------------------------------------------------------

@test "NO_EXCEPTIONS: GNU/C++ ON adds -fno-exceptions" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_EXCEPTIONS=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-fno-exceptions"
}

@test "NO_EXCEPTIONS: GNU/C++ OFF does not add -fno-exceptions" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_EXCEPTIONS=OFF)

    assert_compile_flag_absent "$test_dir" "cxx" "-fno-exceptions"
}

# ------------------------------------------------------------------------------
# Clang compiler - C++
# ------------------------------------------------------------------------------

@test "NO_EXCEPTIONS: Clang/C++ ON adds -fno-exceptions" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_EXCEPTIONS=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-fno-exceptions"
}

@test "NO_EXCEPTIONS: Clang/C++ OFF does not add -fno-exceptions" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_EXCEPTIONS=OFF)

    assert_compile_flag_absent "$test_dir" "cxx" "-fno-exceptions"
}

# ------------------------------------------------------------------------------
# Intel compiler - C++
# ------------------------------------------------------------------------------

@test "NO_EXCEPTIONS: Intel/C++ ON adds -fno-exceptions" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_EXCEPTIONS=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-fno-exceptions"
}

@test "NO_EXCEPTIONS: Intel/C++ OFF does not add -fno-exceptions" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_EXCEPTIONS=OFF)

    assert_compile_flag_absent "$test_dir" "cxx" "-fno-exceptions"
}

# ------------------------------------------------------------------------------
# Default behaviour
# ------------------------------------------------------------------------------

@test "NO_EXCEPTIONS: Default (unset) does not add -fno-exceptions" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx")

    assert_compile_flag_absent "$test_dir" "cxx" "-fno-exceptions"
}

@test "NO_EXCEPTIONS: Cache variable persists across reconfiguration" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_EXCEPTIONS=ON)

    assert_cache_value "$test_dir" "LIBRA_NO_EXCEPTIONS" "ON"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_NO_EXCEPTIONS" "ON"
}

@test "NO_EXCEPTIONS: Can change value on reconfiguration" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_NO_EXCEPTIONS=ON)

    assert_cache_value "$test_dir" "LIBRA_NO_EXCEPTIONS" "ON"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_NO_EXCEPTIONS=OFF --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_NO_EXCEPTIONS" "OFF"
}


# ------------------------------------------------------------------------------
# Deprecated name
# ------------------------------------------------------------------------------

@test "NO_EXCEPTIONS: Deprecated LIBRA_OPT_NO_EXCEPTIONS still works" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_OPT_NO_EXCEPTIONS=ON)

    assert_compile_flag_present "$test_dir" "cxx" "-fno-exceptions"
    assert_cache_value "$test_dir" "LIBRA_NO_EXCEPTIONS" "ON"
}

@test "NO_EXCEPTIONS: Deprecated LIBRA_OPT_NO_EXCEPTIONS warns and leaves the cache" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx")

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_OPT_NO_EXCEPTIONS=ON
    assert_success
    assert_output --partial "LIBRA_OPT_NO_EXCEPTIONS is deprecated"
    ! grep -q "^LIBRA_OPT_NO_EXCEPTIONS:" "$test_dir/CMakeCache.txt"

    # Doesn't override the new name on later reconfigures
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_NO_EXCEPTIONS=OFF
    assert_success
    refute_output --partial "LIBRA_OPT_NO_EXCEPTIONS is deprecated"
    assert_cache_value "$test_dir" "LIBRA_NO_EXCEPTIONS" "OFF"
}
