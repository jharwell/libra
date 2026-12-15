#!/usr/bin/env bats
#
# BATS tests for LIBRA_LINK_COMPDB: <source>/compile_commands.json links to
# the build dir's database. Works on copies of sample_build_info, since the
# link goes into the source tree.

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
    SRC=$(libra_copy_sample sample_build_info)
}

_configure() {
    run libra_try_configure "$SRC" c -DLIBRA_TEST_LANGUAGE=C "$@"
}

@test "LINK_COMPDB: ON links compile_commands.json into the source dir" {
    _configure -DLIBRA_LINK_COMPDB=ON
    assert_success
    local dir; dir=$(try_configure_build_dir "$output")
    assert_link_exists "$SRC/compile_commands.json"
    assert_equal "$(readlink "$SRC/compile_commands.json")" "$dir/compile_commands.json"
}

@test "LINK_COMPDB: reconfiguring with the link in place works" {
    _configure -DLIBRA_LINK_COMPDB=ON
    assert_success
    local dir; dir=$(try_configure_build_dir "$output")
    run cmake "$dir"
    assert_success
}

@test "LINK_COMPDB: the link follows the last configured build dir" {
    _configure -DLIBRA_LINK_COMPDB=ON
    assert_success
    _configure -DLIBRA_LINK_COMPDB=ON
    assert_success
    local dir2; dir2=$(try_configure_build_dir "$output")
    assert_equal "$(readlink "$SRC/compile_commands.json")" "$dir2/compile_commands.json"
}

@test "LINK_COMPDB: OFF creates no link" {
    _configure -DLIBRA_LINK_COMPDB=OFF
    assert_success
    assert_not_exists "$SRC/compile_commands.json"
}
