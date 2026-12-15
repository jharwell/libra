#!/usr/bin/env bats
#
# BATS tests for LIBRA_ANALYSIS (Static Analysis)
#
# LIBRA_ANALYSIS controls whether static analysis targets are created:
#   - ON:  Creates analyze and fix umbrella targets plus per-tool subtargets
#   - OFF: No analysis targets created (default)
#
# Analysis targets when ON:
#   - analyze:              Run all static analyzers
#   - fix:                  Run all auto-fixers
#   - analyze-clang-check:  Clang static analyzer
#   - analyze-clang-tidy:   Clang-tidy checker (with per-category subtargets)
#   - analyze-cppcheck:     Cppcheck analyzer
#   - fix-clang-tidy:       Clang-tidy auto-fixer
#   - fix-clang-check:      Clang-check auto-fixer
#
# Format targets (format, format-check, format-clang, format-cmake, etc.)
# are controlled by LIBRA_FORMAT and are tested in LIBRA_FORMAT.bats.
#
# Note: LIBRA_ANALYSIS=ON also enables LIBRA_FORMAT internally, so format
# targets ARE present when LIBRA_ANALYSIS=ON.  Those assertions live in
# LIBRA_FORMAT.bats, not here.
#

load test_helpers

setup() {
    setup_libra_test
}

# ==============================================================================
# ON — analysis targets created
# ==============================================================================

@test "ANALYSIS: LIBRA_ANALYSIS=ON creates all analysis targets (C)" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ANALYSIS=ON)

    assert_target_exists "$test_dir" "analyze"
    assert_target_exists "$test_dir" "fix"
    assert_target_exists "$test_dir" "analyze-clang-check"
    assert_target_exists "$test_dir" "analyze-clang-tidy"
    assert_target_exists "$test_dir" "analyze-cppcheck"
    assert_target_exists "$test_dir" "fix-clang-tidy"
    assert_target_exists "$test_dir" "fix-clang-check"
}

@test "ANALYSIS: LIBRA_ANALYSIS=ON creates all analysis targets (C++)" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)

    assert_target_exists "$test_dir" "analyze"
    assert_target_exists "$test_dir" "fix"
    assert_target_exists "$test_dir" "analyze-clang-check"
    assert_target_exists "$test_dir" "analyze-clang-tidy"
    assert_target_exists "$test_dir" "analyze-cppcheck"
    assert_target_exists "$test_dir" "fix-clang-tidy"
    assert_target_exists "$test_dir" "fix-clang-check"
}

# ==============================================================================
# OFF — analysis targets absent
# ==============================================================================

@test "ANALYSIS: LIBRA_ANALYSIS=OFF creates no analysis targets (C)" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ANALYSIS=OFF)

    assert_target_absent "$test_dir" "analyze"
    assert_target_absent "$test_dir" "fix"
    assert_target_absent "$test_dir" "analyze-clang-check"
    assert_target_absent "$test_dir" "analyze-clang-tidy"
    assert_target_absent "$test_dir" "analyze-cppcheck"
    assert_target_absent "$test_dir" "fix-clang-tidy"
    assert_target_absent "$test_dir" "fix-clang-check"
}

@test "ANALYSIS: LIBRA_ANALYSIS=OFF creates no analysis targets (C++)" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=OFF)

    assert_target_absent "$test_dir" "analyze"
    assert_target_absent "$test_dir" "fix"
    assert_target_absent "$test_dir" "analyze-clang-check"
    assert_target_absent "$test_dir" "analyze-clang-tidy"
    assert_target_absent "$test_dir" "analyze-cppcheck"
    assert_target_absent "$test_dir" "fix-clang-tidy"
    assert_target_absent "$test_dir" "fix-clang-check"
}

@test "ANALYSIS: Default (unset) creates no analysis targets" {
    test_dir=$(run_libra_cmake_test "c")

    assert_target_absent "$test_dir" "analyze"
    assert_target_absent "$test_dir" "fix"
}

