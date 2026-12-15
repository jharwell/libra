#!/usr/bin/env bats
#
# BATS tests for LIBRA_GLOBAL_C_FLAGS and LIBRA_GLOBAL_CXX_FLAGS
#
# These options control whether LIBRA applies compiler flags globally via
# add_compile_options() / add_link_options() in addition to per-target:
#   - OFF (default): flags are set on targets only
#   - ON:            flags are also applied globally via add_compile_options(),
#                    affecting ALL targets in the directory (including those not
#                    registered with libra_add_library/executable)
#
# Note: add_compile_options() does NOT set CMAKE_C_FLAGS/CMAKE_CXX_FLAGS in
# the cmake cache.  The observable effect is that the flags appear in the
# compiled target's COMPILE_OPTIONS (and thus in the generated build_info
# file) regardless of whether LIBRA_SAN etc. are also on the
# target.
#

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
}

# ==============================================================================
# LIBRA_GLOBAL_C_FLAGS
# ==============================================================================

@test "GLOBAL_C_FLAGS: OFF configures without error" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_GLOBAL_C_FLAGS=OFF)
    assert [ -n "$test_dir" ]
}

@test "GLOBAL_C_FLAGS: ON configures without error" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_GLOBAL_C_FLAGS=ON)
    assert [ -n "$test_dir" ]
}

@test "GLOBAL_C_FLAGS: OFF value stored in cache" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_GLOBAL_C_FLAGS=OFF)

    assert_cache_value "$test_dir" "LIBRA_GLOBAL_C_FLAGS" "OFF"
}

@test "GLOBAL_C_FLAGS: ON value stored in cache" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_GLOBAL_C_FLAGS=ON)

    assert_cache_value "$test_dir" "LIBRA_GLOBAL_C_FLAGS" "ON"
}

@test "GLOBAL_C_FLAGS: ON with LIBRA_SAN=ASAN adds -fsanitize=address to target compile flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" \
        -DLIBRA_GLOBAL_C_FLAGS=ON \
        -DLIBRA_SAN=ASAN)

    assert_compile_flag_present "$test_dir" "c" "-fsanitize=address"
}

@test "GLOBAL_C_FLAGS: OFF with LIBRA_SAN=ASAN still adds -fsanitize=address to registered target" {
    # OFF means per-target only — the LIBRA-registered target still gets the flag
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" \
        -DLIBRA_GLOBAL_C_FLAGS=OFF \
        -DLIBRA_SAN=ASAN)

    assert_compile_flag_present "$test_dir" "c" "-fsanitize=address"
}

@test "GLOBAL_C_FLAGS: ON persists across reconfiguration" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_GLOBAL_C_FLAGS=ON)

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_GLOBAL_C_FLAGS" "ON"
}

@test "GLOBAL_C_FLAGS: Can change from ON to OFF on reconfiguration" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_GLOBAL_C_FLAGS=ON)

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_GLOBAL_C_FLAGS=OFF --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_GLOBAL_C_FLAGS" "OFF"
}

# ==============================================================================
# LIBRA_GLOBAL_CXX_FLAGS
# ==============================================================================

@test "GLOBAL_CXX_FLAGS: OFF configures without error" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_GLOBAL_CXX_FLAGS=OFF)
    assert [ -n "$test_dir" ]
}

@test "GLOBAL_CXX_FLAGS: ON configures without error" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_GLOBAL_CXX_FLAGS=ON)
    assert [ -n "$test_dir" ]
}

@test "GLOBAL_CXX_FLAGS: OFF value stored in cache" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_GLOBAL_CXX_FLAGS=OFF)

    assert_cache_value "$test_dir" "LIBRA_GLOBAL_CXX_FLAGS" "OFF"
}

@test "GLOBAL_CXX_FLAGS: ON value stored in cache" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_GLOBAL_CXX_FLAGS=ON)

    assert_cache_value "$test_dir" "LIBRA_GLOBAL_CXX_FLAGS" "ON"
}

@test "GLOBAL_CXX_FLAGS: ON with LIBRA_SAN=ASAN adds -fsanitize=address to target compile flags" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_GLOBAL_CXX_FLAGS=ON \
        -DLIBRA_SAN=ASAN)

    assert_compile_flag_present "$test_dir" "cxx" "-fsanitize=address"
}

@test "GLOBAL_CXX_FLAGS: OFF with LIBRA_SAN=ASAN still adds -fsanitize=address to registered target" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_GLOBAL_CXX_FLAGS=OFF \
        -DLIBRA_SAN=ASAN)

    assert_compile_flag_present "$test_dir" "cxx" "-fsanitize=address"
}

@test "GLOBAL_CXX_FLAGS: ON persists across reconfiguration" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_GLOBAL_CXX_FLAGS=ON)

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_GLOBAL_CXX_FLAGS" "ON"
}

@test "GLOBAL_CXX_FLAGS: Can change from ON to OFF on reconfiguration" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_GLOBAL_CXX_FLAGS=ON)

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_GLOBAL_CXX_FLAGS=OFF --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_GLOBAL_CXX_FLAGS" "OFF"
}

