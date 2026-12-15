#!/usr/bin/env bats
#
# BATS tests for LIBRA_DOCS (Documentation Generation)
#
# LIBRA_DOCS controls whether documentation targets are created:
#   - ON: Creates apidoc targets (apidoc, apidoc-check, etc.)
#   - OFF: No documentation targets created

load test_helpers

setup() {
    setup_libra_test
}

@test "DOCS: LIBRA_DOCS=ON creates all expected targets" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_DOCS=ON)

    # Check all targets in one test
    assert_target_exists "$test_dir" "sphinxdoc"
    assert_target_exists "$test_dir" "apidoc"
    assert_target_exists "$test_dir" "apidoc-check"
    assert_target_exists "$test_dir" "apidoc-check-doxygen"
}

@test "DOCS: LIBRA_DOCS=ON creates apidoc-check-clang target when clang is available" {
    skip_if_compiler_missing "clang" "c"
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_DOCS=ON)

    assert_target_exists "$test_dir" "apidoc-check-clang"
}

@test "DOCS: LIBRA_DOCS=OFF ensures no documentation targets exist" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_DOCS=OFF)

    # Check all targets are absent in one test
    assert_target_absent "$test_dir" "sphinxdoc"
    assert_target_absent "$test_dir" "apidoc"
    assert_target_absent "$test_dir" "apidoc-check"
    assert_target_absent "$test_dir" "apidoc-check-doxygen"
    assert_target_absent "$test_dir" "apidoc-check-clang"
}

@test "DOCS: Works with C++ projects when ON" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_DOCS=ON)

    assert_target_exists "$test_dir" "apidoc"
    assert_target_exists "$test_dir" "sphinxdoc"
}

@test "DOCS: Works with C++ projects when OFF" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_DOCS=OFF)

    assert_target_absent "$test_dir" "apidoc"
    assert_target_absent "$test_dir" "sphinxdoc"
}

@test "DOCS: Default behavior (no LIBRA_DOCS specified)" {
    # Test what happens when LIBRA_DOCS is not explicitly set
    # Based on LIBRA defaults, this should likely be OFF
    test_dir=$(run_libra_cmake_test "c")

    # Default is typically OFF, so targets should be absent
    assert_target_absent "$test_dir" "apidoc"
    assert_target_absent "$test_dir" "sphinxdoc"
}

@test "DOCS: Cache variable persists across reconfiguration" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_DOCS=ON)

    assert_cache_value "$test_dir" "LIBRA_DOCS" "ON"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_DOCS" "ON"
}

@test "DOCS: Can change value on reconfiguration" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_DOCS=ON)

    assert_cache_value "$test_dir" "LIBRA_DOCS" "ON"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_DOCS=OFF --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_DOCS" "OFF"
}

# ==============================================================================
# Extra args and running the checks
# ==============================================================================

@test "DOCS: LIBRA_CLANG_EXTRA_ARGS reaches apidoc-check-clang" {
    skip_if_compiler_missing clang c
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_DOCS=ON \
        -DLIBRA_CLANG_EXTRA_ARGS=-DLIBRA_TEST_APIDOC_SENTINEL)

    assert_build_command_contains "$test_dir" apidoc-check-clang \
        "-DLIBRA_TEST_APIDOC_SENTINEL"
}

@test "DOCS: apidoc-check-doxygen runs" {
    skip_if_tool_missing doxygen
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_DOCS=ON)

    run build_target "$test_dir" apidoc-check-doxygen
    assert_success
}

@test "DOCS: repeated apidoc runs don't modify the configured Doxyfile" {
    skip_if_tool_missing doxygen
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_DOCS=ON)
    local doxyfile
    doxyfile=$(find "$test_dir" -name Doxyfile -not -path "*/CMakeFiles/*" | head -1)
    assert_file_exists "$doxyfile"
    local before; before=$(md5sum < "$doxyfile")

    run build_target "$test_dir" apidoc
    assert_success
    run build_target "$test_dir" apidoc-check-doxygen
    run build_target "$test_dir" apidoc
    assert_success

    assert_equal "$(md5sum < "$doxyfile")" "$before"
}