# ==============================================================================
# Per-category clang-tidy subtargets
# ==============================================================================

@test "ANALYSIS: LIBRA_ANALYSIS=ON creates all clang-tidy category subtargets" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)

    for category in clang-analyzer-core abseil cppcoreguidelines readability hicpp \
                    bugprone cert performance portability concurrency modernize misc google; do
        assert_target_exists "$test_dir" "analyze-clang-tidy-${category}"
    done
}

@test "ANALYSIS: LIBRA_ANALYSIS=OFF creates no clang-tidy category subtargets" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=OFF)

    for category in clang-analyzer-core abseil cppcoreguidelines readability hicpp \
                    bugprone cert performance portability concurrency modernize misc google; do
        assert_target_absent "$test_dir" "analyze-clang-tidy-${category}"
    done
}

# ==============================================================================
# LIBRA_USE_COMPDB interaction
# ==============================================================================

@test "ANALYSIS: LIBRA_USE_COMPDB=YES creates analysis targets" {
    skip_if_compiler_missing "clang" "c"
    COMPILER_TYPE=clang
    test_dir=$(run_libra_cmake_test "c" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_USE_COMPDB=YES)

    assert_target_exists "$test_dir" "analyze"
    assert_target_exists "$test_dir" "analyze-clang-tidy"
    assert_target_exists "$test_dir" "analyze-clang-check"
}

@test "ANALYSIS: LIBRA_USE_COMPDB=NO creates analysis targets" {
    test_dir=$(run_libra_cmake_test "c" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_USE_COMPDB=NO)

    assert_target_exists "$test_dir" "analyze"
    assert_target_exists "$test_dir" "analyze-clang-tidy"
    assert_target_exists "$test_dir" "analyze-clang-check"
}

# ==============================================================================
# LIBRA_CLANG_TOOLS_USE_FIXED_DB
# ==============================================================================

@test "ANALYSIS: LIBRA_CLANG_TOOLS_USE_FIXED_DB=YES creates analysis targets" {
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_USE_COMPDB=NO \
        -DLIBRA_CLANG_TOOLS_USE_FIXED_DB=YES)

    assert_target_exists "$test_dir" "analyze"
    assert_target_exists "$test_dir" "analyze-clang-tidy"
    assert_target_exists "$test_dir" "analyze-clang-check"
}

@test "ANALYSIS: LIBRA_CLANG_TOOLS_USE_FIXED_DB=NO creates analysis targets" {
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_USE_COMPDB=NO \
        -DLIBRA_CLANG_TOOLS_USE_FIXED_DB=NO)

    assert_target_exists "$test_dir" "analyze"
    assert_target_exists "$test_dir" "analyze-clang-tidy"
    assert_target_exists "$test_dir" "analyze-clang-check"
}

@test "ANALYSIS: LIBRA_CLANG_TOOLS_USE_FIXED_DB stored in cache" {
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_CLANG_TOOLS_USE_FIXED_DB=YES)

    assert_cache_value "$test_dir" "LIBRA_CLANG_TOOLS_USE_FIXED_DB" "YES"
}

# ==============================================================================
# Cache persistence
# ==============================================================================

@test "ANALYSIS: Cache variable persists across reconfiguration" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ANALYSIS=ON)

    assert_cache_value "$test_dir" "LIBRA_ANALYSIS" "ON"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_ANALYSIS" "ON"
}

@test "ANALYSIS: Can change value on reconfiguration" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ANALYSIS=ON)

    assert_cache_value "$test_dir" "LIBRA_ANALYSIS" "ON"

    cd "$test_dir"
    run cmake "$BATS_TEST_DIRNAME/sample_build_info" -DLIBRA_ANALYSIS=OFF --log-level=ERROR
    assert_success

    assert_cache_value "$test_dir" "LIBRA_ANALYSIS" "OFF"
}

# ==============================================================================
# Header stub generation
# ==============================================================================

@test "ANALYSIS: stub directory created when project has public headers" {
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_TEST_STUBS=ON)

    assert_dir_exists "$test_dir/libra_header_stubs"
}

