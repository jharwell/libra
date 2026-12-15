#!/usr/bin/env bats
#
# BATS tests for LIBRA_PGO (Profile-Guided Optimization)
#
# LIBRA_PGO controls profile-guided optimization:
#   - NONE: No PGO (default)
#   - GEN:  Adds -fprofile-generate (compile and link)
#   - USE:  Adds -fprofile-use (compile and link)
#
# All three compilers (GNU, Clang, Intel) use identical flags.
# Flags appear in BOTH COMPILE_FLAGS and LINK_FLAGS.
# Build type: Release (matches the shell test).
#
# Typical workflow:
#   1. Build with LIBRA_PGO=GEN
#   2. Run the binary to generate profile data (*.profraw, default.profdata, etc.)
#   3. Rebuild with LIBRA_PGO=USE (consuming the profile data)
#
# These tests only check flag presence/absence, not the full workflow.
#

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Release
    export LIBRA_DIR="${LIBRA_DIR:-$(cd "$BATS_TEST_DIRNAME/.." && pwd)}"
}

# ==============================================================================
# NONE — no PGO
# ==============================================================================

@test "PGO: GNU/C NONE does not add -fprofile-generate" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_PGO=NONE)

    assert_compile_flag_absent "$test_dir" "c" "-fprofile-generate"
    assert_link_flag_absent "$test_dir" "c" "-fprofile-generate"
}

@test "PGO: GNU/C NONE does not add -fprofile-use" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_PGO=NONE)

    assert_compile_flag_absent "$test_dir" "c" "-fprofile-use"
    assert_link_flag_absent "$test_dir" "c" "-fprofile-use"
}

@test "PGO: GNU/C++ NONE does not add -fprofile-generate" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_PGO=NONE)

    assert_compile_flag_absent "$test_dir" "cxx" "-fprofile-generate"
    assert_link_flag_absent "$test_dir" "cxx" "-fprofile-generate"
}

@test "PGO: GNU/C++ NONE does not add -fprofile-use" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_PGO=NONE)

    assert_compile_flag_absent "$test_dir" "cxx" "-fprofile-use"
    assert_link_flag_absent "$test_dir" "cxx" "-fprofile-use"
}

# ==============================================================================
# GNU - full PGO workflow (GEN → run binary → USE)
# ==============================================================================

@test "PGO: GNU/C full workflow - GEN then USE" {
    COMPILER_TYPE=gnu
    CMAKE_BUILD_TYPE=Release

    # Use same test_dir for both GEN and USE phases
    test_dir="$BATS_TEST_TMPDIR/pgo_gnu_c"
    rm -rf "$test_dir"

    # Phase 1: GEN - generate profile data
    mkdir -p "$test_dir" && cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_C_COMPILER=gcc \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=GEN \
        -DLIBRA_TEST_LANGUAGE=C
    assert_success

    run make
    assert_success

    # Verify GEN flags
    assert_compile_and_link_flag_present "$test_dir" "c" "-fprofile-generate"
    assert_compile_flag_absent "$test_dir" "c" "-fprofile-use"

    # Run binary to generate profile data
    run "$test_dir/bin/sample_build_info"
    assert_success

    # Phase 2: USE - rebuild with profile data
    # Clean build artifacts but keep profile data
    rm -rf "$test_dir/CMakeFiles" "$test_dir/CMakeCache.txt" "$test_dir/Makefile"
    rm -rf "$test_dir/bin" "$test_dir/build_info"

    cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_C_COMPILER=gcc \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=USE \
        -DLIBRA_TEST_LANGUAGE=C
    assert_success

    # Verify USE flags (don't need to make, just check flags)
    assert_compile_and_link_flag_present "$test_dir" "c" "-fprofile-use"
    assert_compile_flag_absent "$test_dir" "c" "-fprofile-generate"
}

@test "PGO: GNU/C++ full workflow - GEN then USE" {
    COMPILER_TYPE=gnu
    CMAKE_BUILD_TYPE=Release

    test_dir="$BATS_TEST_TMPDIR/pgo_gnu_cxx"
    rm -rf "$test_dir"

    # Phase 1: GEN
    mkdir -p "$test_dir" && cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_CXX_COMPILER=g++ \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=GEN \
        -DLIBRA_TEST_LANGUAGE=CXX
    assert_success

    run make
    assert_success

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fprofile-generate"

    # Run binary to generate profile data
    run "$test_dir/bin/sample_build_info"
    assert_success

    # Phase 2: USE
    rm -rf "$test_dir/CMakeFiles" "$test_dir/CMakeCache.txt" "$test_dir/Makefile"
    rm -rf "$test_dir/bin" "$test_dir/build_info"

    cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_CXX_COMPILER=g++ \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=USE \
        -DLIBRA_TEST_LANGUAGE=CXX
    assert_success

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fprofile-use"
}

