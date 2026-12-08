#!/usr/bin/env bats
#
# BATS tests for LIBRA_SOVERSION
#
# LIBRA_SOVERSION sets the SOVERSION property of the project's shared
# libraries, which don't set it themselves, and VERSION to PROJECT_VERSION
# where unset. LIBRA warns about shared libraries without a SOVERSION:
#   - VERSION only: CMake uses the full version as the SONAME (WARNING)
#   - Neither:      the SONAME is unversioned (AUTHOR_WARNING), unless
#                   LIBRA_SOVERSION is "" to accept that
#
# sample_abi is project version 1.2.3 and builds a shared library.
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
    test_dir=$(run_libra_cmake_sample_test "sample_abi" "$@") || return 1
    if ! cmake --build "$test_dir" > "$test_dir/build.log" 2>&1; then
        cat "$test_dir/build.log" >&3
        return 1
    fi
    echo "$test_dir"
}

# soname TEST_DIR
#
# Print the SONAME of the built library.
soname() {
    local lib
    lib=$(find "$1" -name "libsample_abi.so*" -type f | head -n 1)
    [ -n "$lib" ] || { echo "no libsample_abi.so in $1" >&2; return 1; }
    readelf -d "$lib" | sed -n 's/.*Library soname: \[\(.*\)\]/\1/p'
}

@test "SOVERSION: Sets the SONAME and real name" {
    test_dir=$(build_sample -DLIBRA_SOVERSION=1)
    run soname "$test_dir"
    assert_success
    assert_output "libsample_abi.so.1"

    [ -f "$(find "$test_dir" -name libsample_abi.so.1.2.3 | head -n 1)" ]
    [ -L "$(find "$test_dir" -name libsample_abi.so.1 | head -n 1)" ]
}

@test "SOVERSION: Accepts MAJOR.MINOR" {
    test_dir=$(build_sample -DLIBRA_SOVERSION=0.1)
    run soname "$test_dir"
    assert_success
    assert_output "libsample_abi.so.0.1"
}

@test "SOVERSION: A target's own SOVERSION wins" {
    test_dir=$(build_sample -DLIBRA_SOVERSION=1 -DLIBRA_TEST_SOVERSION_PROP=3)
    run soname "$test_dir"
    assert_success
    assert_output "libsample_abi.so.3"
}

@test "SOVERSION: A target's own VERSION is kept" {
    test_dir=$(build_sample -DLIBRA_SOVERSION=1 -DLIBRA_TEST_VERSION_PROP=1.0.7)
    [ -f "$(find "$test_dir" -name libsample_abi.so.1.0.7 | head -n 1)" ]
}

@test "SOVERSION: Warns about VERSION without SOVERSION" {
    test_dir=$(build_sample -DLIBRA_TEST_VERSION_PROP=0.1.1)
    run soname "$test_dir"
    assert_output "libsample_abi.so.0.1.1"

    run cmake "$test_dir"
    assert_success
    assert_output --partial "has VERSION=0.1.1 but no SOVERSION"
}

@test "SOVERSION: Warns about an unversioned SONAME" {
    test_dir=$(build_sample)
    run soname "$test_dir"
    assert_output "libsample_abi.so"

    run cmake "$test_dir"
    assert_success
    assert_output --partial "has no SOVERSION"
}

@test "SOVERSION: Empty accepts an unversioned SONAME without warning" {
    test_dir=$(build_sample "-DLIBRA_SOVERSION=")
    run soname "$test_dir"
    assert_output "libsample_abi.so"

    run cmake "$test_dir"
    assert_success
    refute_output --partial "SOVERSION"
}

@test "SOVERSION: No warning for STATIC libraries" {
    test_dir=$(build_sample -DLIBRA_TEST_LIBTYPE=STATIC)
    run cmake "$test_dir"
    assert_success
    refute_output --partial "SOVERSION"
}

@test "SOVERSION: Bad value fails configuration" {
    run run_libra_cmake_sample_test "sample_abi" -DLIBRA_SOVERSION=one
    assert_failure
}

# ------------------------------------------------------------------------------
# Subprojects
# ------------------------------------------------------------------------------

# With LIBRA_TEST_WITH_DEP, sample_abi adds a LIBRA project as a subproject,
# whose shared library has an undefined symbol and an unmarked function. Like
# LIBRA's compiler flags, the library interface settings apply only to the
# top-level project, so they leave it alone.
@test "SOVERSION: Library interface settings don't apply to LIBRA subprojects" {
    test_dir=$(build_sample -DLIBRA_TEST_WITH_DEP=ON -DLIBRA_SOVERSION=1 \
        -DLIBRA_VISIBILITY=HIDDEN -DLIBRA_NO_UNDEFINED=ON)
    # NO_UNDEFINED: build_sample fails if the build does, so the subproject
    # linked despite its undefined symbol.

    lib=$(find "$test_dir" -name "libsample_abi_dep.so*" -type f | head -n 1)
    [ -n "$lib" ]

    # SONAME: unversioned, and no warnings about it
    run readelf -d "$lib"
    assert_output --partial "Library soname: [libsample_abi_dep.so.1]"

    run cmake "$test_dir"
    assert_success
    refute_output --partial "sample_abi_dep has no SOVERSION"

    # Visibility: default
    run nm -D --defined-only "$lib"
    assert_output --partial "sample_abi_dep_fn"
}
