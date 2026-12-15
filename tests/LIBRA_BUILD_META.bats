#!/usr/bin/env bats
#
# BATS tests for libra_configure_source_file() (build_meta.cmake,
# build_meta_finalize.cmake) beyond the flag capture checked by every
# sample_build_info test: duplicate inputs and git metadata.

load test_helpers

setup() {
    setup_libra_test
    export CMAKE_BUILD_TYPE=Debug
    export COMPILER_TYPE=gnu
}

# Copy sample_build_info into a fresh git repo with one commit; prints the
# source dir. The commit hash is in $BATS_TEST_TMPDIR/rev.
_make_git_sample() {
    local src
    src=$(libra_copy_sample sample_build_info)
    (
        cd "$src" && git init -q && git add -A &&
            git -c user.name=t -c user.email=t@t commit -qm init &&
            git rev-parse HEAD > "$BATS_TEST_TMPDIR/rev"
    ) >&2
    echo "$src"
}

@test "BUILD_META: one template can be configured to two outputs" {
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_TEST_DUP_INFILE=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    assert_file_exists "$test_dir/build_info.c"
    assert_file_exists "$test_dir/build_info_copy.c"
}

@test "BUILD_META: git rev is the source tree's, with a build dir outside it" {
    # cmake is run from a build dir outside the source repo; the git query
    # must still look at the source tree.
    src=$(_make_git_sample)
    run libra_try_configure "$src" c -DLIBRA_TEST_LANGUAGE=C
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run grep -F "$(cat "$BATS_TEST_TMPDIR/rev")" "$test_dir/build_info.c"
    assert_success
}

@test "BUILD_META: a source tree outside git gets N/A and a warning" {
    # bats runs from inside the LIBRA checkout, so while git is queried in
    # cmake's working directory rather than the source dir this picks up
    # LIBRA's own commit instead of N/A.
    src=$(libra_copy_sample sample_build_info)
    run libra_try_configure "$src" c -DLIBRA_TEST_LANGUAGE=C
    assert_success
    assert_output --partial "Not in a git repository"
    test_dir=$(try_configure_build_dir "$output")

    run grep -F '"N/A"' "$test_dir/build_info.c"
    assert_success
}

# Only flags that change the generated code are embedded.
_embedded_flags() {
    grep -E '(COMPILE|LINK)_FLAGS' "$1/build_info.c"
}

@test "BUILD_META: warnings and diagnostics flags are not embedded" {
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    # They are on the real compile line...
    run get_compile_flags "$test_dir" c
    assert_output --partial "-Wall"
    # ...but not in the embedded string.
    run _embedded_flags "$test_dir"
    assert_success
    refute_output --regexp '(^| |")-W[^lap]'
    refute_output --partial "-fdiagnostics"
}

@test "BUILD_META: -Wl, options are embedded" {
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_OPT_LINKER=ON
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run _embedded_flags "$test_dir"
    assert_output --partial "-Wl,--gc-sections"
}

@test "BUILD_META: code-affecting flags are embedded" {
    run libra_try_configure sample_build_info c -DLIBRA_TEST_LANGUAGE=C \
        -DLIBRA_SAN=ASAN
    assert_success
    test_dir=$(try_configure_build_dir "$output")

    run _embedded_flags "$test_dir"
    assert_output --partial "-fsanitize=address"
}
