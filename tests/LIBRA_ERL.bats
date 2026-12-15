#!/usr/bin/env bats
#
# BATS tests for LIBRA_ERL (Event Reporting Level / Logging Level)
#
# LIBRA_ERL controls logging/event reporting levels:
#   - NONE:    No logging
#   - ERROR:   Error level only
#   - WARN:    Warning and above
#   - INFO:    Info and above
#   - DEBUG:   Debug and above
#   - TRACE:   Trace and above
#   - ALL:     All logging levels
#   - INHERIT: Inherit from parent project (default)
#
# All eight values go through the same _gen_erl_defs macro, so representative
# boundary values (NONE, a middle value, ALL, INHERIT) provide the same
# confidence as testing every level individually at a fraction of the cost.
#

load test_helpers

setup() {
    setup_libra_test
}

# ==============================================================================
# Cache variable — boundary values cover the full enum
# ==============================================================================

@test "ERL: LIBRA_ERL=NONE stores value in cache" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=NONE)

    assert_cache_value "$test_dir" "LIBRA_ERL" "NONE"
}

@test "ERL: LIBRA_ERL=DEBUG stores value in cache" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=DEBUG)

    assert_cache_value "$test_dir" "LIBRA_ERL" "DEBUG"
}

@test "ERL: LIBRA_ERL=ALL stores value in cache" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=ALL)

    assert_cache_value "$test_dir" "LIBRA_ERL" "ALL"
}

@test "ERL: LIBRA_ERL=INHERIT stores value in cache" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=INHERIT)

    assert_cache_value "$test_dir" "LIBRA_ERL" "INHERIT"
}

@test "ERL: Default value is INHERIT" {
    test_dir=$(run_libra_cmake_test "c")

    assert_cache_value "$test_dir" "LIBRA_ERL" "INHERIT"
}

@test "ERL: Works with C++ projects" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ERL=DEBUG)

    assert_cache_value "$test_dir" "LIBRA_ERL" "DEBUG"
}

@test "ERL: Cache variable persists across reconfiguration" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=ERROR)

    assert_cache_value "$test_dir" "LIBRA_ERL" "ERROR"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_ERL" "ERROR"
}

@test "ERL: Can change value on reconfiguration" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=ERROR)

    assert_cache_value "$test_dir" "LIBRA_ERL" "ERROR"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_ERL=DEBUG --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_ERL" "DEBUG"
}

# ==============================================================================
# Compile-time define propagation
#
# The cache variable being set is necessary but not sufficient — these tests
# verify the value actually reaches the compiler as a define.  The macro
# matches levels in order, so every level is checked once (in a single
# configure-per-level loop) to catch ordering/substring mistakes.
# ==============================================================================

@test "ERL: LIBRA_ERL=NONE sets LIBRA_ERL=LIBRA_ERL_NONE define on target" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=NONE)

    assert_define_present "$test_dir" "c" "LIBRA_ERL=LIBRA_ERL_NONE"
}

@test "ERL: LIBRA_ERL=DEBUG sets LIBRA_ERL=LIBRA_ERL_DEBUG define on target" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=DEBUG)

    assert_define_present "$test_dir" "c" "LIBRA_ERL=LIBRA_ERL_DEBUG"
}

@test "ERL: LIBRA_ERL=ALL sets LIBRA_ERL=LIBRA_ERL_ALL define on target" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=ALL)

    assert_define_present "$test_dir" "c" "LIBRA_ERL=LIBRA_ERL_ALL"
}

@test "ERL: LIBRA_ERL=INHERIT does not set a LIBRA_ERL define on target" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=INHERIT)

    assert_define_absent "$test_dir" "c" "LIBRA_ERL"
}

@test "ERL: define propagates to C++ targets" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ERL=DEBUG)

    assert_define_present "$test_dir" "cxx" "LIBRA_ERL=LIBRA_ERL_DEBUG"
}

@test "ERL: every level maps to its own define" {
    for level in FATAL ERROR WARN INFO TRACE; do
        test_dir=$(run_libra_cmake_test "c" -DLIBRA_ERL=$level)
        assert_define_present "$test_dir" "c" "LIBRA_ERL=LIBRA_ERL_${level}"
    done
}

# ==============================================================================
# Validation
# ==============================================================================

@test "ERL: unknown level is rejected at configure time" {
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_ERL=BOGUS
    assert_failure
    assert_output --partial "LIBRA_ERL="
}

@test "ERL: a near-miss level name is rejected, not mapped to a substring" {
    # "WARNING" contains "WARN"; it must not silently become LIBRA_ERL_WARN.
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_ERL=WARNING
    assert_failure
    assert_output --partial "LIBRA_ERL="
}

@test "ERL: a value that merely contains a level name is rejected" {
    # Old substring matching took WARNING as WARN.
    COMPILER_TYPE=gnu
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_ERL=WARNING
    assert_failure
    assert_output --partial "LIBRA_ERL='WARNING' is not valid"
}
