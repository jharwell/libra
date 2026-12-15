#!/usr/bin/env bats
#
# BATS tests for LIBRA_ABI
#
# LIBRA_ABI creates, for each of the project's SHARED libraries:
#   - abi-dump[-<target>]:  write <target>.abi to abi/ (abidw)
#   - abi-check[-<target>]: compare against it (abidiff), failing on any ABI
#                           change other than additions, unless the SONAME
#                           differs from the baseline's
#
# and compiles those libraries with -g, since libabigail needs debug info.
#
# sample_abi's API changes with LIBRA_TEST_ABI_VARIANT:
#   0 - baseline
#   1 - adds a function (compatible)
#   2 - adds a member to a struct used by an exported function
#   3 - removes an exported function
#

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Release
    command -v abidw > /dev/null && command -v abidiff > /dev/null \
        || skip "libabigail (abidw/abidiff) not found"
    export ABI_DIR="$BATS_TEST_TMPDIR/abi"
}

# configure_sample [CMAKE_OPTIONS...]
#
# Configure sample_abi with LIBRA_ABI=ON and the baseline in $ABI_DIR, not the
# source tree. Prints the build directory.
configure_sample() {
    run_libra_cmake_sample_test "sample_abi" -DLIBRA_ABI=ON \
        -DLIBRA_VISIBILITY=HIDDEN -DLIBRA_SOVERSION=1 \
        -DLIBRA_ABI_BASELINE_DIR="$ABI_DIR" "$@"
}

# dump_baseline [CMAKE_OPTIONS...]
#
# configure_sample, then write the baseline. Prints the build directory.
dump_baseline() {
    local test_dir
    test_dir=$(configure_sample "$@") || return 1
    if ! cmake --build "$test_dir" --target abi-dump \
         > "$test_dir/dump.log" 2>&1; then
        cat "$test_dir/dump.log" >&3
        return 1
    fi
    echo "$test_dir"
}

# check_variant TEST_DIR VARIANT [CMAKE_OPTIONS...]
#
# Reconfigure for VARIANT and run abi-check. Sets $status and $output.
check_variant() {
    local test_dir="$1" variant="$2"
    shift 2
    cmake "$test_dir" -DLIBRA_TEST_ABI_VARIANT="$variant" "$@" > /dev/null
    run cmake --build "$test_dir" --target abi-check
}

@test "ABI: OFF creates no ABI targets" {
    test_dir=$(run_libra_cmake_sample_test "sample_abi" -DLIBRA_SOVERSION=1)
    run cmake --build "$test_dir" --target abi-check
    assert_failure
}

@test "ABI: ON compiles shared libraries with -g in Release" {
    test_dir=$(configure_sample)
    run grep -o "\"command\": \"[^\"]*lib/api.cpp" "$test_dir/compile_commands.json"
    assert_success
    assert_output --regexp " -g( |$)"
}

@test "ABI: ON registers the targets for help-targets" {
    test_dir=$(configure_sample)
    run cat "$test_dir/libra_targets.json"
    assert_output --partial '"name": "abi-check"'
    assert_output --partial '"name": "abi-dump"'
    assert_output --partial '"category": "abi"'
}

@test "ABI: abi-check fails without a baseline" {
    test_dir=$(configure_sample)
    run cmake --build "$test_dir" --target abi-check
    assert_failure
    assert_output --partial "No ABI baseline for sample_abi"
}

@test "ABI: abi-dump writes the baseline" {
    test_dir=$(dump_baseline)
    local abi=("$ABI_DIR"/sample_abi-v*.abi)
    assert_file_exists "${abi[0]}"
    run grep "soname='libsample_abi.so.1'" "${abi[0]}"
    assert_success

    # Hidden symbols aren't part of the ABI.
    run grep "sample_abi_internal" "${abi[0]}"
    assert_failure
}

@test "ABI: No changes pass" {
    test_dir=$(dump_baseline)
    check_variant "$test_dir" 0
    assert_success
    assert_output --partial "sample_abi: no ABI changes"
}

@test "ABI: Added functions pass" {
    test_dir=$(dump_baseline)
    check_variant "$test_dir" 1
    assert_success
    assert_output --partial "compatible ABI additions only"
}

@test "ABI: Changed types fail" {
    test_dir=$(dump_baseline)
    check_variant "$test_dir" 2
    assert_failure
    assert_output --partial "type size changed"
}

@test "ABI: Removed functions fail" {
    test_dir=$(dump_baseline)
    check_variant "$test_dir" 3
    assert_failure
    assert_output --partial "1 Removed function"
}

@test "ABI: Changes pass with the SONAME bumped" {
    test_dir=$(dump_baseline)
    check_variant "$test_dir" 3 -DLIBRA_SOVERSION=2
    assert_success
    assert_output --partial "SONAME bumped libsample_abi.so.1 -> libsample_abi.so.2"
}

@test "ABI: Suppressions are applied" {
    test_dir=$(dump_baseline)
    printf '[suppress_type]\n  name = point\n' > "$test_dir/abi.suppr"
    check_variant "$test_dir" 2 -DLIBRA_ABI_SUPPRESSIONS="$test_dir/abi.suppr"
    assert_success
}

@test "ABI: Without shared libraries the umbrellas exist and do nothing" {
    test_dir=$(configure_sample -DLIBRA_TEST_LIBTYPE=STATIC)
    run cmake --build "$test_dir" --target abi-check
    assert_success
    run cmake --build "$test_dir" --target abi-dump
    assert_success

    run cmake "$test_dir"
    assert_output --partial "No shared libraries to check"
    assert_output --partial "No shared libraries to dump"
}

@test "ABI: Suppressions are applied when the baseline is written" {
    # abidw honours type suppressions marked drop=yes by leaving the type
    # out of the baseline. Before the fix abidw got no --suppressions at all.
    printf '[suppress_type]\n  name = point\n  drop = yes\n' > "$BATS_TEST_TMPDIR/abi.suppr"
    test_dir=$(dump_baseline -DLIBRA_ABI_SUPPRESSIONS="$BATS_TEST_TMPDIR/abi.suppr")
    run grep -c "name='point'" "$ABI_DIR"/*.abi
    assert_output "0"
}

@test "ABI: LIBRA_ABI_BASELINE_DIR is where abi-dump writes" {
    skip_if_tool_missing abidw abidiff
    local baseline="$BATS_TEST_TMPDIR/abi-baseline"
    test_dir=$(run_libra_cmake_sample_test "sample_abi" -DLIBRA_ABI=ON \
        -DLIBRA_SOVERSION=1 -DLIBRA_ABI_BASELINE_DIR="$baseline")

    run build_target "$test_dir" abi-dump
    assert_success
    run bash -c "ls '$baseline'/*.abi"
    assert_success
}