@test "ANALYSIS: stub file generated for uncovered public header" {
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_TEST_STUBS=ON)

    run find "$test_dir/libra_header_stubs" -name "*.cpp" -o -name "*.c"
    assert_success
    assert_output
}

@test "ANALYSIS: stub file is included in analysis stubs library target" {
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_TEST_STUBS=ON)

    assert_target_exists "$test_dir" "_sample_build_info_analysis_stubs"
}

@test "ANALYSIS: no stub files created when project has no public headers" {
    # Default sample_build_info has no INTERFACE_INCLUDE_DIRECTORIES
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)

    # Either no stubs dir, or it exists but contains no stub files
    if [ -d "$test_dir/libra_header_stubs" ]; then
        run find "$test_dir/libra_header_stubs" -name "*.cpp" -o -name "*.c"
        refute_output
    fi
}

@test "ANALYSIS: stale stub pruning does not break reconfiguration" {
    # First configure with stubs enabled
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_TEST_STUBS=ON)

    # Reconfigure — _libra_prune_stale_stubs must not error
    run reconfigure_libra_test "$test_dir" "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_TEST_STUBS=ON
    assert_success
}

# ==============================================================================
# Duplicate target registration guard
# ==============================================================================

@test "ANALYSIS: registering multiple targets does not error on reconfiguration (C++)" {
    # Previously, calling _libra_register_clang_tidy more than once (e.g. for a
    # library and an executable in the same project) would fail with a duplicate
    # target error because add_custom_target(analyze-clang-tidy) was called
    # unconditionally. The guard (if(NOT TARGET ...)) fixes this.
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_TEST_MULTI_TARGET=ON)

    assert_target_exists "$test_dir" "analyze-clang-tidy"
    assert_target_exists "$test_dir" "fix-clang-tidy"
}

@test "ANALYSIS: registering multiple targets does not error on reconfiguration (C)" {
    test_dir=$(run_libra_cmake_test "c" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_TEST_MULTI_TARGET=ON)

    assert_target_exists "$test_dir" "analyze-clang-tidy"
    assert_target_exists "$test_dir" "fix-clang-tidy"
}

# ==============================================================================
# misc-include-cleaner header/source filtering
# ==============================================================================

@test "ANALYSIS: misc category subtarget exists for headers in category mode (C++)" {
    # misc-include-cleaner should produce a per-file target for header files.
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON)

    # At least one analyze-clang-tidy-misc-* per-file target must exist.
    run bash -c "cmake --build '$test_dir' --target help 2>/dev/null | grep -q 'analyze-clang-tidy-misc-'"
    assert_success
}

@test "ANALYSIS: misc category subtarget not created for source files in category mode (C++)" {
    # misc-include-cleaner is noise on .cpp files; no per-file misc target
    # should be created for sources.
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON)

    # Per-file misc targets must only correspond to header files. We check that
    # no target name contains both "misc" and a known source file stem.
    run bash -c "cmake --build '$test_dir' --target help 2>/dev/null | grep 'analyze-clang-tidy-misc-' | grep -q '_cpp'"
    assert_failure
}

@test "ANALYSIS: non-misc category subtargets not created for headers in category mode (C++)" {
    # All non-misc categories should skip header files.
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON)

    for category in bugprone cert cppcoreguidelines modernize readability performance; do
        run bash -c "cmake --build '$test_dir' --target help 2>/dev/null | grep 'analyze-clang-tidy-${category}-' | grep -q '_hpp'"
        assert_failure
    done
}

# ==============================================================================
# Fixed-DB sentinel path
# ==============================================================================

@test "ANALYSIS: fixed-DB sentinel path appears in build rules when LIBRA_USE_COMPDB=NO and FIXED_DB=YES" {
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_USE_COMPDB=NO \
        -DLIBRA_CLANG_TOOLS_USE_FIXED_DB=YES)

    run grep -r "libra-fixed-db-sentinel" "$test_dir"
    assert_success
}

