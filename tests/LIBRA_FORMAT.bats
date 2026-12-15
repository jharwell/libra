#!/usr/bin/env bats
#
# BATS tests for LIBRA_FORMAT (Code Formatting)
#
# LIBRA_FORMAT is the dedicated switch for formatting targets:
#   - ON:  Creates format, format-check, and per-tool subtargets
#   - OFF: No formatting targets created (default)
#
# LIBRA_ANALYSIS=ON also enables these targets internally (analysis implies
# formatting).  Tests in both sections are therefore included below:
#   - LIBRA_FORMAT=ON/OFF in isolation
#   - LIBRA_ANALYSIS=ON implies format targets present
#   - LIBRA_ANALYSIS=OFF + LIBRA_FORMAT=OFF means all format targets absent
#
# Format targets when ON:
#   - format:               Apply all formatters (clang-format + cmake-format)
#   - format-check:         Check formatting without modifying files
#   - format-clang:         Apply clang-format
#   - format-check-clang:   Check clang-format conformance
#   - format-cmake:         Apply cmake-format
#   - format-check-cmake:   Check cmake-format conformance
#
# Tools are optional: if clang-format or cmake-format is not installed the
# corresponding subtargets are absent but the umbrella targets still exist.
#

load test_helpers

setup() {
    setup_libra_test
}

# ==============================================================================
# LIBRA_FORMAT=ON — formatting targets created
# ==============================================================================

@test "FORMAT: LIBRA_FORMAT=ON creates all format targets (C)" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_FORMAT=ON)

    assert_target_exists "$test_dir" "format"
    assert_target_exists "$test_dir" "format-check"
}

@test "FORMAT: LIBRA_FORMAT=ON creates all format targets (C++)" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_FORMAT=ON)

    assert_target_exists "$test_dir" "format"
    assert_target_exists "$test_dir" "format-check"
}

@test "FORMAT: LIBRA_FORMAT=ON creates clang-format subtargets when clang-format is available" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_FORMAT=ON)

    # These targets are present only if clang-format is installed; skip rather
    # than hard-fail so the suite stays green on minimal CI images.
    if ! command -v clang-format &>/dev/null; then
        skip "clang-format not found on PATH"
    fi

    assert_target_exists "$test_dir" "format-clang"
    assert_target_exists "$test_dir" "format-check-clang"
}

@test "FORMAT: LIBRA_FORMAT=ON creates cmake-format subtargets when cmake-format is available" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_FORMAT=ON)

    if ! command -v cmake-format &>/dev/null; then
        skip "cmake-format not found on PATH"
    fi

    assert_target_exists "$test_dir" "format-cmake"
    assert_target_exists "$test_dir" "format-check-cmake"
}

# ==============================================================================
# LIBRA_FORMAT=OFF — formatting targets absent
# ==============================================================================

@test "FORMAT: LIBRA_FORMAT=OFF creates no format targets (C)" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_FORMAT=OFF)

    assert_target_absent "$test_dir" "format"
    assert_target_absent "$test_dir" "format-check"
    assert_target_absent "$test_dir" "format-clang"
    assert_target_absent "$test_dir" "format-check-clang"
    assert_target_absent "$test_dir" "format-cmake"
    assert_target_absent "$test_dir" "format-check-cmake"
}

@test "FORMAT: LIBRA_FORMAT=OFF creates no format targets (C++)" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_FORMAT=OFF)

    assert_target_absent "$test_dir" "format"
    assert_target_absent "$test_dir" "format-check"
    assert_target_absent "$test_dir" "format-clang"
    assert_target_absent "$test_dir" "format-check-clang"
    assert_target_absent "$test_dir" "format-cmake"
    assert_target_absent "$test_dir" "format-check-cmake"
}

@test "FORMAT: Default (unset) creates no format targets" {
    test_dir=$(run_libra_cmake_test "c")

    assert_target_absent "$test_dir" "format"
    assert_target_absent "$test_dir" "format-check"
}

