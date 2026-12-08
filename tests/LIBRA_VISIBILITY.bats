#!/usr/bin/env bats
#
# BATS tests for LIBRA_VISIBILITY
#
# LIBRA_VISIBILITY sets the default symbol visibility of the project's library
# targets through the C/CXX_VISIBILITY_PRESET and VISIBILITY_INLINES_HIDDEN
# properties:
#   - DEFAULT: every symbol with external linkage is exported (default)
#   - HIDDEN:  only symbols marked with an export macro are exported
#
# Executables are unaffected, and properties a project sets itself win. If
# unset, LIBRA_OPT_INLINE=ON falls back to HIDDEN with a deprecation warning,
# since that option used to hide symbols.
#
# sample_abi builds a shared library exporting sample_abi_area() (marked) and
# sample_abi_internal() (unmarked), plus an executable.
#

load test_helpers

setup() {
    setup_libra_test
}

# build_sample [CMAKE_OPTIONS...]
#
# Configure and build sample_abi. Prints the build directory.
build_sample() {
    local test_dir
    test_dir=$(run_libra_cmake_sample_test "sample_abi" \
        -DLIBRA_SOVERSION=1 "$@") || return 1
    if ! cmake --build "$test_dir" > "$test_dir/build.log" 2>&1; then
        cat "$test_dir/build.log" >&3
        return 1
    fi
    echo "$test_dir"
}

# exported TEST_DIR
#
# Print the symbols libsample_abi.so exports.
exported() {
    local lib
    lib=$(find "$1" -name "libsample_abi.so*" -type f | head -n 1)
    [ -n "$lib" ] || { echo "no libsample_abi.so in $1" >&2; return 1; }
    nm -D --defined-only "$lib" | awk '{print $3}'
}

# compile_command TEST_DIR SOURCE
#
# Print the compile command for SOURCE from compile_commands.json.
compile_command() {
    grep -o "\"command\": \"[^\"]*$2[^\"]*\"" "$1/compile_commands.json"
}

@test "VISIBILITY: Default (unset) exports everything" {
    test_dir=$(build_sample)
    run exported "$test_dir"
    assert_success
    assert_output --partial "sample_abi_area"
    assert_output --partial "sample_abi_internal"
}

@test "VISIBILITY: DEFAULT exports everything" {
    test_dir=$(build_sample -DLIBRA_VISIBILITY=DEFAULT)
    run exported "$test_dir"
    assert_success
    assert_output --partial "sample_abi_internal"
}

@test "VISIBILITY: HIDDEN exports only marked symbols" {
    test_dir=$(build_sample -DLIBRA_VISIBILITY=HIDDEN)
    run exported "$test_dir"
    assert_success
    assert_output --partial "sample_abi_area"
    refute_output --partial "sample_abi_internal"
}

@test "VISIBILITY: HIDDEN is case-insensitive" {
    test_dir=$(build_sample -DLIBRA_VISIBILITY=hidden)
    run exported "$test_dir"
    assert_success
    refute_output --partial "sample_abi_internal"
}

@test "VISIBILITY: HIDDEN adds visibility flags to libraries" {
    test_dir=$(build_sample -DLIBRA_VISIBILITY=HIDDEN)
    run compile_command "$test_dir" "lib/api.cpp"
    assert_success
    assert_output --partial "-fvisibility=hidden"
    assert_output --partial "-fvisibility-inlines-hidden"
}

@test "VISIBILITY: HIDDEN applies to STATIC libraries" {
    test_dir=$(build_sample -DLIBRA_VISIBILITY=HIDDEN \
        -DLIBRA_TEST_LIBTYPE=STATIC)
    run compile_command "$test_dir" "lib/api.cpp"
    assert_success
    assert_output --partial "-fvisibility=hidden"
}

@test "VISIBILITY: HIDDEN does not affect executables" {
    test_dir=$(build_sample -DLIBRA_VISIBILITY=HIDDEN)
    run compile_command "$test_dir" "app/main.cpp"
    assert_success
    refute_output --partial "-fvisibility"
}

@test "VISIBILITY: HIDDEN leaves a target's own preset alone" {
    test_dir=$(build_sample -DLIBRA_VISIBILITY=HIDDEN \
        -DLIBRA_TEST_CXX_PRESET=default)
    run exported "$test_dir"
    assert_success
    assert_output --partial "sample_abi_internal"
}

@test "VISIBILITY: Bad value fails configuration" {
    run run_libra_cmake_sample_test "sample_abi" -DLIBRA_VISIBILITY=PROTECTED
    assert_failure
}

@test "VISIBILITY: LIBRA_OPT_INLINE=ON with DEFAULT exports everything" {
    test_dir=$(build_sample -DLIBRA_OPT_INLINE=ON -DLIBRA_VISIBILITY=DEFAULT)
    run exported "$test_dir"
    assert_success
    assert_output --partial "sample_abi_internal"

    run cmake "$test_dir"
    assert_success
    refute_output --partial "LIBRA_OPT_INLINE no longer controls symbol visibility"
}