# ==============================================================================
# Interaction: both ON together
# ==============================================================================

@test "GLOBAL_FLAGS: both ON simultaneously configures without error" {
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_GLOBAL_C_FLAGS=ON \
        -DLIBRA_GLOBAL_CXX_FLAGS=ON)

    assert_cache_value "$test_dir" "LIBRA_GLOBAL_C_FLAGS" "ON"
    assert_cache_value "$test_dir" "LIBRA_GLOBAL_CXX_FLAGS" "ON"
}

# ==============================================================================
# Scope of the global options
#
# _plain_sample adds a plain (non-LIBRA) C executable and C++ library in
# project-local.cmake, i.e. before LIBRA applies its options: the targets
# the global options exist for.
# ==============================================================================

_plain_sample() {
    local src
    src=$(libra_copy_sample sample_testing)
    mkdir -p "$src/plain"
    echo 'int main(void) { return 0; }' > "$src/plain/plain_c.c"
    echo 'int plain_cxx() { return 1; }' > "$src/plain/plain_cxx.cpp"
    cat >> "$src/cmake/project-local.cmake" <<'CMAKE'
add_executable(plain_c ${CMAKE_CURRENT_SOURCE_DIR}/plain/plain_c.c)
add_library(plain_cxx STATIC ${CMAKE_CURRENT_SOURCE_DIR}/plain/plain_cxx.cpp)
CMAKE
    echo "$src"
}

# Print the compile command for the first compile_commands.json entry whose
# file ends in SUFFIX.
_compile_cmd_for() {
    python3 -I -c 'import json,sys
for e in json.load(open(sys.argv[1])):
    if e["file"].endswith(sys.argv[2]):
        print(e.get("command") or " ".join(e["arguments"])); break' \
        "$1/compile_commands.json" "$2"
}

@test "GLOBAL_C_FLAGS: apply to plain targets declared in project-local.cmake" {
    COMPILER_TYPE=gnu
    src=$(_plain_sample)
    run libra_try_configure "$src" both -DLIBRA_GLOBAL_C_FLAGS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run _compile_cmd_for "$test_dir" "plain/plain_c.c"
    assert_output --partial "-Wbad-function-cast"
}

@test "GLOBAL_C_FLAGS: C-only warnings stay off C++ sources" {
    COMPILER_TYPE=gnu
    src=$(_plain_sample)
    run libra_try_configure "$src" both -DLIBRA_GLOBAL_C_FLAGS=ON -DLIBRA_TESTS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run _compile_cmd_for "$test_dir" "plain/plain_cxx.cpp"
    refute_output --partial "-Wbad-function-cast"
    # A test, created after the global options are set.
    run _compile_cmd_for "$test_dir" "cpp_alpha-utest.cpp"
    assert_output --partial "cpp_alpha-utest.cpp"
    refute_output --partial "-Wbad-function-cast"
}

@test "GLOBAL_C_FLAGS: options apply to RelWithDebInfo too" {
    COMPILER_TYPE=gnu
    src=$(_plain_sample)
    run libra_try_configure "$src" both -DLIBRA_GLOBAL_C_FLAGS=ON \
        -DCMAKE_BUILD_TYPE=RelWithDebInfo
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run _compile_cmd_for "$test_dir" "plain/plain_c.c"
    assert_output --partial "-Wbad-function-cast"
}

@test "GLOBAL_C_FLAGS: a plain C executable links with ASAN" {
    COMPILER_TYPE=gnu
    src=$(_plain_sample)
    run libra_try_configure "$src" both -DLIBRA_GLOBAL_C_FLAGS=ON -DLIBRA_SAN=ASAN
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run _compile_cmd_for "$test_dir" "plain/plain_c.c"
    assert_output --partial "-fsanitize=address"
    run build_target "$test_dir" plain_c
    assert_success
}

# ==============================================================================
# GCC Release attribute-suggestion suppression (Pass 5)
# ==============================================================================
# The last -W[no-]suggest-attribute=pure on a GCC compile line decides.
_last_suggest_pure() {
    build_command_for "$1" "$2" | grep -o -- '-W\(no-\)\?suggest-attribute=pure' | tail -1
}

@test "GLOBAL_FLAGS: GNU Release turns attribute suggestions off after enabling them" {
    COMPILER_TYPE=gnu CMAKE_BUILD_TYPE=Release
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C
    assert_success
    test_dir=$(try_configure_build_dir "$output")
    run _last_suggest_pure "$test_dir" sample_build_info
    assert_output -- "-Wno-suggest-attribute=pure"
}

@test "GLOBAL_FLAGS: GNU Debug keeps attribute suggestions on" {
    COMPILER_TYPE=gnu CMAKE_BUILD_TYPE=Debug
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C
    assert_success
    test_dir=$(try_configure_build_dir "$output")
    run _last_suggest_pure "$test_dir" sample_build_info
    assert_output -- "-Wsuggest-attribute=pure"
}