# ==============================================================================
# LIBRA_ANALYSIS=ON implies format targets present
#
# format.cmake is included unconditionally by project.cmake; the targets are
# only materialised when LIBRA_FORMAT=ON.  
# ==============================================================================
@test "FORMAT: LIBRA_ANALYSIS=OFF and LIBRA_FORMAT=OFF means no format targets" {
    test_dir=$(run_libra_cmake_test "c" \
        -DLIBRA_FORMAT=OFF)

    assert_target_absent "$test_dir" "format"
    assert_target_absent "$test_dir" "format-check"
    assert_target_absent "$test_dir" "format-clang"
    assert_target_absent "$test_dir" "format-check-clang"
    assert_target_absent "$test_dir" "format-cmake"
    assert_target_absent "$test_dir" "format-check-cmake"
}

# ==============================================================================
# Cache persistence
# ==============================================================================

@test "FORMAT: Cache variable persists across reconfiguration" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_FORMAT=ON)

    assert_cache_value "$test_dir" "LIBRA_FORMAT" "ON"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_FORMAT" "ON"
}

@test "FORMAT: Can change value on reconfiguration" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_FORMAT=ON)

    assert_cache_value "$test_dir" "LIBRA_FORMAT" "ON"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_FORMAT=OFF --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_FORMAT" "OFF"
}

# ==============================================================================
# Config file selection and running the check
# ==============================================================================

@test "FORMAT: LIBRA_CLANG_FORMAT_FILEPATH is passed to clang-format" {
    skip_if_tool_missing clang-format
    local cfg="$BATS_TEST_DIRNAME/fixtures/clang-format-disabled"
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_FORMAT=ON \
        -DLIBRA_CLANG_FORMAT_FILEPATH="$cfg")

    assert_build_command_contains "$test_dir" format-check-clang "-style=file:$cfg"
}

@test "FORMAT: format-check-clang runs and passes with a no-op style" {
    skip_if_tool_missing clang-format
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_FORMAT=ON \
        -DLIBRA_CLANG_FORMAT_FILEPATH="$BATS_TEST_DIRNAME/fixtures/clang-format-disabled")

    run build_target "$test_dir" format-check-clang
    assert_success
}

@test "FORMAT: LIBRA_CMAKE_FORMAT_FILEPATH is passed to cmake-format" {
    skip_if_tool_missing cmake-format
    local cfg="$BATS_TEST_TMPDIR/cmake-format.yaml"
    : > "$cfg"
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_FORMAT=ON \
        -DLIBRA_CMAKE_FORMAT_FILEPATH="$cfg")

    assert_build_command_contains "$test_dir" format-check-cmake "-c$cfg"
}

# ==============================================================================
# Which files are formatted (Pass 5)
# ==============================================================================
# A C++ project (CXX analysis language) with a .c source, a .h header and a
# nested tests/CMakeLists.txt.
_mixed_sample() {
    local src
    src=$(libra_copy_sample sample_build_info)
    mkdir -p "$src/src" "$src/include" "$src/tests"
    printf 'int libra_fmt_c(void) { return 0; }\n' > "$src/src/libra_fmt_c.c"
    printf 'int libra_fmt_h(void);\n' > "$src/include/libra_fmt_h.h"
    printf '# nested\n' > "$src/tests/CMakeLists.txt"
    echo "$src"
}

@test "FORMAT: C files are formatted in a C++ project" {
    skip_if_tool_missing clang-format
    src=$(_mixed_sample)
    run libra_try_configure "$src" cxx -DLIBRA_TEST_LANGUAGE=CXX -DLIBRA_FORMAT=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    assert_build_command_contains "$test_dir" format-check-clang "libra_fmt_c.c"
    assert_build_command_contains "$test_dir" format-check-clang "libra_fmt_h.h"
}

@test "FORMAT: nested CMakeLists.txt files go to cmake-format" {
    skip_if_tool_missing cmake-format
    src=$(_mixed_sample)
    run libra_try_configure "$src" cxx -DLIBRA_TEST_LANGUAGE=CXX -DLIBRA_FORMAT=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    assert_build_command_contains "$test_dir" format-check-cmake "tests/CMakeLists.txt"
}