@test "ANALYSIS: fixed-DB sentinel path does not appear when LIBRA_USE_COMPDB=YES" {
    skip_if_compiler_missing "clang" "cxx"
    test_dir=$(run_libra_cmake_test "cxx" \
        -DLIBRA_ANALYSIS=ON \
        -DLIBRA_USE_COMPDB=YES)

    run grep -r "libra-fixed-db-sentinel" "$test_dir"
    assert_failure
}

# ==============================================================================
# LIBRA_ANALYSIS_LANGUAGE
#
# sample_build_info's src/ holds both main.c and main.cpp, so the language
# setting decides which of them get per-file analysis targets.
# ==============================================================================

@test "ANALYSIS_LANGUAGE: C selects .c sources for analysis" {
    test_dir=$(run_libra_cmake_test "c" -DLIBRA_ANALYSIS=ON \
        -DLIBRA_ANALYSIS_LANGUAGE=C)

    run bash -c "cmake --build '$test_dir' --target help 2>/dev/null | grep 'analyze-clang-tidy-bugprone-' "
    assert_success
    assert_output --partial "main_c"
    refute_output --partial "main_cpp"
}

@test "ANALYSIS_LANGUAGE: CXX (default) selects .cpp sources for analysis" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)

    run bash -c "cmake --build '$test_dir' --target help 2>/dev/null | grep 'analyze-clang-tidy-bugprone-' "
    assert_success
    assert_output --partial "main_cpp"
    refute_output --partial "main_c "
}

# ==============================================================================
# clang-tidy tuning variables
# ==============================================================================

@test "CLANG_TIDY_CATEGORIES: only the listed categories get targets" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        "-DLIBRA_CLANG_TIDY_CATEGORIES=bugprone;cert")

    assert_target_exists "$test_dir" "analyze-clang-tidy-bugprone"
    assert_target_exists "$test_dir" "analyze-clang-tidy-cert"
    assert_target_absent "$test_dir" "analyze-clang-tidy-readability"
    assert_target_absent "$test_dir" "analyze-clang-tidy-modernize"
}

@test "CLANG_TIDY_CATEGORIES: fix targets follow the same category list" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        "-DLIBRA_CLANG_TIDY_CATEGORIES=bugprone;cert")

    assert_target_exists "$test_dir" "fix-clang-tidy-bugprone"
    assert_target_absent "$test_dir" "fix-clang-tidy-readability"
}

@test "CLANG_TIDY_CHECKS_CONFIG: appended to the per-category --checks" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        "-DLIBRA_CLANG_TIDY_CHECKS_CONFIG=,-bugprone-libra-test-sentinel")

    assert_build_command_contains "$test_dir" "analyze-clang-tidy-bugprone" \
        "bugprone*,-bugprone-libra-test-sentinel"
}

@test "CLANG_TIDY_EXTRA_ARGS: passed to clang-tidy" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        "-DLIBRA_CLANG_TIDY_EXTRA_ARGS=--extra-arg=-DLIBRA_TEST_SENTINEL")

    assert_build_command_contains "$test_dir" "analyze-clang-tidy-bugprone" \
        "--extra-arg=-DLIBRA_TEST_SENTINEL"
}

@test "CLANG_TIDY_FILEPATH: used as --config-file" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        -DLIBRA_CLANG_TIDY_FILEPATH="$LIBRA_TESTS_DIR/fixtures/clang-tidy-minimal")

    assert_build_command_contains "$test_dir" "analyze-clang-tidy-bugprone" \
        "--config-file=$LIBRA_TESTS_DIR/fixtures/clang-tidy-minimal"
}

@test "CLANG_TIDY_FILEPATH: default points at a config file that exists" {
    # The default lives in LIBRA's dots/ directory, which must ship with
    # every consumption mode (in-situ, installed, CPM, conan).
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)

    # build_command_for is a shell function, so it can't run under bash -c.
    local cfg
    cfg=$(build_command_for "$test_dir" analyze-clang-tidy-bugprone |
        grep -o -- '--config-file=[^ ]*' | head -1 | cut -d= -f2)
    assert [ -n "$cfg" ]
    assert_file_exists "$cfg"
}