# ==============================================================================
# Clang - full PGO workflow (GEN → run binary → merge profiles → USE)
# ==============================================================================

@test "PGO: Clang/C full workflow - GEN then USE with profdata merge" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    CMAKE_BUILD_TYPE=Release

    test_dir="$BATS_TEST_TMPDIR/pgo_clang_c"
    rm -rf "$test_dir"

    # Phase 1: GEN
    mkdir -p "$test_dir" && cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_C_COMPILER=clang \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=GEN \
        -DLIBRA_TEST_LANGUAGE=C
    assert_success

    run make
    assert_success

    assert_compile_and_link_flag_present "$test_dir" "c" "-fprofile-generate"
    assert_compile_flag_absent "$test_dir" "c" "-fprofile-use"

    # Run binary to generate .profraw files
    run "$test_dir/bin/sample_build_info"
    assert_success

    # Merge profile data (Clang-specific step)
    if command -v llvm-profdata; then
        # Profiles go to <build>/pgo, which is also where USE reads default.profdata.
        run llvm-profdata merge -o pgo/default.profdata pgo/default*.profraw
    else
        skip "llvm-profdata not found"
    fi

    assert_success

    # Phase 2: USE
    rm -rf "$test_dir/CMakeFiles" "$test_dir/CMakeCache.txt" "$test_dir/Makefile"
    rm -rf "$test_dir/bin" "$test_dir/build_info"

    cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_C_COMPILER=clang \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=USE \
        -DLIBRA_TEST_LANGUAGE=C
    assert_success

    assert_compile_and_link_flag_present "$test_dir" "c" "-fprofile-use"
    assert_compile_flag_absent "$test_dir" "c" "-fprofile-generate"
}

@test "PGO: Clang/C++ full workflow - GEN then USE with profdata merge" {
    skip_if_compiler_missing "clang" "cxx"
    COMPILER_TYPE=clang
    CMAKE_BUILD_TYPE=Release

    test_dir="$BATS_TEST_TMPDIR/pgo_clang_cxx"
    rm -rf "$test_dir"

    # Phase 1: GEN
    mkdir -p "$test_dir" && cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_CXX_COMPILER=clang++ \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=GEN \
        -DLIBRA_TEST_LANGUAGE=CXX
    assert_success

    run make
    assert_success

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fprofile-generate"

    # Run binary
    run "$test_dir/bin/sample_build_info"
    assert_success

    # Merge profile data
    cd "$test_dir"
    if command -v llvm-profdata-17 &> /dev/null; then
        run llvm-profdata-17 merge -o default.profdata default*.profraw
    elif command -v llvm-profdata &> /dev/null; then
        # Profiles go to <build>/pgo, which is also where USE reads default.profdata.
        run llvm-profdata merge -o pgo/default.profdata pgo/default*.profraw
    else
        skip "llvm-profdata not found"
    fi
    assert_success

    # Phase 2: USE
    rm -rf "$test_dir/CMakeFiles" "$test_dir/CMakeCache.txt" "$test_dir/Makefile"
    rm -rf "$test_dir/bin" "$test_dir/build_info"

    cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_CXX_COMPILER=clang++ \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=USE \
        -DLIBRA_TEST_LANGUAGE=CXX
    assert_success

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fprofile-use"
}

# ==============================================================================
# Intel - full PGO workflow (GEN → run binary → USE)
# ==============================================================================

@test "PGO: Intel/C full workflow - GEN then USE" {
    skip_if_compiler_missing "intel" "c"
    COMPILER_TYPE=intel
    CMAKE_BUILD_TYPE=Release

    test_dir="$BATS_TEST_TMPDIR/pgo_intel_c"
    rm -rf "$test_dir"

    # Phase 1: GEN
    mkdir -p "$test_dir" && cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_C_COMPILER=icx \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=GEN \
        -DLIBRA_TEST_LANGUAGE=C
    assert_success

    run make
    assert_success

    assert_compile_and_link_flag_present "$test_dir" "c" "-fprofile-generate"
    assert_compile_flag_absent "$test_dir" "c" "-fprofile-use"

    # Run binary to generate profile data
    run "$test_dir/bin/sample_build_info"
    assert_success

    # Phase 2: USE
    rm -rf "$test_dir/CMakeFiles" "$test_dir/CMakeCache.txt" "$test_dir/Makefile"
    rm -rf "$test_dir/bin" "$test_dir/build_info"

    cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_C_COMPILER=icx \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=USE \
        -DLIBRA_TEST_LANGUAGE=C
    assert_success

    assert_compile_and_link_flag_present "$test_dir" "c" "-fprofile-use"
    assert_compile_flag_absent "$test_dir" "c" "-fprofile-generate"
}

