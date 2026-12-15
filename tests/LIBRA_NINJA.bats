#!/usr/bin/env bats
#
# Runs a cross-section of LIBRA under the Ninja generator. Every other suite
# uses the default (Unix Makefiles); the docs list Ninja as supported, and
# several LIBRA targets are built from shell fragments whose quoting differs
# between generators.
#
# LIBRA_TEST_GENERATOR is read by the run_* helpers in test_helpers.bash; any
# other suite can be run under Ninja the same way:
#
#   LIBRA_TEST_GENERATOR=Ninja bats LIBRA_ANALYSIS.bats

load test_helpers

setup() {
    setup_libra_test
    skip_if_tool_missing ninja
    export LIBRA_TEST_GENERATOR=Ninja
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
}

@test "NINJA: C++ sample configures and builds" {
    test_dir=$(run_libra_cmake_test "cxx")

    assert_file_exists "$test_dir/build.ninja"
    assert_file_exists "$test_dir/bin/sample_build_info"
}

@test "NINJA: C sample configures and builds" {
    test_dir=$(run_libra_cmake_test "c")

    assert_file_exists "$test_dir/build.ninja"
    assert_file_exists "$test_dir/bin/sample_build_info"
}

@test "NINJA: LIBRA flags reach compile_commands.json" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_WERROR=ON -DLIBRA_FPC=ABORT)

    assert_compile_command_flag_present "$test_dir" "-Werror"
    assert_compile_command_flag_present "$test_dir" "LIBRA_FPC=LIBRA_FPC_ABORT"
}

@test "NINJA: analysis, format and docs umbrella targets exist" {
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON \
        -DLIBRA_FORMAT=ON -DLIBRA_DOCS=ON)

    assert_target_exists "$test_dir" analyze
    assert_target_exists "$test_dir" analyze-clang-tidy
    assert_target_exists "$test_dir" format
    assert_target_exists "$test_dir" format-check
    assert_target_exists "$test_dir" apidoc-check
    assert_target_exists "$test_dir" help-targets
}

@test "NINJA: analyze-clang-check runs" {
    skip_if_tool_missing clang-check-18
    test_dir=$(run_libra_cmake_test "cxx" -DLIBRA_ANALYSIS=ON)

    run build_target "$test_dir" analyze-clang-check
    assert_success
}

@test "NINJA: sample_testing tests build and pass under ctest" {
    # all-tests includes the negative-compile stubs, so this is red until
    # the inverted .expected check is fixed (see LIBRA_TESTS.bats EXECUTION).
    test_dir=$(run_libra_testing_cmake_test -DLIBRA_TESTS=ON)

    run build_target "$test_dir" all-tests
    assert_success
    run run_ctest "$test_dir" -E "^neg_"
    assert_success
}

@test "NINJA: negative compile test with non-matching .expected fails" {
    src=$(libra_copy_sample sample_testing)
    echo "libra-text-that-never-appears" \
        > "$src/tests/neg_cpp_alpha-utest.expected"
    run libra_try_configure "$src" cxx -DLIBRA_TESTS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    assert_ctest_result "$test_dir" "neg_cpp_alpha-utest" failed
}

@test "NINJA: llvm-report filter regex is passed unquoted" {
    COMPILER_TYPE=clang
    skip_if_compiler_missing clang c
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_COVERAGE=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run grep -F -- "-ignore-filename-regex='" "$test_dir/build.ninja"
    assert_failure
}

@test "NINJA: install and uninstall" {
    test_dir=$(run_libra_cmake_sample_test sample_keywords)
    run cmake --build "$test_dir"
    assert_success

    run cmake --install "$test_dir"
    assert_success
    run build_target "$test_dir" uninstall
    assert_success
}