# ==============================================================================
# Running the analysis targets
#
# The tests above inspect generated commands. These run clang-tidy for real,
# once per compilation-database mode, using a fixture config so the outcome
# does not depend on LIBRA's dots/ defaults.
# ==============================================================================

@test "RUN: analyze-clang-tidy-bugprone runs with a compilation database" {
    skip_if_tool_missing clang-tidy
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        -DLIBRA_CLANG_TIDY_FILEPATH="$LIBRA_TESTS_DIR/fixtures/clang-tidy-minimal")

    run build_target "$test_dir" analyze-clang-tidy-bugprone
    assert_success
}

@test "RUN: analyze-clang-tidy-bugprone runs with the fixed-DB mode" {
    skip_if_tool_missing clang-tidy
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        -DLIBRA_USE_COMPDB=NO -DLIBRA_CLANG_TOOLS_USE_FIXED_DB=YES \
        -DLIBRA_CLANG_TIDY_FILEPATH="$LIBRA_TESTS_DIR/fixtures/clang-tidy-minimal")

    run build_target "$test_dir" analyze-clang-tidy-bugprone
    assert_success
}

@test "RUN: analyze-clang-tidy-bugprone runs with the ad-hoc DB mode" {
    # LIBRA_USE_COMPDB=NO + LIBRA_CLANG_TOOLS_USE_FIXED_DB=NO is the only path
    # through libra_analyze_clang_build_adhocdb_for_target().
    skip_if_tool_missing clang-tidy
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        -DLIBRA_USE_COMPDB=NO -DLIBRA_CLANG_TOOLS_USE_FIXED_DB=NO \
        -DLIBRA_CLANG_TIDY_FILEPATH="$LIBRA_TESTS_DIR/fixtures/clang-tidy-minimal")

    run build_target "$test_dir" analyze-clang-tidy-bugprone
    assert_success
}

@test "RUN: analyze-clang-tidy-bugprone runs with LIBRA's default config" {
    skip_if_tool_missing clang-tidy
    [[ -f "$LIBRA_SOURCE_ROOT/dots/.clang-tidy-cxx" ]] \
        || skip "dots/.clang-tidy-cxx not present in this checkout"
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)

    run build_target "$test_dir" analyze-clang-tidy-bugprone
    assert_success
}

# ==============================================================================
# Fix targets
# ==============================================================================

@test "FIX: fix-clang-tidy runs clang-tidy with --fix" {
    skip_if_tool_missing clang-tidy
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)

    assert_build_command_contains "$test_dir" "fix-clang-tidy" "--fix"
}

@test "FIX: fix-clang-tidy-<category> per-file targets exist" {
    skip_if_tool_missing clang-tidy
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)

    run bash -c "cmake --build '$test_dir' --target help 2>/dev/null | grep -c 'fix-clang-tidy-bugprone-'"
    assert_success
    refute_output "0"
}

@test "FIX: fix-clang-check runs clang-check with --fixit" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)
    build_target_exists "$test_dir" fix-clang-check || skip "clang-check not found"

    assert_build_command_contains "$test_dir" "fix-clang-check" "--fixit"
}

# ==============================================================================
# cppcheck tuning variables
# ==============================================================================

@test "CPPCHECK_SUPPRESSIONS: each entry becomes --suppress=" {
    skip_if_tool_missing cppcheck
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        "-DLIBRA_CPPCHECK_SUPPRESSIONS=libraTestA;libraTestB")

    assert_build_command_contains "$test_dir" "analyze-cppcheck" "--suppress=libraTestA"
    assert_build_command_contains "$test_dir" "analyze-cppcheck" "--suppress=libraTestB"
}

@test "CPPCHECK_IGNORES: each entry becomes -i" {
    skip_if_tool_missing cppcheck
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        "-DLIBRA_CPPCHECK_IGNORES=libra_ignored_dir")

    assert_build_command_contains "$test_dir" "analyze-cppcheck" "-ilibra_ignored_dir"
}

