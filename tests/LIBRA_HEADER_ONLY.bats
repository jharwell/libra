#!/usr/bin/env bats
#
# BATS tests for INTERFACE (header-only) libraries declared with
# libra_add_library(... INTERFACE). Static and shared libraries are covered
# throughout the other suites; nothing else declares an INTERFACE target.
#
# Sample project: sample_header_only (one INTERFACE library, one C++ unit
# test, a find_package consumer under consumer/).

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
}

@test "HEADER_ONLY: project with an INTERFACE library configures" {
    run libra_try_configure sample_header_only cxx
    assert_success
}

@test "HEADER_ONLY: configures with every LIBRA feature that walks targets" {
    run libra_try_configure sample_header_only cxx -DLIBRA_WERROR=ON \
        -DLIBRA_FPC=ABORT -DLIBRA_ERL=ALL -DLIBRA_SAN=ASAN -DLIBRA_LTO=ON
    assert_success
}

@test "HEADER_ONLY: unit test links against the INTERFACE library and passes" {
    run libra_try_configure sample_header_only cxx -DLIBRA_TESTS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run build_target "$test_dir" all-tests
    assert_success
    run run_ctest "$test_dir"
    assert_success
}

@test "HEADER_ONLY: analysis targets are created without test sources" {
    run libra_try_configure sample_header_only cxx -DLIBRA_ANALYSIS=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    assert_target_exists "$test_dir" analyze
}

@test "HEADER_ONLY: install exports a target usable via find_package" {
    local prefix="$BATS_TEST_TMPDIR/install"
    run libra_try_configure sample_header_only cxx \
        -DCMAKE_INSTALL_PREFIX="$prefix"
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run cmake --build "$test_dir"
    assert_success
    run cmake --install "$test_dir"
    assert_success
    assert_file_exists "$prefix/include/sample_header_only/add.hpp"

    local cbuild="$BATS_TEST_TMPDIR/consumer"
    run cmake -S "$BATS_TEST_DIRNAME/sample_header_only/consumer" \
        -B "$cbuild" -DCMAKE_PREFIX_PATH="$prefix" \
        -DCMAKE_CXX_COMPILER="$(get_compiler gnu cxx)"
    assert_success
    # INTERFACE_COMPILE_FEATURES must survive export.
    assert_output --partial "sample_header_only features: cxx_std_17"

    run cmake --build "$cbuild"
    assert_success
    run "$cbuild/consumer"
    assert_success
}

@test "HEADER_ONLY: a MODULE main library doesn't break LIBRA_TESTS" {
    # Tests used to link the main target, which CMake refuses for MODULE.
    src=$(libra_copy_sample sample_header_only)
    cat > "$src/cmake/project-local.cmake" <<'CMAKE'
file(WRITE ${CMAKE_BINARY_DIR}/plugin.cpp "int plugin_entry() { return 1; }")
libra_add_library(${PROJECT_NAME} MODULE ${CMAKE_BINARY_DIR}/plugin.cpp)
CMAKE
    run libra_try_configure "$src" cxx -DLIBRA_TESTS=ON
    assert_success
}