@test "PGO: Intel/C++ full workflow - GEN then USE" {
    skip_if_compiler_missing "intel" "cxx"
    COMPILER_TYPE=intel
    CMAKE_BUILD_TYPE=Release

    test_dir="$BATS_TEST_TMPDIR/pgo_intel_cxx"
    rm -rf "$test_dir"

    # Phase 1: GEN
    mkdir -p "$test_dir" && cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_CXX_COMPILER=icpx \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=GEN \
        -DLIBRA_TEST_LANGUAGE=CXX
    assert_success

    run make
    assert_success

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fprofile-generate"

    # Run binary to generate profile data
    run "$test_dir/bin/sample_build_info"
    assert_success

    # Phase 2: USE
    rm -rf "$test_dir/CMakeFiles" "$test_dir/CMakeCache.txt" "$test_dir/Makefile"
    rm -rf "$test_dir/bin" "$test_dir/build_info"

    cd "$test_dir"
    run cmake "$LIBRA_DIR/tests/sample_build_info" \
        -DCMAKE_CXX_COMPILER=icpx \
        -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO=USE \
        -DLIBRA_TEST_LANGUAGE=CXX
    assert_success

    assert_compile_and_link_flag_present "$test_dir" "cxx" "-fprofile-use"
}

# ==============================================================================
# Default behaviour
# ==============================================================================

@test "PGO: Default (NONE) does not add PGO flags" {
    # LIBRA_PGO defaults to NONE
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c")

    assert_compile_flag_absent "$test_dir" "c" "-fprofile-generate"
    assert_compile_flag_absent "$test_dir" "c" "-fprofile-use"
}

@test "PGO: Cache variable persists across reconfiguration" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_PGO=GEN)

    assert_cache_value "$test_dir" "LIBRA_PGO" "GEN"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_PGO" "GEN"
}

@test "PGO: Can change value on reconfiguration" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_PGO=GEN)

    assert_cache_value "$test_dir" "LIBRA_PGO" "GEN"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_PGO=USE --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_PGO" "USE"
}

# ==============================================================================
# Validation
# ==============================================================================

@test "PGO: unknown value is rejected at configure time" {
    COMPILER_TYPE=gnu
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_PGO=BOGUS
    assert_failure
    assert_output --partial "LIBRA_PGO"
}

# ==============================================================================
# Two build directories (the cookbook workflow)
# ==============================================================================

@test "PGO: GNU/C USE build in another directory reads the GEN profiles" {
    COMPILER_TYPE=gnu
    # Needs -fprofile-prefix-path (GCC 11+); older GCC gets a configure
    # warning instead (tested below).
    skip_if_gcc_older_than 10
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_PGO=GEN -DCMAKE_BUILD_TYPE=Release
    assert_success
    gen_dir=$(try_configure_build_dir "$output")
    run cmake --build "$gen_dir"
    assert_success
    run "$gen_dir/bin/sample_build_info"
    run bash -c "ls '$gen_dir'/pgo/*.gcda"
    assert_success

    # -Wmissing-profile makes a profile the USE build can't find visible.
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_PGO=USE -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO_PROFILE_PATH="$gen_dir/pgo" -DCMAKE_C_FLAGS=-Wmissing-profile
    assert_success
    use_dir=$(try_configure_build_dir "$output")
    run cmake --build "$use_dir"
    assert_success
    refute_output --partial "profile count data file not found"
}

@test "PGO: GCC before 11 warns that another directory's profiles won't match" {
    COMPILER_TYPE=gnu
    local v
    v=$(${CXX_COMPILER_EXEC["gnu"]} -dumpversion | cut -d. -f1)
    [[ "$v" -lt 11 ]] || skip "g++ $v has -fprofile-prefix-path"
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_PGO=USE -DCMAKE_BUILD_TYPE=Release \
        -DLIBRA_PGO_PROFILE_PATH="$BATS_TEST_TMPDIR/pgo"
    assert_success
    assert_output_flat "This GCC has no -fprofile-prefix-path"
}

@test "PGO: USE without LIBRA_PGO_PROFILE_PATH reads <build>/pgo" {
    COMPILER_TYPE=gnu
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_PGO=USE)

    assert_compile_command_flag_present "$test_dir" "-fprofile-use=$test_dir/pgo"
}