@test "CPPCHECK_EXTRA_ARGS: replaces the default extra args" {
    skip_if_tool_missing cppcheck
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        "-DLIBRA_CPPCHECK_EXTRA_ARGS=--libra-test-sentinel")

    assert_build_command_contains "$test_dir" "analyze-cppcheck" "--libra-test-sentinel"
    assert_build_command_lacks "$test_dir" "analyze-cppcheck" "--library=googletest"
}

# ==============================================================================
# Header stubs
# ==============================================================================

# Copy sample_testing and give it public headers: one under include/c++/ that
# nothing includes, and one whose name is a substring of an included header.
_stub_sample() {
    local src
    src=$(libra_copy_sample sample_testing)
    mkdir -p "$src/include/c++" "$src/include/st"
    echo '#pragma once' > "$src/include/c++/only.hpp"
    echo '#pragma once' > "$src/include/st/foo.hpp"
    echo '#pragma once' > "$src/include/st/barfoo.hpp"
    printf '#include <st/barfoo.hpp>\nint lib_fn() { return 1; }\n' > "$src/src/lib.cpp"
    echo "$src"
}

@test "STUBS: a header under a path with regex characters gets a stub" {
    src=$(_stub_sample)
    run libra_try_configure "$src" cxx -DLIBRA_ANALYSIS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    assert_file_exists "$test_dir/libra_header_stubs/c++__only_hpp.cpp"
}

@test "STUBS: including barfoo.hpp doesn't count as including foo.hpp" {
    src=$(_stub_sample)
    run libra_try_configure "$src" cxx -DLIBRA_ANALYSIS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    assert_file_exists "$test_dir/libra_header_stubs/st__foo_hpp.cpp"
    assert_file_not_exists "$test_dir/libra_header_stubs/st__barfoo_hpp.cpp"
}

@test "STUBS: the stub library is not a registered LIBRA target" {
    src=$(_stub_sample)
    run libra_try_configure "$src" cxx -DLIBRA_ANALYSIS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run grep -E '^_LIBRA_TARGETS:INTERNAL=.*analysis_stubs' "$test_dir/CMakeCache.txt"
    assert_failure
}

@test "STUBS: a header-only project is analyzed through its stubs" {
    src=$(libra_copy_sample sample_header_only)
    run libra_try_configure "$src" cxx -DLIBRA_ANALYSIS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    assert_file_exists "$test_dir/libra_header_stubs/sample_header_only__add_hpp.cpp"
    assert_target_exists "$test_dir" analyze-clang-tidy
}

@test "CPPCHECK: compdb mode checks only the project's files, from the source dir" {
    # It used to run over the whole compile_commands.json from src/, which
    # doesn't exist in header-only projects.
    skip_if_tool_missing cppcheck
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON -DLIBRA_USE_COMPDB=YES)

    assert_build_command_contains "$test_dir" "analyze-cppcheck" "--file-filter="
    assert_build_command_lacks "$test_dir" "analyze-cppcheck" "/src &&"
}

# ==============================================================================
# Per-file target names (Pass 6)
# ==============================================================================
@test "ANALYSIS: per-file targets are named by project-relative path" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)
    run bash -c "cmake --build '$test_dir' --target help 2>/dev/null"
    assert_output --partial "analyze-clang-tidy-bugprone-src__main_cpp"
    refute_output --partial "_home_"
}

@test "ANALYSIS: a source path with a space configures" {
    src=$(libra_copy_sample sample_build_info)
    printf 'int libra_space_fn() { return 0; }\n' > "$src/src/with space.cpp"
    run libra_try_configure "$src" cxx -DLIBRA_TEST_LANGUAGE=CXX -DLIBRA_ANALYSIS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")
    run bash -c "cmake --build '$test_dir' --target help 2>/dev/null"
    assert_output --partial "src__with_space_cpp"
}
